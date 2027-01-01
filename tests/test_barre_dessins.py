"""Barre dessinée par un thème (PetalePanneaux.barrePropre, DessinBarre.qml), hors écran dans une copie de l'île :
- le dessin de la pastille connaît son groupe, son côté, sa place, et ses marges s'ajoutent sans rogner le contenu ;
- bureaux et heure du thème : mêmes clics (BureauZone.qml) et même texte ;
- fichier absent ou en erreur, thème sans barre : la pastille commune, à la même taille ;
- un dessin ne sert que dans son sens : debout pour Matrice, couché pour les autres ; dans l'autre sens, la pastille commune.
Les dessins d'essai sont écrits dans la copie ; les vrais (Barre*.qml du dépôt) sont ensuite tous chargés une fois, avec les mêmes clics."""
from tests import _ile_hors_ecran as H
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

FAUX_HYPRLAND = """pragma Singleton
import QtQuick
QtObject {
    id: h
    property var clics: []
    property int vu: 2
    property int ouverts: 3
    readonly property var focusedMonitor: ({ name: "essai" })
    readonly property var activeToplevel: null
    readonly property var toplevels: ({ values: [] })
    readonly property var workspaces: ({ values: [1, 2, 3].filter(i => i <= ouverts).map(i => ({ id: i, name: String(i), monitor: focusedMonitor, active: i === vu, focused: i === vu, urgent: false,
        toplevels: { values: i < 3 ? [{}] : [] }, activate: () => h.clics = h.clics.concat([i]) })) })
    signal rawEvent(var e)
    function monitorFor(e) { return focusedMonitor }
}
"""
PASTILLE = """import QtQuick
Item {
    objectName: "dessin-pastille"
    required property var pastille
    readonly property real margeDebut: 9
    readonly property real margeFin: 3
    readonly property int tailleTexte: 15
}
"""
BUREAUX = """import QtQuick
Row {
    required property var bureaux
    Repeater {
        model: bureaux.bureaux
        Item {
            required property var modelData
            objectName: "bureau-" + bureaux.nom(modelData) + (bureaux.actif(modelData) ? "-actif" : bureaux.occupe(modelData) ? "-occupe" : bureaux.montreNom(modelData) ? "-vide" : "-muet")
            width: 30; height: 20
            BureauZone { anchors.fill: parent; bureaux: parent.parent.bureaux; bureau: parent.modelData }
        }
    }
}
"""
HEURE = """import QtQuick
Item { objectName: "dessin-heure"; required property var widget; readonly property string lu: widget.affichage; implicitWidth: 70; implicitHeight: 18 }
"""
DESSINS = {"BarreCyberjaune.qml": PASTILLE, "BureauxCyberjaune.qml": BUREAUX, "HeureCyberjaune.qml": HEURE,
           "BatterieCyberjaune.qml": None, "FondBarreCyberjaune.qml": None}
