"""Solarized clair. Lanceur et notification : les mêmes promesses que Pluie verte (tailles, cinq résultats, les six boutons d'une
capture sur une rangée). Verrou : l'heure et la date remplissent le même bloc de 560, quelle que soit la minute ; message sur deux
lignes ; dessin court."""
import re
import shutil
import unittest

from tests import test_presentations_pluie_verte as pluie


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class PresentationsSolarizedClair(pluie.PresentationsPluieVerte):
    THEME = "solarized-clair"


@unittest.skipUnless(pluie.P.LUA, "lua absent")
class VerrouSolarizedClair(unittest.TestCase):
    def textes(self, *a, **k):
        svg = pluie.dessin("solarized-clair", *a, **k)
        self.assertLess(len(svg.encode()), 5000)
        return [(float(x), float(y), float(corps), plus, mots) for x, y, corps, plus, mots in
                re.findall(r'<text x="([\d.]+)" y="([\d.]+)" font-size="([\d.]+)" ([^>]*)>([^<]*)</text>', svg)]

    def test_heure_et_date_remplissent_le_bloc(self):
        for h in range(24):
            for minute in (0, 17, 53):
                heure, date = self.textes((h, minute))
                self.assertEqual((heure[4], date[4]), (f"{h:02d}:{minute:02d}", "lundi 1er mai"))
                for x, _, corps, plus, mots in (heure, date):
                    espace = float((re.search(r'letter-spacing="([\d.]+)"', plus) or [0, 0])[1])
                    droite = x + corps * .6 * len(mots) + espace * (len(mots) - 1)
                    # Le vide autour d'une lettre : au plus 12 centièmes du corps de chaque côté
                    self.assertTrue(520 - .12 * corps <= x <= 520 and 1080 <= droite <= 1080 + .12 * corps, (mots, x, droite))
        self.assertEqual(self.textes(langue="en")[1][4], "lundi, 1 mai")

    def test_la_date_laisse_la_place_de_l_echec(self):
        for langue, bas in (("fr", 0), ("en", .2)):          # en anglais, une virgule et des « y » descendent sous la ligne
            _, y, corps, _, _ = self.textes(langue=langue)[1]
            self.assertLessEqual(y + bas * corps, 527, "sur 1280 × 720, « Échec de l'authentification » commence là")

    def test_petite_fine_et_police_choisie(self):
        self.assertEqual(self.textes(horloge="petite")[0][2], 120)
        self.assertIn('font-weight="300"', self.textes(horloge="fine")[0][3])
        self.assertIn('text-anchor="middle"', self.textes(police="0xProto")[0][3])
        self.assertIn("font-family=\"'0xProto', JetBrains Mono", pluie.dessin("solarized-clair", police="0xProto"))

    def test_message(self):
        def lignes(message):
            return [x[4] for x in self.textes(message=message)[2:]]
        self.assertEqual(lignes(""), [])
        self.assertEqual(lignes("&amp;" * 80), ["&amp;" * 59 + "…"])
        self.assertEqual(lignes("🎉" * 80), ["🎉" * 29 + "…"])
        self.assertEqual(lignes("é" * 50 + " " + "é" * 50 + " " + "é" * 50), ["é" * 50, "é" * 50 + " " + "é" * 8 + "…"])


if __name__ == "__main__":
    unittest.main()
