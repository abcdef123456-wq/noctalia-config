"""L’île Rose Aube avec les vrais composants, sans session graphique ni bus utilisateur."""
from pathlib import Path
import runpy
import shutil
import subprocess
import tempfile
import unittest

from tests import _ile_hors_ecran as H
from tests.test_refonte_ile_controle_reglages import ECHECS_QML


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class RoseAubeHorsEcran(unittest.TestCase):
    def test_variantes_notifications_lecteur_et_surfaces_transitoires(self):
        outil = runpy.run_path(str(H.REPO / "outils/rendu-ile.py"))
        with tempfile.TemporaryDirectory(prefix="nc-rose-aube-") as dossier:
            root = Path(dossier)
            reglages = root / "reglages.conf"
            reglages.write_text("STYLE=rose-aube\nILE_ANIM=vif\nILE_RESUME_REVEIL=non\nILE_METEO=oui\n")
            qml = outil["preparer"](root, "lecteur", reglages, None)
            config = root / "home/.config"
            (config / "quickshell").mkdir()
            (config / "quickshell/nc-ile").symlink_to(qml)
            f = qml / "test_rose_aube.qml"
            f.write_text(H.ENTETE + 'import QtTest\nShellRoot {' + H.OUTILS + SCENARIO, encoding="utf-8")
            env = outil["environnement"](root, root / "unused.png")
            env["XDG_CONFIG_HOME"] = str(config)
            r = subprocess.run(["qs", "--no-color", "-p", str(f)], env=env, text=True,
                               capture_output=True, timeout=15)
            journal = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, journal + "\n" + (config / "nc/reglages.conf").read_text())
            for erreur in (*ECHECS_QML, "Unable to assign"):
                self.assertNotIn(erreur, journal)
            self.assertIn("ROSE_AUBE_OK", journal)
            self.assertIn("ILE_ROSE_AUBE_VARIANTE=medaillon", (config / "nc/reglages.conf").read_text())


