#!/usr/bin/env python3
"""Rendu hors écran de l'île : des PNG pour relire l'allure d'un thème, sans rien afficher sur le vrai bureau.

  outils/rendu-ile.py --sortie DOSSIER [--reglages FICHIER.conf] [--palette palette-ile.json] ETAT...

ETAT : fermee (pilule au repos), musique (lecteur factice dans la pilule), survol (pilule agrandie sans ouvrir de page),
volume (affichage temporaire du volume), notifications (page Notifications ouverte), lecteur (page Musique ouverte),
page (Presse-papiers), recherche (Spotlight),
themes (carrousel), epinglee (image épinglée), agent (pilule d'un agent factice). Un PNG par état : DOSSIER/ETAT.png.
cartes : la pilule de chaque thème pour les cartes de ChoixTheme.qml, DOSSIER/THEME.png, seulement celles qui ne sont plus
à jour dans nc-ile/assets/iles (à y copier ensuite). Heure figée et sans date : l'image est la même en français et en anglais.
Elles prennent les polices installées ici : les refaire sur une machine qui a celles des thèmes.
--polices : dossier de polices lu en plus, en lecture seule (défaut : $XDG_DATA_HOME/fonts ou ~/.local/share/fonts).
--echelle N : 1 (défaut), 2 ou 3 ; l'image est N fois plus grande, dessinée à cette taille (pas agrandie après coup).
Le système est factice (Processeur, 8 cœurs, 16 Go, 45 °C, disque 40 %, batterie 80 %, ni Wi-Fi ni météo ni musique réels) :
les images ne montrent rien de la machine. Les faux scripts vivent dans le HOME temporaire, jamais dans le dépôt.
--reglages / --palette : un reglages.conf (lignes CLE=valeur) et un palette-ile.json posés dans le HOME factice, là où
l'île les lit. Si l'état demandé est une page, le pilote active cette page le temps du rendu.

Comment : une COPIE de nc-ile dans un dossier temporaire court (HOME, XDG_* et TMPDIR dedans, aucun bus D-Bus), la fenêtre
layer-shell devient une fenêtre ordinaire, un petit pilote ajouté à la copie ouvre l'état voulu, attend que les ressorts se
posent, capture la fenêtre en PNG et quitte. Seule la copie est modifiée. Le qs lancé est arrêté par son pid, jamais par nom.
Python 3.8 compatible."""
import argparse
import hashlib
import os
from pathlib import Path
import re
import runpy
import shutil
import subprocess
import sys
import tempfile
import zlib
import struct
import json

DEPOT = Path(__file__).resolve().parents[1]
QML = DEPOT / "home/.config/quickshell/nc-ile"
ETATS = ("fermee", "musique", "survol", "volume", "notifications", "lecteur", "page", "recherche", "themes", "epinglee", "agent", "agent-panneau", "cartes")
CARTES = QML / "assets/iles"
# Ce qui dessine la pilule au repos de chaque thème : une retouche de ces fichiers demande de refaire son image
PILULES = {"apple": "IleApple", "brutaliste": "IleBrut", "catppuccin": "IleCatppuccin", "clair-neutre": "IleNeutre",
           "cyberjaune": "IleCyberJaune", "dracula": "IleDracula", "everforest": "IleForet", "gruvbox": "IleGruvbox CadreGruvbox",
           "kanagawa": "PiluleKanagawa CadreKanagawa", "matrice": "IleMatrice", "noctalia": "IleNoctalia", "nord": "IleNord",
           "ocean": "IleOcean", "oled": "IleOled", "papier": "IlePapier", "pluie-verte": "IlePluieVerte", "retro": "IleRetro",
           "rose-aube": "IleRoseAube", "sakura": "IleSakura", "solarized-clair": "IleSoleil", "synthwave": "IleSynthwave",
           "tokyo": "IleTokyo", "vaporwave": "IleVapeur"}
