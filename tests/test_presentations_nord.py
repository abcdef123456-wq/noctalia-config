"""Nord. La chaîne de sommets : cinq résultats à la fois, ← → en plus de ↑ ↓. La plaque de banquise : les six boutons d'une capture
sur une rangée, dans 400 × 112. Le soleil de minuit : un disque plein par heure passée ; l'échec du mot de passe se lit sur l'eau."""
import re
import shutil
import unittest

from tests import test_presentations_dracula as D
from tests import test_presentations_themes as P

# Le même essai que pour Dracula, avec les flèches de côté : du texte à parcourir, c'est le curseur qui bouge
LANCEUR = D.LANCEUR.replace("r.haut_bas =", """r.droite = [touche(Qt.Key_Right), touche(Qt.Key_Right)]
        r.gauche = [touche(Qt.Key_Left), touche(Qt.Key_Right)]
        r.haut_bas =""")


def clarte(c):
    v = [int(c[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return sum(p * (x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4) for p, x in zip((.2126, .7152, .0722), v)) + .05


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class IleNord(unittest.TestCase):
    jouer = P.Presentations.jouer

    def test_chaine_au_clavier(self):
        r = self.jouer("nord", LANCEUR, {})
        self.assertTrue(r["propre"])
        self.assertLessEqual(r["taille"][0], 680)
        self.assertLessEqual(r["taille"][1], 400)
        self.assertEqual(r["droite"], [[1, 3], [2, 3]])
        self.assertEqual(r["gauche"], [[2, 2], [2, 3]])
        self.assertEqual(r["haut_bas"], [[3, 3], [2, 3]])
        self.assertEqual(r["zones"], 5)

    def test_notification_de_capture(self):
        D.capture_sur_une_rangee(self, "nord")


@unittest.skipUnless(P.LUA, "lua absent")
class VerrouNord(unittest.TestCase):
    def test_disques_des_heures(self):
        """Vingt-cinq disques, de minuit à minuit, sans celui que le soleil cache."""
        for heure, minute, passes in ((0, 0, 0), (12, 53, 12), (23, 59, 24)):
            disques = re.findall(r'<circle [^>]*r="(?:8|8\.5|10\.5)" fill="(#\w{6})"', D.verrou(self, "nord", heure=heure, minute=minute))
            pleins = [c for c in disques if c == disques[0]] if passes else []
            self.assertEqual((len(disques), len(pleins)), (24 if minute in (0, 59) else 23, passes), heure)

    def test_message(self):
        def lignes(message):
            return re.findall(r'y="622" font-size="(\d+)"[^>]*>([^<]*)<', D.verrou(self, "nord", message))
        self.assertEqual(lignes(""), [])
        self.assertEqual(lignes("Si trouvé : 06 12 34 56 78"), [("19", "Si trouvé : 06 12 34 56 78")])
        self.assertEqual(lignes("&amp;" * 200), [("16", "&amp;" * 123 + "…")])

    def test_echec_lisible(self):
        """Le rouge de Nord n'a que 3:1 sur son papier : la mer, derrière le message, est plus sombre."""
        eau = re.search(r'offset="\.26" stop-color="(#\w{6})"', D.verrou(self, "nord"))[1]
        self.assertGreaterEqual(clarte("#bf616a") / clarte(eau), 4.5)

    def test_police_choisie(self):
        for horloge in ("grande", "petite"):
            familles = re.findall(r'font-family="([^"]*)"', D.verrou(self, "nord", police="0xProto", horloge=horloge))
            self.assertEqual(len(familles), 2)
            for f in familles:
                self.assertTrue(f.startswith("'0xProto', NC Fjord"), f)


if __name__ == "__main__":
    unittest.main()