SCENARIO = r'''
    id: test
    readonly property var variantes: ["arche", "carnet", "medaillon"]
    readonly property var notifications: [
        { id: "agenda", appName: "Agenda", summary: "Réunion à 9 h", body: "Salle Aurore", actions: [], synthetique: true },
        { id: "fichiers", appName: "Fichiers", summary: "Synchronisation terminée", body: "Les fichiers sont à jour", actions: [], synthetique: true }
    ]
    property int variante: 0
    property int etape: 0
    property real xNoyau: 0
    property real xCarte: 0
    property bool repliAnime: false
    Ile { id: fen; visible: true; modelData: ({ name: "AUBE", width: 800, height: 680 }) }
    Parametres { id: prefs; ileOuverte: fen.ouverte }
    TestCase { id: souris; when: false }
    Component.onCompleted: { prefs.afficher("AUBE"); prefs.allerSection("ile") }
    function element(nom) { return trouver(fen.contentItem, "nc-rose-aube" + (nom ? "-" + nom : "")) }
    function cliquer(bouton, nom) {
        if (!verifier(bouton && bouton.visible && bouton.enabled, "bouton inaccessible : " + nom)) return false
        souris.mouseClick(bouton, bouton.width / 2, bouton.height / 2)
        return true
    }
    function xEcran(item) { return item.mapToItem(fen.cible, 0, 0).x }
    Timer {
        interval: 45; running: true; repeat: true
        onTriggered: {
            const ile = element("")
            if (etape === 0) {
                if (!ile || !Etat.aMusique || !Notifs.pret || prefs.enCours || !prefs.reglage("ILE_ROSE_AUBE_VARIANTE")) return
                const choix = trouver(prefs.contentItem, "nc-reglages-rose-aube-variante-arche")
                if (!choix?.visible) return
                if (!verifier(!prefs.reglage("ILE_SAKURA_VARIANTE") && choix.actif, "mauvais sélecteur ou choix initial")) return
                prefs.close()
                Etat.meteo = { temp: 14, icone: "cloud" }
                Notifs.revenues = test.notifications
                Notifs.montrer(test.notifications[0])
                etape++
            } else if (etape === 1) {
                const bac = element("banniere")          // la notification dessinée par le thème : elle a son propre fond
                if (!bac?.visible || bac.color.toString() !== "#fffaf3") return
                Notifs.banniere = null
                etape++
            } else if (etape === 2) {
                Etat.pret = true
                Etat.activite("volume", 60000)
                etape = 20
            } else if (etape === 20) {
                if (fen.ilot.height !== 30) return
                if (!verifier(fen.volumeThematique && fen.ilot.color.toString() === "#fffaf3"
                              && fen.hauteurPilule === 30, "pastille de volume hors palette : "
                              + Etat.activiteType + " / " + fen.ilot.color + " / " + fen.hauteurPilule)) return
                Etat.activiteType = ""
                etape = 3
            } else if (etape === 3) {
                if (!ile || ile.height !== 30 || Math.abs(ile.width - ile.largeurRepos) >= 1
                    || !element("ouvrir-notifications")?.visible) return
                const nom = test.variantes[test.variante]
                if (!verifier(ile.variante === nom && element("ouvrir-musique")?.visible,
                              "variante ou activité absente : " + nom)) return
                if (nom === "medaillon") {
                    xNoyau = test.xEcran(ile.zonePrincipale)
                    if (!verifier(ile.zoneContexte && ile.zoneContexte.x > ile.zonePrincipale.x + ile.zonePrincipale.width,
                                  "le satellite chevauche l’horloge")) return
                }
                Etat.ouvrirControle("AUBE", "accueil")
                if (test.cliquer(element("ouvrir-notifications"), "cloche")) etape++
            } else if (etape === 4) {
                const liste = element("notifs-liste")
                if (!liste?.visible || !element("replier")?.enabled || !element("notifs-tout-effacer")?.enabled) return
                if (!verifier(!Etat.controleOuvert && Etat.vueActive === "notifications" && liste.count === 2,
                              "la cloche n’ouvre pas directement les notifications")) return
                if (ile.variante === "medaillon" && !verifier(ile.zoneCarte && ile.zoneCarte.y > ile.zonePrincipale.height
                        && Math.abs(test.xEcran(ile.zonePrincipale) - xNoyau) < .5, "noyau déplacé en ouvrant le volet")) return
                if (!test.cliquer(element("notifs-tout-lire"), "tout lire")
                    || !verifier(Notifs.nonLues === 0 && Notifs.liste.length === 2, "lecture et retrait confondus")
                    || !test.cliquer(element("notif-retirer-agenda"), "retirer Agenda")
                    || !verifier(Notifs.liste.length === 1 && Notifs.liste[0].id === "fichiers", "retrait individuel incorrect")
                    || !test.cliquer(element("notifs-tout-effacer"), "tout effacer")
                    || !verifier(!Notifs.liste.length, "historique non vidé")) return
                if (test.cliquer(element("replier"), "replier les notifications")) etape++
            } else if (etape === 5) {
                if (fen.ouverte || Math.abs(ile.height - 30) > .5 || Math.abs(ile.width - ile.largeurRepos) >= 1) return
                if (test.cliquer(element("ouvrir-musique"), "morceau")) etape++
            } else if (etape === 6) {
                const titre = element("musique-titre"), pochette = element("musique-pochette")
                const lecture = element("transport-lecture")
                if (!titre?.visible || !lecture?.enabled || !element("replier")?.enabled) return
                const cote = ile.variante === "medaillon"
                if (!verifier(Etat.vueActive === "musique" && titre.text === Etat.titre && lecture?.enabled,
                              "lecteur ou commandes absents")) return
                if (!verifier((lecture.mapToItem(pochette, 0, 0).y < pochette.height) === cote,
                              "transport musical mal placé : " + ile.variante)) return
                if (cote) xCarte = test.xEcran(ile.zoneCarte)
                if (test.cliquer(element("replier"), "replier le lecteur")) etape++
            } else if (etape === 7) {
                if (fen.ouverte) return
                if (ile.variante === "medaillon") {
                    const carte = element("carte-satellite")
                    if (!verifier(!ile.zoneCarte && Math.abs(test.xEcran(ile.zonePrincipale) - xNoyau) < .5,
                                  "le volet capte encore les clics ou le noyau s’est déplacé")) return
                    if (carte.visible && carte.opacity > .01) {
                        repliAnime = true
                        if (!verifier(Math.abs(test.xEcran(carte) - xCarte) < 1, "le volet saute au repli")) return
                    }
                    if (Math.abs(ile.height - 30) <= .5 && !verifier(repliAnime && !carte.visible, "repli du volet incomplet")) return
                }
                if (Math.abs(ile.height - 30) > .5) return
                test.variante++
                if (test.variante === test.variantes.length) {
                    console.warn("ROSE_AUBE_OK")
                    Qt.quit()
                } else etape++
            } else if (etape === 8) {
                prefs.afficher("AUBE")
                prefs.allerSection("ile")
                etape++
            } else if (etape === 9) {
                const nom = test.variantes[test.variante]
                const choix = trouver(prefs.contentItem, "nc-reglages-rose-aube-variante-" + nom)
                if (prefs.enCours || !choix?.visible) return
                if (test.cliquer(choix, nom)) etape++
            } else if (etape === 10) {
                if (prefs.enCours || ile?.variante !== test.variantes[test.variante]
                    || prefs.reglage("ILE_ROSE_AUBE_VARIANTE")?.valeur !== ile.variante) return
                prefs.close()
                Notifs.lus = ({})
                Notifs.revenues = test.notifications.slice()
                etape = 3
            }
        }
    }
    Timer { interval: 11000; running: true; onTriggered: verifier(false,
        "Rose Aube bloquée : " + test.variante + "/" + test.etape + " · réglage : "
        + prefs.reglage("ILE_ROSE_AUBE_VARIANTE")?.valeur + " · actif : "
        + Reglages.val("ILE_ROSE_AUBE_VARIANTE", "arche") + " · mode : " + Etat.activiteType
        + " · page : " + Etat.vueActive + " / ouverte : " + fen.ouverte
        + " · hauteur " + (test.element("")?.height ?? -1) + "/" + (test.element("")?.implicitHeight ?? -1)
        + " · présent " + !!test.element("musique-titre") + " · visible " + test.element("musique-titre")?.visible
        + " · réglages en cours : " + prefs.enCours + " · " + prefs.message) }
}
'''
