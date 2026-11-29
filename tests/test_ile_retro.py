"""Les trois îles Rétro et leurs commandes dans une session Quickshell isolée."""
from pathlib import Path
import runpy
import shutil
import subprocess
import tempfile
import unittest

from tests import _ile_hors_ecran as H
from tests.test_refonte_ile_controle_reglages import ECHECS_QML


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class RetroHorsEcran(unittest.TestCase):
    def test_choix_notifications_musique_et_surfaces_transitoires(self):
        outil = runpy.run_path(str(H.REPO / "outils/rendu-ile.py"))
        with tempfile.TemporaryDirectory(prefix="nc-retro-") as dossier:
            root = Path(dossier)
            reglages = root / "reglages.conf"
            reglages.write_text("STYLE=retro\nILE_ANIM=vif\nILE_RESUME_REVEIL=non\nILE_METEO=oui\n")
            qml = outil["preparer"](root, "lecteur", reglages, None)
            etat = qml / "Etat.qml"
            etat.write_text(etat.read_text().replace(
                "readonly property var sortie: Pipewire.defaultAudioSink",
                "readonly property var sortie: QtObject { readonly property var audio: QtObject { "
                "property real volume: 0.65; property bool muted: false } }",
            ))
            config = root / "home/.config"
            (config / "quickshell").mkdir()
            (config / "quickshell/nc-ile").symlink_to(qml)
            f = qml / "test_retro.qml"
            f.write_text(H.ENTETE + 'import QtTest\nShellRoot {' + H.OUTILS + SCENARIO, encoding="utf-8")
            env = outil["environnement"](root, root / "unused.png")
            env["XDG_CONFIG_HOME"] = str(config)
            r = subprocess.run(["qs", "--no-color", "-p", str(f)], env=env, text=True,
                               capture_output=True, timeout=15)
            journal = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, journal)
            for erreur in (*ECHECS_QML, "Unable to assign"):
                self.assertNotIn(erreur, journal)
            self.assertIn("RETRO_OK", journal)
            self.assertIn("ILE_RETRO_VARIANTE=vumetre", (config / "nc/reglages.conf").read_text())


SCENARIO = r'''
    id: test
    readonly property var variantes: ["tube", "dos", "vumetre"]
    readonly property var notifications: [
        { id: "agenda", appName: "Agenda", summary: "Réunion à 9 h", body: "Salle 8", actions: [], synthetique: true },
        { id: "courrier", appName: "Courrier", summary: "Nouveau message", body: "Rendez-vous confirmé", actions: [], synthetique: true }
    ]
    property int indice: 0
    property int etape: 0
    Ile { id: fen; visible: true; modelData: ({ name: "RETRO", width: 800, height: 680 }) }
    Parametres { id: prefs; ileOuverte: fen.ouverte }
    TestCase { id: souris; when: false }
    Component.onCompleted: { prefs.afficher("RETRO"); prefs.allerSection("ile") }
    function element(nom) { return trouver(fen.contentItem, "nc-retro" + (nom ? "-" + nom : "")) }
    function cliquer(item) { souris.mouseClick(item, item.width / 2, item.height / 2) }
    Timer {
        interval: 50; running: true; repeat: true
        onTriggered: {
            const variante = variantes[test.indice]
            const ile = element(variante)
            const fond = trouver(fen.contentItem, "nc-ile-fond-compact")
            if (etape === 0) {
                if (!Etat.aMusique || !Notifs.pret || prefs.enCours) return
                const choix = trouver(prefs.contentItem, "nc-reglages-retro-variante-" + variante)
                if (!choix?.visible) return
                if (!verifier(!prefs.reglage("ILE_SAKURA_VARIANTE") && !prefs.reglage("ILE_ROSE_AUBE_VARIANTE"),
                              "les autres sélecteurs ne doivent pas apparaître")) return
                if (test.indice > 0) cliquer(choix)
                else if (!verifier(choix.actif && ile?.variante === "tube", "variante initiale incorrecte")) return
                etape++
            } else if (etape === 1) {
                if (!ile || prefs.enCours || ile.variante !== variante) return
                prefs.close()
                Etat.meteo = { temp: 14, icone: "cloud" }
                Notifs.lus = ({})
                Notifs.revenues = test.notifications.slice()
                etape = 3
                if (test.indice === 0) {
                    Notifs.montrer(test.notifications[0])
                    etape = 2
                }
            } else if (etape === 2) {
                if (!fen.banniere || !trouver(fen.contentItem, "nc-ile-banniere")?.visible) return
                if (!verifier(fond.visible && fond.color.toString() === "#0a0f0a" && fond.radius <= 4,
                              "bannière hors palette : " + fond.color + " · rayon " + fond.radius)) return
                Notifs.banniere = null
                Etat.pret = true
                etape = 21
            } else if (etape === 21) {
                if (!ile || ile.height !== 30) return
                souris.mouseWheel(ile, ile.width / 2, ile.height / 2, 0, 120)
                if (!verifier(Math.abs(Etat.volume - 0.7) < .001, "la molette n’a pas augmenté le volume")) return
                etape = 20
            } else if (etape === 20) {
                if (!element("volume")?.visible || fen.ilot.height !== 30) return
                if (!verifier(fond.visible && fond.color.toString() === "#0a0f0a" && fond.radius <= 4,
                              "la pastille de volume n’utilise pas le cadre Rétro")) return
                Etat.activiteType = ""
                etape = 3
            } else if (etape === 3) {
                const bouton = element("ouvrir-notifications")
                if (!ile || ile.height !== 30 || !bouton?.visible || !bouton.enabled) return
                cliquer(bouton)
                etape++
            } else if (etape === 4) {
                const liste = element("notifs-liste"), retirer = element("notif-retirer-agenda"), fermer = element("replier")
                if (!liste?.visible || !retirer?.enabled || !fermer?.enabled || ile.height < ile.implicitHeight - 1) return
                if (!verifier(Etat.vueActive === "notifications" && !Etat.controleOuvert && liste.count === 2,
                              "la cloche n’ouvre pas les deux notifications")) return
                cliquer(retirer)
                if (!verifier(Notifs.liste.length === 1 && Notifs.liste[0].id === "courrier",
                              "retrait individuel incorrect pour " + variante)) return
                cliquer(fermer)
                etape++
            } else if (etape === 5) {
                const bouton = element("ouvrir-musique")
                if (fen.ouverte || !ile || ile.height !== 30 || !bouton?.visible || !bouton.enabled) return
                cliquer(bouton)
                etape++
            } else if (etape === 6) {
                const titre = element("musique-titre"), lecture = element("transport-lecture"), fermer = element("replier")
                if (!titre?.visible || !lecture?.enabled || !fermer?.enabled || ile.height < ile.implicitHeight - 1) return
                if (!verifier(Etat.vueActive === "musique" && titre.text === Etat.titre,
                              "piste ou commandes absentes pour " + variante)) return
                cliquer(fermer)
                etape++
            } else if (etape === 7 && !fen.ouverte && ile?.height === 30) {
                if (++test.indice === variantes.length) { console.warn("RETRO_OK"); Qt.quit(); return }
                prefs.afficher("RETRO")
                prefs.allerSection("ile")
                etape = 0
            }
        }
    }
    Timer { interval: 11000; running: true; onTriggered: verifier(false,
        "Rétro bloqué : " + test.indice + "/" + test.etape + " · page " + Etat.vueActive + " · mode " + Etat.activiteType
        + " · hauteur " + fen.ilot.height + " · réglages " + prefs.message) }
}
'''
