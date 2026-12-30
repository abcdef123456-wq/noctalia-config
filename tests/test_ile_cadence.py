"""L'île suit l'écran, et ne fait pas travailler le GPU pour rien (ILE-GPU, mesuré sur une Radeon 610M à 165 Hz).
- Animations : une position par image de l'écran, quelle que soit sa fréquence et même quand elle change en marche
  (horloge en temps réel de Qt, Ressort.qml à la place de SpringAnimation, limité à 62 positions par seconde).
- Chaque image de l'île coûte presque autant, quelle que soit la taille de ce qui bouge (une étincelle de 16 px qui
  tournait à 165 images/s : 19 % de l'iGPU pour Quickshell, plus la recomposition de Hyprland). Les mouvements sans fin
  de la pilule, toujours affichée, suivent donc Pas.qml (60 images/s au plus) : pas d'animation infinie, pas d'animation
  entre deux pas de l'onde sonore. Les fenêtres immobiles ne se redessinent pas pendant les animations des autres.
- La surface de l'île suit sa hauteur utile : pilule seule, une bande de 56 de haut ; ouverte, 700 ; plein écran
  seulement pour le Spotlight. Sa largeur reste celle de l'écran (tests/test_ile_spotlight_taille.py)."""
from tests import _isolation  # noqa: F401  (HOME, XDG_*, langue : avant tout le reste)
import json
from pathlib import Path
import re
import shutil
import tempfile
import unittest

from tests import _ile_hors_ecran as banc

QML = Path(__file__).resolve().parents[1] / "home/.config/quickshell/nc-ile"


class Horloge(unittest.TestCase):
    """Sans la première, Qt garde toute la session le pas de l'écran du démarrage ; elle a besoin des deux autres."""
    def test_temps_reel(self):
        entete = (QML / "shell.qml").read_text().split("\nimport ")[0]
        self.assertRegex(entete, r"(?m)^//@ pragma Env QSG_USE_SIMPLE_ANIMATION_DRIVER=1$")

    def test_battement_hors_des_minuteurs_qml(self):
        # Écran éteint pendant une animation : plus aucun Timer QML n'avance, sauf si une animation est relancée d'ailleurs
        etat = (QML / "Etat.qml").read_text()
        self.assertRegex(etat, r"SystemClock \{\s*precision: etat\.penduleActive \? SystemClock\.Seconds : SystemClock\.Minutes\s*"
                               r"onDateChanged: \{ battement\.restart\(\);")
        self.assertIn("PauseAnimation { id: battement; duration: 1 }", etat)

    def test_chaque_fenetre_a_sa_cadence(self):
        immobiles = {"Coins.qml", "Fond.qml", "RangeTerminal.qml", "ReserveIle.qml", "ReservePanneau.qml"}
        for f in sorted(QML.glob("*.qml")):
            texte = f.read_text()
            if f.name == "shell.qml" or not re.search(r"(?m)^\s*PanelWindow \{", texte):
                continue
            with self.subTest(f.name):
                self.assertIn("CadenceFenetre { seule: true" if f.name in immobiles else "CadenceFenetre {}", texte)

    def test_plus_de_ressort_de_qt(self):
        for f in sorted(QML.glob("*.qml")):
            # LanceurFondu.qml : le dernier, à convertir avec les lanceurs
            if f.name not in ("Ressort.qml", "LanceurFondu.qml"):
                self.assertNotIn("SpringAnimation", f.read_text(), f.name + " : 62 positions par seconde au plus ; passe par Ressort.qml")


def ressort_de_qt(cible, raideur, amorti, epsilon):
    """Les positions de SpringAnimation (qquickspringanimation.cpp), une toutes les 16 ms."""
    x = v = 0.0
    pas = [x]
    while len(pas) < 400:
        v += raideur * (cible - x) - amorti * v
        x += v * 0.016
        if abs(v) < epsilon and abs(cible - x) < epsilon:
            return pas + [cible]
        pas.append(x)
    raise AssertionError("ressort sans fin")


