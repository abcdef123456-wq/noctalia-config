"""Thème Noctalia : tailles de la recherche et de la notification, les six boutons d'une capture sur une rangée, et la lune
du verrou, qui montre la vraie phase du jour."""
import calendar
import shutil
import subprocess
import time
import unittest

from tests import test_presentations_themes as P

TAILLES = P.OUTILS + """
    var l, choisie = -1
    function coupes(item) { var c = item.truncated && item.opacity > 0 ? [item.text] : []; for (var n = 0; n < item.children.length; n++) if (item.children[n].visible) c = c.concat(coupes(item.children[n])); return c }
    function montrer(boutons) { Notifs.montrer({ id: "essai" + boutons.length, synthetique: true, appName: "Capture d’écran", summary: "Capture enregistrée", body: "Copiée : Ctrl + V. Clic : annoter.", image: "", appIcon: "",
        desktopEntry: "", urgency: 1, actions: boutons.map(function(t) { return { identifier: t, text: t, invoke: function() {} } }), resident: false, hasInlineReply: false, hints: {} }) }
    function mesure() { var p = chercher(f.cible, "nc-ile-banniere").presentation, ys = {}, b = chercher(p, "nc-banniere-boutons")
        var hauts = [], textes = []
        for (var n = 0; n < b.children.length; n++) if (b.children[n].modelData) { ys[b.children[n].y] = 1; hauts.push(b.children[n].height); textes.push(b.children[n].children[0].font.pixelSize) }
        return { taille: etat().couche.slice(0, 2), rangees: Object.keys(ys).length, coupes: coupes(p), bouton: Math.min.apply(null, hauts), texte: Math.min.apply(null, textes), nombre: hauts.length } }
    plus(500, function() { Etat.saisie = "fir"; Etat.chercher(nom) })
    plus(1500, function() {
        for (var x = chercher(f.cible, "nc-spotlight-champ"); x && !l; x = x.parent) if (x.resultats !== undefined && x.valider) l = x
        var liste = []
        for (var k = 0; k < 5; k++) (function(k) { liste.push({ titre: "Résultat " + k, sous: "Description", f: function() { choisie = k } }) })(k)
        l.resultats = liste; l.sel = 0
    })
    plus(2000, function() { r.propre = !!l.presentation; r.lanceur = etat().couche.slice(0, 2); r.coupes = coupes(l.presentation); l.sel = 3; l.valider(3, false); r.choisie = choisie; Etat.fermer() })
    plus(2500, function() { montrer([]) })
    plus(3000, function() { r.simple = mesure(); montrer(["Supprimer", "Dossier", "IA", "Cloud", "Habiller", "Épingler"]) })
    plus(3500, function() { r.capture = mesure(); montrer(["Répondre maintenant", "Marquer comme lu", "Supprimer la conversation"]) })
    plus(4000, function() { r.longs = mesure(); console.log("PRESENTATION " + JSON.stringify(r)) })
"""


class Tailles:
    """Commun à Noctalia et Noir pur : les limites données pour un écran de 1600 × 1000."""
    jouer = P.Presentations.jouer

    def test_tailles(self):
        r = self.jouer(self.THEME, TAILLES, {})
        self.assertTrue(r["propre"])
        self.assertLessEqual(r["lanceur"][0], 680)
        self.assertLessEqual(r["lanceur"][1], 400)
        self.assertEqual((r["coupes"], r["choisie"]), ([], 3))
        for cas, haut, rangees in (("simple", 76, 0), ("capture", 112, 1), ("longs", 148, 2)):
            with self.subTest(cas=cas):
                self.assertLessEqual(r[cas]["taille"][0], 400)
                self.assertLessEqual(r[cas]["taille"][1], haut)
                self.assertEqual((r[cas]["rangees"], r[cas]["coupes"]), (rangees, []))
        self.assertEqual(r["capture"]["nombre"], 6)
        self.assertGreaterEqual(r["capture"]["bouton"], 22)
        self.assertGreaterEqual(r["capture"]["texte"], 11)


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class Noctalia(Tailles, unittest.TestCase):
    THEME = "noctalia"


def verrou(theme, quand="2026-12-30", message="", en=False, horloge="grande", couleur="", police=None, photo=None, heure="12:00"):
    """L'image du verrou d'un thème, à midi (temps universel) du jour donné."""
    code = """local jours, mois = { "dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi" }, { [9] = "septembre", [12] = "décembre" }
local t = os.date("!*t", tonumber(arg[2]))
io.write(dofile(arg[1]).svg({ couleurs = { mSurface = "#1a1e24", mOnSurface = "#f2f2f3", mPrimary = "#6798e4" }, reglages = { VERROU_HORLOGE = arg[5], VERROU_COULEUR = arg[6] },
  maintenant = tonumber(arg[2]), message = arg[3], heure = string.sub(arg[9], 1, 2), minute = string.sub(arg[9], 4), jour = jours[t.wday], mois = mois[t.month], semaine = 1, t = t, accentTexte = "#6798e4",
  police = arg[7] ~= "" and arg[7] or nil, photo = arg[8] ~= "" and arg[8] or nil, tr = function(fr, en) return arg[4] == "en" and en or fr end }))"""
    midi = calendar.timegm(time.strptime(quand + " 12", "%Y-%m-%d %H"))
    r = subprocess.run([P.LUA, "-", str(P.VERROU / f"verrou-{theme}.luau"), str(midi), message, "en" if en else "fr", horloge, couleur, police or "", photo or "", heure],
                       check=False, input=code, capture_output=True, text=True, timeout=20)
    if r.returncode or r.stderr:
        raise AssertionError(r.stderr)
    P.xml.dom.minidom.parseString(r.stdout)
    return r.stdout


@unittest.skipUnless(P.LUA, "lua absent")
class VerrouNoctalia(unittest.TestCase):
    def test_vraie_lune(self):
        """Dates des almanachs : nouvelle lune le 9 décembre 2026, premier quartier le 17, pleine lune le 24, dernier quartier le 30."""
        for jour, fr, en in (("2026-12-09", "nouvelle lune", "new moon"), ("2026-12-13", "premier croissant", "waxing crescent"),
                             ("2026-12-17", "premier quartier", "first quarter"), ("2026-12-20", "lune gibbeuse croissante", "waxing gibbous"),
                             ("2026-12-24", "pleine lune", "full moon"), ("2026-12-27", "lune gibbeuse décroissante", "waning gibbous"),
                             ("2026-12-30", "dernier quartier", "last quarter"), ("2026-12-05", "dernier croissant", "waning crescent")):
            with self.subTest(jour=jour):
                self.assertIn(">" + fr + "<", verrou("noctalia", jour))
                self.assertIn(">" + en + "<", verrou("noctalia", jour, en=True))

    def test_message_et_reglages(self):
        self.assertIn(">Tom &amp; Léa<", verrou("noctalia", message="Tom &amp; Léa"))
        self.assertIn("&amp;…<", verrou("noctalia", message="&amp;" * 200))
        self.assertIn('font-weight="200"', verrou("noctalia", horloge="fine"))
        self.assertIn('font-size="140"', verrou("noctalia", horloge="petite"))
        self.assertIn("'0xProto', Inter", verrou("noctalia", police="0xProto", photo="x.png", couleur="accent"))


if __name__ == "__main__":
    unittest.main()
