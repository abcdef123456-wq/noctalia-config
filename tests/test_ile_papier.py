"""Papier : sélection, notifications, lecture, pop-up et jauge testés dans Quickshell."""
import shutil
import tempfile
import unittest
from pathlib import Path

from tests.test_ile_penombre import lancer
from tests.test_refonte_ile_controle_reglages import ECHECS_QML


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class PapierHorsEcran(unittest.TestCase):
    def test_variantes_cartes_et_volume(self):
        with tempfile.TemporaryDirectory(prefix="nc-papier-") as dossier:
            root = Path(dossier)
            resultat = lancer(root, SCENARIO, theme="papier")
            journal = resultat.stdout + resultat.stderr
            self.assertEqual(resultat.returncode, 0, journal)
            for erreur in (*ECHECS_QML, "Unable to assign"):
                self.assertNotIn(erreur, journal)
            self.assertIn("PAPIER_OK", journal)
            self.assertIn("ILE_PAPIER_VARIANTE=fiche", (root / "home/.config/nc/reglages.conf").read_text())


SCENARIO = r'''
    id: test
    property int largeur: 800
    property string etape: "reglages"
    property int indice: 0
    readonly property string variante: ["feuillet", "epreuve", "fiche"][indice]
    property bool vpnDemande: false
    readonly property var donnees: [
        { id: "agenda", appName: "Agenda", summary: "Réunion à 9 h", body: "Salle 8", actions: [], synthetique: true },
        { id: "lettre", appName: "Courrier", summary: "Nouveau message", body: "Rendez-vous confirmé", actions: [], synthetique: true }
    ]
    Ile { id: fen; visible: true; modelData: ({ name: "PAPIER", width: test.largeur, height: 680 }) }
    Parametres { id: prefs; ileOuverte: fen.ouverte }
    TestCase { id: souris; when: false }
    Connections { target: VpnEtat; function onOuvrirPanneau() { test.vpnDemande = true } }
    function element(nom) { return trouver(fen.contentItem, "nc-papier-" + nom) }
    function choix() {
        prefs.afficher("PAPIER")
        prefs.allerSection("ile")
    }
    function stable(item) {
        return item && Math.abs(item.width - item.implicitWidth) < .5 && Math.abs(item.height - item.implicitHeight) < .5
    }
    function cliquer(item, part = .5) {
        if (!verifier(item?.visible && item.enabled, "commande inaccessible en " + etape)) return false
        souris.mouseClick(item, item.width * part, item.height / 2)
        return true
    }
    Component.onCompleted: choix()
    Timer {
        interval: 45; running: true; repeat: true
        onTriggered: {
            const ile = element(variante)
            const fond = trouver(fen.contentItem, "nc-ile-fond-compact")
            switch (etape) {
            case "reglages": {
                if (!Etat.aMusique || !Notifs.pret || !VpnEtat.indicateur || prefs.enCours) return
                const bouton = trouver(prefs.contentItem, "nc-reglages-papier-variante-" + variante)
                if (!bouton?.visible) return
                if (indice === 0) {
                    if (!verifier(bouton.actif && ile, "Feuillet n’est pas le choix par défaut")) return
                    const cadre = trouver(prefs.contentItem, "nc-reglages-tout").children[0]
                    if (!verifier(Qt.colorEqual(cadre.color, "#f5efe0") && Qt.colorEqual(prefs.accentReglages, "#8b1a1a"),
                                  "le papier n’est pas appliqué aux réglages")) return
                } else if (!cliquer(bouton)) return
                etape = "repliee"
                break
            }
            case "repliee":
                if (prefs.enCours || !stable(ile)) return
                prefs.close()
                Etat.meteo = { temp: 14, icone: "clear_day" }
                Notifs.lus = ({})
                Notifs.revenues = donnees.slice()
                if (indice === 0) {
                    if (!verifier(element("meteo")?.text === "14°" && !element("carte")?.visible, "météo ou état replié incorrect")) return
                    if (!cliquer(element("vpn")) || !verifier(vpnDemande && !fen.ouverte, "le VPN n’ouvre pas son panneau")) return
                    Notifs.montrer(donnees[0]); etape = "pop-up"
                } else etape = "ouvrir-notifs"
                break
            case "pop-up":
                const feuillet = element("banniere-feuillet")      // la notification du thème a son propre fond
                if (!feuillet?.visible) return
                if (!verifier(Qt.colorEqual(feuillet.color, "#f5efe0"), "pop-up sans fond Papier opaque")) return
                Notifs.banniere = null
                Etat.pret = true
                etape = "molette"
                break
            case "molette":
                if (!stable(ile)) return
                souris.mouseWheel(ile, ile.width / 2, ile.height / 2, 0, 120)
                if (!verifier(Math.abs(Etat.volume - .7) < .001, "la molette ne règle pas le volume")) return
                etape = "volume"
                break
            case "volume":
                if (!element("volume")?.visible) return
                if (!verifier(fond.visible && Qt.colorEqual(fond.color, "#f5efe0"), "jauge sans fond Papier opaque")) return
                Etat.activiteType = ""
                etape = "ouvrir-notifs"
                break
            case "ouvrir-notifs":
                if (stable(ile) && cliquer(element("ouvrir-notifications"))) etape = "notifications"
                break
            case "notifications": {
                const retirer = element("notif-retirer-agenda")
                if (!stable(ile) || !retirer?.enabled) return
                if (!verifier(Etat.vueActive === "notifications" && !Etat.controleOuvert && element("notifs-liste").count === 2,
                              "la cloche n’ouvre pas sa carte")) return
                if (indice === 0) {
                    if (!cliquer(element("notifs-tout-lire")) || !verifier(Notifs.nonLues === 0 && Notifs.liste.length === 2,
                                  "marquer comme lues retire des entrées")) return
                    if (cliquer(retirer)) etape = "effacer"
                } else if (cliquer(element("ouvrir-musique"))) etape = "musique"
                break
            }
            case "effacer":
                if (!stable(ile)) return
                if (!verifier(Notifs.liste.length === 1 && Notifs.liste[0].id === "lettre", "mauvaise notification retirée")) return
                if (!cliquer(element("notifs-tout-effacer")) || !verifier(Notifs.liste.length === 0, "effacement incomplet")) return
                if (cliquer(element("ouvrir-musique"))) etape = "musique"
                break
            case "musique": {
                const pochette = element("musique-pochette"), lecture = element("transport-lecture")
                if (!stable(ile) || !lecture?.enabled) return
                if (!verifier(Etat.vueActive === "musique" && element("musique-titre").text === "Midnight City",
                              "le titre du morceau n’apparaît pas")) return
                const p = lecture.mapToItem(pochette, 0, 0)
                if (!verifier((p.y < pochette.height) === (variante === "fiche"), "position des commandes incohérente")) return
                if (variante === "fiche") {
                    if (!cliquer(element("musique-progression"), .6) || !verifier(Math.abs(Etat.lecteur.position / Etat.lecteur.length - .6) < .04,
                                  "la piste n’avance pas au point choisi")) return
                    if (!cliquer(lecture) || !verifier(!Etat.joue, "le lecteur ne se met pas en pause")) return
                    test.largeur = 176
                    etape = "etroite"
                } else if (cliquer(element("replier"))) etape = "suivante"
                break
            }
            case "etroite": {
                const lecture = element("transport-lecture"), pochette = element("musique-pochette")
                if (!stable(ile) || !lecture?.enabled) return
                const y = lecture.mapToItem(pochette, 0, 0).y
                if (!verifier(ile.width <= test.largeur + .5, "carte hors écran : " + ile.width + " / " + test.largeur)) return
                if (!verifier(y >= pochette.height, "les contrôles se superposent à la pochette : " + y + " / " + pochette.height)) return
                if (!cliquer(element("replier")) || !verifier(!fen.ouverte && !element("carte").enabled,
                              "carte encore interactive pendant le repli")) return
                etape = "suivante"
                break
            }
            case "suivante":
                if (fen.ouverte || !stable(ile)) return
                if (indice === 2) { console.warn("PAPIER_OK"); Qt.quit() }
                else { test.indice++; choix(); etape = "reglages" }
                break
            }
        }
    }
    Timer { interval: 11500; running: true; onTriggered: verifier(false, "Papier bloqué : " + variante + "/" + etape) }
}
'''
