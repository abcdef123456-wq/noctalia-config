"""Présentations du thème Cyberjaune, hors écran :
- notification « Plaque codée » : le nombre encadré est celui des notifications non lues de l'appli (rien pour une seule),
  les boutons agissent, la plaque grandit avec son contenu."""
from tests import _isolation  # noqa: F401  (HOME, XDG_*, langue : avant tout le reste)
import shutil
import unittest

from tests import test_presentations_themes as commun

SCENARIO = commun.OUTILS + """
    var agi = [], h = {}
    function bouton(t) { return { identifier: t, text: t, invoke: function() { agi.push(t) } } }
    function notif(id, appli, corps, boutons) {
        h[id] = Date.now()
        return { id: id, synthetique: true, appName: appli, summary: "Camille", body: corps, image: "", appIcon: "", desktopEntry: "",
                 urgency: 1, actions: boutons, resident: false, hasInlineReply: false, hints: {} }
    }
    function lire() {
        var p = chercher(f.cible, "nc-cyberjaune-banniere"), c = p && chercher(p, "nc-cyberjaune-nombre")
        return p ? { nombre: c.parent.visible ? c.text : "", hauteur: p.hauteurVoulue } : null
    }
    var longue = notif("a1", "Messagerie", "Un message assez long pour prendre deux lignes entières sur la plaque de cette notification", ["Répondre", "Plus tard"].map(bouton))
    var liste = [longue, notif("a2", "Messagerie", "", []), notif("a3", "Messagerie", "", []), notif("b1", "Agenda", "13:05", [])]
    plus(500, function() { Notifs.heures = h; Notifs.lus = { a3: true }; Notifs.revenues = liste; Notifs.montrer(liste[3]) })
    plus(1300, function() { r.seule = lire(); Notifs.montrer(longue) })
    plus(1700, function() {
        r.deux = lire()
        var p = chercher(f.cible, "nc-cyberjaune-banniere")
        p.banniere.agir(p.banniere.boutons[1])
        r.agi = agi; r.depart = lire()                               // lue par le clic : le nombre ne change pas pendant qu'elle s'en va
    })
    plus(2600, function() { r.partie = lire(); console.log("PRESENTATION " + JSON.stringify(r)) })
"""


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class PlaqueCodee(unittest.TestCase):
    def test_nombre_boutons_et_taille(self):
        r, journal = commun.jouer("cyberjaune", SCENARIO, {})
        self.assertIsNotNone(r, journal[-3000:])
        for erreur in ("ReferenceError", "TypeError", "Binding loop", "Cannot anchor", "Unable to assign"):
            self.assertNotIn(erreur, journal)
        self.assertEqual(r["seule"], {"nombre": "", "hauteur": 139})
        self.assertEqual((r["deux"]["nombre"], r["depart"]["nombre"], r["agi"]), ("2", "2", ["Plus tard"]))
        self.assertGreater(r["deux"]["hauteur"], 170)
        self.assertIsNone(r["partie"])


if __name__ == "__main__":
    unittest.main()
