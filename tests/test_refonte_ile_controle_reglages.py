"""Tests dédiés à la refonte en trois volets :
1. Cartes compactes de l’île et adaptation visuelle aux thèmes (Couleurs.familleTheme).
2. Panneau Centre de contrôle dédié (PanneauControle, ControleTuile, ControleGlissiere, routage IPC & Hyprland).
3. Refonte du panneau de réglages (Parametres deux volets, ParametresSidebar par catégories, filtre Modifiés)."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

REPO = Path(__file__).resolve().parents[1]
QML = REPO / "home/.config/quickshell/nc-ile"
THEMES = REPO / "home/.local/share/nc/themes"

ECHECS_QML = ("ReferenceError", "TypeError", "Cannot assign", "Binding loop", "is not a type", "non-existent property")


def sans_couche(texte):
    propre = []
    bloc, retrait = 0, -1
    prop_couche = re.compile(r"^\s*(exclusionMode|WlrLayershell\.\w+|mask|aboveWindows|screen|focusable|exclusiveZone)\s*:")
    ancre_bool = re.compile(r"^\s*anchors\.(top|bottom|left|right)\s*:\s*(true|false)\s*$")
    for ligne in texte.splitlines():
        if retrait >= 0:
            if ligne.strip() == "" or len(ligne) - len(ligne.lstrip()) > retrait:
                continue
            retrait = -1
        if bloc > 0:
            bloc += ligne.count("{") - ligne.count("}")
            continue
        if re.match(r"^\s*(anchors|margins) \{", ligne):
            bloc = ligne.count("{") - ligne.count("}")
            continue
        if ancre_bool.match(ligne):
            continue
        if prop_couche.match(ligne):
            retrait = len(ligne) - len(ligne.lstrip())
            continue
        propre.append(ligne.replace("PanelWindow {", "FloatingWindow {"))
    return "\n".join(propre) + "\n"


class IntegrationSource(unittest.TestCase):
    def test_couche_hyprland_et_routage_controle(self):
        regles = (REPO / "home/.config/hypr/nc/regles.lua").read_text(encoding="utf-8")
        self.assertIn('name = "nc-controle"', regles)
        self.assertIn('namespace = "^nc-controle$"', regles)
        msg = (REPO / "home/.local/bin/nc-shell-msg").read_text(encoding="utf-8")
        self.assertIn("ipc call ile controle", msg)
        racc = (REPO / "home/.config/hypr/nc/raccourcis.lua").read_text(encoding="utf-8")
        self.assertIn("ipc call ile controle", racc)

    def test_themes_architecturaux_ont_leur_forme(self):
        attendus = {"apple": "encoche", "brutaliste": "rectangle", "cyberjaune": "rectangle",
                    "gruvbox": "rectangle", "matrice": "pilule", "retro": "cadre",
                    "pluie-verte": "cadre", "papier": "cadre", "everforest": "pilule"}
        for nom, forme in attendus.items():
            d = json.loads((THEMES / f"{nom}.json").read_text(encoding="utf-8"))
            self.assertEqual(d["reglages"].get("ILE_FORME"), forme, nom)


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class RefonteHorsEcran(unittest.TestCase):
    def lancer_qml(self, shell_code, reglages="", palette=None, langue="fr", faux_reglages=None, faux_commandes=None):
        with tempfile.TemporaryDirectory(prefix="nc-refonte-") as d:
            root = Path(d)
            qml_dir = root / "qml"
            shutil.copytree(QML, qml_dir)
            for f in qml_dir.glob("*.qml"):
                t = f.read_text(encoding="utf-8")
                if "PanelWindow {" in t:
                    f.write_text(sans_couche(t), encoding="utf-8")
            (root / "runtime").mkdir(mode=0o700)
            nc_cfg = root / ".config/nc"
            nc_cfg.mkdir(parents=True)
            if reglages:
                (nc_cfg / "reglages.conf").write_text(reglages, encoding="utf-8")
            if palette is not None:
                (nc_cfg / "palette-ile.json").write_text(json.dumps(palette), encoding="utf-8")
            b = root / ".local/bin"
            b.mkdir(parents=True)
            for nom_script in ("nc-ile-etat", "nc-brightness", "nc-meteo", "nc-vpn", "nc-cloud", "nc-aide-config"):
                p = b / nom_script
                p.write_text("#!/bin/sh\nexit 0\n", encoding="utf-8")
                p.chmod(0o755)
            if faux_reglages is not None:
                p = b / "nc-reglages"
                p.write_text(faux_reglages, encoding="utf-8")
                p.chmod(0o755)
            for nom, code in (faux_commandes or {}).items():
                p = b / nom
                p.write_text(code, encoding="utf-8")
                p.chmod(0o755)
            (qml_dir / "test_shell.qml").write_text(shell_code, encoding="utf-8")
            env = {k: v for k, v in os.environ.items() if k in ("PATH", "LANG", "LC_ALL")}
            env.update(
                HOME=str(root),
                XDG_CONFIG_HOME=str(root / ".config"),
                XDG_CACHE_HOME=str(root / ".cache"),
                XDG_STATE_HOME=str(root / ".local/state"),
                XDG_DATA_HOME=str(root / ".local/share"),
                XDG_RUNTIME_DIR=str(root / "runtime"),
                TMPDIR=str(root),
                QT_QPA_PLATFORM="offscreen",
                QT_QUICK_BACKEND="software",
                NC_LANGUE=langue,
            )
            if faux_commandes:
                env["PATH"] = str(b) + os.pathsep + env.get("PATH", os.defpath)
            r = subprocess.run(["qs", "--no-color", "-p", str(qml_dir / "test_shell.qml")],
                               env=env, text=True, capture_output=True, timeout=20)
            sortie = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, sortie)
            for err in ECHECS_QML:
                self.assertNotIn(err, sortie)
            return sortie

    def test_familles_themes_couleurs(self):
        cas = [
            ("STYLE=apple\nILE_FORME=encoche\nILE_RAYON=rond\n", "apple"),
            ("STYLE=brutaliste\nILE_FORME=rectangle\nILE_RAYON=carre\nILE_MAJUSCULES=oui\n", "brut"),
            ("STYLE=matrice\nILE_FORME=point\n", "matrice"),
            ("STYLE=papier\nILE_FORME=cadre\nILE_RAYON=carre\nILE_POLICE=Noto Serif\n", "editorial"),
            ("STYLE=synthwave\nILE_LUEUR=oui\nILE_RAYON=rond\n", "neon"),
            ("STYLE=noctalia\n", "noctalia"),
        ]
        for reg, attendu in cas:
            with self.subTest(attendu=attendu):
                out = self.lancer_qml(f'''import QtQuick
import Quickshell
ShellRoot {{
    Timer {{
        interval: 80; running: true; repeat: true
        onTriggered: {{
            if (Object.keys(Reglages.valeurs).length === 0) return
            console.warn("FAMILLE:" + Couleurs.familleTheme + " STYLE=" + Couleurs.themeActif + " FORME=" + Couleurs.forme)
            if (Couleurs.familleTheme !== "{attendu}") Qt.exit(3)
            Qt.quit()
        }}
    }}
    Timer {{ interval: 4000; running: true; onTriggered: {{ console.warn("TIMEOUT:" + Couleurs.familleTheme); Qt.exit(4) }} }}
}}
''', reglages=reg)
                self.assertIn("FAMILLE:" + attendu, out)

    def test_changement_de_theme_et_de_palette_sans_redemarrage(self):
        self.lancer_qml('''import QtQuick
import Quickshell
import Quickshell.Io
ShellRoot {
    id: r
    property bool change: false
    Process {
        id: applique
        command: ["sh", "-c",
            "cd \\"$HOME/.config/nc\\" && printf '%s\\\\n' 'STYLE=sakura' > style.tmp && mv style.tmp style.conf && " +
            "printf '%s\\\\n' '{\\"fond\\":\\"#f3e3e3\\",\\"sombre\\":false}' > palette.tmp && mv palette.tmp palette-ile.json"]
    }
    Timer {
        interval: 40; running: true; repeat: true
        onTriggered: {
            if (!r.change && Couleurs.familleTheme === "noctalia" && Couleurs.fond.toString() === "#101820") {
                r.change = true
                applique.running = true
            }
            if (r.change && Couleurs.familleTheme === "editorial" && Couleurs.fond.toString() === "#f3e3e3" && !Couleurs.sombre)
                Qt.quit()
        }
    }
    Timer { interval: 3000; running: true; onTriggered: Qt.exit(2) }
}
''', reglages="STYLE=noctalia\n", palette={"fond": "#101820", "sombre": True})

    def test_surface_suit_le_survol_et_la_recherche(self):
        self.lancer_qml('''import QtQuick
import QtTest
import Quickshell
ShellRoot {
    Ile {
        id: fen
        visible: true
        modelData: ({ name: "TEST", width: 1200, height: 900 })
    }
    TestCase { id: souris; when: false }
    function verifier(ok, message) {
        if (!ok) { console.error(message); Qt.exit(2); throw new Error(message) }
    }
    Timer {
        interval: 35; running: true; repeat: true
        onTriggered: {
            if (Couleurs.themeActif !== "kanagawa" || Reglages.val("ILE_ANIM_ECRANS", "") !== "TEST:aucun") return
            stop()
            const pilule = Etat.pilules["TEST"]
            const repos = Qt.size(fen.implicitWidth, fen.implicitHeight)
            verifier(repos.width === fen.modelData.width && repos.height === 56,
                     "la surface au repos doit rester une bande de la largeur de l’écran × 56 : " + repos)
            // fen.mask est nul hors écran : la zone de clic (Region) est lue dans les ressources de la fenêtre
            const zone = Array.from(fen.contentItem.resources).find(o => o.regions !== undefined && o.intersection !== undefined)
            verifier(zone?.item && zone.item.width <= pilule.width && pilule.width < 800,
                     "à côté de la pilule, la bande ne doit pas prendre les clics")
            souris.mouseMove(pilule, pilule.width / 2, pilule.height / 2)
            souris.wait(180)
            verifier(fen.survolee && !fen.ouverte && !fen.recherche && !Etat.controleOuvert,
                     "le survol seul doit agrandir l’île sans ouvrir de panneau")
            verifier(fen.implicitWidth === repos.width, "le survol ne doit pas élargir la surface")
            Etat.chercher("TEST")
            verifier(fen.recherche && fen.implicitWidth === fen.modelData.width && fen.implicitHeight === fen.modelData.height,
                     "le lanceur doit occuper l’écran pour capter les clics à l’extérieur")
            verifier(zone.item.width === fen.modelData.width, "le lanceur doit prendre les clics de tout l’écran")
            souris.mouseMove(fen.contentItem, 0, 0)
            Etat.fermer()
            souris.wait(250)
            verifier(fen.implicitWidth === repos.width && fen.implicitHeight === repos.height,
                     "la surface doit revenir sur sa bande au repos après la fermeture")
            Qt.quit()
        }
    }
    Timer { interval: 6000; running: true; onTriggered: Qt.exit(3) }
}
''', reglages="STYLE=kanagawa\nILE_ANIM_ECRANS=TEST:aucun\nILE_RESUME_REVEIL=non\n")

    def test_lanceurs_atlas_reprennent_le_format_et_la_palette_du_theme(self):
        self.lancer_qml('''import QtQuick
import QtTest
import Quickshell
ShellRoot {
    readonly property var formats: [
        ["sakura", 330, 20, "#fff8f5"], ["rose-aube", 320, 18, "#fffaf3"],
        ["retro", 358, 3, "#0a0f0a"], ["pluie-verte", 375, 2, "#04100d"],
        ["penombre", 365, 5, "#2a1917"], ["papier", 365, 5, "#f5efe0"],
        ["ocean", 418, 24, "#06192e"], ["matrice", 308, 9, "#050b07"],
        ["everforest", 354, 19, "#242f2a"], ["cyberjaune", 348, 6, "#15150e"],
        ["clair-neutre", 384, 14, "#fafbfc"],
    ]
    Ile {
        id: fen
        visible: true
        modelData: ({ name: "TEST", width: 800, height: 680 })
    }
    TestCase { id: test; when: false }
    function trouver(item, nom) {
        if (item.objectName === nom && item.visible) return item
        for (const enfant of item.children) {
            const trouve = trouver(enfant, nom)
            if (trouve) return trouve
        }
        return null
    }
    function verifier(ok, message) {
        if (!ok) { console.error(message); Qt.exit(2); throw new Error(message) }
    }
    Timer {
        interval: 35; running: true; repeat: true
        onTriggered: {
            if (Reglages.val("ILE_ANIM_ECRANS", "") !== "TEST:aucun") return
            stop()
            const fond = Etat.pilules["TEST"]
            for (const [style, largeur, rayon, couleur] of formats) {
                Reglages.valeurs = Object.assign({}, Reglages.valeurs, { STYLE: style })
                test.wait(35)
                const y = fond.yEcran, centre = fond.xEcran + fond.width / 2
                Etat.chercher("TEST")
                test.wait(35)
                const champ = trouver(fen.contentItem, "nc-spotlight-champ")
                if (PetalePanneaux.lanceurPropre !== "") {      // dessiné par le thème, sur sa couche ; la pilule reste dessous
                    const couche = fen.couche
                    verifier(champ && couche?.width > 0 && fond.opacity === 0 && couche.y === fond.y
                             && Math.abs(couche.x + couche.width / 2 - 400) <= 1, style + " : lanceur du thème absent ou mal placé")
                    Etat.fermer()
                    continue
                }
                verifier(champ?.font.pixelSize === 17, style + " : champ de recherche générique")
                verifier(fond.width === largeur && fond.radius === rayon && fond.color.toString() === couleur,
                         style + " : dimensions ou palette du panneau incorrectes")
                verifier(Math.abs(fond.xEcran + fond.width / 2 - centre) <= 1 && fond.yEcran === y,
                         style + " : le panneau n'est pas à la place de l'île")
                Etat.fermer()
            }
            Qt.quit()
        }
    }
    Timer { interval: 5000; running: true; onTriggered: Qt.exit(3) }
}
''', reglages="ILE_ANIM_ECRANS=TEST:aucun\nILE_RESUME_REVEIL=non\n",
            faux_commandes={"nc-apps": "#!/bin/sh\nprintf '[]\\n'\n"})

    def test_cartes_notifications_compactes_et_horloge_vers_centre(self):
        self.lancer_qml('''import QtQuick
import QtTest
import Quickshell
ShellRoot {
    id: test
    readonly property var themes: [
        ["sakura", "sakura", "ILE_SAKURA_VARIANTE", ["petale", "ticket", "bourgeons"]],
        ["rose-aube", "rose-aube", "ILE_ROSE_AUBE_VARIANTE", ["arche", "carnet", "medaillon"]],
        ["retro", "retro", "ILE_RETRO_VARIANTE", ["tube", "dos", "vumetre"]],
        ["pluie-verte", "pluie-verte", "ILE_PLUIE_VERTE_VARIANTE", ["averse", "journal", "colonnes"]],
        ["penombre", "penombre", "ILE_PENOMBRE_VARIANTE", ["grue", "pli", "sceau"]],
        ["papier", "papier", "ILE_PAPIER_VARIANTE", ["feuillet", "epreuve", "fiche"]],
        ["ocean", "ocean", "ILE_OCEAN_VARIANTE", ["maree", "sonar", "archipel"]],
        ["matrice", "matrice", "ILE_MATRICE_VARIANTE", ["trame", "console", "noeuds"]],
        ["everforest", "foret", "ILE_FORET_VARIANTE", ["canopee", "sentier", "clairiere"]],
        ["cyberjaune", "cyberjaune", "ILE_CYBERJAUNE_VARIANTE", ["signal", "balise", "circuit"]],
        ["clair-neutre", "neutre", "ILE_NEUTRE_VARIANTE", ["ligne", "cartouche", "galerie"]],
        ["kanagawa", "kanagawa", "ILE_KANAGAWA_VARIANTE", ["estampe", "cartouche", "ecume"]],
        ["brutaliste", "brut", "ILE_BRUT_VARIANTE", ["bloc", "double-filet", "socle"]]
    ]
    Ile { id: ile; modelData: ({ name: "ECRAN-2", width: 800, height: 680 })
        visible: true; implicitWidth: 800; implicitHeight: 680 }
    TestCase { id: souris; when: false }
    function trouver(item, nom) {
        if (item.objectName === nom && item.visible) return item
        for (const enfant of item.children) {
            const resultat = trouver(enfant, nom)
            if (resultat) return resultat
        }
        return null
    }
    function verifier(ok, message) {
        if (!ok) { console.error(message); Qt.exit(2); throw new Error(message) }
    }
    function cliquer(nom) {
        const item = trouver(ile.contentItem, nom)
        verifier(item?.visible && item.enabled, "commande inaccessible : " + nom)
        souris.mouseClick(item, item.width / 2, item.height / 2)
    }
    Timer {
        interval: 80; running: true; repeat: true
        onTriggered: {
            if (!Notifs.pret || Reglages.val("EFFETS", "") !== "aucun") return
            stop()
            Notifs.revenues = [{ id: "agenda", appName: "Agenda", summary: "Réunion", body: "",
                                 actions: [], synthetique: true }]
            for (const [style, nom, cle, variantes] of test.themes) {
                for (const variante of variantes) {
                    Notifs.revenues = [{ id: "agenda", appName: "Agenda", summary: "Réunion", body: "",
                                         actions: [], synthetique: true }]
                    const choix = cle ? { [cle]: variante } : {}
                    Reglages.valeurs = Object.assign({}, Reglages.valeurs, { STYLE: style }, choix)
                    souris.wait(40)
                    verifier(ile.variante === variante, style + " : variante " + variante + " non appliquée")
                    const prefixe = "nc-" + nom + "-"
                    if (style === "brutaliste") {
                        const pilule = Etat.pilules["ECRAN-2"]
                        const x = pilule.xEcran
                        const y = pilule.yEcran
                        verifier(Math.abs(x + pilule.width / 2 - 400) <= 1 && y < 46 && x + pilule.width < 600,
                                 "Brut : la ligne n’est pas centrée dans la barre")
                        souris.mouseMove(pilule, pilule.width / 2, pilule.height / 2)
                        souris.wait(180)
                        verifier(!ile.ouverte && !ile.recherche, "Brut : le survol ouvre une fenêtre")
                        cliquer("nc-ile-loupe")
                        souris.wait(60)
                        verifier(ile.recherche && trouver(ile.contentItem, "nc-spotlight-champ"),
                                 "Brut : la loupe n’ouvre pas le lanceur")
                        for (const espace of ["applis", "fichiers", "actions"])
                            verifier(trouver(ile.contentItem, "nc-lanceur-onglet-" + espace),
                                     "Brut : espace de recherche absent : " + espace)
                        const lanceur = ile.couche      // la tour (LanceurBrutaliste.qml) : la pilule, dessous, ne change pas
                        verifier(Math.abs(pilule.xEcran + pilule.width / 2 - 400) <= 1 && y === pilule.yEcran && lanceur?.width > 220
                                 && Math.abs(lanceur.mapToItem(ile.contentItem, lanceur.width / 2, 0).x + ile.origineX - 400) <= 1,
                                 "Brut : le lanceur ne se déploie pas au centre de la ligne")
                        Etat.fermer()
                        souris.wait(40)
                    }
                    if (style === "kanagawa") {
                        const pilule = Etat.pilules["ECRAN-2"]
                        const centre = pilule.xEcran + pilule.width / 2
                        const fermee = trouver(ile.contentItem, prefixe + variante)
                        verifier(fermee && Math.abs(centre - 400) <= 1,
                                 "Kanagawa : l’île n’est plus centrée")
                        const horloge = trouver(fermee, prefixe + "heure")
                        souris.mouseMove(horloge, horloge.width / 2, horloge.height / 2)
                        souris.wait(180)
                        cliquer("nc-ile-loupe")
                        verifier(ile.recherche, "Kanagawa : la loupe n’ouvre pas le lanceur")
                        let champ = trouver(ile.contentItem, "nc-spotlight-champ")
                        for (let i = 0; !champ?.activeFocus && i < 20; i++) {
                            souris.wait(60)
                            champ = trouver(ile.contentItem, "nc-spotlight-champ")
                        }
                        verifier(champ?.activeFocus, "Kanagawa : la saisie ne prend pas le focus")
                        const lanceur = ile.couche      // l'estampe (LanceurKanagawa.qml) : la pilule, dessous, ne bouge pas
                        verifier(Math.abs(pilule.xEcran + pilule.width / 2 - centre) <= 1 && lanceur?.width > 220
                                 && Math.abs(lanceur.mapToItem(ile.contentItem, lanceur.width / 2, 0).x + ile.origineX - 400) <= 1,
                                 "Kanagawa : le lanceur n’est pas centré")
                        Etat.fermer()
                        souris.wait(40)
                    }
                    cliquer(prefixe + "heure")
                    verifier(Etat.controleEcran === "ECRAN-2" && Etat.controleSection === "accueil" && !ile.ouverte,
                             style + "/" + variante + " : le Centre séparé ne s’ouvre pas sur le bon écran")
                    Etat.fermerControle()
                    cliquer(prefixe + "ouvrir-notifications")
                    souris.wait(40)
                    verifier(!Etat.controleOuvert && ile.ouverte && Etat.vueActive === "notifications",
                             style + "/" + variante + " : le bouton des notifications n’ouvre plus sa carte")
                    const notif = trouver(ile.contentItem, prefixe + "notif-agenda")
                    verifier(notif && notif.width > 0 && notif.height > 0 && notif.text === "Réunion",
                             style + "/" + variante + " : contenu visible absent de la carte compacte")
                    if (style === "kanagawa") {
                        cliquer(prefixe + "replier")
                        souris.wait(40)
                        verifier(!ile.ouverte && trouver(ile.contentItem, prefixe + "heure"),
                                 "Kanagawa : la carte ne revient pas à la pilule")
                    }
                    if (style === "brutaliste") {
                        const pilule = Etat.pilules["ECRAN-2"]
                        verifier(Math.abs(pilule.xEcran + pilule.width / 2 - 400) <= 1 && pilule.yEcran < 46,
                                 "Brut : la carte des notifications a perdu son centrage")
                        cliquer(prefixe + "notif-retirer-agenda")
                        souris.wait(40)
                        verifier(Notifs.revenues.length === 0 && trouver(ile.contentItem, prefixe + "notifs-vide"),
                                 "Brut : le retrait ne vide pas la carte")
                    }
                    Etat.fermer()
                }
            }
            Qt.exit(0)
        }
    }
}
''', reglages="EFFETS=aucun\nILE_ANIM_ECRANS=ECRAN-2:aucun\nILE_RESUME_REVEIL=non\n",
            faux_commandes={"nc-ile-memo": "#!/bin/sh\nexit 0\n"})

    def test_panneaux_petale_independants_de_la_variante_ile(self):
        for theme in ("sakura", "rose-aube", "retro", "pluie-verte", "penombre", "papier", "ocean", "matrice", "everforest", "cyberjaune", "clair-neutre", "brutaliste", "kanagawa", "gruvbox", "dracula", "catppuccin", "nord", "oled", "apple", "noctalia", "vaporwave", "tokyo", "synthwave", "solarized-clair"):
            with self.subTest(theme=theme):
                self.verifier_palette_panneaux(theme)

    def verifier_palette_panneaux(self, theme):
        cle, initiale, suivante = {
            "sakura": ("ILE_SAKURA_VARIANTE", "petale", "bourgeons"),
            "rose-aube": ("ILE_ROSE_AUBE_VARIANTE", "carnet", "medaillon"),
            "retro": ("ILE_RETRO_VARIANTE", "dos", "vumetre"),
            "pluie-verte": ("ILE_PLUIE_VERTE_VARIANTE", "averse", "colonnes"),
            "penombre": ("ILE_PENOMBRE_VARIANTE", "grue", "sceau"),
            "papier": ("ILE_PAPIER_VARIANTE", "feuillet", "fiche"),
            "ocean": ("ILE_OCEAN_VARIANTE", "maree", "archipel"),
            "matrice": ("ILE_MATRICE_VARIANTE", "trame", "noeuds"),
            "everforest": ("ILE_FORET_VARIANTE", "canopee", "clairiere"),
            "cyberjaune": ("ILE_CYBERJAUNE_VARIANTE", "signal", "circuit"),
            "clair-neutre": ("ILE_NEUTRE_VARIANTE", "ligne", "galerie"),
            "brutaliste": ("ILE_BRUT_VARIANTE", "bloc", "socle"),
            "kanagawa": ("ILE_KANAGAWA_VARIANTE", "estampe", "ecume"),
            "gruvbox": ("ILE_GRUVBOX_VARIANTE", "cassette", "kraft"),
            "dracula": ("ILE_DRACULA_VARIANTE", "penombre", "velours"),
            "catppuccin": ("ILE_CATPPUCCIN_VARIANTE", "mousse", "confettis"),
            "nord": ("ILE_NORD_VARIANTE", "glacier", "banquise"),
            "oled": ("ILE_OLED_VARIANTE", "obturateur", "pixels-jumeaux"),
            "apple": ("ILE_APPLE_VARIANTE", "verre-continu", "verre-double"),
            "noctalia": ("ILE_NOCTALIA_VARIANTE", "halo-adaptatif", "satellites"),
            "vaporwave": ("ILE_VAPEUR_VARIANTE", "fenetre-vhs", "arcade-flottante"),
            "tokyo": ("ILE_TOKYO_VARIANTE", "quai-de-nuit", "panneau-de-ligne"),
            "synthwave": ("ILE_SYNTHWAVE_VARIANTE", "horizon-84", "echo-rose"),
            "solarized-clair": ("ILE_SOLEIL_VARIANTE", "papier-millimetre", "heliographe"),
        }[theme]
        self.lancer_qml('''import QtQuick
import Quickshell
ShellRoot {
    readonly property string theme: "@theme@"
    readonly property bool retro: theme === "retro"
    readonly property bool roseAube: theme === "rose-aube"
    readonly property bool penombre: theme === "penombre"
    readonly property string papier: theme === "solarized-clair" ? "#fdf6e3" : theme === "synthwave" ? "#241b2f" : theme === "tokyo" ? "#1a1b26" : theme === "vaporwave" ? "#1a1033" : theme === "noctalia" ? "#2a1a22" : theme === "apple" ? "#1c1c1e" : theme === "oled" ? "#000000" : theme === "nord" ? "#2e3440" : theme === "catppuccin" ? "#1e1e2e" : theme === "dracula" ? "#282a36" : theme === "gruvbox" ? "#282828" : theme === "kanagawa" ? "#162f32" : theme === "brutaliste" ? "#282922" : theme === "clair-neutre" ? "#fafbfc" : theme === "cyberjaune" ? "#15150e" : theme === "everforest" ? "#242f2a" : theme === "matrice" ? "#050b07" : theme === "ocean" ? "#06192e" : theme === "papier" ? "#f5efe0"
        : penombre ? "#2a1917" : theme === "pluie-verte" ? "#04100d" : retro ? "#0a0f0a" : roseAube ? "#fffaf3" : "#fff8f5"
    readonly property string filet: theme === "solarized-clair" ? "#93a1a1" : theme === "synthwave" ? "#495495" : theme === "tokyo" ? "#353d57" : theme === "vaporwave" ? "#5a3a9a" : theme === "noctalia" ? "#594956" : theme === "apple" ? "#48484a" : theme === "oled" ? "#424242" : theme === "nord" ? "#505a70" : theme === "catppuccin" ? "#4c4f69" : theme === "dracula" ? "#5a5e77" : theme === "gruvbox" ? "#57514e" : theme === "kanagawa" ? "#6c8076" : theme === "brutaliste" ? "#88834e" : theme === "clair-neutre" ? "#c7ced4" : theme === "cyberjaune" ? "#71612b" : theme === "everforest" ? "#506750" : theme === "matrice" ? "#1e5c31" : theme === "ocean" ? "#235784" : theme === "papier" ? "#c9bfa5"
        : penombre ? "#755046" : theme === "pluie-verte" ? "#17463a" : retro ? "#1f5f2f" : roseAube ? "#dfdad9" : "#ebcad2"
    PanneauControle { id: ctrl; visible: true; implicitWidth: 900; implicitHeight: 650 }
    function trouver(item, nom) {
        if (item.objectName === nom) return item
        for (const enfant of item.children) {
            const trouve = trouver(enfant, nom)
            if (trouve) return trouve
        }
        return null
    }
    function verifier(ok, message) {
        if (!ok) { console.error(message); Qt.exit(2); throw new Error(message) }
    }
    function luminance(c) {
        const lineaire = v => v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
        return 0.2126 * lineaire(c.r) + 0.7152 * lineaire(c.g) + 0.0722 * lineaire(c.b)
    }
    function contraste(a, b) {
        const l1 = luminance(a), l2 = luminance(b)
        return (Math.max(l1, l2) + 0.05) / (Math.min(l1, l2) + 0.05)
    }
    function verifierStatut(texte, fond) {
        verifier(texte && texte.visible && texte.font.pixelSize >= 12, "statut absent ou trop petit")
        verifier(fond.color.a === 1 && contraste(fond.color, texte.color) >= 7, "contraste insuffisant : " + texte.text)
    }
    function verifierTextes(item, fond) {
        if (!item.visible || !item.enabled) return 0
        const surface = item instanceof Rectangle && item.color.a === 1 ? item.color : fond
        const arrierePlan = item.background
        const sousFond = arrierePlan && arrierePlan.color && arrierePlan.color.a === 1 ? arrierePlan.color : surface
        let compte = 0
        if (item instanceof Text && item.text) {
            verifier(contraste(sousFond, item.color) >= 4.5, "contraste insuffisant (" + ctrl.section + ") : " + item.text)
            compte++
        }
        for (const enfant of item.children) compte += verifierTextes(enfant, sousFond)
        return compte
    }
    Timer {
        interval: 80; running: true; repeat: true
        property int etape: 0
        property rect geometrie
        readonly property var tiroirs: ["son", "charge", "calendrier", "systeme", "sante", "meteo",
                                         "concentration", "presse", "minuteur", "fenetres"]
        onTriggered: {
            const fond = trouver(ctrl.contentItem, "nc-controle-fond")
            const carte = fond.parent
            if (etape === 0) {
                if (Couleurs.themeActif !== theme || Couleurs.fond.toString() !== "#2a1a22" || ctrl.entree !== 1) return
                verifier(fond.color.toString() === papier && fond.border.color.toString() === filet,
                         "le centre ne reprend pas le papier et le filet de " + theme)
                if (penombre) verifier(fond.color.a === 1 && fond.radius > 2, "papier opaque aux coins doux")
                if (theme === "brutaliste") verifier(fond.color.a === 1 && fond.radius === 0 && fond.border.width === 1,
                                                     "Brut : cadre plein et carré avec un seul filet")
                if (theme === "kanagawa") verifier(fond.radius === 7 && fond.border.width === 1,
                                                   "Kanagawa : le centre a perdu son filet aux coins adoucis")
                geometrie = Qt.rect(carte.x, carte.y, carte.width, carte.height)
                Reglages.valeurs = Object.assign({ STYLE: theme, EFFETS: "aucun" },
                    "@cle@" ? { "@cle@": "@suivante@" } : {})
                Etat.ouvrirControle("TEST", "reseau")
                etape++
            } else if (etape === 1) {
                const radio = trouver(fond, "nc-controle-reseau-radio")
                verifier(radio && radio.visible && radio.border.color.toString() === filet,
                         "la sous-vue réseau ne suit pas la palette commune")
                verifierStatut(trouver(radio, "nc-controle-reseau-statut"), radio)
                verifier(fond.color.toString() === papier && carte.x === geometrie.x && carte.y === geometrie.y
                          && carte.width === geometrie.width && carte.height === geometrie.height,
                         "la variante de l’île ou le passage au Wi-Fi a changé le cadre du centre")
                Etat.allerControle("bluetooth")
                etape++
            } else if (etape === 2) {
                const radio = trouver(fond, "nc-controle-bluetooth-radio")
                const statut = trouver(fond, "nc-controle-bluetooth-appareil-statut")
                if (!statut) return
                verifierStatut(trouver(radio, "nc-controle-bluetooth-statut"), radio)
                verifierStatut(statut, statut.parent.parent)
                Etat.capteursSante = true
                Etat.meteo = { temp: 18, icone: "cloud", heures: [{ h: "14:00", t: 19, icone: "cloud" }] }
                Etat.allerControle(tiroirs[0])
                etape++
            } else if (etape - 3 < tiroirs.length) {
                const section = tiroirs[etape - 3]
                verifier(ctrl.section === section && fond.color.toString() === papier
                          && carte.width === geometrie.width && carte.height === geometrie.height,
                         "cadre incohérent : " + section)
                const contenu = trouver(fond, "nc-controle-tiroir").item
                verifier(contenu && verifierTextes(contenu, fond.color) > 0, "tiroir vide : " + section)
                etape++
                if (etape - 3 < tiroirs.length) Etat.allerControle(tiroirs[etape - 3])
                else Reglages.valeurs = { STYLE: "profil-personnalise", ILE_SAKURA_VARIANTE: "bourgeons", EFFETS: "aucun" }
            } else {
                verifier(!PetalePanneaux.actif && fond.border.color.toString() !== filet && carte.width < geometrie.width,
                         "le style des panneaux a débordé sur un thème personnalisé")
                Qt.quit()
            }
        }
    }
    Timer { interval: 3000; running: true; onTriggered: Qt.exit(3) }
}
'''.replace("@theme@", theme).replace("@cle@", cle).replace("@suivante@", suivante),
            reglages=f"STYLE={theme}\nEFFETS=aucun\n" + (f"{cle}={initiale}\n" if cle else ""),
            palette={"fond": "#2a1a22", "carte": "#36252e", "gris4": "#594956",
                     "texte": "#f7dfe8", "texteSec": "#cfc0c8", "accent": "#e6bdf2"},
            faux_commandes={"nc-ile-etat": r"""#!/bin/sh
