"""Île Émail sur une seule ligne (décisions du 24/11, docs/superpowers/specs/2026-11-25-refonte-ile-lanceur-goutte-decisions.md,
points 2 à 4) : au repos, une ligne à la hauteur des pastilles de la barre (pochette, titre, lecture / pause) ; le volume
remplace un instant ce contenu puis le rend ; au survol, l'île grandit un peu (loupe, progression du morceau) et se replie
quand le curseur sort, sans ouvrir les pages ni la recherche avec le réglage par défaut « oui ».
Les essais de comportement tournent hors écran dans une copie de l'île (outils/rendu-ile.py), jamais à l'écran."""
from tests import _isolation  # noqa: F401  (HOME, XDG_*, langue : avant tout le reste)
from contextlib import contextmanager
import importlib.util
import json
from pathlib import Path
import re
import shutil
import subprocess
import socket
import tempfile
import sys
import threading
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


@contextmanager
def compositeur_factice(root):
    """Socket2 réel de Quickshell, mais événements uniquement à la demande du pilote Qt."""
    dossier = root / "run/hypr/faux_0_1"
    dossier.mkdir(parents=True)
    arret, connecte = threading.Event(), threading.Event()
    with socket.socket(socket.AF_UNIX) as flux, socket.socket(socket.AF_UNIX) as requetes:
        for s, nom in ((flux, ".socket2.sock"), (requetes, ".socket.sock")):
            s.bind(str(dossier / nom))
            s.listen()
            s.settimeout(0.1)
        clients = []

        def servir_flux():
            while not arret.is_set():
                try:
                    c, _ = flux.accept()
                except socket.timeout:
                    continue
                clients.append(c)
                connecte.set()
                return

        def servir_requetes():
            while not arret.is_set():
                try:
                    c, _ = requetes.accept()
                except socket.timeout:
                    continue
                with c:
                    c.settimeout(2)
                    c.recv(4096)
                    c.sendall(b"[]")

        fils = [threading.Thread(target=f, daemon=True) for f in (servir_flux, servir_requetes)]
        for f in fils:
            f.start()
        try:
            yield dossier
        finally:
            arret.set()
            for f in fils:
                f.join(timeout=3)
            for c in clients:
                c.close()


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class SurvolOuvrir(unittest.TestCase):
    """Pointeur Qt et IPC pilotés ; grab factice et Hyprland isolé (sockets factices)."""

    def jouer(self, scenario, bloquer_page=False):
        m = charger_rendu()
        sans_couche = m.sans_couche
        # Conserver l'expression de production : le rendu enlève normalement toute propriété layer-shell.
        m.sans_couche = lambda texte: sans_couche(texte.replace(
            "WlrLayershell.keyboardFocus:", "readonly property var modeClavier:"))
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
            function clavier(mode) { verifier(f.modeClavier === mode, "interactivité clavier incorrecte : " + f.modeClavier) }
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
            shell.write_text(shell.read_text().replace("import QtQuick\n", "import QtQuick\nimport QtTest\nimport Quickshell.Wayland\n", 1))
            script = root / "home/.local/bin/ipc-essai"
            script.write_text("#!" + sys.executable + "\n" + """
import os, sys, time
if os.path.exists(os.environ["HOME"] + "/bloquer-page"):
    print("retenue", flush=True)
    while os.path.exists(os.environ["HOME"] + "/bloquer-page"):
        time.sleep(0.01)
os.execv(os.environ["NCR_QS"], [os.environ["NCR_QS"], "-p", os.environ["NCR_SHELL"], "ipc", "call", "ile"] + sys.argv[1:])
""")
            script.chmod(0o755)
            if bloquer_page:
                (root / "home/bloquer-page").touch()
            env = m.environnement(root, root / "capture.png")
            # Comme Fedora : console.log est coupé par défaut, l'option qs doit réactiver ce canal.
            journal_qt = root / "qtlogging.ini"
            journal_qt.write_text("[Rules]\n*.debug=false\n")
            env.update(NCR_QS=_isolation.vrai("qs"), NCR_SHELL=str(shell), QT_LOGGING_CONF=str(journal_qt),
                       HYPRLAND_INSTANCE_SIGNATURE="faux_0_1")
            with compositeur_factice(root) as hypr:
                env["NCR_SOCKET"] = str(hypr / ".socket.sock")
                r = subprocess.run(["qs", "--no-color", "--log-rules", "qml.debug=true", "-p", str(shell)],
                                   env=env, text=True, capture_output=True, timeout=25, stdin=subprocess.DEVNULL)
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
            clavier(WlrKeyboardFocus.None)
            souris.mouseMove(i, i.width / 2 + 2, f.ligne / 2 + 2)
            clavier(WlrKeyboardFocus.None)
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
            clavier(WlrKeyboardFocus.OnDemand)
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
            clavier(WlrKeyboardFocus.Exclusive)
            // Le vrai fond de recherche ferme au clic extérieur, sans compositeur.
            souris.mouseClick(f.cible, 5, 650, Qt.LeftButton)
            verifier(!f.ouverte, "le clic extérieur ne ferme pas la recherche")
            clavier(WlrKeyboardFocus.None)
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

