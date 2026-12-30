"""Matrice. Lanceur « Les modules » et notification « La petite planète » : les mêmes tailles et les mêmes boutons que Kanagawa.
Verrou : un point par jour de l'année, message sur une ligne, police choisie entre guillemets."""
import re
import shutil
import unittest

from tests import test_presentations_kanagawa as K


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class PresentationsMatrice(K.PresentationsKanagawa):
    THEME = "matrice"
    PREMIER = 5                  # cinq modules à la fois, page par page


@unittest.skipUnless(K.P.LUA, "lua absent")
class VerrouMatrice(K.VerrouKanagawa):
    THEME = "matrice"
    POLICES = frozenset(("'0xProto', JetBrains Mono, monospace", "'0xProto', NC Doto, Doto, JetBrains Mono, monospace"))

    def test_message(self):
        def lignes(message):
            return re.findall(r'<text [^>]*font-size="17"[^>]*>([^<]*)</text>', self.svg(message))
        self.assertEqual(lignes(""), [])
        self.assertEqual(lignes("&amp;" * 90), ["&amp;" * 90])
        self.assertEqual(lignes("é" * 91), ["é" * 89 + "…"])

    def test_un_point_par_jour(self):
        def jours(rayon):
            trait = re.search(r'<path d="([^"]*)"[^>]*stroke-width="' + rayon, self.svg())[1]
            return sum(int(n) // 30 + 1 for n in re.findall(r"h(\d+)", trait))
        self.assertEqual((jours("10.8"), jours("4.0")), (121, 244), "1er mai d'une année bissextile : 366 jours, aujourd'hui à part")


if __name__ == "__main__":
    unittest.main()
