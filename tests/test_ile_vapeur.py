"""Vapeur : variantes, actions et lanceur « Étagère de vidéoclub »."""
import os
import time
from pathlib import Path
import runpy
import shutil
import subprocess
import tempfile
import unittest

from tests import _ile_hors_ecran as H
from tests.test_refonte_ile_controle_reglages import ECHECS_QML, sans_couche


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class VapeurHorsEcran(unittest.TestCase):
    def test_variantes_et_etagere_de_videoclub(self):
        outil = runpy.run_path(str(H.REPO / "outils/rendu-ile.py"))
        with tempfile.TemporaryDirectory(prefix="nc-vapeur-") as dossier:
            root = Path(dossier)
            conf = root / "reglages.conf"
            conf.write_text("STYLE=vaporwave\nILE_ANIM_ECRANS=TEST:aucun\nILE_ANIM_VITESSE=50\nILE_RESUME_REVEIL=non\n")
            preparer = outil["preparer"]
            moteur = outil["essai"].__globals__
            moteur["FAUX_LECTEUR"] = moteur["FAUX_LECTEUR"].replace('trackTitle: "Midnight City"', 'trackTitle: ""')
            qml = preparer(root, "lecteur", conf, None)
            pid = os.getpid()
            (root / "run/nc-terminal").write_text(f"{pid}\n{int(time.time()) - 60}\n{pid}\nmake\n")
            panneau = qml / "PanneauControle.qml"
            panneau.write_text(sans_couche(panneau.read_text()))
            config = root / "home/.config"
            (config / "quickshell").mkdir()
            (config / "quickshell/nc-ile").symlink_to(qml)
            shell = qml / "test_vapeur.qml"
            shell.write_text(H.ENTETE + "import QtTest\nShellRoot {" + H.OUTILS + SCENARIO)
            env = outil["environnement"](root, root / "unused.png")
            env.update(XDG_CONFIG_HOME=str(config), NC_LANGUE="fr")
            r = subprocess.run(["qs", "--no-color", "-p", str(shell)], env=env, text=True,
                               capture_output=True, timeout=12)
            journal = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, journal)
            for erreur in ECHECS_QML:
                self.assertNotIn(erreur, journal)
            self.assertIn("VAPEUR_OK", journal)
            self.assertIn("ILE_VAPEUR_VARIANTE=arcade-flottante", (config / "nc/reglages.conf").read_text())


