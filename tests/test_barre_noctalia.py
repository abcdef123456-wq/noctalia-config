"""Barre du thème Noctalia (BarreNoctalia.qml, BureauxNoctalia.qml) : le thème par défaut n'ajoute qu'un dessin. Il se charge sans
erreur, garde ses clics et prend exactement la place de la pastille commune : la disposition reste celle de la personne."""
import json
import unittest

from tests import test_barre_dessins as dessins

SANS_DESSIN = {"BarreNoctalia.qml": None, "BureauxNoctalia.qml": None}


class BarreNoctalia(unittest.TestCase):
    @unittest.skipUnless(dessins.shutil.which("qs"), "Quickshell (qs) absent")
    def test_meme_place_et_memes_clics(self):
        for position in ("top", "bottom"):
            with self.subTest(position=position):
                r, commun = (dessins.BarreDessinee("jouer").jouer("noctalia", f, position) for f in ({}, SANS_DESSIN))
                self.assertEqual((r["fonds"], commun["fonds"]), (0, 2), "le dessin remplace le Rectangle")
                self.assertEqual((r["clics"], r["marges"]), ([1, 2, 3], [8, 8]), "les marges de la personne, rien de plus")
                autres = [[p for p in x["pastilles"] if p[0] != "b"] for x in (r, commun)]
                self.assertEqual(*autres)

    def test_le_theme_n_impose_aucune_disposition(self):
        theme = json.loads((dessins.H.QML.parents[2] / ".local/share/nc/themes/noctalia.json").read_text())
        self.assertEqual([c for c in theme.get("noctalia", {}) if c.startswith(("bar.", "widget."))], [])


if __name__ == "__main__":
    unittest.main()
