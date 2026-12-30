"""Barre du thème Solarized clair (pages d'éditeur, viseur) : elle se charge à la bonne taille, chaque numéro reste cliquable,
elle est centrée sur la même ligne que l'île, et ses encres passent aux couleurs du fond."""
from tests import test_barre_dessins as B
from tests import test_defauts_ecran_v3 as D
import json
import shutil
import unittest

THEME = json.loads((D.THEMES / "solarized-clair.json").read_text(encoding="utf-8"))


class BarreSolarizedClair(unittest.TestCase):
    @unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
    def test_chargement_taille_et_clics(self):
        r = B.BarreDessinee().jouer("solarized-clair", {}, "top")
        self.assertEqual((r["fonds"], r["bande"], r["clics"]), (0, False, [1, 2, 3]))
        nom, *_, largeur, hauteur, _ = r["pastilles"][2]
        self.assertEqual((nom, largeur), ("b", 3 * 28), "un numéro tous les 28 px")
        self.assertLessEqual(hauteur, 34)

    def test_centree_sur_l_ile(self):
        b = D.barre(THEME)
        self.assertLessEqual(b["thickness"], 40)
        self.assertLessEqual(D.ligne_ile(THEME), 32, "au-delà, l'île de ce thème reste à 32 et n'est plus au milieu")
        self.assertEqual(2 * D.y_ile(THEME) + D.ligne_ile(THEME), 2 * b["margin_edge"] + b["thickness"])

    def test_encres_fixes_seulement_avec_la_palette_du_theme(self):
        noct = THEME["noctalia"]
        pastilles = [(g["fill"], g["foreground"]) for g in noct["bar.default"]["capsule_group"]]
        pastilles += [(w["capsule_fill"], w["capsule_foreground"]) for w in noct.values() if "capsule_fill" in w]
        self.assertEqual(len(pastilles), 8)
        for fond, encre in pastilles:            # une encre fixe posée sur un rôle : nc-reglages la retire avec les couleurs du fond
            self.assertEqual((fond, encre[0]), ("surface", "#"))


if __name__ == "__main__":
    unittest.main()
