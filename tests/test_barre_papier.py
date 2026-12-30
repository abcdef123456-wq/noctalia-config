"""Barre du thème Papier : la feuille d'éphéméride, ses feuillets et son ticket se chargent, les clics atteignent chaque bureau, et
la barre reste centrée sur la pilule de l'île (34 px de haut dans ce thème)."""
import json
import shutil
import unittest

from tests import test_barre_composition as C
from tests import test_barre_dessins as D


class BarrePapier(unittest.TestCase):
    jouer = D.BarreDessinee.jouer

    @unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
    def test_dessins_et_clics(self):
        r = self.jouer("papier", {})
        self.assertTrue(r["bande"], "la feuille et ses trous (FondBarrePapier.qml)")
        self.assertEqual((r["fonds"], r["clics"]), (0, [1, 2, 3]))
        bureaux = next(p for p in r["pastilles"] if p[0] == "b")
        self.assertEqual(bureaux[4], 3 * 29, "trois feuillets de 23 px et leur écart de 6")
        self.assertTrue(all(p[5] <= 40 for p in r["pastilles"]), r["pastilles"])

    def test_centree_sur_la_pilule(self):
        theme = json.loads((C.THEMES / "papier.json").read_text(encoding="utf-8"))
        barre = theme["noctalia"]["bar.default"]
        with C.nc_isole(style="papier") as (nc, _):
            self.assertEqual(nc["ile_ligne"](theme), 34)
            self.assertEqual(nc["ile_y"](theme) + 34 / 2, barre["margin_edge"] + barre["thickness"] / 2)


if __name__ == "__main__":
    unittest.main()
