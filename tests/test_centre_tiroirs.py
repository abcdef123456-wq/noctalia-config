"""Les tiroirs du Centre de contrôle portent ce que les anciennes pages de l'île offraient : batterie (programmes, carte
NVIDIA, santé, protection, « Pourquoi ça se vide ? »), minuteur et Pomodoro, météo, modes Concentration, système."""
from tests import _isolation  # noqa: F401  (HOME, XDG_*, langue : avant tout le reste)
import json
from pathlib import Path
import re
import shutil
import tempfile
import unittest

from tests import _ile_hors_ecran as he

QML = he.QML
MESURE = {
    "batterie": {"statut": "Discharging", "pct": 63, "watts": 12.3, "restant": 4680},
    "top": [{"nom": "Firefox", "pct": 8.2, "watts": 4.1}, {"nom": "Kitty", "pct": 1.4}],
    "rtx": {"etat": "allumee", "cause": "Firefox"},
    "sante": {"garde": 92, "cycles": 143, "limite": {"active": True, "seuil": 80}}}
VIDE = {"batterie": None, "top": [], "rtx": None, "sante": {"garde": None, "cycles": None, "limite": None}}
RIEN = {n: "exit 1" for n in ("nc-meteo", "nc-ia", "nc-gpu-mode", "nc-modes", "nc-paquets", "nc-energie", "nc-vpn", "nc-cloud")}


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class Tiroirs(unittest.TestCase):
    def jouer(self, section, scenario, reglages="ILE_METEO=non\n", **programmes):
        """Rend le journal des faux programmes."""
        with tempfile.TemporaryDirectory(prefix="nc-tiroir-") as d:
            root = Path(d)
            code, sortie = he.tiroir(root, section, scenario, reglages, dict(RIEN, **{n.replace("_", "-"): c for n, c in programmes.items()}))
            self.assertEqual(code, 0, sortie)
            for e in ("ReferenceError", "TypeError", "Cannot assign", "Binding loop", "is not a type"):
                self.assertNotIn(e, sortie)
            return he.journal(root)

    def conso(self, mesure):
        return ("case $1 in a-batterie) exit 0 ;; suivre) while :; do echo '%s'; sleep 0.2; done ;; esac" % json.dumps(mesure))

    def test_batterie_complete_puis_protection(self):
        journal = self.jouer("charge", """
            const t = textes(vue)
            if (test.etape === 0) {
                if (!Etat.batteriePc || Etat.limiteBin === "") return
                Etat.allerControle("charge"); test.etape++
            } else if (test.etape === 1) {
                const p = trouver(vue, "nc-controle-protection")
                if (t.indexOf("Firefox") < 0 || !p.visible) return
                for (const a of ["Consommation | 12,3 W", "Autonomie restante | 1 h 18", "Firefox | environ 4,1 W", "Kitty | 1,4 % du processeur",
                                 "Carte NVIDIA : allumée — Firefox", "Capacité d'origine gardée | 92 %", "Cycles de charge | 143", "Limite de charge | 80 %"])
                    verifier(t.indexOf(a) >= 0, a + " absent : " + t)
                verifier(trouver(vue, "pourquoi").visible, "« Pourquoi ça se vide ? » absent en décharge")
                verifier(p.choisi, "protection allumée non montrée")
                p.clicked(); test.etape++
            } else if (test.etape === 2) {
                verifier(!trouver(vue, "nc-controle-protection").choisi, "l'interrupteur ne bascule pas au clic")
                if (++test.attente > 5) Qt.quit()
            }""", nc_conso=self.conso(MESURE), sudo="exit 0",
                             nc_ile_etat='case $1 in limite-bin) echo "$(dirname "$0")/nc-limite-charge" ;; systeme) [ -n "$2" ] && echo protection=1 ;; esac')
        self.assertRegex(journal, r"(?m)^sudo -n /\S+/nc-limite-charge off$")

    def test_batterie_sans_mesure_ni_protection(self):
        self.jouer("charge", """
            if (test.etape === 0) { if (!Etat.batteriePc) return; Etat.allerControle("charge"); test.etape++ }
            else if (++test.attente > 8) {
                const t = textes(vue)
                for (const n of ["nc-controle-protection", "garde", "cycles", "limite", "rtx", "pourquoi"])
                    verifier(!trouver(vue, n).visible, n + " affiché sans mesure")
                verifier(!/undefined|null|NaN|Programmes/.test(t), "valeur absente écrite : " + t)
                Qt.quit()
            }""", nc_conso=self.conso(VIDE))

    def test_batterie_relevee_seulement_tiroir_affiche(self):
        journal = self.jouer("systeme", """
            if (test.etape === 0) { if (Etat.batteriePc && ++test.attente > 5) { Etat.allerControle("charge"); test.etape++ } }
            else if (test.etape === 1) { if (textes(vue).indexOf("Firefox") >= 0) { Etat.fermerControle(); test.attente = 0; test.etape++ } }
            else if (test.etape === 2) { if (++test.attente > 3) { Etat.faire([Etat.bin + "marque"]); test.attente = 0; test.etape++ } }
            else if (++test.attente > 8) Qt.quit()""", marque="exit 0",
                             nc_conso="case $1 in a-batterie) exit 0 ;; suivre) while :; do echo tick >> \"${0%%/*}/../journal\"; echo '%s'; sleep 0.1; done ;; esac" % json.dumps(MESURE))
        self.assertEqual(journal.count("nc-conso suivre"), 1)
        self.assertGreater(journal.count("tick"), 0)
        self.assertNotIn("tick", journal[journal.index("marque"):], "nc-conso tourne encore, Centre fermé")

    def test_minuteur_et_pomodoro(self):
        self.jouer("minuteur", """
            const t = textes(vue), p = trouver(vue, "nc-controle-pomodoro")
            for (const m of [1, 3, 5, 10, 15, 25, 30, 45, 60]) verifier(t.indexOf(m + " min") >= 0, m + " min absent : " + t)
            verifier(!Etat.pomodoro, "Pomodoro lancé sans clic")
            p.clicked(); verifier(Etat.pomodoro && !Etat.pomoPause && Etat.minuteurFin > 0, "Pomodoro non lancé")
            p.clicked(); verifier(Etat.pomodoro && Etat.pomoPause, "étape suivante : pas en pause")
            Etat.arreterMinuteur(); verifier(!Etat.pomodoro && Etat.minuteurFin === 0, "non arrêté")
            Qt.quit()""", notify_send="exit 0")

    def test_meteo_estimee_et_ville(self):
        journal = self.jouer("meteo", """
            if (test.etape > 0) { if (test.etape++ > 4) Qt.quit(); return }
            if (Etat.meteo.temp === undefined) return
            const t = textes(vue), v = trouver(vue, "nc-controle-ville")
            verifier(t.indexOf("Lyon (estimée)") >= 0 && t.indexOf("Averses") >= 0, t)
            verifier(v.visible, "« Choisir ma ville » absent alors que la ville est estimée")
            v.clicked(); test.etape++""", reglages="ILE_METEO=oui\n", qs="exit 0",
                             nc_meteo="""echo '{"temp": 12, "ville": "Lyon", "estimee": true, "code": 80, "texte": "Averses", "icone": "rainy", "ressenti": 10, "min": 8, "max": 14, "heures": [], "jours": [{"jour": "Aujourd\\u0027hui", "min": 8, "max": 14, "icone": "rainy"}, {"jour": "mar.", "min": 7, "max": 13, "icone": "cloud"}]}'""")
        self.assertIn("ipc call ile reglagesChercher Ville de la météo", journal)

    def test_modes_la_page_s_ouvre_meme_coupee_et_sans_mode(self):
        self.jouer("concentration", """
            if (test.etape === 0) {
                verifier(Etat.vues.indexOf("concentration") < 0, "page des modes là sans l'avoir demandée : " + Etat.vues)
                trouver(vue, "nc-controle-modes").clicked(); test.etape++
            } else if (test.etape === 1) {
                verifier(Etat.ecranOuvert === "T" && Etat.vueActive === "concentration" && !Etat.controleOuvert, "page des modes : " + Etat.vueActive)
                Etat.fermer(); test.etape++
            } else { verifier(Etat.vues.indexOf("concentration") < 0, "la page reste après la fermeture"); Qt.quit() }""")

    def test_systeme_mode_graphique_et_disposition(self):
        journal = self.jouer("systeme", """
            const g = trouver(vue, "nc-mode-graphique"), k = trouver(vue, "nc-controle-disposition")
            if (test.etape === 0) {
                if (!g.visible || !k.visible) return
                const t = textes(vue)
                verifier(t.indexOf("Mode graphique : Hybride") >= 0 && t.indexOf("Disposition du clavier : Anglais (US)") >= 0, t)
                k.clicked(); test.etape++
            } else if (test.etape++ === 5) { g.clicked(); verifier(!Etat.controleOuvert, "le Centre cache la carte de confirmation") }
            else if (ModeGraphique.demande) Qt.quit()""",
                             nc_gpu_mode="""echo '{"mode": "hybride", "methode": "bios", "bios_direct": true, "carte_ecran": "", "pilote_nvidia": true}'""",
                             nc_ile_etat='[ "$1" = systeme ] && printf "%s\\n" cpu=3 "clavier_disposition=Anglais (US)" clavier_nb=2',
                             nc_touches="exit 0")
        self.assertIn("nc-touches disposition\n", journal)


