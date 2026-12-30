"""Synthwave. La route : le premier plan est le résultat choisi, elle avance toujours sauf si on recule d'un cran. La voiture :
les six boutons d'une capture sur une rangée, dans 400 × 112. Le tableau de bord : une barre par minute, ton message en une ou
deux lignes, des chiffres à sept segments sauf si une police est choisie."""
import re
import shutil
import subprocess
import unittest
from unittest import mock

from tests import test_presentations_themes as P

LANCEUR = P.OUTILS + """
    var T = Qt.createQmlObject('import QtTest; TestCase { when: false }', f.cible), champ, l
    function touche(k) { T.keyClick(k, Qt.NoModifier); return l.sel }
    plus(500, function() { Etat.saisie = "fir"; Etat.chercher(nom) })
    plus(1500, function() {
        champ = chercher(f.cible, "nc-spotlight-champ")
        for (var x = champ; x && !l; x = x.parent) if (x.resultats !== undefined && x.valider) l = x
        r.propre = !!(l && l.presentation)
        var liste = []
        for (var k = 0; k < 7; k++) liste.push({ titre: "Rayon " + k, sous: "", f: function() {} })
        l.resultats = liste
        r.taille = etat().couche
        r.haut_bas = [touche(Qt.Key_Down), touche(Qt.Key_Down), touche(Qt.Key_Up)]
        r.recul = l.presentation.cible
        l.sel = 6; r.bout = [touche(Qt.Key_Down), l.presentation.cible]
        l.sel = 0; r.tour = l.presentation.cible
    })
    plus(2300, function() { r.position = l.presentation.position; console.log("PRESENTATION " + JSON.stringify(r)) })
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


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class IleSynthwave(unittest.TestCase):
    jouer = P.Presentations.jouer

    def test_route_au_clavier(self):
        r = self.jouer("synthwave", LANCEUR, {})
        self.assertTrue(r["propre"])
        self.assertLessEqual(r["taille"][0], 680)
        self.assertLessEqual(r["taille"][1], 400)
        self.assertEqual((r["haut_bas"], r["recul"]), ([1, 2, 1], 1))
        self.assertEqual(r["bout"], [6, 6])
        self.assertEqual((r["tour"], r["position"]), (7, 7))              # la ligne d'arrivée passée, elle ne revient pas en arrière

    def test_notification_de_capture(self):
        r, journal = avec_polices("synthwave", CAPTURE)
        self.assertIsNotNone(r, journal[-3000:])
        for erreur in ("ReferenceError", "TypeError", "Binding loop"):
            self.assertNotIn(erreur, journal)
        self.assertEqual(r["noms"], ["Supprimer", "Dossier", "IA", "Cloud", "Habiller", "Épingler"])
        self.assertEqual((r["rangees"], r["dedans"], r["agi"]), (1, True, ["Épingler"]))
        for cle, hauteur in (("six", 112), ("simple", 76)):
            self.assertLessEqual(r[cle][0], 400)
            self.assertLessEqual(r[cle][1], hauteur, cle)


@unittest.skipUnless(P.LUA, "lua absent")
class VerrouSynthwave(unittest.TestCase):
    def svg(self, message="", police=None, heure="12", minute="53"):
        code = """local m = dofile(arg[1])
io.write(m.svg({ couleurs = {}, reglages = { VERROU_HORLOGE = "grande" }, message = arg[2], heure = arg[3], minute = arg[4], police = arg[5], jour = "lundi", mois = "mai",
  t = { day = 1 }, tr = function(fr) return fr end }))"""
        r = subprocess.run([P.LUA, "-", str(P.VERROU / "verrou-synthwave.luau"), message, heure, minute, *([police] if police else [])], check=False, input=code,
                           capture_output=True, text=True, timeout=20)
        self.assertEqual((r.returncode, r.stderr), (0, ""))
        P.xml.dom.minidom.parseString(r.stdout)
        return r.stdout

    def lignes(self, message):
        return re.findall(r'<text [^>]*font-size="(15|17)"[^>]*>([^<]*)</text>', self.svg(message))

    def test_message(self):
        self.assertEqual(self.lignes(""), [])
        self.assertEqual(self.lignes("Si trouvé : 06 12 34 56 78"), [("17", "Si trouvé : 06 12 34 56 78")])
        self.assertEqual(self.lignes("&amp;" * 120), [("15", "&amp;" * 81 + "…")])
        self.assertEqual(self.lignes("é" * 60 + " " + "é" * 60 + " " + "é" * 60), [("15", "é" * 60), ("15", "é" * 60 + " " + "é" * 20 + "…")])

    def test_minutes_et_chiffres(self):
        for heure, minute in (("01", "23"), ("14", "56"), ("07", "38"), ("19", "49"), ("00", "00")):
            svg = self.svg(heure=heure, minute=minute)
            self.assertNotIn("nan", svg.lower())
            self.assertEqual(svg.count('stroke-width="9.6" opacity=".15"'), 60 - int(minute))

    def test_police_choisie(self):
        """Sans guillemets, un nom qui commence par un chiffre rend toute la liste invalide."""
        svg = self.svg(police="0xProto")
        self.assertEqual(re.findall(r'font-family="([^"]*)"', svg), ["'0xProto', Inter, Noto Sans, sans-serif"])
        self.assertEqual("".join(re.findall(r'font-size="140"[^>]*>(\d)<', svg)), "12531253")      # la lueur, puis les chiffres


if __name__ == "__main__":
    unittest.main()
