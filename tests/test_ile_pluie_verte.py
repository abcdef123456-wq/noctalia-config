"""Les variantes Pluie verte, leurs commandes et le repli des Colonnes hors écran."""
from pathlib import Path
import runpy
import shutil
import subprocess
import tempfile
import unittest

from tests import _ile_hors_ecran as H
from tests.test_refonte_ile_controle_reglages import ECHECS_QML


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class PluieVerteHorsEcran(unittest.TestCase):
    def test_variantes_contextes_et_repli_sur_ecran_etroit(self):
        rendu = runpy.run_path(str(H.REPO / "outils/rendu-ile.py"))
        with tempfile.TemporaryDirectory(prefix="nc-pluie-verte-") as dossier:
            root = Path(dossier)
            reglages = root / "reglages.conf"
            reglages.write_text("ILE_ANIM=vif\nILE_RESUME_REVEIL=non\nILE_METEO=oui\nILE_SURVOL=non\n")
            qml = rendu["preparer"](root, "lecteur", reglages, None)
            etat = qml / "Etat.qml"
            etat.write_text(etat.read_text().replace(
                "function togglePlaying() {}", "function togglePlaying() { isPlaying = !isPlaying }",
            ).replace(
                "readonly property var sortie: Pipewire.defaultAudioSink",
                "readonly property var sortie: QtObject { readonly property var audio: QtObject { "
                "property real volume: 0.65; property bool muted: false } }",
            ))
            config = root / "home/.config"
            (config / "nc/style.conf").write_text("STYLE=pluie-verte\n")
            (config / "quickshell").mkdir()
            (config / "quickshell/nc-ile").symlink_to(qml)
            vpn = root / "home/.local/bin/nc-vpn"
            vpn.unlink()
            vpn.write_text('''#!/bin/sh
[ "$1" != indicateur ] || printf '%s\\n' '{"disponible":true,"actif":true,"fournisseur":"Tunnel d’essai"}'
''', encoding="utf-8")
            vpn.chmod(0o755)
            scenario = qml / "essai_pluie_verte.qml"
            scenario.write_text(H.ENTETE + "import QtTest\nShellRoot {" + H.OUTILS + SCENARIO, encoding="utf-8")
            env = rendu["environnement"](root, root / "unused.png")
            env["XDG_CONFIG_HOME"] = str(config)
            r = subprocess.run(["qs", "--no-color", "-p", str(scenario)], env=env, text=True,
                               capture_output=True, timeout=15)
            journal = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, journal)
            for erreur in (*ECHECS_QML, "Unable to assign"):
                self.assertNotIn(erreur, journal)
            self.assertIn("PLUIE_VERTE_OK", journal)
            self.assertIn("ILE_PLUIE_VERTE_VARIANTE=colonnes", (config / "nc/reglages.conf").read_text())


