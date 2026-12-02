"""Le menu Kanagawa choisit et enregistre trois îles, avec leurs cartes musique."""
from pathlib import Path
import runpy
import shutil
import subprocess
import tempfile
import unittest

from tests import _ile_hors_ecran as H
from tests.test_refonte_ile_controle_reglages import ECHECS_QML


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class KanagawaHorsEcran(unittest.TestCase):
    def test_choisir_une_variante_et_ouvrir_sa_carte_musique(self):
        outil = runpy.run_path(str(H.REPO / "outils/rendu-ile.py"))
        with tempfile.TemporaryDirectory(prefix="nc-kanagawa-") as dossier:
            root = Path(dossier)
            reglages = root / "reglages.conf"
            reglages.write_text("STYLE=kanagawa\nILE_ANIM_ECRANS=TEST:aucun\nILE_RESUME_REVEIL=non\n")
            qml = outil["preparer"](root, "lecteur", reglages, None)
            config = root / "home/.config"
            (config / "quickshell").mkdir()
            (config / "quickshell/nc-ile").symlink_to(qml)
            shell = qml / "test_kanagawa.qml"
            shell.write_text(H.ENTETE + "import QtTest\nShellRoot {" + H.OUTILS + SCENARIO, encoding="utf-8")
            env = outil["environnement"](root, root / "unused.png")
            env["XDG_CONFIG_HOME"] = str(config)
            env["NC_LANGUE"] = "fr"
            r = subprocess.run(["qs", "--no-color", "-p", str(shell)], env=env, text=True,
                               capture_output=True, timeout=15)
            journal = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, journal)
            for erreur in ECHECS_QML:
                self.assertNotIn(erreur, journal)
            self.assertIn("KANAGAWA_OK", journal)
            self.assertIn("ILE_KANAGAWA_VARIANTE=ecume", (config / "nc/reglages.conf").read_text())


SCENARIO = r'''
    id: test
    readonly property var variantes: ["estampe", "cartouche", "ecume"]
    readonly property var libelles: ["Estampe", "Cartouche d’encre", "Écume"]
    property int indice: 0
    property int etape: 0
    Ile { id: fen; visible: true; modelData: ({ name: "TEST", width: 800, height: 680 }) }
    Parametres { id: prefs; ileOuverte: fen.ouverte }
    TestCase { id: souris; when: false }
    Component.onCompleted: reglages()
    function reglages() { prefs.afficher("TEST"); prefs.allerSection("ile") }
    function element(nom) { return trouver(fen.contentItem, "nc-kanagawa-" + nom) }
    function cliquer(item) { souris.mouseClick(item, item.width / 2, item.height / 2) }
    Timer {
        interval: 60; running: true; repeat: true
        onTriggered: {
            const variante = test.variantes[test.indice]
            const choix = trouver(prefs.contentItem, "nc-reglages-kanagawa-variante-" + variante)
            if (test.etape === 0) {
                if (!choix?.visible || prefs.enCours || !Etat.aMusique) return
                if (!verifier(choix.texte === test.libelles[test.indice] && !prefs.reglage("ILE_NEUTRE_VARIANTE"),
                              "libellé incorrect ou variantes d’un autre thème visibles")) return
                if (test.indice > 0) cliquer(choix)
                else if (!verifier(choix.actif && fen.variante === variante, "Estampe n’est pas sélectionnée par défaut")) return
                test.etape++
            } else if (test.etape === 1) {
                if (prefs.enCours || !choix?.actif || fen.variante !== variante) return
                prefs.close()
                const morceau = element("ouvrir-musique")
                if (!verifier(morceau?.visible && morceau.width > 0, "titre absent au repos : " + variante)) return
                cliquer(morceau)
                test.etape++
            } else if (test.etape === 2) {
                const titre = element("musique-titre"), satellite = element("satellite"), fermer = element("replier")
                if (!titre?.visible || !fermer?.enabled) return
                if (!verifier(Etat.vueActive === "musique" && titre.text === Etat.titre
                              && element("transport-lecture")?.enabled, "lecteur incomplet : " + variante)) return
                if (!verifier(!!satellite?.visible === (variante === "ecume"), "la carte n’a pas le bon îlot d’activités")) return
                if (satellite && !verifier(satellite.mapToItem(fen.contentItem, 0, satellite.height).y
                                          < titre.mapToItem(fen.contentItem, 0, 0).y, "lecteur superposé aux capsules")) return
                cliquer(fermer)
                test.etape++
            } else if (!fen.ouverte) {
                if (++test.indice === test.variantes.length) { console.warn("KANAGAWA_OK"); Qt.quit(); return }
                test.reglages()
                test.etape = 0
            }
        }
    }
    Timer { interval: 10000; running: true; onTriggered: verifier(false,
        "Kanagawa bloqué : " + test.indice + "/" + test.etape + " · page " + Etat.vueActive + " · réglages " + prefs.message) }
}
'''
