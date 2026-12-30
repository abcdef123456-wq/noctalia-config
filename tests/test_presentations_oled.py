"""Thème Noir pur : tailles de la recherche et de la notification, les cinq boutons d'une capture sur une rangée, et le verrou :
un écran éteint, où l'heure est découpée de bord à bord."""
import re
import shutil
import unittest

from tests import test_presentations_noctalia as N
from tests import test_presentations_themes as P


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class Oled(N.Tailles, unittest.TestCase):
    THEME = "oled"


@unittest.skipUnless(P.LUA, "lua absent")
class VerrouOled(unittest.TestCase):
    def test_heure_de_bord_a_bord(self):
        """Quelle que soit l'heure : même bord à gauche et à droite, et des chiffres qui ne se touchent pas (ils se
        rempliraient de noir là où ils se croisent)."""
        source = (P.VERROU / "verrou-oled.luau").read_text(encoding="utf-8")
        bords = {c: (int(g), int(d)) for c, g, d in re.findall(r'\["(.)"\] = \{ (\d+), (\d+),', source)}
        self.assertEqual(len(bords), 11)
        for heure in ("00:00", "06:40", "11:11", "20:08", "23:59", "14:37"):
            with self.subTest(heure=heure):
                noir = re.search(r'<path d="M-3000 -3000h9000v6000h-9000z(M[^"]*)" fill-rule="evenodd"/>', N.verrou("oled", heure=heure))[1]
                places = [(float(x) + bords[c][0], float(x) + bords[c][1]) for x, c in zip(re.findall(r"M(-?[\d.]+) 0", noir), heure)]
                self.assertEqual(len(places), 5)
                self.assertAlmostEqual(places[0][0], 0, delta=.2)
                self.assertAlmostEqual(places[4][1], 2600, delta=.2)
                for i in range(4):
                    self.assertGreater(places[i + 1][0] - places[i][1], 4)

    def test_message_et_reglages(self):
        self.assertIn(">Tom &amp; Léa<", N.verrou("oled", message="Tom &amp; Léa"))
        self.assertIn("&amp;…<", N.verrou("oled", message="&amp;" * 200))
        self.assertIn("scale(0.3)", N.verrou("oled", horloge="petite"))
        self.assertNotIn('fill="url(#j)"', N.verrou("oled", horloge="fine"))
        self.assertIn("'0xProto', Inter", N.verrou("oled", police="0xProto", couleur="accent"))


if __name__ == "__main__":
    unittest.main()
