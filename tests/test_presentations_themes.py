"""Lanceur et notification dessinés par un thème (PetalePanneaux.presentations), hors écran dans une copie de l'île :
- le lanceur du thème prend la place qu'il demande ; la pilule, cachée dessous, garde sa taille et revient telle quelle ;
- la saisie, le choix, les espaces et la validation restent ceux de Recherche.qml (mêmes touches) ;
- la notification du thème s'accroche sous la pilule, qui ne s'étire pas ; ses boutons et ses clics restent ceux de
  Banniere.qml ; le partage d'écran la retire tout de suite ;
- fichier absent ou en erreur : le dessin commun, comme avant ;
- verrou du thème (nc-verrou : verrou-<thème>.luau et .json) : image et place, puis tout revient au thème suivant.
Chaque présentation d'essai est écrite dans la copie : ce test ne dépend d'aucun thème, sauf les lanceurs Cyberjaune et Vaporwave."""
from tests import _isolation  # noqa: F401  (HOME, XDG_*, langue : avant tout le reste)
import importlib.util
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
import xml.dom.minidom

DEPOT = Path(__file__).resolve().parents[1]
VERROU = DEPOT / "home/.local/share/noctalia/plugins/nc-verrou"
PLACE = DEPOT / "home/.local/bin/nc-verrou-place"
LUA = shutil.which("lua") or shutil.which("lua5.4") or shutil.which("lua5.3")

OUTILS = """
    var f = vs.instances[0], i = f.ilot, r = {}
    function plus(ms, fn) { Qt.createQmlObject('import QtQuick; Timer { interval: ' + ms + '; running: true }', racine).triggered.connect(fn) }
    function chercher(item, nom) { if (item.objectName === nom) return item; for (var n = 0; n < item.children.length; n++) { var x = chercher(item.children[n], nom); if (x) return x } return null }
    function etat() { return { ile: [Math.round(i.width), Math.round(i.height)], opacite: i.opacity,
                               couche: f.couche ? [Math.round(f.couche.width), Math.round(f.couche.height), Math.round(f.couche.y)] : null } }
"""
LANCEUR = OUTILS + """
    var largeurs = []
    plus(500, function() {
        r.repos = etat()
        i.widthChanged.connect(function() { largeurs.push(Math.round(i.width)) })
        Etat.saisie = "fir"; Etat.chercher(nom)
    })
    plus(1500, function() {
        r.ouvert = etat()
        var champ = chercher(f.cible, "nc-spotlight-champ"), l = null
        for (var x = champ; x && !l; x = x.parent) if (x.resultats !== undefined && x.valider) l = x
        r.propre = !!(l && l.presentation)
        r.focus = champ.activeFocus
        r.nombre = l ? l.resultats.length : -1
        var fond = chercher(f.cible, "nc-spotlight-regie-video")
        r.fond = !!fond && fond.visible
        r.zones = 0
        function compter(item) { if (item.objectName === "nc-spotlight-zone" && item.visible) r.zones++; for (var n = 0; n < item.children.length; n++) compter(item.children[n]) }
        compter(f.cible)
        if (l) { l.changerEspace("actions"); r.espace = l.espace; l.changerEspace("applis") }
        champ.text = ""
    })
    plus(2100, function() { r.vide = etat(); Etat.fermer() })
    plus(3200, function() { r.fin = etat(); r.largeurs = largeurs; console.log("PRESENTATION " + JSON.stringify(r)) })
"""
NOTIFICATION = OUTILS + """
    var agi = 0
    var notif = { id: "essai", synthetique: true, appName: "Messagerie", summary: "Camille", body: "On se retrouve à 18 h ?", image: "",
                  appIcon: "", desktopEntry: "", urgency: 1, actions: [{ identifier: "ok", text: "Répondre", invoke: function() { agi++ } }],
                  resident: false, hasInlineReply: false, hints: {} }
    plus(500, function() { r.repos = etat(); Notifs.montrer(notif) })
    plus(1300, function() {
        r.montree = etat()
        var p = chercher(f.cible, "essai-presentation")
        r.propre = !!p
        if (p) { r.texte = [p.banniere.appli, p.banniere.titre, p.banniere.texte, p.banniere.boutons.length]; p.banniere.agir(p.banniere.boutons[0]) }
        r.agi = agi
    })
    plus(1400, function() { r.depart = etat() })                    // elle s'en va, encore dessinée
    plus(2200, function() { r.partie = etat(); Notifs.montrer(Object.assign({}, notif, { id: "essai2" })) })
    plus(2900, function() { r.seconde = etat(); Partage.silence = true; Notifs.banniere = null; r.partage = etat(); Partage.silence = false })
    // Thème changé pendant qu'une notification est affichée : son dessin change aussi
    plus(3000, function() { Notifs.montrer(Object.assign({}, notif, { id: "essai3" })) })
    plus(3300, function() { Reglages.valeurs = Object.assign({}, Reglages.valeurs, { STYLE: r.autre = Couleurs.themeActif === "cyberjaune" ? "vaporwave" : "cyberjaune" }) })
    plus(3600, function() { r.change = [Couleurs.themeActif === r.autre, !chercher(f.cible, "essai-presentation"), f.couche !== null] })
    plus(3700, function() { console.log("PRESENTATION " + JSON.stringify(r)) })
"""
BANNIERE = """import QtQuick
Rectangle {
    required property var banniere
    readonly property int largeurVoulue: 480
    readonly property int hauteurVoulue: 122
    objectName: "essai-presentation"
    opacity: banniere.entree * (1 - banniere.sortie)
}
"""


