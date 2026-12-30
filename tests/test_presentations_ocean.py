"""Océan. Lanceur « La carte marine » et notification « La bouteille à la mer » : taille tenue (680 × 400 ; 400 × 76, 112 avec une rangée
de boutons), le résultat choisi reste sur la carte, les six boutons d'une capture sur une rangée et cliquables. Verrou « Le hublot » :
dessin court (Noctalia n'accorde que 25 ms à un greffon), l'eau monte avec les minutes, message sur deux lignes, police entre guillemets."""
import re
import shutil
import subprocess
import unittest

from tests import test_presentations_themes as P

LANCEUR = P.OUTILS + """
    var champ, l
    plus(500, function() { Etat.saisie = "fir"; Etat.chercher(nom) })
    plus(1500, function() {
        champ = chercher(f.cible, "nc-spotlight-champ")
        for (var x = champ; x && !l; x = x.parent) if (x.resultats !== undefined && x.valider) l = x
        r.propre = !!(l && l.presentation); r.focus = champ.activeFocus
        var liste = []
        for (var k = 0; k < 9; k++) liste.push({ titre: "Résultat " + k, sous: "", f: function() {} })
        l.resultats = liste; l.sel = 7
    })
    plus(2000, function() {
        r.couche = etat().couche; r.premier = l.presentation.premier
        champ.text = "zzzz"; l.resultats = []
    })
    plus(2600, function() { r.vide = etat().couche; console.log("PRESENTATION " + JSON.stringify(r)) })
"""
NOTIFICATION = P.OUTILS + """
    var T = Qt.createQmlObject('import QtTest; TestCase { when: false }', f.cible), agi = []
    function bouton(t) { return { identifier: t, text: t, invoke: function() { agi.push(t) } } }
    function montrer(id, titre, textes) {
        Notifs.montrer({ id: id, synthetique: true, appName: "Capture", summary: titre, body: "Copiée : Ctrl + V. Clic : annoter.", image: "",
                         appIcon: "", desktopEntry: "", urgency: 1, actions: textes.map(bouton), resident: false, hasInlineReply: false, hints: {} })
    }
    function mots(item, liste) { if (item.text !== undefined && item.visible && liste.indexOf(item.text) >= 0) trouves.push(item); for (var i = 0; i < item.children.length; i++) mots(item.children[i], liste) }
    var SIX = ["Supprimer", "Dossier", "IA", "Cloud", "Habiller", "Épingler"], trouves = []
    plus(500, function() { montrer("a", "Capture copiée", []) })
    plus(1300, function() { r.sans = etat().couche; montrer("b", "Capture copiée", SIX) })
    plus(2200, function() {
        r.propre = !!chercher(f.cible, "nc-" + Couleurs.themeActif + "-banniere")
        r.six = etat().couche
        mots(f.couche, SIX)
        r.places = trouves.map(function(x) { var q = x.mapToItem(f.couche, 0, 0); return [x.text, Math.round(q.x), Math.round(q.y), Math.round(q.x + x.width), !!x.truncated] })
        T.mouseClick(trouves[2], trouves[2].width / 2, trouves[2].height / 2)
        r.agi = agi
        console.log("PRESENTATION " + JSON.stringify(r))
    })
"""


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class PresentationsOcean(unittest.TestCase):
    THEME = "ocean"
    PREMIER = 4                  # neuf résultats, le huitième choisi : la première île ; toujours paire, une île garde son rang
    jouer = P.Presentations.jouer

    def test_lanceur(self):
        r = self.jouer(self.THEME, LANCEUR, {})
        self.assertEqual((r["propre"], r["focus"]), (True, True))
        for etat in ("couche", "vide"):
            self.assertLessEqual(r[etat][0], 680)
            self.assertLessEqual(r[etat][1], 400)
        self.assertEqual(r["premier"], self.PREMIER, "le résultat choisi reste à l'écran")

    def test_notification(self):
        r = self.jouer(self.THEME, NOTIFICATION, {})
        self.assertTrue(r["propre"])
        self.assertLessEqual(r["sans"][0], 400)
        self.assertLessEqual(r["sans"][1], 76)
        self.assertLessEqual(r["six"][0], 400)
        self.assertLessEqual(r["six"][1], 112)
        self.assertEqual([x[0] for x in r["places"]], ["Supprimer", "Dossier", "IA", "Cloud", "Habiller", "Épingler"])
        self.assertEqual(len({x[2] for x in r["places"]}), 1, "une seule rangée")
        self.assertFalse(any(x[4] for x in r["places"]), "aucun nom coupé")
        for avant, apres in zip(r["places"], r["places"][1:]):
            self.assertLess(avant[3], apres[1])
        self.assertEqual(r["agi"], ["IA"])


@unittest.skipUnless(P.LUA, "lua absent")
class VerrouOcean(unittest.TestCase):
    THEME = "ocean"
    POLICES = frozenset(("'0xProto', NC Jost, Jost, sans-serif", "'0xProto', NC Jost Fin, Jost, sans-serif"))
    LIGNE, CORPS = 36, 20        # lettres par ligne et taille du message

    def svg(self, message="", police=None, horloge="grande", minute=53):
        code = """local m = dofile(arg[1])
io.write(m.svg({ couleurs = {}, reglages = { VERROU_HORLOGE = arg[3] }, message = arg[2], police = arg[5], heure = "12", minute = arg[4], jour = "lundi", mois = "mai", semaine = 18,
  t = { day = 1, month = 5, year = 2028, yday = 122, wday = 2, hour = 12, min = tonumber(arg[4]) }, tr = function(fr) return fr end }))"""
        r = subprocess.run([P.LUA, "-", str(P.VERROU / ("verrou-" + self.THEME + ".luau")), message, horloge, str(minute), *([police] if police else [])], check=False,
                           input=code, capture_output=True, text=True, timeout=20)
        self.assertEqual((r.returncode, r.stderr), (0, ""))
        P.xml.dom.minidom.parseString(r.stdout)
        return r.stdout

    def test_dessin_court(self):
        self.assertLess(len(self.svg("Bonjour").encode()), 50000)

    def test_message(self):
        def lignes(message):
            return re.findall(f'<text [^>]*font-size="{self.CORPS}"[^>]*>([^<]*)</text>', self.svg(message))
        self.assertEqual(lignes(""), [])
        self.assertEqual(lignes("&amp;" * 60), ["&amp;" * (self.LIGNE - 1) + "…"])
        mot = "é" * (self.LIGNE - 6)
        self.assertEqual(lignes(" ".join([mot] * 3)), [mot, mot + "…"])

    def test_eau_monte(self):
        niveaux = [float(re.search(r"M90 ([\d.]+)", self.svg(minute=m)).group(1)) for m in (0, 26, 59)]
        self.assertGreater(niveaux[0], niveaux[1])
        self.assertGreater(niveaux[1], niveaux[2])

    def test_police_choisie(self):
        for horloge in ("grande", "fine", "petite"):
            self.assertLessEqual(set(re.findall(r'font-family="([^"]*)"', self.svg(police="0xProto", horloge=horloge))), self.POLICES, horloge)


if __name__ == "__main__":
    unittest.main()
