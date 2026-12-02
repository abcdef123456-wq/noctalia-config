"""Noctalia Config : variantes, palette relue et lanceur immobile pendant le fondu."""
from pathlib import Path
import runpy
import shutil
import subprocess
import tempfile
import unittest

from tests import _ile_hors_ecran as H
from tests.test_refonte_ile_controle_reglages import ECHECS_QML, sans_couche


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class NoctaliaHorsEcran(unittest.TestCase):
    def test_trois_variantes_palette_et_fondu(self):
        outil = runpy.run_path(str(H.REPO / "outils/rendu-ile.py"))
        with tempfile.TemporaryDirectory(prefix="nc-noctalia-") as dossier:
            root = Path(dossier)
            conf = root / "reglages.conf"
            conf.write_text("STYLE=noctalia\nILE_ANIM_ECRANS=TEST:aucun\nILE_ANIM_VITESSE=50\nILE_RESUME_REVEIL=non\n")
            qml = outil["preparer"](root, "lecteur", conf, None)
            panneau = qml / "PanneauControle.qml"
            panneau.write_text(sans_couche(panneau.read_text()))
            config = root / "home/.config"
            (config / "quickshell").mkdir()
            (config / "quickshell/nc-ile").symlink_to(qml)
            shell = qml / "test_noctalia.qml"
            shell.write_text(H.ENTETE + "import QtTest\nimport Quickshell.Io\nShellRoot {" + H.OUTILS + SCENARIO)
            env = outil["environnement"](root, root / "unused.png")
            env.update(XDG_CONFIG_HOME=str(config), NC_LANGUE="fr")
            r = subprocess.run(["qs", "--no-color", "-p", str(shell)], env=env, text=True,
                               capture_output=True, timeout=12)
            journal = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, journal)
            for erreur in ECHECS_QML:
                self.assertNotIn(erreur, journal)
            self.assertIn("NOCTALIA_OK", journal)
            self.assertIn("ILE_NOCTALIA_VARIANTE=satellites", (config / "nc/reglages.conf").read_text())


