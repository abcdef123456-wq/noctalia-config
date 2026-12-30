"""Sakura. Lanceur « Tanzaku » : cinq bandes à la fois, ← → en plus de ↑ ↓ sans gêner la saisie, clic entre deux bandes.
Verrou « Kakejiku » : un message long tient en deux lignes, sans couper une lettre échappée ; la police choisie est entre guillemets."""
import re
import shutil
import subprocess
import unittest

from tests import test_presentations_themes as P

CLAVIER = P.OUTILS + """
    var T = Qt.createQmlObject('import QtTest; TestCase { when: false }', f.cible), champ, l
    function touche(k, m) { T.keyClick(k, m || Qt.NoModifier); return [l.sel, champ.cursorPosition] }
    function zones(item) { var n = item.objectName === "nc-spotlight-zone" && item.visible ? 1 : 0; for (var i = 0; i < item.children.length; i++) n += zones(item.children[i]); return n }
    plus(500, function() { Etat.saisie = "fir"; Etat.chercher(nom) })
    plus(1500, function() {
        champ = chercher(f.cible, "nc-spotlight-champ")
        for (var x = champ; x && !l; x = x.parent) if (x.resultats !== undefined && x.valider) l = x
        r.propre = !!(l && l.presentation)
        var liste = []
        for (var k = 0; k < 7; k++) liste.push({ titre: "Bande " + k, sous: "", f: function() {} })
        l.resultats = liste
        r.droite = [touche(Qt.Key_Right), touche(Qt.Key_Right)]           // curseur au bout du texte : la rangée
        r.gauche = [touche(Qt.Key_Left), touche(Qt.Key_Right)]            // du texte à parcourir : le curseur
        champ.cursorPosition = 0
        r.debut = touche(Qt.Key_Left)
        r.haut_bas = [touche(Qt.Key_Down), touche(Qt.Key_Up)]
        champ.cursorPosition = 3
        r.majuscule = touche(Qt.Key_Right, Qt.ShiftModifier)
        l.sel = 6; r.bout = touche(Qt.Key_Right)
    })
    plus(2000, function() {
        r.premier = l.presentation.premier; r.zones = zones(f.cible)
        champ.text = ""; touche(Qt.Key_Right); r.espace = l.espace         // saisie vide : ← → changent d'espace, comme partout
        champ.text = "fir"; l.changerEspace("applis")
    })
    plus(2600, function() {
        r.ouvert = Etat.recherche
        T.mouseClick(l, l.width / 2, 20); r.pilule = Etat.recherche        // la pilule de saisie : rien
        T.mouseClick(l, 60, 20); r.dehors = Etat.recherche                 // à côté, au-dessus de la tringle : refermé
        console.log("PRESENTATION " + JSON.stringify(r))
    })
"""


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class LanceurSakura(unittest.TestCase):
    jouer = P.Presentations.jouer

    def test_rangee_au_clavier(self):
        r = self.jouer("sakura", CLAVIER, {})
        self.assertTrue(r["propre"])
        self.assertEqual(r["droite"], [[1, 3], [2, 3]])
        self.assertEqual(r["gauche"], [[2, 2], [2, 3]])
        self.assertEqual(r["debut"], [1, 0])
        self.assertEqual(r["haut_bas"], [[2, 0], [1, 0]])
        self.assertEqual(r["majuscule"], [1, 3])
        self.assertEqual(r["bout"], [6, 3])
        self.assertEqual((r["premier"], r["zones"], r["espace"]), (2, 5, "fichiers"))
        self.assertEqual((r["ouvert"], r["pilule"], r["dehors"]), (True, True, False))


@unittest.skipUnless(P.LUA, "lua absent")
class VerrouSakura(unittest.TestCase):
    def svg(self, message="", police=None, horloge="grande"):
        code = """local m = dofile(arg[1])
io.write(m.svg({ couleurs = {}, reglages = { VERROU_HORLOGE = arg[3] }, message = arg[2], police = arg[4], heure = "12", minute = "53", jour = "lundi", mois = "mai", t = { day = 1 },
  tr = function(fr) return fr end }))"""
        r = subprocess.run([P.LUA, "-", str(P.VERROU / "verrou-sakura.luau"), message, horloge, *([police] if police else [])], check=False, input=code, capture_output=True,
                           text=True, timeout=20)
        self.assertEqual((r.returncode, r.stderr), (0, ""))
        P.xml.dom.minidom.parseString(r.stdout)
        return r.stdout

    def lignes(self, message):
        return re.findall(r'<text [^>]*font-size="14"[^>]*>([^<]*)</text>', self.svg(message))

    def test_message(self):
        self.assertEqual(self.lignes(""), [])
        self.assertEqual(self.lignes("Si trouvé : 06 12 34 56 78"), ["Si trouvé : 06 12 34 56 78"])
        self.assertEqual(self.lignes("&amp;" * 60), ["&amp;" * 33 + "…"])
        deux = self.lignes("é" * 20 + " " + "é" * 20 + " " + "é" * 20)
        self.assertEqual(deux, ["é" * 20, "é" * 20 + " " + "é" * 12 + "…"])

    def test_police_choisie(self):
        """Sans guillemets, un nom qui commence par un chiffre rend toute la liste invalide : ni lui, ni NC Serif JP."""
        for horloge in ("grande", "fine"):
            familles = re.findall(r'font-family="([^"]*)"', self.svg(police="0xProto", horloge=horloge))
            self.assertEqual(familles, ["'0xProto', NC Serif JP, Noto Serif CJK JP, Noto Serif, serif"], horloge)


if __name__ == "__main__":
    unittest.main()
