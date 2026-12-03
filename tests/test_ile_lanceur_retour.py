"""Retour du lanceur (Super + R) vers la pilule, après Entrée ou Échap : l'île garde le fond et le filet du lanceur tant
que son contenu est encore visible, comme à l'ouverture.
- Thèmes de l'atlas à capsule (Kanagawa, Dracula…) : dès la fermeture, l'île se croyait déjà « ligne de l'atlas » au
  repos (ligneAtlas) et perdait son fond et son filet. Pendant deux à quatre images, le texte du lanceur et l'heure de la
  pilule se croisaient sur le bureau, sans fond (Kanagawa : fond à 46 % ; Dracula : texte sans aucun fond).
- Une fois l'île revenue à la pilule, elle redevient transparente sous la capsule (rien ne change à l'image).
Entrée et Échap passent tous deux par Etat.fermer() : le test l'appelle directement.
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

# Pilote : à chaque changement de la forme pendant le retour, la couleur du fond, son filet et l'étirement (le contenu du
# lanceur est à cette opacité) ; un minuteur manquerait l'état d'un seul tour
SCENARIO = """
    var f = vs.instances[0], i = f.ilot, r = { retour: [] }
    function plus(ms, fn) { Qt.createQmlObject('import QtQuick; Timer { interval: ' + ms + '; running: true }', racine).triggered.connect(fn) }
    function noter() {
        if (f.recherche || !i.retourSpot) return
        r.retour.push({ a: +i.color.a.toFixed(3), bord: i.border.width, etir: +i.etirementRecherche.toFixed(3), w: Math.round(i.width) })
    }
    Etat.saisie = "fir"; Etat.chercher(nom)
    plus(1500, function() {
        r.ouvert = { a: i.color.a, bord: i.border.width, recherche: f.recherche }
        i.colorChanged.connect(noter); i.widthChanged.connect(noter); i.heightChanged.connect(noter)
        i.border.widthChanged.connect(noter)
        Etat.fermer()
        noter()
    })
    plus(3200, function() {
        r.repos = { a: i.color.a, ligne: f.ligneAtlas, w: Math.round(i.width), h: Math.round(i.height), cible: Math.round(i.cibleLargeur) }
        console.log("RETOUR " + JSON.stringify(r))
    })
"""


def charger_rendu():
    spec = importlib.util.spec_from_file_location("rendu_ile_lanceur_retour", DEPOT / "outils/rendu-ile.py")
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class RetourDuLanceur(unittest.TestCase):
    """Kanagawa (réglages de l'utilisateur : ILE_ANIM=doux, 150 %) et Dracula, deux capsules différentes."""
    resultats = {}
    journaux = {}

    @classmethod
    def setUpClass(cls):
        for nom in ("kanagawa", "dracula"):
            m = charger_rendu()
            m.ACTIONS["fermee"] = SCENARIO
            m.ATTENTE = 3500
            with tempfile.TemporaryDirectory(prefix="nct-lanceur-retour-") as d:
                conf = Path(d) / "reglages.conf"
                conf.write_text("STYLE=%s\nILE_ANIM=doux\nILE_ANIM_VITESSE=150\nILE_RESUME_REVEIL=non\n" % nom)
                png, journal = m.rendre("fermee", d, str(conf), None)
            t = re.search(r"RETOUR (\{.*\})", journal)
            cls.journaux[nom] = journal
            cls.resultats[nom] = json.loads(t.group(1)) if png and t else None

    def lire(self, nom):
        r = self.resultats[nom]
        self.assertIsNotNone(r, self.journaux[nom][-2000:])
        for erreur in ("ReferenceError", "TypeError", "Binding loop"):
            self.assertNotIn(erreur, self.journaux[nom])
        self.assertTrue(r["ouvert"]["recherche"], "le lanceur ne s'est pas ouvert")
        self.assertTrue(r["retour"], "aucune image du retour notée")
        return r

    def test_fond_opaque_tant_que_le_lanceur_se_voit(self):
        for nom in self.resultats:
            with self.subTest(theme=nom):
                r = self.lire(nom)
                self.assertEqual(r["ouvert"]["a"], 1, "fond du lanceur ouvert pas opaque : %s" % r["ouvert"])
                visibles = [e for e in r["retour"] if e["etir"] > 0]
                self.assertTrue(visibles, "le contenu du lanceur ne s'est jamais vu pendant le retour : %s" % r["retour"])
                sans_fond = [e for e in visibles if e["a"] < 1 or e["bord"] < r["ouvert"]["bord"]]
                self.assertFalse(sans_fond, "l'île perd son fond ou son filet pendant que le lanceur s'efface : %s" % sans_fond[:4])

    def test_pilule_transparente_une_fois_revenue(self):
        for nom in self.resultats:
            with self.subTest(theme=nom):
                r = self.lire(nom)
                self.assertTrue(r["repos"]["ligne"], "la pilule n'est pas redevenue la ligne de l'atlas : %s" % r["repos"])
                self.assertEqual(r["repos"]["a"], 0, "fond de l'île resté sous la capsule au repos : %s" % r["repos"])
                self.assertEqual(r["repos"]["w"], r["repos"]["cible"], r["repos"])


if __name__ == "__main__":
    unittest.main()
