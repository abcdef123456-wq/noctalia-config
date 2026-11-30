"""Île Émail sur une seule ligne (décisions du 24/11, docs/superpowers/specs/2026-11-25-refonte-ile-lanceur-goutte-decisions.md,
points 2 à 4) : au repos, une ligne à la hauteur des pastilles de la barre (pochette, titre, lecture / pause) ; le volume
remplace un instant ce contenu puis le rend ; au survol, l'île grandit un peu (loupe, progression du morceau) et se replie
quand le curseur sort, sans ouvrir les pages ni la recherche avec le réglage par défaut « oui ».
Les essais de comportement tournent hors écran dans une copie de l'île (outils/rendu-ile.py), jamais à l'écran."""
from tests import _isolation  # noqa: F401  (HOME, XDG_*, langue : avant tout le reste)
import importlib.util
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

DEPOT = Path(__file__).resolve().parents[1]
QML = DEPOT / "home/.config/quickshell/nc-ile"


def charger_rendu():
    spec = importlib.util.spec_from_file_location("rendu_ile_une_ligne", DEPOT / "outils/rendu-ile.py")
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


# Pilote : des étapes à heure fixe, chacune note l'île (taille, contenu, ouverte ou non) dans le journal
ETAPES = """
    var f = vs.instances[0], i = f.ilot, k = i.children, c = null, s = null
    for (var n = 0; n < k.length; n++) {
        if (k[n].largeur !== undefined && k[n].actif !== undefined) c = k[n]
        if (k[n].largeurEnPlus !== undefined) s = k[n]
    }
    function note(nom) {
        console.log("ETAPE " + JSON.stringify({ nom: nom, h: i.height, w: i.width, ligne: f.ligne, mode: c.mode,
            ouverte: Etat.ecranOuvert, recherche: Etat.recherche, survol: s.opacity, loupe: s.surLoupe(i.width - 20, f.ligne / 2),
            ancre: f._ancreGestes, largeur: c.largeur, ecran: f.modelData.width }))
    }
    function plus(ms, fn) { Qt.createQmlObject('import QtQuick; Timer { interval: ' + ms + '; running: true }', racine).triggered.connect(fn) }
    note("repos")
    f.survolTenu = true
    note("survol-tout-de-suite")
    plus(1300, function() { note("survol") })
    plus(1400, function() { f.survolTenu = false; note("sortie-tout-de-suite") })
    plus(2600, function() { note("replie"); Etat.pret = true; Etat.activite("volume", 900) })
    plus(2700, function() { note("volume") })
    plus(4200, function() { note("apres-volume") })
"""


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class UneLigne(unittest.TestCase):
    def setUp(self):
        self.t = Path(tempfile.mkdtemp(prefix="nct-ligne-"))
        self.addCleanup(shutil.rmtree, str(self.t), True)

    def etapes(self, reglages):
        m = charger_rendu()
        m.ACTIONS["musique"] = ETAPES
        m.ATTENTE = 4600
        conf = self.t / "reglages.conf"
        conf.write_text(reglages)
        png, journal = m.rendre("musique", str(self.t), str(conf), None)
        self.assertIsNotNone(png, journal[-1500:])
        e = {d["nom"]: d for d in (json.loads(x) for x in re.findall(r"ETAPE (\{.*?\})\n", journal))}
        self.assertEqual(len(e), 7, journal[-1500:])
        return e

    def test_repos_survol_et_volume(self):
        e = self.etapes("")
        repos = e["repos"]
        # au repos : une ligne de la barre de base (30), la musique dedans
        self.assertEqual(repos["ligne"], 30)
        self.assertEqual(repos["h"], 30)
        self.assertEqual(repos["mode"], "musique")
        self.assertFalse(repos["loupe"], "la loupe n'existe pas hors survol")
        # ancre de la goutte (plugin nc-gestes) : la ligne au repos, centrée, puis l'émail dont la goutte est faite
        # (surface de la pilule, accent) ; le survol ne la change pas
        self.assertEqual(repos["ancre"].split()[1:5], ["%d" % round((repos["ecran"] - repos["largeur"]) / 2), "9", "%d" % round(repos["largeur"]), "30"])
        self.assertRegex(" ".join(repos["ancre"].split()[5:]), r"^#[0-9a-f]{6} #[0-9a-f]{6}$")
        self.assertEqual(e["survol"]["ancre"], repos["ancre"])
        # survol : l'île grandit un peu (progression dessous, loupe au bout de la ligne), avec ses ressorts
        self.assertLess(e["survol-tout-de-suite"]["h"], 40, "le ressort part de la ligne, pas d'un saut")
        s = e["survol"]
        self.assertGreater(s["h"], repos["h"] + 20)
        self.assertLess(s["h"], 90, "un peu plus grande, pas une page")
        self.assertGreater(s["w"], repos["w"] + 30)
        self.assertEqual(s["survol"], 1)
        self.assertTrue(s["loupe"], "la loupe est au bout de la ligne")
        # le survol seul n'ouvre rien : ni les pages ni la recherche
        for nom in ("survol-tout-de-suite", "survol", "replie"):
            self.assertEqual(e[nom]["ouverte"], "", nom)
            self.assertFalse(e[nom]["recherche"], nom)
        # sortie : l'île se replie sur sa ligne
        self.assertEqual(e["replie"]["h"], 30)
        self.assertAlmostEqual(e["replie"]["w"], repos["w"], delta=0.5)
        self.assertEqual(e["replie"]["survol"], 0)
        # le volume remplace la musique un instant, sur la même ligne, puis la rend
        self.assertEqual(e["volume"]["mode"], "volume")
        self.assertEqual(e["volume"]["h"], 30)
        self.assertEqual(e["apres-volume"]["mode"], "musique")
        self.assertEqual(e["apres-volume"]["h"], 30)

    def test_ligne_de_la_barre_et_aucune_animation(self):
        """ILE_LIGNE (nc-reglages, pastilles de la barre du haut) donne la hauteur au repos ; sans animation pour cet
        écran (ILE_ANIM_ECRANS … :aucun), le survol agrandit et replie l'île tout de suite, sans ressort."""
        e = self.etapes("ILE_LIGNE=34\nILE_ANIM_ECRANS=ecran-rendu:aucun\n")
        self.assertEqual(e["repos"]["ligne"], 34)
        self.assertEqual(e["repos"]["h"], 34)
        self.assertEqual(e["repos"]["ancre"].split()[4], "34", e["repos"]["ancre"])
        self.assertGreater(e["survol-tout-de-suite"]["h"], 34 + 20)
        self.assertEqual(e["survol-tout-de-suite"]["survol"], 1)
        self.assertEqual(e["sortie-tout-de-suite"]["h"], 34)
        self.assertEqual(e["volume"]["h"], 34)

    def test_la_bande_garde_30(self):
        e = self.etapes("ILE_LIGNE=34\nILE_BANDE=oui\n")
        self.assertEqual(e["repos"]["h"], 30)


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class Clic(unittest.TestCase):
    """Vrais événements Qt et IPC dans une copie hors écran ; seul le grab du compositeur est observé par un faux."""

    def jouer(self, scenario, bloquer_page=False):
        m = charger_rendu()
        m.PILOTE = """
    TestCase { id: souris; name: "Survol"; when: false }
    Process {
        id: demande
        property bool finie: false
        property bool retenue: false
        property int code: -1
        stdout: SplitParser { onRead: ligne => { if (ligne === "retenue") demande.retenue = true } }
        onExited: code => { demande.code = code; demande.finie = true }
    }
    function verifier(ok, message) {
        if (!ok) { console.error(message); Qt.exit(2); throw new Error(message) }
    }
    function attendre(fn, message) {
        for (var n = 0; n < 200 && !fn(); n++) souris.wait(10)
        verifier(fn(), message)
    }
    function appeler(args) {
        demande.finie = false; demande.retenue = false
        demande.command = [Quickshell.env("HOME") + "/.local/bin/ipc-essai"].concat(args)
        demande.running = true
    }
    Timer {
        interval: 1500; running: true
        onTriggered: {
            var f = vs.instances[0], i = f.ilot, prise = f.priseObservee
            function entrer() { souris.mouseMove(i, i.width / 2, f.ligne / 2) }
            function sortir() { souris.mouseMove(f.cible, 5, 650) }
            function apercu() {
                entrer()
                attendre(() => f.ouverte, "le survol n'ouvre pas l'île")
                verifier(f.ouverteParSurvol, "ouverture non passive")
            }
            SCENARIO
            console.log("SCENARIO termine")
            Qt.quit()
        }
    }
    Timer { interval: 15000; running: true; onTriggered: Qt.exit(9) }
""".replace("SCENARIO", scenario, 1)
        with tempfile.TemporaryDirectory(prefix="nct-clic-") as d:
            root = Path(d)
            conf = root / "reglages.conf"
            conf.write_text("ILE_SURVOL=ouvrir\nILE_ANIM_ECRANS=ecran-rendu:aucun\n")
            q = m.preparer(root, "musique", str(conf), None)
            # La liaison active et le Timer de production restent intacts ; aucun compositeur réel n'est contacté.
            ile = q / "Ile.qml"
            ile.write_text(ile.read_text().replace("id: fen\n", "id: fen\n    readonly property var priseObservee: observationPrise\n", 1)
                           .replace("HyprlandFocusGrab {", """QtObject {
        id: observationPrise
        property var windows
        property int demarrages: 0
        signal cleared()
        onActiveChanged: if (active) demarrages++
""", 1).replace("        active: fen.", "        property bool active: fen.", 1))
            shell = q / "shell.qml"
            shell.write_text(shell.read_text().replace("import QtQuick\n", "import QtQuick\nimport QtTest\n", 1))
            script = root / "home/.local/bin/ipc-essai"
            script.write_text('#!/bin/sh\n'
                              'if [ -e "$HOME/bloquer-page" ]; then\n'
                              '  echo retenue\n'
                              '  while [ -e "$HOME/bloquer-page" ]; do sleep 0.01; done\n'
                              'fi\n'
                              'exec "$NCR_QS" -p "$NCR_SHELL" ipc call ile "$@"\n')
            script.chmod(0o755)
            if bloquer_page:
                (root / "home/bloquer-page").touch()
            env = m.environnement(root, root / "capture.png")
            env.update(NCR_QS=_isolation.vrai("qs"), NCR_SHELL=str(shell))
            r = subprocess.run(["qs", "--no-color", "-p", str(shell)], env=env, text=True,
                               capture_output=True, timeout=25, stdin=subprocess.DEVNULL)
            journal = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, journal)
            self.assertIn("SCENARIO termine", journal)
            for erreur in ("ReferenceError", "TypeError", "is not a type", "Binding loop"):
                self.assertNotIn(erreur, journal)

    def test_apercu_passif_sortie_retour_et_clic_explicite(self):
        self.jouer("""
            entrer()
            souris.wait(80)
            verifier(!f.ouverte, "ouverture avant le délai d'agrandissement")
            attendre(() => f.survolTenu, "pas d'agrandissement")
            souris.wait(100)
            verifier(!f.ouverte, "ouverture avant le délai des pages")
            attendre(() => f.ouverte, "pas de pages au survol")
            souris.wait(180)
            verifier(f.ouverteParSurvol && !prise.active && prise.demarrages === 0,
                     "le survol a démarré un grab et pris le clavier")
            // Changement automatique : ce n'est pas une interaction.
            Etat.vueNom = "centre"
            sortir(); souris.wait(180); entrer(); souris.wait(450)
            verifier(f.ouverte && f.ouverteParSurvol, "le retour n'annule pas le repli")
            sortir()
            attendre(() => !f.ouverte, "l'aperçu ne se replie pas après la sortie")
            verifier(prise.demarrages === 0, "grab démarré pendant un aperçu")
            apercu()
            souris.mouseClick(i, 5, 5, Qt.LeftButton)
            verifier(!f.ouverteParSurvol, "le clic intérieur ne reprend pas la main")
            attendre(() => prise.active, "le clic intérieur ne prend pas le focus")
            sortir(); souris.wait(450)
            verifier(f.ouverte, "l'île cliquée se replie encore au survol")
            souris.keyClick(Qt.Key_Escape)
            verifier(!f.ouverte && !prise.active, "Échap ne ferme pas l'île cliquée")
            entrer(); souris.mouseClick(i, 5, 5, Qt.LeftButton)
            attendre(() => prise.active, "l'ouverture au clic ne prend pas le focus")
            souris.keyClick(Qt.Key_Escape)
            verifier(!f.ouverte && !prise.active, "Échap ne ferme pas l'ouverture explicite")
        """)

    def test_clic_loupe_a_cheval_sur_le_delai_et_rearmement(self):
        self.jouer("""
            entrer()
            attendre(() => f.survolTenu, "pas de loupe")
            souris.wait(160)
            souris.mousePress(i, i.width - 20, f.ligne / 2, Qt.LeftButton)
            souris.wait(180)
            verifier(!f.ouverte, "l'ouverture coupe le clic commencé sur la loupe")
            souris.mouseRelease(i, i.width - 20, f.ligne / 2, Qt.LeftButton)
            attendre(() => f.recherche, "le relâchement sur la loupe n'ouvre pas la recherche")
            souris.wait(450)
            verifier(f.recherche && !f.ouverteParSurvol, "la recherche est traitée comme un aperçu")
            // Le vrai fond de recherche ferme au clic extérieur, sans compositeur.
            souris.mouseClick(f.cible, 5, 650, Qt.LeftButton)
            verifier(!f.ouverte, "le clic extérieur ne ferme pas la recherche")
            sortir(); entrer()
            attendre(() => f.survolTenu, "pas de survol après la recherche")
            souris.wait(160)
            souris.mousePress(i, i.width / 2, f.ligne / 2, Qt.RightButton)
            souris.wait(180)
            verifier(!f.ouverte, "le clic droit est coupé")
            souris.mouseRelease(i, i.width / 2, f.ligne / 2, Qt.RightButton)
            verifier(!f.ouverte && !f.recherche, "le clic droit ouvre une page")
            attendre(() => f.ouverte, "le survol n'est pas réarmé après le clic droit")
            verifier(f.ouverteParSurvol, "le survol réarmé n'est plus passif")
        """)

    def test_ipc_page_et_page_ou_annulent_le_repli(self):
        for arguments in (["page", "son"], ["pageOu", "inexistante", "son"]):
            with self.subTest(arguments=arguments):
                self.jouer("""
            apercu()
            verifier(Etat.vueActive !== "son", "la page Son est déjà affichée")
            appeler(ARGS)
            attendre(() => demande.retenue, "le processus IPC n'est pas retenu")
            sortir(); souris.wait(80)
            verifier(f.ouverteParSurvol && !demande.finie, "la demande n'est pas en attente")
            Quickshell.execDetached(["rm", "-f", Quickshell.env("HOME") + "/bloquer-page"])
            attendre(() => demande.finie, "l'IPC ne finit pas")
            verifier(demande.code === 0 && Etat.vueActive === "son", "l'IPC n'affiche pas Son")
            souris.wait(450)
            verifier(f.ouverte && !f.ouverteParSurvol && prise.active, "le repli ferme la page demandée")
            souris.keyClick(Qt.Key_Escape)
            verifier(!f.ouverte, "Échap ne ferme pas la page demandée")
        """.replace("ARGS", json.dumps(arguments)), bloquer_page=True)


