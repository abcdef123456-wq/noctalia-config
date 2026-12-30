"""Barre du thème Apple (Barre, FondBarre, Bureaux et BatterieApple.qml) : elle se charge sans erreur, garde ses clics, ne pose pas de
capsule toute seule, et l'île fermée tient au milieu de cette barre plus fine."""
import json
import unittest

from tests import test_barre_composition as composition, test_barre_dessins as dessins


class BarreApple(unittest.TestCase):
    @unittest.skipUnless(dessins.shutil.which("qs"), "Quickshell (qs) absent")
    def test_se_charge_et_garde_ses_clics(self):
        for position in ("top", "bottom"):
            with self.subTest(position=position):
                r = dessins.BarreDessinee("jouer").jouer("apple", {}, position)
                self.assertEqual((r["clics"], r["bande"], r["marges"]), ([1, 2, 3], True, [8, 8]))
                self.assertLessEqual(max(p[5] for p in r["pastilles"]), 34)

    def test_ile_au_milieu_de_la_barre(self):
        theme = json.loads((dessins.H.QML.parents[2] / ".local/share/nc/themes/apple.json").read_text())
        barre = theme["noctalia"]["bar.default"]
        with composition.nc_isole(install="quickshell", style="apple") as (nc, _):
            y, ligne = nc["ile_y"](theme), nc["ile_ligne"](theme)
        self.assertEqual(y + ligne / 2, barre["margin_edge"] + barre["thickness"] / 2)
        self.assertLessEqual(ligne, barre["thickness"])


if __name__ == "__main__":
    unittest.main()
