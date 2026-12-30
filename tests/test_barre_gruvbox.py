"""Barre du thème Gruvbox, la façade d'ampli : elle se charge sans erreur, à la bonne taille, et les touches des bureaux répondent."""
from tests import _isolation  # noqa: F401  (HOME, XDG_*, langue : avant tout le reste)
import shutil
import unittest

from tests import test_barre_dessins as D


class BarreGruvbox(unittest.TestCase):
    jouer = D.BarreDessinee.jouer

    @unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
    def test_dessin_et_clics(self):
        r = self.jouer("gruvbox", {})
        self.assertEqual((r["fonds"], r["bande"], r["clics"]), (0, True, [1, 2, 3]))
        self.assertEqual([p[5] for p in r["pastilles"][1:]], [26, 34, 26], "groupe, bureaux, groupe : rien ne dépasse de la barre")
        self.assertEqual(r["pastilles"][2][4], 10 + 3 * 25 - 2 + 10, "trois touches de même largeur dans leur petit cadran")


if __name__ == "__main__":
    unittest.main()
