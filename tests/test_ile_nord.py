"""Nord : variantes persistées, cartes ancrées en bas et repli pour une bande en haut."""
from pathlib import Path
import runpy
import shutil
import subprocess
import tempfile
import unittest

from tests import _ile_hors_ecran as H
from tests.test_refonte_ile_controle_reglages import ECHECS_QML


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class NordHorsEcran(unittest.TestCase):
    def test_variantes_et_ancrage_des_cartes(self):
        outil = runpy.run_path(str(H.REPO / "outils/rendu-ile.py"))
        with tempfile.TemporaryDirectory(prefix="nc-nord-") as dossier:
            root = Path(dossier)
            conf = root / "reglages.conf"
            conf.write_text("STYLE=nord\nILE_ANIM_ECRANS=TEST:aucun\nILE_RESUME_REVEIL=non\n")
            qml = outil["preparer"](root, "lecteur", conf, None)
            config = root / "home/.config"
            (config / "quickshell").mkdir()
            (config / "quickshell/nc-ile").symlink_to(qml)
            shell = qml / "test_nord.qml"
            shell.write_text(H.ENTETE + "import QtTest\nShellRoot {" + H.OUTILS + SCENARIO, encoding="utf-8")
            env = outil["environnement"](root, root / "unused.png")
            env.update(XDG_CONFIG_HOME=str(config), NC_LANGUE="fr")
            r = subprocess.run(["qs", "--no-color", "-p", str(shell)], env=env, text=True,
                               capture_output=True, timeout=12)
            journal = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, journal)
            for erreur in ECHECS_QML:
                self.assertNotIn(erreur, journal)
            self.assertIn("NORD_OK", journal)
            self.assertIn("ILE_NORD_VARIANTE=banquise", (config / "nc/reglages.conf").read_text())


