"""OLED : les choix des Réglages changent l’île, jusqu’aux interactions sur écran étroit."""
from pathlib import Path
import runpy
import shutil
import subprocess
import tempfile
import unittest

from tests import _ile_hors_ecran as H
from tests.test_refonte_ile_controle_reglages import ECHECS_QML


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class OledHorsEcran(unittest.TestCase):
    def test_variantes_notifications_musique_et_lanceur(self):
        outil = runpy.run_path(str(H.REPO / "outils/rendu-ile.py"))
        with tempfile.TemporaryDirectory(prefix="nc-oled-") as dossier:
            root = Path(dossier)
            conf = root / "reglages.conf"
            conf.write_text("STYLE=oled\nILE_ANIM_ECRANS=TEST:aucun\nILE_RESUME_REVEIL=non\n")
            qml = outil["preparer"](root, "lecteur", conf, None)
            config = root / "home/.config"
            (config / "quickshell").mkdir()
            (config / "quickshell/nc-ile").symlink_to(qml)
            shell = qml / "test_oled.qml"
            shell.write_text(H.ENTETE + "import QtTest\nShellRoot {" + H.OUTILS + SCENARIO, encoding="utf-8")
            env = outil["environnement"](root, root / "unused.png")
            env.update(XDG_CONFIG_HOME=str(config), NC_LANGUE="fr")
            r = subprocess.run(["qs", "--no-color", "-p", str(shell)], env=env, text=True,
                               capture_output=True, timeout=12)
            journal = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, journal)
            for erreur in ECHECS_QML:
                self.assertNotIn(erreur, journal)
            self.assertIn("OLED_OK", journal)
            self.assertIn("ILE_OLED_VARIANTE=pixels-jumeaux", (config / "nc/reglages.conf").read_text())


