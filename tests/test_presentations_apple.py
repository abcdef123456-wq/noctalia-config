"""Thème Apple : tailles de la recherche et de la notification, les six boutons d'une capture sur une rangée, et l'heure de
verre, qui reste lisible quel que soit le fond d'écran."""
import re
import shutil
import subprocess
import unittest

from tests import test_presentations_themes as P

TAILLES = P.OUTILS + """
    var l, choisie = -1
    function coupes(item) { var c = item.truncated && item.opacity > 0 ? [item.text] : []; for (var n = 0; n < item.children.length; n++) if (item.children[n].visible) c = c.concat(coupes(item.children[n])); return c }
    function montrer(boutons) { Notifs.montrer({ id: "essai" + boutons.length, synthetique: true, appName: "Capture d’écran", summary: "Capture enregistrée", body: "Copiée : Ctrl + V. Clic : annoter.", image: "", appIcon: "",
        desktopEntry: "", urgency: 1, actions: boutons.map(function(t) { return { identifier: t, text: t, invoke: function() {} } }), resident: false, hasInlineReply: false, hints: {} }) }
    function mesure() { var p = chercher(f.cible, "nc-ile-banniere").presentation, rangs = p.places.map(function(x) { return x.rang })
        return { taille: etat().couche.slice(0, 2), rangees: rangs.length ? Math.max.apply(null, rangs) + 1 : 0, coupes: coupes(p), police: p.rangement.police } }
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
    """Commun aux thèmes de cette série : les limites données pour un écran de 1600 × 1000."""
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
                self.assertGreaterEqual(r[cas]["police"], 11)


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class Apple(Tailles, unittest.TestCase):
    THEME = "apple"


def verrou(theme, fond="", message="", couleur="", surface="#1c1c1e", encre="#f5f5f7", heure="12"):
    """L'image du verrou d'un thème, sur un fond d'écran d'une couleur donnée (vide : inconnue)."""
    code = """local fond = arg[2]
if fond ~= "" then noctalia = { expandPath = function(x) return x end, readFile = function() return fond end } end
io.write(dofile(arg[1]).svg({ couleurs = { mSurface = arg[5], mOnSurface = arg[7], mPrimary = "#0a84ff" }, reglages = { VERROU_COULEUR = arg[4] }, message = arg[3], heure = arg[6], minute = "53",
  jour = "lundi", mois = "mai", semaine = 18, t = { day = 1, month = 5, yday = 121, year = 2026, hour = tonumber(arg[6]), min = 53, wday = 2 }, accentTexte = "#0a84ff", tr = function(fr) return fr end }))"""
    r = subprocess.run([P.LUA, "-", str(P.VERROU / f"verrou-{theme}.luau"), fond, message, couleur, surface, heure, encre], check=False, input=code,
                       capture_output=True, text=True, timeout=20)
    if r.returncode or r.stderr:
        raise AssertionError(r.stderr)
    P.xml.dom.minidom.parseString(r.stdout)
    return r.stdout


def rvb(c):
    return [int(c[i:i + 2], 16) / 255 for i in (1, 3, 5)]


def contraste(a, b):
    x, y = (sum(p * (v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4) for p, v in zip((.2126, .7152, .0722), c)) + .05 for c in (a, b))
    return max(x, y) / min(x, y)


@unittest.skipUnless(P.LUA, "lua absent")
class VerrouApple(unittest.TestCase):
    def test_verre_lisible(self):
        """Le bas des chiffres est le plus transparent : au moins 3:1 avec le fond d'écran, sous le voile de Noctalia (30 %)."""
        for surface in ("#1c1c1e", "#f2f2f7"):
            for fond in ("#000000", "#2b245f", "#a79d8f", "#808080", "#ffd000", "#ffffff"):
                for couleur in ("", "accent"):
                    with self.subTest(surface=surface, fond=fond, couleur=couleur):
                        arrets = re.findall(r'stop-color="(#\w+)" stop-opacity="([\d.]+)"', verrou("apple", fond, couleur=couleur, surface=surface))
                        derriere = [a * .7 + b * .3 for a, b in zip(rvb(fond), rvb(surface))]
                        self.assertEqual(len(arrets), 2)
                        for encre, dose in arrets:
                            verre = [a * (1 - float(dose)) + b * float(dose) for a, b in zip(derriere, rvb(encre))]
                            self.assertGreaterEqual(contraste(verre, derriere), 3)

    def test_sans_couleur_du_fond(self):
        self.assertIn('stop-opacity="0.93"', verrou("apple"))

    def test_message(self):
        self.assertNotIn('font-size="20"', verrou("apple"))
        self.assertIn(">Tom &amp; Léa<", verrou("apple", message="Tom &amp; Léa"))
        self.assertIn("&amp;…<", verrou("apple", message="&amp;" * 200))


if __name__ == "__main__":
    unittest.main()
