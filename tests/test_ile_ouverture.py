"""Ouverture de l'île (Ile.qml), image par image, hors écran dans une copie de l'île (outils/rendu-ile.py) :
- les points de page et le ⚙ attendent la page : ils ne tombent plus sur la pilule ni sur la bannière qui s'étirent ;
- la page demandée (barre, Super + C puis une page, Spotlight vers une page) est déjà à sa place quand elle apparaît, au
  lieu de remonter depuis la place de la dernière page vue ; d'une page montrée à l'autre, le glissement reste ;
- Super + R sur une page ouverte, ou la fermeture : la page s'efface en 80 ms, pas en 200 sous le Spotlight ;
- survol : la loupe apparaît dans la place que l'île gagne, pas sur la fin du contenu de la pilule (« déc. »).
L'île est échantillonnée toutes les 5 ms pendant chaque transition ; aucune vraie session n'est touchée.
Trois allures : le thème par défaut (Noctalia), un thème à pilule dessinée (Kanagawa) et l'île sans thème. Les pages Son
et Système, coupées par défaut dans l'île, sont réactivées pour le scénario."""
from tests import _isolation  # noqa: F401  (HOME, XDG_*, langue : avant tout le reste)
import importlib.util
import json
from pathlib import Path
import re
import shutil
import tempfile
import unittest

DEPOT = Path(__file__).resolve().parents[1]

# Pilote : des étapes enchaînées ; chaque transition est échantillonnée toutes les 5 ms, le résultat va au journal
SCENARIO = """
    var f = vs.instances[0], i = f.ilot, r = { glisse: null }
    function plus(ms, fn) { Qt.createQmlObject('import QtQuick; Timer { interval: ' + ms + '; running: true }', racine).triggered.connect(fn) }
    function chercher(item, ok) { if (ok(item)) return item; for (var n = 0; n < item.children.length; n++) { var x = chercher(item.children[n], ok); if (x) return x } return null }
    function page(nom) { return i.children.find(c => c.contenu !== undefined && c.modelData === nom) }
    function pageVisible() { return i.children.some(c => c.contenu !== undefined && c.visible) }
    function reglages() { return chercher(i, x => x.objectName === "nc-ile-reglages") }
    function points() { return chercher(i, x => x.courant !== undefined && x.pages !== undefined) }
    function echantillonner(ms, fn, fin) {
        var t0 = Date.now(), tm = Qt.createQmlObject('import QtQuick; Timer { interval: 5; repeat: true; running: true }', racine)
        tm.triggered.connect(function() { var t = Date.now() - t0; fn(t); if (t > ms) { tm.stop(); if (fin) fin() } })
    }
    // Commandes (⚙, points) dessinées sans page, et page voulue vue ailleurs qu'à sa place (16 px)
    function ouverture(nom, cle) {
        r[cle] = { commandesSansPage: 0, horsPlace: [], vue: false }
        echantillonner(700, function(t) {
            if (!pageVisible() && (reglages().visible || points().visible)) r[cle].commandesSansPage++
            var p = page(nom)
            if (p && p.visible) { r[cle].vue = true; if (Math.abs(p.y - 16) > 0.5) r[cle].horsPlace.push(Math.round(p.y)) }
        })
    }
    // Durée du fondu de sortie de la page : de son premier recul à sa disparition
    function fondu(nom, cle) {
        var p = page(nom), debut = -1
        r[cle] = -1
        echantillonner(500, function(t) {
            if (debut < 0 && p.opacity < 0.999) debut = t
            if (debut >= 0 && r[cle] < 0 && !p.visible) r[cle] = t - debut
        })
    }
    // 1. Fermée, Super + C puis une page (comme « ipc call ile page presse ») : un même tour, la page Presse-papiers
    Etat.basculer(nom, true); Etat.aller("presse")
    ouverture("presse", "page")
    plus(900, function() {
        r.commandesApres = reglages().visible && points().visible
        // d'une page montrée à la précédente (Notifications), la page glisse toujours
        Etat.changerVue(-1)
        r.glisse = page(Etat.vueActive).y
    })
    plus(1700, function() { Etat.aller("notifications") })
    // 2. Super + R sur la page Notifications
    plus(2500, function() { Etat.chercher(nom); fondu("notifications", "fonduSpot") })
    // 3. Du Spotlight vers une page (résultat « Presse-papiers ») : l'île est déjà large
    plus(3300, function() { Etat.aller("presse"); ouverture("presse", "spotPage") })
    // 4. Fermeture
    plus(4200, function() { Etat.fermer(); fondu("presse", "fonduFermeture") })
    // 5. Survol de la pilule fermée : la loupe reste invisible tant que l'île n'a pas gagné 20 px (largeurRepos : la
    //    pilule au repos, celle du thème s'il en dessine une)
    plus(5000, function() {
        var s = i.children.find(x => x.largeurEnPlus !== undefined)
        r.loupeSurContenu = 0; r.loupeApres = 0
        f.survolTenu = true
        r.survolee = f.survolee
        echantillonner(600, function(t) { if (i.width - f.largeurRepos < 20 && s.opacity > 0.01) r.loupeSurContenu++ },
                       function() { r.loupeApres = s.opacity })
    })
    plus(5800, function() { console.log("OUVERTURE " + JSON.stringify(r)) })
"""


