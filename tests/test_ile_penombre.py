"""Variantes Pénombre, notifications, musique et repli du Sceau dans Quickshell."""
from pathlib import Path
import runpy
import shutil
import subprocess
import tempfile
import unittest

from tests import _ile_hors_ecran as H
from tests.test_refonte_ile_controle_reglages import ECHECS_QML


def lancer(root, scenario, *, theme="penombre"):
    outil = runpy.run_path(str(H.REPO / "outils/rendu-ile.py"))
    reglages = root / "reglages.conf"
    reglages.write_text("ILE_ANIM=vif\nILE_RESUME_REVEIL=non\nILE_METEO=oui\n")
    qml = outil["preparer"](root, "lecteur", reglages, None)
    etat = qml / "Etat.qml"
    etat.write_text(etat.read_text().replace(
        "function togglePlaying() {}", "function togglePlaying() { isPlaying = !isPlaying }",
    ).replace(
        "readonly property var sortie: Pipewire.defaultAudioSink",
        "readonly property var sortie: QtObject { readonly property var audio: QtObject { "
        "property real volume: 0.65; property bool muted: false } }",
    ))
    config = root / "home/.config"
    (config / "nc/style.conf").write_text(f"STYLE={theme}\n")
    (config / "quickshell").mkdir()
    (config / "quickshell/nc-ile").symlink_to(qml)
    vpn = root / "home/.local/bin/nc-vpn"
    vpn.unlink()
    vpn.write_text("#!/bin/sh\n[ \"$1\" != indicateur ] || echo '{\"disponible\":true,\"actif\":true,\"fournisseur\":\"Tunnel\"}'\n")
    vpn.chmod(0o755)
    fichier = qml / "essai_capsule.qml"
    fichier.write_text(H.ENTETE + "import QtTest\nShellRoot {" + H.OUTILS + scenario, encoding="utf-8")
    env = outil["environnement"](root, root / "unused.png")
    env["XDG_CONFIG_HOME"] = str(config)
    return subprocess.run(["qs", "--no-color", "-p", str(fichier)], env=env, text=True, capture_output=True, timeout=15)


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class PenombreHorsEcran(unittest.TestCase):
    def test_variantes_et_cartes_contextuelles(self):
        with tempfile.TemporaryDirectory(prefix="nc-penombre-") as dossier:
            root = Path(dossier)
            r = lancer(root, SCENARIO)
            journal = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, journal)
            for erreur in (*ECHECS_QML, "Unable to assign", "Binding loop"):
                self.assertNotIn(erreur, journal)
            self.assertIn("PENOMBRE_OK", journal)
            self.assertIn("ILE_PENOMBRE_VARIANTE=sceau", (root / "home/.config/nc/reglages.conf").read_text())


