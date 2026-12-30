"""Thème Forêt : recherche en tas de bois, notification en écorce de bouleau, grand arbre sur l’écran verrouillé."""
from tests import _isolation  # noqa: F401  (HOME, XDG_*, langue : avant tout le reste)
import unittest

from tests import _foret_gruvbox


class Everforest(_foret_gruvbox.Presentation, unittest.TestCase):
    STYLE = "everforest"

    @unittest.skipUnless(_foret_gruvbox.commun.LUA, "lua absent")
    def test_verrou(self):
        # Seconde image rendue : la minute d’après. 28 décembre 2026, 12:54 puis 00:01
        midi, minuit = self.svg(1798462380, message="Je <reviens>"), self.svg(1798416000, "en")
        for texte in (">12:54<", ">lundi<", ">28 décembre<", "Je &lt;reviens&gt;"):
            self.assertIn(texte, midi)
        self.assertIn(">Monday<", minuit)
        self.assertEqual([x.count(" rotate(") for x in (midi, minuit)], [12, 0], "une feuille de lierre par heure")


if __name__ == "__main__":
    unittest.main()
