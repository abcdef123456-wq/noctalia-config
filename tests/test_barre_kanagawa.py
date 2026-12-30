"""Barre du thème Kanagawa : la vague, les monts Fuji et le cartouche se chargent, les clics atteignent chaque bureau, et la barre
reste centrée sur la pilule de l'île (28 px de haut dans ce thème)."""
import json
import shutil
import unittest

from tests import test_barre_composition as C
from tests import test_barre_dessins as D


class BarreKanagawa(unittest.TestCase):
    jouer = D.BarreDessinee.jouer

    @unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
    def test_dessins_et_clics(self):
        r = self.jouer("kanagawa", {})
        self.assertTrue(r["bande"], "le ciel et la mer (FondBarreKanagawa.qml)")
        self.assertEqual((r["fonds"], r["clics"]), (0, [1, 2, 3]))
        bureaux = next(p for p in r["pastilles"] if p[0] == "b")
        self.assertEqual(bureaux[4], 3 * 30 + 6 + 2 * 10, "trois monts de 30 px et leur pied, dans un cadre flottant")
        self.assertTrue(all(p[5] <= 40 for p in r["pastilles"]), r["pastilles"])

    def test_centree_sur_la_pilule(self):
        theme = json.loads((C.THEMES / "kanagawa.json").read_text(encoding="utf-8"))
        barre = theme["noctalia"]["bar.default"]
        with C.nc_isole(style="kanagawa") as (nc, _):
            self.assertEqual(nc["ile_ligne"](theme), 28)
            self.assertEqual(nc["ile_y"](theme) + 28 / 2, barre["margin_edge"] + barre["thickness"] / 2)


if __name__ == "__main__":
    unittest.main()