PILULES_COMMUN = "PetalePanneaux Couleurs CapsuleIle ControleAction Texte Ico"
MUSIQUE = {"musique", "survol", "volume", "lecteur"}    # états avec le faux lecteur
ATTENTE = 3000                     # ms laissées aux ressorts (ouverture, fondus) avant la capture
LIMITE = 40                        # s : au-delà, qs est arrêté
PROPRIETES_COUCHE = re.compile(r"^\s*(exclusionMode|WlrLayershell\.\w+|mask|aboveWindows|screen|focusable|exclusiveZone)\s*:")
ANCRE_BOOLEEN = re.compile(r"^\s*anchors\.(top|bottom|left|right)\s*:\s*(true|false)\s*$")

FAUX_LECTEUR = """readonly property var lecteurs: [fauxLecteur]
    readonly property var fauxLecteur: QtObject {
        property string trackTitle: "Midnight City"
        property string trackArtist: "M83"
        property string trackArtUrl: ""
        property string identity: "Musique"
        property string desktopEntry: ""
        property string dbusName: "faux"
        property int uniqueId: 1
        property bool isPlaying: true
        property real position: 83
        property real length: 244
        property bool positionSupported: true
        property bool lengthSupported: true
        property bool canSeek: true
        property bool canRaise: false
        property bool canTogglePlaying: true
        property bool canGoPrevious: true
        property bool canGoNext: true
        function togglePlaying() {}
        function raise() {}
        function previous() {}
        function next() {}
    }"""

# Ce que fait le pilote pour chaque état (« etat » est le singleton de l'île).
MARGE = 24
MARGE_CARTE = 1
ACTIONS = {
    "fermee": "",
    "carte": "",
    "musique": "",
    "survol": "vs.instances[0].survolTenu = true",
    "volume": 'Etat.pret = true; Etat.activite("volume", 60000)',
    "notifications": 'ouvrirPage(nom, "notifications")',
    "lecteur": 'ouvrirPage(nom, "musique")',
    "page": 'PressePapiers.ajouter({ genre: "texte", texte: "Un texte copié" }); PressePapiers.ajouter({ genre: "texte", texte: "Un autre" }); ouvrirPage(nom, "presse")',
    "recherche": 'Etat.saisie = "fir"; Etat.chercher(nom)',
    "themes": "racine.themesOuvert = true",
    "epinglee": 'racine.epingler(racine.epingleDossier + "/EssaiEpi10.png")',
    # un agent factice qui travaille : l'heure, l'étincelle et une étape longue (coupée à 200 px) dans la pilule
    "agent": 'Agents.donnees = { sessions: { a: { id: "a", agent: "claude", etat: "travail", maj: Date.now() / 1000,'
             ' etape: "Lance : Vérifier fiche + aperçu du rendu" } }, demandes: {} }',
    "agent-panneau": 'Agents.donnees = { sessions: { '
                     'a: { id: "codex-a", agent: "codex", projet: "api", etat: "terminal", etape: "pytest", question: { titre: "Autorisation", texte: "Lancer pytest -q ?", t: Date.now() / 1000 - 40 }, maj: Date.now() / 1000 - 40 }, '
                     'b: { id: "claude-b", agent: "claude", projet: "noctalia-config", etat: "travail", etape: "Lecture VueAgents.qml", maj: Date.now() / 1000 - 8 }, '
                     'c: { id: "omp-c", agent: "omp", projet: "ui", etat: "travail", etape: "Patch ThemeAgents.js", maj: Date.now() / 1000 - 4 }, '
                     'd: { id: "agy-d", agent: "antigravity", projet: "atlas", etat: "travail", etape: "Vérification 72 variantes", maj: Date.now() / 1000 - 2 } '
                     '}, demandes: {} }; Qt.callLater(function() { vs.instances[0].ouvrirPanneauAgents() })',
}
# Fenêtre capturée (sa « cible », et son « ilot » s'il y en a un) : l'île par défaut ; le carrousel, l'image épinglée
# et le panneau agents sont des fenêtres à part
FENETRES = {"themes": "chargeurThemes.item", "epinglee": "chargeurEpingle.item", "agent-panneau": "chargeurAgents.item"}
# Le carrousel est une fenêtre entière, avec des fonds JPEG opaques : Qt le sort en RGB, sans que ça compte
SANS_ALPHA = {"themes", "epinglee"}
PILOTE = """
    function ouvrirPage(ecran, page) {
        if (!Reglages.pageActive(page)) {
            var valeurs = Object.assign({}, Reglages.valeurs)
            valeurs["ILE_PAGE_" + page.toUpperCase()] = "oui"
            Reglages.valeurs = valeurs
        }
        Etat.basculer(ecran, true)
        Etat.aller(page)
    }
    Timer {
        interval: 1500; running: true
        onTriggered: {
            var nom = vs.instances[0].modelData.name || "ecran-rendu"
            %(action)s
            grab.start()
        }
    }
    Timer {
        id: grab; interval: %(attente)d
        onTriggered: %(fenetre)s.cible.grabToImage(function(r) {
            var i = %(fenetre)s.ilot || %(fenetre)s.cible      // thèmes, image épinglée : pas d'île, le contenu entier
            var ix = i.x
            var ir = i.x + i.width
            var sat = null
            if (i.parent) {
                for (var idx = 0; idx < i.parent.children.length; idx++) {
                    var ch = i.parent.children[idx]
                    if (ch && ch.objectName === "nc-agents-pastille-satellite" && ch.visible) { sat = ch; break }
                }
            }
            if (sat) {
                ix = Math.min(ix, sat.x)
                ir = Math.max(ir, sat.x + sat.width)
            }
            console.log("CADRE " + JSON.stringify([ix, i.y, ir - ix, i.height, i.parent.width, i.parent.height]))
            console.log("RENDU " + (r.saveToFile(Quickshell.env("NCR_PNG")) ? "ok" : "echec"))
            Qt.quit()
        })
    }
"""

