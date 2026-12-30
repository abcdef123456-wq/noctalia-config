"""Barre du thème Clair neutre (bande de papier pliée) : elle se charge à la bonne taille, chaque numéro reste cliquable, elle
est centrée sur la même ligne que l'île, et la zone de notification garde son fond foncé."""
from tests import test_barre_dessins as B
from tests import test_defauts_ecran_v3 as D
import json
import shutil
import unittest

THEME = json.loads((D.THEMES / "clair-neutre.json").read_text(encoding="utf-8"))


class BarreClairNeutre(unittest.TestCase):
    @unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
    def test_chargement_taille_et_clics(self):
        r = B.BarreDessinee().jouer("clair-neutre", {}, "top")
        self.assertEqual((r["fonds"], r["bande"], r["clics"]), (0, True, [1, 2, 3]))
        nom, *_, largeur, hauteur, _ = r["pastilles"][2]
        self.assertEqual((nom, largeur), ("b", 3 * 30), "un numéro tous les 30 px")
        self.assertLessEqual(hauteur, 34)

    def test_centree_sur_l_ile(self):
        b = D.barre(THEME)
        self.assertEqual(D.ligne_ile(THEME), 30, "la hauteur fixe de l'île de ce thème")
        self.assertEqual(2 * D.y_ile(THEME) + 30, 2 * b["margin_edge"] + b["thickness"])

    def test_fond_de_la_zone_de_notification(self):
        b = THEME["noctalia"]["bar.default"]
        groupe = next(g for g in b["capsule_group"] if g["members"] == ["tray"])
        self.assertEqual((groupe["id"], groupe["fill"], groupe["foreground"]), ("plateau", "on_surface", "surface"),
                         "« plateau » est le nom que BarreClairNeutre.qml attend ; icônes claires sur fond foncé")
        self.assertIn("group:plateau", b["end"])


if __name__ == "__main__":
    unittest.main()
