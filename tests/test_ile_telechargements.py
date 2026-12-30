"""Téléchargement terminé dans l'île (Etat.qml : relevé du dossier Téléchargements, inotify, fin « téléchargé »; Compact.qml,
Ile.qml ; réglage ILE_TELECHARGEMENTS).

Ce qui existait : le relevé régulier (find toutes les 6 s), la pilule « Téléchargé », le réglage. Ajouts : inotifywait quand il est
installé (plus aucun réveil au repos), .tmp en plus de .part et .crdownload, « Fichier.pdf téléchargé », un clic ouvre le dossier,
rien pendant un partage d'écran.
- Hors écran, avec le vrai qs lancé par « qs -p » : le bloc « Téléchargements » du vrai Etat.qml est extrait dans un Scope de
  test (comme test_ile_energie), avec de faux inotifywait, xdg-user-dir et xdg-open qui notent leurs arguments.
HOME et XDG_* isolés, sans Wayland."""
from pathlib import Path
import json
import os
import re
import shutil
import subprocess
import tempfile
import textwrap
import unittest

from tests import _ile_hors_ecran as H

REPO = Path(__file__).resolve().parents[1]
QML = REPO / "home/.config/quickshell/nc-ile"
ETAT = (QML / "Etat.qml").read_text()


def bloc():
    i = ETAT.index("    // ── Téléchargements du navigateur")
    j = ETAT.index("    function octets(n) {")
    return ETAT[i:j]


def activites():
    i = ETAT.index('    property string activiteType: ""')
    j = ETAT.index("    // ── Onde sonore")
    return ETAT[i:j]


class Source(unittest.TestCase):
    def test_inotify_detecte_et_silencieux_sans_lui(self):
        b = bloc()
        self.assertIn("command -v inotifywait", b)
        self.assertIn("inotifywait -m -q -e create -e moved_to -e moved_from -e delete -e close_write", b)
        self.assertIn("exit 4", b)
        # Le relevé régulier ne tourne plus au repos quand inotify surveille
        self.assertIn("(etat.telechargements.length > 0 || !etat.surveillance)", b)
        for ext in (".part", ".crdownload", ".tmp"):
            self.assertIn(ext.lstrip("."), b)

    def test_masque_en_partage_et_clic(self):
        b = bloc()
        self.assertIn("!Partage.silence", b)                    # aucune activité pendant un partage
        compact = (QML / "Compact.qml").read_text()
        self.assertIn("Partage.silence ? Etat.sansNom : telechargement.t.nom", compact)
        self.assertIn('Reglages.t("téléchargé", "downloaded")', compact)
        self.assertIn('Etat.activiteType === "telechargement-fini" && Etat.dossierTel !== "" ? Etat.ouvrirTelechargements()', (QML / "Ile.qml").read_text())
        self.assertIn('Quickshell.execDetached(["xdg-open", dossierTel])', b)

    def test_reglage_toujours_la_et_readme(self):
        self.assertIn('R("ILE_TELECHARGEMENTS"', (REPO / "home/.local/bin/nc-reglages").read_text())
        readme = (REPO / "README.md").read_text()
        self.assertIn("inotifywait", readme)

    def test_aucun_sondage_en_plus(self):
        b = re.sub(r"//.*", "", bloc())
        self.assertEqual(len(re.findall(r"repeat: true", b)), 1)             # le seul : le relevé de repli



