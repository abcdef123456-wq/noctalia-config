"""Ce que vérifient ensemble test_presentations_everforest.py et test_presentations_gruvbox.py : la taille de la recherche et de
la notification sur un écran de 1600 × 1000, et les six boutons d’une capture sur une seule rangée."""
import shutil
import unittest

from tests import test_presentations_themes as commun

LANCEUR = commun.OUTILS + """
    plus(500, function() { Etat.saisie = "fir"; Etat.chercher(nom) })
    var l = null
    plus(1500, function() {
        for (var x = chercher(f.cible, "nc-spotlight-champ"); x && !l; x = x.parent) if (x.resultats !== undefined && x.valider) l = x
        r.propre = !!(l && l.presentation)
        var cinq = []
        for (var n = 0; n < 5; n++) cinq.push({ titre: "Résultat " + n, sous: "Sous-titre", glyphe: "folder", f: function() {} })
        l.resultats = cinq
    })
    plus(2300, function() { r.cinq = etat().couche; l.sel = 4 })
    plus(2700, function() { r.sel = l.sel; l.resultats = [] })
    plus(3600, function() { r.rien = etat().couche; Etat.fermer() })
    plus(4100, function() { console.log("PRESENTATION " + JSON.stringify(r)) })
"""
NOTIFICATION = commun.OUTILS + """
    var agi = []
    function bouton(t) { return { identifier: t, text: t, invoke: function() { agi.push(t) } } }
    var notif = { id: "a", synthetique: true, appName: "Capture", summary: "Capture enregistrée", body: "Copiée dans le presse-papiers. Clic : l’ouvrir. Clic droit : fermer.", image: "",
                  appIcon: "", desktopEntry: "", urgency: 1, actions: [], resident: false, hasInlineReply: false, hints: {} }
    function banniere(item) { if (item.banniere !== undefined && item.hauteurVoulue !== undefined) return item; for (var n = 0; n < item.children.length; n++) { var x = banniere(item.children[n]); if (x) return x } return null }
    function boutons(item, l) { if (item.modelData && item.modelData.identifier) { var q = item.mapToItem(b, 0, 0); l.push([item.modelData.text, Math.round(q.x), Math.round(q.y), Math.round(q.x + item.width), item.height]) } for (var n = 0; n < item.children.length; n++) boutons(item.children[n], l); return l }
    function lignes(item) { if (item.lineCount !== undefined && String(item.text).startsWith("Copiée")) return item.lineCount; for (var n = 0; n < item.children.length; n++) { var x = lignes(item.children[n]); if (x) return x } return 0 }
    var b = null
    plus(500, function() { Notifs.montrer(notif) })
    plus(1300, function() { b = banniere(f.cible); r.simple = b ? [b.largeurVoulue, b.hauteurVoulue] : null
                            Notifs.montrer(Object.assign({}, notif, { id: "b", actions: ["Supprimer", "Dossier", "IA", "Cloud", "Habiller", "Épingler"].map(bouton) })) })
    plus(2300, function() { b = banniere(f.cible); r.capture = [b.largeurVoulue, b.hauteurVoulue]; r.lignes = lignes(b); r.boutons = boutons(b, []); b.banniere.agir(b.banniere.boutons[4]); r.agi = agi })
    plus(3000, function() { console.log("PRESENTATION " + JSON.stringify(r)) })
"""


class Presentation:
    STYLE = ""

    @unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
    def jouer(self, scenario):
        r, journal = commun.jouer(self.STYLE, scenario, {})
        self.assertIsNotNone(r, journal[-3000:])
        for erreur in ("ReferenceError", "TypeError", "Binding loop", "Cannot anchor", "Unable to assign"):
            self.assertNotIn(erreur, journal)
        return r

    def test_lanceur(self):
        r = self.jouer(LANCEUR)
        self.assertTrue(r["propre"])
        for etat in ("cinq", "rien"):
            self.assertLessEqual(r[etat][0], 680)
            self.assertLessEqual(r[etat][1], 400)
        self.assertEqual(r["sel"], 4)

    def test_notification(self):
        r = self.jouer(NOTIFICATION)
        for (largeur, hauteur), limite in ((r["simple"], 76), (r["capture"], 112)):
            self.assertLessEqual(largeur, 400)
            self.assertLessEqual(hauteur, limite)
        self.assertEqual(r["lignes"], 2, "le texte garde ses deux lignes")
        self.assertEqual([x[0] for x in r["boutons"]], ["Supprimer", "Dossier", "IA", "Cloud", "Habiller", "Épingler"])
        self.assertEqual(len({x[2] for x in r["boutons"]}), 1, "les six boutons tiennent sur une rangée")
        self.assertTrue(all(a[3] <= b[1] for a, b in zip(r["boutons"], r["boutons"][1:])), r["boutons"])
        self.assertLessEqual(r["boutons"][-1][3], 400)
        self.assertGreaterEqual(min(x[4] for x in r["boutons"]), 22)
        self.assertEqual(r["agi"], ["Habiller"])

    def svg(self, quand, langue="fr", message=""):
        """Le dessin du verrou à cette heure (UTC), par le vrai heure.luau."""
        v = commun.VerrouDuTheme()
        self.addCleanup(v.doCleanups)
        v.setUp()
        v.style(self.STYLE)
        v.places(self.STYLE)
        with open(v.heure(quand, langue, message)[1][1][2], encoding="utf-8") as f:
            return f.read()