class Source(unittest.TestCase):
    def setUp(self):
        self.ile = (QML / "Ile.qml").read_text(encoding="utf-8")
        self.survol = (QML / "SurvolIle.qml").read_text(encoding="utf-8")

    def test_surface_assez_haute_au_survol(self):
        # La progression dépasse la bande de 56 px : la surface grandit comme pour une bannière.
        self.assertIn("readonly property bool grandeVoulue: ouverte || banniere || enCarte || hauteurSurvol > 0", self.ile)

    def test_fondu_du_survol_suit_mouvement(self):
        self.assertIn("Behavior on opacity { enabled: s.mouv.actif; NumberAnimation { duration: s.mouv.dureeCourte", self.survol)
        self.assertIn("mouv: fen.mouv", self.ile)
        # rien d'image par image : ni Timer rapide, ni animation sans fin
        self.assertNotIn("Animation.Infinite", self.survol)
        self.assertEqual(re.findall(r"interval: (\d+)", self.survol), ["1000"])

    def test_email_par_les_couleurs_du_theme(self):
        couleurs = (QML / "Couleurs.qml").read_text(encoding="utf-8")
        self.assertIn("readonly property color emailLumiere:", couleurs)
        self.assertIn("readonly property color emailReflet: Qt.tint(fond,", couleurs)
        self.assertIn("GradientStop { position: 0.46; color: Couleurs.emailReflet }", self.ile)
        self.assertIn("opacity: fen.ouverte ? 0 : 1", self.ile)     # pages ouvertes : leur fond d'avant


if __name__ == "__main__":
    unittest.main()