def charger_rendu():
    spec = importlib.util.spec_from_file_location("rendu_ile_presentations", DEPOT / "outils/rendu-ile.py")
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


def jouer(style, scenario, fichiers, polices=None):
    """fichiers : {nom: contenu, ou None pour le retirer} dans la copie de l'île ; polices : dossier de polices lu en plus."""
    m = charger_rendu()
    m.ACTIONS["fermee"] = scenario
    m.ATTENTE = 4200
    preparer = m.preparer

    def avec_fichiers(*a):
        ile = preparer(*a)
        for nom, texte in fichiers.items():
            if texte is None:
                (ile / nom).unlink()
            else:
                (ile / nom).write_text(texte)
        return ile
    m.preparer = avec_fichiers
    with tempfile.TemporaryDirectory(prefix="nct-present-") as d:
        conf = Path(d) / "reglages.conf"
        conf.write_text("STYLE=" + style + "\n")
        _, journal = m.essai("fermee", d, str(conf), None, polices, 1)        # l'image ne sert pas : un seul essai
    t = re.search(r"PRESENTATION (\{.*\})", journal)
    return (json.loads(t.group(1)) if t else None), journal


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class Presentations(unittest.TestCase):
    def jouer(self, *a):
        r, journal = jouer(*a)
        self.assertIsNotNone(r, journal[-3000:])
        for erreur in ("ReferenceError", "TypeError", "Binding loop", "Cannot anchor", "Unable to assign"):
            self.assertNotIn(erreur, journal)
        return r

    def test_lanceur_du_theme(self):
        r = self.jouer("cyberjaune", LANCEUR, {})
        self.assertTrue(r["propre"])
        self.assertEqual((r["repos"]["opacite"], r["ouvert"]["opacite"], r["fin"]["opacite"]), (1, 0, 1))
        self.assertGreater(r["ouvert"]["couche"][0], 600)
        self.assertGreater(r["ouvert"]["couche"][1], r["vide"]["couche"][1], "la porte se referme quand la saisie est vide")
        self.assertIsNone(r["fin"]["couche"])
        self.assertEqual(r["fin"]["ile"], r["repos"]["ile"])
        self.assertEqual(r["largeurs"], [], "la pilule cachée ne change pas de taille")
        self.assertTrue(r["focus"], "la saisie garde le clavier dans la présentation")
        self.assertEqual((r["nombre"], r["zones"], r["espace"]), (2, 2, "actions"))

    def test_lanceur_absent_ou_casse(self):
        for contenu in (None, "import QtQuick\nItem { propriete inconnue }\n", "import QtQuick\nItem { required property var absente }\n"):
            with self.subTest(contenu=contenu):
                r = self.jouer("cyberjaune", LANCEUR, {"LanceurCyberjaune.qml": contenu})
                self.assertFalse(r["propre"])
                self.assertIsNone(r["ouvert"]["couche"])
                self.assertEqual((r["ouvert"]["ile"][0], r["ouvert"]["opacite"], r["nombre"], r["zones"]), (348, 1, 2, 2))

    def test_fond_de_l_ancien_lanceur(self):
        """Vaporwave avait déjà un lanceur à lui dans Recherche.qml : son fond ne reste pas derrière le nouveau."""
        for fichiers, propre in (({}, True), ({"LanceurVaporwave.qml": None}, False)):
            with self.subTest(propre=propre):
                r = self.jouer("vaporwave", LANCEUR, fichiers)
                self.assertEqual((r["propre"], r["fond"]), (propre, not propre))

    def test_notification_du_theme(self):
        for style, nom in (("cyberjaune", "Cyberjaune"), ("vaporwave", "Vaporwave")):
            with self.subTest(style=style):
                r = self.jouer(style, NOTIFICATION, {"Banniere" + nom + ".qml": BANNIERE})
                self.assertTrue(r["propre"])
                pilule = r["repos"]["ile"]
                for cle in ("montree", "depart", "partie", "seconde", "partage"):
                    self.assertEqual((r[cle]["ile"], r[cle]["opacite"]), (pilule, 1), cle)
                self.assertEqual(r["montree"]["couche"][:2], [480, 122])
                self.assertGreaterEqual(r["montree"]["couche"][2], pilule[1], "sous la pilule")
                self.assertEqual((r["texte"], r["agi"]), (["Messagerie", "Camille", "On se retrouve à 18 h ?", 1], 1))
                self.assertIsNotNone(r["depart"]["couche"], "le départ se voit")
                self.assertIsNone(r["partie"]["couche"])
                self.assertIsNotNone(r["seconde"]["couche"])
                self.assertIsNone(r["partage"]["couche"], "écran partagé : retirée tout de suite")
                self.assertEqual(r["change"], [True, True, True], "le dessin suit le thème choisi")

    def test_notification_sans_presentation(self):
        for contenu in ("Item { casse }", "Item { required property var absente }"):
            with self.subTest(contenu=contenu):
                r = self.jouer("cyberjaune", NOTIFICATION, {"BanniereCyberjaune.qml": "import QtQuick\n" + contenu + "\n"})
                self.assertFalse(r["propre"])
                self.assertIsNone(r["montree"]["couche"])
                self.assertEqual(r["montree"]["ile"][0], 400)


