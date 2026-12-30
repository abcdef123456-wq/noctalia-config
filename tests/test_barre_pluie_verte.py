"""Barre du thème Pluie verte, hors écran : les mots sont au sec sous l'averse, le rond d'eau est sur le bureau affiché, chaque bureau garde son clic."""
import shutil
import unittest
from unittest.mock import patch

from tests import test_barre_dessins as D

LIRE = """const o = trouver(ligne, "nc-pluie-rond")
        r.rond = [o.x, o.width]
        console.log("BARRE " """


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class BarrePluieVerte(unittest.TestCase):
    jouer = D.BarreDessinee.jouer

    def test_averse(self):
        with patch.object(D, "SHELL", D.SHELL.replace('console.log("BARRE " ', LIRE)):
            for bord in ("top", "bottom"):
                with self.subTest(bord=bord):
                    r = self.jouer("pluie-verte", {}, bord)
                    self.assertEqual(r["fonds"], 0, "le dessin du thème remplace la pastille commune")
                    self.assertLessEqual(r["pastilles"][0][5], 34, "pas plus épaisse que la barre")
                    self.assertEqual(r["rond"], [27, 27], "le rond est sur le deuxième bureau")
                    self.assertEqual(r["clics"], [1, 2, 3])


if __name__ == "__main__":
    unittest.main()
