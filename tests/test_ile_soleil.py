"""Soleil : choix réels, cartes et Plan de coupe ancré à l'île."""
import os
import runpy
import shutil
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

from tests import _ile_hors_ecran as H
from tests.test_refonte_ile_controle_reglages import ECHECS_QML, sans_couche


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class SoleilHorsEcran(unittest.TestCase):
    def test_variantes_et_plan_de_coupe(self):
        outil = runpy.run_path(str(H.REPO / "outils/rendu-ile.py"))
        with tempfile.TemporaryDirectory(prefix="nc-soleil-") as dossier:
            root = Path(dossier)
            conf = root / "reglages.conf"
            conf.write_text("STYLE=solarized-clair\nILE_ANIM_ECRANS=TEST:aucun\nILE_ANIM_VITESSE=50\n"
                            "ILE_BANDE=non\nILE_Y=14\nILE_RESUME_REVEIL=non\n")
            moteur = outil["essai"].__globals__
            moteur["FAUX_LECTEUR"] = moteur["FAUX_LECTEUR"].replace('trackTitle: "Midnight City"', 'trackTitle: ""')
            qml = outil["preparer"](root, "lecteur", conf, None)
            pid = os.getpid()
            (root / "run/nc-terminal").write_text(f"{pid}\n{int(time.time()) - 60}\n{pid}\nmake\n")
            panneau = qml / "PanneauControle.qml"
            panneau.write_text(sans_couche(panneau.read_text()))
            config = root / "home/.config"
            (config / "quickshell").mkdir()
            (config / "quickshell/nc-ile").symlink_to(qml)
            shell = qml / "test_soleil.qml"
            shell.write_text(H.ENTETE + "import QtTest\nShellRoot {" + H.OUTILS + SCENARIO)
            env = outil["environnement"](root, root / "unused.png")
            env.update(XDG_CONFIG_HOME=str(config), NC_LANGUE="fr")
            r = subprocess.run(["qs", "--no-color", "-p", str(shell)], env=env, text=True,
                               capture_output=True, timeout=12)
            journal = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, journal)
            for erreur in ECHECS_QML:
                self.assertNotIn(erreur, journal)
            self.assertIn("SOLEIL_OK", journal)
            self.assertIn("ILE_SOLEIL_VARIANTE=heliographe", (config / "nc/reglages.conf").read_text())