# heure.luau exécuté en entier par lua, avec un faux Noctalia ; chaque rendu écrit « N images, opacités, taille »
NOCTALIA_LUA = r"""
local HOME, quand = os.getenv("HOME"), tonumber(arg[2])
local vraie = os.date
os.time = function() return quand end
os.date = function(f, t)
  assert(not string.find(f, "%%[^aAbBcdHIjmMpSUwWxXyYzZ%%]"), "os.date : « " .. f .. " » n'existe pas en Luau")
  return vraie(f, t or quand)
end
local function lire(p) local f = io.open(p) if not f then return nil end local s = f:read("a") f:close() return s end
noctalia = { getenv = os.getenv, readFile = lire, fileExists = function(p) return lire(p) ~= nil end, setUpdateInterval = function() end,
  expandPath = function(p) return (string.gsub(p, "^~", HOME)) end, mkdirAll = function(p) os.execute("mkdir -p '" .. p .. "'") end,
  listDir = function() return {} end, removeFile = os.remove, runAsync = function(_, f) f({ stdout = "Essai\n" }) end,
  writeFile = function(p, s) local f = assert(io.open(p, "w")) f:write(s) f:close() return true end }
ui = setmetatable({}, { __index = function(_, n) return function(p, e) return { type = n, props = p, children = e } end end })
require = function(nom) return assert(loadfile(arg[1] .. "/" .. nom))() end
desktopWidget = { render = function(a)
  print("RENDU " .. a.props.width .. " " .. a.props.height)
  for _, e in ipairs(a.children) do print(e.type, e.props.opacity, e.props.path or e.props.text) end
end }
assert(loadfile(arg[1] .. "/heure.luau"))()
quand = quand + 60
update()
"""
THEME_LUA = """return { largeur = 1000, hauteur = 560, svg = function(c)
  return '<svg xmlns="http://www.w3.org/2000/svg"><text fill="' .. c.couleurs.mPrimary .. '">' .. table.concat({ c.jour, c.t.day, c.mois,
    c.tr("S", "W") .. c.semaine, c.heure .. ":" .. c.minute, c.message }, "|") .. "</text></svg>" end }
"""
COULEURS = json.dumps({"m" + n: "#%06x" % (0x101010 * i) for i, n in enumerate(
    ("Primary", "OnPrimary", "Secondary", "OnSecondary", "Tertiary", "OnTertiary", "Error", "OnError", "Surface", "SurfaceContainer",
     "OnSurface", "SurfaceVariant", "OnSurfaceVariant", "Outline"), 1)})


