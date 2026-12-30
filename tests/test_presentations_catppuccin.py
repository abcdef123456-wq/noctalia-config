"""Catppuccin. La vitrine : cinq macarons à la fois, ← → en plus de ↑ ↓. Le sablé : les six boutons d'une capture sur une
rangée, dans 400 × 112. Le bol : ton message sur la soucoupe, en une ou deux lignes ; la police choisie est entre guillemets."""
import re
import shutil
import subprocess
import unittest
from unittest import mock

from tests import test_presentations_themes as P

LANCEUR = P.OUTILS + """
    var T = Qt.createQmlObject('import QtTest; TestCase { when: false }', f.cible), champ, l
    function touche(k) { T.keyClick(k, Qt.NoModifier); return [l.sel, champ.cursorPosition] }
    function zones(item) { var n = item.objectName === "nc-spotlight-zone" && item.visible ? 1 : 0; for (var i = 0; i < item.children.length; i++) n += zones(item.children[i]); return n }
    plus(500, function() { Etat.saisie = "fir"; Etat.chercher(nom) })
    plus(1500, function() {
        champ = chercher(f.cible, "nc-spotlight-champ")
        for (var x = champ; x && !l; x = x.parent) if (x.resultats !== undefined && x.valider) l = x
        r.propre = !!(l && l.presentation)
        var liste = []
        for (var k = 0; k < 7; k++) liste.push({ titre: "Macaron " + k, sous: "", f: function() {} })
        l.resultats = liste
        r.taille = etat().couche
        r.droite = [touche(Qt.Key_Right), touche(Qt.Key_Right)]
        r.gauche = [touche(Qt.Key_Left), touche(Qt.Key_Right)]            // du texte à parcourir : le curseur
        r.haut_bas = [touche(Qt.Key_Down), touche(Qt.Key_Up)]
        l.sel = 6; r.bout = touche(Qt.Key_Right)
    })
    plus(2300, function() { r.premier = l.presentation.premier; r.zones = zones(f.cible); console.log("PRESENTATION " + JSON.stringify(r)) })
"""
CAPTURE = P.OUTILS + """
    var T = Qt.createQmlObject('import QtTest; TestCase { when: false }', f.cible), agi = []
    function boutons(item) { var l = item.visible && item.modelData && item.modelData.text ? [item] : []; for (var n = 0; n < item.children.length; n++) l = l.concat(boutons(item.children[n])); return l }
    function coupe(item) { if (item.truncated) return true; for (var n = 0; n < item.children.length; n++) if (coupe(item.children[n])) return true; return false }
    function montrer(id, noms) {
        Notifs.montrer({ id: id, synthetique: true, appName: "Capture", summary: "Capture enregistrée", body: "Copiée : Ctrl + V. Clic : annoter.", image: "", appIcon: "",
                         desktopEntry: "", urgency: 1, resident: false, hasInlineReply: false, hints: {},
                         actions: noms.map(function(t) { return { identifier: t, text: t, invoke: function() { agi.push(t) } } }) })
    }
    plus(500, function() { montrer("a", ["Supprimer", "Dossier", "IA", "Cloud", "Habiller", "Épingler"]) })
    plus(1500, function() {
        r.six = etat().couche
        var l = boutons(f.couche)
        r.noms = l.map(function(b) { return b.modelData.text })
        r.rangees = l.map(function(b) { return Math.round(b.mapToItem(f.couche, 0, 0).y) }).filter(function(y, i, t) { return t.indexOf(y) === i }).length
        r.dedans = l.every(function(b) { return b.mapToItem(f.couche, 0, 0).x >= 0 && b.mapToItem(f.couche, b.width, 0).x <= f.couche.width })
        r.haut = l[0].height; r.coupes = l.filter(coupe).length; T.mouseClick(l[5]); r.agi = agi
    })
    plus(2600, function() { montrer("b", []) })
    plus(3500, function() { r.simple = etat().couche; console.log("PRESENTATION " + JSON.stringify(r)) })
"""


