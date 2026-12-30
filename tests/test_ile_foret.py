"""Interactions Forêt : carte musicale étroite, notifications, volume et repli en point."""
import shutil
import tempfile
import unittest
from pathlib import Path

from tests.test_ile_penombre import lancer
from tests.test_refonte_ile_controle_reglages import ECHECS_QML


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class ForetHorsEcran(unittest.TestCase):
    def test_cartes_a_largeur_variable_et_volume(self):
        with tempfile.TemporaryDirectory(prefix="nc-foret-") as dossier:
            resultat = lancer(Path(dossier), SCENARIO, theme="everforest")
            journal = resultat.stdout + resultat.stderr
            self.assertEqual(resultat.returncode, 0, journal)
            for erreur in (*ECHECS_QML, "Unable to assign"):
                self.assertNotIn(erreur, journal)
            self.assertIn("FORET_OK", journal)


SCENARIO = r'''
    id: test
    property int largeur: 800
    property int etape: 0
    readonly property var rappel: ({ id: "agenda", appName: "Agenda", summary: "Randonnée",
        body: "Rendez-vous à 9 h", actions: [], synthetique: true })
    Ile { id: fen; visible: true; modelData: ({ name: "FORET", width: test.largeur, height: 680 }) }
    TestCase { id: souris; when: false }
    function element(nom) { return trouver(fen.contentItem, "nc-foret-" + nom) }
    function stable(item) {
        return item && Math.abs(item.width - item.implicitWidth) < .5 && Math.abs(item.height - item.implicitHeight) < .5
    }
    function cliquer(item) { souris.mouseClick(item, item.width / 2, item.height / 2) }
    Timer {
        interval: 45; running: true; repeat: true
        onTriggered: {
            const ile = element(etape < 6 ? "canopee" : "clairiere")
            const fond = trouver(fen.contentItem, "nc-ile-fond-compact")
            const lecture = element("transport-lecture"), pochette = element("musique-pochette")
            switch (etape) {
            case 0:
                if (!stable(ile) || !Etat.aMusique || !Notifs.pret || !VpnEtat.indicateur) return
                Etat.meteo = { temp: 14, icone: "clear_day" }
                Notifs.revenues = [rappel]
                Notifs.montrer(rappel)
                etape++
                break
            case 1:
                const lettre = element("banniere")               // notification dessinée par le thème : une écorce toujours claire
                if (!lettre?.visible) return
                if (!verifier(lettre.blanc.hslLightness > .8, "pop-up sans écorce claire")) return
                Notifs.banniere = null
                Etat.pret = true
                etape++
                break
            case 2:
                if (!stable(ile)) return
                souris.mouseWheel(ile, ile.width / 2, ile.height / 2, 0, 120)
                if (!verifier(Math.abs(Etat.volume - .7) < .001, "la molette ne change pas le volume")) return
                etape++
                break
            case 3:
                if (!element("volume")?.visible) return
                if (!verifier(fond.visible && Qt.colorEqual(fond.color, "#242f2a"), "jauge sans fond mousse")) return
                Etat.activiteType = ""
                etape++
                break
            case 4:
                if (!stable(ile) || !element("ouvrir-notifications")?.visible) return
                if (!verifier(element("meteo")?.text === "14°", "météo absente de la pilule")) return
                cliquer(element("ouvrir-notifications"))
                etape++
                break
            case 5: {
                const lire = element("notifs-tout-lire")
                if (!stable(ile) || !lire?.visible || !lire.enabled) return
                if (!verifier(Etat.vueActive === "notifications" && element("notifs-liste").count === 1,
                              "la carte n’affiche pas le rappel")) return
                cliquer(lire)
                if (!verifier(Notifs.nonLues === 0 && Notifs.liste.length === 1, "marquer comme lue retire le rappel")) return
                cliquer(element("replier"))
                Reglages.valeurs = Object.assign({}, Reglages.valeurs, { ILE_FORET_VARIANTE: "clairiere" })
                etape++
                break
            }
            case 6:
                if (!stable(ile) || fen.ouverte) return
                cliquer(element("ouvrir-musique"))
                etape++
                break
            case 7:
                if (!stable(ile) || !lecture?.enabled) return
                if (!verifier(element("musique-titre").text === "Midnight City"
                    && lecture.mapToItem(pochette, 0, 0).y < pochette.height, "lecteur Clairière sans transport latéral")) return
                test.largeur = 176
                etape++
                break
            case 8:
                if (!stable(ile) || !lecture?.enabled) return
                if (!verifier(ile.width <= test.largeur + .5 && lecture.mapToItem(pochette, 0, 0).y >= pochette.height,
                              "le transport chevauche la pochette sur petit écran")) return
                cliquer(lecture)
                if (!verifier(!Etat.joue, "le transport étroit ne met pas en pause")) return
                cliquer(element("replier"))
                if (!verifier(!fen.ouverte && !element("carte").enabled, "la carte est interactive pendant le repli")) return
                Reglages.valeurs = Object.assign({}, Reglages.valeurs, { ILE_FORME: "point" })
                etape++
                break
            case 9:
                if (!Etat.pilules.FORET?.pointFerme || Math.abs(fond.width - 10) >= .5) return
                if (!verifier(!element("clairiere"), "Clairière écrase la forme Point")) return
                console.warn("FORET_OK")
                Qt.quit()
            }
        }
    }
    Timer { interval: 9000; running: true; onTriggered: verifier(false, "Forêt bloqué à l’étape " + etape) }
}
'''
