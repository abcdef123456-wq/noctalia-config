"""Presse-papiers de l'île : capture (nc-presse-capture avec un faux wl-paste : secrets exclus, texte, image privée),
historique gardé d'une session à l'autre et borné (50 textes, 12 images), épinglés, recherche, filtres, suppression,
clavier, recopie et collage brut (faux wl-copy et hyprctl). HOME et XDG_STATE_HOME isolés."""
import json
import os
from pathlib import Path
import re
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

# Faux wl-paste fidèle à wl-clipboard (src/wl-paste.c, tags v2.2.1 et v2.3.0) :
# - choix du type (mime_type_to_request, l.143-176 en 2.3.0, identique en 2.2.1) : sans --type, text/plain;charset=utf-8,
#   text/plain, un type texte, sinon le premier ; --type text : les mêmes sans « le premier » ; un type avec « / » : lui seul ;
# - --watch : une offre sans type convenable est ignorée, la commande n'est pas lancée (l.290-294) ; offre vide : commande
#   lancée avec CLIPBOARD_STATE=nil et /dev/null (l.265-275) ; sinon les octets du type choisi sur stdin et
#   CLIPBOARD_STATE=data, ou sensitive si l'offre a x-kde-passwordManagerHint (2.3 seulement, l.103-110 et l.331-335) ;
#   aucune autre variable (pas de CLIPBOARD_TYPE, l.186-204) ;
# - --list-types et -t lisent la sélection COURANTE : « puis » simule une copie arrivée pendant l'événement.
# Offres : fichier JSON, null ou {"types": {type: contenu}, "puis": {type: contenu}, "pause": s} ; « @png » = l'image de test,
# « @bloque » = une application figée qui ne termine jamais le transfert.
# Sélection courante au départ (lue par la veille avant de lancer wl-paste) : fichier « courante », la première offre.
FAUX_WL_PASTE = r'''#!/usr/bin/env python3
import json, os, subprocess, sys, time
etat = os.environ["FAUX_ETAT"]
version = os.environ.get("FAUX_VERSION", "2.3.0")
with open(os.path.join(etat, "appels"), "a") as f:
    f.write(" ".join(sys.argv[1:]) + "\n")
def octets(v):
    return open(os.path.join(etat, "image.png"), "rb").read() if v == "@png" else v.encode("utf-8")
def texte(t):
    return (t.startswith("text/") or t in ("TEXT", "STRING", "UTF8_STRING") or "json" in t
            or t.endswith(("script", "xml", "yaml", "csv", "ini")))
def choisir(types, explicite):
    plain = next((t for t in ("text/plain;charset=utf-8", "text/plain") if t in types), None)
    if explicite is None:
        return plain or next((t for t in types if texte(t)), types[0] if types else None)
    if explicite == "text":
        return plain or next((t for t in types if texte(t)), None)
    if "/" in explicite or explicite[:1].isupper():
        return explicite if explicite in types else None
    return explicite if explicite in types else next((t for t in types if t.startswith(explicite)), None)
args, explicite, lister, watch = sys.argv[1:], None, False, None
i = 0
while i < len(args):
    a = args[i]
    if a in ("-v", "--version"):
        print("wl-clipboard " + version + "\nCopyright (C) 2018-2026 Sergey Bugaev")
        sys.exit(0)
    if a in ("-t", "--type"):
        explicite = args[i + 1]; i += 2; continue
    if a in ("-l", "--list-types"):
        lister = True
    if a in ("-w", "--watch"):
        watch = args[i + 1:]; break
    i += 1
courante = os.path.join(etat, "courante")
if watch is None:
    o = json.load(open(courante)) if os.path.exists(courante) else None
    if not o:
        sys.exit(1)
    if lister:
        print("\n".join(o)); sys.exit(0)
    t = choisir(list(o), explicite)
    if t is None:
        sys.exit(1)
    if o[t] == "@bloque":
        time.sleep(60); sys.exit(1)
    sys.stdout.buffer.write(octets(o[t])); sys.exit(0)
for o in json.load(open(os.path.join(etat, "offres"))):
    time.sleep((o or {}).get("pause", float(os.environ.get("FAUX_PAUSE", "0"))))
    with open(courante + ".tmp" + str(os.getpid()), "w") as f:
        json.dump(o and o.get("puis", o["types"]), f)
    os.replace(courante + ".tmp" + str(os.getpid()), courante)
    env = {k: v for k, v in os.environ.items() if not k.startswith("CLIPBOARD_")}
    if o is None:
        subprocess.run(watch, stdin=subprocess.DEVNULL, env=dict(env, CLIPBOARD_STATE="nil"))
        continue
    t = choisir(list(o["types"]), explicite)
    if t is None:
        continue
    sensible = version.split(".")[:2] >= ["2", "3"] and "x-kde-passwordManagerHint" in o["types"]
    etat_copie = dict(env, CLIPBOARD_STATE="sensitive" if sensible else "data")
    if o["types"][t] == "@bloque":
        # Comme wl-paste : la commande garde le tube ouvert, rien n'y est écrit ; wl-paste attend sa fin (waitpid)
        p = subprocess.Popen(watch, stdin=subprocess.PIPE, env=etat_copie)
        p.wait(); p.stdin.close()
        continue
    subprocess.run(watch, input=octets(o["types"][t]), env=etat_copie)
'''