class VerrouDuTheme(unittest.TestCase):
    def setUp(self):
        d = tempfile.TemporaryDirectory(prefix="nct-verrou-")
        self.addCleanup(d.cleanup)
        self.home = Path(d.name)
        self.greffon = self.home / ".local/share/noctalia/plugins/nc-verrou"
        shutil.copytree(VERROU, self.greffon)
        for x in (".config/nc", ".config/noctalia", ".local/state/noctalia", "run", "bin"):
            (self.home / x).mkdir(parents=True)
        (self.home / ".config/noctalia/colors.json").write_text(COULEURS)
        self.env = {"HOME": d.name, "XDG_RUNTIME_DIR": d.name + "/run", "PATH": d.name + "/bin:/usr/bin:/bin", "TMPDIR": d.name, "TZ": "UTC"}

    def style(self, nom):
        (self.home / ".config/nc/style.conf").write_text("ILE_STYLE=noir\nSTYLE=" + nom + "\n")

    def places(self, nom, dossier=".config/noctalia"):
        """Ce que nc-verrou-place écrit quand il a posé le verrou d'un thème."""
        (self.home / dossier).mkdir(parents=True, exist_ok=True)
        (self.home / dossier / "zx-verrou.toml").write_text("# Écrit par nc-verrou-place\n# Places du thème " + nom + "\n\n[x]\n")

    def heure(self, quand, langue="fr", message=""):
        (self.home / ".config/nc/reglages.conf").write_text("VERROU_MESSAGE=" + message + "\n")
        (self.home / "faux.lua").write_text(NOCTALIA_LUA)
        r = subprocess.run([LUA, str(self.home / "faux.lua"), str(self.greffon), str(quand)], capture_output=True, text=True, timeout=30,
                           env=dict(self.env, NC_LANGUE=langue))
        self.assertEqual(r.returncode, 0, r.stderr)
        return [[ligne.split("\t") for ligne in x.splitlines()] for x in r.stdout.split("RENDU ")[1:]]

    @unittest.skipUnless(LUA, "lua absent")
    def test_image_du_theme(self):
        self.style("essai")
        self.places("essai")
        (self.greffon / "verrou-essai.luau").write_text(THEME_LUA)
        premier, second = self.heure(1798462380, message="<Léa> & co")          # lundi 28 décembre 2026, 12:53
        self.assertEqual(premier[0], ["1000 560"])
        self.assertEqual([(x[0], x[1]) for x in premier[1:]], [("image", "1"), ("image", "0")])
        self.assertEqual(premier[2][2], second[1][2], "la minute suivante était déjà chargée : l'heure ne clignote pas")
        restent = sorted((self.home / "run/nc-verrou").iterdir())
        self.assertEqual(restent, sorted(Path(x[2]) for x in second[1:]), "les images des minutes passées sont effacées")
        texte = Path(second[1][2]).read_text()
        self.assertIn("lundi|28|décembre|S53|12:54|&lt;Léa&gt; &amp; co", texte)
        self.assertIn('fill="#101010"', texte)
        for quand, semaine in ((1798761600, "W53"), (1798934400, "W53"), (1799020800, "W1"), (1735560000, "W1"), (1609502400, "W53")):
            self.assertIn("|" + semaine + "|", Path(self.heure(quand, "en")[1][1][2]).read_text(), quand)

    @unittest.skipUnless(LUA, "lua absent")
    def test_sans_fichier_ou_casse_dessin_commun(self):
        self.style("essai")
        self.places("essai")
        for contenu in (None, "return 3", "return { largeur = 1, hauteur = 1, svg = function() error('x') end }", "syntaxe ("):
            if contenu:
                (self.greffon / "verrou-essai.luau").write_text(contenu)
            with self.subTest(contenu=contenu):
                for rendu in self.heure(1798462380):
                    self.assertEqual(rendu[0], ["640 280"])
                    self.assertEqual([x[0] for x in rendu[1:]], ["glyph", "label", "label"])

    @unittest.skipUnless(LUA, "lua absent")
    def test_echec_passager_sans_image_oubliee(self):
        """Le dessin de la minute d'après échoue une fois : l'image déjà écrite est effacée au dessin suivant."""
        self.style("essai")
        self.places("essai")
        (self.greffon / "verrou-essai.luau").write_text(THEME_LUA.replace("svg = function(c)", "svg = function(c) n = (n or 0) + 1 assert(n ~= 2)"))
        premier, second = self.heure(1798462380)
        self.assertEqual((premier[0], second[0]), (["640 280"], ["1000 560"]))
        self.assertEqual(sorted((self.home / "run/nc-verrou").iterdir()), sorted(Path(x[2]) for x in second[1:]))

    @unittest.skipUnless(LUA, "lua absent")
    def test_places_pas_posees_dessin_commun(self):
        """Le dessin du thème n'est pris qu'une fois ses places posées (Python sans tomllib, écran éteint, thème tout juste changé)."""
        self.style("essai")
        (self.greffon / "verrou-essai.luau").write_text(THEME_LUA)
        toml = self.home / ".config/noctalia/zx-verrou.toml"

        def taille():
            return {rendu[0][0] for rendu in self.heure(1798462380)}
        self.assertEqual(taille(), {"640 280"}, "aucun fichier de places")
        toml.write_text("# Écrit par nc-verrou-place\n\n[lockscreen_widgets.widget.h]\n")
        self.assertEqual(taille(), {"640 280"}, "places communes")
        for autre in ("noctalia", "essai-nuit", "mon-essai"):
            self.places(autre)
            self.assertEqual(taille(), {"640 280"}, "places d'un autre thème : " + autre)
        self.places("essai")
        self.assertEqual(taille(), {"1000 560"})
        # Même dossier que nc-verrou-place : NOCTALIA_CONFIG_HOME, puis XDG_CONFIG_HOME, puis ~/.config
        self.env["XDG_CONFIG_HOME"] = str(self.home / "xdg")
        self.assertEqual(taille(), {"640 280"}, "XDG_CONFIG_HOME sans places")
        self.places("essai", "xdg/noctalia")
        self.assertEqual(taille(), {"1000 560"})
        self.env["NOCTALIA_CONFIG_HOME"] = str(self.home / "propre")
        self.assertEqual(taille(), {"640 280"}, "NOCTALIA_CONFIG_HOME sans places")
        self.places("essai", "propre/noctalia")
        self.assertEqual(taille(), {"1000 560"})

    @unittest.skipUnless(LUA, "lua absent")
    def test_accent_trop_pale(self):
        """Palette d'un fond d'écran clair : l'accent (1,73:1 sur le papier) est foncé avant de servir à écrire ; un accent lisible reste tel quel."""
        def lum(c):
            v = [int(c[i:i + 2], 16) / 255 for i in (1, 3, 5)]
            v = [x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in v]
            return .2126 * v[0] + .7152 * v[1] + .0722 * v[2] + .05
        couleurs = self.home / ".config/noctalia/colors.json"
        (self.greffon / "verrou-essai.luau").write_text(THEME_LUA.replace("c.couleurs.mPrimary", "c.accentTexte"))
        for accent, garde in (("#9ac322", False), ("#304400", True)):
            couleurs.write_text(json.dumps({"mPrimary": accent, "mOnPrimary": "#474747", "mSurface": "#e9edde", "mOnSurface": "#1a1b18"}))
            for nom in ["essai"] + sorted(f.stem[len("verrou-"):] for f in VERROU.glob("verrou-*.luau")):
                self.style(nom)
                self.places(nom)
                svg = Path(self.heure(1798462380)[1][1][2]).read_text()
                with self.subTest(theme=nom, accent=accent):
                    if nom == "essai":
                        ecrit = re.search('fill="(#[0-9a-f]{6})"', svg)[1]
                        self.assertGreaterEqual(lum("#e9edde") / lum(ecrit), 4.45)
                        self.assertEqual(ecrit == accent, garde)
                    elif not garde:
                        self.assertIsNone(re.search('<text[^>]*fill="' + accent, svg))

    @unittest.skipUnless(LUA, "lua absent")
    def test_verrous_livres(self):
        """Chaque verrou-<thème>.luau du dépôt rend un SVG bien formé, avec l'heure et le message, et a sa place."""
        for f in sorted(VERROU.glob("verrou-*")):
            nom = f.stem[len("verrou-"):]
            with self.subTest(fichier=f.name):
                self.assertTrue((DEPOT / "home/.local/share/nc/themes" / (nom + ".json")).exists())
                self.assertTrue(f.with_suffix(".json").exists() and f.with_suffix(".luau").exists())
                for genre, p in json.loads(f.with_suffix(".json").read_text()).items():
                    self.assertIn(genre, ("nc/verrou:heure", "nc/verrou:musique", "login_box", "nc/verrou:batterie"))
                    self.assertTrue(0 <= p["cx"] <= 1600 and 0 <= p["cy"] <= 1000)
                    self.assertLessEqual(set(p), {"cx", "cy", "box_width", "box_height", "settings"})
                self.style(nom)
                self.places(nom)
                for langue in ("fr", "en"):
                    rendus = self.heure(1798462380, langue, "Un <mot> & 'deux'")[1:]    # la première image est effacée à la minute suivante
                    self.assertTrue(rendus)
                    for rendu in rendus:
                        self.assertEqual(rendu[1][0], "image", "dessin commun : le verrou du thème est en erreur")
                        svg = xml.dom.minidom.parse(rendu[1][2]).toxml()
                        self.assertIn("&lt;mot&gt;", svg)

    @unittest.skipIf(sys.version_info < (3, 11), "tomllib (Python 3.11) requis par nc-verrou-place")
    def test_place_du_theme_puis_retour(self):
        for nom, texte in (("hyprctl", """echo '[{"name": "eDP-1", "width": 3200, "height": 2000, "scale": 2.0}]'"""), ("noctalia", "exit 0")):
            (self.home / "bin" / nom).write_text("#!/bin/sh\n" + texte + "\n")
            (self.home / "bin" / nom).chmod(0o755)
        config = """[lockscreen_widgets]
widget_order = ["h", "m"]
[lockscreen_widgets.widget.h]
type = "nc/verrou:heure"
box_width = 640.0
box_height = 280.0
[lockscreen_widgets.widget.m]
type = "login_box"
box_width = 360.0
[lockscreen_widgets.widget.m.settings]
input_opacity = 0.35
show_media = false
show_caps_lock = true
"""
        etat = config.replace("box_width = 640.0", "box_width = 640.0\ncx = 1.0\ncy = 1.0").replace("0.35", "0.5").replace("lock = true", "lock = false")
        (self.home / ".config/noctalia/config.toml").write_text(config)
        reglages = self.home / ".local/state/noctalia/settings.toml"
        reglages.write_text(etat)
        import tomllib

        def lancer(style):
            self.style(style)
            r = subprocess.run([sys.executable, str(PLACE)], env=self.env, capture_output=True, text=True, timeout=30)
            self.assertEqual((r.returncode, r.stderr), (0, ""))
            texte = (self.home / ".config/noctalia/zx-verrou.toml").read_text()
            return texte, tomllib.loads(texte)["lockscreen_widgets"]["widget"], tomllib.loads(reglages.read_text())["lockscreen_widgets"]["widget"]
        avant, _, mien = lancer("sans-verrou")
        self.assertNotIn("box_width", avant)
        self.assertEqual((mien["h"]["cx"], mien["h"]["cy"], mien["m"]["settings"]["input_opacity"]), (800.0, 300.0, 0.5), "ton réglage est gardé")
        (self.greffon / "verrou-essai.luau").write_text(THEME_LUA)
        (self.greffon / "verrou-essai.json").write_text(json.dumps({
            "nc/verrou:heure": {"cx": 320, "cy": 440, "box_width": 340, "box_height": 880},
            "login_box": {"cx": 320, "cy": 765, "box_width": 270, "settings": {"input_opacity": 0.0, "show_media": False}}}))
        _, pose, mien = lancer("essai")
        for ou in (pose, mien):
            self.assertEqual([ou["h"][c] for c in ("cx", "cy", "box_width", "box_height")], [320.0, 440.0, 340.0, 880.0])
            self.assertEqual((ou["m"]["settings"]["input_opacity"], ou["m"]["settings"]["show_media"]), (0.0, False))
        apres, _, mien = lancer("sans-verrou")
        self.assertEqual(apres, avant)
        self.assertEqual((mien["h"]["box_width"], mien["h"]["box_height"], mien["m"]["settings"]["input_opacity"]), (640.0, 280.0, 0.35))
        self.assertFalse(mien["m"]["settings"]["show_caps_lock"], "ton réglage, que le thème ne touchait pas, est gardé")
        # Dessin absent, ou écran où le champ de Noctalia (240 points au moins) déborderait du dessin : places communes
        (self.greffon / "verrou-essai.luau").unlink()
        self.assertEqual(lancer("essai")[0], avant)
        (self.greffon / "verrou-essai.luau").write_text(THEME_LUA)
        for ecran, tient in (("1920, \"height\": 1080, \"scale\": 1.25", True), ("1366, \"height\": 768, \"scale\": 1.0", False),
                             ("1920, \"height\": 1080, \"scale\": 2.0", False)):
            (self.home / "bin/hyprctl").write_text("#!/bin/sh\necho '[{\"name\": \"eDP-1\", \"width\": " + ecran + "}]'\n")
            self.assertEqual("# Places du thème essai\n" in lancer("essai")[0], tient, ecran)


if __name__ == "__main__":
    unittest.main()
