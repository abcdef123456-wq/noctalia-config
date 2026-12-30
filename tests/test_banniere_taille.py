"""Taille des notifications, hors écran : 400 px de large au plus, 76 px de haut sans bouton et 112 avec une rangée, pour les
quatre thèmes qui dessinent la leur et pour le dessin commun ; les six boutons d'une capture (« Cloud » compris) tiennent sur
une rangée, en français et en anglais, et des noms trop longs passent à la suivante sans déborder. La pilule d'un thème à
notification propre ne bouge pas à l'arrivée, et les décors du dessin commun n'y passent pas, même une image."""
from tests import _isolation  # noqa: F401  (HOME, XDG_*, langue : avant tout le reste)
import shutil
import unittest

from tests import test_presentations_themes as commun

SCENARIO = commun.OUTILS + """
    var pilule = []
    function parTexte(item, t) { if (item.text === t && item.visible) return item; for (var n = 0; n < item.children.length; n++) { var x = parTexte(item.children[n], t); if (x) return x } return null }
    function montrer(corps, boutons) {
        Notifs.montrer({ id: "essai" + corps + boutons.length, synthetique: true, appName: "Capture d'écran", summary: "Capture enregistrée", body: corps,
                         image: "", appIcon: "", desktopEntry: "", urgency: 1, resident: false, hasInlineReply: false, hints: {},
                         actions: boutons.map(t => ({ identifier: t, text: t, invoke: function() {} })) })
    }
    function mesurer(boutons) {
        var c = f.couche || i, places = boutons.map(t => { var x = parTexte(c, t); return x ? x.mapToItem(c, 0, 0, x.width, x.height) : null })
        return { taille: [c.width, c.height], rangees: new Set(places.map(p => p && Math.round(p.y))).size,
                 dedans: places.every(p => p && p.x >= 0 && p.x + p.width <= c.width && p.y + p.height <= c.height) }
    }
    var capture = ["Supprimer", "Dossier", "IA", "Cloud", "Habiller", "Épingler"], anglais = ["Delete", "Folder", "AI", "Cloud", "Dress up", "Pin"]
    var longs = ["Marquer comme lu", "Supprimer la conversation", "Répondre à tout le monde plus tard"]
    var deux = "Un message assez long pour prendre deux lignes entières sur la notification, et même un peu plus que cela, coupé à la fin."
    plus(400, function() { i.heightChanged.connect(function() { pilule.push(i.height) }); montrer("Copiée : Ctrl + V. Clic : annoter.", capture) })
    plus(1200, function() { r.capture = mesurer(capture); r.propre = !!f.couche; r.pilule = pilule; montrer(deux, []) })
    plus(2000, function() { r.deux = mesurer([]); montrer(deux, longs) })
    plus(2800, function() {
        r.longs = mesurer(longs); r.inter = Qt.fontFamilies().includes("Inter")
        montrer("Copied: Ctrl + V. Click to annotate.", anglais)
    })
    plus(3600, function() {
        r.anglais = mesurer(anglais)
        console.log("PRESENTATION " + JSON.stringify(r))
    })
"""

DECOR = commun.OUTILS + """
    var suivi = Qt.createQmlObject("import QtQuick; FrameAnimation { running: true }", racine)
    r.dessin = 0; r.decor = 0
    suivi.triggered.connect(function() {
        if (chercher(f.cible, "essai-presentation")) r.dessin++
        if (chercher(f.cible, "%s")) r.decor++
    })
    plus(400, function() {
        Notifs.montrer({ id: "essai", synthetique: true, appName: "Agenda", summary: "Réunion", body: "13:05", image: "", appIcon: "",
                         desktopEntry: "", urgency: 1, actions: [], resident: false, hasInlineReply: false, hints: {} })
    })
    plus(1300, function() { Notifs.banniere = null })
    plus(2200, function() { console.log("PRESENTATION " + JSON.stringify(r)) })
"""


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class Taille(unittest.TestCase):
    def test_petite_et_boutons_sur_une_rangee(self):
        casse = "import QtQuick\nItem { casse }\n"             # sans dessin à lui : le dessin commun
        for style, fichiers in (("cyberjaune", {}), ("papier", {}), ("sakura", {}), ("vaporwave", {}), ("tokyo", {"BanniereTokyo.qml": casse})):
            with self.subTest(style=style):
                r, journal = commun.jouer(style, SCENARIO, fichiers, commun.DEPOT / "home/.local/share/fonts/nc")
                self.assertIsNotNone(r, journal[-3000:])
                for erreur in ("ReferenceError", "TypeError", "Binding loop", "Cannot anchor", "Unable to assign"):
                    self.assertNotIn(erreur, journal)
                self.assertEqual(r["propre"], not fichiers)
                for cle in ("capture", "anglais", "deux", "longs"):
                    self.assertLessEqual(r[cle]["taille"][0], 400, cle)
                    self.assertTrue(r[cle]["dedans"], cle + " : un bouton déborde")
                self.assertLessEqual(r["deux"]["taille"][1], 76)
                self.assertGreater(r["longs"]["rangees"], 1)
                self.assertGreater(r["longs"]["taille"][1], r["capture"]["taille"][1], "la hauteur suit les rangées")
                if r["inter"] or style in ("cyberjaune", "papier"):       # sans Inter, une police de secours plus large
                    for cle in ("capture", "anglais"):
                        self.assertEqual(r[cle]["rangees"], 1, cle)
                        self.assertLessEqual(r[cle]["taille"][1], 112, cle)
                if not fichiers:
                    self.assertEqual(r["pilule"], [], "la pilule a bougé : le dessin commun y est passé un instant")

    def test_decor_commun_absent_du_dessin_propre(self):
        source = (commun.DEPOT / "home/.config/quickshell/nc-ile/Banniere.qml").read_text(encoding="utf-8")
        for style, nom, decor in (("ocean", "Ocean", "nc-ocean-banniere-maree"), ("matrice", "Matrice", "nc-matrice-banniere-trame"),
                                  ("everforest", "Everforest", "nc-foret-banniere-branche")):
            with self.subTest(style=style):
                self.assertIn(decor, source, "décor renommé : ce test ne verrait plus rien")
                r, journal = commun.jouer(style, DECOR % decor, {"Banniere" + nom + ".qml": commun.BANNIERE})
                self.assertIsNotNone(r, journal[-3000:])
                self.assertGreater(r["dessin"], 5, "la notification du thème ne s'est pas affichée")
                self.assertEqual(r["decor"], 0, "images où l'ancien décor était là")


if __name__ == "__main__":
    unittest.main()