SCENARIO = r'''
    id: test
    readonly property var variantes: ["papier-millimetre", "table-solaire", "heliographe"]
    property int indice: 0
    property int etape: 0
    property bool etroit: false
    property bool repereVu: false
    property real hautRepos: 0
    Ile {
        id: fen
        visible: true
        modelData: ({ name: "TEST", width: test.etroit ? 208 : 800, height: test.etroit ? 150 : 720 })
    }
    Parametres { id: prefs; ileOuverte: fen.ouverte }
    PanneauControle { id: centre; visible: Etat.controleOuvert; implicitWidth: 900; implicitHeight: 650 }
    TestCase { id: souris; when: false }
    Component.onCompleted: reglages()
    function reglages() { prefs.afficher("TEST"); prefs.allerSection("ile") }
    function chercher(nom) { return trouver(fen.contentItem, nom) }
    function element(nom) { return chercher("nc-soleil-" + nom) }
    function cliquer(item, fraction = .5) { souris.mouseClick(item, item.width * fraction, item.height / 2) }
    function yEcran(item, y = 0) { return item.mapToItem(fen.contentItem, 0, y).y }
    function modifier(cle, valeur) { Reglages.valeurs = Object.assign({}, Reglages.valeurs, { [cle]: valeur }) }
    Timer {
        interval: 35; running: true; repeat: true
        onTriggered: {
            const variante = variantes[indice], papier = indice === 0, table = indice === 1, helio = indice === 2
            const choix = trouver(prefs.contentItem, "nc-reglages-solarized-clair-variante-" + variante)
            const capsule = element(variante), heure = element("heure"), cadre = chercher("nc-ile-fond-compact")
            if (etape === 0) {
                if (!choix?.visible || prefs.enCours || !Terminal.enCours || !Notifs.pret) return
                if (papier && !verifier(choix.actif, "Papier millimétré doit être le choix par défaut")) return
                if (!papier) cliquer(choix)
            } else if (etape === 1) {
                if (prefs.enCours || !choix?.actif || !heure?.visible) return
                prefs.close()
                Notifs.heures = { 831: new Date(2026, 0, 1, 7, 19).getTime() }
                Notifs.revenues = [
                    { id: 831, synthetique: true, appName: "Agenda", summary: "Point d’équipe", body: "À 9 h", image: "", actions: [] },
                    { id: 832, synthetique: true, appName: "Signal", summary: "Message", body: "À 8 h", image: "", actions: [] }
                ]
            } else if (etape === 2) {
                if (!cadre.auRepos || !capsule) return
                const commande = element("commande")
                hautRepos = cadre.yEcran
                if (!verifier(!Etat.aMusique && commande?.visible && commande.text === "make" && hautRepos === 14
                    && (helio ? capsule.zoneContexte && capsule.zoneContexte.x > capsule.zonePrincipale.width
                        : element(papier ? "cadre-millimetre" : "cadre-table")?.visible), variante + " : silhouette avec commande active")) return
                cliquer(commande)
            } else if (etape === 3) {
                const fond = trouver(centre.contentItem, "nc-controle-fond")
                if (!fond?.visible) return
                if (!verifier(Etat.controleEcran === "TEST" && !fen.ouverte && !fen.recherche && Qt.colorEqual(fond.color, "#fdf6e3")
                    && Qt.colorEqual(fond.border.color, "#93a1a1"), "Centre indépendant de l'île")) return
                Etat.fermerControle()
                Etat.fauxLecteur.trackTitle = "Clair de lune"
                Etat.activiteType = ""
                cliquer(element("ouvrir-notifications"))
            } else if (etape === 4) {
                const liste = element("notifs-liste"), horaire = element("notif-heure-831")
                if (!liste?.visible || !element("replier")?.enabled) return
                if (!verifier(liste.count === 2 && horaire?.text === "07:19" && heure.visible === helio
                    && (!helio || (yEcran(capsule.zonePrincipale) === hautRepos
                        && yEcran(capsule.zoneCarte) - yEcran(capsule.zonePrincipale, capsule.zonePrincipale.height) === 6)),
                    variante + " : heure de réception et carte sous les capsules")) return
                cliquer(element("notifs-tout-lire"))
                if (!verifier(Notifs.nonLues === 0, "notifications non marquées")) return
                cliquer(element("notif-retirer-831"))
                if (!verifier(Notifs.liste.length === 1 && Notifs.liste[0].id === 832, "notification non retirée")) return
                cliquer(element("replier"))
            } else if (etape === 5) {
                const morceau = element("ouvrir-musique")
                if (!morceau?.visible || fen.ouverte) return
                cliquer(morceau)
            } else if (etape === 6) {
                const titre = element("musique-titre"), lecture = element("transport-lecture"), barre = element("musique-progression")
                if (!titre?.visible || !element("replier")?.enabled) return
                if (!verifier(titre.text === "Clair de lune" && barre.fraction > 0 && lecture.enabled && cadre.width <= fen.modelData.width
                    && (yEcran(lecture) < yEcran(barre)) === (table && !etroit) && element("musique-segments").visible === papier,
                    variante + " : disposition musicale")) return
                if (table && !etroit) { etroit = true; return }
                cliquer(barre, .65)
                if (!verifier(Math.abs(Etat.lecteur.position / Etat.lecteur.length - .65) < .02, "lecture non déplacée")) return
                cliquer(element("replier"))
            } else if (etape === 7) {
                if (fen.ouverte) return
                if (!helio) {
                    etroit = false; Etat.fauxLecteur.trackTitle = ""; indice++; reglages(); etape = 0; return
                }
                fen.survolTenu = true
                fen.contentItem.Window.window.requestActivate()
            } else if (etape === 8) {
                const loupe = chercher("nc-ile-loupe")
                if (!loupe?.visible) return
                PetalePanneaux.enPanne = Couleurs.themeActif      // dessin commun, qui sert si LanceurSolarizedClair ne charge pas
                modifier("ILE_ANIM_ECRANS", "TEST:doux")
                cliquer(loupe)
                if (!verifier(fen.recherche && fen.fonduSpot < 1, "la loupe n'a pas démarré Plan de coupe")) return
            } else if (etape === 9) {
                const trace = chercher("nc-spotlight-trace-plan-de-coupe"), champ = chercher("nc-spotlight-champ")
                if (trace?.visible && trace.distance > 0 && champ?.parent.parent.opacity === 0) repereVu = true
                if (fen.fonduSpot < 1 || !champ?.activeFocus) return
                const fond = chercher("nc-spotlight-plan-de-coupe")
                if (!verifier(repereVu && !trace && fond?.visible && Qt.colorEqual(fond.color, "#fdf6e3")
                    && cadre.yEcran === hautRepos && cadre.xEcran + cadre.width / 2 === 400,
                    "le cadre doit être tracé avant le remplissage, à l’emplacement de l’île")) return
                souris.keyClick(Qt.Key_F); souris.keyClick(Qt.Key_I); souris.keyClick(Qt.Key_R)
                if (!verifier(champ.text === "fir", "le lanceur ne prend pas la saisie")) return
            } else if (etape === 10) {
                const panneau = chercher("nc-spotlight-plan-de-coupe")?.parent
                if (!panneau || panneau.resultats.length < 2) return
                souris.keyClick(Qt.Key_Down)
                if (!verifier(panneau.resultats[0].titre === "Firefox" && panneau.sel === 1 && cadre.yEcran === hautRepos,
                    "les résultats restent ancrés et accessibles au clavier")) return
                souris.keyClick(Qt.Key_Escape)
                if (!verifier(!fen.recherche, "Échap ne referme pas la recherche")) return
                etroit = true
                modifier("ILE_BANDE", "oui")
                modifier("ILE_ANIM_ECRANS", "TEST:aucun")
                fen.survolTenu = false
                // Le rendu hors écran ne dispose pas du redimensionnement de la couche Wayland.
                fen.contentItem.Window.window.height = fen.modelData.height
            } else if (etape === 11) {
                if (!cadre.auRepos || !heure?.visible || fen.height !== 150) return
                hautRepos = cadre.yEcran
                Etat.chercher("TEST")
                const champ = chercher("nc-spotlight-champ")
                if (!verifier(hautRepos === 6 && champ, "ancrage de l'île en mode bande")) return
                champ.text = "fir"
            } else if (etape === 12) {
                const panneau = chercher("nc-spotlight-plan-de-coupe")?.parent
                if (!panneau || panneau.resultats.length < 2) return
                if (!verifier(fen.fonduSpot === 1 && panneau.opacity === 1 && cadre.yEcran === hautRepos
                    && cadre.width === 208 && cadre.yEcran + cadre.height <= fen.modelData.height - 6,
                    "sur un petit écran en mode bande, le lanceur doit remplacer l’île sans déborder ni s’animer")) return
                Etat.fermer()
                modifier("ILE_FORME", "point")
            } else if (etape === 13) {
                if (!cadre.pointFerme || cadre.width !== 10 || cadre.height !== 10) return
                cliquer(cadre)
                if (!verifier(Etat.controleOuvert && !fen.ouverte && !fen.recherche, "le point doit ouvrir le Centre")) return
                console.warn("SOLEIL_OK"); Qt.quit(); return
            }
            etape++
        }
    }
    Timer { interval: 8500; running: true; onTriggered: verifier(false,
        "Soleil bloqué : " + indice + "/" + etape + " · " + Etat.vueActive + " · " + prefs.message) }
}
'''