# Clic sur la pilule au repos (sans musique) : son contenu d'avant (l'heure), puis le lanceur, jamais une page
CLIC_REPOS = """
    var f = vs.instances[0], i = f.ilot, k = i.children, c = null
    for (var n = 0; n < k.length; n++) if (k[n].largeur !== undefined && k[n].actif !== undefined) c = k[n]
    var heure = c.actif.children.some(function(x) { return x.visible && x.text === Etat.heure })
    f.clicPilule()
    Qt.createQmlObject('import QtQuick; Timer { interval: 1200; running: true }', racine).triggered.connect(function() {
        console.log("ETAPE " + JSON.stringify({ nom: "clic-repos", mode: c.mode, heure: heure, ouverte: Etat.ecranOuvert,
                                               recherche: Etat.recherche }))
    })
"""
# Clic sur la ligne musique : la page Musique si elle est affichée, sinon (lecteur factice sans « raise ») le lanceur
CLIC_MUSIQUE = """
    var f = vs.instances[0]
    f.clicPilule()
    Qt.createQmlObject('import QtQuick; Timer { interval: 1200; running: true }', racine).triggered.connect(function() {
        console.log("ETAPE " + JSON.stringify({ nom: "clic-musique", ouverte: Etat.ecranOuvert, recherche: Etat.recherche, vue: Etat.vueActive }))
    })
"""

# Appel déjà en cours : pendant les cinq secondes de « Micro coupé », le clic garde la même destination que l'appel.
CLIC_APPEL_MUET = """
    var f = vs.instances[0], i = f.ilot
    var souris = Qt.createQmlObject('import QtTest; TestCase { name: "Souris"; when: false }', f.cible)
    Appel.enCours = true
    Etat.pret = true
    Etat.activite("appel-muet", 5000)
    Qt.createQmlObject('import QtQuick; Timer { interval: 1200; running: true }', racine).triggered.connect(function() {
        var c = i.children.find(x => x.largeur !== undefined && x.actif !== undefined)
        var mode = c.mode
        souris.mousePress(i, 24, f.ligne / 2, Qt.LeftButton, Qt.NoModifier, 0)
        souris.mouseRelease(i, 24, f.ligne / 2, Qt.LeftButton, Qt.NoModifier, 0)
        console.log("ETAPE " + JSON.stringify({ nom: "clic-appel-muet", mode: mode, ouverte: Etat.ecranOuvert,
                                               recherche: Etat.recherche, vue: Etat.vueActive }))
    })
"""

