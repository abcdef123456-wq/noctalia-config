"""Barre du thème Brut, les deux poutres sur le mur : elle se charge sans erreur, à la bonne taille, et les blocs des bureaux
répondent aux clics. L'île (28 px, Ile.qml : hauteurAtlas) est au milieu de la barre."""
from tests import _isolation  # noqa: F401  (HOME, XDG_*, langue : avant tout le reste)
import json
from pathlib import Path
import shutil
import unittest

from tests import test_barre_dessins as D

THEME = Path(__file__).resolve().parents[1] / "home/.local/share/nc/themes/brutaliste.json"


class BarreBrutaliste(unittest.TestCase):
    jouer = D.BarreDessinee.jouer

    @unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
    def test_dessin_et_clics(self):
        r = self.jouer("brutaliste", {})
        self.assertEqual((r["fonds"], r["bande"], r["clics"]), (0, True, [1, 2, 3]))
        self.assertEqual([p[5] for p in r["pastilles"][1:]], [26, 34, 26], "groupe, bureaux, groupe : rien ne dépasse de la barre")
        self.assertEqual(r["pastilles"][2][4], 10 + 3 * 26 - 2 + 6 + 10, "trois blocs de même largeur, et le côté du dernier")

    def test_ile_au_milieu(self):
        b = json.loads(THEME.read_text(encoding="utf-8"))["noctalia"]["bar.default"]
        self.assertEqual((b["thickness"], round(b["thickness"] * b["capsule_thickness"])), (40, 28))


if __name__ == "__main__":
    unittest.main()
