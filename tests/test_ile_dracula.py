"""Les variantes Dracula gardent les actions de l’île et la disposition de leurs cartes."""
from pathlib import Path
import runpy
import shutil
import subprocess
import tempfile
import unittest

from tests import _ile_hors_ecran as H
from tests.test_refonte_ile_controle_reglages import ECHECS_QML


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class DraculaHorsEcran(unittest.TestCase):
    def test_cartes_et_actions_des_trois_variantes(self):
        outil = runpy.run_path(str(H.REPO / "outils/rendu-ile.py"))
        with tempfile.TemporaryDirectory(prefix="nc-dracula-") as dossier:
            root = Path(dossier)
            conf = root / "reglages.conf"
            conf.write_text("STYLE=dracula\nILE_ANIM_ECRANS=TEST:aucun\nILE_RESUME_REVEIL=non\n")
            qml = outil["preparer"](root, "lecteur", conf, None)
            config = root / "home/.config"
            (config / "quickshell").mkdir()
            (config / "quickshell/nc-ile").symlink_to(qml)
            shell = qml / "test_dracula.qml"
            shell.write_text(H.ENTETE + "import QtTest\nShellRoot {" + H.OUTILS + SCENARIO, encoding="utf-8")
            env = outil["environnement"](root, root / "unused.png")
            env.update(XDG_CONFIG_HOME=str(config), NC_LANGUE="fr")
            r = subprocess.run(["qs", "--no-color", "-p", str(shell)], env=env, text=True,
                               capture_output=True, timeout=12)
            journal = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, journal)
            for erreur in ECHECS_QML:
                self.assertNotIn(erreur, journal)
            self.assertIn("DRACULA_OK", journal)
            self.assertIn("ILE_DRACULA_VARIANTE=velours", (config / "nc/reglages.conf").read_text())


SCENARIO = r'''
    id: test
    readonly property var variantes: ["penombre", "sceau-nocturne", "velours"]
    property int indice: 0
    property int etape: 0
    Ile { id: fen; visible: true; modelData: ({ name: "TEST", width: 800, height: 680 }) }
    Parametres { id: prefs; ileOuverte: fen.ouverte }
    TestCase { id: souris; when: false }
    Component.onCompleted: reglages()
    function reglages() { prefs.afficher("TEST"); prefs.allerSection("ile") }
    function element(nom) { return trouver(fen.contentItem, "nc-dracula-" + nom) }
    function cliquer(item) { souris.mouseClick(item, item.width / 2, item.height / 2) }
    function y(item) { return item.mapToItem(fen.contentItem, 0, 0).y }
    Timer {
        interval: 60; running: true; repeat: true
        onTriggered: {
            const variante = test.variantes[test.indice], velours = variante === "velours"
            const choix = trouver(prefs.contentItem, "nc-reglages-dracula-variante-" + variante)
            const heure = element("heure")
            if (test.etape === 0) {
                if (!choix?.visible || prefs.enCours || !Etat.aMusique || !Notifs.pret) return
                if (!verifier(!prefs.reglage("ILE_PENOMBRE_VARIANTE"), "la variante Pénombre de papier est aussi affichée")) return
                if (test.indice > 0) cliquer(choix)
                else if (!verifier(choix.actif && fen.variante === variante, "Pénombre n’est pas le choix par défaut")) return
                test.etape++
            } else if (test.etape === 1) {
                if (prefs.enCours || !choix?.actif || fen.variante !== variante || !heure?.visible) return
                prefs.close()
                const moment = Date.now()
                Notifs.revenues = [{ id: 701 + test.indice, synthetique: true, appName: "Agenda",
                                     summary: "Point d’équipe", body: "À 9 h", heure: moment, image: "" }]
                test.etape++
            } else if (test.etape === 2) {
                const bouton = element("ouvrir-notifications")
                if (!verifier(bouton?.visible && bouton.width > 0, variante + " : raccourci Notifications absent")) return
                cliquer(bouton)
                test.etape++
            } else if (test.etape === 3) {
                const liste = element("notifs-liste"), replier = element("replier")
                if (!liste?.visible || !replier?.enabled) return
                if (!verifier(Etat.vueActive === "notifications" && liste.count === 1 && heure.visible === velours
                              && (!velours || test.y(liste) > test.y(heure) + heure.height),
                              variante + " : mauvaise disposition de la carte Notifications")) return
                cliquer(element("notifs-tout-lire"))
                if (!verifier(Notifs.nonLues === 0, variante + " : la notification est restée non lue")) return
                cliquer(replier)
                test.etape++
            } else if (test.etape === 4) {
                const morceau = element("ouvrir-musique")
                if (!morceau?.visible || fen.ouverte) return
                cliquer(morceau)
                test.etape++
            } else if (test.etape === 5) {
                const titre = element("musique-titre"), transport = element("transport-lecture")
                const progression = element("musique-progression"), replier = element("replier")
                if (!titre?.visible || !replier?.enabled) return
                if (!verifier(Etat.vueActive === "musique" && titre.text === Etat.titre && transport?.enabled
                              && progression?.enabled && progression.fraction > 0 && (test.y(transport) < test.y(progression)) === velours,
                              variante + " : lecteur incomplet ou commandes mal placées")) return
                cliquer(replier)
                test.etape++
            } else if (!fen.ouverte) {
                if (++test.indice === test.variantes.length) { console.warn("DRACULA_OK"); Qt.quit(); return }
                test.reglages()
                test.etape = 0
            }
        }
    }
    Timer { interval: 8000; running: true; onTriggered: verifier(false,
        "Dracula bloqué : " + test.indice + "/" + test.etape + " · page " + Etat.vueActive + " · " + prefs.message) }
}
'''