def charger_rendu():
    spec = importlib.util.spec_from_file_location("rendu_ile_ouverture", DEPOT / "outils/rendu-ile.py")
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


# Thème (STYLE) : défaut, pilule dessinée par le thème, île sans thème (un nom inconnu)
STYLES = ("noctalia", "kanagawa", "sans-theme")
PAGES = "ILE_PAGE_PRESSE=oui\n"


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class Ouverture(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        m = charger_rendu()
        m.ACTIONS["fermee"] = SCENARIO
        m.ATTENTE = 6100
        cls.r, cls.journal = {}, {}
        for style in STYLES:
            with tempfile.TemporaryDirectory(prefix="nct-ouverture-") as d:
                conf = Path(d) / "reglages.conf"
                conf.write_text(f"STYLE={style}\n" + PAGES)
                png, journal = m.rendre("fermee", d, str(conf), None)
            cls.journal[style] = journal
            t = re.search(r"OUVERTURE (\{.*\})", journal)
            cls.r[style] = json.loads(t.group(1)) if png and t else None

    def setUp(self):
        for style in STYLES:
            self.assertIsNotNone(self.r[style], f"{style} : " + self.journal[style][-2000:])
            for erreur in ("ReferenceError", "TypeError", "Binding loop"):
                self.assertNotIn(erreur, self.journal[style], style)

    def test_commandes_avec_la_page(self):
        for style in STYLES:
            r = self.r[style]
            for cle in ("page", "spotPage"):
                with self.subTest(style=style, cle=cle):
                    self.assertTrue(r[cle]["vue"], "la page n'est jamais apparue")
                    self.assertEqual(r[cle]["commandesSansPage"], 0, "⚙ ou points dessinés avant la page")
            with self.subTest(style=style):
                self.assertTrue(r["commandesApres"], "⚙ et points absents une fois la page ouverte")

    def test_page_deja_a_sa_place(self):
        for style in STYLES:
            r = self.r[style]
            for cle in ("page", "spotPage"):
                with self.subTest(style=style, cle=cle):
                    self.assertEqual(r[cle]["horsPlace"], [], "la page apparaît hors de sa place puis remonte")
            with self.subTest(style=style):
                self.assertGreater(abs(r["glisse"] - 16), 20, "d'une page à l'autre, la page ne glisse plus")

    def test_fondu_de_sortie_court(self):
        for style in STYLES:
            for cle in ("fonduSpot", "fonduFermeture"):
                with self.subTest(style=style, cle=cle):
                    self.assertGreaterEqual(self.r[style][cle], 0, "la page ne s'efface pas")
                    # 80 ms en OutCubic : invisible (< 0,01) vers 63 ms ; 200 ms : vers 157 ms
                    self.assertLess(self.r[style][cle], 100, "la page s'efface en 200 ms au lieu de 80")

    def test_loupe_dans_la_place_gagnee(self):
        for style in STYLES:
            with self.subTest(style=style):
                self.assertTrue(self.r[style]["survolee"], "l'île n'est pas survolée : rien à vérifier")
                self.assertEqual(self.r[style]["loupeSurContenu"], 0, "loupe visible avant que l'île ait gagné 20 px")
                self.assertEqual(self.r[style]["loupeApres"], 1, "loupe absente une fois l'île agrandie")


if __name__ == "__main__":
    unittest.main()
