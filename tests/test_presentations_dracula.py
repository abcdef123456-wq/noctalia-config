"""Dracula. Le trousseau : cinq clés à la fois, la fenêtre suit le choix. La lettre : les six boutons d'une capture sur une rangée,
dans 400 × 112. La rosace : l'heure et les minutes allumées, ton message sur la plaque, la police choisie entre guillemets."""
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
    plus(500, function() { Reglages.valeurs = Object.assign({}, Reglages.valeurs, { SPOTLIGHT_RESULTATS: "5" }); Etat.saisie = "fir"; Etat.chercher(nom) })
    plus(1500, function() {
        champ = chercher(f.cible, "nc-spotlight-champ")
        for (var x = champ; x && !l; x = x.parent) if (x.resultats !== undefined && x.valider) l = x
        r.propre = !!(l && l.presentation)
        var liste = []
        for (var k = 0; k < 7; k++) liste.push({ titre: "Résultat " + k, sous: "Détail", f: function() {} })
        l.resultats = liste
        r.debut = l.sel
        r.haut_bas = [touche(Qt.Key_Down), touche(Qt.Key_Up)]
        l.sel = 6
    })
    plus(2300, function() { r.taille = etat().couche; r.zones = zones(f.cible); console.log("PRESENTATION " + JSON.stringify(r)) })
"""
CAPTURE = P.OUTILS + """
    var T = Qt.createQmlObject('import QtTest; TestCase { when: false }', f.cible), agi = []
    function boutons(item) { var l = item.visible && item.modelData && item.modelData.text ? [item] : []; for (var n = 0; n < item.children.length; n++) l = l.concat(boutons(item.children[n])); return l }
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
        T.mouseClick(l[5]); r.agi = agi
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


def capture_sur_une_rangee(test, style):
    r, journal = avec_polices(style, CAPTURE)
    test.assertIsNotNone(r, journal[-3000:])
    for erreur in ("ReferenceError", "TypeError", "Binding loop"):
        test.assertNotIn(erreur, journal)
    test.assertEqual(r["noms"], ["Supprimer", "Dossier", "IA", "Cloud", "Habiller", "Épingler"])
    test.assertEqual((r["rangees"], r["dedans"], r["agi"]), (1, True, ["Épingler"]))
    for cle, hauteur in (("six", 112), ("simple", 76)):
        test.assertLessEqual(r[cle][0], 400)
        test.assertLessEqual(r[cle][1], hauteur, cle)


def verrou(test, style, message="", police=None, horloge="grande", heure=12, minute=53):
    """Le SVG du verrou, bien formé."""
    code = """local m = dofile(arg[1])
io.write(m.svg({ couleurs = {}, reglages = { VERROU_HORLOGE = arg[3] }, message = arg[2], police = arg[6], heure = arg[4], minute = arg[5], jour = "lundi", mois = "mai",
  t = { day = 1, hour = tonumber(arg[4]), min = tonumber(arg[5]) }, tr = function(fr) return fr end }))"""
    r = subprocess.run([P.LUA, "-", str(P.VERROU / f"verrou-{style}.luau"), message, horloge, f"{heure:02}", f"{minute:02}", *([police] if police else [])], check=False,
                       input=code, capture_output=True, text=True, timeout=20)
    test.assertEqual((r.returncode, r.stderr), (0, ""))
    P.xml.dom.minidom.parseString(r.stdout)
    return r.stdout


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class IleDracula(unittest.TestCase):
    jouer = P.Presentations.jouer

    def test_trousseau_au_clavier(self):
        r = self.jouer("dracula", LANCEUR, {})
        self.assertTrue(r["propre"])
        self.assertLessEqual(r["taille"][0], 680)
        self.assertLessEqual(r["taille"][1], 400)
        self.assertEqual((r["debut"], r["haut_bas"]), (0, [[1, 3], [0, 3]]))
        self.assertEqual(r["zones"], 5)

    def test_notification_de_capture(self):
        capture_sur_une_rangee(self, "dracula")


@unittest.skipUnless(P.LUA, "lua absent")
class VerrouDracula(unittest.TestCase):
    def lignes(self, message):
        return re.findall(r'<text y="\d+" font-size="20"[^>]*>([^<]*)</text>', verrou(self, "dracula", message))

    def test_minutes_allumees(self):
        """Une couleur pour les minutes passées, une pour celle de maintenant, une pour les autres."""
        for minute in (0, 1, 59):
            jours = re.findall(r'r="(?:7|9)\.4" fill="(#\w{6})"', verrou(self, "dracula", minute=minute))
            self.assertEqual(len(jours), 60)
            self.assertEqual((len(set(jours[:minute])), len(set(jours[minute + 1:]))), (min(minute, 1), min(59 - minute, 1)))
            self.assertNotIn(jours[minute], jours[:minute] + jours[minute + 1:])

    def test_message(self):
        self.assertEqual(self.lignes(""), [])
        self.assertEqual(self.lignes("Si trouvé : 06 12 34 56 78"), ["Si trouvé : 06 12 34 56 78"])
        self.assertEqual(self.lignes("&amp;" * 90), ["&amp;" * 57 + "…"])
        self.assertEqual(self.lignes("é" * 50 + " " + "é" * 50 + " " + "é" * 50), ["é" * 50, "é" * 50 + " " + "é" * 6 + "…"])

    def test_police_choisie(self):
        """Sans guillemets, un nom qui commence par un chiffre rend toute la liste invalide."""
        for horloge in ("grande", "fine", "petite"):
            familles = re.findall(r'font-family="([^"]*)"', verrou(self, "dracula", police="0xProto", horloge=horloge))
            self.assertEqual(len(familles), 2)
            for f in familles:
                self.assertTrue(f.startswith("'0xProto', NC G"), f)


if __name__ == "__main__":
    unittest.main()
