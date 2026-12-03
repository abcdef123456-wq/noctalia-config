"""Variantes de Brut (bloc, double-filet, socle), préférences, cartes et largeur étroite dans Quickshell."""
from pathlib import Path
import runpy
import shutil
import subprocess
import tempfile
import unittest

from tests import _ile_hors_ecran as H
from tests.test_refonte_ile_controle_reglages import ECHECS_QML


def lancer(root, scenario):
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
    (config / "nc/style.conf").write_text("STYLE=brutaliste\n")
    (config / "quickshell").mkdir()
    (config / "quickshell/nc-ile").symlink_to(qml)
    vpn = root / "home/.local/bin/nc-vpn"
    vpn.unlink()
    vpn.write_text("#!/bin/sh\n[ \"$1\" != indicateur ] || echo '{\"disponible\":true,\"actif\":true,\"fournisseur\":\"Tunnel\"}'\n")
    vpn.chmod(0o755)
    fichier = qml / "essai_brut.qml"
    fichier.write_text(H.ENTETE + "import QtTest\nShellRoot {" + H.OUTILS + scenario, encoding="utf-8")
    env = outil["environnement"](root, root / "unused.png")
    env["XDG_CONFIG_HOME"] = str(config)
    return subprocess.run(["qs", "--no-color", "-p", str(fichier)], env=env, text=True, capture_output=True, timeout=20)


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class BrutHorsEcran(unittest.TestCase):
    def test_variantes_pref_et_cartes_contextuelles(self):
        with tempfile.TemporaryDirectory(prefix="nc-brut-") as dossier:
            root = Path(dossier)
            r = lancer(root, SCENARIO)
            journal = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, journal)
            for erreur in (*ECHECS_QML, "Unable to assign", "Binding loop"):
                self.assertNotIn(erreur, journal)
            self.assertIn("BRUT_OK", journal)
            conf_texte = (root / "home/.config/nc/reglages.conf").read_text()
            self.assertNotIn("ILE_BRUT_VARIANTE=", conf_texte)


