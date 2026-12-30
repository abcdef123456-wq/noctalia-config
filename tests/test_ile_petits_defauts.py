"""Petits défauts de l'île relevés par l'audit du 28 décembre 2026."""
from tests import _isolation  # noqa: F401  (HOME, XDG_*, langue : avant tout le reste)
import json
import os
from pathlib import Path
import re
import shutil
import tempfile
import time
import unittest
from unittest import mock

from tests import _ile_hors_ecran as he
from tests.test_centre_tiroirs import RIEN
from tests.test_rendu_ile import charger_outil

QML = he.QML
# Pilules sans rangée d'outils : Concentration et Cloud n'y étaient pas dessinés
THEMES = ("matrice", "ocean", "papier", "pluie-verte", "retro", "rose-aube", "sakura")
TEMOINS = """
    var f = vs.instances[0], themes = %s, i = 0, r = null
    function trouver(x, n) { if (x.objectName === n) return x; for (const e of x.children) { const t = trouver(e, n); if (t) return t } return null }
    function poser(avec) {
        if (avec) Reglages.valeurs = Object.assign({}, Reglages.valeurs, { STYLE: themes[i] })
        CloudEtat.associe = avec; Modes.actif = avec ? "travail" : ""; Modes.actifIcone = "work"
    }
    poser(true)
    Qt.createQmlObject('import QtQuick; Timer { interval: 400; repeat: true; running: true }', racine).triggered.connect(function() {
        if (i >= themes.length) return
        const o = trouver(f.ilot, "nc-ile-temoins")
        if (!r) {
            r = { theme: Couleurs.themeActif, visible: !!o && o.visible, icones: [], largeur: f.largeurRepos }
            if (o) {
                for (const e of o.children) if (e.visible) r.icones.push(e.nom)
                const p = o.mapToItem(f.ilot, 0, 0)
                r.dedans = p.x >= 0 && p.x + o.width <= f.ilot.width && p.y >= 0 && p.y + o.height <= f.ilot.height
            }
            poser(false); return
        }
        r.sans = !!o && o.visible; r.elargie = r.largeur - f.largeurRepos
        console.log("TEMOINS " + JSON.stringify(r)); r = null
        if (++i < themes.length) poser(true)
    })
""" % json.dumps(THEMES)


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class PetitsDefauts(unittest.TestCase):
    def jouer(self, contenu, scenario, memo=None):
        """Rend (journal des faux programmes, ce que l'île a gardé pour le minuteur)."""
        with tempfile.TemporaryDirectory(prefix="nc-defauts-") as d:
            root = Path(d)
            ile = root / "state/nc/ile"
            ile.mkdir(parents=True, mode=0o700)
            (root / "bin").mkdir(mode=0o700)
            shutil.copy2(he.REPO / "home/.local/bin/nc-ile-memo", root / "bin/nc-ile-memo")
            for nom, valeur in (memo or {}).items():
                (ile / (nom + ".json")).write_text(json.dumps(valeur))
            code, sortie = he.rejouer(root, contenu, scenario, "ILE_METEO=non\n", RIEN)
            self.assertEqual(code, 0, sortie)
            for e in ("ReferenceError", "TypeError", "Cannot assign", "Binding loop", "is not a type"):
                self.assertNotIn(e, sortie)
            f = ile / "minuteur.json"
            return he.journal(root), json.loads(f.read_text()) if f.exists() else None

    def rendre(self, action, attente, reglages=""):
        m = charger_outil()
        m.ACTIONS["fermee"], m.ATTENTE = action, attente
        with tempfile.TemporaryDirectory(prefix="nc-defauts-rendu-") as d:
            conf = Path(d) / "reglages.conf"
            conf.write_text("EFFETS=aucun\nILE_METEO=non\n" + reglages)
            png, journal = m.rendre("fermee", d, str(conf), None)
        self.assertIsNotNone(png, journal[-2000:])
        for e in ("ReferenceError", "TypeError", "Binding loop"):
            self.assertNotIn(e, journal)
        return journal

    def test_meteo_coupee_jamais_demandee(self):
        journal, _ = self.jouer("Item { id: vue }", """
            if (++test.attente === 1) verifier(Etat.meteo === null || Etat.meteo.temp === undefined, "météo déjà lue")     // crée Etat
            if (test.attente === 5) Reglages.valeurs = Object.assign({}, Reglages.valeurs, { ILE_DATE: "oui" })
            if (test.attente > 10) { verifier(Reglages.val("ILE_METEO", "oui") === "non", "réglage non lu"); Qt.quit() }""")
        self.assertNotIn("nc-meteo", journal, "la position part vers le réseau alors que la météo est coupée")

    def test_minuteur_repris_apres_un_redemarrage(self):
        fin = int(time.time() * 1000) + 600000
        _, garde = self.jouer("Item { id: vue }", """
            if (Etat.minuteurFin === 0) return
            if (test.etape === 0) verifier(Etat.minuteurFin === %d && Etat.minuteurDuree === 1500000 && Etat.pomodoro && Etat.pomoSeance === 3, "décompte repris de travers")
            verifier(Notifs.concentration, "Ne pas déranger du Pomodoro non repris")
            verifier(!Etat.dndAvantPomo, "Ne pas déranger resterait allumé après la séance")
            if (test.etape++ === 0) Etat.ajouterMinute()
            else if (test.etape > 6) Qt.quit()""" % fin, memo={"minuteur": dict(fin=fin, duree=1500000, pomodoro=True, pause=False, seance=3, dndAvant=False)})
        self.assertEqual(garde["fin"], fin + 60000, "la minute ajoutée n'est pas gardée")

    def test_minuteur_fini_ou_abime_oublie(self):
        for valeur in (dict(fin=1000, duree=60000, pomodoro=False), dict(fin="demain"), ["rien"]):
            with self.subTest(valeur=valeur):
                self.jouer("Item { id: vue }", """
                    if (++test.attente < 10) return
                    verifier(Etat.minuteurFin === 0 && !Etat.pomodoro, "minuteur inventé : " + Etat.minuteurFin)
                    Qt.quit()""", memo={"minuteur": valeur})

    def test_appli_masquee_une_heure_revient_seule(self):
        self.jouer("Item { id: vue }", """
            if (!Notifs.pret) return
            if (test.etape === 0) {
                Notifs.masquerAppli({ appName: "Alpha", desktopEntry: "" }, "1h"); Notifs.masquerAppli({ appName: "Beta", desktopEntry: "" }, "toujours")
                verifier(Notifs.minuteur.running, "rien n'attend la fin du masque")
                Notifs.masques = Object.assign({}, Notifs.masques, { alpha: Date.now() + 300 }); Notifs.armer(); test.etape++
            } else if (++test.attente > 15) {
                verifier(Notifs.applisMasquees.join() === "beta", "encore masquée après l'échéance : " + Notifs.applisMasquees)
                Qt.quit()
            }""", memo={})

    def test_notification_de_la_carte_lisible_et_clic(self):
        self.jouer("""ContenuIleContextuel { id: vue; width: 340; noctalia: true; variante: ""; page: "notifications" }""", """
            if (test.etape === 0) {
                if (!Notifs.pret) return
                Notifs.revenues = [{ id: "z1", synthetique: true, appName: "Alpha", summary: "Titre", body: "<b>Sel</b> &amp; poivre &lt;3 &amp;lt;", image: "", appIcon: "",
                                     desktopEntry: "", urgency: 1, actions: [], resident: true, hasInlineReply: false, hints: {} }]
                Etat.ecranOuvert = "T"; test.etape++
            } else {
                const t = textes(vue)
                if (t.indexOf("poivre") < 0) return
                verifier(t.indexOf("Sel & poivre <3 &lt;") >= 0, "entités non décodées : " + t)
                const n = (function f(x) { if (/notif-z1$/.test(x.objectName)) return x; for (const e of x.children) { const r = f(e); if (r) return r } return null })(vue)
                n.clicked()
                verifier(Etat.ecranOuvert === "", "l'île reste ouverte devant l'appli")
                Qt.quit()
            }""", memo={})

    def test_wifi_lent_le_message_d_echec_s_efface(self):
        self.jouer("""ControleReseau { id: vue; anchors.fill: parent }""", """
            const reseau = Qt.createQmlObject("import QtQuick; QtObject { property bool connected: false; signal connectionFailed(int raison) }", test)
            vue.cibleConnexion = reseau
            const delai = Array.from(vue.data).concat(Array.from(vue.resources)).find(x => x.interval === 35000)
            verifier(delai, "délai de 35 s introuvable")
            delai.triggered()
            verifier(vue.message !== "" && vue.cibleConnexion === null, "échec non annoncé après 35 s")
            reseau.connected = true
            verifier(vue.message === "", "connecté, mais l'échec reste affiché : " + vue.message)
            Qt.quit()""")

    def test_concentration_et_cloud_visibles_sur_chaque_pilule(self):
        journal = self.rendre(TEMOINS, 800 * len(THEMES) + 800, "CLOUD_JARVIS=oui\n")
        vus = {r["theme"]: r for r in (json.loads(x) for x in re.findall(r"TEMOINS (\{.*\})", journal))}
        self.assertEqual(set(vus), set(THEMES), journal[-1500:])
        for theme, r in vus.items():
            with self.subTest(theme=theme):
                self.assertTrue(r["visible"], "aucun témoin dans la pilule")
                self.assertEqual(sorted(r["icones"]), ["cloud", "work"])
                self.assertTrue(r["dedans"], "témoins hors de la pilule")
                self.assertGreater(r["elargie"], 20, "la pilule ne leur fait pas de place")
                self.assertFalse(r["sans"], "place gardée sans mode ni cloud")

    def test_plugin_de_gestes_absent_un_seul_appel(self):
        with tempfile.TemporaryDirectory(prefix="nc-defauts-hypr-") as d:
            faux = Path(d) / "hyprctl"
            faux.write_text('#!/bin/sh\n[ "$1" = nc-gestes ] && echo "$2" >> "$0.appels"\necho "unknown request"\n')
            faux.chmod(0o755)
            with mock.patch.dict(os.environ, PATH=d + os.pathsep + os.environ["PATH"]):
                self.rendre("""
                    var f = vs.instances[0], n = 0
                    Qt.createQmlObject('import QtQuick; Timer { interval: 400; repeat: true; running: true }', racine).triggered.connect(function() {
                        if (++n < 6) { f._ancreGestes = ""; f.envoyerAncreGestes(n === 5) } })""", 3000)
            self.assertEqual(faux.with_name("hyprctl.appels").read_text().split(), ["anchor"] * 2,
                             "un essai au démarrage, un autre quand nc-plugin-sync le demande, rien entre les deux")


class SansAffichage(unittest.TestCase):
    def test_onde_seulement_si_la_page_musique_la_dessine(self):
        """Seule Musique.qml lit Etat.bandes, et elle ne s'affiche qu'avec un thème personnel : cava ne tourne pas pour les autres."""
        lecteurs = [f.name for f in QML.glob("*.qml") if "Etat.bandes" in f.read_text()]
        self.assertEqual(lecteurs, ["Musique.qml"])
        ligne = next(l for l in (QML / "Etat.qml").read_text().splitlines() if "property bool barresAffichees:" in l)
        self.assertIn("!PetalePanneaux.actif", ligne)

    def test_tuile_ia_ouvre_jarvis(self):
        """L'IA du Spotlight est partie : « ? » n'y cherche plus que l'aide de la config."""
        src = (QML / "PanneauControle.qml").read_text()
        self.assertNotIn('"? "', src)
        self.assertIn('[Etat.bin + "nc-jarvis", "chat"]', src)


if __name__ == "__main__":
    unittest.main()
