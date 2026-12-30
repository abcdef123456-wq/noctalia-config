"""Dessins SVG écrits dans le code : gravés à la finesse de l'écran, jamais agrandis après coup (flous à l'échelle 1,6)."""
import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

from tests import _ile_hors_ecran as H

SHELL = """import QtQuick
import QtQuick.Window
import Quickshell
import "ImageSvg.js" as Svg
import "EstampeKanagawa.js" as Estampe
import "PointsMatrice.js" as Points
import "FleursRoseAube.js" as Fleurs
ShellRoot {
    Window {
        id: fen; width: 300; height: 100; visible: true
        readonly property var sources: [Svg.image(40, 30, ""), Svg.image(40, 30, "", "-5 -5 40 30"), Estampe.image(40, 30, ""), Points.image(40, 30, ""), Fleurs.touffe(40, 30, [], {})]
        Repeater { id: images; model: fen.sources; Image { required property string modelData; width: 40; height: 30; source: modelData; sourceSize: Qt.size(120, 90) } }
        DessinSvg { id: dessin; contenu: "<path/>"; cadre: Qt.rect(0, 0, 40, 30); finesse: 3 / Screen.devicePixelRatio }
        Timer {
            interval: 300; running: true
            onTriggered: { console.info("LARGEURS " + fen.sources.map((s, i) => images.itemAt(i).implicitWidth).concat(dessin.implicitWidth).join(" ")); Qt.quit() }
        }
    }
}
"""


class ImageSvg(unittest.TestCase):
    @unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
    def test_gravee_a_la_taille_demandee(self):
        with tempfile.TemporaryDirectory(prefix="nct-svg-") as d:
            root = Path(d)
            for s in ("run", "bin", "home", "cache", "state", "data", "config", "tmp"):
                (root / s).mkdir(mode=0o700)
            shutil.copytree(H.QML, root / "ile")
            (root / "ile/shell.qml").write_text(SHELL)
            r = subprocess.run(["qs", "--no-color", "-p", str(root / "ile/shell.qml")], env=H.environnement(root), capture_output=True, text=True,
                               timeout=30, stdin=subprocess.DEVNULL)
        t = re.search(r"LARGEURS (.*)", r.stdout + r.stderr)
        self.assertIsNotNone(t, (r.stdout + r.stderr)[-3000:])
        self.assertEqual(t[1].split(), ["120"] * 6)

    def test_chaque_dessin_se_dit_quatre_fois_plus_grand(self):
        for f in sorted(p for p in H.QML.iterdir() if p.suffix in (".qml", ".js")):
            for balise in re.findall(r"data:image/svg\+xml[^\n]*\n?[^\n]*?(<svg [^>]*>)", f.read_text(encoding="utf-8")):
                with self.subTest(fichier=f.name):
                    largeur, cadre = re.search(r' width="([^"]+)"', balise), re.search(r'viewBox="([^"]+)"', balise)
                    self.assertTrue(largeur and cadre, balise)
                    if largeur[1].isdigit():
                        self.assertEqual(int(largeur[1]), 4 * int(cadre[1].split()[2]))
                    else:
                        self.assertTrue(largeur[1].startswith("${4 * "), balise)


if __name__ == "__main__":
    unittest.main()
