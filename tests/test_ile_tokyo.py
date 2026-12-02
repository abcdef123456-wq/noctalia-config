"""Tokyo Night : réglages, activité terminal, cartes et arrivée de l’enseigne."""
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
class TokyoHorsEcran(unittest.TestCase):
    def test_variantes_et_enseigne_de_ruelle(self):
        outil = runpy.run_path(str(H.REPO / "outils/rendu-ile.py"))
        with tempfile.TemporaryDirectory(prefix="nc-tokyo-") as dossier:
            root = Path(dossier)
            conf = root / "reglages.conf"
            conf.write_text("STYLE=tokyo\nILE_ANIM_ECRANS=TEST:aucun\nILE_ANIM_VITESSE=50\nILE_RESUME_REVEIL=non\n")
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
            shell = qml / "test_tokyo.qml"
            shell.write_text(H.ENTETE + "import QtTest\nShellRoot {" + H.OUTILS + SCENARIO)
            env = outil["environnement"](root, root / "unused.png")
            env.update(XDG_CONFIG_HOME=str(config), NC_LANGUE="fr")
            r = subprocess.run(["qs", "--no-color", "-p", str(shell)], env=env, text=True,
                               capture_output=True, timeout=12)
            journal = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, journal)
            for erreur in ECHECS_QML:
                self.assertNotIn(erreur, journal)
            self.assertIn("TOKYO_OK", journal)
            self.assertIn("ILE_TOKYO_VARIANTE=panneau-de-ligne", (config / "nc/reglages.conf").read_text())


