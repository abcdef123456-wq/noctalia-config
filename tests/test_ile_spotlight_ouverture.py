"""Les indicateurs de l’île ne reviennent qu’après la fermeture du lanceur."""
from pathlib import Path
import re
import unittest

ILE = Path(__file__).resolve().parents[1] / "home/.config/quickshell/nc-ile/Ile.qml"


class Spotlight(unittest.TestCase):
    def setUp(self):
        self.src = ILE.read_text()
    def test_point_et_bulle_attendent_la_fin_du_retour(self):
        for nom in ("pointPrive", "bulle"):
            m = re.search(r"id: " + nom + r"\n(.*?)\n        x:", self.src, re.S)
            self.assertIsNotNone(m, nom)
            montre = m.group(1)[m.group(1).index("readonly property bool montre"):]
            self.assertIn("!retour.running && !retourRecherche.running", montre, nom)
            self.assertIn("!fen.ouverte", montre, nom)


if __name__ == "__main__":
    unittest.main()
