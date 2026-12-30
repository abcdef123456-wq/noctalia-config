"""Apple : variantes choisies en fenêtre, cartes contextuelles et Spotlight sur deux largeurs."""
from pathlib import Path
import runpy
import shutil
import subprocess
import tempfile
import unittest

from tests import _ile_hors_ecran as H
from tests.test_refonte_ile_controle_reglages import ECHECS_QML


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class AppleHorsEcran(unittest.TestCase):
    def test_trois_variantes_et_lanceur(self):
        outil = runpy.run_path(str(H.REPO / "outils/rendu-ile.py"))
        with tempfile.TemporaryDirectory(prefix="nc-apple-") as dossier:
            root = Path(dossier)
            conf = root / "reglages.conf"
            conf.write_text("STYLE=apple\nILE_FORME=encoche\nILE_ANIM_ECRANS=TEST:aucun\nILE_RESUME_REVEIL=non\n")
            qml = outil["preparer"](root, "lecteur", conf, None)
            config = root / "home/.config"
            (config / "quickshell").mkdir()
            (config / "quickshell/nc-ile").symlink_to(qml)
            shell = qml / "test_apple.qml"
            shell.write_text(H.ENTETE + "import QtTest\nShellRoot {" + H.OUTILS + SCENARIO, encoding="utf-8")
            env = outil["environnement"](root, root / "unused.png")
            env.update(XDG_CONFIG_HOME=str(config), NC_LANGUE="fr")
            r = subprocess.run(["qs", "--no-color", "-p", str(shell)], env=env, text=True,
                               capture_output=True, timeout=12)
            journal = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, journal)
            for erreur in ECHECS_QML:
                self.assertNotIn(erreur, journal)
            self.assertIn("APPLE_OK", journal)
            self.assertIn("ILE_APPLE_VARIANTE=verre-double", (config / "nc/reglages.conf").read_text())


SCENARIO = r'''
    id: test
    readonly property var variantes: ["verre-continu", "encoche", "verre-double"]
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
    function element(nom) { return chercher("nc-apple-" + nom) }
    function cliquer(item, fraction = .5) { souris.mouseClick(item, item.width * fraction, item.height / 2) }
    function pos(item, x = 0, y = 0) { return item.mapToItem(fen.contentItem, x, y) }
    Timer {
        interval: 60; running: true; repeat: true
        onTriggered: {
            const variante = test.variantes[test.indice], encoche = variante === "encoche", doubleVerre = variante === "verre-double"
            const choix = trouver(prefs.contentItem, "nc-reglages-apple-variante-" + variante)
            const heure = element("heure"), replier = element("replier"), cadre = chercher("nc-ile-fond-compact")
            if (test.etape === 0) {
                if (!choix?.visible || prefs.enCours || !Etat.aMusique || !Notifs.pret) return
                if (test.indice === 0) {
                    if (!verifier(choix.actif && fen.variante === variante, "Verre continu n’est pas le choix par défaut")) return
                } else cliquer(choix)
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
                const surfaces = tous(fen.contentItem, "nc-apple-verre").filter(s => s.visible)
                const profil = element("profil-encoche")
                if (!verifier(surfaces.length === (encoche ? 0 : doubleVerre ? 2 : 1)
                    && (encoche ? profil?.visible && profil.y === 0 : surfaces[0].color.toString() === "#1c1c1e")
                    && (!doubleVerre || pos(surfaces[1]).x > pos(surfaces[0], surfaces[0].width).x), variante + " : silhouette fermée")) return
                test.posHeure = pos(heure)
                cliquer(bouton)
            } else if (test.etape === 3) {
                const liste = element("notifs-liste"), horaire = element("notif-heure-831")
                if (!liste?.visible || !replier?.enabled) return
                if (!verifier(liste.count === 2 && horaire?.visible && horaire.text === "07:19", "notifications et heure réelle")) return
                if (!verifier(heure.visible === doubleVerre && (!doubleVerre ||
                    (Math.abs(pos(heure).x - test.posHeure.x) <= 1 && pos(heure).y === test.posHeure.y &&
                     pos(liste).y > pos(heure, 0, heure.height).y && element(variante).zoneCarte.y > element(variante).hauteurRepos)),
                    "la carte ne doit pas recouvrir ou déplacer Verre double")) return
                cliquer(element("notifs-tout-lire"))
                if (!verifier(Notifs.nonLues === 0, "notifications non marquées")) return
                cliquer(element("notif-retirer-831"))
                if (!verifier(Notifs.liste.length === 1 && Notifs.liste[0].id === 832, "notification non retirée")) return
                cliquer(element("notifs-tout-effacer"))
                if (!verifier(Notifs.liste.length === 0, "notifications non effacées")) return
                cliquer(replier)
            } else if (test.etape === 4) {
                const morceau = element("ouvrir-musique")
                if (!morceau?.visible || fen.ouverte) return
                cliquer(morceau)
            } else if (test.etape === 5) {
                const titre = element("musique-titre"), lecture = element("transport-lecture"), barre = element("musique-progression")
                if (!titre?.visible || !replier?.enabled) return
                if (!verifier(titre.text === Etat.titre && barre?.fraction > 0 && lecture?.enabled && cadre.width <= fen.modelData.width
                    && (pos(lecture).y < pos(barre).y) === (encoche && !test.etroit), variante + " : disposition du lecteur")) return
                if (encoche && !test.etroit) { test.etroit = true; return }
                cliquer(barre, .65)
                if (!verifier(Math.abs(Etat.lecteur.position / Etat.lecteur.length - .65) < .02, "lecture non déplacée")) return
                cliquer(replier)
                test.etroit = false
            } else if (test.etape === 6) {
                if (fen.ouverte) return
                if (!doubleVerre) {
                    test.indice++
                    test.reglages()
                    test.etape = 0
                    return
                }
                fen.survolTenu = true
            } else if (test.etape === 7) {
                const loupe = chercher("nc-ile-loupe"), morceau = element("ouvrir-musique")
                if (!loupe?.visible) return
                if (!verifier(pos(morceau, morceau.width).x <= pos(loupe).x, "la loupe chevauche la musique")) return
                cliquer(loupe)
            } else if (test.etape === 8) {
                // La recherche dessinée par le thème (LanceurApple.qml) ; l'ancien fond d'aluminium reste caché
                const champ = chercher("nc-spotlight-champ"), applis = tous(fen.contentItem, "nc-lanceur-onglet-applis").find(o => o.visible)
                let lanceur = champ
                while (lanceur && lanceur.presentation === undefined) lanceur = lanceur.parent
                if (!applis || !lanceur?.presentation || lanceur.avancement < 1) return
                if (!verifier(!chercher("nc-spotlight-aluminium").visible && pos(applis).x >= pos(champ, champ.width).x
                    && Math.abs(pos(applis, 0, applis.height / 2).y - pos(champ, 0, champ.height / 2).y) < champ.height
                    && lanceur.presentation.largeurVoulue <= fen.modelData.width, "recherche : onglets mal disposés")) return
                if (!test.etroit) { test.etroit = true; return }
                cliquer(tous(fen.contentItem, "nc-lanceur-onglet-actions").find(o => o.visible))
                if (!verifier(lanceur.espace === "actions", "onglet Actions inaccessible")) return
                Etat.fermer()
                console.warn("APPLE_OK"); Qt.quit(); return
            }
            test.etape++
        }
    }
    Timer { interval: 8500; running: true; onTriggered: verifier(false,
        "Apple bloqué : " + test.indice + "/" + test.etape + " · " + Etat.vueActive + " · " + prefs.message) }
}
'''