SCENARIO = r'''
    id: test
    readonly property var variantes: ["halo-adaptatif", "prisme-adaptatif", "satellites"]
    property int indice: 0
    property int etape: 0
    property bool etroit: false
    property point posHeure
    property rect placeSpot
    property bool fonduVu: false
    Ile { id: fen; visible: true; modelData: ({ name: "TEST", width: test.etroit ? 208 : 800, height: 720 }) }
    Parametres { id: prefs; ileOuverte: fen.ouverte }
    PanneauControle { id: centre; visible: Etat.controleOuvert; implicitWidth: 900; implicitHeight: 650 }
    TestCase { id: souris; when: false }
    Process {
        id: changerFond
        command: ["sh", "-c", "cd \"$HOME/.config/nc\" && printf '%s\\n' '" + JSON.stringify({
            sombre: false, fond: "#f6faf1", carte: "#e8efe2", gris4: "#859581", texte: "#192219",
            texteSec: "#435341", accent: "#285634", surAccent: "#ffffff"
        }) + "' > palette.tmp && mv palette.tmp palette-ile.json"]
    }
    Component.onCompleted: reglages()
    function reglages() { prefs.afficher("TEST"); prefs.allerSection("ile") }
    function chercher(nom) { return trouver(fen.contentItem, nom) }
    function element(nom) { return chercher("nc-noctalia-" + nom) }
    function cliquer(item, fraction = .5) { souris.mouseClick(item, item.width * fraction, item.height / 2) }
    function pos(item, x = 0, y = 0) { return item.mapToItem(fen.contentItem, x, y) }
    Timer {
        interval: 45; running: true; repeat: true
        onTriggered: {
            const variante = test.variantes[test.indice], prisme = test.indice === 1, satellites = test.indice === 2
            const choix = trouver(prefs.contentItem, "nc-reglages-noctalia-variante-" + variante)
            const capsule = element(variante), heure = element("heure"), replier = element("replier"), cadre = chercher("nc-ile-fond-compact")
            if (test.etape === 0) {
                if (!choix?.visible || prefs.enCours || !Etat.aMusique || !Notifs.pret) return
                if (test.indice === 0) {
                    if (!verifier(choix.actif && fen.variante === variante && prefs.accentReglages.toString() === "#bdc2ff", "Halo et palette de départ")) return
                    changerFond.running = true
                } else cliquer(choix)
            } else if (test.etape === 1) {
                if (prefs.enCours || !choix?.actif || !heure?.visible || !Qt.colorEqual(prefs.accentReglages, "#285634")) return
                prefs.close()
                Notifs.heures = { 831: new Date(2026, 0, 1, 7, 19).getTime() }
                Notifs.revenues = [
                    { id: 831, synthetique: true, appName: "Agenda", summary: "Point d’équipe", body: "À 9 h", image: "", actions: [] },
                    { id: 832, synthetique: true, appName: "Signal", summary: "Message", body: "À 8 h", image: "", actions: [] }
                ]
            } else if (test.etape === 2) {
                const bouton = element("ouvrir-notifications")
                if (!bouton?.visible || !cadre.auRepos) return
                const surfaces = tous(fen.contentItem, "nc-noctalia-surface").filter(s => s.visible)
                const profil = element("biseaux")
                if (!verifier(surfaces.length === (prisme ? 0 : satellites ? 2 : 1)
                    && (prisme ? profil?.visible && profil.angle > 0 : Qt.colorEqual(surfaces[0].color, "#f6faf1"))
                    && (!satellites || (Math.abs(pos(heure, heure.width / 2).x - 400) < 1
                        && pos(surfaces[1]).x > pos(surfaces[0], surfaces[0].width).x)), variante + " : silhouette fermée")) return
                test.posHeure = pos(heure)
                cliquer(heure)
            } else if (test.etape === 3) {
                const fond = trouver(centre.contentItem, "nc-controle-fond")
                if (!fond?.visible) return
                if (!verifier(Etat.controleEcran === "TEST" && !fen.ouverte && Qt.colorEqual(fond.color, "#f6faf1")
                    && Qt.colorEqual(fond.border.color, "#859581") && fond.radius === 18, "centre indépendant de l'île")) return
                Etat.fermerControle()
                cliquer(element("ouvrir-notifications"))
            } else if (test.etape === 4) {
                const liste = element("notifs-liste"), horaire = element("notif-heure-831")
                if (!liste?.visible || !replier?.enabled) return
                if (!verifier(liste.count === 2 && horaire?.visible && horaire.text === "07:19", "notifications et heure réelle")) return
                if (!verifier(heure.visible === satellites && (!satellites ||
                    (Math.abs(pos(heure).x - test.posHeure.x) < 1 && pos(heure).y === test.posHeure.y &&
                     pos(capsule.zoneCarte).y - pos(heure, 0, heure.height).y > 8)), "heure immobile et carte détachée")) return
                cliquer(element("notifs-tout-lire"))
                if (!verifier(Notifs.nonLues === 0, "notifications non marquées")) return
                cliquer(element("notif-retirer-831"))
                if (!verifier(Notifs.liste.length === 1 && Notifs.liste[0].id === 832, "notification non retirée")) return
                cliquer(element("notifs-tout-effacer"))
                if (!verifier(Notifs.liste.length === 0, "notifications non effacées")) return
                cliquer(replier)
            } else if (test.etape === 5) {
                const morceau = element("ouvrir-musique")
                if (!morceau?.visible || fen.ouverte) return
                cliquer(morceau)
            } else if (test.etape === 6) {
                const titre = element("musique-titre"), lecture = element("transport-lecture"), barre = element("musique-progression")
                if (!titre?.visible || !replier?.enabled) return
                if (!verifier(titre.text === Etat.titre && barre?.fraction > 0 && lecture?.enabled && cadre.width <= fen.modelData.width
                    && Qt.colorEqual(lecture.contentItem.color, "#ffffff") && Qt.colorEqual(lecture.background.color, "#285634")
                    && (pos(lecture).y < pos(barre).y) === (satellites && !test.etroit), variante + " : disposition du lecteur")) return
                if (satellites && !test.etroit) { test.etroit = true; return }
                cliquer(barre, .65)
                if (!verifier(Math.abs(Etat.lecteur.position / Etat.lecteur.length - .65) < .02, "lecture non déplacée")) return
                cliquer(replier)
            } else if (test.etape === 7) {
                if (fen.ouverte) return
                if (!satellites) {
                    test.indice++; test.reglages(); test.etape = 0
                    return
                }
                fen.survolTenu = true
            } else if (test.etape === 8) {
                const loupe = chercher("nc-ile-loupe"), morceau = element("ouvrir-musique")
                if (!loupe?.visible) return
                if (!verifier(pos(morceau, morceau.width).x <= pos(loupe).x, "la loupe chevauche la musique")) return
                // Hors écran, le compositeur ne rend pas le clavier à l'île à la fermeture du Centre.
                fen.contentItem.Window.window.requestActivate()
                Reglages.valeurs = Object.assign({}, Reglages.valeurs, { ILE_ANIM_ECRANS: "TEST:doux" })
                cliquer(loupe)
                if (!verifier(fen.recherche && fen.fonduSpot < 1, "le lanceur n'a pas démarré par un fondu")) return
                test.placeSpot = Qt.rect(cadre.xEcran, cadre.yEcran, cadre.width, cadre.height)
            } else if (test.etape === 9) {
                const fond = chercher("nc-spotlight-profil-origine"), champ = chercher("nc-spotlight-champ")
                if (!fond?.visible) return
                if (fond.parent.opacity > .01 && fond.parent.opacity < 1) test.fonduVu = true
                if (!verifier(fond.parent.scale === 1 && pos(fond).x === pos(cadre).x && pos(fond).y === pos(cadre).y
                    && cadre.xEcran === test.placeSpot.x && cadre.yEcran === test.placeSpot.y && cadre.width === test.placeSpot.width
                    && cadre.height === test.placeSpot.height && cadre.width === 208, "le lanceur a glissé ou changé de taille")) return
                if (fen.fonduSpot < 1 || !champ?.activeFocus) return
                if (!verifier(test.fonduVu && Qt.colorEqual(fond.color, "#f6faf1") && Qt.colorEqual(champ.color, "#192219"),
                    "fondu ou palette du lanceur")) return
                cliquer(chercher("nc-lanceur-onglet-actions"))
                if (!verifier(fond.parent.espace === "actions", "onglet Actions inaccessible")) return
                Etat.fermer()
                console.warn("NOCTALIA_OK"); Qt.quit(); return
            }
            test.etape++
        }
    }
    Timer { interval: 8500; running: true; onTriggered: verifier(false,
        "Noctalia bloqué : " + test.indice + "/" + test.etape + " · " + Etat.vueActive + " · " + prefs.message
        + " · Spotlight " + fen.recherche + "/" + fen.fonduSpot + "/" + chercher("nc-spotlight-champ")?.activeFocus) }
}
'''
