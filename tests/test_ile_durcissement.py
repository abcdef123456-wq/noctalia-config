"""Durcissement de l'île (lot D10) : tests statiques sur les .qml.
- Le mot de passe Wi-Fi n'entre pas dans la liste des commandes de Voulu (Etat.faire) et sa commande est oubliée.
- Le texte venu de l'extérieur (notifications, sessions d'agents) est affiché en texte brut.
- Les mouvements à 30 images/s s'arrêtent écran éteint ; les commandes qui peuvent ne jamais finir ont une garde."""
from pathlib import Path
import re
import unittest

QML = Path(__file__).resolve().parents[1] / "home/.config/quickshell/nc-ile"


def lire(nom):
    return (QML / nom).read_text()


class Bluetooth(unittest.TestCase):
    def test_adresse_par_argument_positionnel(self):
        src = lire("ControleBluetooth.qml")
        self.assertNotRegex(src, r'"[^"\n]*bluetoothctl[^"\n]*"\s*\+\s*(adresse|f\[)')
        self.assertIn('"sh", op, adresse]', src)


class TextePlat(unittest.TestCase):
    def test_corps_des_notifications(self):
        """Un seul décodage (Notifs.corps), pour la bannière, la carte des thèmes et la page Notifications."""
        src = lire("Notifs.qml")
        for entite in ("&lt;", "&gt;", "&quot;", "&#39;", "&amp;"):
            self.assertIn(entite, src)
        self.assertLess(src.index("/&lt;/g"), src.index("/&amp;/g"), "&amp; se décode en dernier")
        for nom in ("Banniere.qml", "ContenuIleContextuel.qml", "PageNotifs.qml"):
            self.assertIn("Notifs.corps(", lire(nom))

    def test_claude(self):
        src = lire("VueAgents.qml")
        for expr in (r"ligne\.s\.projet", r"detailCarte\.texteDetail", r"parent\.modelData\.texte"):
            self.assertRegex(src, r"Text\s*\{[^}]*\btext:\s*" + expr + r"[^}]*textFormat:\s*Text\.PlainText", expr)

    def test_jarvis_unit_en_chaine(self):
        self.assertNotIn("unit:carte.item.unit}", lire("JarvisResultat.qml"))


class Energie(unittest.TestCase):
    def test_pas_arretes_ecran_eteint(self):
        for nom, motif in (("Etincelle.qml", r"running: e\.bouge[^\n]*Etat\.ecranVu"),
                           ("Compact.qml", r"Pas \{ running: [^\n]*Etat\.ecranVu")):
            src = lire(nom)
            for ligne in re.findall(r"^\s*(?:Pas \{ )?running: [^\n]*(?:bouge|clignote)[^\n]*$", src, re.M):
                self.assertIn("Etat.ecranVu", ligne, nom + " : " + ligne.strip())

    def test_minuterie_systeme(self):
        self.assertRegex(lire("Etat.qml"), r"etat\.pageSys && etat\.ecranVu; onTriggered")


class Gardes(unittest.TestCase):
    def test_memo(self):
        src = lire("Memo.qml")
        self.assertRegex(src, r"id: lecture\s*\n\s*onExited: memo\.suivant\(\)")
        self.assertIn("running: memo.courant !== null", src)

    def test_jarvis_90_secondes(self):
        self.assertRegex(lire("JarvisEtat.qml"), r"id: garde; interval: 90000; running: j\.enCours")

    def test_diagnostic_15_secondes(self):
        src = lire("Diagnostic.qml")
        self.assertIn("interval: 15000; running: d.etape === \"verif\"", src)


if __name__ == "__main__":
    unittest.main()


class DicteeLimite(unittest.TestCase):
    def test_fin_de_dictee_par_marque_surveillee_sans_minuterie(self):
        """La limite de 10 min de nc-dictee écrit nc-dictee-auto.txt : l'île le suit par inotify, jamais par sondage."""
        src = lire("Assistant.qml")
        bloc = src[src.index("id: dicteeAuto"):src.index("id: dictee\n")]
        self.assertIn('"/nc-dictee-auto.txt"', bloc)
        self.assertIn("watchChanges: true", bloc)
        self.assertIn("page.ecouteVocale = false", bloc)
        self.assertIn("!page.ecouteVocale", bloc, "un vieux fichier au démarrage ne dit rien")
        self.assertNotIn("Timer", bloc)
        self.assertNotRegex(src, r'"nc-dictee",\s*"status"', "l'île n'interroge pas nc-dictee status")