SCENARIO = r'''
    id: test
    readonly property string variante: ["bloc", "double-filet", "socle", "bloc"][indice]
    readonly property var donnees: [
        { id: "agenda", appName: "Agenda", summary: "Réunion à 9 h", body: "Salle 8", actions: [], synthetique: true },
        { id: "courrier", appName: "Courrier", summary: "Nouveau message", body: "Confirmé", actions: [], synthetique: true }
    ]
    property int indice: 0
    property int largeurEcran: 800
    property string etape: "reglages"
    property real xNoyauSocle: 0

    Ile { id: fen; visible: true; reserveHauteBrut: 46
        modelData: ({ name: "BRUT", width: test.largeurEcran, height: 680 }) }
    Parametres { id: prefs; ileOuverte: fen.ouverte }
    TestCase { id: souris; when: false }
    function preferences() { prefs.afficher("BRUT"); prefs.allerSection("ile") }
    Component.onCompleted: preferences()
    function element(nom) { return trouver(fen.contentItem, "nc-brut-" + nom) }
    function cliquer(item) {
        if (!verifier(item?.visible && item.enabled, "commande inaccessible en " + variante + "/" + etape)) return false
        souris.mouseClick(item, item.width / 2, item.height / 2)
        return true
    }
    function stable(item) {
        return item && Math.abs(item.width - item.implicitWidth) < .5 && Math.abs(item.height - item.implicitHeight) < .5
    }
    Timer {
        interval: 45; running: true; repeat: true
        onTriggered: {
            const ile = element(variante)
            const pilule = Etat.pilules["BRUT"]
            switch (etape) {
            case "reglages": {
                if (!Etat.aMusique || !Notifs.pret || !VpnEtat.indicateur || prefs.enCours) return
                const choix = trouver(prefs.contentItem, "nc-reglages-brutaliste-variante-" + variante)
                if (!choix?.visible) return
                if (indice === 0) {
                    if (!verifier(choix.actif && ile && Reglages.val("ILE_BRUT_VARIANTE", "bloc") === "bloc",
                        "Béton franc (bloc) doit être le défaut de Brut")) return
                } else if (!cliquer(choix)) return
                etape = "charger"
                break
            }
            case "charger":
                if (!stable(ile) || prefs.enCours || Reglages.val("ILE_BRUT_VARIANTE", "bloc") !== variante) return
                if (!verifier(Boolean(prefs.reglage("ILE_BRUT_VARIANTE")?.modifie) === (variante !== "bloc"),
                    "L'indicateur modifié doit correspondre à " + variante)) return
                prefs.close()
                Notifs.lus = ({})
                Notifs.revenues = donnees.slice()
                etape = "repliee"
                break
            case "repliee": {
                if (!stable(ile) || !element("ouvrir-notifications")?.visible) return
                if (!verifier(pilule && Math.abs(pilule.xEcran + pilule.width / 2 - test.largeurEcran / 2) <= 1 && pilule.yEcran < fen.reserveHauteBrut,
                    "Centrage dans la barre perdu en " + variante)) return
                if (variante === "socle") {
                    if (!verifier(ile.zonePrincipale && ile.zoneContexte && !ile.zoneCarte,
                        "Socle modulaire doit séparer noyau et contexte")) return
                    test.xNoyauSocle = ile.zonePrincipale.mapToItem(fen.contentItem, 0, 0).x
                }
                if (indice === 0) {
                    souris.mouseMove(pilule, pilule.width / 2, pilule.height / 2)
                    etape = "survol-loupe"
                } else if (cliquer(element("ouvrir-notifications"))) {
                    etape = "notifications"
                }
                break
            }
            case "survol-loupe": {
                const loupe = trouver(fen.contentItem, "nc-ile-loupe")
                if (!loupe?.visible || loupe.opacity < 0.5) return
                if (cliquer(loupe)) etape = "lanceur"
                break
            }
            case "lanceur":
                if (!fen.recherche) return
                if (!verifier(trouver(fen.contentItem, "nc-spotlight-champ") && Math.abs(pilule.xEcran + pilule.width / 2 - test.largeurEcran / 2) <= 1,
                    "Le lanceur doit rester indépendant et centré")) return
                souris.mouseMove(fen.contentItem, 4, 4)
                Etat.fermer()
                etape = "apres-lanceur"
                break
            case "apres-lanceur":
                if (fen.recherche || fen.survolee || !stable(ile)) return
                if (cliquer(element("ouvrir-notifications"))) etape = "notifications"
                break
            case "notifications": {
                const liste = element("notifs-liste"), carte = element("carte")
                if (!stable(ile) || !liste?.visible || !carte?.visible) return
                if (!verifier(Etat.vueActive === "notifications" && liste.count === 2 && Math.abs(pilule.xEcran + pilule.width / 2 - test.largeurEcran / 2) <= 1,
                    "Notifications incorrectes en " + variante)) return
                if (variante === "socle") {
                    const b = ile.zonePrincipale, c = ile.zoneCarte
                    if (!verifier(b && c && c.mapToItem(b, 0, 0).y > b.height
                        && Math.abs(b.mapToItem(fen.contentItem, 0, 0).x - test.xNoyauSocle) < 1,
                        "Socle modulaire déplace le noyau à l'ouverture")) return
                    if (cliquer(element("ouvrir-musique"))) etape = "musique"
                } else if (cliquer(element("replier"))) {
                    etape = "vers-musique"
                }
                break
            }
            case "vers-musique":
                if (fen.ouverte || !stable(ile)) return
                if (cliquer(element("ouvrir-musique"))) etape = "musique"
                break
            case "musique": {
                const repli = element("replier")
                if (!stable(ile) || !repli?.enabled || Etat.vueActive !== "musique") return
                if (variante === "socle") {
                    test.largeurEcran = 220
                    etape = "etroite"
                } else if (cliquer(repli)) {
                    etape = "suivante"
                }
                break
            }
            case "etroite":
                if (!stable(ile) || !element("replier")?.enabled) return
                if (!verifier(ile.width <= test.largeurEcran + .5 && element("heure").visible,
                    "Débordement sur écran étroit en socle : " + ile.width + " > " + test.largeurEcran)) return
                if (cliquer(element("replier"))) etape = "suivante"
                break
            case "suivante":
                if (fen.ouverte || !stable(ile)) return
                if (indice < 3) {
                    test.indice++
                    test.largeurEcran = 800
                    preferences()
                    etape = "reglages"
                } else {
                    console.warn("BRUT_OK")
                    Qt.quit()
                }
                break
            }
        }
    }
    Timer { interval: 15000; running: true; onTriggered: verifier(false, "Brut bloquée : " + test.variante + "/" + test.etape) }
}
'''


if __name__ == "__main__":
    unittest.main()