SCENARIO = r'''
    id: test
    readonly property string prefixe: "nc-pluie-verte-"
    readonly property var variantes: ["averse", "journal", "colonnes"]
    readonly property string variante: variantes[indice]
    property int indice: 0
    property string etape: "choix"
    property int largeurEcran: 800
    property int ouverturesVpn: 0
    property real centreHorloge: 0

    Ile { id: fen; visible: true; modelData: ({ name: "PLUIE", width: test.largeurEcran, height: 680 }) }
    Parametres { id: prefs; ileOuverte: fen.ouverte }
    TestCase { id: souris; when: false }
    Connections { target: VpnEtat; function onOuvrirPanneau() { test.ouverturesVpn++ } }

    function preferences() { prefs.afficher("PLUIE"); prefs.allerSection("ile") }
    Component.onCompleted: preferences()
    function element(nom) { return trouver(fen.contentItem, prefixe + nom) }
    function cliquer(item, part) {
        if (!verifier(item?.visible && item.enabled, "commande inaccessible à l’étape " + etape)) return false
        souris.mouseClick(item, item.width * (part ?? .5), item.height / 2)
        return true
    }
    function notifier() {
        Notifs.lus = ({})
        Notifs.heures = ({ a: new Date(2025, 0, 1, 7, 19).getTime(), b: new Date(2025, 0, 1, 7, 0).getTime() })
        Notifs.revenues = [
            { id: "a", appName: "Courrier", summary: "Nouveau message", body: "On se retrouve à 8 h ?", actions: [], synthetique: true },
            { id: "b", appName: "Agenda", summary: "Réunion", body: "Point d’équipe à 9 h", actions: [], synthetique: true }
        ]
    }
    function stabilisee(ile) {
        return ile && Math.abs(ile.width - ile.implicitWidth) < .5 && Math.abs(ile.height - ile.implicitHeight) < .5
    }
    function centre(item) { return item.mapToItem(fen.cible, item.width / 2, 0).x }
    function colonnes(ile, avecCarte) {
        const h = ile.zonePrincipale, a = ile.zoneContexte, c = ile.zoneCarte
        return verifier(h?.visible && a?.visible && h.mapToItem(a, h.width, 0).x < 0
            && (avecCarte ? c?.visible && c.mapToItem(h, 0, 0).y > h.height : !c),
            "les Colonnes ne séparent pas l’heure, l’activité et la carte")
    }
    Timer {
        interval: 50; repeat: true; running: true
        onTriggered: {
            const ile = element(variante)
            switch (etape) {
            case "choix": {
                if (!Etat.aMusique || !Notifs.pret || !VpnEtat.indicateur || prefs.enCours) return
                const choix = trouver(prefs.contentItem, "nc-reglages-pluie-verte-variante-" + variante)
                if (!choix?.visible) return
                if (indice === 0) {
                    if (!verifier(choix.actif && ile, "Averse n’est pas la variante par défaut")) return
                } else if (!cliquer(choix)) return
                etape = "repos"
                break
            }
            case "repos": {
                if (prefs.enCours || !stabilisee(ile)) return
                prefs.close()
                Etat.meteo = { temp: 14, icone: "cloud" }
                notifier()
                etape = "compacte"
                break
            }
            case "compacte": {
                if (!stabilisee(ile)) return
                const bord = element("lisiere"), ligne = element("soulignement")
                if (!verifier(String(ile.papier) === "#04100d" && element("meteo")?.text === "14°" && element("heure")?.visible,
                              "la pilule a perdu sa palette, la météo ou l’heure")) return
                if (!verifier(!!bord?.visible === (variante === "averse") && !!ligne?.visible === (variante === "journal"),
                              "signature graphique incorrecte : " + variante)) return
                if (variante === "colonnes") {
                    if (!colonnes(ile, false)) return
                    test.centreHorloge = centre(ile.zonePrincipale)
                }
                if (!cliquer(element("vpn")) || !verifier(test.ouverturesVpn === indice + 1 && !fen.ouverte,
                    "le bouclier n’a pas demandé son panneau")) return
                if (variante === "averse") {
                    Etat.pret = true
                    souris.mouseWheel(ile, ile.width / 2, ile.height / 2, 0, 120)
                    if (!verifier(Math.abs(Etat.volume - .7) < .001, "la molette ne règle pas le volume")) return
                    etape = "volume"
                } else etape = "ouvrir-notifications"
                break
            }
            case "volume":
                if (!element("volume")?.visible) return
                Etat.activiteType = ""
                etape = "ouvrir-notifications"
                break
            case "ouvrir-notifications":
                if (!stabilisee(ile) || !element("ouvrir-notifications")?.enabled) return
                if (cliquer(element("ouvrir-notifications"))) etape = "notifications"
                break
            case "notifications": {
                const liste = element("notifs-liste")
                if (!liste?.visible || !liste.enabled || !stabilisee(ile)) return
                if (!verifier(Etat.vueActive === "notifications" && !Etat.controleOuvert && liste.count === 2,
                              "le bouton n’ouvre pas les deux notifications")) return
                if (variante === "journal") {
                    const a = element("notif-heure-a"), b = element("notif-heure-b")
                    if (!verifier(a?.visible && b?.visible && a.text === "07:19" && b.text === "07:00"
                        && Math.abs(a.mapToItem(b, a.width, 0).x - b.width) < .5,
                        "les heures du journal ne sont pas alignées")) return
                } else if (variante === "colonnes") {
                    if (!colonnes(ile, true) || !verifier(Math.abs(centre(ile.zonePrincipale) - test.centreHorloge) < 1,
                        "le module de l’heure bouge à l’ouverture")) return
                    if (cliquer(element("ouvrir-musique"))) etape = "musique"
                    return
                } else {
                    const bord = element("lisiere")
                    if (!verifier(bord.mapToItem(liste, 0, 0).y > liste.height, "la pluie chevauche les notifications")) return
                    if (!cliquer(element("notifs-tout-lire")) || !verifier(Notifs.nonLues === 0 && Notifs.liste.length === 2,
                        "marquer comme lues modifie la liste")) return
                    if (cliquer(element("notif-retirer-a"))) etape = "effacer"
                    return
                }
                if (cliquer(element("replier"))) etape = "ouvrir-musique"
                break
            }
            case "effacer":
                if (!stabilisee(ile) || !element("notifs-tout-effacer")?.enabled) return
                if (!verifier(Notifs.liste.length === 1 && Notifs.liste[0].id === "b", "mauvaise notification retirée")
                    || !cliquer(element("notifs-tout-effacer")) || !verifier(Notifs.liste.length === 0, "effacement incomplet")) return
                etape = "fermer-notifications"
                break
            case "fermer-notifications":
                if (!stabilisee(ile)) return
                if (cliquer(element("replier"))) etape = "ouvrir-musique"
                break
            case "ouvrir-musique":
                if (fen.ouverte || !stabilisee(ile) || !element("ouvrir-musique")?.enabled) return
                if (cliquer(element("ouvrir-musique"))) etape = "musique"
                break
            case "musique": {
                const titre = element("musique-titre"), lecture = element("transport-lecture"), art = element("musique-pochette")
                if (!titre?.visible || !lecture?.enabled || !stabilisee(ile)) return
                if (!verifier(Etat.vueActive === "musique" && titre.text === Etat.titre, "lecteur ou piste incorrects")) return
                if (variante === "journal") {
                    const position = lecture.mapToItem(art, 0, 0)
                    if (!verifier(position.x > art.width && position.y < art.height, "les commandes ne sont pas à droite")) return
                    if (!cliquer(element("musique-progression"), .65)
                        || !verifier(Math.abs(Etat.lecteur.position / Etat.lecteur.length - .65) < .04, "recherche inopérante")
                        || !cliquer(lecture) || !verifier(!Etat.joue, "pause inopérante")) return
                }
                if (variante === "colonnes") {
                    test.largeurEcran = 176
                    etape = "etroite"
                } else if (cliquer(element("replier"))) etape = "suivante"
                break
            }
            case "etroite": {
                if (!stabilisee(ile) || !element("transport-lecture")?.enabled) return
                if (!colonnes(ile, true) || !verifier(ile.width <= test.largeurEcran && element("heure").visible,
                    "l’île déborde ou perd son heure sur un écran étroit")) return
                if (!cliquer(element("replier")) || !verifier(!fen.ouverte && !ile.zoneCarte, "la carte capte encore les clics au repli")) return
                if (cliquer(element("ouvrir-notifications"))) etape = "rouverte"
                break
            }
            case "rouverte": {
                const liste = element("notifs-liste"), retirer = element("notif-retirer-b")
                if (!liste?.visible || !retirer?.enabled || !stabilisee(ile)) return
                if (!colonnes(ile, true) || !verifier(liste.count === 2 && retirer.mapToItem(ile, retirer.width, 0).x <= ile.width,
                    "la réouverture sur écran étroit tronque les actions")) return
                if (cliquer(element("replier"))) etape = "suivante"
                break
            }
            case "suivante":
                if (fen.ouverte || !stabilisee(ile)) return
                if (indice < variantes.length - 1) {
                    test.indice++
                    preferences()
                    etape = "choix"
                } else {
                    Reglages.valeurs = Object.assign({}, Reglages.valeurs, { ILE_FORME: "point" })
                    etape = "point"
                }
                break
            case "point":
                if (Math.abs(fen.ilot.width - 10) >= .5) return
                if (!verifier(!ile, "la variante remplace la forme point personnalisée")) return
                console.warn("PLUIE_VERTE_OK")
                Qt.quit()
                break
            }
        }
    }
    Timer { interval: 11500; running: true; onTriggered: verifier(false,
        "Pluie verte bloquée : " + test.variante + " / " + test.etape + " / " + Etat.vueActive + " · " + prefs.message) }
}
'''
