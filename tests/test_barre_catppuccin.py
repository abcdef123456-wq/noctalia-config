"""Barre du thème Catppuccin (macarons, comptoir, sablé) : elle se charge à la bonne taille, chaque macaron reste cliquable,
et elle est centrée sur la même ligne que l'île."""
from tests import test_barre_dessins as B
from tests import test_defauts_ecran_v3 as D
import json
import shutil
import unittest


class BarreCatppuccin(unittest.TestCase):
    @unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
    def test_chargement_taille_et_clics(self):
        r = B.BarreDessinee().jouer("catppuccin", {}, "top")
        self.assertEqual((r["fonds"], r["bande"], r["clics"]), (0, False, [1, 2, 3]))
        nom, *_, largeur, hauteur, _ = r["pastilles"][2]
        self.assertEqual((nom, largeur), ("b", 3 * 28), "un macaron tous les 28 px")
        self.assertLessEqual(hauteur, 34)

    def test_centree_sur_l_ile(self):
        d = json.loads((D.THEMES / "catppuccin.json").read_text(encoding="utf-8"))
        b = D.barre(d)
        self.assertEqual(2 * D.y_ile(d) + D.ligne_ile(d), 2 * b["margin_edge"] + b["thickness"])
        self.assertLessEqual(D.ligne_ile(d), 32, "au-delà, l'île de ce thème reste à 32 et n'est plus au milieu")


if __name__ == "__main__":
    unittest.main()
