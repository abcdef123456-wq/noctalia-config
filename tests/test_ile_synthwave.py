"""Synthwave : variantes, cartes et arrivée du lanceur sur un écran étroit."""
import os
from pathlib import Path
import runpy
import shutil
import subprocess
import tempfile
import time
import unittest

from tests import _ile_hors_ecran as H
from tests.test_refonte_ile_controle_reglages import ECHECS_QML, sans_couche


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class SynthwaveHorsEcran(unittest.TestCase):
    def test_variantes_et_point_de_fuite(self):
        outil = runpy.run_path(str(H.REPO / "outils/rendu-ile.py"))
        with tempfile.TemporaryDirectory(prefix="nc-synthwave-") as dossier:
            root = Path(dossier)
            conf = root / "reglages.conf"
            conf.write_text("STYLE=synthwave\nILE_ANIM_ECRANS=TEST:aucun\nILE_ANIM_VITESSE=50\nILE_RESUME_REVEIL=non\n")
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
            shell = qml / "test_synthwave.qml"
            shell.write_text(H.ENTETE + "import QtTest\nShellRoot {" + H.OUTILS + SCENARIO)
            env = outil["environnement"](root, root / "unused.png")
            env.update(XDG_CONFIG_HOME=str(config), NC_LANGUE="fr")
            r = subprocess.run(["qs", "--no-color", "-p", str(shell)], env=env, text=True,
                               capture_output=True, timeout=12)
            journal = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, journal)
            for erreur in ECHECS_QML:
                self.assertNotIn(erreur, journal)
            self.assertIn("SYNTHWAVE_OK", journal)
            self.assertIn("ILE_SYNTHWAVE_VARIANTE=echo-rose", (config / "nc/reglages.conf").read_text())