SCENARIO = r'''
    id: test
    readonly property var variantes: ["obturateur", "noir-sur-noir", "pixels-jumeaux"]
    property int indice: 0
    property int etape: 0
    property bool etroit: false
    property point posHeure
    Ile { id: fen; visible: true; modelData: ({ name: "TEST", width: test.etroit ? 208 : 800, height: 720 }) }
    Parametres { id: prefs; ileOuverte: fen.ouverte }
    TestCase { id: souris; when: false }
    Component.onCompleted: reglages()
    function reglages() { prefs.afficher("TEST"); prefs.allerSection("ile") }
    function chercher(nom) { return trouver(fen.contentItem, nom) }
    function element(nom) { return chercher("nc-oled-" + nom) }
    function cliquer(item, fraction = .5) { souris.mouseClick(item, item.width * fraction, item.height / 2) }
    function position(item) { return item.mapToItem(fen.contentItem, 0, 0) }
    Timer {
        interval: 60; running: true; repeat: true
        onTriggered: {
            const variante = test.variantes[test.indice], obturateur = test.indice === 0, jumeaux = test.indice === 2
            const choix = trouver(prefs.contentItem, "nc-reglages-oled-variante-" + variante)
            const heure = element("heure"), replier = element("replier"), cadre = chercher("nc-ile-fond-compact")
            if (test.etape === 0) {
                if (!choix?.visible || prefs.enCours || !Etat.aMusique || !Notifs.pret) return
                if (!obturateur) cliquer(choix)
                else if (!verifier(choix.actif && fen.variante === variante, "Obturateur n’est pas le choix par défaut")) return
            } else if (test.etape === 1) {
                if (prefs.enCours || !choix?.actif || fen.variante !== variante || !heure?.visible) return
                prefs.close()
                Notifs.heures = { 831: new Date(2026, 0, 1, 7, 19).getTime() }
                Notifs.revenues = [
                    { id: 831, synthetique: true, appName: "Agenda", summary: "Point d’équipe", body: "À 9 h", image: "", actions: [] },
                    { id: 832, synthetique: true, appName: "Signal", summary: "Message", body: "À 8 h", image: "", actions: [] }
                ]
            } else if (test.etape === 2) {
                const bouton = element("ouvrir-notifications")
                if (!bouton?.visible || !cadre.auRepos) return
                const surfaces = tous(fen.contentItem, "nc-oled-surface").filter(s => s.visible)
                if (!verifier(surfaces.length === (jumeaux ? 2 : 1) && surfaces[0].color.toString() === "#000000"
                              && surfaces[0].border.width === (jumeaux ? 1 : 0)
                              && (!jumeaux || position(surfaces[1]).x > position(surfaces[0]).x + surfaces[0].width)
                              && tous(fen.contentItem, "nc-oled-fente").some(f => f.visible) === obturateur,
                              variante + " : silhouette fermée incorrecte")) return
                test.posHeure = test.position(heure)
                cliquer(bouton)
            } else if (test.etape === 3) {
                const liste = element("notifs-liste"), horaire = element("notif-heure-831")
                if (!liste?.visible || !replier?.enabled) return
                if (!verifier(horaire?.visible && horaire.text === "07:19" && liste.count === 2,
                              variante + " : notification ou heure de réception absente")) return
                if (!verifier(heure.visible === jumeaux && (!jumeaux ||
                              (Math.abs(position(heure).x - test.posHeure.x) <= 1 && position(heure).y === test.posHeure.y
                               && position(liste).y > position(heure).y + heure.height)),
                              "la carte recouvre ou déplace les pixels jumeaux")) return
                cliquer(element("notifs-tout-lire"))
                if (!verifier(Notifs.nonLues === 0, "marquage non appliqué")) return
                cliquer(element("notif-retirer-831"))
                if (!verifier(Notifs.liste.length === 1 && Notifs.liste[0].id === 832, "retrait non appliqué")) return
                cliquer(element("notifs-tout-effacer"))
                if (!verifier(Notifs.liste.length === 0, "effacement non appliqué")) return
                cliquer(replier)
            } else if (test.etape === 4) {
                const morceau = element("ouvrir-musique")
                if (!morceau?.visible || fen.ouverte) return
                cliquer(morceau)
            } else if (test.etape === 5 || test.etape === 6 && test.etroit && obturateur) {
                const titre = element("musique-titre"), transport = element("transport-lecture"), barre = element("musique-progression")
                if (!titre?.visible || !replier?.enabled) return
                if (!verifier(titre.text === Etat.titre && barre?.fraction > 0 && transport?.enabled
                              && (position(transport).y < position(barre).y) === (obturateur && !test.etroit)
                              && cadre.width <= fen.modelData.width, variante + " : lecteur mal disposé")) return
                if (obturateur && !test.etroit) test.etroit = true
                else {
                    cliquer(barre, .65)
                    if (!verifier(Math.abs(Etat.lecteur.position / Etat.lecteur.length - .65) < .02,
                                  "le geste sur la progression n’a pas changé la position")) return
                    cliquer(replier)
                    test.etroit = false
                    test.etape = 6
                }
            } else if (test.etape === 7) {
                if (fen.ouverte) return
                if (!jumeaux) {
                    test.indice++
                    test.reglages()
                    test.etape = 0
                    return
                }
                fen.survolTenu = true
            } else if (test.etape === 8) {
                const loupe = chercher("nc-ile-loupe")
                const surfaces = tous(fen.contentItem, "nc-oled-surface").filter(s => s.visible)
                if (!loupe?.visible || surfaces.length < 2) return
                const activite = surfaces[1]
                if (!verifier(activite.mapToItem(fen.contentItem, activite.width, 0).x + 3 <= position(loupe).x,
                              "la loupe chevauche le bloc d’activités")) return
                fen.survolTenu = false
                Etat.chercher("TEST")
            } else if (test.etape === 9) {
                const champ = chercher("nc-spotlight-champ"), applis = chercher("nc-lanceur-onglet-applis")
                if (!champ?.visible || !applis?.visible) return
                if (!verifier(cadre.color.toString() === "#000000" && cadre.border.color.toString() === "#424242"
                              && cadre.border.width === 1 && cadre.width <= fen.modelData.width
                              && (test.etroit ? position(applis).y >= position(champ).y + champ.height - 1
                                  : Math.abs(position(applis).y - position(champ).y) < champ.height
                                    && position(applis).x >= position(champ).x + champ.width),
                              "Relief nocturne déborde ou ses onglets recouvrent la recherche")) return
                if (!test.etroit) { test.etroit = true; return }
                Etat.fermer()
                console.warn("OLED_OK"); Qt.quit(); return
            }
            test.etape++
        }
    }
    Timer { interval: 8500; running: true; onTriggered: verifier(false,
        "OLED bloqué : " + test.indice + "/" + test.etape + " · " + Etat.vueActive + " · " + prefs.message) }
}
'''
