"""Clair neutre. La feuille : une ligne par résultat, la ligne choisie avance, les autres glissent. La feuille pliée : les six
boutons d'une capture sur le rabat, dans 400 × 112. Le verrou : ton message en deux lignes au plus ; la police choisie est entre
guillemets."""
import re
import shutil
import subprocess
import unittest

from tests import test_presentations_catppuccin as C
from tests import test_presentations_themes as P

LANCEUR = P.OUTILS + """
    var T = Qt.createQmlObject('import QtTest; TestCase { when: false }', f.cible), champ, l
    function touche(k) { T.keyClick(k, Qt.NoModifier); return l.sel }
    function zones(item) { var n = item.objectName === "nc-spotlight-zone" && item.visible ? [item.rang] : []; for (var i = 0; i < item.children.length; i++) n = n.concat(zones(item.children[i])); return n }
    function liste(n) { var t = []; for (var k = 0; k < n; k++) t.push({ titre: "Ligne " + k, sous: "", f: function() {} }); return t }
    plus(500, function() { Etat.saisie = "fir"; Etat.chercher(nom) })
    plus(1500, function() {
        champ = chercher(f.cible, "nc-spotlight-champ")
        for (var x = champ; x && !l; x = x.parent) if (x.resultats !== undefined && x.valider) l = x
        r.propre = !!(l && l.presentation)
        l.resultats = liste(5)
    })
    plus(1900, function() { r.cinq = etat().couche; r.bas = l.presentation.bas; l.resultats = liste(9); r.rangs = l.presentation.rangs; r.voulus = Math.max(5, l.nbResultats) })
    plus(2400, function() { for (var k = 0; k < 7; k++) touche(Qt.Key_Down); r.sel = l.sel })
    plus(2900, function() { r.premier = l.presentation.premier; r.zones = zones(f.cible).sort(); champ.text = "" })
    plus(3500, function() { r.vide = etat().couche; r.replie = l.presentation.bas; console.log("PRESENTATION " + JSON.stringify(r)) })
"""


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class IleClairNeutre(unittest.TestCase):
    jouer = P.Presentations.jouer

    def test_feuille(self):
        r = self.jouer("clair-neutre", LANCEUR, {})
        self.assertTrue(r["propre"])
        self.assertEqual((r["cinq"][:2], r["bas"]), ([508, 299], 299))
        self.assertEqual(r["rangs"], r["voulus"])
        self.assertEqual((r["sel"], r["premier"]), (7, 8 - r["rangs"]))
        self.assertEqual(r["zones"], list(range(r["premier"], 8)))
        self.assertEqual((r["vide"][1], r["replie"]), (58, 58))

    def test_notification_de_capture(self):
        r, journal = C.avec_polices("clair-neutre", C.CAPTURE.replace("var T =", "r.inter = Qt.fontFamilies().includes('Inter'); var T ="))
        self.assertIsNotNone(r, journal[-3000:])
        for erreur in ("ReferenceError", "TypeError", "Binding loop"):
            self.assertNotIn(erreur, journal)
        self.assertEqual(r["noms"], ["Supprimer", "Dossier", "IA", "Cloud", "Habiller", "Épingler"])
        self.assertEqual((r["dedans"], r["agi"]), (True, ["Épingler"]))
        self.assertLessEqual(r["six"][0], 400)
        self.assertLessEqual(r["simple"][1], 76)
        if r["inter"]:                     # une autre police peut être plus large : une deuxième rangée
            self.assertEqual((r["rangees"], r["coupes"]), (1, 0))
            self.assertLessEqual(r["six"][1], 112)


@unittest.skipUnless(P.LUA, "lua absent")
class VerrouClairNeutre(unittest.TestCase):
    def svg(self, message="", police=None, horloge="grande"):
        code = """local m = dofile(arg[1])
io.write(m.svg({ couleurs = {}, reglages = { VERROU_HORLOGE = arg[3] }, message = arg[2], police = arg[4], heure = "12", minute = "53", jour = "lundi", mois = "mai", t = { day = 1 },
  tr = function(fr) return fr end }))"""
        r = subprocess.run([P.LUA, "-", str(P.VERROU / "verrou-clair-neutre.luau"), message, horloge, *([police] if police else [])], check=False, input=code,
                           capture_output=True, text=True, timeout=20)
        self.assertEqual((r.returncode, r.stderr), (0, ""))
        P.xml.dom.minidom.parseString(r.stdout)
        return r.stdout

    def lignes(self, message):
        return re.findall(r'<text [^>]*font-size="16"[^>]*>([^<]*)</text>', self.svg(message))

    def test_message(self):
        self.assertEqual(self.lignes(""), [])
        self.assertEqual(self.lignes("Si trouvé : 06 12 34 56 78"), ["Si trouvé : 06 12 34 56 78"])
        self.assertEqual(self.lignes("&amp;" * 90), ["&amp;" * 71 + "…"])
        self.assertEqual(self.lignes("é" * 50 + " " + "é" * 50 + " " + "é" * 50), ["é" * 50, "é" * 50 + " " + "é" * 20 + "…"])

    def test_police_choisie(self):
        """Sans guillemets, un nom qui commence par un chiffre rend toute la liste invalide : ni lui, ni Inter."""
        for horloge in ("grande", "fine", "petite"):
            familles = re.findall(r'font-family="([^"]*)"', self.svg(police="0xProto", horloge=horloge))
            self.assertEqual(familles, ["'0xProto', Inter, Noto Sans, sans-serif"], horloge)


if __name__ == "__main__":
    unittest.main()