class Source(unittest.TestCase):
    """Garde-fous lus dans le source."""
    @classmethod
    def setUpClass(cls):
        cls.src = (QML / "ControleOutils.qml").read_text(encoding="utf-8")

    def test_fenetres_masquer_fermer_tout(self):
        for action in ('vue.fenetre("aller"', 'vue.fenetre("basculer"', 'vue.fenetre("fermer"', '"tout-masquer"]', '"tout-afficher"]'):
            self.assertIn(action, self.src)

    def test_protection_chemin_reverifie_avant_sudo(self):
        self.assertNotIn("/usr/local/bin", self.src)
        self.assertRegex(self.src, r'onClicked: if \(/\^.*nc-limite-charge\$/\.test\(Etat\.limiteBin\)\)\n\s*Etat\.inverser\("protection", \["sudo", "-n"')

    def test_ciel_en_anglais_pour_chaque_code_de_nc_meteo(self):
        table = re.search(r"readonly property var ciel: \(\{(.*?)\}\)", self.src, re.S).group(1)
        codes = set(re.findall(r"(\d+):", (he.REPO / "home/.local/bin/nc-meteo").read_text(encoding="utf-8").split("CIEL", 1)[1].split("}", 1)[0]))
        self.assertTrue(codes)
        self.assertEqual(codes - set(re.findall(r"(\d+):", table)), set())


if __name__ == "__main__":
    unittest.main()
