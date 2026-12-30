"""Barre du thème Forêt (Barre, Bureaux et BatterieEverforest.qml) : elle se charge sans erreur, garde ses clics, et l'île,
haute de 34 px dans ce thème, reste au milieu de la barre."""
import json
import unittest

from tests import test_barre_composition as composition, test_barre_dessins as dessins


class BarreForet(unittest.TestCase):
    @unittest.skipUnless(dessins.shutil.which("qs"), "Quickshell (qs) absent")
    def test_se_charge_et_garde_ses_clics(self):
        for position in ("top", "bottom"):
            with self.subTest(position=position):
                r = dessins.BarreDessinee("jouer").jouer("everforest", {}, position)
                self.assertEqual(r["clics"], [1, 2, 3])
                self.assertEqual(r["marges"], [8 + 12, 8 + 2], "la coupe, à gauche pour une bûche de droite, ne touche pas le texte")
                self.assertTrue(all(p[5] <= 34 for p in r["pastilles"]), r["pastilles"])

    def test_ile_au_milieu_de_la_barre(self):
        theme = json.loads((dessins.H.QML.parents[2] / ".local/share/nc/themes/everforest.json").read_text())
        barre = theme["noctalia"]["bar.default"]
        with composition.nc_isole(install="quickshell", style="everforest") as (nc, _):
            self.assertEqual(nc["ile_y"](theme) + 34 / 2, barre["margin_edge"] + barre["thickness"] / 2)


if __name__ == "__main__":
    unittest.main()