# Faux scripts posés dans le HOME temporaire à la place de ceux du dépôt : valeurs neutres, rien de la vraie machine.
FAUX_ETAT = """#!/bin/sh
case "$1" in
  systeme|system) printf '%s\n' cpu=12 'cpu_nom=Processeur 8 coeurs' ram=40 ram_utilisee=6.4 ram_totale=16.0 temperature=45 \
    disque=40 disque_libre=300 'allume=2 h 05' sante=95 cycles=120 ;;
  jeu|game) printf '%s\n' cpu=12 cpu_temp=45 ;;
  profils|profiles) echo ppd=1 ;;
  sante|health|capteurs|sensors|limite-bin|charge-limit-path|wifi|bt|bluetooth|son|sound|audio|media|sans-media) ;;
  *) printf '%s\n' volume=60 muet=0 micro_muet=0 luminosite=70 jeu=0 halo=0 batterie=80 batterie_etat=Discharging ;;
esac
"""
FAUX_APPS = """#!/bin/sh
[ "$1" = list ] && echo '[{"id":"firefox.desktop","name":"Firefox","generic":"Navigateur web","comment":"","keywords":"","exe":"firefox","icon":"","wmclass":""},{"id":"firmware.desktop","name":"Firmware","generic":"Mises à jour","comment":"","keywords":"","exe":"firmware","icon":"","wmclass":""}]'
exit 0
"""
FAUX = {"nc-apps": FAUX_APPS, "nc-logiciels": "#!/bin/sh\necho '[]'\n", "nc-gpu-mode": "#!/bin/sh\necho '{}'\n", "nc-ile-etat": FAUX_ETAT, "nc-meteo": "#!/bin/sh\nexit 1\n", "nc-brightness": "#!/bin/sh\necho 70\n"}


def sans_couche(texte):
    """Une fenêtre layer-shell devient une fenêtre ordinaire : mêmes enfants, mêmes bindings, sans les propriétés de couche."""
    sortie, bloc, retrait = [], 0, -1
    for l in texte.splitlines():
        if retrait >= 0:                                         # suite d'une valeur sur plusieurs lignes
            if l.strip() == "" or len(l) - len(l.lstrip()) > retrait:
                continue
            retrait = -1
        if bloc > 0:                                             # « anchors { … } » sur plusieurs lignes
            bloc += l.count("{") - l.count("}")
            continue
        if re.match(r"^\s*(anchors|margins) \{", l):
            bloc = l.count("{") - l.count("}")
            continue
        if ANCRE_BOOLEEN.match(l):
            continue
        if PROPRIETES_COUCHE.match(l):
            retrait = len(l) - len(l.lstrip())
            continue
        sortie.append(l.replace("PanelWindow {", "FloatingWindow {"))
    return "\n".join(sortie) + "\n"


