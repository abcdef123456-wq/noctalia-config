"""Barre du thème Noir pur, hors écran : la lame des bureaux s'ouvre au bureau affiché, tient dans la barre, et chaque bureau garde son clic."""
import shutil
import unittest
from unittest.mock import patch

from tests import test_barre_dessins as D

LIRE = """const o = trouver(ligne, "nc-oled-ouverture")
        r.ouverture = [o.x - 1, o.parent.clip, o.parent.height]
        console.log("BARRE " """


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class BarreNoirPur(unittest.TestCase):
    jouer = D.BarreDessinee.jouer

    def test_obturateur(self):
        with patch.object(D, "SHELL", D.SHELL.replace('console.log("BARRE " ', LIRE)):
            r = self.jouer("oled", {}, "top")
        self.assertEqual(r["fonds"], 0, "le dessin du thème remplace la pastille commune")
        self.assertEqual(r["pastilles"][2][4:6], [3 * 25 + 12, 34], "pas plus épaisse qu'avant")
        self.assertEqual(r["ouverture"], [25, True, 29], "ouverte au deuxième bureau, à la hauteur de la pilule")
        self.assertEqual(r["clics"], [1, 2, 3])


if __name__ == "__main__":
    unittest.main()
