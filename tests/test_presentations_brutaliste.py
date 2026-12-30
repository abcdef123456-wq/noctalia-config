"""Thème Brut : tailles de la recherche et de la notification, les cinq boutons d'une capture sur une rangée, et l'heure en
béton : lisible avec toutes les palettes, ses ombres du bon côté selon l'heure."""
import re
import shutil
import unittest

from tests import test_presentations_apple as A
from tests import test_presentations_themes as P


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class Brutaliste(A.Tailles, unittest.TestCase):
    THEME = "brutaliste"


@unittest.skipUnless(P.LUA, "lua absent")
class VerrouBrut(unittest.TestCase):
    def dessin(self, **options):
        return A.verrou("brutaliste", **options)

    def test_lisible(self):
        """L'heure à 3:1 et la date à 4,5:1 sur la dalle, de jour et de nuit, avec un papier foncé ou clair."""
        for surface, encre in (("#111111", "#f5f5f5"), ("#291714", "#f3f2f2"), ("#d9e3f2", "#18191b"), ("#ffffff", "#111111")):
            for heure in ("12", "23"):
                for couleur in ("", "accent"):
                    with self.subTest(surface=surface, heure=heure, couleur=couleur):
                        svg = self.dessin(surface=surface, encre=encre, heure=heure, couleur=couleur)
                        dalle = A.rvb(re.search(r'd="M0 0h1180v720H0Z" fill="(#\w+)"', svg)[1])
                        toits = A.rvb(re.search(r'fill="(#\w+)"/><path d="[^"]*" fill="#fff" fill-opacity="\.\d+"/><rect', svg)[1])
                        date = A.rvb(re.search(r'<g fill="(#\w+)"><text', svg)[1])
                        self.assertGreaterEqual(A.contraste(toits, dalle), 3)
                        self.assertGreaterEqual(A.contraste(date, dalle), 4.5)

    def test_soleil(self):
        """Les ombres vont à droite le matin et la nuit (projecteur), à gauche l'après-midi."""
        for heure, droite in (("06", True), ("11", True), ("12", False), ("17", False), ("18", True), ("00", True)):
            with self.subTest(heure=heure):
                ombre = re.search(r'clip-path="url\(#dalle\)"><path d="M[\d.]+ [\d.]+h[\d.]+([lv])', self.dessin(heure=heure))
                self.assertEqual(ombre[1] == "l", droite)

    def test_message_et_date(self):
        svg = self.dessin(message="Tom &amp; Léa")
        self.assertIn(">Tom &amp; Léa<", svg)
        self.assertIn(">LUNDI<", svg)
        self.assertIn(">1ER MAI<", svg)
        self.assertNotIn('font-size="24.0"', self.dessin())
        self.assertIn("&amp;…<", self.dessin(message="&amp;" * 200))


if __name__ == "__main__":
    unittest.main()
