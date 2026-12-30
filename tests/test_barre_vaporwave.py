"""Barre du thème Vaporwave, la cassette par la tranche : elle se charge sans erreur, à la bonne taille, et les numéros de
l'étiquette répondent aux clics."""
from tests import _isolation  # noqa: F401  (HOME, XDG_*, langue : avant tout le reste)
import shutil
import unittest

from tests import test_barre_dessins as D


class BarreVaporwave(unittest.TestCase):
    jouer = D.BarreDessinee.jouer

    @unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
    def test_dessin_et_clics(self):
        r = self.jouer("vaporwave", {})
        self.assertEqual((r["fonds"], r["bande"], r["clics"]), (0, False, [1, 2, 3]))
        self.assertEqual([p[5] for p in r["pastilles"][1:]], [26, 34, 26], "groupe, bureaux, groupe : rien ne dépasse de la barre")
        self.assertEqual(r["pastilles"][2][4], 13 + 28 + 3 * 20 + 4 + 13, "les bandes, puis trois numéros de même largeur")


if __name__ == "__main__":
    unittest.main()