SCENARIO = r'''
    id: test
    readonly property var variantes: ["glacier", "isobare", "banquise"]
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
    function element(nom) { return chercher("nc-nord-" + nom) }
    function cliquer(item) { souris.mouseClick(item, item.width / 2, item.height / 2) }
    function position(item) { return item.mapToItem(fen.contentItem, 0, 0) }
    function yEcran(item) { return fen.origineY + position(item).y }
    Timer {
        interval: 60; running: true; repeat: true
        onTriggered: {
            const variante = test.variantes[test.indice], banquise = variante === "banquise"
            const choix = trouver(prefs.contentItem, "nc-reglages-nord-variante-" + variante)
            const heure = element("heure"), replier = element("replier"), cadre = chercher("nc-ile-fond-compact")
            if (test.etape === 0) {
                if (!choix?.visible || prefs.enCours || !Etat.aMusique || !Notifs.pret) return
                if (test.indice > 0) cliquer(choix)
                else if (!verifier(choix.actif && fen.variante === variante, "Glacier n’est pas le choix par défaut")) return
            } else if (test.etape === 1) {
                if (prefs.enCours || !choix?.actif || fen.variante !== variante || !heure?.visible) return
                prefs.close()
                Notifs.heures = { 831: new Date(2026, 0, 1, 7, 19).getTime() }
                Notifs.revenues = [{ id: 831, synthetique: true, appName: "Agenda",
                                     summary: "Point d’équipe", body: "À 9 h", image: "", actions: [] }]
            } else if (test.etape === 2) {
                const bouton = element("ouvrir-notifications")
                if (!bouton?.visible || !cadre.auRepos) return
                const bas = fen.modelData.height - fen.margeIle
                if (!verifier(cadre.yEcran + cadre.height === bas
                              && fen.obstaclePanneauxRepos.y <= cadre.yEcran
                              && fen.obstaclePanneauxRepos.y + fen.obstaclePanneauxRepos.height >= bas,
                              "pilule hors de son emprise en bas")) return
                test.posHeure = Qt.point(test.position(heure).x, test.yEcran(heure))
                cliquer(bouton)
            } else if (test.etape === 3) {
                const liste = element("notifs-liste"), horaire = element("notif-heure-831")
                if (!liste?.visible || !replier?.enabled) return
                if (!verifier(horaire?.visible && horaire.text === "07:19" && liste.count === 1,
                              variante + " : notification ou heure de réception absente")) return
                if (!verifier(heure.visible === banquise && (!banquise ||
                              (Math.abs(test.position(heure).x - test.posHeure.x) <= 1
                               && test.yEcran(heure) === test.posHeure.y
                               && test.yEcran(liste) + liste.height < test.yEcran(heure))),
                              variante + " : la carte a déplacé l’heure ou recouvre la dalle")) return
                cliquer(element("notifs-tout-lire"))
                if (!verifier(Notifs.nonLues === 0, "marquage non appliqué")) return
                cliquer(replier)
            } else if (test.etape === 4) {
                const morceau = element("ouvrir-musique")
                if (!morceau?.visible || fen.ouverte) return
                cliquer(morceau)
            } else if (test.etape === 5 || test.etape === 6 && test.etroit) {
                const titre = element("musique-titre"), transport = element("transport-lecture"), barre = element("musique-progression")
                if (!titre?.visible || !replier?.enabled) return
                if (!verifier(titre.text === Etat.titre && barre?.fraction > 0 && transport?.enabled
                              && element("musique-segments").visible === (variante === "isobare")
                              && (test.position(transport).y < test.position(barre).y) === (banquise && !test.etroit)
                              && (!test.etroit || cadre.width <= fen.modelData.width), variante + " : lecteur mal disposé")) return
                if (banquise && !test.etroit) test.etroit = true
                else cliquer(replier)
            } else if (test.etape === 8) {
                const champ = chercher("nc-spotlight-champ"), applis = chercher("nc-lanceur-onglet-applis")
                const panneau = chercher("nc-spotlight-horizon")
                if (fen.lanceurPropre) {          // LanceurNord.qml : tout entier sur l'écran, pilule en bas comme en haut
                    if (!champ?.visible || !fen.couche?.height) return
                    const haut = fen.origineY + fen.couche.y
                    if (!verifier(haut >= 0 && haut + fen.couche.height <= fen.modelData.height, "le lanceur du thème sort de l’écran")) return
                } else {
                if (!champ?.visible || !applis?.visible) return
                const ecart = test.position(applis).y - test.position(champ).y
                if (!verifier(panneau?.visible && panneau.color.toString() === "#2e3440"
                              && test.yEcran(panneau) + panneau.height <= fen.modelData.height - fen.margeIle + 1
                              && (test.etroit ? ecart >= champ.height : Math.abs(ecart) < champ.height
                                  && test.position(applis).x >= test.position(champ).x + champ.width),
                              "le lanceur déborde ou ses onglets recouvrent la recherche")) return
                }
                if (test.etroit) { test.etroit = false; return }
                Etat.fermer()
                Reglages.valeurs = Object.assign({}, Reglages.valeurs, { ILE_BANDE: "oui" })
            } else if (test.etape === 9) {
                const bouton = element("ouvrir-notifications")
                if (fen.ouverte || !bouton?.visible || !cadre.auRepos) return
                if (!verifier(cadre.yEcran === fen.margeIle, "la bande en haut n’a pas récupéré la pilule")) return
                cliquer(bouton)
            } else if (test.etape === 10) {
                const liste = element("notifs-liste")
                if (!liste?.visible || !heure?.visible) return
                if (!verifier(test.yEcran(liste) > test.yEcran(heure) + heure.height, "la carte recouvre la bande en haut")) return
                cliquer(element("notifs-tout-effacer"))
                if (!verifier(Notifs.liste.length === 0, "effacement non appliqué")) return
                console.warn("NORD_OK"); Qt.quit(); return
            } else {
                if (fen.ouverte) return
                if (banquise) Etat.chercher("TEST")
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
    Timer { interval: 8500; running: true; onTriggered: verifier(false,
        "Nord bloqué : " + test.indice + "/" + test.etape + " · " + Etat.vueActive + " · " + prefs.message) }
}
'''
