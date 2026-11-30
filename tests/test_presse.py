"""Presse-papiers de l'île : capture (nc-presse-capture avec un faux wl-paste : secrets exclus, texte, image privée),
historique gardé d'une session à l'autre et borné (50 textes, 12 images), épinglés, recherche, filtres, suppression,
clavier, recopie et collage brut (faux wl-copy et hyprctl). HOME et XDG_STATE_HOME isolés."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import textwrap
import unittest

REPO = Path(__file__).resolve().parents[1]
QML = REPO / "home/.config/quickshell/nc-ile"
BIN = REPO / "home/.local/bin"
CAPTURE = BIN / "nc-presse-capture"
PNG = b"\x89PNG\r\n\x1a\n" + b"\x00" * 1200

FAUX_WL_PASTE = """#!/bin/sh
# La sélection courante peut changer après l'événement livré sur stdin.
case "$1" in
  --list-types) printf '%s\\n' "$NC_TEST_TYPES" ;;
  -t) if [ "$2" = image/png ]; then cat "$HOME/image.png"; else printf '%s' "$NC_TEST_COURANT"; fi ;;
  --no-newline) printf '%s' "$NC_TEST_COURANT" ;;
esac
"""


class Capture(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.home = Path(self.tmp.name)
        (self.home / "bin").mkdir()
        (self.home / "bin/wl-paste").write_text(FAUX_WL_PASTE)
        (self.home / "bin/wl-paste").chmod(0o755)
        (self.home / "image.png").write_bytes(PNG)

    def capturer(self, types, texte="", state="data", courant="autre sélection", script=CAPTURE):
        # Comme wl-paste --watch sans --type : texte en priorité (text/plain;charset=utf-8, text/plain, text/*), sinon le premier
        offerts = types.split("\n")
        choisi = next((t for t in ("text/plain;charset=utf-8", "text/plain") if t in offerts), None) \
            or next((t for t in offerts if t.startswith("text/") or t in ("UTF8_STRING", "STRING", "TEXT")), offerts[0])
        env = dict(HOME=str(self.home), XDG_STATE_HOME=str(self.home / "state"), NC_ILE_MEMO=str(BIN / "nc-ile-memo"),
                   CLIPBOARD_STATE=state, CLIPBOARD_TYPE=choisi, NC_TEST_TYPES=types, NC_TEST_COURANT=courant,
                   PATH=str(self.home / "bin") + os.pathsep + "/usr/bin:/bin")
        entree = (self.home / "image.png").read_bytes() if choisi == "image/png" else texte.encode("utf-8")
        r = subprocess.run([str(script)], env=env, input=entree, capture_output=True, timeout=10)
        self.assertEqual((r.returncode, r.stderr), (0, b""))
        return r.stdout.decode("utf-8")

    def test_texte_image_et_secrets(self):
        self.assertEqual(self.capturer("text/plain;charset=utf-8\nUTF8_STRING", "bonjour\nle monde"), "T:bonjour\x1fle monde\n")
        self.assertEqual(self.capturer("text/plain\nx-kde-passwordManagerHint", "m0t-de-passe", state="sensitive"), "", "mot de passe exclu")
        self.assertEqual(self.capturer("x-nc-secret\ntext/plain", "secret", state="sensitive"), "")
        # Image copiée d'un navigateur : wl-paste --watch livre le text/html, l'image reste celle gardée
        sortie = self.capturer("image/png\ntext/html", '<img src="https://exemple.fr/a.png">')
        self.assertTrue(sortie.startswith("I:" + str(len(PNG)) + ":"), sortie)
        ident, chemin = sortie.strip().split(":")[2:4]
        self.assertEqual(Path(chemin), self.home / "state/nc/ile/images" / (ident + ".png"))
        self.assertEqual(Path(chemin).stat().st_mode & 0o777, 0o600)
        self.assertEqual(self.capturer("application/x-autre", "\x00\x01binaire"), "", "type inconnu ignoré")
        self.assertTrue(self.capturer("image/png").startswith("I:"), "image seule livrée sur stdin")

    def test_selection_changeante_texte_et_etat_du_meme_evenement(self):
        # L'ancien script vérifie les types de « banal », puis relit le secret OCR devenu courant.
        self.assertEqual(self.capturer("text/plain", "banal", courant="secret OCR"), "T:banal\n")
        # Même si la sélection courante redevient ordinaire, l'événement sensible n'entre jamais dans l'historique.
        self.assertEqual(self.capturer("text/plain", "secret OCR", state="sensitive", courant="banal"), "")
        self.assertEqual(self.capturer("text/plain", "secret OCR", state="", courant="banal"), "",
                         "sans CLIPBOARD_STATE, refuser de deviner la sensibilité")

    def test_retour_chariot_un_seul_separateur(self):
        self.assertEqual(self.capturer("text/plain", "a\r\nb\r\nc"), "T:a\x1fb\x1fc\n")

    def test_meme_image_meme_identifiant(self):
        """Recopier une image la fait recapturer : même contenu, même identifiant, même fichier (une seule entrée)."""
        a, b = self.capturer("image/png"), self.capturer("image/png")
        self.assertEqual(a, b)
        self.assertRegex(a, r"^I:\d+:h[0-9a-f]{32}:")
        (self.home / "image.png").write_bytes(PNG + b"\x01")
        self.assertNotEqual(self.capturer("image/png").split(":")[2], a.split(":")[2], "autre contenu, autre identifiant")
        self.assertEqual(len(list((self.home / "state/nc/ile/images").glob("*.png"))), 2)

    def test_coupe_en_caracteres_jamais_au_milieu_d_un_accent(self):
        # 3999 « a » puis des « é » (2 octets) : la limite de 4 000 octets tomberait au milieu d'un « é »
        texte = "a" * 3999 + "é" * 50
        sortie = self.capturer("text/plain", texte)
        sortie.encode("utf-8")                                   # UTF-8 valide (le test échoue sinon)
        self.assertEqual(sortie, "T:" + "a" * 3999 + "é…\n")  # 4 000 caractères, puis « … » : coupé, et le dit
        sortie = self.capturer("text/plain", "é" * 5000)
        self.assertEqual(sortie, "T:" + "é" * 4000 + "…\n")
        self.assertEqual(self.capturer("text/plain", "é" * 4000), "T:" + "é" * 4000 + "\n", "pile 4 000 : pas coupé, pas de « … »")

    def test_coupe_en_caracteres_sous_dash(self):
        dash = shutil.which("dash")
        if not dash:
            self.skipTest("dash absent")
        env = dict(HOME=str(self.home), XDG_STATE_HOME=str(self.home / "state"), NC_ILE_MEMO=str(BIN / "nc-ile-memo"),
                   CLIPBOARD_STATE="data", NC_TEST_TYPES="text/plain", NC_TEST_COURANT="autre sélection",
                   PATH=str(self.home / "bin") + os.pathsep + "/usr/bin:/bin")
        r = subprocess.run([dash, str(CAPTURE)], env=env, input=("a" * 3999 + "éé").encode(), capture_output=True, timeout=10)
        self.assertEqual(r.stdout.decode("utf-8"), "T:" + "a" * 3999 + "é…\n")


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class Page(unittest.TestCase):
    def executer(self, scenario, memo=None, lignes=(), fichiers=(), wl_paste=None, images_attendues=None):
        with tempfile.TemporaryDirectory(prefix="nc-presse-") as d:
            root = Path(d)
            (root / "run").mkdir(mode=0o700)
            bin = root / ".local/bin"
            bin.mkdir(parents=True)
            shutil.copy2(BIN / "nc-ile-memo", bin / "nc-ile-memo")
            # Faux wl-paste --watch : émet les lignes de capture données, puis attend ; faux wl-copy et hyprctl : journal
            (bin / "wl-paste").write_text("#!/bin/sh\nsleep 0.3\nfor n in $(cat \"$HOME/fichiers\" 2>/dev/null); do cp \"$HOME/image.png\" \"$HOME/.local/state/nc/ile/images/$n.png\"; done\ncat \"$HOME/lignes\"\nsleep 30\n")
            (root / "image.png").write_bytes(PNG)
            (bin / "wl-copy").write_text('#!/usr/bin/env python3\nimport json,os,sys\nfrom pathlib import Path\nwith Path(os.environ["HOME"],"copies").open("a") as f:f.write(json.dumps(dict(argv=sys.argv[1:],stdin=sys.stdin.read() if not sys.stdin.isatty() and "--" not in sys.argv else ""))+"\\n")\n')
            (bin / "hyprctl").write_text("#!/bin/sh\necho \"$*\" >> \"$HOME/hyprctl\"\n")
            if wl_paste is not None:
                (bin / "wl-paste").write_text(wl_paste)
            for n in ("wl-paste", "wl-copy", "hyprctl"):
                (bin / n).chmod(0o755)
            images = root / ".local/state/nc/ile/images"
            images.mkdir(parents=True, mode=0o700)
            (root / "fichiers").write_text("".join(n + "\n" for n in fichiers))
            # Une image orpheline d'une session passée (vieille de dix minutes) : purgée au démarrage
            orpheline = images / "orpheline.png"
            orpheline.write_bytes(PNG)
            os.utime(orpheline, (orpheline.stat().st_mtime - 600,) * 2)
            (root / "lignes").write_text("".join(l.replace("@IMAGES@", str(images)) + "\n" for l in lignes))
            if memo is not None:
                for e in memo.get("entrees", []):
                    # Dates de test petites (1000, 2000…) : ramenées à « il y a quelques secondes » pour ne pas expirer
                    if isinstance(e, dict) and 0 < e.get("t", 0) < 10 ** 6:
                        e["t"] += int(__import__("time").time() * 1000) - 10 ** 6
                    if isinstance(e, dict) and e.get("genre") == "image" and e.get("id"):
                        e["chemin"] = str(images / (e["id"] + ".png"))
                        Path(e["chemin"]).write_bytes(PNG)
                (images.parent / "presse.json").write_text(json.dumps(memo))
            for nom in ("Presse.qml", "PressePapiers.qml", "Connexion.qml", "Memo.qml", "Defilement.qml", "Texte.qml", "Ico.qml", "Couleurs.qml", "PresseAction.qml", "PresseAnalyse.qml", "PresseQr.qml", "PresseTransforme.js"):
                shutil.copy2(QML / nom, root / nom)
            (root / "Reglages.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject {readonly property bool en: true; property var valeurs: ({}); function t(fr,en){return en} function val(k,d){return valeurs[k] !== undefined ? valeurs[k] : d}}')
            (root / "Partage.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject {property bool silence: false}')
            (root / "Etat.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject {property bool ecranVu: true; property var hauteurs: ({}); property int fermetures: 0; function annoncerHauteur(n,h){var t=Object.assign({},hauteurs);t[n]=Math.round(h);hauteurs=t} function fermer(){fermetures++}}')
            (root / "qmldir").write_text("\n".join(
                ("singleton " if n in ("PressePapiers", "Memo", "Couleurs", "Reglages", "Etat", "Connexion", "Partage", "PresseAnalyse") else "") + n + " 1.0 " + n + ".qml"
                for n in ("Presse", "PresseAction", "PresseAnalyse", "PresseQr", "PressePapiers", "Connexion", "Memo", "Defilement", "Texte", "Ico", "Couleurs", "Reglages", "Etat", "Partage")))
            (root / "shell.qml").write_text(textwrap.dedent('''\
                import QtQuick
                import QtQuick.Window
                import QtTest
                import Quickshell
                ShellRoot {
                    id: test
                    property int etape: 0
                    property bool dansEtape: false
                    property var page: null
                    property var memo: ({})
                    property real t0: 0
                    TestCase { id: clavier; name: "PresseClavier"; when: false }
                    function verifier(ok, message) { if (!ok) { console.error(message); Qt.exit(2); throw new Error(message) } }
                    function trouver(item, nom) { if (item.objectName === nom) return item; for (var i = 0; i < item.children.length; i++) { var r = trouver(item.children[i], nom); if (r) return r } return null }
                    function cliquer(nom) { var it = trouver(page, nom); verifier(it !== null, nom + " absent"); for (var i = 0; i < it.children.length; i++) if (it.children[i].clicked !== undefined) { it.children[i].clicked(null); return } verifier(false, nom + " sans zone de clic") }
                    function creer() { var c = Qt.createComponent("Presse.qml"); verifier(c.status === Component.Ready, c.errorString()); page = c.createObject(w.contentItem, { width: 400, height: 560, visible: false }); verifier(page !== null, "page absente"); page.visible = true }
                    Window { id: w; visible: true; width: 432; height: 600; color: "#151f2b" }
                    Timer { interval: 100; running: true; repeat: true; onTriggered: {
                        if (test.dansEtape) return
                        test.dansEtape = true
                        try {
                ''') + scenario + textwrap.dedent('''
                        } finally { test.dansEtape = false }
                    } }
                    Timer { interval: 12000; running: true; onTriggered: Qt.exit(9) }
                }'''))
            env = dict(os.environ, HOME=d, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software",
                       XDG_RUNTIME_DIR=str(root / "run"), XDG_CACHE_HOME=str(root / "cache"), XDG_STATE_HOME=str(root / ".local/state"),
                       XDG_CONFIG_HOME=str(root / ".config"), PATH=str(bin) + os.pathsep + os.environ["PATH"])
            env.pop("WAYLAND_DISPLAY", None)
            r = subprocess.run(["qs", "--no-color", "-p", str(root / "shell.qml")], env=env, capture_output=True, text=True, timeout=16)
            sortie = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, sortie)
            for e in ("ReferenceError", "TypeError", "Cannot assign", "Binding loop", "is not a type"):
                self.assertNotIn(e, sortie)
            if images_attendues is not None:
                # Les fichiers d'images sont supprimés par un nc-ile-memo lancé en arrière-plan (execDetached) : il peut finir
                # après la sortie de qs. On attend la condition (10 s au plus), pas un délai fixe.
                import time
                fin = time.monotonic() + 10
                while sorted(p.name for p in images.iterdir()) != images_attendues and time.monotonic() < fin:
                    time.sleep(0.05)
            f = root / ".local/state/nc/ile/presse.json"
            copies = root / "copies"
            return dict(memo=json.loads(f.read_text()) if f.exists() else None,
                        copies=[json.loads(l) for l in copies.read_text().splitlines()] if copies.exists() else [],
                        hyprctl=(root / "hyprctl").read_text().splitlines() if (root / "hyprctl").exists() else [],
                        images=sorted(p.name for p in images.iterdir()),
                        lancements=len((root / "lancements").read_text().splitlines()) if (root / "lancements").exists() else 0)

    def test_capture_bornee_et_gardee(self):
        lignes = ["T:texte " + str(i) for i in range(53)] + ["I:1208:img%02d:@IMAGES@/img%02d.png" % (i, i) for i in range(14)] + ["T:texte 52", "T:  ", "I:mal formée"]
        r = self.executer('''
if (etape === 0) { creer(); etape++; return }
if (!PressePapiers.prete) return
if (etape === 1 && PressePapiers.liste.length < 62) return
// La hauteur de la page n'est annoncée qu'après sa mise en page : sous charge, elle arrive plus tard (on attend, la limite de 12 s reste)
if (etape === 1 && !(Etat.hauteurs.presse > 200)) return
if (etape === 1) {
    verifier(PressePapiers.liste.length === 62, "bornes : " + PressePapiers.liste.length)
    var textes = PressePapiers.liste.filter(e => e.genre === "texte"), images = PressePapiers.liste.filter(e => e.genre === "image")
    verifier(textes.length === 50 && images.length === 12, "50 textes et 12 images : " + textes.length + " / " + images.length)
    verifier(textes[0].texte === "texte 52" && textes[1].texte === "texte 51" && textes[49].texte === "texte 3", "les plus anciens partent, un doublon remonte : " + textes[0].texte + " … " + textes[49].texte)
    verifier(images[0].id === "img13" && images[11].id === "img02", "images les plus anciennes parties : " + images[11].id)
    verifier(page.visibles.length === 62 && Etat.hauteurs.presse > 200, "page")
    etape++
} else if (etape === 2 && Memo.enAttente === 0 && Memo.courant === null) { Qt.quit() }
''', lignes=lignes, fichiers=["img%02d" % i for i in range(14)])
        self.assertEqual(len(r["memo"]["entrees"]), 62)
        self.assertEqual(r["images"], sorted("img%02d.png" % i for i in range(2, 14)), "les deux images évincées et l'orpheline sont supprimées")

    def test_epingles_recherche_filtres_suppression_clavier(self):
        memo = {"entrees": [
            {"id": "t1", "genre": "texte", "texte": "bonjour le monde", "t": 1000, "epingle": False},
            {"id": "t2", "genre": "texte", "texte": "une " + "longue ligne " * 20, "t": 2000, "epingle": False},
            {"id": "t3", "genre": "texte", "texte": "épinglé ancien", "t": 500, "epingle": True},
            {"id": "i1", "genre": "image", "chemin": "", "octets": 1208, "t": 1500, "epingle": False},
        ]}
        r = self.executer('''
if (etape === 0) { creer(); etape++; return }
if (!PressePapiers.prete) return
if (etape === 1) {
    verifier(PressePapiers.liste.map(e => e.id).join() === "t3,t2,i1,t1", "épinglé d'abord puis récents : " + PressePapiers.liste.map(e => e.id).join())
    verifier(page.longue(PressePapiers.liste[1]) && !page.longue(PressePapiers.liste[3]), "texte long reconnu")
    cliquer("nc-presse-t2-deplier"); verifier(page.deplies.t2 === true, "déplier")
    trouver(page, "nc-presse-recherche").text = "BONJOUR"
    verifier(page.visibles.map(e => e.id).join() === "t1", "recherche : " + page.visibles.map(e => e.id).join())
    trouver(page, "nc-presse-recherche").text = ""
    cliquer("nc-presse-filtre-images"); verifier(page.visibles.map(e => e.id).join() === "i1", "filtre images")
    cliquer("nc-presse-filtre-textes"); verifier(page.visibles.map(e => e.id).join() === "t3,t2,t1", "filtre textes")
    cliquer("nc-presse-filtre-tout")
    cliquer("nc-presse-t1-epingler"); verifier(PressePapiers.liste.map(e => e.id).join() === "t1,t3,t2,i1", "épingler t1 : " + PressePapiers.liste.map(e => e.id).join())
    page.forceActiveFocus(); clavier.keyClick(Qt.Key_Down); clavier.keyClick(Qt.Key_Down); verifier(page.choix === 1, "flèches")
    clavier.keyClick(Qt.Key_Return)
    clavier.keyClick(Qt.Key_Down); clavier.keyClick(Qt.Key_Delete)
    verifier(PressePapiers.liste.map(e => e.id).join() === "t1,t3,i1", "Suppr : " + PressePapiers.liste.map(e => e.id).join())
    cliquer("nc-presse-t1-coller")
    verifier(Etat.fermetures === 1, "coller ferme l'île")
    cliquer("nc-presse-effacer"); verifier(PressePapiers.liste.map(e => e.id).join() === "t1,t3", "Effacer garde les épinglés")
    etape++
} else if (etape === 2 && Memo.enAttente === 0 && Memo.courant === null) { Qt.quit() }
''', memo=memo)
        self.assertEqual([e["id"] for e in r["memo"]["entrees"]], ["t1", "t3"])
        self.assertEqual(r["copies"][0]["argv"], ["-t", "text/plain", "--", "épinglé ancien"], "Entrée recopie le choix en texte brut")
        self.assertEqual(r["copies"][-1]["argv"], ["-t", "text/plain", "--", "bonjour le monde"])
        self.assertEqual(r["images"], [], "image supprimée avec son fichier, orpheline purgée au démarrage")

    def test_meme_image_une_seule_entree(self):
        lignes = ["I:1208:h%s:@IMAGES@/h%s.png" % ("a" * 32, "a" * 32)] * 3
        r = self.executer('''
if (etape === 0) { creer(); etape++; return }
if (!PressePapiers.prete) return
if (etape === 1 && PressePapiers.liste.length < 1) return
if (etape === 1) { test.t0 = Date.now(); etape++; return }
if (etape === 2 && Date.now() - test.t0 < 1200) return
verifier(PressePapiers.liste.length === 1, "trois copies de la même image : une entrée, pas " + PressePapiers.liste.length)
Qt.quit()
''', lignes=lignes, fichiers=["h" + "a" * 32])
        self.assertEqual(r["images"], ["h" + "a" * 32 + ".png"], "le fichier de l'image reste")

    def test_clavier_slash_et_suppr_vont_au_champ(self):
        memo = {"entrees": [{"id": "t1", "genre": "texte", "texte": "un", "t": 1000, "epingle": False},
                            {"id": "t2", "genre": "texte", "texte": "deux", "t": 2000, "epingle": False}]}
        self.executer('''
if (etape === 0) { creer(); etape++; return }
if (!PressePapiers.prete) return
var champ = trouver(page, "nc-presse-recherche")
champ.forceActiveFocus()
verifier(champ.activeFocus, "champ au premier plan")
page.choix = 0
clavier.keyClick("h"); clavier.keyClick("t"); clavier.keyClick("/"); clavier.keyClick("/")
verifier(champ.text === "t//" || champ.text === "ht//", "« / » tapé dans le champ : " + champ.text)
champ.cursorPosition = 0
page.choix = 0
clavier.keyClick(Qt.Key_Delete)
verifier(PressePapiers.liste.length === 2, "Suppr dans le champ n'efface pas de carte")
verifier(champ.text.length === 3, "Suppr dans le champ efface un caractère : " + champ.text)
Qt.quit()
''', memo=memo)

    def test_coller_transforme_boutons_et_copie(self):
        # t1 : min et maj ; t2 : JSON (rien d'autre, les lettres ne changent pas) ; t3 : JSON scalaire, rien ; t4 : min seulement
        memo = {"entrees": [
            {"id": "t1", "genre": "texte", "texte": "Bonjour Été", "t": 4000, "epingle": False},
            {"id": "t2", "genre": "texte", "texte": '{"1":[1,2]}', "t": 3000, "epingle": False},
            {"id": "t3", "genre": "texte", "texte": "42", "t": 2000, "epingle": False},
            {"id": "t4", "genre": "texte", "texte": "ABC", "t": 1000, "epingle": False},
            {"id": "i1", "genre": "image", "chemin": "", "octets": 1208, "t": 500, "epingle": False},
        ]}
        r = self.executer('''
if (etape === 0) { creer(); etape++; return }
if (!PressePapiers.prete) return
function boutons(i, id) {
    page.choix = i
    return ["min", "maj", "json"].filter(m => { var b = trouver(page, "nc-presse-" + id + "-" + m); return b !== null && b.visible }).join()
}
if (etape === 1) {
verifier(PressePapiers.liste.map(e => e.id).join() === "t1,t2,t3,t4,i1", "ordre")
verifier(boutons(0, "t1") === "min,maj", "t1 : " + boutons(0, "t1"))
verifier(boutons(1, "t2") === "json", "t2 : " + boutons(1, "t2"))
verifier(boutons(2, "t3") === "", "t3 (42) : " + boutons(2, "t3"))
verifier(boutons(3, "t4") === "min", "t4 : " + boutons(3, "t4"))
verifier(boutons(4, "i1") === "", "image : " + boutons(4, "i1"))
// Une entrée hors de l'historique (comme un secret, jamais gardé) : aucune transformation, aucune copie
var secret = { id: "x", genre: "texte", texte: "Mot De Passe" }
verifier(PressePapiers.transformations(secret).length === 0 && PressePapiers.transformer(secret, "min") === false, "entrée hors historique")
// Un mode non proposé n'est pas appliqué
verifier(PressePapiers.transformer(PressePapiers.liste[2], "json") === false && PressePapiers.transformer(PressePapiers.liste[1], "min") === false, "mode non proposé")
cliquer("nc-presse-t1-min"); cliquer("nc-presse-t1-maj"); cliquer("nc-presse-t2-json")
}
etape++
if (etape > 4) Qt.quit()
''', memo=memo)
        self.assertEqual(sorted(c["argv"] for c in r["copies"]), sorted([
            ["-t", "text/plain", "--", "bonjour été"], ["-t", "text/plain", "--", "BONJOUR ÉTÉ"],
            ["-t", "text/plain", "--", '{\n  "1": [\n    1,\n    2\n  ]\n}']]))

    def test_url_de_fichier_encodee(self):
        self.executer('''
if (etape === 0) { creer(); etape++; return }
verifier(page.urlFichier("/home/user/a b#c%d?.png") === "file:///home/user/a%20b%23c%25d%3F.png", page.urlFichier("/home/user/a b#c%d?.png"))
Qt.quit()
''')

    def test_partage_cache_les_apercus(self):
        memo = {"entrees": [{"id": "t1", "genre": "texte", "texte": "secret-du-presse-papiers", "t": 1000, "epingle": False}]}
        self.executer('''
if (etape === 0) { creer(); etape++; return }
if (!PressePapiers.prete) return
function tous(item, acc) { acc.push(item); for (var i = 0; i < item.children.length; i++) tous(item.children[i], acc); return acc }
function textes() { return tous(page, []).filter(i => typeof i.text === "string" && i.text.indexOf("secret-du") >= 0).length }
if (etape === 1) {
    verifier(textes() === 1, "texte visible hors partage : " + textes())
    Partage.silence = true
    etape++
    return
}
verifier(page.masque && textes() === 0, "texte caché pendant le partage : " + textes())
Partage.silence = false
verifier(textes() === 1, "texte revenu après le partage")
Qt.quit()
''', memo=memo)

    def test_expiration_des_non_epingles(self):
        import time
        maintenant = int(time.time() * 1000)
        jour = 86400000
        memo = {"entrees": [
            {"id": "vieux", "genre": "texte", "texte": "vieux", "t": maintenant - 10 * jour, "epingle": False},
            {"id": "vieuxepingle", "genre": "texte", "texte": "vieux épinglé", "t": maintenant - 10 * jour, "epingle": True},
            {"id": "recent", "genre": "texte", "texte": "récent", "t": maintenant - jour // 2, "epingle": False},
            {"id": "vieilleimage", "genre": "image", "chemin": "", "octets": 1208, "t": maintenant - 40 * jour, "epingle": False},
        ]}
        r = self.executer('''
if (etape === 0) { creer(); etape++; return }
if (!PressePapiers.prete) return
verifier(PressePapiers.liste.map(e => e.id).join() === "vieuxepingle,recent", "7 jours : " + PressePapiers.liste.map(e => e.id).join())
// Quitter seulement quand l'écriture de l'historique est finie (sinon qs sort avant que presse.json soit réécrit)
if (Memo.enAttente === 0 && Memo.courant === null) Qt.quit()
''', memo=memo, images_attendues=[])
        self.assertEqual([e["id"] for e in r["memo"]["entrees"]], ["recent", "vieuxepingle"] if r["memo"]["entrees"][0]["id"] == "recent" else ["vieuxepingle", "recent"])
        self.assertEqual(r["images"], [], "le fichier de l'image expirée est supprimé")
        # « jamais » : rien n'expire ; 1 jour : le récent (12 h) reste ; 30 jours : l'image de 40 jours part, le texte de 10 jours reste
        r = self.executer('''
if (etape === 0) { Reglages.valeurs = { PRESSE_DUREE: "jamais" }; creer(); etape++; return }
if (!PressePapiers.prete) return
verifier(PressePapiers.liste.length === 4, "jamais : tout reste : " + PressePapiers.liste.length)
Qt.quit()
''', memo=memo)
        self.assertEqual(len(r["memo"]["entrees"]), 4)
        self.executer('''
if (etape === 0) { Reglages.valeurs = { PRESSE_DUREE: "30" }; creer(); etape++; return }
if (!PressePapiers.prete) return
verifier(PressePapiers.liste.map(e => e.id).join() === "vieuxepingle,recent,vieux", "30 jours : " + PressePapiers.liste.map(e => e.id).join())
Qt.quit()
''', memo=memo)

    def test_capture_relancee_si_wl_paste_meurt(self):
        faux = "#!/bin/sh\necho x >> \"$HOME/lancements\"\nexit 1\n"
        r = self.executer('''
if (etape === 0) { creer(); etape++; return }
if (!PressePapiers.prete) return
if (test.t0 === 0) { test.t0 = Date.now(); return }
if (Date.now() - test.t0 < 6500) return
Qt.quit()
''', wl_paste=faux)
        self.assertGreaterEqual(r["lancements"], 3, "relancée après 2 s")
        self.assertLessEqual(r["lancements"], 6, "essais bornés")

    def test_image_disparue_ignoree(self):
        r = self.executer('''
if (etape === 0) { creer(); etape++; return }
if (!PressePapiers.prete) return
verifier(PressePapiers.liste.length === 1 && PressePapiers.liste[0].id === "t1", "entrées invalides ignorées : " + PressePapiers.liste.length)
Qt.quit()
''', memo={"entrees": [{"id": "t1", "genre": "texte", "texte": "ok", "t": 1}, {"genre": "texte", "texte": "  "}, {"genre": "image"}, None, 5]}, images_attendues=[])
        self.assertEqual(r["images"], [], "orpheline purgée")


if __name__ == "__main__":
    unittest.main()