SCENARIO = r'''
    id: test
    readonly property var variantes: ["horizon-84", "grille-magnetique", "echo-rose"]
    property int indice: 0
    property int etape: 0
    property bool etroit: false
    property bool basse: false
    property bool entreeVue: false
    property real basRepos: 0
    property int hauteurFenetre: 0
    Ile {
        id: fen
        visible: true
        modelData: ({ name: "TEST", width: test.etroit ? 208 : 800, height: test.basse ? 150 : 720 })
    }
    Parametres { id: prefs; ileOuverte: fen.ouverte }
    PanneauControle { id: centre; visible: Etat.controleOuvert; implicitWidth: 900; implicitHeight: 650 }
    TestCase { id: souris; when: false }
    Component.onCompleted: reglages()
    function reglages() { prefs.afficher("TEST"); prefs.allerSection("ile") }
    function chercher(nom) { return trouver(fen.contentItem, nom) }
    function element(nom) { return chercher("nc-synthwave-" + nom) }
    function cliquer(item, fraction = .5) { souris.mouseClick(item, item.width * fraction, item.height / 2) }
    function yEcran(item, y = 0) { return item.mapToItem(fen.contentItem, 0, y).y + fen.origineY }
    function modifier(cle, valeur) { Reglages.valeurs = Object.assign({}, Reglages.valeurs, { [cle]: valeur }) }
    function gardeBordIle(cadre) { return cadre.yEcran + cadre.height === basRepos }
    Timer {
        interval: 35; running: true; repeat: true
        onTriggered: {
            const variante = variantes[indice], horizon = indice === 0, grille = indice === 1, echo = indice === 2
            const choix = trouver(prefs.contentItem, "nc-reglages-synthwave-variante-" + variante)
            const capsule = element(variante), heure = element("heure"), cadre = chercher("nc-ile-fond-compact")
            if (etape === 0) {
                if (!choix?.visible || prefs.enCours || !Terminal.enCours || !Notifs.pret) return
                if (horizon && !verifier(choix.actif, "Horizon 84 doit être le choix par défaut")) return
                if (!horizon) cliquer(choix)
            } else if (etape === 1) {
                if (prefs.enCours || !choix?.actif || !heure?.visible) return
                prefs.close()
                Notifs.heures = { 831: new Date(2026, 0, 1, 7, 19).getTime() }
                Notifs.revenues = [
                    { id: 831, synthetique: true, appName: "Agenda", summary: "Point d’équipe", body: "À 9 h", image: "", actions: [] },
                    { id: 832, synthetique: true, appName: "Signal", summary: "Message", body: "À 8 h", image: "", actions: [] }
                ]
            } else if (etape === 2) {
                if (!cadre.auRepos || fen.variante !== variante) return
                const commande = element("commande")
                basRepos = cadre.yEcran + cadre.height
                if (!verifier(!Etat.aMusique && commande?.visible && commande.text === "make" && basRepos === 720 - fen.margeIle
                    && (echo ? capsule.zoneContexte && capsule.zoneContexte.x > capsule.zonePrincipale.width
                        : element(horizon ? "trapeze" : "grille")?.visible), variante + " : silhouette avec commande active en bas de l’écran")) return
                cliquer(commande)
            } else if (etape === 3) {
                const fond = trouver(centre.contentItem, "nc-controle-fond")
                if (!fond?.visible) return
                if (!verifier(Etat.controleEcran === "TEST" && !fen.ouverte && !fen.recherche && Qt.colorEqual(fond.color, "#241b2f")
                    && Qt.colorEqual(fond.border.color, "#495495") && fond.radius === 12, "Centre indépendant de l'île")) return
                Etat.fermerControle()
                Etat.fauxLecteur.trackTitle = "Midnight City"
                Etat.activiteType = ""
                cliquer(element("ouvrir-notifications"))
            } else if (etape === 4) {
                const liste = element("notifs-liste"), horaire = element("notif-heure-831")
                if (!liste?.visible || !element("replier")?.enabled) return
                if (!verifier(liste.count === 2 && horaire?.text === "07:19" && heure.visible === echo
                    && (!echo || (yEcran(capsule.zonePrincipale, capsule.zonePrincipale.height) === basRepos
                        && yEcran(capsule.zoneCarte, capsule.zoneCarte.height) + 6 === yEcran(capsule.zonePrincipale))),
                    variante + " : heure de réception et carte au-dessus des capsules")) return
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
                if (!verifier(titre.text === "Midnight City" && barre.fraction > 0 && lecture.enabled && cadre.width <= fen.modelData.width
                    && (yEcran(lecture) < yEcran(barre)) === (echo && !etroit) && element("musique-segments").visible === grille,
                    variante + " : disposition musicale")) return
                if (echo && !etroit) { etroit = true; return }
                cliquer(barre, .65)
                if (!verifier(Math.abs(Etat.lecteur.position / Etat.lecteur.length - .65) < .02, "lecture non déplacée")) return
                cliquer(element("replier"))
            } else if (etape === 7) {
                if (fen.ouverte) return
                if (!echo) {
                    Etat.fauxLecteur.trackTitle = ""; indice++; reglages(); etape = 0; return
                }
                modifier("ILE_BANDE", "oui")
                cliquer(element("ouvrir-musique"))
            } else if (etape === 8) {
                if (!capsule.zoneCarte?.visible) return
                const ecart = yEcran(capsule.zoneCarte) - yEcran(capsule.zonePrincipale, capsule.zonePrincipale.height)
                if (!verifier(!fen.basAtlas && Math.abs(ecart - 6) < .1, "en mode bande la carte doit s'ouvrir sous l’île")) return
                cliquer(element("replier"))
                modifier("ILE_BANDE", "non")
                fen.survolTenu = true
            } else if (etape === 9) {
                const loupe = chercher("nc-ile-loupe")
                if (!loupe?.visible) return
                fen.contentItem.Window.window.requestActivate()
                modifier("ILE_ANIM_ECRANS", "TEST:doux")
                cliquer(loupe)
                if (!verifier(fen.recherche && fen.fonduSpot < 1, "la loupe n'a pas démarré le point de fuite")) return
            } else if (etape === 10) {
                const fond = chercher("nc-spotlight-point-de-fuite"), champ = chercher("nc-spotlight-champ")
                if (!fond?.visible) return
                const panneau = fond.parent
                if (panneau.scale > .48 && panneau.scale < 1 && panneau.transform[0].y < 0) entreeVue = true
                if (!verifier(panneau.opacity === 1 && cadre.color.a === 0 && fond.width === 208,
                    "le lanceur est opaque, sans débordement en largeur")) return
                if (fen.fonduSpot < 1 || !champ?.activeFocus) return
                if (!verifier(entreeVue && panneau.scale === 1 && panneau.transform[0].y === 0, "le lanceur ne s’est pas rapproché")) return
                if (!verifier(gardeBordIle(cadre), "Point de fuite doit s’ouvrir à la place de l’île basse")) return
                champ.text = "fir"
            } else if (etape === 11) {
                const panneau = chercher("nc-spotlight-point-de-fuite")?.parent
                if (!panneau || panneau.resultats.length < 2) return
                if (!verifier(panneau.resultats[0].titre === "Firefox" && gardeBordIle(cadre),
                    "les résultats agrandissent le lanceur sans déplacer son bord inférieur")) return
                souris.keyClick(Qt.Key_Down)
                if (!verifier(panneau.sel === 1, "navigation dans les résultats")) return
                hauteurFenetre = fen.contentItem.Window.window.height
                basse = true
                // Le rendu hors écran ne dispose pas du redimensionnement de la couche Wayland.
                fen.contentItem.Window.window.height = fen.modelData.height
            } else if (etape === 12) {
                const panneau = chercher("nc-spotlight-point-de-fuite")?.parent
                if (fen.height !== fen.modelData.height) return
                if (!verifier(panneau.resultats.length >= 2 && cadre.yEcran >= fen.margeIle
                    && cadre.yEcran + cadre.height === fen.modelData.height - fen.margeIle,
                    "sur un écran bas, les résultats restent à l’écran et le lanceur reste ancré en bas")) return
                Etat.fermer()
                fen.contentItem.Window.window.height = hauteurFenetre
                basse = false
                etroit = false
                modifier("ILE_ANIM_ECRANS", "TEST:aucun")
                Etat.chercher("TEST")
            } else if (etape === 13) {
                const panneau = chercher("nc-spotlight-point-de-fuite")?.parent
                if (fen.height !== hauteurFenetre || !panneau?.visible) return
                if (!verifier(fen.fonduSpot === 1 && panneau.scale === 1 && gardeBordIle(cadre)
                    && cadre.xEcran + cadre.width / 2 === 400, "sans animation le lanceur s’ouvre au même endroit, centré")) return
                Etat.fermer()
                fen.survolTenu = false
                modifier("ILE_BANDE", "oui")
            } else if (etape === 14) {
                if (!cadre.auRepos || !heure?.visible) return
                const hautIle = cadre.yEcran
                Etat.chercher("TEST")
                if (!verifier(cadre.yEcran === hautIle && cadre.xEcran + cadre.width / 2 === 400,
                    "en mode bande le lanceur doit remplacer l’île haute sans décalage")) return
                Etat.fermer()
                modifier("ILE_BANDE", "non")
                modifier("ILE_FORME", "point")
            } else if (etape === 15) {
                if (!cadre.pointFerme || cadre.width !== 10 || cadre.height !== 10) return
                cliquer(cadre)
                if (!verifier(Etat.controleOuvert && !fen.ouverte && !fen.recherche, "le point doit ouvrir le Centre")) return
                console.warn("SYNTHWAVE_OK"); Qt.quit(); return
            }
            etape++
        }
    }
    Timer { interval: 8500; running: true; onTriggered: verifier(false,
        "Synthwave bloqué : " + indice + "/" + etape + " · " + Etat.vueActive + " · " + prefs.message) }
}
'''
