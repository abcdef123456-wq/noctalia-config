"""Super + R depuis la pilule : l'île grandit jusqu'à la taille du Spotlight, sans passer par celle d'une page, et sa
surface garde sa place.
- Au tour où l'île s'ouvre, fen.taille vaut encore la page (432 px de large) : la cible de l'île la lisait, l'île sautait
  à cette taille, vide, puis rétrécissait jusqu'au Spotlight. La cible lit maintenant la taille du Spotlight à la source.
- La surface garde la largeur de l'écran : 800 px au repos puis tout l'écran pour le Spotlight, Hyprland la replaçait
  avant que l'île ait redessiné, et la pilule apparaissait deux images à 400 px du bord gauche.
Hors écran, dans une copie de l'île (outils/rendu-ile.py) ; aucune vraie session n'est touchée."""
from tests import _isolation  # noqa: F401  (HOME, XDG_*, langue : avant tout le reste)
import importlib.util
import json
from pathlib import Path
import re
import shutil
import tempfile
import unittest

DEPOT = Path(__file__).resolve().parents[1]
ILE = DEPOT / "home/.config/quickshell/nc-ile/Ile.qml"

# Pilote : toutes les valeurs prises par la cible et par la taille de l'île, notées à chaque changement (un minuteur
# manquerait celles d'un même tour)
SCENARIO = """
    var f = vs.instances[0], i = f.ilot, r = { cibleL: [], cibleH: [], largeurs: [], hauteurs: [] }
    function plus(ms, fn) { Qt.createQmlObject('import QtQuick; Timer { interval: ' + ms + '; running: true }', racine).triggered.connect(fn) }
    plus(300, function() { PetalePanneaux.enPanne = Couleurs.themeActif })      // dessin commun : c'est la pilule qui grandit
    plus(600, function() {
        r.pilule = [i.width, i.height]
        i.cibleLargeurChanged.connect(function() { r.cibleL.push(Math.round(i.cibleLargeur)) })
        i.cibleHauteurChanged.connect(function() { r.cibleH.push(Math.round(i.cibleHauteur)) })
        i.widthChanged.connect(function() { r.largeurs.push(Math.round(i.width)) })
        i.heightChanged.connect(function() { r.hauteurs.push(Math.round(i.height)) })
        Etat.chercher(nom)
    })
    plus(2200, function() {
        r.fin = [Math.round(i.width), Math.round(i.height)]
        r.spotlight = f.recherche
        console.log("SPOTLIGHT " + JSON.stringify(r))
    })
"""


def charger_rendu():
    spec = importlib.util.spec_from_file_location("rendu_ile_spotlight_taille", DEPOT / "outils/rendu-ile.py")
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class TailleOuverture(unittest.TestCase):
    """Par thème : le thème par défaut (ressort sur la largeur) et Kanagawa (atlas : capsule animée)."""
    resultats = {}
    journaux = {}

    @classmethod
    def setUpClass(cls):
        for nom, reglages in (("defaut", ""), ("kanagawa", "STYLE=kanagawa\n")):
            m = charger_rendu()
            m.ACTIONS["fermee"] = SCENARIO
            m.ATTENTE = 2500
            with tempfile.TemporaryDirectory(prefix="nct-spot-taille-") as d:
                conf = Path(d) / "reglages.conf"
                conf.write_text(reglages + "ILE_RESUME_REVEIL=non\n")
                png, journal = m.rendre("fermee", d, str(conf), None)
            t = re.search(r"SPOTLIGHT (\{.*\})", journal)
            cls.journaux[nom] = journal
            cls.resultats[nom] = json.loads(t.group(1)) if png and t else None

    def lire(self, nom):
        r = self.resultats[nom]
        self.assertIsNotNone(r, self.journaux[nom][-2000:])
        for erreur in ("ReferenceError", "TypeError", "Binding loop"):
            self.assertNotIn(erreur, self.journaux[nom])
        self.assertTrue(r["spotlight"], "le Spotlight ne s'est pas ouvert")
        return r

    def test_cible_jamais_a_la_taille_d_une_page(self):
        for nom in self.resultats:
            with self.subTest(theme=nom):
                r = self.lire(nom)
                largeur, hauteur = r["fin"]
                self.assertTrue(r["cibleL"], "la cible n'a pas changé")
                self.assertLessEqual(max(r["cibleL"]), largeur, "cible plus large que le Spotlight : %s" % r["cibleL"])
                # 136 : hauteur du Spotlight tant que son contenu n'est pas chargé (Ile.qml, spot.hauteurVoulue)
                self.assertLessEqual(max(r["cibleH"]), max(hauteur, 136), "cible plus haute que le Spotlight : %s" % r["cibleH"])

    def test_l_ile_grandit_sans_depasser(self):
        r = self.lire("kanagawa")                  # capsule animée, sans ressort : aucun rebond permis
        largeur, hauteur = r["fin"]
        self.assertGreater(len(r["largeurs"]), 3, "l'île a pris sa taille d'un coup : %s" % r["largeurs"])
        self.assertLessEqual(max(r["largeurs"]), largeur, r["largeurs"])
        self.assertLessEqual(max(r["hauteurs"]), hauteur, r["hauteurs"])
        self.assertEqual(r["largeurs"], sorted(r["largeurs"]), "la largeur recule pendant l'ouverture")


class SurfaceFixe(unittest.TestCase):
    def test_largeur_de_la_surface_constante(self):
        src = ILE.read_text()
        m = re.search(r"^    implicitWidth: (.*)$", src, re.M)
        self.assertIsNotNone(m)
        self.assertEqual(m.group(1).strip(), "modelData.width",
                         "la largeur de la surface change : Hyprland la replace avant que l'île ait redessiné")
        m = re.search(r"readonly property real origineX: (.*)$", src, re.M)
        self.assertIsNotNone(m)
        self.assertNotIn("pleinEcran", m.group(1), "l'origine de la surface bouge à l'ouverture du Spotlight")


if __name__ == "__main__":
    unittest.main()