# Deux clics au même point de l'écran : le second tombe sur le fond, pas sur la bulle qui vient de partir.
DOUBLE_CLIC_BULLE = """
    var f = vs.instances[0], i = f.ilot
    var souris = Qt.createQmlObject('import QtTest; TestCase { name: "Souris"; when: false }', f.cible)
    Etat.lancerMinuteur(5)
    Qt.createQmlObject('import QtQuick; Timer { interval: 1200; running: true }', racine).triggered.connect(function() {
        var b = f.cible.children.find(x => x.minuteur !== undefined && x.agent !== undefined)
        var p = b.mapToItem(f.cible, b.width - 2, b.height / 2)
        function clic() {
            souris.mousePress(f.cible, p.x, p.y, Qt.LeftButton, Qt.NoModifier, 0)
            souris.mouseRelease(f.cible, p.x, p.y, Qt.LeftButton, Qt.NoModifier, 0)
        }
        function note(nom) {
            console.log("ETAPE " + JSON.stringify({ nom: nom, ouverte: Etat.ecranOuvert, recherche: Etat.recherche }))
        }
        console.log("ETAPE " + JSON.stringify({ nom: "bulle", visible: b.montre && b.visible, musique: Etat.aMusique,
                                               minuteur: Etat.minuteurFin > 0, page: Etat.vues.indexOf("minuteur") >= 0 }))
        clic()
        note("premier-clic")
        // repère de l'appui : par rapport au milieu de la surface (centrée sur l'écran), donc le même point de l'écran
        // quand la surface s'élargit ; le rendu hors écran ne peut pas élargir la fenêtre, d'où cette vérification directe
        console.log("ETAPE " + JSON.stringify({ nom: "repere", x: f.appuiP.x, attendu: p.x - f.width / 2, y: f.appuiP.y, attenduY: p.y }))
        var local = i.mapFromItem(f.cible, p.x, p.y)
        console.log("ETAPE " + JSON.stringify({ nom: "second-clic-sur-fond", horsIle: local.x >= i.width }))
        clic()
        note("second-clic")
        // second clic plus lent (150 ms, encore dans le délai de double-clic), puis un clic ailleurs dans ce même délai :
        // le premier reste sans effet, le second ferme
        Qt.createQmlObject('import QtQuick; Timer { interval: 150; running: true }', racine).triggered.connect(function() {
            clic()
            note("second-clic-tardif")
            souris.mouseClick(f.cible, 5, 600, Qt.LeftButton, Qt.NoModifier, 0)
            note("clic-exterieur")
        })
    })
"""
# Lanceur ouvert au clavier (Super + R) : un clic ailleurs le ferme tout de suite, même dans le délai de double-clic
SUPER_R_CLIC = """
    var f = vs.instances[0]
    var souris = Qt.createQmlObject('import QtTest; TestCase { name: "Souris"; when: false }', f.cible)
    // comme l'état « recherche » d'outils/rendu-ile.py : nom est l'écran de rendu
    Qt.createQmlObject('import QtQuick; Timer { interval: 1200; running: true }', racine).triggered.connect(function() {
        Etat.chercher(nom)
        console.log("ETAPE " + JSON.stringify({ nom: "ouvert", ouverte: Etat.ecranOuvert, recherche: f.recherche }))
        Qt.createQmlObject('import QtQuick; Timer { interval: 150; running: true }', racine).triggered.connect(function() {
            souris.mouseClick(f.cible, 5, 600, Qt.LeftButton, Qt.NoModifier, 0)
            console.log("ETAPE " + JSON.stringify({ nom: "clic-exterieur", ouverte: Etat.ecranOuvert, recherche: Etat.recherche }))
        })
    })
"""


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class Clic(unittest.TestCase):
    """Théo, 26/11 : un clic sur l'île n'ouvre plus le centre de contrôle (il sera refait à part). Au repos : le lanceur ;
    le contenu de la pilule ne change pas."""
    def setUp(self):
        self.t = Path(tempfile.mkdtemp(prefix="nct-repos-"))
        self.addCleanup(shutil.rmtree, str(self.t), True)

    def etapes(self, etat, pilote, attente, reglages=""):
        m = charger_rendu()
        m.ACTIONS[etat] = pilote
        m.ATTENTE = attente
        conf = self.t / "reglages.conf"
        conf.write_text(reglages)
        png, journal = m.rendre(etat, str(self.t), str(conf), None)
        self.assertIsNotNone(png, journal[-1500:])
        return {d["nom"]: d for d in (json.loads(x) for x in re.findall(r"ETAPE (\{.*?\})\n", journal))}, journal

    def test_clic_au_repos_ouvre_le_lanceur(self):
        e, journal = self.etapes("fermee", CLIC_REPOS, 1600)
        c = e["clic-repos"]
        self.assertEqual(c["mode"], "repos", journal[-1500:])
        self.assertTrue(c["heure"], "l'heure reste dans la pilule au repos")
        self.assertNotEqual(c["ouverte"], "")
        self.assertTrue(c["recherche"], c)

    def test_clic_musique_page_si_affichee_sinon_lanceur(self):
        e, journal = self.etapes("musique", CLIC_MUSIQUE, 1600)
        self.assertEqual(e["clic-musique"]["vue"], "musique", journal[-1500:])
        self.assertFalse(e["clic-musique"]["recherche"])
        self.assertNotEqual(e["clic-musique"]["ouverte"], "")
        e, journal = self.etapes("musique", CLIC_MUSIQUE, 1600, "ILE_PAGE_MUSIQUE=non\n")
        self.assertTrue(e["clic-musique"]["recherche"], journal[-1500:])

    def test_clic_appel_muet_page_si_affichee_sinon_lanceur(self):
        for page in ("oui", "non"):
            with self.subTest(page_appel=page):
                e, journal = self.etapes("fermee", CLIC_APPEL_MUET, 1800, f"ILE_PAGE_APPEL={page}\n")
                c = e["clic-appel-muet"]
                self.assertEqual(c["mode"], "appel-muet", journal[-1500:])
                self.assertNotEqual(c["ouverte"], "")
                self.assertEqual(c["recherche"], page == "non", c)
                if page == "oui":
                    self.assertEqual(c["vue"], "appel", c)

    def test_double_clic_bulle_sans_page_minuteur_garde_le_lanceur(self):
        e, journal = self.etapes("musique", DOUBLE_CLIC_BULLE, 1900, "ILE_PAGE_MINUTEUR=non\n")
        self.assertEqual(e["bulle"], {"nom": "bulle", "visible": True, "musique": True, "minuteur": True, "page": False},
                         journal[-1500:])
        self.assertTrue(e["second-clic-sur-fond"]["horsIle"], "le second clic doit atteindre le fond pendant l'élargissement")
        r = e["repere"]
        # QTest envoie des positions entières : à un pixel près
        self.assertAlmostEqual(r["x"], r["attendu"], delta=1, msg="appui noté par rapport au milieu de la surface")
        self.assertAlmostEqual(r["y"], r["attenduY"], delta=1)
        for nom in ("premier-clic", "second-clic", "second-clic-tardif"):
            self.assertNotEqual(e[nom]["ouverte"], "", nom)
            self.assertTrue(e[nom]["recherche"], nom)
        self.assertEqual(e["clic-exterieur"]["ouverte"], "", "un clic ailleurs ferme, même dans le délai de double-clic")
        self.assertFalse(e["clic-exterieur"]["recherche"])

    def test_clic_ailleurs_apres_super_r_ferme_tout_de_suite(self):
        e, journal = self.etapes("musique", SUPER_R_CLIC, 1800)
        self.assertTrue(e["ouvert"]["ouverte"] and e["ouvert"]["recherche"], journal[-1500:])
        self.assertEqual(e["clic-exterieur"]["ouverte"], "", journal[-1500:])
        self.assertFalse(e["clic-exterieur"]["recherche"])


