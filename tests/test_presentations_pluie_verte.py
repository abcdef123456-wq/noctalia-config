"""Pluie verte. Lanceur et notification : taille tenue (680 × 400 ; 400 × 76, 112 avec une rangée de boutons), cinq résultats à la
fois, les six boutons d'une capture sur une rangée et cliquables. Verrou : l'heure en toutes lettres, dessin court (Noctalia
n'accorde que 25 ms à un greffon), aucun filet de pluie sur la date ni sur le mot de passe, message sur deux lignes."""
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
SIX = ["Supprimer", "Dossier", "IA", "Cloud", "Habiller", "Épingler"]
NOTIFICATION = P.OUTILS + """
    var T = Qt.createQmlObject('import QtTest; TestCase { when: false }', f.cible), agi = []
    function bouton(t) { return { identifier: t, text: t, invoke: function() { agi.push(t) } } }
    function montrer(id, textes) {
        Notifs.montrer({ id: id, synthetique: true, appName: "Capture d’écran", summary: "Capture enregistrée", body: "Copiée : Ctrl + V. Clic : annoter.", image: "",
                         appIcon: "", desktopEntry: "", urgency: 1, actions: textes.map(bouton), resident: false, hasInlineReply: false, hints: {} })
    }
    function mots(item, liste) { if (item.text !== undefined && item.visible && liste.indexOf(item.text) >= 0) trouves.push(item); for (var i = 0; i < item.children.length; i++) mots(item.children[i], liste) }
    var SIX = @SIX@, trouves = []
    plus(500, function() { montrer("a", []) })
    plus(1300, function() { r.sans = etat().couche; montrer("b", SIX) })
    plus(2200, function() {
        r.propre = !!chercher(f.cible, "nc-@THEME@-banniere")
        r.six = etat().couche
        mots(f.couche, SIX)
        r.places = trouves.map(function(x) { var q = x.mapToItem(f.couche, 0, 0); return [x.text, Math.round(q.x), Math.round(q.y), Math.round(q.x + x.width), !!x.truncated] })
        T.mouseClick(trouves[2], trouves[2].width / 2, trouves[2].height / 2)
        r.agi = agi
        console.log("PRESENTATION " + JSON.stringify(r))
    })
"""


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class PresentationsPluieVerte(unittest.TestCase):
    THEME = "pluie-verte"
    jouer = P.Presentations.jouer

    def test_lanceur(self):
        r = self.jouer(self.THEME + "\nSPOTLIGHT_RESULTATS=5", LANCEUR, {})          # la conf commence par STYLE=
        self.assertEqual((r["propre"], r["focus"]), (True, True))
        for etat in ("couche", "vide"):
            self.assertLessEqual(r[etat][0], 680)
            self.assertLessEqual(r[etat][1], 400)
        self.assertEqual(r["premier"], 3, "neuf résultats, le huitième choisi : il reste à l'écran")

    def test_notification(self):
        r = self.jouer(self.THEME, NOTIFICATION.replace("@THEME@", self.THEME).replace("@SIX@", P.json.dumps(SIX)), {})
        self.assertTrue(r["propre"])
        self.assertLessEqual(r["sans"][0], 400)
        self.assertLessEqual(r["sans"][1], 76)
        self.assertLessEqual(r["six"][0], 400)
        self.assertLessEqual(r["six"][1], 112)
        self.assertEqual([x[0] for x in r["places"]], SIX)
        self.assertEqual(len({x[2] for x in r["places"]}), 1, "une seule rangée")
        self.assertFalse(any(x[4] for x in r["places"]), "aucun nom coupé")
        for avant, apres in zip(r["places"], r["places"][1:]):
            self.assertLess(avant[3], apres[1])
        self.assertEqual(r["agi"], ["IA"])


def dessin(theme, heure=(12, 53), langue="fr", message="", police=None, horloge="grande", couleurs="{}"):
    """Le SVG du verrou d'un thème, le 1er mai 2028."""
    code = """local m = dofile(arg[1])
local h, min = tonumber(arg[4]), tonumber(arg[5])
io.write(m.svg({ couleurs = COULEURS, reglages = { VERROU_HORLOGE = arg[3] }, message = arg[2], police = arg[7], heure = string.format("%02d", h),
  minute = string.format("%02d", min), jour = "lundi", mois = "mai", semaine = 18, t = { day = 1, month = 5, year = 2028, yday = 122, wday = 2, hour = h, min = min },
  tr = function(fr, en) return arg[6] == "en" and en or fr end }))""".replace("COULEURS", couleurs)
    r = subprocess.run([P.LUA, "-", str(P.VERROU / ("verrou-" + theme + ".luau")), message, horloge, str(heure[0]), str(heure[1]), langue,
                        *([police] if police else [])], check=False, input=code, capture_output=True, text=True, timeout=20)
    if r.returncode or r.stderr:
        raise AssertionError(r.stderr)
    P.xml.dom.minidom.parseString(r.stdout)
    return r.stdout


@unittest.skipUnless(P.LUA, "lua absent")
class VerrouPluieVerte(unittest.TestCase):
    def svg(self, *a, **k):
        return dessin("pluie-verte", *a, **k)

    def test_heure_en_mots(self):
        for heure, langue, mots in (((0, 0), "fr", ["MINUIT", "PILE"]), ((1, 1), "fr", ["UNE", "HEURE", "UNE"]),
                                    ((21, 17), "fr", ["VINGT ET UNE", "HEURES", "DIX-SEPT"]), ((16, 40), "fr", ["SEIZE", "HEURES", "QUARANTE"]),
                                    ((0, 0), "en", ["ZERO", "O’CLOCK"]), ((19, 4), "en", ["NINETEEN", "OH FOUR"]), ((20, 59), "en", ["TWENTY", "FIFTY-NINE"])):
            self.assertEqual(re.findall(r'<text x="150"[^>]*>([^<]*)</text>', self.svg(heure, langue)), mots)

    def test_au_sec_et_dessin_court(self):
        for heure in ((10, 10), (12, 53), (23, 59)):
            svg = self.svg(heure, message="Bonjour")
            self.assertLess(len(svg.encode()), 50000)
            filets = [(float(x), int(y) + int(v)) for x, y, v in re.findall(r'<path d="M(-?[\d.]+) (-?\d+)h[\d.]+v(\d+)h', svg)]
            self.assertGreater(len(filets), 500)
            self.assertFalse([f for f in filets if 157 < f[0] < 420 and f[1] > 612 or 157 < f[0] < 480 and f[1] > 700], "rien sur la date ni sur le mot de passe")

    def test_message(self):
        def lignes(message):
            return re.findall(r'<text [^>]*font-size="20"[^>]*>([^<]*)</text>', self.svg(message=message))
        self.assertEqual(lignes(""), [])
        self.assertEqual(lignes("&amp;" * 60), ["&amp;" * 47 + "…"])
        self.assertEqual(lignes("é" * 40 + " " + "é" * 40 + " " + "é" * 40), ["é" * 40, "é" * 40 + " " + "é" * 6 + "…"])

    def test_police_choisie(self):
        self.assertEqual(re.findall(r'font-family="([^"]*)"', self.svg(police="0xProto")),
                         ["'0xProto', JetBrains Mono, JetBrainsMono Nerd Font Mono, DejaVu Sans Mono, monospace"])


if __name__ == "__main__":
    unittest.main()
