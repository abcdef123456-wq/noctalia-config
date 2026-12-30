"""Barre du thème Sakura : la tringle, les pans et la fleur se chargent, les clics atteignent chaque bureau, et la barre reste
centrée sur la pilule de l'île (30 px de haut dans ce thème)."""
import json
import shutil
import unittest

from tests import test_barre_composition as C
from tests import test_barre_dessins as D


class BarreSakura(unittest.TestCase):
    jouer = D.BarreDessinee.jouer

    @unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
    def test_dessins_et_clics(self):
        r = self.jouer("sakura", {})
        self.assertEqual((r["fonds"], r["clics"]), (0, [1, 2, 3]))
        bureaux = next(p for p in r["pastilles"] if p[0] == "b")
        self.assertEqual(bureaux[4], 3 * 28 - 2 + 2 * 5, "trois pans de 26 px, 2 px entre eux, et la tringle qui dépasse")
        self.assertTrue(all(p[5] <= 34 for p in r["pastilles"]), r["pastilles"])

    def test_centree_sur_la_pilule(self):
        theme = json.loads((C.THEMES / "sakura.json").read_text(encoding="utf-8"))
        barre = theme["noctalia"]["bar.default"]
        with C.nc_isole(style="sakura") as (nc, _):
            ecart = nc["ile_y"](theme) + 30 / 2 - barre["margin_edge"] - barre["thickness"] / 2
        self.assertEqual(ecart, 0)


if __name__ == "__main__":
    unittest.main()