SCENARIO = r'''
    id: test
    readonly property var variantes: ["fenetre-vhs", "prisme-pastel", "arcade-flottante"]
    property int indice: 0
    property int etape: 0
    property bool etroit: false
    property point posHeure
    Ile { id: fen; visible: true; modelData: ({ name: "TEST", width: test.etroit ? 208 : 800, height: 720 }) }
    Parametres { id: prefs; ileOuverte: fen.ouverte }
    PanneauControle { id: centre; visible: Etat.controleOuvert; implicitWidth: 900; implicitHeight: 650 }
    TestCase { id: souris; when: false }
    Component.onCompleted: reglages()
    function reglages() { prefs.afficher("TEST"); prefs.allerSection("ile") }
    function chercher(nom) { return trouver(fen.contentItem, nom) }
    function lanceur() { return fen.couche?.children[0]?.item }
    function duTheme(nom) { return trouver(lanceur().presentation, nom) }      // le dessin commun, caché, a les mêmes noms
    // Premier élément visible dont un bord sort de l'écran, perspective comprise. La fenêtre du test garde sa largeur de
    // départ : l'écran étroit est la bande de modelData.width px en son milieu, où l'île se centre
    function deborde(item) {
        const gauche = (fen.contentItem.width - fen.modelData.width) / 2
        if (!item.visible || item.opacity === 0) return ""
        for (const [x, y] of [[0, 0], [item.width, 0], [0, item.height], [item.width, item.height]]) {
            const p = pos(item, x, y)
            if (p.x < gauche - .5 || p.x > gauche + fen.modelData.width + .5 || p.y < -.5 || p.y > fen.modelData.height + .5) return `${item} ${item.objectName} ${item.text ?? ""} ${p}`
        }
        for (const enfant of item.children) { const d = deborde(enfant); if (d) return d }
        return ""
    }
    function element(nom) { return chercher("nc-vapeur-" + nom) }
    function cliquer(item, fraction = .5) { souris.mouseClick(item, item.width * fraction, item.height / 2) }
    function pos(item, x = 0, y = 0) { return item.mapToItem(fen.contentItem, x, y) }
    Timer {
        interval: 45; running: true; repeat: true
        onTriggered: {
            const variante = test.variantes[test.indice], vhs = test.indice === 0, arcade = test.indice === 2
            const choix = trouver(prefs.contentItem, "nc-reglages-vaporwave-variante-" + variante)
            const capsule = element(variante), heure = element("heure"), replier = element("replier"), cadre = chercher("nc-ile-fond-compact")
            if (test.etape === 0) {
                if (!choix?.visible || prefs.enCours || !Terminal.enCours || !Notifs.pret) return
                if (vhs) {
                    if (!verifier(choix.actif && fen.variante === variante, "Fenêtre VHS par défaut")) return
                } else cliquer(choix)
            } else if (test.etape === 1) {
                if (prefs.enCours || !choix?.actif || !heure?.visible) return
                prefs.close()
                Notifs.heures = { 831: new Date(2026, 0, 1, 7, 19).getTime() }
                Notifs.revenues = [
                    { id: 831, synthetique: true, appName: "Agenda", summary: "Point d’équipe", body: "À 9 h", image: "", actions: [] },
                    { id: 832, synthetique: true, appName: "Signal", summary: "Message", body: "À 8 h", image: "", actions: [] }
                ]
            } else if (test.etape === 2) {
                const commande = element("commande")
                // Avec la commande active et sans musique, la forme sélectionnée doit être celle réellement cliquée.
                if (!cadre.auRepos || fen.variante !== variante) return
                if (!verifier(!Etat.aMusique && commande?.visible && commande.text === "make",
                    variante + " : capsule et commande doivent rester visibles pendant l’activité terminal")) return
                const surfaces = tous(fen.contentItem, "nc-vapeur-surface").filter(s => s.visible)
                const profil = element(vhs ? "decroche" : "trapeze")
                if (!verifier(arcade ? surfaces.length === 2
                    && Math.abs(pos(heure, heure.width / 2).x - 400) < 1
                    && pos(surfaces[1]).x > pos(surfaces[0], surfaces[0].width).x
                    : profil?.visible && surfaces.length === 0, variante + " : silhouette fermée")) return
                test.posHeure = pos(heure)
                cliquer(commande)
            } else if (test.etape === 3) {
                const fond = trouver(centre.contentItem, "nc-controle-fond")
                if (!fond?.visible) return
                if (!verifier(Etat.controleEcran === "TEST" && !fen.ouverte && !fen.recherche && Qt.colorEqual(fond.color, "#1a1033")
                    && Qt.colorEqual(fond.border.color, "#5a3a9a") && fond.radius === 14, "centre indépendant de l'île")) return
                Etat.fermerControle()
                Etat.fauxLecteur.trackTitle = "Midnight City"
                Etat.activiteType = ""  // Passer la bannière du nouveau morceau pour tester les raccourcis au repos.
                cliquer(element("ouvrir-notifications"))
            } else if (test.etape === 4) {
                const liste = element("notifs-liste"), horaire = element("notif-heure-831")
                if (!liste?.visible || !replier?.enabled) return
                if (!verifier(liste.count === 2 && horaire?.visible && horaire.text === "07:19", "notifications et heure réelle")) return
                if (!verifier(heure.visible === arcade && (!arcade ||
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
                    && Qt.colorEqual(lecture.contentItem.color, "#1a1033") && Qt.colorEqual(lecture.background.color, "#ff71ce")
                    && (pos(lecture).y < pos(barre).y) === (vhs && !test.etroit), variante + " : disposition du lecteur")) return
                if ((arcade || vhs) && !test.etroit) { test.etroit = true; return }
                cliquer(barre, .65)
                if (!verifier(Math.abs(Etat.lecteur.position / Etat.lecteur.length - .65) < .02, "lecture non déplacée")) return
                cliquer(replier)
            } else if (test.etape === 7) {
                if (fen.ouverte) return
                if (!arcade) {
                    Etat.fauxLecteur.trackTitle = ""; test.etroit = false; test.indice++; test.reglages(); test.etape = 0
                    return
                }
                fen.survolTenu = true
            } else if (test.etape === 8) {
                // Sans police d'icônes, leurs noms écrits remplissent les 208 px de l'écran étroit : plus de place pour la loupe
                test.etroit = false
                const loupe = chercher("nc-ile-loupe"), morceau = element("ouvrir-musique")
                if (!loupe?.visible) return
                if (!verifier(pos(morceau, morceau.width).x <= pos(loupe).x, "la loupe chevauche la musique")) return
                // Hors écran, le compositeur ne rend pas le clavier à l'île à la fermeture du Centre.
                fen.contentItem.Window.window.requestActivate()
                cliquer(loupe)
                if (!verifier(fen.recherche, "la loupe n'ouvre pas le lanceur")) return
            } else if (test.etape === 9) {
                if (!chercher("nc-spotlight-champ")?.activeFocus) return
                if (!verifier(lanceur()?.presentation, "le lanceur n'est pas celui du thème")) return
                for (const lettre of "fir") souris.keyClick(lettre)
            } else if (test.etape === 10) {
                const titre = duTheme("nc-spotlight-apercu-titre")
                if (lanceur().q !== "fir" || lanceur().resultats.length < 2 || !titre?.visible) return
                if (!verifier(titre.text === "Firefox", "jaquette de l'application choisie : " + titre.text)) return
                souris.keyClick(Qt.Key_Down)
                if (!verifier(titre.text === "Firmware", "la jaquette ne suit pas le clavier : " + titre.text)) return
                test.etroit = true
            } else if (test.etape === 11) {
                if (lanceur().place.width !== 208) return
                const perdu = deborde(fen.couche)
                if (!verifier(fen.couche.width > 150 && !perdu, "le lanceur sort de l'écran étroit : " + perdu)) return
                cliquer(duTheme("nc-lanceur-onglet-actions"))
                if (!verifier(lanceur().espace === "actions", "l'onglet Actions ne change pas d'espace")) return
                test.etroit = false
                Etat.fermer()
                fen.survolTenu = false
                Reglages.valeurs = Object.assign({}, Reglages.valeurs, { ILE_FORME: "point" })
            } else if (test.etape === 12) {
                if (!cadre.pointFerme || cadre.width !== 10 || cadre.height !== 10) return
                cliquer(cadre)
                if (!verifier(Etat.controleOuvert && !fen.recherche && !fen.ouverte,
                    "le clic sur la forme point doit aussi ouvrir le Centre")) return
                console.warn("VAPEUR_OK"); Qt.quit(); return
            }
            test.etape++
        }
    }
    Timer { interval: 8500; running: true; onTriggered: verifier(false,
        "Vapeur bloqué : " + test.indice + "/" + test.etape + " · " + Etat.vueActive + " · " + prefs.message
        + " · Spotlight " + fen.recherche + "/" + fen.fonduSpot + "/" + chercher("nc-spotlight-champ")?.activeFocus) }
}
'''