@unittest.skipUnless(shutil.which("qs"), "Quickshell absent")
class Mesures(unittest.TestCase):
    def jouer(self, noms, corps):
        with tempfile.TemporaryDirectory(prefix="nc-cadence-") as d:
            root = banc.preparer(d, noms, singletons=("Cadence",))
            (root / "shell.qml").write_text(banc.ENTETE + "ShellRoot {\n" + corps + "\n}\n")
            code, sortie = banc.lancer(root)
            self.assertEqual(code, 0, sortie[-2000:])
            for mot in ("ReferenceError", "TypeError", "is not a type", "Binding loop"):
                self.assertNotIn(mot, sortie)
            return json.loads(re.search(r"RES(.*?)FIN", sortie)[1])

    def test_ressort_meme_allure_que_qt(self):
        r = self.jouer(["Ressort"], """
            Ressort { id: r; raideur: 3.4; amorti: 0.36; epsilon: 0.05 }
            Timer { interval: 1; running: true; onTriggered: {
                const depart = r.valeur, l = []
                r.cible = 100
                const lance = r.running
                for (let i = 0; i < 4000 && r.running; i++) { r.avancer(4); l.push(r.valeur) }
                const fin = [r.running, r.valeur]
                r.cible = 50; r.avancer(1000)                // écran éteint : une image par seconde (Etat.qml), il finit tout de suite
                const eteint = [r.running, r.valeur]
                r.anime = false; r.cible = 7
                console.log("RES" + JSON.stringify({ depart: depart, lance: lance, l: l, fin: fin, eteint: eteint, dun_coup: [r.running, r.valeur] }) + "FIN"); Qt.exit(0)
            } }""")
        self.assertEqual([r["depart"], r["lance"], r["fin"], r["eteint"], r["dun_coup"]], [0, True, [False, 100], [False, 50], [False, 7]])
        qt = ressort_de_qt(100, 3.4, 0.36, 0.05)
        for i, x in enumerate(qt[1:-1]):                # images de 4 ms (240 Hz) : une sur quatre tombe sur un pas de Qt
            self.assertAlmostEqual(r["l"][4 * i + 3], x, places=6)
        # Entre deux pas, une position nouvelle à chaque image : quatre fois plus que Qt
        self.assertGreater(len(set(r["l"])), 3.9 * (len(qt) - 2))

    def test_plafonds(self):
        r = self.jouer(["Cadence"], """
            property int images: 0
            Connections { target: Cadence; function onImage() { images++ } }
            function attendre(ms) { const t = Date.now(); while (Date.now() - t < ms); }
            Component.onCompleted: {
                const d = {}
                for (const hz of [60, 75, 120, 144, 165, 240, 360]) d[hz] = [120, 60, 30].map(n => hz / Cadence.diviseurPour(hz, n))
                const sans = Cadence.plafond
                Reglages.valeurs = { ILE_ANIM_IMAGES: "60" }
                const avec = Cadence.plafond
                Cadence.battre()
                for (let i = 0; i < 90; i++) { attendre(6); Cadence.battre() }
                const pendant = [images, Cadence.bat]
                images = 0
                apres.triggered.connect(() => { console.log("RES" + JSON.stringify({ d: d, sans: sans, avec: avec, pas: Cadence.pas,
                    pendant: pendant, apres: [images, Cadence.bat] }) + "FIN"); Qt.exit(0) })
                apres.start()
            }
            Timer { id: apres; interval: 200 }""")
        self.assertEqual(r["d"], {"60": [60, 60, 30], "75": [75, 37.5, 25], "120": [120, 60, 30], "144": [72, 48, 28.8],
                                  "165": [82.5, 55, 27.5], "240": [120, 60, 30], "360": [120, 60, 30]})
        self.assertEqual([r["sans"], r["avec"], r["pas"]], [0, 60, 16])       # sans Hyprland : un écran à 60 Hz
        self.assertTrue(25 <= r["pendant"][0] <= 40 and r["pendant"][1], r["pendant"])       # 91 battements de 6 ms : un sur trois
        self.assertEqual(r["apres"], [1, False])            # la dernière position s'affiche, puis plus aucune attente


