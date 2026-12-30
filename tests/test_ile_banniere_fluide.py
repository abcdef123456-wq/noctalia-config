"""Bannière d'une notification (Ile.qml), image par image, hors écran dans une copie de l'île (outils/rendu-ile.py) :
- à l'arrivée, le contenu apparaît avec la forme : lisible (opacité >= 0,9) au plus tard quand l'île a fait 90 % de sa
  croissance, et jamais plus de 80 ms de forme vide (avant : rien jusqu'à 70 % de la hauteur, puis un fondu de 180 ms,
  soit près de 200 ms de bandeau vide avec ILE_ANIM=doux) ;
- la taille ne recule jamais et le rayon ne saute pas (Kanagawa : 14 -> 7 px d'un coup à l'arrivée, 7 -> 14 au départ) ;
- l'heure de la pilule s'efface en 90 ms à l'arrivée, pas en 220 (durée lue avant la mise à jour de fen.banniere) ;
- au départ, le contenu reste et s'efface avec la forme : il disparaissait d'un coup, puis était recréé, invisible ;
- sans animation (EFFETS=aucun), bannière et contenu sont là d'un coup, et partent d'un coup ;
- une page, le Spotlight ou une capsule (Notifications) ouverts pendant une bannière : la bannière n'est plus dessinée
  par-dessus, et la capsule est à pleine opacité ;
- une notification remplacée par une plus petite (94 -> 56 px) ou plus grande (56 -> 94 px) : le contenu ne
  disparaît pas, ni ne change brusquement d'échelle, le rayon ne saute pas ;
- pendant les 400 ms où la bannière partie reste dessinée, ni clic ni survol ne lui parviennent.
Il s'agit du dessin commun : celui des thèmes personnels, et le secours des thèmes livrés, qui ont chacun le leur.
Chaque image rendue est relevée (frameSwapped) ; aucune vraie session ni vraie notification n'est touchée.
Réglages de l'essai : ILE_ANIM=doux, ILE_ANIM_VITESSE=150, ILE_BANNIERE_DUREE=4."""
from tests import _isolation  # noqa: F401  (HOME, XDG_*, langue : avant tout le reste)
import importlib.util
import json
from pathlib import Path
import re
import shutil
import tempfile
import unittest

DEPOT = Path(__file__).resolve().parents[1]

# Pilote : une notification arrive (Notifs.montrer), puis s'en va ; chaque image rendue est relevée :
# [ms, largeur, hauteur, rayon, opacité du contenu (-1 : pas de bannière), n° de l'objet bannière, opacité de l'heure,
#  opacité de la capsule du thème (-1 : pas de capsule)]
SCENARIO = """
    var f = vs.instances[0], i = f.ilot, r = {}, cur = null, t0 = 0, vus = [], capsule = null
    function plus(ms, fn) { Qt.createQmlObject('import QtQuick; Timer { interval: ' + ms + '; running: true }', racine).triggered.connect(fn) }
    function chercher(item, ok) { if (ok(item)) return item; for (var n = 0; n < item.children.length; n++) { var x = chercher(item.children[n], ok); if (x) return x } return null }
    var compact = chercher(i, x => x.surLecture !== undefined)
    function releve() {
        if (!cur) return
        var b = chercher(i, x => x.objectName === "nc-ile-banniere")
        if (b && vus.indexOf(b) < 0) vus.push(b)
        cur.push([Date.now() - t0, i.width, i.height, i.radius, b ? b.opacity : -1, vus.indexOf(b),
                  compact.visible ? compact.opacity : 0, capsule && capsule.item ? capsule.opacity : -1])
    }
    var fenetre = Qt.createQmlObject('import QtQuick; import QtQuick.Window; Item { property var w: Window.window }', i)
    function phase(cle, action) {
        r[cle] = []; cur = null; t0 = Date.now()
        releve()
        cur = r[cle]
        releve()
        action()
        releve()
        plus(900, function() { cur = null })
    }
    var notif = { id: "essai", synthetique: true, appName: "Messagerie", summary: "Camille", body: "On se retrouve à 18 h ?",
                  image: "", appIcon: "", desktopEntry: "", urgency: 1, actions: [], resident: false, hasInlineReply: false, hints: {} }
    plus(200, function() { PetalePanneaux.enPanne = Couleurs.themeActif })      // dessin commun, pas celui du thème
    plus(300, function() {
        fenetre.w.frameSwapped.connect(releve)
        capsule = i.children.find(x => x.sourceComponent !== undefined && x.active && x.item && x.item.hauteurRepos !== undefined) || null
    })
    plus(600, function() { phase("arrivee", function() { Notifs.montrer(notif) }) })
    plus(1800, function() { phase("depart", function() { Notifs.banniere = null }) })
    // la deuxième notification compte aussi : la durée du fondu de l'heure ne se trompait qu'à partir d'elle
    plus(3000, function() { phase("arrivee2", function() { Notifs.montrer(Object.assign({}, notif, { id: "essai2" })) }) })
    plus(4200, function() { console.log("BANNIERE " + JSON.stringify(r)) })
"""


