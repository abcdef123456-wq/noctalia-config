"""Thème Gruvbox : recherche en tuner, notification en transistor, pochette de disque sur l’écran verrouillé."""
from tests import _isolation  # noqa: F401  (HOME, XDG_*, langue : avant tout le reste)
import unittest

from tests import _foret_gruvbox


class Gruvbox(_foret_gruvbox.Presentation, unittest.TestCase):
    STYLE = "gruvbox"

    @unittest.skipUnless(_foret_gruvbox.commun.LUA, "lua absent")
    def test_verrou(self):
        # Seconde image rendue : la minute d’après. 28 décembre 2026, 12:54 puis 00:01
        midi, minuit = self.svg(1798462380, message="Je <reviens>"), self.svg(1798416000, "en")
        for texte in (">lundi 28 décembre<", ">Je &lt;reviens&gt;<"):
            self.assertIn(texte, midi)
        self.assertIn(">Monday 28 December<", minuit)
        un, zero = "M-14 0H20A", "V147A33 33 0 0 1 0 147Z\""
        self.assertEqual([(x.count(un), x.count(zero)) for x in (midi, minuit)], [(6, 0), (6, 18)], "six filets par chiffre")


if __name__ == "__main__":
    unittest.main()