class Cadence(unittest.TestCase):
    def test_pas_a_60_images_au_plus(self):
        self.assertIn("interval: typeof Cadence !== \"undefined\" ? Cadence.pas : 16", (QML / "Pas.qml").read_text())
        self.assertIn("Math.min(plafond || 60, Reglages.sobre ? 30 : 60)", (QML / "Cadence.qml").read_text())

    def test_pilule_sans_animation_infinie(self):
        # La pilule et ce qu'elle affiche toujours (étincelle, logos des IA), la barre (pochette et titre qui défilent)
        for nom in ["Compact.qml", "Etincelle.qml", "Ile.qml"] + sorted(f.name for f in QML.glob("*Barre*.qml")):
            with self.subTest(nom):
                self.assertNotIn("Animation.Infinite", (QML / nom).read_text(),
                                 nom + " : un mouvement sans fin à 165 images/s ; passe par Pas.qml (60 images/s au plus)")

    def test_onde_sans_animation_entre_deux_pas(self):
        source = (QML / "Musique.qml").read_text()
        bloc = source[source.index("Etat.bandes[index]"):][:400]
        self.assertNotIn("Behavior on height", bloc, "Musique.qml : l'onde redessinerait l'île à 165 Hz")
        self.assertNotIn("Ressort {", bloc, "Musique.qml : l'onde redessinerait l'île à 165 Hz")
        # La pilule, sur une seule ligne, n'a plus d'onde : rien n'y bouge sans fin pendant une musique
        self.assertNotIn("Etat.bandes", (QML / "Compact.qml").read_text())
        etat = (QML / "Etat.qml").read_text()
        repli = etat[etat.index("property real dernierSon"):][:600]
        self.assertIn("interval: Cadence.pas;", repli, "onde de repli au rythme de Pas.qml")
        self.assertIn("running: etat.barresAffichees && !Reglages.sobre", etat, "cava seulement quand l'onde se voit")


class Surface(unittest.TestCase):
    def setUp(self):
        self.ile = (QML / "Ile.qml").read_text()

    def test_retour_apres_le_ressort(self):
        # La surface ne rapetisse qu'une fois l'île revenue à la pilule (900 ms au plus) : sinon elle serait coupée
        self.assertIn("Timer { id: retour; interval: 900 }", self.ile)
        # Repos des ressorts : taille voulue à 0,5 près, constatée après 120 ms sans mouvement (pas au premier passage)
        self.assertIn("interval: 120", self.ile)
        self.assertRegex(self.ile, r"Math\.abs\(ile\.width - ile\.cibleLargeur\) <= 0\.5 && Math\.abs\(ile\.height - ile\.cibleHauteur\) <= 0\.5")
        self.assertEqual(len(re.findall(r"on(Width|Height)Changed: fen\.revenue\(\)", self.ile)), 2)


class Batterie(unittest.TestCase):
    """Sur batterie, l'île réveille moins souvent le processeur : météo toutes les 30 min (10 sur secteur), dossier des
    téléchargements toutes les 30 s (6 sur secteur, 2 pendant un téléchargement). Sans FolderListModel : un paquet de
    plus sous Debian, et l'île entière ne se chargerait plus chez qui ne l'a pas (DEB-03)."""
    def test_releves(self):
        etat = (QML / "Etat.qml").read_text()
        self.assertIn("interval: (UPower.onBattery ? 30 : 10) * 60000", etat)
        self.assertIn("interval: etat.telechargements.length ? 2000 : (UPower.onBattery ? 30000 : 6000)", etat)
        for f in QML.glob("*.qml"):
            self.assertNotRegex(f.read_text(), r"import\s+Qt\.labs\.folderlistmodel", f.name)


if __name__ == "__main__":
    unittest.main()
