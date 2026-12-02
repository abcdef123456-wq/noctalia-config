"""Les trois choix Gruvbox pilotent l’île réelle et ses cartes contextuelles."""
from pathlib import Path
import runpy
import shutil
import subprocess
import tempfile
import unittest

from tests import _ile_hors_ecran as H
from tests.test_refonte_ile_controle_reglages import ECHECS_QML


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class GruvboxHorsEcran(unittest.TestCase):
    def test_variantes_persistantes_et_cartes_accessibles_depuis_ile(self):
        outil = runpy.run_path(str(H.REPO / "outils/rendu-ile.py"))
        with tempfile.TemporaryDirectory(prefix="nc-gruvbox-") as dossier:
            root = Path(dossier)
            reglages = root / "reglages.conf"
            reglages.write_text("STYLE=gruvbox\nILE_STYLE=terminal\nILE_ANIM_ECRANS=TEST:aucun\nILE_RESUME_REVEIL=non\n")
            qml = outil["preparer"](root, "lecteur", reglages, None)
            config = root / "home/.config"
            (config / "quickshell").mkdir()
            (config / "quickshell/nc-ile").symlink_to(qml)
            shell = qml / "test_gruvbox.qml"
            shell.write_text(H.ENTETE + "import QtTest\nShellRoot {" + H.OUTILS + SCENARIO, encoding="utf-8")
            env = outil["environnement"](root, root / "unused.png")
            env.update(XDG_CONFIG_HOME=str(config), NC_LANGUE="fr")
            r = subprocess.run(["qs", "--no-color", "-p", str(shell)], env=env, text=True,
                               capture_output=True, timeout=15)
            journal = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, journal)
            for erreur in ECHECS_QML:
                self.assertNotIn(erreur, journal)
            self.assertIn("GRUVBOX_OK", journal)
            self.assertIn("ILE_GRUVBOX_VARIANTE=kraft", (config / "nc/reglages.conf").read_text())


SCENARIO = r'''
    id: test
    readonly property var variantes: ["cassette", "cadran", "kraft"]
    readonly property var libelles: ["Cassette", "Cadran ambre", "Étiquette kraft"]
    property int indice: 0
    property int etape: 0
    Ile { id: fen; visible: true; modelData: ({ name: "TEST", width: 800, height: 680 }) }
    Parametres { id: prefs; ileOuverte: fen.ouverte }
    TestCase { id: souris; when: false }
    Component.onCompleted: reglages()
    function reglages() { prefs.afficher("TEST"); prefs.allerSection("ile") }
    function element(nom) { return trouver(fen.contentItem, "nc-gruvbox-" + nom) }
    function cliquer(item) { souris.mouseClick(item, item.width / 2, item.height / 2) }
    function y(item) { return item.mapToItem(fen.contentItem, 0, 0).y }
    Timer {
        interval: 60; running: true; repeat: true
        onTriggered: {
            const variante = test.variantes[test.indice]
            const choix = trouver(prefs.contentItem, "nc-reglages-gruvbox-variante-" + variante)
            if (test.etape === 0) {
                if (!choix?.visible || prefs.enCours || !Etat.aMusique || !Notifs.pret) return
                if (!verifier(choix.texte === test.libelles[test.indice] && !prefs.reglage("ILE_KANAGAWA_VARIANTE"),
                              "choix Gruvbox incorrect ou réglage d’un autre thème visible")) return
                if (test.indice > 0) cliquer(choix)
                else if (!verifier(choix.actif && fen.variante === "cassette", "Cassette n’est pas le choix par défaut")) return
                test.etape++
            } else if (test.etape === 1) {
                if (prefs.enCours || !choix?.actif || fen.variante !== variante) return
                prefs.close()
                Notifs.revenues = [{ id: 701 + test.indice, synthetique: true, appName: "Agenda",
                                     summary: "Point d’équipe", body: "À 9 h", image: "" }]
                test.etape++
            } else if (test.etape === 2) {
                const bouton = element("ouvrir-notifications")
                if (!verifier(bouton?.visible && bouton.width > 0, "raccourci Notifications absent : " + variante)) return
                cliquer(bouton)
                test.etape++
            } else if (test.etape === 3) {
                const lire = element("notifs-tout-lire"), replier = element("replier")
                if (!lire?.visible || !replier?.enabled) return
                if (!verifier(Etat.vueActive === "notifications" && element("notifs-liste").count === 1,
                              "carte Notifications vide : " + variante)) return
                cliquer(lire)
                if (!verifier(Notifs.nonLues === 0, "la carte ne marque pas les notifications comme lues")) return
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
                              && progression?.enabled && progression.fraction > 0, "lecteur incomplet : " + variante)) return
                if (!verifier(element("musique-segments").visible === (variante === "cadran")
                              && (test.y(transport) < test.y(progression)) === (variante === "cassette"),
                              "le lecteur n’a pas sa disposition : " + variante)) return
                cliquer(replier)
                test.etape++
            } else if (!fen.ouverte) {
                if (++test.indice === test.variantes.length) { console.warn("GRUVBOX_OK"); Qt.quit(); return }
                test.reglages()
                test.etape = 0
            }
        }
    }
    Timer { interval: 10000; running: true; onTriggered: verifier(false,
        "Gruvbox bloqué : " + test.indice + "/" + test.etape + " · page " + Etat.vueActive + " · " + prefs.message) }
}
'''