SCENARIO = r'''
    id: test
    readonly property var variantes: ["quai-de-nuit", "ticket-shinjuku", "panneau-de-ligne"]
    property int indice: 0
    property int etape: 0
    property bool etroit: false
    property point posHeure
    property point posCadre
    property bool entreeVue: false
    Ile { id: fen; visible: true; modelData: ({ name: "TEST", width: test.etroit ? 208 : 800, height: 720 }) }
    Parametres { id: prefs; ileOuverte: fen.ouverte }
    PanneauControle { id: centre; visible: Etat.controleOuvert; implicitWidth: 900; implicitHeight: 650 }
    TestCase { id: souris; when: false }
    Component.onCompleted: reglages()
    function reglages() { prefs.afficher("TEST"); prefs.allerSection("ile") }
    function chercher(nom) { return trouver(fen.contentItem, nom) }
    function element(nom) { return chercher("nc-tokyo-" + nom) }
    function cliquer(item, fraction = .5) { souris.mouseClick(item, item.width * fraction, item.height / 2) }
    function pos(item, x = 0, y = 0) { return item.mapToItem(fen.contentItem, x, y) }
    Timer {
        interval: 35; running: true; repeat: true
        onTriggered: {
            const variante = variantes[indice], quai = indice === 0, ticket = indice === 1, ligne = indice === 2
            const choix = trouver(prefs.contentItem, "nc-reglages-tokyo-variante-" + variante)
            const capsule = element(variante), heure = element("heure"), cadre = chercher("nc-ile-fond-compact")
            if (etape === 0) {
                if (!choix?.visible || prefs.enCours || !Terminal.enCours || !Notifs.pret) return
                if (quai && !verifier(choix.actif, "Quai de nuit doit être le choix par défaut")) return
                if (!quai) cliquer(choix)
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
                if (!verifier(!Etat.aMusique && commande?.visible && commande.text === "make" &&
                    (ligne ? capsule.zoneContexte && pos(capsule.zoneContexte).x > pos(capsule.zonePrincipale, capsule.zonePrincipale.width).x
                        && Math.abs(pos(heure, heure.width / 2).x - 400) < 1 : element(quai ? "toit" : "decoupe")?.visible),
                    variante + " : silhouette et commande active")) return
                posHeure = pos(heure)
                cliquer(commande)
            } else if (etape === 3) {
                const fond = trouver(centre.contentItem, "nc-controle-fond")
                if (!fond?.visible) return
                if (!verifier(Etat.controleEcran === "TEST" && !fen.ouverte && !fen.recherche && Qt.colorEqual(fond.color, "#1a1b26")
                    && Qt.colorEqual(fond.border.color, "#353d57") && fond.radius === 9, "Centre indépendant de l'île")) return
                Etat.fermerControle()
                Etat.fauxLecteur.trackTitle = "Midnight City"
                Etat.activiteType = ""
                cliquer(element("ouvrir-notifications"))
            } else if (etape === 4) {
                const liste = element("notifs-liste"), horaire = element("notif-heure-831")
                if (!liste?.visible || !element("replier")?.enabled) return
                if (!verifier(liste.count === 2 && horaire?.text === "07:19" && heure.visible === ligne &&
                    (!ligne || (Math.abs(pos(heure).x - posHeure.x) < 1 && pos(heure).y === posHeure.y &&
                     pos(capsule.zoneCarte).y === pos(capsule.zonePrincipale, 0, capsule.zonePrincipale.height).y + 8)),
                    variante + " : heure de réception et position de la carte")) return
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
                    && (pos(lecture).y < pos(barre).y) === (ticket && !etroit) && element("musique-segments").visible === ligne,
                    variante + " : disposition musicale")) return
                if (!quai && !etroit) { etroit = true; return }
                cliquer(barre, .65)
                if (!verifier(Math.abs(Etat.lecteur.position / Etat.lecteur.length - .65) < .02, "lecture non déplacée")) return
                cliquer(element("replier"))
            } else if (etape === 7) {
                if (fen.ouverte) return
                if (!ligne) {
                    Etat.fauxLecteur.trackTitle = ""; etroit = false; indice++; reglages(); etape = 0; return
                }
                fen.survolTenu = true
            } else if (etape === 8) {
                const loupe = chercher("nc-ile-loupe")
                if (!loupe?.visible) return
                fen.contentItem.Window.window.requestActivate()
                Reglages.valeurs = Object.assign({}, Reglages.valeurs, { ILE_ANIM_ECRANS: "TEST:doux" })
                cliquer(loupe)
                if (!verifier(fen.recherche && fen.fonduSpot < 1, "la loupe n'a pas démarré le glissement")) return
                posCadre = Qt.point(cadre.xEcran, cadre.yEcran)
            } else if (etape === 9) {
                const fond = chercher("nc-spotlight-enseigne"), champ = chercher("nc-spotlight-champ")
                if (!fond?.visible) return
                const entree = pos(fond).x - pos(cadre).x
                if (entree > 1 && entree < cadre.width - 1) entreeVue = true
                if (!verifier(fond.parent.opacity === 1 && fond.parent.scale === 1 && cadre.color.a === 0 && cadre.clip
                    && fond.height === cadre.height && fond.width === cadre.width && cadre.width === 208
                    && cadre.xEcran === posCadre.x && cadre.yEcran === posCadre.y, "le cadre du lanceur n’est pas fixe")) return
                if (fen.fonduSpot < 1 || !champ?.activeFocus) return
                if (!verifier(entreeVue && Math.abs(entree) < 1 && Qt.colorEqual(fond.color, "#1a1b26"), "arrivée par le bord droit")) return
                champ.text = "fir"
            } else if (etape === 10) {
                const panneau = chercher("nc-spotlight-enseigne")?.parent
                if (!panneau || panneau.resultats.length < 2) return
                if (!verifier(panneau.resultats[0].titre === "Firefox", "résultats d’applications")) return
                souris.keyClick(Qt.Key_Down)
                if (!verifier(panneau.sel === 1, "navigation dans les résultats")) return
                Etat.fermer()
                fen.survolTenu = false
                Reglages.valeurs = Object.assign({}, Reglages.valeurs, { ILE_FORME: "point" })
            } else if (etape === 11) {
                if (!cadre.pointFerme || cadre.width !== 10 || cadre.height !== 10) return
                cliquer(cadre)
                if (!verifier(Etat.controleOuvert && !fen.ouverte && !fen.recherche, "le point doit ouvrir le Centre")) return
                console.warn("TOKYO_OK"); Qt.quit(); return
            }
            etape++
        }
    }
    Timer { interval: 8500; running: true; onTriggered: verifier(false,
        "Tokyo bloqué : " + indice + "/" + etape + " · " + Etat.vueActive + " · " + prefs.message) }
}
'''