class Source(unittest.TestCase):
    def setUp(self):
        self.ile = (QML / "Ile.qml").read_text(encoding="utf-8")
        self.survol = (QML / "SurvolIle.qml").read_text(encoding="utf-8")

    def test_le_clic_n_ouvre_plus_le_centre_de_controle(self):
        clic = self.ile[self.ile.index("onClicked: e => e.button === Qt.RightButton"):self.ile.index("onWheel: w => Etat.reglerVolume")]
        self.assertNotRegex(clic, r"\bEtat\.basculer\(")
        bulle = self.ile[self.ile.index("id: bulle"):self.ile.index("Contour de l'île ouverte")]
        self.assertNotRegex(bulle, r"\bEtat\.basculer\(", "la bulle n'ouvre pas le centre de contrôle")
        self.assertIn("(Agents.ouvrirAttente(fen.modelData.name) || fen.clicPilule())", clic)
        f = self.ile[self.ile.index("function clicPilule()"):]
        f = f[:f.index("\n    }\n")]
        self.assertNotIn("basculer", f)
        self.assertIn("Etat.chercher(modelData.name)", f)
        # Super + C et l'IPC « ouvrir » / « page » restent, en attendant le panneau de #60
        shell = (QML / "shell.qml").read_text(encoding="utf-8")
        self.assertIn("function basculer(): void { Etat.basculer(", shell)
        self.assertIn("function page(nom: string): void {", shell)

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
