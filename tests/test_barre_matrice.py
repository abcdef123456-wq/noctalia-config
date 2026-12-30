"""Barre du thème Matrice, hors écran : sur le côté, un tableau de points étroit, la planète sur le bureau affiché et le numéro
percé dedans ; chaque bureau garde son clic. En haut ou en bas, la pastille commune."""
import shutil
import unittest
from unittest.mock import patch

from tests import test_barre_dessins as D

LIRE = """const o = trouver(ligne, "nc-matrice-planete")
        r.planete = o ? [o.y, o.clip, o.y + o.children[1].y] : null
        console.log("BARRE " """


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class BarreMatrice(unittest.TestCase):
    def jouer(self, fichiers, bord):
        with patch.object(D, "SHELL", D.SHELL.replace('console.log("BARRE " ', LIRE)):
            return D.BarreDessinee.jouer(self, "matrice", fichiers, bord)

    def test_sur_le_cote(self):
        for bord in ("left", "right"):
            with self.subTest(bord=bord):
                r = self.jouer({}, bord)
                self.assertEqual(r["fonds"], 0, "le dessin du thème remplace la pastille commune")
                self.assertLessEqual(max(p[4] for p in r["pastilles"]), 35)
                self.assertEqual(r["planete"], [27.5 - 1.25, True, 0], "sur le deuxième bureau, et les deux colonnes de numéros se superposent")
                self.assertEqual(r["clics"], [1, 2, 3])

    def test_en_haut_ou_en_bas_la_pastille_commune(self):
        commun = dict.fromkeys(("BarreMatrice.qml", "BureauxMatrice.qml", "HeureMatrice.qml", "BatterieMatrice.qml"))
        for bord in ("top", "bottom"):
            with self.subTest(bord=bord):
                r = self.jouer({}, bord)
                self.assertIsNone(r["planete"])
                self.assertEqual(r, self.jouer(commun, bord))


if __name__ == "__main__":
    unittest.main()
