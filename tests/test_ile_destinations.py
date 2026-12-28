"""Chaque entrée de l'île mène au bon endroit : page Notifications complète depuis la carte d'un thème, pages qui vivent au
Centre de contrôle (Spotlight, clic sur la pilule, coin d'écran), alerte de batterie à 10 %, écran débranché. Et l'île ne
construit rien pour rien : tiroir JARVIS à la demande, pas de page Notifications à chaque réaction.
La vraie île tourne hors écran dans une copie (outils/rendu-ile.py), avec de faux programmes qui notent leurs appels."""
from tests import _isolation  # noqa: F401  (HOME, XDG_*, langue : avant tout le reste)
import importlib.util
import json
from pathlib import Path
import re
import shutil
import tempfile
import unittest

DEPOT = Path(__file__).resolve().parents[1]
# nom -> réglages du thème (police, majuscules, forme…)
THEMES = {p.stem: json.loads(p.read_text(encoding="utf-8"))["reglages"] for p in sorted((DEPOT / "home/.local/share/nc/themes").glob("*.json"))}
ERREURS = ("ReferenceError", "TypeError", "is not a type", "Binding loop", "Unable to assign", "Cannot assign")

PILOTE = """
    TestCase { id: souris; name: "Destinations"; when: false }
    function verifier(ok, message) { if (!ok) { console.error("ECHEC " + message); Qt.exit(2); throw new Error(message) } }
    function attendre(fn, message) {
        for (var n = 0; n < 300 && !fn(); n++) souris.wait(10)
        verifier(fn(), message)
    }
    function trouver(item, voulu) {
        if (!item) return null
        if (voulu(item)) return item
        const enfants = item.contentItem && item.contentItem !== item && !item.children?.length ? [item.contentItem] : (item.children || [])
        for (var n = 0; n < enfants.length; n++) { const r = trouver(enfants[n], voulu); if (r) return r }
        return null
    }
    function nomme(nom) { return trouver(vs.instances[0].cible, x => x.objectName === nom && x.visible) }
    function pageNotifs() { return trouver(vs.instances[0].cible, x => x.essaiPageNotifs === true) }
    function note(nom, valeur) { console.log("NOTE " + JSON.stringify([nom, valeur])) }
    Timer {
        interval: 1500; running: true
        onTriggered: {
            const f = vs.instances[0], i = f.ilot, ecran = f.modelData.name || "ecran-rendu"
            Etat.pret = true
            SCENARIO
            console.log("SCENARIO termine")
            Qt.quit()
        }
    }
    Timer { interval: 40000; running: true; onTriggered: Qt.exit(9) }
"""


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class Destinations(unittest.TestCase):
    def jouer(self, scenario, reglages="", style="", retouche=None, ecran_nomme=""):
        """Rend ({nom: valeur} des note(), [appels des faux programmes], journal)."""
        spec = importlib.util.spec_from_file_location("rendu_ile_destinations", DEPOT / "outils/rendu-ile.py")
        m = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(m)
        m.PILOTE = PILOTE.replace("SCENARIO", scenario, 1).replace("%", "%%")
        with tempfile.TemporaryDirectory(prefix="d-", dir=_isolation.dossier_court()) as d:
            root = Path(d)
            conf = root / "reglages.conf"
            conf.write_text("ILE_RESUME_REVEIL=non\nILE_ANIM_ECRANS=ecran-rendu:aucun\n" + reglages)
            ile = m.preparer(root, "fermee", str(conf), None)
            if style:
                (root / "config/nc").mkdir(parents=True)
                for base in ("config", "home/.config"):
                    (root / base / "nc/style.conf").write_text(f"STYLE={style}\n")
            shell = ile / "shell.qml"
            shell.write_text(shell.read_text().replace("import QtQuick\n", "import QtQuick\nimport QtTest\n", 1))
            page = ile / "PageNotifs.qml"
            t = page.read_text().rstrip()
            page.write_text(t[:t.rindex("}")] + '\n    readonly property bool essaiPageNotifs: true\n'
                            '    Item { visible: false; Component.onCompleted: console.log("CREE PageNotifs") }\n}\n')
            faux = root / "faux"
            faux.mkdir()
            # notify-send -A attend un clic ou la fermeture de la notification, comme le vrai
            for nom, corps in (("notify-send", "exec sleep 6"), ("hyprctl", "echo '[]'"), ("nc-reglages", "echo '[]'"),
                               ("noctalia", "exit 0"), ("systemctl", "exit 0")):
                f = faux / nom
                f.write_text(f'#!/bin/sh\necho "{nom} $*" >> "{root}/appels"\n{corps}\n')
                f.chmod(0o755)
            if retouche:
                retouche(ile)
            env = m.environnement(root, root / "x.png")
            env["PATH"] = f"{faux}:{env['PATH']}"
            if ecran_nomme:      # hors écran, l'écran n'a pas de nom sans ce fichier
                (root / "ecrans.json").write_text(json.dumps({"screens": [{"name": ecran_nomme, "x": 0, "y": 0, "width": 1600, "height": 900,
                                                                           "logicalDpi": 96, "logicalBaseDpi": 96, "dpr": 1}]}))
                env["QT_QPA_PLATFORM"] = f"offscreen:configfile={root}/ecrans.json"
            r = _isolation.executer_sans_orphelin(["qs", "--no-color", "--log-rules", "qml.debug=true", "-p", str(shell)], 55, env=env)
            journal = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, journal[-3000:])
            self.assertIn("SCENARIO termine", journal)
            for erreur in ERREURS:      # pas après la fin : la fermeture de qs défait les objets dans le désordre
                self.assertNotIn(erreur, journal.split("SCENARIO termine")[0])
            appels = root / "appels"
            notes = dict(json.loads(x) for x in re.findall(r"NOTE (\[.*\])", journal))
            return notes, appels.read_text().splitlines() if appels.exists() else [], journal

    def test_tout_voir_ouvre_la_page_complete_sur_chaque_theme(self):
        n, _, _ = self.jouer("""
            const touches = Qt.createQmlObject('import QtTest; TestCase { name: "Touches"; when: false }', f.cible)
            const trois = [1, 2, 3].map(k => ({ id: "n" + k, appName: "Courrier", summary: "Message " + k, body: "", actions: [], synthetique: true }))
            const fin = x => trouver(f.cible, y => y.visible && (y.objectName || "").endsWith(x))
            const page = () => trouver(f.cible, x => x.essaiPageNotifs === true && x.visible)
            const vus = []
            Notifs.revenues = trois
            const themes = THEMES
            for (const theme in themes) {
                // sans la bande réservée : hors écran, sa fenêtre prend le clavier (sur le vrai bureau, une couche sans clavier)
                Reglages.style = Object.assign({}, themes[theme], { STYLE: theme, ILE_ANIM: "aucun", ILE_BANDE: "non" })
                Etat.basculer(ecran, false)
                attendre(() => fin("notifs-tout-voir")?.enabled, theme + " : « Tout voir » absent de la carte")
                verifier(fin("notif-n1") && !page(), theme + " : la carte du thème n'est plus affichée d'abord")
                // au clavier, entre ses deux voisins
                const b = fin("notifs-tout-voir")
                verifier(!b.contentItem.truncated && b.mapToItem(i, 0, b.height).y <= i.height, theme + " : bouton coupé")
                const intitule = trouver(fin("-contenu"), x => x.visible && x.text === "Notifications")
                verifier(!intitule?.truncated, theme + " : titre de la carte coupé")
                fin("notifs-tout-lire").forceActiveFocus(Qt.TabFocusReason)
                touches.keyClick(Qt.Key_Tab)
                verifier(b.activeFocus, theme + " : « Tout voir » hors de la tabulation")
                touches.keyClick(Qt.Key_Return)
                attendre(page, theme + " : la page complète ne s'ouvre pas")
                const titre = nomme("nc-notifs-titre"), resumer = nomme("nc-notifs-tout-lu")
                verifier(titre.mapToItem(i, titre.contentWidth, 0).x <= resumer.mapToItem(i, 0, 0).x && !titre.truncated, theme + " : titre sous les boutons")
                verifier(!fin("notifs-tout-voir") && Etat.ecranOuvert === ecran, theme + " : la carte reste sous la page")
                touches.keyClick(Qt.Key_Escape)
                verifier(Etat.ecranOuvert === "", theme + " : Échap ne ferme pas la page complète")
                attendre(() => !page(), theme + " : la page reste affichée")
                vus.push(theme)
            }
            note("vus", vus)
            // sans notification : la page complète reste la seule à montrer les applis masquées
            Notifs.revenues = []; Etat.basculer(ecran, false)
            attendre(() => fin("notifs-tout-voir")?.enabled, "carte vide sans « Tout voir »")
            verifier(!fin("notifs-tout-lire") && !fin("notifs-tout-effacer"), "actions sans notification")
            souris.mouseClick(fin("notifs-tout-voir"))
            attendre(page, "carte vide : la page complète ne s'ouvre pas")
        """.replace("THEMES", json.dumps(THEMES)))
        self.assertEqual(n["vus"], list(THEMES))
        self.assertGreater(len(THEMES), 20)

    def test_theme_personnel_garde_la_page_complete_directe(self):
        n, _, _ = self.jouer("""
            Etat.basculer(ecran, false)
            attendre(() => trouver(f.cible, x => x.essaiPageNotifs === true && x.visible), "page Notifications absente")
            note("carte", trouver(f.cible, y => (y.objectName || "").endsWith("notifs-tout-voir")) !== null)
        """, style="mon-theme")
        self.assertFalse(n["carte"])

    def test_alerte_a_10_pour_cent_meme_si_celle_a_20_est_encore_la(self):
        def batterie(ile):
            f = ile / "Etat.qml"
            t = f.read_text()
            for nom, valeur in (("bool aBatterie", "true"), ("int pourcent", "50"), ("bool branche", "false")):
                t, n = re.subn(r"readonly property " + nom + ":.*", f"property {nom}: {valeur}", t, count=1)
                self.assertEqual(n, 1, nom)
            f.write_text(t)
        _, appels, _ = self.jouer("""
            for (const p of [20, 15, 10, 9]) { Etat.pourcent = p; souris.wait(700) }
        """, retouche=batterie)
        alertes = [a for a in appels if a.startswith("notify-send") and "Batterie faible" in a]
        self.assertEqual([re.search(r"faible : (\d+)", a).group(1) for a in alertes], ["20", "10"], alertes)
        self.assertIn("-u critical", alertes[1])

    def test_un_clic_sur_l_activite_ouvre_sa_page_au_centre(self):
        n, appels, _ = self.jouer("""
            function clic(nom) {
                f.clicPilule()
                note(nom, [Etat.controleEcran === ecran ? Etat.controleSection : "", Etat.ecranOuvert !== "", Etat.recherche])
                Etat.fermerControle(); Etat.fermer()
            }
            const compact = trouver(i, x => x.mode !== undefined && x.surLecture !== undefined)
            Etat.lancerMinuteur(5); note("mode", compact.mode); clic("minuteur"); Etat.arreterMinuteur()
            Etat.batteriePc = true; Etat.activite("charge", 5000); clic("charge"); Etat.activiteType = ""
            Appel.enCours = true; Etat.activite("appel-muet", 5000); clic("appel"); Etat.activiteType = ""; Appel.enCours = false
            Terminal.pid = 4242; Terminal.enCours = true; clic("terminal"); Terminal.enCours = false
            Etat.vueNom = "notifications"; clic("repos")
        """, style="mon-theme")
        self.assertEqual(n["mode"], "minuteur")
        self.assertEqual(n["minuteur"], ["minuteur", False, False])
        self.assertEqual(n["charge"], ["charge", False, False])
        self.assertEqual(n["appel"], ["son", False, False])                  # le micro et la sortie de l'appel
        self.assertEqual(n["terminal"], ["", False, False])                  # pas de page au Centre : retour au terminal
        self.assertTrue(any(a.startswith("hyprctl dispatch") and "pid:4242" in a for a in appels), appels)
        self.assertEqual(n["repos"], ["", True, True])                       # rien en cours : le lanceur, comme avant

    def test_un_clic_garde_la_page_de_l_ile_si_elle_est_activee(self):
        n, _, _ = self.jouer("""
            Etat.lancerMinuteur(5); f.clicPilule()
            note("minuteur", [Etat.controleOuvert, Etat.ecranOuvert === ecran, Etat.vueActive, Etat.recherche])
        """, reglages="ILE_PAGE_MINUTEUR=oui\n", style="mon-theme")
        self.assertEqual(n["minuteur"], [False, True, "minuteur", False])

    def test_spotlight_trouve_et_ouvre_les_pages_du_centre(self):
        n, _, _ = self.jouer("""
            Etat.chercher(ecran)
            attendre(() => trouver(i, x => x.resultats !== undefined && x.pagesIle !== undefined), "Spotlight absent")
            for (const mot of ["son", "calendrier", "système", "centre de contrôle", "minuteur", "notifications"]) {
                if (!Etat.recherche) Etat.chercher(ecran)
                const spot = trouver(i, x => x.resultats !== undefined && x.pagesIle !== undefined)
                spot.espaceManuel = true; spot.espaceChoisi = "actions"       // les pages sont dans l'onglet Actions
                trouver(spot, x => x.objectName === "nc-spotlight-champ").text = mot
                attendre(() => spot.resultats.some(x => x.page), "aucune page pour " + mot)
                const k = spot.resultats.findIndex(x => x.page)
                const sous = spot.resultats[k].sous
                spot.valider(k)
                note(mot, [Etat.controleEcran === ecran ? Etat.controleSection : "", Etat.ecranOuvert === ecran ? Etat.vueActive : "", Etat.recherche, sous])
                Etat.fermerControle(); Etat.fermer()
            }
        """, style="mon-theme")
        centre = "Au Centre de contrôle"
        self.assertEqual(n["son"], ["son", "", False, centre])
        self.assertEqual(n["calendrier"], ["calendrier", "", False, centre])
        self.assertEqual(n["système"], ["systeme", "", False, centre])
        self.assertEqual(n["centre de contrôle"], ["accueil", "", False, centre])
        self.assertEqual(n["minuteur"], ["minuteur", "", False, centre])
        self.assertEqual(n["notifications"], ["", "notifications", False, "Dans l'île"])

    def test_coin_centre_de_controle(self):
        n, _, _ = self.jouer("""
            const c = Qt.createComponent("Coins.qml").createObject(racine, { modelData: { name: ecran, width: 1600, height: 900 } })
            verifier(c !== null, "Coins.qml ne se charge pas")
            c.lancer("centre"); note("un", [Etat.controleEcran === ecran ? Etat.controleSection : "", Etat.ecranOuvert])
            c.lancer("centre"); note("deux", Etat.controleOuvert)
        """)
        self.assertEqual(n["un"], ["accueil", ""])
        self.assertFalse(n["deux"], "le coin referme aussi le Centre")

    def test_ecran_debranche_ile_ouverte(self):
        n, _, _ = self.jouer("""
            verifier(ecran === "DP-1", "écran sans son nom : " + ecran)
            Etat.basculer(ecran, false); Quickshell.screensChanged(); note("present", Etat.ecranOuvert)
            Etat.ouvrirControle(ecran, "son"); Quickshell.screensChanged(); note("centre-present", Etat.controleEcran); Etat.fermerControle()
            Etat.ecranOuvert = "HDMI-A-1"; Quickshell.screensChanged()
            Etat.activite("volume", 500); note("absent", [Etat.ecranOuvert, Etat.activiteType])
            Etat.controleEcran = "HDMI-A-1"; Quickshell.screensChanged(); note("centre-absent", Etat.controleEcran)
        """, ecran_nomme="DP-1")
        self.assertEqual(n["present"], "DP-1", "un écran toujours là garde son île ouverte")
        self.assertEqual(n["centre-present"], "DP-1")
        self.assertEqual(n["absent"], ["", "volume"])
        self.assertEqual(n["centre-absent"], "")

    def test_aucune_page_construite_pour_une_reaction(self):
        _, _, journal = self.jouer("""
            for (const a of ["volume", "luminosite", "volume"]) { Etat.activite(a, 300); souris.wait(700) }
        """, style="noctalia")
        self.assertEqual(journal.count("CREE PageNotifs"), 0, "la page Notifications est construite puis jetée à chaque réaction")

    def test_tiroir_jarvis_a_la_demande(self):
        n, _, _ = self.jouer("""
            souris.wait(2500); verifier(racine.jarvisChatFenetre === null, "tiroir JARVIS construit sans être demandé")
            racine.jarvisChatEnAttente = { action: "basculer", ecran: ecran }
            racine.preparerJarvisChat()
            attendre(() => racine.jarvisChatFenetre !== null && racine.jarvisChatFenetre.visible, "le tiroir ne s'ouvre pas")
            note("attente", racine.jarvisChatEnAttente)
        """, reglages="IA_MODE=auto\n")
        self.assertIsNone(n["attente"])


if __name__ == "__main__":
    unittest.main()