SANS_DESSIN = {"BarreNoctalia.qml": None, "BureauxNoctalia.qml": None}       # la pastille commune : Noctalia a aussi son dessin
SHELL = """import QtQuick
import QtQuick.Window
import Quickshell
import QtTest
ShellRoot {
    id: racine
%s
    readonly property var barre: ({ position: "%s", thickness: 34, capsule_padding: 8, widget_spacing: 6, capsule_group: [] })
    readonly property var definitions: ({ vide: { type: "text", text: "" }, mot: { type: "text", text: "Bonjour" }, b: { type: "workspaces", labels_only_when_occupied: true }, h: { type: "clock", format: "%%H:%%M" } })
    function zones(item) { return (item.bureau && item.bureaux ? [item] : []).concat(...Array.from(item.children).map(zones)) }
    function ecrits(item, mot) {       // où ce texte est écrit : le milieu de chaque exemplaire visible
        return (item.visible && item.text === mot ? [Math.round(item.mapToItem(ligne, item.width / 2, 0).x)] : []).concat(...Array.from(item.children).map(c => ecrits(c, mot)))
    }
    TestEvent { id: souris }
    QtObject {
        id: bande
        readonly property var barre: racine.barre
        readonly property color couleurFond: "#111111"
        readonly property var teinte: (n, d) => d
        readonly property Item debut: ligne
        readonly property Item centre: Item {}
        readonly property Item fin: Item { x: 900; width: 200 }
    }
    Window {
        id: fenetre
        visible: true; width: 1200; height: 200
        DessinBarre { id: fondBande; width: 1200; height: 34; genre: "FondBarre"; donnees: ({ bande: bande }) }
        Row {
            id: ligne
            Repeater {
                id: rep
                property int revision: 0
                onItemAdded: revision++
                onItemRemoved: revision++
                model: [{ groupe: null, membres: ["vide"] }, { groupe: { id: "accueil" }, membres: ["mot", "vide"] }, { groupe: null, membres: ["b"] }, { groupe: { id: "heure" }, membres: ["h"] }]
                PastilleBarre {
                    required property var modelData
                    required property int index
                    cote: "end"; rang: index; rangee: rep
                    modele: modelData; barre: racine.barre; definitions: racine.definitions
                    ecran: null; police: "sans"; teinte: (n, d) => d
                }
            }
        }
    }
    Timer { interval: 900; running: true; onTriggered: {
        const r = { pastilles: [], fonds: 0 }
        for (let i = 0; i < rep.count; i++) {
            const p = rep.itemAt(i), dessin = trouver(p, "dessin-pastille")
            r.pastilles.push([p.nom, p.cote, p.premier, p.dernier, Math.round(p.width), Math.round(p.height), !!dessin && dessin.pastille === p])
            for (const c of p.children) if (c.radius !== undefined && c.visible) r.fonds++
        }
        const m = rep.itemAt(1).children, contenu = m[m.length - 1]
        r.marges = [Math.round(contenu.x), Math.round(rep.itemAt(1).width - contenu.x - contenu.width)]
        const h = trouver(ligne, "dessin-heure")
        r.heure = h ? h.lu : ""
        r.bureaux = ["bureau-1-occupe", "bureau-2-actif", "bureau-3-muet"].map(n => !!trouver(ligne, n))
        zones(ligne).forEach(z => souris.mouseClick(z, z.width / 2, z.height / 2, Qt.LeftButton, Qt.NoModifier, 0))
        r.clics = Hyprland.clics
        r.bande = !!fondBande.item
        r.numeros = [ecrits(ligne, "2")]           // au repos sur le bureau 2, puis à l'instant où l'on passe au 1
        Hyprland.vu = 1
        r.numeros.push(ecrits(ligne, "1"))
        const w = zones(ligne)[0].bureaux
        Hyprland.ouverts = 1                       // les autres, vides, disparaissent aussitôt
        r.reste = [ecrits(ligne, "1")[0], Math.round(w.mapToItem(ligne, w.implicitWidth, 0).x)]
        console.log("BARRE " + JSON.stringify(r)); Qt.quit()
    } }
}
"""


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class BarreDessinee(unittest.TestCase):
    def jouer(self, style, fichiers, position="bottom"):
        with tempfile.TemporaryDirectory(prefix="nct-barre-") as d:
            root = Path(d)
            for s in ("run", "bin", "home", "cache", "state", "data", "config/nc", "tmp"):
                (root / s).mkdir(mode=0o700, parents=True)
            (root / "config/nc/reglages.conf").write_text("STYLE=" + style + "\n")
            ile = root / "ile"
            shutil.copytree(H.QML, ile)
            for f in ile.glob("WidgetBarre*.qml"):
                f.write_text(f.read_text().replace("import Quickshell.Hyprland\n", ""))
            (ile / "Hyprland.qml").write_text(FAUX_HYPRLAND)
            for nom, texte in fichiers.items():
                if texte is None:
                    (ile / nom).unlink(missing_ok=True)
                else:
                    (ile / nom).write_text(texte)
            (ile / "shell.qml").write_text(SHELL % (H.OUTILS, position))
            env = H.environnement(root, DBUS_SESSION_BUS_ADDRESS="unix:path=/nonexistent", DBUS_SYSTEM_BUS_ADDRESS="unix:path=/nonexistent")
            env["XDG_CONFIG_HOME"] = env["HOME"] + "/.config"
            (root / "home/.config").symlink_to(root / "config")
            r = subprocess.run(["qs", "--no-color", "-p", str(ile / "shell.qml")], env=env, capture_output=True, text=True, timeout=30, stdin=subprocess.DEVNULL)
        journal = r.stdout + r.stderr
        t = re.search(r"BARRE (\{.*\})", journal)
        self.assertIsNotNone(t, journal[-3000:])
        for erreur in ("ReferenceError", "TypeError", "Binding loop", "Unable to assign"):
            self.assertNotIn(erreur, journal)
        return json.loads(t.group(1))

    def test_dessins_du_theme(self):
        r = self.jouer("cyberjaune", DESSINS)
        commun = self.jouer("noctalia", SANS_DESSIN)
        self.assertEqual([p[:4] for p in r["pastilles"]], [["vide", "end", True, False], ["accueil", "end", True, False], ["b", "end", False, False], ["heure", "end", False, True]],
                         "la pastille vide ne compte pas comme voisine")
        self.assertTrue(all(p[6] for p in r["pastilles"]))
        self.assertEqual((r["fonds"], commun["fonds"]), (0, 2), "le dessin remplace le Rectangle")
        self.assertEqual(r["marges"], [8 + 9, 8 + 3], "un widget vide ne prend pas de place")
        self.assertEqual(r["pastilles"][0][4], 0, "rien à montrer : aucune marge")
        self.assertRegex(r["heure"], r"^\d\d:\d\d$")
        self.assertEqual((r["bureaux"], r["clics"]), ([True] * 3, [1, 2, 3]))

    def test_sans_dessin_la_pastille_commune(self):
        commun = self.jouer("noctalia", SANS_DESSIN)
        absents = dict.fromkeys(DESSINS)
        cas = {"absent": absents, "illisible": dict(absents, **{"BarreCyberjaune.qml": "import QtQuick\nItem { propriete inconnue }\n"}),
               "pas créé": dict(DESSINS, **{"BureauxCyberjaune.qml": "import QtQuick\nItem { required property var absente }\n"})}
        for nom, fichiers in cas.items():
            with self.subTest(cas=nom):
                self.assertEqual(self.jouer("cyberjaune", fichiers), commun)

    def test_dessins_du_depot(self):
        themes = dict(re.findall(r'"([\w-]+)": \{[^}]*barre: "(\w+\.qml)"', (H.QML / "PetalePanneaux.qml").read_text()))
        self.assertIn("cyberjaune", themes)
        commun = self.jouer("noctalia", {}, "right")
        for style, fichier in themes.items():
            if (H.QML / fichier).is_file():
                with self.subTest(theme=style):
                    debout = style == "matrice"
                    r = self.jouer(style, {}, "left" if debout else "bottom")
                    self.assertEqual((r["fonds"], r["clics"]), (0, [1, 2, 3]))
                    self.assertEqual(r["bande"], (H.QML / ("Fond" + fichier)).is_file())
                    self.assertTrue(all(p[4 if debout else 5] <= 34 for p in r["pastilles"]), r["pastilles"])
                    if not debout:         # le même thème, barre mise sur le côté
                        r = self.jouer(style, {}, "right")
                        self.assertEqual((r["pastilles"], r["fonds"], r["clics"]), (commun["pastilles"], commun["fonds"], [1, 2, 3]))

    def test_le_repere_plein_emporte_son_numero(self):
        """Repère plein qui glisse : le numéro du bureau affiché n'est écrit que dedans, et part avec lui. Écrit aussi à sa place,
        il se voyait à côté du repère le temps qu'il arrive."""
        for style in ("apple", "brutaliste", "clair-neutre", "cyberjaune", "dracula", "everforest", "gruvbox", "synthwave"):
            with self.subTest(theme=style):
                r = self.jouer(style, {})
                repos, depart = r["numeros"]
                self.assertEqual((len(repos), len(depart)), (1, 1), "un seul exemplaire du numéro")
                self.assertLessEqual(abs(repos[0] - depart[0]), 2, "il part de la place du repère")
                self.assertLess(r["reste"][0], r["reste"][1] - 5, "un bureau vide disparaît : le repère reste dans la rangée")

    def test_barre_verticale_dessin_commun(self):
        self.assertEqual(self.jouer("cyberjaune", DESSINS, "left"), self.jouer("noctalia", {}, "left"))


if __name__ == "__main__":
    unittest.main()