def dans_le_depot(chemin):
    c = Path(os.path.realpath(str(chemin)))
    return c == DEPOT or DEPOT in c.parents


def preparer(root, etat, reglages, palette):
    for sous in ("run", "home/.config/nc", "home/.local", "cache", "state", "data", "config", "tmp"):
        (root / sous).mkdir(mode=0o700, parents=True, exist_ok=True)
    # l'île lance $HOME/.local/bin/nc-apps (recherche) : liens vers les scripts du dépôt (lus seulement), sauf les faux
    bin_ = root / "home/.local/bin"
    bin_.mkdir()
    for f in (DEPOT / "home/.local/bin").iterdir():
        if f.name not in FAUX:
            (bin_ / f.name).symlink_to(f)
    for nom, texte in FAUX.items():
        (bin_ / nom).write_text(texte)
        (bin_ / nom).chmod(0o755)
    ile = root / "ile"
    shutil.copytree(str(QML), str(ile))
    for f in ile.glob("*.qml"):
        t = f.read_text()
        if "PanelWindow {" in t:
            t = sans_couche(t)
            if f.name == "Ile.qml":    # tout le dessin dans un Item de la scène : seul un Item se capture (la fenêtre, non)
                # « cible » : le contenu de la fenêtre (contour et lueur y sont dessinés derrière l'île), « ilot » : l'île.
                # Seulement ici : les autres fenêtres (tiroir JARVIS, barres) n'ont ni « racine » Item ni « ile ».
                t = t.replace("id: fen\n", "id: fen\n    readonly property Item cible: racine\n    readonly property Item ilot: ile\n", 1)
                t = t.replace("    Item {\n        id: fondClic", '    Item {\n    id: racine\n    anchors.fill: parent\n    Rectangle { width: 1; height: 1; color: "#80000080" }\n    Item {\n        id: fondClic', 1)
                t = t.replace("rayonTheme: Couleurs.rayon(fen.ouverte", "rayonTheme: 0.01 + Couleurs.rayon(fen.ouverte", 1)    # un rayon nul fait sortir Qt software en RGB, sans alpha
                t = t.replace(": fen.fondAtlas || (fen.brut && fen.surfaceThematique) ? 0", ": fen.fondAtlas || (fen.brut && fen.surfaceThematique) ? 0.01", 1)
                t = t.rstrip()
                t = t[:t.rindex("}")] + "}\n}\n"
                t = re.sub(r"(implicitHeight:).*", r"\1 700", t, count=1)    # fenêtre assez haute pour les pages ouvertes
                t = re.sub(r"(implicitWidth:).*", r"\1 800", t, count=1)     # et assez large, même quand l'échelle réduit l'écran
            if f.name == "Ile.qml":    # hors écran l'écran n'a pas de nom : « "" === "" » ouvrirait l'île
                t = re.sub(r"\b((?:fen\.)?modelData\.name)\b", r'(\1 || "ecran-rendu")', t)
            if f.name == "PanneauAgents.qml":
                t = t.replace("id: fen\n", "id: fen\n    readonly property Item cible: racine\n    readonly property Item ilot: panneau\n    implicitWidth: 800\n    implicitHeight: 700\n", 1)
                t = t.replace("    MouseArea {\n        id: clicExterieur", '    Item {\n    id: racine\n    anchors.fill: parent\n    Rectangle { width: 1; height: 1; color: "#80000080" }\n    MouseArea {\n        id: clicExterieur', 1)
                t = t.rstrip()
                t = t[:t.rindex("}")] + "}\n}\n"
        f.write_text(t)
    if etat == "themes":
        # la fenêtre hors écran garde la taille de l'écran factice : la carte prend la taille voulue, et les thèmes du dépôt (lus seulement)
        f = ile / "ChoixTheme.qml"
        t = f.read_text().replace("ct.screen ? ct.screen.width : 1600", "1600").replace("anchors.fill: parent\n        focus: true", "width: ct.largeurFenetre; height: 360\n        focus: true")
        f.write_text(t)
        (root / "home/.local/share/nc").mkdir(parents=True)
        (root / "home/.local/share/nc/themes").symlink_to(DEPOT / "home/.local/share/nc/themes")
        # palettes et fonds du dépôt (lus seulement) : les cartes montrent leurs vraies couleurs et leur fond de départ
        (root / "home/.config/noctalia").mkdir(parents=True, exist_ok=True)
        (root / "home/.config/noctalia/palettes").symlink_to(DEPOT / "home/.config/noctalia/palettes")
        (root / "home/Pictures").mkdir(parents=True, exist_ok=True)
        (root / "home/Pictures/Wallpapers").symlink_to(DEPOT / "home/Pictures/Wallpapers")
    if etat == "carte":
        f = ile / "Etat.qml"
        t, n = re.subn(r"var d = new Date\(\); maintenant = d", "var d = new Date(2026, 0, 1, 12, 30); maintenant = d", f.read_text())
        # Un rectangle opaque aux coins droits fait sortir Qt software en RGB (coins noirs) : à peine transparent, il garde l'alpha
        g = ile / "Ile.qml"
        u, m = re.subn(r"opacity: fen\.pilCachee \? 0 : 1\b", "opacity: fen.pilCachee ? 0 : 0.9999", g.read_text())
        if (n, m) != (1, 1):
            raise SystemExit("rendu-ile : l'heure d'Etat.qml ou l'opacité d'Ile.qml a changé, l'image des cartes ne se fait plus")
        f.write_text(t)
        g.write_text(u)
    if etat == "epinglee":
        # image d'essai (dégradé 1200 x 700, plus grande que la borne de 40 % de l'écran factice) au nom que l'île accepte ;
        # le ménage du démarrage est retiré de la copie, sinon il l'effacerait avant l'épinglage
        w, h = 1200, 700
        brut = b"".join(b"\0" + b"".join(bytes((x * 255 // w, y * 255 // h, 160)) for x in range(w)) for y in range(h))
        def morceau(k, d):
            return struct.pack(">I", len(d)) + k + d + struct.pack(">I", zlib.crc32(k + d) & 0xffffffff)
        (root / "run/nc-epingles").mkdir(mode=0o700)
        (root / "run/nc-epingles/EssaiEpi10.png").write_bytes(b"\x89PNG\r\n\x1a\n" + morceau(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
                                                               + morceau(b"IDAT", zlib.compress(brut)) + morceau(b"IEND", b""))
        f = ile / "shell.qml"
        f.write_text(f.read_text().replace('racine.effacerEpingles("")   //', "//", 1))
    if etat in MUSIQUE:
        f = ile / "Etat.qml"
        t, n = re.subn(r"readonly property var lecteurs:.*", lambda m: FAUX_LECTEUR, f.read_text(), count=1)
        if n != 1:
            raise SystemExit("rendu-ile : la ligne « lecteurs » d'Etat.qml a changé, le faux lecteur ne se pose plus")
        f.write_text(t)
    f = ile / "shell.qml"
    t = f.read_text().replace("Variants {", "Variants {\n        id: vs", 1)
    i = t.rindex("}")                                            # fin du ShellRoot
    f.write_text(t[:i] + PILOTE % {"action": ACTIONS[etat], "attente": ATTENTE, "fenetre": FENETRES.get(etat, "vs.instances[0]")} + t[i:])
    if reglages:
        shutil.copy2(reglages, str(root / "home/.config/nc/reglages.conf"))
    if palette:
        shutil.copy2(palette, str(root / "home/.config/nc/palette-ile.json"))
    return ile


def polices_par_defaut():
    """Polices de l'utilisateur (Material Symbols y est d'ordinaire), lues seulement ; None si absent."""
    d = os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share")
    d = os.path.join(d, "fonts")
    return d if os.path.isdir(d) else None


def config_polices(root, polices):
    """fonts.conf temporaire : celui du système + le dossier de polices ; le cache va dans le dossier temporaire."""
    f = root / "fonts.conf"
    f.write_text('<?xml version="1.0"?>\n<fontconfig>\n<include ignore_missing="yes">/etc/fonts/fonts.conf</include>\n'
                 "<dir>%s</dir>\n<cachedir>%s</cachedir>\n</fontconfig>\n" % (polices, root / "cache/fontconfig"))
    return f


def environnement(root, png, polices=None, echelle=1):
    env = {k: v for k, v in os.environ.items() if k in ("PATH", "LANG", "LC_ALL")}
    env.update(HOME=str(root / "home"), XDG_CONFIG_HOME=str(root / "config"), XDG_DATA_HOME=str(root / "data"),
               XDG_CACHE_HOME=str(root / "cache"), XDG_STATE_HOME=str(root / "state"), XDG_RUNTIME_DIR=str(root / "run"),
               TMPDIR=str(root / "tmp"), QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software", NCR_PNG=str(png),
               DBUS_SESSION_BUS_ADDRESS="unix:path=" + str(root / "run/pas-de-bus"),
               DBUS_SYSTEM_BUS_ADDRESS="unix:path=" + str(root / "run/pas-de-bus-systeme"), NC_LANGUE="fr")
    if echelle != 1:
        env["QT_SCALE_FACTOR"] = str(echelle)
    if polices:
        env["FONTCONFIG_FILE"] = str(config_polices(root, polices))
    return env


def lire_png(chemin):
    """PNG 8 bits RGB ou RGBA (ce que Qt écrit) -> (largeur, hauteur, octets par pixel, lignes d'octets)."""
    d = Path(chemin).read_bytes()
    i, idat, w = 8, b"", None
    while i < len(d):
        n, k = struct.unpack(">I4s", d[i:i + 8])
        c = d[i + 8:i + 8 + n]
        if k == b"IHDR":
            w, h, prof, typ = struct.unpack(">IIBB", c[:10])
            if prof != 8 or typ not in (2, 6):
                raise ValueError("PNG inattendu")
        elif k == b"IDAT":
            idat += c
        i += 12 + n
    bpp = 3 if typ == 2 else 4
    brut, ligne, lignes = zlib.decompress(idat), w * bpp, []
    prec = bytearray(ligne)
    for y in range(h):
        f, cur = brut[y * (ligne + 1)], bytearray(brut[y * (ligne + 1) + 1:(y + 1) * (ligne + 1)])
        for x in range(ligne):
            a = cur[x - bpp] if x >= bpp else 0
            b = prec[x]
            c = prec[x - bpp] if x >= bpp else 0
            if f == 1:
                cur[x] = (cur[x] + a) & 255
            elif f == 2:
                cur[x] = (cur[x] + b) & 255
            elif f == 3:
                cur[x] = (cur[x] + (a + b) // 2) & 255
            elif f == 4:
                pa, pb, pc = abs(b - c), abs(a - c), abs(a + b - 2 * c)
                cur[x] = (cur[x] + (a if pa <= pb and pa <= pc else (b if pb <= pc else c))) & 255
        lignes.append(bytes(cur))
        prec = cur
    return w, h, bpp, lignes


def ecrire_png(chemin, w, h, bpp, lignes, commentaire=""):
    def bloc(k, c):
        return struct.pack(">I", len(c)) + k + c + struct.pack(">I", zlib.crc32(k + c) & 0xffffffff)
    brut = b"".join(b"\0" + l for l in lignes)
    Path(chemin).write_bytes(b"\x89PNG\r\n\x1a\n" + bloc(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2 if bpp == 3 else 6, 0, 0, 0))
                             + (bloc(b"tEXt", b"Comment\0" + commentaire.encode("latin-1")) if commentaire else b"")
                             + bloc(b"IDAT", zlib.compress(brut)) + bloc(b"IEND", b""))


def recadrer(png, cadre, forcer_alpha=False, marge=MARGE):
    """Ne garde de la fenêtre que l'île et « marge » px autour (contour, lueur) ; hors fenêtre : noir.
    forcer_alpha : si Qt a écrit du RGB (le transparent est devenu noir), rend du RGBA : opaque dans le cadre de l'île, transparent autour."""
    x, y, ew, eh, pw, ph = cadre
    w, h, bpp, lignes = lire_png(png)
    e = w / pw if pw else 1
    if forcer_alpha and bpp == 3:
        gauche, haut, droite, bas = (round(v * e) for v in (x, y, x + ew, y + eh))
        lignes = [b"".join(l[i:i + 3] + (b"\xff" if gauche <= i // 3 < droite and haut <= j < bas else b"\0")
                           for i in range(0, w * 3, 3)) for j, l in enumerate(lignes)]
        bpp = 4
    x0, y0 = int(round((x - marge) * e)), int(round((y - marge) * e))
    lw, lh = int(round((ew + 2 * marge) * e)), int(round((eh + 2 * marge) * e))
    noir = bytes(bpp) * lw
    sortie = []
    for j in range(y0, y0 + lh):
        if not 0 <= j < h:
            sortie.append(noir)
            continue
        a, b = max(x0, 0), min(x0 + lw, w)
        sortie.append(bytes(bpp) * (a - x0) + lignes[j][a * bpp:b * bpp] + bytes(bpp) * max(0, x0 + lw - b))
    ecrire_png(png, lw, lh, bpp, sortie)


def png_valide(chemin):
    """Vrai si le PNG est en RGBA (type 6, octet 25 de l'en-tête) et si son coin haut gauche (la marge) est transparent."""
    try:
        with open(str(chemin), "rb") as f:
            if f.read(8) != b"\x89PNG\r\n\x1a\n":
                return False
            f.seek(25)
            if f.read(1) != b"\x06":
                return False
        _, _, bpp, lignes = lire_png(chemin)
        return bpp == 4 and lignes[0][3] == 0
    except (OSError, ValueError, IndexError, zlib.error):
        return False


def rendre(etat, sortie, reglages, palette, polices=None, echelle=1):
    """Un qs par état ; Qt sort parfois du RGB (coins noirs) : jusqu'à 3 essais. Retourne (chemin du PNG ou None, journal)."""
    journal = ""
    for k in range(3):
        # dernier essai : Qt s'obstine en RGB (île carrée et opaque), on refait l'alpha d'après le cadre
        png, journal = essai(etat, sortie, reglages, palette, polices, echelle, k == 2)
        if png and (etat in SANS_ALPHA or png_valide(png)):
            return png, journal
    return None, "PNG sans transparence (RGB au lieu de RGBA) après 3 essais\n" + journal


def essai(etat, sortie, reglages, palette, polices, echelle, forcer_alpha=False):
    racine = Path(tempfile.mkdtemp(prefix="nci-", dir="/tmp"))
    png = Path(sortie) / (etat + ".png")
    try:
        ile = preparer(racine, etat, reglages, palette)
        p = subprocess.Popen(["qs", "--no-color", "--log-rules", "qml.debug=true", "-p", str(ile / "shell.qml")],
                             env=environnement(racine, png, polices, echelle),
                             stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, stdin=subprocess.DEVNULL)
        try:
            journal, _ = p.communicate(timeout=LIMITE)
        except subprocess.TimeoutExpired:
            p.terminate()
            try:
                journal, _ = p.communicate(timeout=10)
            except subprocess.TimeoutExpired:
                p.kill()
                journal, _ = p.communicate()
        m = re.search(r"CADRE (\[.*?\])", journal or "")
        if not (png.exists() and "RENDU ok" in (journal or "") and m):
            return None, journal or ""
        recadrer(png, json.loads(m.group(1)), forcer_alpha, MARGE_CARTE if etat == "carte" else MARGE)
        return png, journal
    finally:
        shutil.rmtree(str(racine), ignore_errors=True)


def cartes_a_refaire():
    """{thème: (réglages de sa pilule, empreinte)} des cartes absentes ou plus à jour. L'empreinte (réglages de l'île du thème
    et fichiers qui la dessinent) est écrite dans le PNG : elle ne peut pas être à jour sans que l'image soit refaite."""
    with tempfile.TemporaryDirectory(prefix="nci-", dir="/tmp") as d:
        charger = runpy.run_path(str(DEPOT / "outils/schema-theme.py"))["charger_reglages"]
        reglages, themes, _ = charger(DEPOT / "home/.local/share/nc/themes", Path(d))
    sortie = {}
    for nom, fichiers in PILULES.items():
        t = themes[nom]
        conf = "STYLE=%s\nILE_DATE=non\nILE_LIGNE=%d\n" % (nom, reglages.ile_ligne(t))
        conf += "".join("%s=%s\n" % kv for kv in sorted(t["reglages"].items()) if kv[0].startswith("ILE_"))
        h = hashlib.sha256(conf.encode())
        for f in (PILULES_COMMUN + " " + fichiers).split():
            h.update((QML / (f + ".qml")).read_bytes())
        png = CARTES / (nom + ".png")
        if not png.is_file() or h.hexdigest().encode() not in png.read_bytes():
            sortie[nom] = (conf, h.hexdigest())
    return sortie


def rendre_cartes(sortie, polices):
    """DOSSIER/THEME.png, deux fois la taille de l'île, pour chaque carte à refaire ; retourne le nombre d'échecs."""
    echecs = 0
    for nom, (conf, empreinte) in cartes_a_refaire().items():
        with tempfile.TemporaryDirectory(prefix="nci-", dir="/tmp") as d:
            reglages = Path(d) / "reglages.conf"
            reglages.write_text(conf)
            png, journal = rendre("carte", d, reglages, None, polices, 2)
            if png:
                ecrire_png(Path(sortie) / (nom + ".png"), *lire_png(png), commentaire=empreinte)
                print(Path(sortie) / (nom + ".png"))
            else:
                echecs += 1
                print("rendu-ile : échec pour la carte « %s »\n%s" % (nom, journal[-1500:]), file=sys.stderr)
    return echecs


def main(argv=None):
    a = argparse.ArgumentParser(description="PNG hors écran de l'île, pour relire l'allure d'un thème.")
    a.add_argument("--sortie", required=True, help="dossier des PNG (hors du dépôt)")
    a.add_argument("--reglages", help="reglages.conf à simuler (CLE=valeur)")
    a.add_argument("--palette", help="palette-ile.json à simuler")
    a.add_argument("--polices", help="dossier de polices lu en plus (défaut : le dossier fonts de l'utilisateur)")
    a.add_argument("--echelle", type=int, default=1, help="1 (défaut), 2 ou 3 : taille de l'image")
    a.add_argument("etats", nargs="+", choices=ETATS, metavar="ETAT", help="un ou plusieurs de : " + ", ".join(ETATS))
    o = a.parse_args(argv)
    if dans_le_depot(o.sortie):
        print("rendu-ile : le dossier de sortie ne doit pas être dans le dépôt", file=sys.stderr)
        return 2
    if o.polices and not os.path.isdir(o.polices):
        print("rendu-ile : dossier de polices introuvable : " + o.polices, file=sys.stderr)
        return 2
    if o.echelle not in (1, 2, 3):
        print("rendu-ile : l'échelle doit être 1, 2 ou 3", file=sys.stderr)
        return 2
    polices = o.polices or polices_par_defaut()
    for f in (o.reglages, o.palette):
        if f and not os.path.isfile(f):
            print("rendu-ile : fichier introuvable : " + f, file=sys.stderr)
            return 2
    if not shutil.which("qs"):
        print("rendu-ile : Quickshell (qs) est absent", file=sys.stderr)
        return 2
    os.makedirs(o.sortie, exist_ok=True)
    code = 0
    for etat in o.etats:
        if etat == "cartes":
            code = 1 if rendre_cartes(o.sortie, polices) else code
            continue
        png, journal = rendre(etat, o.sortie, o.reglages, o.palette, polices, o.echelle)
        if png:
            print(png)
        else:
            code = 1
            print("rendu-ile : échec pour « %s »\n%s" % (etat, journal[-1500:]), file=sys.stderr)
    return code


if __name__ == "__main__":
    sys.exit(main())