case "$1" in
  sans-media) printf 'bluetooth=on\nwifi=on\n' ;;
  bt) printf 'bt=10:20:30:40:50:60\tCasque de test\t1\taudio\t1\n' ;;
esac
""", "nc-conso": """#!/bin/sh
case "$1" in
  a-batterie) exit 0 ;;
  suivre) printf '%s\\n' '{"batterie":{"pct":19,"statut":"Discharging","watts":8,"restant":2400}}' ;;
esac
"""})

    def test_panneau_controle_ancrage_et_clavier(self):
        out = self.lancer_qml('''import QtQuick
import QtTest
import Quickshell
import "DispositionPanneaux.js" as Disposition
ShellRoot {
    id: r
    property bool ferme: false
    property int etape: 0
    property rect geometrie
    TestCase { id: clavier; name: "ClavierControle"; when: false }
    function verifier(ok, message) {
        if (!ok) { console.error(message); Qt.exit(2); throw new Error(message) }
    }
    function trouver(item, nom) {
        if (!item) return null
        if (item.objectName === nom) return item
        for (var i = 0; i < item.children.length; i++) {
            var res = trouver(item.children[i], nom)
            if (res) return res
        }
        return null
    }
    function dimensions(item) { return Qt.rect(item.x, item.y, item.width, item.height) }
    function memeCarte(panneau) {
        const actuel = dimensions(panneau)
        verifier(actuel.x === geometrie.x && actuel.y === geometrie.y && actuel.width === geometrie.width && actuel.height === geometrie.height,
                 "la carte a changé de géométrie")
    }
    function clic(item) {
        verifier(item && item.visible && item.enabled, "bouton non interactif")
        clavier.mouseClick(item, item.width / 2, item.height / 2)
    }
    Component.onCompleted: {
        const calques = { levels: { 1: [{ namespace: "nc-ile", x: -950, y: 0, w: 800, h: 56 }],
            2: [{ namespace: "noctalia-bar-left", x: -1000, y: 0, w: 36, h: 700 }],
            3: [{ namespace: "noctalia-bar-default", x: -1000, y: 660, w: 1000, h: 40 }] } }
        const selection = Disposition.barreNativeControle(calques, -1000, 0, 1000, 700, Qt.point(22, 320))
        verifier(selection?.bord === "left" && selection.emprise === 36, "barre au point du widget sur le second écran")
        const principale = Disposition.barreNativeControle(calques, -1000, 0, 1000, 700)
        verifier(principale?.bord === "bottom" && principale.emprise === 40, "barre native par défaut sous l’écran")
        verifier(Disposition.barreNativeControle(null, 0, 0, 1000, 700) === null, "absence de barre native")
    }
    PanneauControle {
        id: ctrl
        visible: true; implicitWidth: 900; implicitHeight: 350
        bord: Etat.controleBord || "top"
        ancre: Etat.controleAncre
        basReserve: 44
        onFermer: { r.ferme = true; Etat.fermerControle() }
    }
    Timer {
        interval: 180; running: true; repeat: true
        onTriggered: {
            const panneau = trouver(ctrl.contentItem, "nc-controle-panneau")
            const tiroir = trouver(ctrl.contentItem, "nc-controle-tiroir")
            const accueil = trouver(panneau, "nc-controle-accueil")
            const bt = trouver(panneau, "nc-controle-tuile-bluetooth")
            const details = trouver(bt, "nc-controle-details")
            if (r.etape === 0) {
                Etat.ouvrirControle("TEST", "accueil", "bottom", Qt.rect(296, 322, 36, 28))
                r.etape++
                return
            }
            if (r.etape === 1) {
                verifier(Math.abs(panneau.y + panneau.height + 56 - ctrl.height) < 1, "carte non ancrée en bas")
                verifier(Math.abs(panneau.x + panneau.width / 2 - 314) < 1, "carte non centrée sur le bouton")
                r.geometrie = dimensions(panneau)
                verifier(accueil.contentHeight > accueil.height + 16, "le tableau de bord doit pouvoir défiler")
                trouver(bt, "nc-controle-action").forceActiveFocus(Qt.OtherFocusReason)
                clavier.keyClick(Qt.Key_Tab)
                verifier(details.activeFocus, "Tab ne mène pas aux détails Bluetooth")
                accueil.contentY = 16       // L'utilisateur peut défiler après la mise au point automatique de Tab.
                clavier.keyClick(Qt.Key_Return)
                verifier(Etat.controleSection === "bluetooth", "Entrée n'ouvre pas Bluetooth")
                r.etape++
                return
            }
            if (r.etape === 2) {
                verifier(tiroir.item && tiroir.item.visible, "tiroir Bluetooth invisible")
                memeCarte(panneau)
                clavier.keyClick(Qt.Key_Backspace)
                verifier(ctrl.surAccueil, "Retour arrière ne revient pas à l'accueil")
                memeCarte(panneau)
                r.etape++
                return
            }
            if (r.etape === 3) {
                verifier(details.activeFocus && accueil.contentY === 16, "le retour n'a pas restauré le focus et le défilement")
                const concentration = trouver(panneau, "nc-controle-tuile-concentration")
                clic(trouver(concentration, "nc-controle-details"))
                verifier(Etat.controleSection === "concentration" && !r.ferme, "le clic n'ouvre pas le tiroir Concentration")
                memeCarte(panneau)
                const quinze = trouver(tiroir.item, "nc-controle-minuteur-15")
                quinze.forceActiveFocus(Qt.TabFocusReason)
                clavier.keyClick(Qt.Key_Space)
                verifier(Etat.controleSection === "minuteur" && Etat.minuteurFin > 0, "Espace ne démarre pas le minuteur dans son tiroir")
                memeCarte(panneau)
                clic(trouver(panneau, "nc-controle-retour"))
                verifier(Etat.controleSection === "concentration", "le bouton retour a sauté le tiroir parent")
                memeCarte(panneau)
                r.etape++
                return
            }
            if (r.etape === 4) {
                verifier(trouver(tiroir.item, "nc-controle-minuteur-15").activeFocus, "le tiroir parent n'a pas retrouvé son focus")
                Etat.ouvrirControle("TEST", "wifi", "left", Qt.rect(18, 100, 30, 32))
                verifier(Etat.controleSection === "reseau" && tiroir.item, "l'alias Wi-Fi n'ouvre pas le tiroir réseau")
                r.etape++
                return
            }
            if (r.etape === 5) {
                verifier(Math.abs(panneau.x - 56) < 1, "le tiroir direct n'est pas ancré au widget à gauche")
                r.geometrie = dimensions(panneau)
                tiroir.item.cibleMdp = ({ name: "Wi-Fi de test" })
                const mdp = trouver(tiroir.item, "nc-controle-mot-de-passe")
                mdp.forceActiveFocus()
                mdp.text = "abc"
                mdp.cursorPosition = mdp.length
                clavier.keyClick(Qt.Key_Backspace)
                verifier(Etat.controleSection === "reseau" && mdp.text === "ab", "Retour arrière a quitté le formulaire Wi-Fi")
                clavier.keyClick(Qt.Key_Escape)
                verifier(Etat.controleSection === "reseau" && !tiroir.item.cibleMdp && !mdp.text, "Échap n'a pas annulé seulement la saisie Wi-Fi")
                clavier.keyClick(Qt.Key_Escape)
                verifier(ctrl.surAccueil && !r.ferme, "Échap doit d'abord revenir à l'accueil du tiroir direct")
                memeCarte(panneau)
                clavier.keyClick(Qt.Key_Escape)
                verifier(r.ferme && !Etat.controleOuvert, "Échap ne ferme pas le panneau")
            }
            console.warn("CONTROLE_OK")
            Qt.quit()
        }
    }
}
''', reglages="ILE_ANIM=sec\n")
        self.assertIn("CONTROLE_OK", out)

    def test_panneau_controle_routes(self):
        out = self.lancer_qml('''import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
ShellRoot {
    id: r
    property int etape: 0
    property int fermetures: 0
    property int vpn: 0
    TestCase { id: entree; name: "RoutesControle"; when: false }
    Connections { target: VpnEtat; function onOuvrirPanneau() { r.vpn++ } }
    function verifier(ok, message) {
        if (!ok) { console.error(message); Qt.exit(2); throw new Error(message) }
    }
    function trouver(item, nom) {
        if (item.objectName === nom) return item
        for (const enfant of item.children) {
            const trouve = trouver(enfant, nom)
            if (trouve) return trouve
        }
        return null
    }
    function clic(nom) {
        const item = trouver(ctrl.contentItem, nom)
        verifier(item && item.visible && item.enabled, "bouton indisponible : " + nom)
        entree.mouseClick(item, item.width / 2, item.height / 2)
    }
    PanneauControle {
        id: ctrl
        visible: true; implicitWidth: 900; implicitHeight: 720
        onFermer: { r.fermetures++; Etat.fermerControle() }
    }
    Process {
        id: lireJournal
        command: ["cat", Quickshell.env("HOME") + "/routes"]
        stdout: StdioCollector { id: journal }
        onExited: code => {
            const commandes = journal.text.trim().split("\\n").sort()
            verifier(code === 0 && commandes.join("\\n") === "eval nc.mode_jeu()\\nfenetre|Son et luminosité\\nmsg panel-open control-center network\\nnetwork-editor",
                     "commandes inattendues : " + journal.text)
            console.warn("ROUTES_CONTROLE_OK")
            Qt.quit()
        }
    }
    Timer {
        interval: 180; running: true; repeat: true
        onTriggered: {
            if (r.etape === 0) {
                Etat.batteriePc = false
                Etat.ouvrirControle("TEST", "charge")
                verifier(Etat.controleSection === "systeme", "Batterie indisponible n'a pas de repli")
                verifier(trouver(ctrl.contentItem, "nc-controle-reglages").section === "", "Système ouvre des réglages sans rapport")
                Etat.ouvrirControle("TEST", "inconnue")
                verifier(ctrl.surAccueil, "une route inconnue donne un tiroir vide")
                Etat.ouvrirControle("TEST", "son")
            } else if (r.etape === 1) {
                trouver(ctrl.contentItem, "nc-controle-reglages").forceActiveFocus()
                entree.keyClick(Qt.Key_Return)
                verifier(r.fermetures === 1 && !Etat.controleOuvert, "les réglages Audio ne ferment pas le centre")
                Etat.ouvrirControle("TEST", "reseau")
            } else if (r.etape === 2) {
                clic("nc-controle-reglages-reseau")
                verifier(r.fermetures === 2 && !Etat.controleOuvert, "les réglages réseau ne sont pas un tiroir natif")
                Etat.ouvrirControle("TEST", "accueil")
                Etat.allerControle("jeu")
                verifier(ctrl.surAccueil && !ctrl.outils.some(outil => outil.id === "jeu"),
                         "le Mode jeu a encore un tiroir en plus du bouton")
                clic("nc-controle-tuile-jeu")
                verifier(ctrl.surAccueil && Etat.controleOuvert, "le bouton Jeu ne reste pas sur l’accueil")
            } else if (r.etape === 3) {
                const tuile = trouver(ctrl.contentItem, "nc-controle-tuile-vpn")
                verifier(!tuile.aDetails, "la tuile VPN a encore deux boutons pour la même fenêtre")
                entree.mouseClick(trouver(tuile, "nc-controle-action"), 10, 10)
                verifier(r.vpn === 1 && r.fermetures === 3 && !Etat.controleOuvert, "VPN n'ouvre pas sa fenêtre externe")
                lireJournal.running = true
            }
            r.etape++
        }
    }
}
''', reglages="ILE_ANIM=sec\n",
            faux_reglages='#!/bin/sh\nprintf "%s|%s\\n" "$1" "$2" >> "$HOME/routes"\n',
            faux_commandes={
                "nm-connection-editor": '#!/bin/sh\necho network-editor >> "$HOME/routes"\nexit 1\n',
                "noctalia": '#!/bin/sh\n[ "$1 $2" != "msg panel-open" ] || echo "$*" >> "$HOME/routes"\n',
                "hyprctl": '#!/bin/sh\n[ "$1" != eval ] || echo "$*" >> "$HOME/routes"\n',
            })
        self.assertIn("ROUTES_CONTROLE_OK", out)

    def test_parametres_sidebar_et_filtre_modifies(self):
        faux = '''#!/usr/bin/env python3
import json, sys
if sys.argv[1:2] == ["catalogue"]:
    print(json.dumps([
        dict(cle="ILE_STYLE", section="Île", sectionNom="Île", nom="Couleurs", genre="choix", defaut="terminal",
             aide="Style de l'île.", choix=[["terminal", "Terminal"], ["noir", "Noire"]], mini=0, maxi=0, pas=1,
             unite="", zero="", valeur="noir", affiche="Noire", modifie=True, groupe="ile"),
        dict(cle="ILE_DATE", section="Île", sectionNom="Île", nom="Date", genre="ouinon", defaut="oui",
             aide="Afficher la date.", choix=[["oui", "Oui"], ["non", "Non"]], mini=0, maxi=0, pas=1,
             unite="", zero="", valeur="oui", affiche="Oui", modifie=False, groupe="ile"),
        dict(cle="FENETRES_ARRONDI", section="Fenêtres", sectionNom="Fenêtres", nom="Arrondi", genre="entier", defaut="14",
             aide="Rayon des fenêtres.", choix=[], mini=0, maxi=30, pas=1,
             unite="px", zero="", valeur="20", affiche="20 px", modifie=True, groupe="hypr"),
    ], ensure_ascii=False))
'''
        out = self.lancer_qml('''import QtQuick
import Quickshell
ShellRoot {
    id: r
    property int etape: 0
    function trouver(item, nom) {
        if (!item) return null
        if (item.objectName === nom) return item
        for (var i = 0; i < item.children.length; i++) {
            var res = trouver(item.children[i], nom)
            if (res) return res
        }
        return null
    }
    Parametres { id: p }
    Timer {
        interval: 150; running: true; repeat: true
        onTriggered: {
            if (r.etape === 0) { p.afficher(Quickshell.screens[0].name); r.etape++; return }
            if (p.enCours || p.catalogue.length === 0) return
            if (r.etape === 1) {
                if (p.nbModifies !== 2) { console.error("nbModifies attendu 2, eu " + p.nbModifies); Qt.exit(2) }
                if (!trouver(p.contentItem, "nc-reglages-filtre-modifies")) { console.error("filtre modifiés absent"); Qt.exit(3) }
                if (!trouver(p.contentItem, "nc-reglages-titre-section")) { console.error("titre de section absent"); Qt.exit(4) }
                p.filtreModifies = true
                r.etape++
                return
            }
            if (r.etape === 2) {
                if (p.visibles.length !== 2) { console.error("filtre modifiés doit montrer 2 lignes, eu " + p.visibles.length); Qt.exit(5) }
                p.allerSection("Fenêtres")
                if (p.filtreModifies || p.section !== "fenetres" || p.visibles.length !== 1) {
                    console.error("allerSection doit quitter le filtre modifiés"); Qt.exit(6)
                }
                Reglages.valeurs = { STYLE: "penombre", ILE_PENOMBRE_VARIANTE: "pli" }
                r.etape++
                return
            }
            if (r.etape === 3) {
                const tout = trouver(p.contentItem, "nc-reglages-tout")
                const fond = tout.children[0]
                const titre = trouver(tout, "nc-reglages-titre-section")
                if (!Qt.colorEqual(fond.color, "#2a1917") || fond.color.a !== 1
                    || !Qt.colorEqual(fond.border.color, "#755046") || !Qt.colorEqual(p.fondControle, "#37211e")
                    || !Qt.colorEqual(p.accentReglages, "#e1977e") || titre.font.family !== PetalePanneaux.titre) {
                    console.error("les réglages ne reprennent pas le papier, les contrôles et les titres sépia")
                    Qt.exit(7)
                    return
                }
                Reglages.valeurs = { STYLE: "kanagawa" }
                r.etape++
                return
            }
            if (r.etape === 4) {
                const fond = trouver(p.contentItem, "nc-reglages-tout").children[0]
                const actif = trouver(p.contentItem, "nc-reglages-tab-fenetres")
                if (!Qt.colorEqual(fond.color, "#162f32") || !Qt.colorEqual(fond.border.color, "#6c8076")
                    || !actif?.visible || !Qt.colorEqual(actif.color, "#274447")) {
                    console.error("Kanagawa : les réglages perdent le cadre d’encre ou la sélection du rail")
                    Qt.exit(8)
                    return
                }
                console.warn("PARAMETRES_REFONTE_OK")
                Qt.quit()
            }
        }
    }
}
''', faux_reglages=faux)
        self.assertIn("PARAMETRES_REFONTE_OK", out)


if __name__ == "__main__":
    unittest.main()