def avec_polices(style, scenario):
    """P.jouer avec les polices livrées par le dépôt : la largeur des boutons en dépend."""
    m = P.charger_rendu()
    preparer = m.preparer

    def preparer_polices(root, *a):
        (root / "data").mkdir(exist_ok=True)
        (root / "data/fonts").symlink_to(P.DEPOT / "home/.local/share/fonts")
        return preparer(root, *a)
    m.preparer = preparer_polices
    with mock.patch.object(P, "charger_rendu", lambda: m):
        return P.jouer(style, scenario, {})


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class IleCatppuccin(unittest.TestCase):
    jouer = P.Presentations.jouer

    def test_vitrine_au_clavier(self):
        r = self.jouer("catppuccin", LANCEUR, {})
        self.assertTrue(r["propre"])
        self.assertLessEqual(r["taille"][0], 680)
        self.assertLessEqual(r["taille"][1], 400)
        self.assertEqual(r["droite"], [[1, 3], [2, 3]])
        self.assertEqual(r["gauche"], [[2, 2], [2, 3]])
        self.assertEqual(r["haut_bas"], [[3, 3], [2, 3]])
        self.assertEqual(r["bout"], [6, 3])
        self.assertEqual((r["premier"], r["zones"]), (2, 5))

    def test_notification_de_capture(self):
        r, journal = avec_polices("catppuccin", CAPTURE)
        self.assertIsNotNone(r, journal[-3000:])
        for erreur in ("ReferenceError", "TypeError", "Binding loop"):
            self.assertNotIn(erreur, journal)
        self.assertEqual(r["noms"], ["Supprimer", "Dossier", "IA", "Cloud", "Habiller", "Épingler"])
        self.assertEqual((r["rangees"], r["dedans"], r["agi"]), (1, True, ["Épingler"]))
        self.assertGreaterEqual(r["haut"], 22)
        self.assertEqual(r["coupes"], 0, "nom de bouton coupé")
        for cle, hauteur in (("six", 112), ("simple", 76)):
            self.assertLessEqual(r[cle][0], 400)
            self.assertLessEqual(r[cle][1], hauteur, cle)


@unittest.skipUnless(P.LUA, "lua absent")
class VerrouCatppuccin(unittest.TestCase):
    def svg(self, message="", police=None, horloge="grande"):
        code = """local m = dofile(arg[1])
io.write(m.svg({ couleurs = {}, reglages = { VERROU_HORLOGE = arg[3] }, message = arg[2], police = arg[4], heure = "12", minute = "53", jour = "lundi", mois = "mai", t = { day = 1 },
  tr = function(fr) return fr end }))"""
        r = subprocess.run([P.LUA, "-", str(P.VERROU / "verrou-catppuccin.luau"), message, horloge, *([police] if police else [])], check=False, input=code,
                           capture_output=True, text=True, timeout=20)
        self.assertEqual((r.returncode, r.stderr), (0, ""))
        P.xml.dom.minidom.parseString(r.stdout)
        return r.stdout

    def lignes(self, message):
        return re.findall(r'<text [^>]*font-size="(16|20)"[^>]*>([^<]*)</text>', self.svg(message))

    def test_message(self):
        self.assertEqual(self.lignes(""), [])
        self.assertEqual(self.lignes("Si trouvé : 06 12 34 56 78"), [("20", "Si trouvé : 06 12 34 56 78")])
        self.assertEqual(self.lignes("&amp;" * 90), [("16", "&amp;" * 71 + "…")])
        self.assertEqual(self.lignes("é" * 50 + " " + "é" * 50 + " " + "é" * 50), [("16", "é" * 50), ("16", "é" * 50 + " " + "é" * 20 + "…")])

    def test_police_choisie(self):
        """Sans guillemets, un nom qui commence par un chiffre rend toute la liste invalide : ni lui, ni NC Nunito."""
        for horloge in ("grande", "fine", "petite"):
            familles = re.findall(r'font-family="([^"]*)"', self.svg(police="0xProto", horloge=horloge))
            self.assertEqual(familles, ["'0xProto', NC Nunito, Nunito, Noto Sans, sans-serif"], horloge)


if __name__ == "__main__":
    unittest.main()