@unittest.skipUnless(shutil.which("node"), "Node.js requis pour exécuter le JavaScript sans qs")
class Fins(unittest.TestCase):
    def lancer(self, fichiers, operations, ancien=False):
        # Exécuter les vrais gestionnaires ; seul l'hôte Process est remplacé, avec une sortie différée.
        b = bloc()
        commande = b.split("command: ", 1)[1].split("\n        stdout:", 1)[0]
        releve = b.split("onStreamFinished: {", 1)[1].split("\n            }", 1)[0]
        fonctions = b.split("        function verifier(", 1)[1].split("\n        onExited", 1)[0]
        sortie = b.split("onExited: code => ", 1)[1].split("\n    }", 1)[0]
        with tempfile.TemporaryDirectory(prefix="nc-fins-") as d:
            root = Path(d)
            for nom in fichiers:
                (root / nom).write_text("contenu")
            xdg = root / "xdg-user-dir"
            xdg.write_text('#!/bin/sh\nprintf "%s\\n" "$HOME"\n')
            if ancien:
                # Antidater AVANT le renommage : Chromium conserve cette date lors d'une confirmation tardive.
                for nom in fichiers:
                    os.utime(root / nom, (1, 1))
            xdg.chmod(0o755)
            script = r"""
                const fs = require("fs"), vm = require("vm"), cp = require("child_process");
                const dossier = process.argv[1], notifications = [], attentes = [];
                const etat = { tailles: {}, sansNom: "Téléchargement", telechargeFini: "",
                    finsTel: [], pret: true, ecranVu: true, piluleTelVisible: true, ecranOuvert: "", activiteType: "",
                    activite(t) { this.activiteType = t; notifications.push(this.telechargeFini) } };
                const contexte = vm.createContext({
                    etat, lecteurTel: { reprise: false, elargi: false }, nom: "", file: [], command: [], running: false,
                    Reglages: { val: () => "oui" }, Partage: { silence: false },
                    CloudEtat: { telechargementEnvoyable: () => false },
                    Qt: { callLater: f => attentes.push(f) }
                });
                vm.runInContext(FONCTIONS, contexte);
                contexte.verifFin = { verifier: contexte.verifier };
                const quitter = vm.runInContext("(code) => " + SORTIE, contexte);
                const commande = vm.runInContext(COMMANDE, contexte);
                const annonce = ANNONCE.match(/function annoncerFinTel\(\) \{([\s\S]*?)\n    \}/);
                if (annonce) etat.annoncerFinTel = vm.runInContext("(function() { with (etat) {" + annonce[1] + "} })", contexte);
                function relever() {
                    contexte.text = cp.execFileSync(commande[0], commande.slice(1), {
                        encoding: "utf8", env: {...process.env, HOME: dossier, PATH: dossier + ":" + process.env.PATH}
                    });
                    vm.runInContext("(function() {" + RELEVE + "})()", contexte);
                }
                function terminer() {
                    while (contexte.running || attentes.length) {
                        if (contexte.running) {
                            const c = contexte.command;
                            const code = cp.spawnSync(c[0], c.slice(1)).status;
                            contexte.running = false;
                            quitter(code);
                        }
                        while (attentes.length) attentes.shift()();
                    }
                }
                relever();
                for (const [avant, apres] of OPERATIONS) {
                    if (apres === null) fs.unlinkSync(dossier + "/" + avant);
                    else fs.renameSync(dossier + "/" + avant, dossier + "/" + apres);
                }
                relever();
                terminer();
                while (etat.finsTel.length) {
                    etat.finsTel.shift();
                    etat.activiteType = "";
                    etat.annoncerFinTel();
                }
                console.log(JSON.stringify(notifications));
            """
            donnees = {"FONCTIONS": "function verifier(" + fonctions, "SORTIE": sortie,
                       "COMMANDE": commande, "RELEVE": releve, "OPERATIONS": operations, "ANNONCE": b}
            declarations = "\n".join(f"const {k} = {json.dumps(v)};" for k, v in donnees.items())
            p = subprocess.run(["node", "-e", declarations + script, d],
                               capture_output=True, text=True, timeout=5)
            self.assertEqual(p.returncode, 0, p.stderr)
            return json.loads(p.stdout)

    def test_fins_simultanees_gardent_chacun_leur_nom(self):
        noms = ("a.pdf", "b.pdf", "c.pdf")
        self.assertCountEqual(self.lancer([n + ".part" for n in noms],
                                         [(n + ".part", n) for n in noms]), noms)

    def test_chromium_renomme_et_annulation_sans_faux_positif(self):
        self.assertCountEqual(self.lancer(
            ["Unconfirmed 1.crdownload", "Unconfirmed 2.crdownload", "Unconfirmed 3.crdownload", "ancien.pdf"],
            [("Unconfirmed 1.crdownload", "rapport.pdf"), ("Unconfirmed 2.crdownload", "image.png"),
             ("Unconfirmed 3.crdownload", None)]), ["rapport.pdf", "image.png"])

    def test_chromium_renomme_apres_une_derniere_ecriture_ancienne(self):
        self.assertEqual(self.lancer(
            ["Unconfirmed 7.crdownload", "ancien.pdf"],
            [("Unconfirmed 7.crdownload", "confirmation.pdf")], ancien=True), ["confirmation.pdf"])


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class HorsEcran(unittest.TestCase):
    def lancer(self, corps, inotify="", reglage=None, silence=False, ecran=True, fichiers=("doc.pdf.part",), cloud=False, recherche=None):
        with tempfile.TemporaryDirectory(prefix="nc-tele-") as d:
            # Faux CloudEtat : « Envoyer au cloud » proposé ou non (le vrai est testé dans test_cloud_qml)
            faux_cloud = ("pragma Singleton\nimport QtQuick\nQtObject { function telechargementEnvoyable(d, n) { return %s && d.charAt(0) === \"/\" "
                          "&& n === \"doc.pdf\" } }" % ("true" if cloud else "false"))
            root = H.preparer(d, ("Couleurs",), extra={"Partage.qml": "pragma Singleton\nimport QtQuick\nQtObject { property bool silence: %s }" % ("true" if silence else "false"),
                                                       "CloudEtat.qml": faux_cloud},
                              singletons=("Partage", "CloudEtat"))
            dl = root / "home/Telechargements"
            dl.mkdir()
            for f in fichiers:
                (dl / f).write_text("x" * 100)
            if reglage:
                (root / "Reglages.qml").write_text((root / "Reglages.qml").read_text().replace("property var valeurs: ({})", "property var valeurs: " + reglage))
            H.faux(root, "xdg-user-dir", 'echo "%s"' % dl)
            H.faux(root, "xdg-open")
            if recherche is not None:
                H.faux(root, "find", recherche)
            if inotify is not None:
                H.faux(root, "inotifywait", inotify.replace("DL", str(dl)) if inotify else "exec sleep 8")
            (root / "shell.qml").write_text(H.ENTETE + "import Quickshell.Io\nimport Quickshell.Services.UPower\n" + textwrap.dedent('''\
                ShellRoot {
                    Scope {
                        id: etat
                        property bool ecranVu: %s
                        property string ecranOuvert: ""
                        property bool piluleTelVisible: true
                        property int nbActivites: 0
                        readonly property int dureeActivite: finActivite.interval
                        Connections { target: etat; function onActiviteTypeChanged() { if (etat.activiteType !== "") etat.nbActivites++ } }
                    ''' % ("true" if ecran else "false")) + bloc() + activites() + textwrap.dedent('''\
                    }
                    ''') + H.OUTILS + textwrap.dedent(corps) + "\n}\n")
            code, sortie = H.lancer(root, delai=40)
            for e in H.ERREURS:
                self.assertNotIn(e, sortie, sortie)
            self.assertIn("FINI", sortie, sortie)
            return H.journal(root)

    FIN_PAR_INOTIFY = 'sleep 1; mv "DL/doc.pdf.part" "DL/doc.pdf" && echo doc.pdf.part; exec sleep 8'

    def test_fin_vue_par_inotify_et_clic_ouvre_le_dossier(self):
        j = self.lancer('''
            Timer { interval: 200; running: true; repeat: true; property int tours: 0
                onTriggered: {
                    tours++
                    if (etat.telechargeFini === "" && tours < 60) {
                        if (tours === 3) verifier(etat.telechargements.length === 1 && etat.telechargements[0].nom === "doc.pdf", "en cours : doc.pdf : " + JSON.stringify(etat.telechargements))
                        return }
                    verifier(etat.telechargeFini === "doc.pdf" && etat.activiteType === "telechargement-fini", "fin vue : " + etat.telechargeFini)
                    verifier(etat.surveillance && !etat.sansInotify, "inotify surveille")
                    verifier(etat.dossierTel.indexOf("Telechargements") > 0, "dossier retenu : " + etat.dossierTel)
                    running = false
                    etat.ouvrirTelechargements()
                    fin.start() } }
            Timer { id: fin; interval: 500; onTriggered: { console.log("FINI"); Qt.exit(0) } }
        ''', inotify=self.FIN_PAR_INOTIFY)
        self.assertIn("inotifywait -m -q -e create -e moved_to -e moved_from -e delete -e close_write --format %f ", j)
        self.assertRegex(j, r"xdg-open \S+/Telechargements\n")
        self.assertEqual(j.count("xdg-open "), 1, j)

    def test_avec_le_cloud_l_activite_dure_8_s(self):
        for cloud, duree in ((True, 8000), (False, 4500)):
            with self.subTest(cloud=cloud):
                self.lancer('''
                    Timer { interval: 200; running: true; repeat: true; property int tours: 0
                        onTriggered: {
                            tours++
                            if (etat.telechargeFini === "" && tours < 60) return
                            verifier(etat.dureeActivite === %d, "durée : " + etat.dureeActivite)
                            console.log("FINI"); Qt.exit(0)
                        } }
                ''' % duree, inotify=self.FIN_PAR_INOTIFY, cloud=cloud)

    def test_tmp_aussi(self):
        self.lancer('''
            Timer { interval: 200; running: true; repeat: true; property int tours: 0
                onTriggered: {
                    tours++
                    if (etat.telechargeFini === "" && tours < 60) return
                    verifier(etat.telechargeFini === "rapport.xlsx", "fin d'un .tmp : " + etat.telechargeFini)
                    console.log("FINI"); Qt.exit(0) } }
        ''', inotify='sleep 1; mv "DL/rapport.xlsx.tmp" "DL/rapport.xlsx" && echo rapport.xlsx.tmp; exec sleep 8', fichiers=("rapport.xlsx.tmp",))

    def test_masque_pendant_un_partage(self):
        self.lancer('''
            Timer { interval: 3500; running: true; onTriggered: {
                verifier(etat.telechargeFini === "" && etat.nbActivites === 0, "rien pendant un partage : " + etat.telechargeFini)
                console.log("FINI"); Qt.exit(0) } }
        ''', inotify=self.FIN_PAR_INOTIFY, silence=True)

    def test_reglage_coupe_aucun_processus(self):
        j = self.lancer('''
            Timer { interval: 1500; running: true; onTriggered: {
                verifier(etat.telechargements.length === 0 && etat.telechargeFini === "", "réglage non : rien")
                console.log("FINI"); Qt.exit(0) } }
        ''', inotify=self.FIN_PAR_INOTIFY, reglage='({ ILE_TELECHARGEMENTS: "non" })')
        self.assertNotIn("inotifywait", j)

    def test_ecran_eteint_aucun_processus(self):
        j = self.lancer('''
            Timer { interval: 1500; running: true; onTriggered: {
                verifier(etat.telechargements.length === 0, "écran éteint : aucun relevé")
                console.log("FINI"); Qt.exit(0) } }
        ''', inotify=self.FIN_PAR_INOTIFY, ecran=False)
        self.assertNotIn("inotifywait", j)

    def test_sans_inotifywait_le_releve_regulier_reste(self):
        # inotifywait absent (le faux sort avec 4 comme le script) : repli sur le relevé régulier, qui voit la fin aussi
        self.lancer('''
            Timer { interval: 300; running: true; repeat: true; property int tours: 0
                onTriggered: {
                    tours++
                    if (tours === 4) { verifier(etat.sansInotify && !etat.surveillance, "repli : " + etat.sansInotify); Quickshell.execDetached(["mv", Quickshell.env("HOME") + "/Telechargements/doc.pdf.part", Quickshell.env("HOME") + "/Telechargements/doc.pdf"]) }
                    if (etat.telechargeFini === "" && tours < 80) return
                    verifier(etat.telechargeFini === "doc.pdf", "fin vue par le relevé : " + etat.telechargeFini)
                    console.log("FINI"); Qt.exit(0) } }
        ''', inotify="exit 4")

    def test_reprise_retrouve_inode_ancien_sans_elargir_en_continu_ni_confondre_annulation(self):
        # Aucun final ne passe la fenêtre courte : simuler deux minutes écoulées sans attendre ni changer le mtime.
        recherche = 'for a do\n  [ "$a" != "-2" ] || a=-0\n  set -- "$@" "$a"\n  shift\ndone\nexec %s "$@"' % shutil.which("find")
        j = self.lancer('''
            property int etape: 0
            Process {
                id: mutation
                property bool continu: false
                command: ["sh", "-c", continu
                    ? 'mv "$HOME/Telechargements/Unconfirmed 9.crdownload" "$HOME/Telechargements/continu.pdf"'
                    : 'mv "$HOME/Telechargements/Unconfirmed 7.crdownload" "$HOME/Telechargements/confirmation.pdf"; rm "$HOME/Telechargements/Unconfirmed 8.crdownload"']
                onExited: code => {
                    verifier(code === 0, "renommage ou annulation effectué")
                    if (continu) relectureTel.restart()
                    else reprise.start()
                }
            }
            Timer {
                id: reprise; interval: 200
                onTriggered: {
                    verifier(!etat.ecranVu && !etat.surveillance, "surveillance réellement suspendue")
                    verifier(Object.keys(etat.tailles).length === 3, "suivi conservé pendant l'interruption")
                    etat.ecranVu = true
                }
            }
            Timer {
                interval: 50; running: true; repeat: true; property int tours: 0
                onTriggered: {
                    verifier(++tours < 160, "reprise et relevés terminés")
                    if (etape === 0 && etat.telechargements.length === 3 && etat.surveillance) {
                        verifier(etat.tailles["Unconfirmed 7.crdownload"].inode !== "", "inode réellement suivi avant la pause")
                        etat.ecranVu = false
                        etape = -1
                    } else if (etape === -1 && !etat.surveillance) {
                        etape = 1; mutation.running = true
                    } else if (etape === 1 && etat.telechargeFini === "confirmation.pdf" && etat.telechargements.length === 1) {
                        verifier(etat.tailles["Unconfirmed 9.crdownload"] !== undefined, "seul le temporaire restant est suivi")
                        mutation.continu = true
                        etape = 2; mutation.running = true
                    } else if (etape === 2 && etat.telechargements.length === 0) {
                        etape = 3; fin.start()
                    }
                }
            }
            Timer {
                id: fin; interval: 500
                onTriggered: {
                    verifier(etat.nbActivites === 1 && JSON.stringify(etat.finsTel) === '["confirmation.pdf"]',
                             "seul l'inode retrouvé est annoncé, ni annulation ni ancien fichier homonyme en taille")
                    console.log("FINI"); Qt.exit(0)
                }
            }
        ''', fichiers=("Unconfirmed 7.crdownload", "Unconfirmed 8.crdownload", "Unconfirmed 9.crdownload", "ancien.pdf"),
            recherche=recherche)
        recherches = [ligne for ligne in j.splitlines() if ligne.startswith("find ")]
        self.assertGreaterEqual(sum("-cmin -2" in ligne for ligne in recherches), 3, j)
        self.assertEqual(sum("-cmin" not in ligne for ligne in recherches), 1, j)


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class Affichage(unittest.TestCase):
    def test_deux_fins_restent_visibles_et_envoyables_chacune_huit_secondes(self):
        # Vrais relevé, vérifications, activités, Timer et bloc visuel ; seul le service cloud est remplacé.
        compact = (QML / "Compact.qml").read_text()
        fondu = compact[compact.index("    component Fondu:"):compact.index("    Fondu {")]
        # Les couleurs et la police du bloc viennent du thème (c.encre, c.vert…)
        palette = "".join(re.findall(r"    readonly property (?:bool thematique|color \w+|string police): .*\n", compact[:compact.index("    Fondu {")]))
        debut = compact.index("    Fondu {\n        id: telechargementFini")
        affichage = compact[debut:compact.index("    // Pause des yeux", debut)]
        debut = compact.index("    function surEnvoiTelechargement(")
        clic = compact[debut:compact.index("    // Sur l'indicateur Cloud", debut)]
        ile = (QML / "Ile.qml").read_text()
        action = re.search(r"compact\.surEnvoiTelechargement\(e\.x, e\.y\) \? \((.*?)\)\n", ile).group(1)
        with tempfile.TemporaryDirectory(prefix="nc-annonces-") as d:
            etat = ("pragma Singleton\nimport QtQuick\nimport Quickshell\nimport Quickshell.Io\n"
                    "import Quickshell.Services.UPower\nSingleton {\nid: etat\n"
                    "property bool ecranVu: true\nproperty bool piluleTelVisible: true\nproperty string ecranOuvert: \"\"\n" + bloc() + activites() + "}\n")
            cloud = """pragma Singleton
import QtQuick
QtObject {
    property var recus: []
    function telechargementEnvoyable(d, n) { return d.charAt(0) === "/" && (n === "a.pdf" || n === "b.pdf") }
    function recevoirTelechargement(d, n) { recus = recus.concat([d + "/" + n]); return true }
    function ouvrirPanneau() { return true }
}
"""
            root = H.preparer(d, ("Couleurs", "PetalePanneaux", "Texte", "Ico"), extra={
                "Etat.qml": etat, "CloudEtat.qml": cloud,
                "Partage.qml": "pragma Singleton\nimport QtQuick\nQtObject { property bool silence: false }",
                "Notifs.qml": "pragma Singleton\nimport QtQuick\nQtObject { property bool enPause: false }"
            }, singletons=("CloudEtat", "Partage", "Notifs", "PetalePanneaux"))
            dossier = root / "home/Telechargements"
            dossier.mkdir()
            for nom in ("a.pdf.part", "b.pdf.part"):
                (dossier / nom).write_text("contenu")
            H.faux(root, "xdg-user-dir", 'echo "%s"' % dossier)
            H.faux(root, "inotifywait",
                   'sleep 1; mv "{0}/a.pdf.part" "{0}/a.pdf"; mv "{0}/b.pdf.part" "{0}/b.pdf"; '
                   'echo a.pdf.part; echo b.pdf.part; exec sleep 25'.format(dossier))
            (root / "shell.qml").write_text(H.ENTETE + "import QtTest\nShellRoot {\n"
                + H.OUTILS + """
    property var vus: []
    property string courant: ""
    property double depuis: 0
    Component.onCompleted: Etat.pret = true
    TestCase { id: souris; name: "Annonces"; when: false }
    Window {
        id: fen; width: 650; height: 80; visible: true
        Item {
            id: c; anchors.fill: parent
            readonly property string mode: Etat.activiteType
""" + palette + fondu + affichage + clic + """
            MouseArea {
                id: zone; anchors.fill: parent
                onClicked: e => { if (c.surEnvoiTelechargement(e.x, e.y)) { """ + action + """ } }
            }
        }
    }
    function nomVisible(item) {
        if (item.visible && item.text !== undefined && /^(a|b)[.]pdf$/.test(item.text)) return item.text
        for (var i = 0; i < item.children.length; i++) {
            var n = nomVisible(item.children[i]); if (n !== "") return n
        }
        return ""
    }
    Timer {
        interval: 50; running: true; repeat: true
        onTriggered: {
            var nom = c.mode === "telechargement-fini" ? nomVisible(c) : ""
            if (nom === courant) return
            if (courant !== "") verifier(Date.now() - depuis >= 7800, courant + " remplacé trop tôt")
            courant = nom
            if (nom === "") {
                verifier(vus.length === 2, "deux fichiers lisibles, vus : " + JSON.stringify(vus))
                verifier(CloudEtat.recus.length === 2, "chaque fichier accessible au cloud")
                console.log("FINI"); Qt.exit(0); return
            }
            verifier(vus.indexOf(nom) < 0, "une seule annonce par fichier")
            vus = vus.concat([nom]); depuis = Date.now()
            cliquer.restart()
        }
    }
    Timer {
        id: cliquer; interval: 250
        onTriggered: {
            var bouton = trouver(c, "nc-cloud-envoyer-telechargement")
            verifier(bouton && bouton.visible, "bouton cloud visible pour " + courant)
            var p = bouton.mapToItem(zone, bouton.width / 2, bouton.height / 2)
            verifier(c.surEnvoiTelechargement(p.x, p.y), "bouton accessible pour " + courant)
            souris.mouseClick(zone, p.x, p.y)
            verifier(CloudEtat.recus[CloudEtat.recus.length - 1] === Etat.dossierTel + "/" + courant, "clic sur le fichier affiché")
            console.log("SURFACE : " + courant + ", bouton cloud cliqué")
        }
    }
    Timer { interval: 20000; running: true; onTriggered: { console.error("ECHEC : délai des annonces"); Qt.exit(3) } }
}
""")
            code, sortie = H.lancer(root, delai=25)
            self.assertEqual(code, 0, sortie)
            for erreur in H.ERREURS:
                self.assertNotIn(erreur, sortie, sortie)
            for nom in ("a.pdf", "b.pdf"):
                self.assertIn("SURFACE : " + nom + ", bouton cloud cliqué", sortie)
            self.assertIn("FINI", sortie, sortie)


if __name__ == "__main__":
    unittest.main()