SCENARIO = r'''
    id: test
    readonly property string variante: ["grue", "pli", "sceau"][indice]
    readonly property var donnees: [
        { id: "agenda", appName: "Agenda", summary: "Réunion à 9 h", body: "Salle 8 · Point d’équipe", actions: [], synthetique: true },
        { id: "courrier", appName: "Courrier", summary: "Nouveau message", body: "Rendez-vous confirmé", actions: [], synthetique: true }
    ]
    property int indice: 0
    property int largeurEcran: 800
    property string etape: "reglages"
    property int ouverturesVpn: 0
    property real centreBande: 0

    Ile { id: fen; visible: true; modelData: ({ name: "PENOMBRE", width: test.largeurEcran, height: 680 }) }
    Parametres { id: prefs; ileOuverte: fen.ouverte }
    TestCase { id: souris; when: false }
    Connections { target: VpnEtat; function onOuvrirPanneau() { test.ouverturesVpn++ } }
    function preferences() { prefs.afficher("PENOMBRE"); prefs.allerSection("ile") }
    Component.onCompleted: preferences()
    function element(nom) { return trouver(fen.contentItem, "nc-penombre-" + nom) }
    function cliquer(item, part) {
        if (!verifier(item?.visible && item.enabled, "commande inaccessible en " + etape)) return false
        souris.mouseClick(item, item.width * (part ?? .5), item.height / 2)
        return true
    }
    function stable(item) {
        return item && Math.abs(item.width - item.implicitWidth) < .5 && Math.abs(item.height - item.implicitHeight) < .5
    }
    function centre(item) { return item.mapToItem(fen.cible, item.width / 2, 0).x }
    Timer {
        interval: 45; running: true; repeat: true
        onTriggered: {
            const ile = element(variante)
            const fond = trouver(fen.contentItem, "nc-ile-fond-compact")
            switch (etape) {
            case "reglages": {
                if (!Etat.aMusique || !Notifs.pret || !VpnEtat.indicateur || prefs.enCours) return
                const choix = trouver(prefs.contentItem, "nc-reglages-penombre-variante-" + variante)
                if (!choix?.visible) return
                if (indice === 0) {
                    if (!verifier(choix.actif && ile, "Grue n’est pas la variante par défaut")) return
                } else if (!cliquer(choix)) return
                etape = "charger"
                break
            }
            case "charger":
                if (!stable(ile) || prefs.enCours) return
                prefs.close()
                Etat.meteo = { temp: 14, icone: "cloud" }
                Notifs.lus = ({})
                Notifs.revenues = donnees.slice()
                etape = "repliee"
                break
            case "repliee": {
                if (!stable(ile) || !element("ouvrir-notifications")?.visible) return
                if (!verifier(element("heure")?.visible && element("meteo")?.text === "14°" && !ile.zoneCarte,
                    "les repères ou l’état replié sont incorrects")) return
                test.centreBande = centre(element("bande"))
                if (!cliquer(element("vpn")) || !verifier(test.ouverturesVpn === indice + 1 && !fen.ouverte,
                    "le bouclier ne demande pas le panneau VPN")) return
                if (indice === 0) { Notifs.montrer(donnees[0]); etape = "banniere" }
                else if (cliquer(element("ouvrir-notifications"))) etape = "notifications"
                break
            }
            case "banniere":
                if (!element("banniere-bougie")?.visible) return
                if (!verifier(fond.visible && String(fond.color) === "#2a1917", "la bannière n’a pas son fond opaque")) return
                Notifs.banniere = null
                Etat.pret = true
                etape = "molette"
                break
            case "molette":
                if (!stable(ile)) return
                souris.mouseWheel(ile, ile.width / 2, ile.height / 2, 0, 120)
                if (!verifier(Math.abs(Etat.volume - .7) < .001, "la molette n’a pas ajusté le volume")) return
                etape = "volume"
                break
            case "volume":
                if (!element("volume")?.visible) return
                if (!verifier(fond.visible && String(fond.color) === "#2a1917", "la jauge n’a pas son fond opaque")) return
                Etat.activiteType = ""
                etape = "ouvrir-notifications"
                break
            case "ouvrir-notifications":
                if (!stable(ile) || !element("ouvrir-notifications")?.enabled) return
                if (cliquer(element("ouvrir-notifications"))) etape = "notifications"
                break
            case "notifications": {
                const liste = element("notifs-liste"), retirer = element("notif-retirer-agenda")
                if (!stable(ile) || !liste?.visible || !retirer?.enabled) return
                if (!verifier(Etat.vueActive === "notifications" && !Etat.controleOuvert && liste.count === 2,
                    "la cloche ne montre pas les deux notifications")) return
                if (variante === "sceau") {
                    const carte = ile.zoneCarte, bande = ile.zonePrincipale
                    if (!verifier(carte && carte.mapToItem(bande, 0, 0).y > bande.height
                        && Math.abs(centre(bande) - test.centreBande) < 1,
                        "la carte est collée à la capsule ou déplace l’heure")) return
                }
                if (variante === "grue") {
                    if (!cliquer(element("notifs-tout-lire")) || !verifier(Notifs.nonLues === 0 && Notifs.liste.length === 2,
                        "marquer comme lues change la liste")) return
                    if (cliquer(retirer)) etape = "effacer"
                } else if (cliquer(element("ouvrir-musique"))) etape = "musique"
                break
            }
            case "effacer":
                if (!stable(ile) || !element("notifs-tout-effacer")?.enabled) return
                if (!verifier(Notifs.liste.length === 1 && Notifs.liste[0].id === "courrier", "mauvaise notification retirée")
                    || !cliquer(element("notifs-tout-effacer")) || !verifier(Notifs.liste.length === 0, "effacement incomplet")) return
                if (cliquer(element("ouvrir-musique"))) etape = "musique"
                break
            case "musique": {
                const art = element("musique-pochette"), pause = element("transport-lecture"), titre = element("musique-titre")
                if (!stable(ile) || !titre?.visible || !pause?.enabled) return
                if (!verifier(Etat.vueActive === "musique" && titre.text === Etat.titre, "piste ou lecteur incorrect")) return
                if (variante === "pli") {
                    const origine = pause.mapToItem(art, 0, 0)
                    if (!verifier(origine.x > art.width && origine.y < art.height, "les commandes ne sont pas à droite du pli")) return
                    if (!cliquer(element("musique-progression"), .6) || !verifier(Math.abs(Etat.lecteur.position / Etat.lecteur.length - .6) < .04,
                        "la progression ne peut pas être déplacée")) return
                    if (!cliquer(pause) || !verifier(!Etat.joue, "la pause ne répond pas") || !cliquer(pause)) return
                }
                if (variante === "sceau") { test.largeurEcran = 176; etape = "etroite" }
                else if (cliquer(element("replier"))) etape = "suivante"
                break
            }
            case "etroite":
                if (!stable(ile) || !element("replier")?.enabled) return
                if (!verifier(ile.width <= test.largeurEcran + .5 && ile.zoneCarte?.visible && element("heure").visible,
                    "carte ou horloge hors écran : " + ile.width + " sur " + test.largeurEcran)) return
                if (!cliquer(element("replier")) || !verifier(!fen.ouverte && !ile.zoneCarte, "la carte capte les clics au repli")) return
                if (cliquer(element("ouvrir-notifications"))) etape = "rouverte"
                break
            case "rouverte": {
                const retirer = element("notif-retirer-agenda")
                if (!stable(ile) || !retirer?.enabled) return
                if (!verifier(retirer.mapToItem(ile, retirer.width, 0).x <= ile.width, "action rognée après réouverture")) return
                if (cliquer(element("replier"))) etape = "suivante"
                break
            }
            case "suivante":
                if (fen.ouverte || !stable(ile)) return
                if (indice < 2) { test.indice++; preferences(); etape = "reglages" }
                else { Reglages.style = { STYLE: "papier" }; etape = "papier" }
                break
            case "papier":
                if (!verifier(!ile && !PetalePanneaux.penombre && PetalePanneaux.themePapier,
                    "Papier et Pénombre doivent rester distincts")) return
                Reglages.style = { STYLE: "penombre" }
                etape = "restauree"
                break
            case "restauree":
                if (!stable(ile)) return
                console.warn("PENOMBRE_OK")
                Qt.quit()
                break
            }
        }
    }
    Timer { interval: 11500; running: true; onTriggered: verifier(false, "Pénombre bloquée : " + test.variante + "/" + test.etape) }
}
'''
