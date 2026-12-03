"""L'île ne travaille pas pour rien quand on ne la regarde pas :
- fermée et au repos, elle ne se redessine pas : la durée d'enregistrement vidéo, cachée, changeait chaque seconde et
  faisait rendre une image par seconde à l'île (plus la recomposition de Hyprland), toute la journée ;
- pendant le Spotlight, la page du centre n'est pas affichée : nc-ile-etat (≈ 120 ms de processeur par lecture) n'est
  plus relancé toutes les 2 s, une seule lecture à l'ouverture, et une dès que le Spotlight cède la place à la page.
Les essais tournent hors écran dans une copie de l'île (outils/rendu-ile.py), jamais à l'écran."""
from tests import _isolation  # noqa: F401  (HOME, XDG_*, langue : avant tout le reste)
import importlib.util
import json
from pathlib import Path
import re
import shutil
import tempfile
import unittest

DEPOT = Path(__file__).resolve().parents[1]


def charger_rendu():
    spec = importlib.util.spec_from_file_location("rendu_ile_repos", DEPOT / "outils/rendu-ile.py")
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


# Code lancé ms millisecondes après l'action du pilote
def plus_tard(ms, code):
    return ("Qt.createQmlObject('import QtQuick; Timer { interval: %d; running: true }', racine)"
            ".triggered.connect(function() { %s })" % (ms, code))


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class Repos(unittest.TestCase):
    def setUp(self):
        self.t = Path(tempfile.mkdtemp(prefix="nct-repos-"))
        self.addCleanup(shutil.rmtree, str(self.t), True)

    def rendre(self, m, etat, reglages=None):
        png, journal = m.rendre(etat, str(self.t), reglages, None)
        self.assertIsNotNone(png, journal[-1500:])
        return journal

    def test_ile_fermee_ne_se_redessine_pas(self):
        m = charger_rendu()
        env = m.environnement
        # Chaque image rendue est notée au journal, avec le temps écoulé depuis la précédente
        m.environnement = lambda *a, **k: dict(env(*a, **k), QSG_RENDER_TIMING="1",
                                               QT_LOGGING_RULES="qt.scenegraph.time.renderloop=true")
        m.ACTIONS["fermee"] = plus_tard(2000, 'console.log("MESURE")')
        m.ATTENTE = 6000
        j = self.rendre(m, "fermee")
        self.assertIn("MESURE", j, j[-1500:])
        bloc = j[j.index("MESURE"):j.index("CADRE")]
        # Une animation ponctuelle rend ses images à 16 ms d'écart ; un redessin régulier, isolé, en rend une par seconde.
        # La première image du bloc compte depuis avant la mesure : au plus une image isolée en 4 s.
        isolees = [int(d) for d in re.findall(r"frameDelta=(\d+)", bloc) if int(d) > 300]
        self.assertLessEqual(len(isolees), 1, "l'île fermée se redessine toute seule : %s" % isolees)

    def test_spotlight_sans_releve_du_centre(self):
        m = charger_rendu()
        # La refonte coupe l'ancienne page Centre par défaut. On l'active pour vérifier ses relevés.
        reglages = self.t / "reglages.conf"
        reglages.write_text("ILE_PAGE_CENTRE=oui\n")
        # Le faux nc-ile-etat note ses appels. On lit le journal avant de quitter le Spotlight, puis après.
        m.FAUX["nc-ile-etat"] = m.FAUX["nc-ile-etat"].replace("#!/bin/sh\n", '#!/bin/sh\necho "$1" >> "$HOME/appels"\n', 1)
        mesurer = ('var f = Qt.createQmlObject("import Quickshell.Io; FileView { blockLoading: true }", racine);'
                   ' f.path = Quickshell.env("HOME") + "/appels"; console.log("%s " + JSON.stringify(f.text()));')
        m.ACTIONS["recherche"] = ('Etat.vueNom = "centre"; ' + m.ACTIONS["recherche"] + "; "
                                 + plus_tard(4500, mesurer % "AVANT" + ' Etat.aller("centre")') + "; "
                                 + plus_tard(5800, mesurer % "APRES"))
        m.ATTENTE = 6000
        j = self.rendre(m, "recherche", reglages)

        def appels(marque):
            trouve = re.search(rf'{marque} (".*?")\n', j)
            if trouve is None:
                self.fail(j[-1500:])
            return json.loads(trouve.group(1)).split()

        # 4,5 s de Spotlight : une lecture à l'ouverture, pas une toutes les 2 s
        avant = appels("AVANT")
        self.assertEqual(avant.count("sans-media"), 1, avant)
        # De retour sur le centre : une nouvelle lecture, sans attendre le relevé suivant
        apres = appels("APRES")
        self.assertEqual(apres.count("sans-media"), 2, apres)

    def test_page_systeme_refermee_sans_releve(self):
        # Une commande lancée depuis la page Système (interrupteur), puis l'île refermée : la relecture qui suit la
        # commande (tout de suite, puis 1,5 s après) ne relance pas « nc-ile-etat systeme » pour une page cachée
        m = charger_rendu()
        m.FAUX["nc-ile-etat"] = m.FAUX["nc-ile-etat"].replace("#!/bin/sh\n", '#!/bin/sh\necho "$1" >> "$HOME/appels"\n', 1)
        mesurer = ('var f = Qt.createQmlObject("import Quickshell.Io; FileView { blockLoading: true }", racine);'
                   ' f.path = Quickshell.env("HOME") + "/appels"; console.log("%s " + JSON.stringify(f.text()));')
        m.ACTIONS["page"] = (m.ACTIONS["page"] + "; "
                             + plus_tard(1000, mesurer % "OUVERTE" + ' Etat.faire(["true"], "protection"); Etat.fermer();'
                                         ' Etat.lirePage()') + "; "
                             + plus_tard(3500, mesurer % "FERMEE"))
        m.ATTENTE = 4000
        j = self.rendre(m, "page")

        def appels(marque):
            trouve = re.search(rf'{marque} (".*?")\n', j)
            if trouve is None:
                self.fail(j[-1500:])
            return json.loads(trouve.group(1)).split()

        ouverte = appels("OUVERTE")
        self.assertGreaterEqual(ouverte.count("systeme"), 1, ouverte)     # la page ouverte est bien relevée
        fermee = appels("FERMEE")
        self.assertEqual(fermee.count("systeme"), ouverte.count("systeme"), fermee)

    def demande_en_file(self, geste):
        """Page Système ouverte, relevé « systeme » lent (1,5 s) en cours ; 300 ms après : une seconde demande (mise en
        file par LectureFile), puis geste (fermer l'île, changer de page). Rend les appels notés 2,5 s après, et le
        journal de l'île."""
        m = charger_rendu()
        m.FAUX["nc-ile-etat"] = m.FAUX["nc-ile-etat"].replace(
            "#!/bin/sh\n", '#!/bin/sh\necho "$1" >> "$HOME/appels"\n[ "$1" = systeme ] && sleep 1.5\n', 1)
        mesurer = ('var f = Qt.createQmlObject("import Quickshell.Io; FileView { blockLoading: true }", racine);'
                   ' f.path = Quickshell.env("HOME") + "/appels"; console.log("APPELS " + JSON.stringify(f.text()));')
        notifications = ('var v = Object.assign({}, Reglages.valeurs); v.ILE_PAGE_NOTIFICATIONS = "oui";'
                         ' Reglages.valeurs = v; ')
        m.ACTIONS["page"] = (notifications + m.ACTIONS["page"] + "; "
                             + plus_tard(300, 'Etat.lirePage(); ' + geste + '; console.log("VUE " + Etat.vueActive'
                                              ' + " " + Etat.pageSys)') + "; "
                             + plus_tard(2800, mesurer))
        m.ATTENTE = 3200
        j = self.rendre(m, "page")
        trouve = re.search(r'APPELS (".*?")\n', j)
        if trouve is None:
            self.fail(j[-1500:])
        return json.loads(trouve.group(1)).split(), j

    def test_releve_en_file_oublie_quand_l_ile_se_ferme(self):
        # La demande en file ne relance pas « systeme » à la fin du relevé en cours : l'île est fermée
        appels, j = self.demande_en_file("Etat.fermer()")
        self.assertIn("VUE systeme false", j)
        self.assertEqual(appels.count("systeme"), 1, appels)

    def test_releve_en_file_oublie_sur_une_page_sans_releve(self):
        # Passage sur Notifications (aucun relevé de page) : pas de « systeme » de plus non plus
        appels, j = self.demande_en_file('Etat.aller("notifications")')
        self.assertIn("VUE notifications false", j)
        self.assertEqual(appels.count("systeme"), 1, appels)


if __name__ == "__main__":
    unittest.main()