def commandes_de_l_ile():
    """Les veilles telles que PressePapiers.qml les lance (pp.bin = home/.local/bin du dépôt)."""
    qml = (QML / "PressePapiers.qml").read_text(encoding="utf-8")
    return [[str(BIN / m.group(1)) if (m := re.fullmatch(r'pp\.bin \+ "(.*)"', x)) else x.strip('"')
             for x in re.split(r",\s*", c)] for c in re.findall(r"command: \[(.*)\]", qml)]


class Capture(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.home = Path(self.tmp.name)
        (self.home / "bin").mkdir()
        (self.home / "bin/wl-paste").write_text(FAUX_WL_PASTE)
        (self.home / "bin/wl-paste").chmod(0o755)
        (self.home / "image.png").write_bytes(PNG)
        (self.home / "run").mkdir(mode=0o700)

    def env(self, **plus):
        return dict(HOME=str(self.home), XDG_STATE_HOME=str(self.home / "state"), NC_ILE_MEMO=str(BIN / "nc-ile-memo"),
                    FAUX_ETAT=str(self.home), PATH=str(self.home / "bin") + os.pathsep + "/usr/bin:/bin", **plus)

    def capturer(self, genre, entree=b"", state="data", script=CAPTURE):
        """Un appel de la veille typée : les octets et l'état de la copie, rien d'autre (pas de CLIPBOARD_TYPE)."""
        r = subprocess.run([str(script), genre], env=self.env(CLIPBOARD_STATE=state),
                           input=entree if isinstance(entree, bytes) else entree.encode("utf-8"), capture_output=True, timeout=10)
        self.assertEqual((r.returncode, r.stderr), (0, b""))
        self.assertFalse((self.home / "appels").exists(), "la sélection courante n'est jamais relue")
        return r.stdout.decode("utf-8")

    def veilles(self, offres, version="2.3.0", pause=None, avant=None, delai=30, genre=None):
        """Les veilles de l'île (ou une seule avec « genre ») sur la même suite de copies : leurs lignes, triées.
        La sélection déjà là est la première offre, ou « avant » si elle change avant le départ de wl-paste."""
        (self.home / "offres").write_text(json.dumps(offres))
        (self.home / "courante").write_text(json.dumps(avant if avant is not None else offres[0] and offres[0]["types"]))
        env = self.env(NC_PRESSE_VEILLE="1", XDG_RUNTIME_DIR=str(self.home / "run"), FAUX_VERSION=version)
        if pause is not None:
            env["FAUX_PAUSE"] = str(pause)
        commandes = [c for c in commandes_de_l_ile() if genre is None or c[-1] == genre]
        ps = [subprocess.Popen(c, env=env, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL) for c in commandes]
        for p in ps:
            self.addCleanup(lambda p=p: p.poll() is None and p.kill())
        return sorted(l for p in ps for l in p.communicate(timeout=delai)[0].decode("utf-8", "replace").splitlines())

    def appels(self):
        f = self.home / "appels"
        return f.read_text().splitlines() if f.exists() else []

    def test_texte_image_et_secrets(self):
        self.assertEqual(self.capturer("texte", "bonjour\nle monde"), "T:bonjour\x1fle monde\n")
        self.assertEqual(self.capturer("texte", "m0t-de-passe", state="sensitive"), "", "mot de passe exclu")
        self.assertEqual(self.capturer("texte", "secret OCR", state=""), "", "sans CLIPBOARD_STATE, refuser de deviner")
        self.assertEqual(self.capturer("texte", state="nil"), "", "presse-papiers vidé")
        sortie = self.capturer("image", PNG)
        self.assertTrue(sortie.startswith("I:" + str(len(PNG)) + ":"), sortie)
        ident, chemin = sortie.strip().split(":")[2:4]
        self.assertEqual(Path(chemin), self.home / "state/nc/ile/images" / (ident + ".png"))
        self.assertEqual(Path(chemin).stat().st_mode & 0o777, 0o600)
        self.assertEqual(self.capturer("image", PNG, state="sensitive"), "", "image marquée sensible exclue")
        self.assertEqual(self.capturer("image", b"\x00\x01binaire"), "", "pas un PNG : rien")

    def test_image_sensible_arrivee_entre_deux_evenements(self):
        """Texte banal, puis une image marquée sensible prend la sélection pendant son événement : seul le texte entre."""
        secret = {"image/png": "@png", "x-kde-passwordManagerHint": "secret"}
        self.assertEqual(self.veilles([None, {"types": {"text/plain": "banal"}, "puis": secret}, {"types": secret},
                                       {"types": {"text/plain": "secret OCR", "x-kde-passwordManagerHint": "secret"}}]),
                         ["T:banal"])
        self.assertFalse((self.home / "state/nc/ile/images").exists(), "aucune image gardée")

    def test_jpeg_ou_type_inconnu_jamais_en_texte(self):
        self.assertEqual(self.veilles([None, {"types": {"image/jpeg": "\u00ff\u00d8\u00ff\u00e0JFIF"}},
                                       {"types": {"application/x-inconnu": "\x00\x01binaire"}}]), [])

    def test_wl_paste_2_2_1_aucune_veille(self):
        """2.2.1 dit « data » même pour un mot de passe : la veille ne démarre pas, rien n'est gardé."""
        self.assertEqual(self.veilles([None, {"types": {"text/plain": "m0t", "x-kde-passwordManagerHint": "secret"}},
                                       {"types": {"text/plain": "banal"}}], version="2.2.1"), [])
        self.assertEqual([a for a in self.appels() if "--watch" in a], [], "wl-paste --watch jamais lancé")
        self.assertEqual([a for a in self.appels() if "--version" in a][:1], ["--version"], "version demandée")

    def test_texte_et_image_d_une_meme_copie_deux_entrees(self):
        """Image copiée d'un navigateur (image/png et text/html) : rien ne relie les deux appels, les deux entrent."""
        sortie = self.veilles([None, {"types": {"text/html": '<img src="https://exemple.fr/a.png">', "image/png": "@png"}}])
        self.assertEqual(len(sortie), 2, sortie)
        self.assertRegex(sortie[0], r"^I:%d:h[0-9a-f]{32}:" % len(PNG))
        self.assertEqual(sortie[1], 'T:<img src="https://exemple.fr/a.png">')

    def test_png_puis_texte_200_ms_apres_les_deux_entrent(self):
        sortie = self.veilles([None, {"types": {"image/png": "@png"}}, {"types": {"text/plain": "copié juste après"}}], pause=0.2)
        self.assertEqual(len(sortie), 2, sortie)
        self.assertTrue(sortie[0].startswith("I:"), sortie)
        self.assertEqual(sortie[1], "T:copié juste après")

    def test_png_copie_pendant_le_traitement_du_texte(self):
        sortie = self.veilles([None, {"types": {"text/plain": "d'abord"}}, {"types": {"image/png": "@png"}}], pause=0.1)
        self.assertEqual(len(sortie), 2, sortie)
        self.assertTrue(sortie[0].startswith("I:"), sortie)
        self.assertEqual(sortie[1], "T:d'abord")

    def test_texte_deja_la_puis_png_une_seconde_apres(self):
        """Redémarrage avec du texte déjà là : la veille image n'est pas appelée pour lui ; le PNG copié 1 s après entre."""
        sortie = self.veilles([{"types": {"text/plain": "déjà là"}}, {"types": {"image/png": "@png"}, "pause": 1.0}])
        self.assertEqual(len(sortie), 1, sortie)
        self.assertTrue(sortie[0].startswith("I:"), sortie)

    def test_png_deja_la_jamais_reimporte(self):
        sortie = self.veilles([{"types": {"image/png": "@png"}}, {"types": {"text/plain": "après"}, "pause": 0.5}])
        self.assertEqual(sortie, ["T:après"])

    def test_copie_entre_la_lecture_de_la_veille_et_le_depart_de_wl_paste(self):
        """La veille a lu « avant » ; « nouveau » est la sélection quand wl-paste démarre : une vraie copie, elle entre."""
        sortie = self.veilles([{"types": {"text/plain": "nouveau"}, "pause": 1.0}], avant={"text/plain": "avant"})
        self.assertEqual(sortie, ["T:nouveau"])

    def test_application_figee_au_depart_puis_copie_normale(self):
        """La sélection de départ ne finit jamais son transfert : la veille s'abonne quand même et garde la copie suivante."""
        sortie = self.veilles([{"types": {"text/plain": "@bloque"}}, {"types": {"text/plain": "copie normale"}, "pause": 0.5}],
                              delai=25)
        self.assertEqual(sortie, ["T:copie normale"])

    def test_texte_fige_avant_abonnement_puis_png_puis_texte(self):
        """Le PNG est déjà là quand la veille texte s'abonne : son premier appel est la nouvelle copie texte."""
        sortie = self.veilles([{"types": {"image/png": "@png"}}, {"types": {"text/plain": "copie normale"}}],
                              avant={"text/plain": "@bloque"}, genre="texte", delai=12)
        self.assertEqual(sortie, ["T:copie normale"])

    def test_application_figee_en_cours_puis_copie_normale(self):
        """Une copie qui ne finit jamais : abandonnée au bout de 10 s, la veille garde la copie suivante."""
        sortie = self.veilles([None, {"types": {"text/plain": "@bloque"}}, {"types": {"text/plain": "copie normale"}}], delai=25)
        self.assertEqual(sortie, ["T:copie normale"])

    def test_retour_chariot_un_seul_separateur(self):
        self.assertEqual(self.capturer("texte", "a\r\nb\r\nc"), "T:a\x1fb\x1fc\n")

    def test_meme_image_meme_identifiant(self):
        """Recopier une image la fait recapturer : même contenu, même identifiant, même fichier (une seule entrée)."""
        a, b = self.capturer("image", PNG), self.capturer("image", PNG)
        self.assertEqual(a, b)
        self.assertRegex(a, r"^I:\d+:h[0-9a-f]{32}:")
        self.assertNotEqual(self.capturer("image", PNG + b"\x01").split(":")[2], a.split(":")[2], "autre contenu, autre identifiant")
        self.assertEqual(len(list((self.home / "state/nc/ile/images").glob("*.png"))), 2)

    def test_coupe_en_caracteres_jamais_au_milieu_d_un_accent(self):
        # 3999 « a » puis des « é » (2 octets) : la limite de 4 000 octets tomberait au milieu d'un « é »
        texte = "a" * 3999 + "é" * 50
        sortie = self.capturer("texte", texte)
        sortie.encode("utf-8")                                   # UTF-8 valide (le test échoue sinon)
        self.assertEqual(sortie, "T:" + "a" * 3999 + "é…\n")  # 4 000 caractères, puis « … » : coupé, et le dit
        sortie = self.capturer("texte", "é" * 5000)
        self.assertEqual(sortie, "T:" + "é" * 4000 + "…\n")
        self.assertEqual(self.capturer("texte", "é" * 4000), "T:" + "é" * 4000 + "\n", "pile 4 000 : pas coupé, pas de « … »")

    def test_coupe_en_caracteres_sous_dash(self):
        dash = shutil.which("dash")
        if not dash:
            self.skipTest("dash absent")
        r = subprocess.run([dash, str(CAPTURE), "texte"], env=self.env(CLIPBOARD_STATE="data"),
                           input=("a" * 3999 + "éé").encode(), capture_output=True, timeout=10)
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
            shutil.copy2(BIN / "nc-presse-capture", bin / "nc-presse-capture")
            # Faux wl-paste 2.3.0 : presse-papiers vide pour la lecture de départ de la veille ; la veille texte
            # (--type text --watch) émet les lignes de capture données, puis attend ; la veille image attend.
            # Faux wl-copy et hyprctl : journal
            (bin / "wl-paste").write_text("#!/bin/sh\ncase \"$1\" in --version) echo 'wl-clipboard 2.3.0'; exit 0 ;; --list-types|--no-newline) exit 1 ;; esac\n[ \"$2\" = text ] || exec sleep 30\nsleep 0.3\nfor n in $(cat \"$HOME/fichiers\" 2>/dev/null); do cp \"$HOME/image.png\" \"$HOME/.local/state/nc/ile/images/$n.png\"; done\ncat \"$HOME/lignes\"\nsleep 30\n")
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
                        lancements=(root / "lancements").read_text().splitlines() if (root / "lancements").exists() else [])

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
        faux = "#!/bin/sh\ncase \"$1\" in --version) echo 'wl-clipboard 2.3.0' ;; *) echo \"$2\" >> \"$HOME/lancements\"; exit 1 ;; esac\n"
        r = self.executer('''
if (etape === 0) { creer(); etape++; return }
if (!PressePapiers.prete) return
if (test.t0 === 0) { test.t0 = Date.now(); return }
if (Date.now() - test.t0 < 6500) return
Qt.quit()
''', wl_paste=faux)
        for type in ("text", "image/png"):
            n = r["lancements"].count(type)
            self.assertGreaterEqual(n, 3, type + " : relancée après 2 s")
            self.assertLessEqual(n, 6, type + " : essais bornés")

    def test_wl_clipboard_2_2_1_ni_veille_ni_relance(self):
        """wl-paste 2.2.1 ne signale pas les copies sensibles : aucune veille, et l'île ne relance pas (code 3)."""
        faux = "#!/bin/sh\necho \"$*\" >> \"$HOME/lancements\"\ncase \"$1\" in --version) echo 'wl-clipboard 2.2.1' ;; *) sleep 30 ;; esac\n"
        r = self.executer('''
if (etape === 0) { creer(); etape++; return }
if (!PressePapiers.prete) return
if (test.t0 === 0) { test.t0 = Date.now(); return }
if (Date.now() - test.t0 < 3000) return
Qt.quit()
''', wl_paste=faux)
        self.assertEqual(r["lancements"], ["--version", "--version"])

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
