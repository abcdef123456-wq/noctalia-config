"""Thème Brut : tailles de la recherche et de la notification, les six boutons d'une capture sur une rangée, et l'heure en
béton : lisible avec toutes les palettes, ses ombres du bon côté selon l'heure. Gris neutres et accent vif, quelle que soit la palette."""
import colorsys
import re
import shutil
import unittest

from tests import test_presentations_apple as A
from tests import test_presentations_themes as P


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class Brutaliste(A.Tailles, unittest.TestCase):
    THEME = "brutaliste"

    def test_couleurs(self):
        """Béton et noirs sans teinte ; l'accent garde la teinte de la palette, à pleine couleur, et son texte se lit."""
        teintes = ["#" + bytes(round(255 * v) for v in colorsys.hls_to_rgb(t / 360, clarte, .5)).hex() for t in range(0, 360, 5) for clarte in (.25, .65)]
        accents = ["#d9cf72", "#9a9a9e", "#ffffff"] + teintes
        bloc = (P.DEPOT / "home/.config/quickshell/nc-ile/BlocBrut.qml").read_text()
        self.assertEqual(bloc.count("PetalePanneaux.accent"), 1)
        r = self.jouer("brutaliste", P.OUTILS + """
    plus(500, function() {
        var vrai = Qt.createComponent("BlocBrut.qml").createObject(racine), b = Qt.createComponent("EssaiBrut.qml").createObject(racine)
        r.livre = String(vrai.accent)
        r.gris = ["beton", "parpaing", "mortier", "noir"].map(function(g) { b.genre = g; return b.tons.map(function(c) { return String(Qt.color(c)) }) })
        r.accents = ACCENTS.map(function(c) { b.essai = c; return [b.accent, b.surAccent, b.trait].map(String) })
        console.log("PRESENTATION " + JSON.stringify(r))
    })
""".replace("ACCENTS", str(accents)), {"EssaiBrut.qml": bloc.replace("PetalePanneaux.accent", "essai").replace("id: b\n", "id: b\n    property color essai\n", 1)})
        for ton in (t for tons in r["gris"] for t in tons):
            self.assertEqual(max(A.rvb(ton)), min(A.rvb(ton)), ton)
        for jaune in (r["livre"], *(a[0] for a in r["accents"][:3])):
            self.assertLess(max(abs(x - y) for x, y in zip(A.rvb(jaune), A.rvb("#ffe600"))), .02, jaune)
        for voulu, (accent, texte, trait) in zip(teintes, r["accents"][3:]):
            with self.subTest(palette=voulu, accent=accent):
                ecart = abs(colorsys.rgb_to_hls(*A.rvb(voulu))[0] - colorsys.rgb_to_hls(*A.rvb(accent))[0])
                self.assertLess(min(ecart, 1 - ecart), .01)
                self.assertGreater(max(A.rvb(accent)) - min(A.rvb(accent)), .85, "accent vif")
                self.assertGreaterEqual(A.contraste(A.rvb(accent), A.rvb(texte)), 4.5)
                self.assertGreaterEqual(A.contraste(A.rvb(trait), A.rvb("#111111")), 3)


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
