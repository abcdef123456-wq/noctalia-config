"""Molette et lecteur à commandes latérales sur écran étroit."""
import shutil
import tempfile
import unittest
from pathlib import Path

from tests.test_ile_penombre import lancer
from tests.test_refonte_ile_controle_reglages import ECHECS_QML


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class VolumeEtTransportHorsEcran(unittest.TestCase):
    def test_volume_et_transport_sur_ecran_etroit(self):
        for theme, prefixe, cle, debut, fin, fond in (
            ("cyberjaune", "cyberjaune", "ILE_CYBERJAUNE_VARIANTE", "signal", "circuit", "#15150e"),
            ("clair-neutre", "neutre", "ILE_NEUTRE_VARIANTE", "ligne", "galerie", "#fafbfc"),
        ):
            with self.subTest(theme=theme), tempfile.TemporaryDirectory(prefix="nc-volume-") as dossier:
                scenario = (SCENARIO.replace("@prefixe@", prefixe).replace("@cle@", cle)
                            .replace("@debut@", debut).replace("@fin@", fin).replace("@fond@", fond))
                resultat = lancer(Path(dossier), scenario, theme=theme)
                journal = resultat.stdout + resultat.stderr
                self.assertEqual(resultat.returncode, 0, journal)
                for erreur in (*ECHECS_QML, "Unable to assign", "Binding loop"):
                    self.assertNotIn(erreur, journal)
                self.assertIn("VOLUME_TRANSPORT_OK", journal)


SCENARIO = r'''
    id: test
    property int largeur: 800
    property int etape: 0
    readonly property var rappel: ({ id: "agenda", appName: "Agenda", summary: "Maintenance",
        body: "Dans cinq minutes", actions: [], synthetique: true })
    Ile { id: fen; visible: true; modelData: ({ name: "CYBER", width: test.largeur, height: 680 }) }
    TestCase { id: souris; when: false }
    function element(nom) { return trouver(fen.contentItem, "nc-@prefixe@-" + nom) }
    function stable(item) {
        return item && Math.abs(item.width - item.implicitWidth) < .5 && Math.abs(item.height - item.implicitHeight) < .5
    }
    function cliquer(item) { souris.mouseClick(item, item.width / 2, item.height / 2) }
    Timer {
        interval: 45; running: true; repeat: true
        onTriggered: {
            const ile = element(etape < 4 ? "@debut@" : "@fin@")
            const fond = trouver(fen.contentItem, "nc-ile-fond-compact")
            const lecture = element("transport-lecture"), pochette = element("musique-pochette")
            switch (etape) {
            case 0:
                if (!stable(ile) || !Etat.aMusique || !Notifs.pret) return
                Notifs.revenues = [rappel]
                Notifs.montrer(rappel)
                etape++
                break
            case 1:
                const plaque = element("banniere")                  // notification dessinée par le thème : elle a son propre fond
                if (!(plaque ?? element("banniere-trait"))?.visible) return
                if (!verifier(fond.visible && Qt.colorEqual(plaque ? plaque.papier : fond.color, "@fond@"), "pop-up sans fond du thème")) return
                Notifs.banniere = null
                Etat.pret = true
                etape++
                break
            case 2:
                if (!stable(ile)) return
                souris.mouseWheel(ile, ile.width / 2, ile.height / 2, 0, 120)
                if (!verifier(Math.abs(Etat.volume - .7) < .001, "la molette ne règle pas le volume")) return
                etape++
                break
            case 3:
                if (!element("volume")?.visible) return
                if (!verifier(fond.visible && Qt.colorEqual(fond.color, "@fond@"), "jauge sans fond du thème")) return
                Etat.activiteType = ""
                Reglages.valeurs = Object.assign({}, Reglages.valeurs, { "@cle@": "@fin@" })
                etape++
                break
            case 4:
                if (!stable(ile)) return
                cliquer(element("ouvrir-musique"))
                etape++
                break
            case 5:
                if (!stable(ile) || !lecture?.enabled) return
                if (!verifier(lecture.mapToItem(pochette, 0, 0).y < pochette.height, "transport non latéral")) return
                test.largeur = 176
                etape++
                break
            case 6:
                if (!stable(ile) || !lecture?.enabled) return
                if (!verifier(ile.width <= test.largeur + .5 && lecture.mapToItem(pochette, 0, 0).y >= pochette.height,
                              "transport mal placé sur petit écran")) return
                cliquer(lecture)
                if (!verifier(!Etat.joue, "impossible de mettre en pause sur petit écran")) return
                cliquer(element("replier"))
                if (!verifier(!fen.ouverte && !element("carte").enabled, "la carte reste interactive au repli")) return
                Reglages.valeurs = Object.assign({}, Reglages.valeurs, { ILE_FORME: "point" })
                etape++
                break
            case 7:
                if (!Etat.pilules.CYBER?.pointFerme || Math.abs(fond.width - 10) >= .5) return
                if (!verifier(!element("@fin@"), "la variante écrase la forme Point")) return
                console.warn("VOLUME_TRANSPORT_OK")
                Qt.quit()
            }
        }
    }
    Timer { interval: 10000; running: true; onTriggered: { console.error("étape bloquée : " + etape); Qt.exit(3) } }
}
'''