def charger_rendu():
    spec = importlib.util.spec_from_file_location("rendu_ile_banniere", DEPOT / "outils/rendu-ile.py")
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


REGLAGES = "ILE_ANIM=doux\nILE_ANIM_VITESSE=150\nILE_BANNIERE_DUREE=4\n"
# Thème à pilule dessinée (Kanagawa), thème par défaut, et sans animation
CAS = {"kanagawa": "STYLE=kanagawa\n" + REGLAGES, "noctalia": "STYLE=noctalia\n" + REGLAGES,
       "sobre": "STYLE=kanagawa\nEFFETS=aucun\n" + REGLAGES}
ANIMES = ("kanagawa", "noctalia")
ARRIVEES = [(cas, cle) for cas in ANIMES for cle in ("arrivee", "arrivee2")]


def progression(s, debut, fin, k):
    return (s[k] - debut[k]) / (fin[k] - debut[k]) if abs(fin[k] - debut[k]) > 0.5 else 1


# Rayon : px au plus entre deux images. Au plus vite il fait 2,2 px dans une image de 60 Hz (moitié de la hauteur, animée en
# temps réel) ; le saut d'avant en faisait 7
SAUT = 3


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class BanniereFluide(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        m = charger_rendu()
        m.ACTIONS["fermee"] = SCENARIO
        m.ATTENTE = 4500
        cls.r, cls.journal = {}, {}
        for cas, texte in CAS.items():
            with tempfile.TemporaryDirectory(prefix="nct-banniere-") as d:
                conf = Path(d) / "reglages.conf"
                conf.write_text(texte)
                png, journal = m.rendre("fermee", d, str(conf), None)
            cls.journal[cas] = journal
            t = re.search(r"BANNIERE (\{.*\})", journal)
            cls.r[cas] = json.loads(t.group(1)) if png and t else None

    def setUp(self):
        for cas in CAS:
            self.assertIsNotNone(self.r[cas], f"{cas} : " + self.journal[cas][-2000:])
            for erreur in ("ReferenceError", "TypeError", "Binding loop"):
                self.assertNotIn(erreur, self.journal[cas], cas)

    def test_contenu_lisible_avec_la_forme(self):
        for cas, cle in ARRIVEES:
            with self.subTest(cas=cas, cle=cle):
                s = self.r[cas][cle]
                debut, fin = s[0], s[-1]
                self.assertGreater(fin[2] - debut[2], 30, "l'île ne s'est pas étirée en bannière")
                bouge = next(x[0] for x in s if abs(x[2] - debut[2]) > 0.5)
                forme90 = next(x[0] for x in s if min(progression(x, debut, fin, 1), progression(x, debut, fin, 2)) >= 0.9)
                visible = next((x[0] for x in s if x[4] > 0.01), None)
                lisible = next((x[0] for x in s if x[4] >= 0.9), None)
                self.assertIsNotNone(lisible, "contenu jamais lisible")
                self.assertLessEqual(lisible, forme90, "contenu lisible après que la forme a fait 90 % de son chemin")
                self.assertLessEqual(visible - bouge, 80, "plus de 80 ms de bandeau vide")

    def test_taille_sans_recul_ni_saut_de_rayon(self):
        for cas in ANIMES:
            for cle in ("arrivee", "depart", "arrivee2"):
                with self.subTest(cas=cas, cle=cle):
                    s = self.r[cas][cle]
                    sens = -1 if cle == "depart" else 1
                    # tolérance de 1 px : au départ, le ressort de l'arrivée finit encore sa course (399,2 -> 400)
                    for a, b in zip(s, s[1:]):
                        self.assertGreaterEqual(sens * (b[1] - a[1]), -1, f"la largeur recule à {b[0]} ms")
                        self.assertGreaterEqual(sens * (b[2] - a[2]), -1, f"la hauteur recule à {b[0]} ms")
                        self.assertLessEqual(abs(b[3] - a[3]), SAUT, f"le rayon saute de {a[3]:.1f} à {b[3]:.1f} px à {b[0]} ms")

    def test_heure_de_la_pilule_partie_vite(self):
        for cas, cle in ARRIVEES:
            with self.subTest(cas=cas, cle=cle):
                s = self.r[cas][cle]
                reste = [x[0] for x in s if x[6] > 0.01]
                # 90 ms en OutCubic : sous 0,01 vers 70 ms ; 220 ms : vers 170 ms
                self.assertLess(max(reste, default=0), 110, "l'heure de la pilule reste par-dessus la bannière")

    def test_depart_avec_la_forme(self):
        for cas in ANIMES:
            with self.subTest(cas=cas):
                s = self.r[cas]["depart"]
                avant = s[0]
                self.assertGreater(avant[4], 0.99, "bannière pas affichée avant le départ")
                apres = [x for x in s[2:] if x[4] >= 0]
                self.assertEqual({x[5] for x in apres}, {avant[5]}, "la bannière est recréée au départ")
                self.assertGreater(apres[0][4], 0.9, "le contenu disparaît d'un coup au départ")
                fin = s[-1]
                parti = next(x for x in s if x[4] <= 0.01)
                self.assertLess((parti[2] - fin[2]) / (avant[2] - fin[2]), 0.5, "contenu encore là sur une pilule presque revenue")
                self.assertGreater(parti[0], 30, "contenu parti avant que la forme ait bougé")

    def test_sans_animation_d_un_coup(self):
        arrivee, depart = self.r["sobre"]["arrivee"], self.r["sobre"]["depart"]
        apres = arrivee[2:]
        self.assertTrue(apres and all(x[4] >= 0.999 for x in apres), "bannière sans animation pas lisible tout de suite")
        self.assertTrue(all(abs(x[2] - apres[-1][2]) < 0.5 for x in apres), "taille animée sans animation")
        self.assertTrue(all(x[4] <= 0.01 for x in depart[2:]), "contenu encore visible au départ sans animation")


# Enchaînements pendant une bannière (thèmes à capsule : Kanagawa, Noctalia). Par image : [ms, largeur, hauteur, rayon,
# opacité de la bannière (0 si cachée, -1 si absente), son échelle, opacité de la capsule, capsule ouverte (0/1)]
SUITES = """
    var f = vs.instances[0], i = f.ilot, r = { lus: [], survol: [] }, cur = null, t0 = 0, pas = 0
    function plus(ms, fn) { Qt.createQmlObject('import QtQuick; Timer { interval: ' + ms + '; running: true }', racine).triggered.connect(fn) }
    function chercher(item, ok) { if (ok(item)) return item; for (var n = 0; n < item.children.length; n++) { var x = chercher(item.children[n], ok); if (x) return x } return null }
    // Loader de la capsule du thème : le seul chargé au repos dont l'objet a une hauteur de repos
    var capsule = null
    function trouverCapsule() { capsule = capsule || i.children.find(x => x.sourceComponent !== undefined && x.active && x.item && x.item.hauteurRepos !== undefined) || null }
    var souris = Qt.createQmlObject('import QtQuick; import QtTest; TestCase { when: false }', racine)
    function releve() {
        if (!cur) return
        var b = chercher(i, x => x.objectName === "nc-ile-banniere")
        cur.push([Date.now() - t0, i.width, i.height, i.radius, b ? (b.visible ? b.opacity : 0) : -1, b ? b.scale : -1,
                  capsule ? capsule.opacity : -1, f.capsuleOuverte ? 1 : 0])
    }
    var fenetre = Qt.createQmlObject('import QtQuick; import QtQuick.Window; Item { property var w: Window.window }', i)
    function phase(cle, action) {
        r[cle] = []; cur = r[cle]; t0 = Date.now()
        releve()                                  // juste avant : un saut au tout premier tour se voit aussi
        action()
        releve()
        plus(800, function() { cur = null })
    }
    function notif(id, corps, bouton) {
        return { id: id, synthetique: true, appName: "Messagerie", summary: "Camille", body: corps, image: "", appIcon: "",
                 desktopEntry: "", urgency: 1, resident: false, hasInlineReply: false, hints: {},
                 actions: bouton ? [{ identifier: "suppr", text: "Supprimer", invoke: function() {} }] : [] }
    }
    // Une étape toutes les 900 ms : chaque ouverture part d'une bannière posée
    var etapes = [
        function() { Notifs.montrer(notif("a", "On se retrouve à 18 h ?")) },
        function() { phase("page", function() { Etat.basculer(nom, true); Etat.aller("presse") }) },
        function() { Etat.fermer() },
        function() { Notifs.montrer(notif("b", "On se retrouve à 18 h ?")) },
        function() { phase("spotlight", function() { Etat.chercher(nom) }) },
        function() { Etat.fermer() },
        function() { Notifs.montrer(notif("c", "On se retrouve à 18 h ?")) },
        function() { phase("capsule", function() { Etat.basculer(nom, true); Etat.aller("notifications") }) },
        function() { Etat.fermer() },
        function() {
            Notifs.montrer(notif("d", "Le fichier est prêt.", true))
            plus(600, function() { var t = chercher(i, x => x.text === "Supprimer"); souris.mouseMove(t, 5, 5) })
            plus(700, function() { r.bouton = Notifs.survol; souris.mouseMove(i, 5, 500) })
        },
        function() { phase("94-56", function() { Notifs.montrer(notif("e", "")) }) },
        function() { phase("56-94", function() { Notifs.montrer(notif("f", "Le fichier est prêt.", true)) }) },
        // Départ : survol puis clic au milieu de la bannière qui s'efface
        function() {
            phase("garde", function() { Notifs.banniere = null })
            plus(25, function() { souris.mouseMove(i, i.width / 2, i.height / 2) })
            plus(40, function() { r.survol.push(Notifs.survol); souris.mouseClick(i, i.width / 2, i.height / 2) })
            plus(500, function() { r.survol.push(Notifs.survol); r.lus = Object.keys(Notifs.lus) })
        }
    ]
    plus(200, function() { PetalePanneaux.enPanne = Couleurs.themeActif })      // dessin commun, pas celui du thème
    plus(300, function() { fenetre.w.frameSwapped.connect(releve); trouverCapsule() })
    var minuteur = Qt.createQmlObject('import QtQuick; Timer { interval: 900; repeat: true; running: true }', racine)
    minuteur.triggered.connect(function() {
        trouverCapsule()
        if (pas < etapes.length) etapes[pas++]()
        else { minuteur.stop(); console.log("SUITES " + JSON.stringify(r)) }
    })
"""
THEMES_CAPSULE = ("kanagawa", "noctalia")


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class PendantUneBanniere(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        m = charger_rendu()
        m.ACTIONS["fermee"] = SUITES
        m.ATTENTE = 13500
        m.LIMITE = 60
        cls.r, cls.journal = {}, {}
        for theme in THEMES_CAPSULE:
            with tempfile.TemporaryDirectory(prefix="nct-banniere-") as d:
                conf = Path(d) / "reglages.conf"
                conf.write_text(f"STYLE={theme}\nILE_PAGE_PRESSE=oui\n" + REGLAGES)
                png, journal = m.rendre("fermee", d, str(conf), None)
            cls.journal[theme] = journal
            t = re.search(r"SUITES (\{.*\})", journal)
            cls.r[theme] = json.loads(t.group(1)) if png and t else None

    def setUp(self):
        for theme in THEMES_CAPSULE:
            self.assertIsNotNone(self.r[theme], f"{theme} : " + self.journal[theme][-2000:])
            for erreur in ("ReferenceError", "TypeError", "Binding loop"):
                self.assertNotIn(erreur, self.journal[theme], theme)

    def test_rien_par_dessus_une_page_ou_le_spotlight(self):
        for theme in THEMES_CAPSULE:
            for cle in ("page", "spotlight", "capsule"):
                with self.subTest(theme=theme, cle=cle):
                    s = self.r[theme][cle][1:]
                    self.assertGreater(len(s), 10, "trop peu d'images relevées")
                    vues = [round(x[0]) for x in s if x[4] > 0.01]
                    self.assertEqual(vues, [], "bannière encore dessinée pendant l'ouverture (ms)")

    def test_souris_sur_un_bouton_retient_la_notification(self):
        """Kanagawa suit le survol de ses boutons : la bannière ne voyait plus la souris et repartait sans l'attendre."""
        for theme in THEMES_CAPSULE:
            self.assertTrue(self.r[theme]["bouton"], theme)

    def test_capsule_ouverte_a_pleine_opacite(self):
        for theme in THEMES_CAPSULE:
            with self.subTest(theme=theme):
                ouverte = [x for x in self.r[theme]["capsule"] if x[7]]
                self.assertTrue(ouverte, "la capsule Notifications ne s'est pas ouverte")
                self.assertTrue(all(x[6] >= 0 for x in ouverte), "capsule du thème introuvable")
                self.assertEqual([round(x[0]) for x in ouverte if x[6] < 0.999], [], "capsule assombrie (ms)")

    def test_notification_remplacee(self):
        for theme in THEMES_CAPSULE:
            for cle, plancher in (("94-56", 0.99), ("56-94", 0.5)):
                with self.subTest(theme=theme, cle=cle):
                    s = self.r[theme][cle]
                    self.assertGreater(abs(s[-1][2] - s[0][2]), 30, "la taille de la bannière n'a pas changé")
                    self.assertGreaterEqual(min(x[4] for x in s), plancher, "le contenu s'efface pendant le changement")
                    self.assertGreater(s[-1][4], 0.99, "contenu absent à la fin")
                    for a, b in zip(s, s[1:]):
                        self.assertLessEqual(abs(b[3] - a[3]), SAUT, f"le rayon saute de {a[3]:.1f} à {b[3]:.1f} px à {b[0]} ms")
                        self.assertLessEqual(abs(b[5] - a[5]), 0.1, f"l'échelle du contenu saute à {b[0]} ms")

    def test_ni_clic_ni_survol_pendant_la_garde(self):
        for theme in THEMES_CAPSULE:
            with self.subTest(theme=theme):
                r = self.r[theme]
                self.assertTrue(any(x[4] > 0.5 for x in r["garde"][:4]), "bannière déjà effacée au moment du clic : rien d'éprouvé")
                # (survol après le passage de la souris, survol 0,5 s plus tard, notification ouverte par le clic)
                self.assertEqual((*r["survol"], "f" in r["lus"]), (False, False, False),
                                 "survol retenu ou clic reçu par la bannière partie")


if __name__ == "__main__":
    unittest.main()
