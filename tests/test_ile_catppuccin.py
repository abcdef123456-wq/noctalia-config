"""Catppuccin : choix dans les Réglages, cartes et lecteur en largeur réduite."""
from pathlib import Path
import runpy
import shutil
import subprocess
import tempfile
import unittest

from tests import _ile_hors_ecran as H
from tests.test_refonte_ile_controle_reglages import ECHECS_QML


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class CatppuccinHorsEcran(unittest.TestCase):
    def test_variantes_et_lecteur_etroit(self):
        outil = runpy.run_path(str(H.REPO / "outils/rendu-ile.py"))
        with tempfile.TemporaryDirectory(prefix="nc-catppuccin-") as dossier:
            root = Path(dossier)
            conf = root / "reglages.conf"
            conf.write_text("STYLE=catppuccin\nILE_ANIM_ECRANS=TEST:aucun\nILE_RESUME_REVEIL=non\n")
            qml = outil["preparer"](root, "lecteur", conf, None)
            config = root / "home/.config"
            (config / "quickshell").mkdir()
            (config / "quickshell/nc-ile").symlink_to(qml)
            shell = qml / "test_catppuccin.qml"
            shell.write_text(H.ENTETE + "import QtTest\nShellRoot {" + H.OUTILS + SCENARIO, encoding="utf-8")
            env = outil["environnement"](root, root / "unused.png")
            env.update(XDG_CONFIG_HOME=str(config), NC_LANGUE="fr")
            r = subprocess.run(["qs", "--no-color", "-p", str(shell)], env=env, text=True,
                               capture_output=True, timeout=12)
            journal = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, journal)
            for erreur in ECHECS_QML:
                self.assertNotIn(erreur, journal)
            self.assertIn("CATPPUCCIN_OK", journal)
            self.assertIn("ILE_CATPPUCCIN_VARIANTE=confettis", (config / "nc/reglages.conf").read_text())


SCENARIO = r'''
    id: test
    readonly property var variantes: ["mousse", "macaron", "confettis"]
    property int indice: 0
    property int etape: 0
    property bool etroit: false
    property real xHeure: 0
    Ile { id: fen; visible: true; modelData: ({ name: "TEST", width: test.etroit ? 208 : 800, height: 680 }) }
    Parametres { id: prefs; ileOuverte: fen.ouverte }
    TestCase { id: souris; when: false }
    Component.onCompleted: reglages()
    function reglages() { prefs.afficher("TEST"); prefs.allerSection("ile") }
    function element(nom) { return trouver(fen.contentItem, "nc-catppuccin-" + nom) }
    function cliquer(item) { souris.mouseClick(item, item.width / 2, item.height / 2) }
    function position(item) { return item.mapToItem(fen.contentItem, 0, 0) }
    Timer {
        interval: 60; running: true; repeat: true
        onTriggered: {
            const variante = test.variantes[test.indice], confettis = variante === "confettis"
            const choix = trouver(prefs.contentItem, "nc-reglages-catppuccin-variante-" + variante)
            const heure = element("heure"), replier = element("replier")
            if (test.etape === 0) {
                if (!choix?.visible || prefs.enCours || !Etat.aMusique || !Notifs.pret) return
                if (!verifier(!prefs.reglage("ILE_DRACULA_VARIANTE"), "le sélecteur Dracula déborde sur Catppuccin")) return
                if (test.indice > 0) cliquer(choix)
                else if (!verifier(choix.actif && fen.variante === variante, "Mousse n’est pas le choix par défaut")) return
            } else if (test.etape === 1) {
                if (prefs.enCours || !choix?.actif || fen.variante !== variante || !heure?.visible) return
                prefs.close()
                const id = 831 + test.indice
                Notifs.heures = { [id]: new Date(2026, 0, 1, 7, 19).getTime() }
                Notifs.revenues = [{ id, synthetique: true, appName: "Agenda",
                                     summary: "Point d’équipe", body: "À 9 h", image: "", actions: [] }]
            } else if (test.etape === 2) {
                const bouton = element("ouvrir-notifications")
                if (!verifier(bouton?.visible && element("bulle").visible === confettis, variante + " : activité mal placée")) return
                test.xHeure = test.position(heure).x
                cliquer(bouton)
            } else if (test.etape === 3) {
                const liste = element("notifs-liste")
                if (!liste?.visible || !replier?.enabled) return
                if (!verifier(Etat.vueActive === "notifications" && liste.count === 1 && heure.visible === confettis
                              && (!confettis || (Math.abs(test.position(heure).x - test.xHeure) <= 1
                                               && test.position(liste).y > test.position(heure).y + heure.height)),
                              variante + " : carte mal placée ou horloge déplacée")) return
                const horaire = element("notif-heure-" + (831 + test.indice))
                if (!verifier(horaire?.visible && horaire.text === "07:19", "heure de réception absente")) return
                cliquer(element("notifs-tout-lire"))
                if (!verifier(Notifs.nonLues === 0, "marquage des notifications non appliqué")) return
                cliquer(replier)
            } else if (test.etape === 4) {
                const morceau = element("ouvrir-musique")
                if (!morceau?.visible || fen.ouverte) return
                cliquer(morceau)
            } else if (test.etape === 5 || test.etape === 6 && test.etroit) {
                const titre = element("musique-titre"), transport = element("transport-lecture"), barre = element("musique-progression")
                if (!titre?.visible || !replier?.enabled) return
                if (!verifier(Etat.vueActive === "musique" && titre.text === Etat.titre && transport?.enabled && barre?.enabled
                              && barre.fraction > 0 && (test.position(transport).y < test.position(barre).y) === (confettis && !test.etroit)
                              && (!test.etroit || element(variante).width <= fen.modelData.width), variante + " : lecteur mal disposé")) return
                if (confettis && !test.etroit) test.etroit = true
                else cliquer(replier)
            } else if (test.etape === 8) {
                const champ = trouver(fen.contentItem, "nc-spotlight-champ")
                const applis = trouver(fen.contentItem, "nc-lanceur-onglet-applis")
                if (!champ?.visible || !applis?.visible) return
                const ecart = test.position(applis).y - test.position(champ).y
                if (!verifier(test.etroit ? ecart >= champ.height
                                            : (Math.abs(ecart) < champ.height
                                               && test.position(applis).x >= test.position(champ).x + champ.width),
                              "les onglets recouvrent le champ de recherche")) return
                if (!test.etroit) { console.warn("CATPPUCCIN_OK"); Qt.quit(); return }
                test.etroit = false
                return
            } else {
                if (fen.ouverte) return
                if (confettis) Etat.chercher("TEST")
                else {
                    test.indice++
                    test.reglages()
                    test.etape = 0
                    return
                }
            }
            test.etape++
        }
    }
    Timer { interval: 8000; running: true; onTriggered: verifier(false,
        "Catppuccin bloqué : " + test.indice + "/" + test.etape + " · " + Etat.vueActive + " · " + prefs.message) }
}
'''
