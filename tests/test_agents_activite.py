"""Activité multi-agents dans l'île : distinction des sessions, priorités, panneau ancré et thèmes."""
import contextlib
import io
import json
import os
from pathlib import Path
import re
import runpy
import shutil
import subprocess
import tempfile
import types
import unittest
from unittest.mock import patch

from tests import _ile_hors_ecran as H
from tests.test_refonte_ile_controle_reglages import ECHECS_QML

BIN = H.REPO / "home/.local/bin"


class NcClaudeMultiAgents(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix="nc-agents-py-")
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        m = self.m = types.ModuleType("nc_agents")
        m.__file__ = str(BIN / "nc-claude")
        exec(compile((BIN / "nc-claude").read_text(), m.__file__, "exec"), m.__dict__)
        m.HOME = str(self.root)
        m.RUN = str(self.root / "run")
        m.ETAT, m.VERROU, m.REPONSES = (str(Path(m.RUN) / n) for n in ("etat.json", "etat.lock", "reponses"))
        m.JOURNAL = str(Path(m.RUN) / "agents.log")
        m.reglage = lambda k, defaut: defaut
        m.ile_active = lambda: True
        m.terminal_actif = lambda pid: False
        m.reperer_terminal = lambda s: s.update(terminal=os.getppid(), shell=os.getppid(), classe="kitty", ecrire=True)
        m.notifier = lambda s, titre, texte, voir=False: None
        env = patch.dict(os.environ, HOME=str(self.root))
        env.start()
        self.addCleanup(env.stop)

    def etat(self):
        with contextlib.redirect_stdout(io.StringIO()) as out:
            self.m.montrer_json()
        return json.loads(out.getvalue())["sessions"]

    def test_sessions_concurrentes_sans_id_restent_distinctes(self):
        with patch.dict(os.environ, KITTY_WINDOW_ID="101"), patch("os.getppid", return_value=1101):
            self.m.lire_entree = lambda: {"cwd": "/home/user/site", "tool_name": "Bash", "tool_input": {"command": "pytest"}}
            with contextlib.redirect_stdout(io.StringIO()):
                self.m.hook_ia("codex", "tool")
        with patch.dict(os.environ, KITTY_WINDOW_ID="202"), patch("os.getppid", return_value=2202):
            self.m.lire_entree = lambda: {"cwd": "/home/user/site", "tool_name": "Bash", "tool_input": {"command": "npm test"}}
            with contextlib.redirect_stdout(io.StringIO()):
                self.m.hook_ia("codex", "tool")
        with patch.dict(os.environ, KITTY_WINDOW_ID="303"), patch("os.getppid", return_value=3303):
            self.m.lire_entree = lambda: {"workspacePaths": ["/home/user/site"]}
            with contextlib.redirect_stdout(io.StringIO()):
                self.m.hook_agy("PreInvocation")
        with patch.dict(os.environ, KITTY_WINDOW_ID="404"), patch("os.getppid", return_value=4404):
            self.m.lire_entree = lambda: {"workspacePaths": ["/home/user/site"]}
            with contextlib.redirect_stdout(io.StringIO()):
                self.m.hook_agy("PreInvocation")

        sessions = {s["id"]: s for s in self.etat()}
        codex_ids = [sid for sid, s in sessions.items() if s.get("agent") == "codex"]
        agy_ids = [sid for sid, s in sessions.items() if s.get("agent") == "antigravity"]
        self.assertEqual(len(codex_ids), 2, sessions)
        self.assertEqual(len(agy_ids), 2, sessions)

    def test_attente_fiable_non_inventee_pour_omp_et_antigravity(self):
        self.assertNotIn("omp", self.m.SIGNALENT_AUTORISATION)
        self.assertNotIn("antigravity", self.m.SIGNALENT_AUTORISATION)
        self.m.lire_entree = lambda: {
            "conversationId": "agy-conv",
            "workspacePaths": ["/home/user/app"],
            "toolCall": {"name": "run_command", "args": {"CommandLine": "git status"}},
        }
        with contextlib.redirect_stdout(io.StringIO()):
            self.m.hook_agy("PreToolUse")
        with contextlib.redirect_stdout(io.StringIO()):
            self.m.hook_agy("PostToolUse")
        sessions = {s["id"]: s for s in self.etat()}
        self.assertIn("antigravity-agy-conv", sessions)
        self.assertNotEqual(sessions["antigravity-agy-conv"]["etat"], "terminal")

    def test_plugin_omp_signaux_outils_et_will_continue(self):
        plugin = self.m.PLUGIN_OMP
        self.assertIn("tool_execution_start", plugin)
        self.assertIn("tool_execution_end", plugin)
        self.assertIn("tool_approval_requested", plugin)
        self.assertIn("willContinue", plugin)

    def test_parallel_tool_end_ne_casse_pas_une_attente_active(self):
        self.m.lire_entree = lambda: {"session_id": "s-par", "cwd": "/home/user/app", "tool_name": "Bash", "tool_input": {"command": "ls"}}
        with contextlib.redirect_stdout(io.StringIO()):
            self.m.hook_ia("omp", "tool_debut")
        self.m.lire_entree = lambda: {"session_id": "s-par", "cwd": "/home/user/app", "tool_name": "Bash", "tool_input": {"command": "rm -rf build"}}
        with contextlib.redirect_stdout(io.StringIO()):
            self.m.hook_ia("omp", "permission")
        self.m.lire_entree = lambda: {"session_id": "s-par", "cwd": "/home/user/app", "tool_name": "Read"}
        with contextlib.redirect_stdout(io.StringIO()):
            self.m.hook_ia("omp", "tool_fin")
        s = {x["id"]: x for x in self.etat()}["omp-s-par"]
        self.assertEqual(s["etat"], "terminal")


def lancer_qml(root, scenario):
    outil = runpy.run_path(str(H.REPO / "outils/rendu-ile.py"))
    reglages = root / "reglages.conf"
    reglages.write_text("ILE_ANIM=vif\nILE_RESUME_REVEIL=non\nILE_METEO=non\n")
    qml = outil["preparer"](root, "fermee", reglages, None)
    # Sans couche PanelWindow pour PanneauAgents, mais avec ses propriétés et son contenu réels
    panneau_f = qml / "PanneauAgents.qml"
    t = outil["sans_couche"](panneau_f.read_text())
    t = t.replace("    MouseArea {\n        id: clicExterieur", "    implicitWidth: 800\n    implicitHeight: 680\n    MouseArea {\n        id: clicExterieur", 1)
    panneau_f.write_text(t)

    config = root / "home/.config"
    (config / "nc/style.conf").write_text("STYLE=gruvbox\n")
    (config / "quickshell").mkdir(exist_ok=True)
    (config / "quickshell/nc-ile").symlink_to(qml)
    fichier = qml / "essai_agents_activite.qml"
    fichier.write_text(H.ENTETE + "import QtTest\nShellRoot {" + H.OUTILS + scenario, encoding="utf-8")
    env = outil["environnement"](root, root / "unused.png")
    env["XDG_CONFIG_HOME"] = str(config)
    return subprocess.run(["qs", "--no-color", "-p", str(fichier)], env=env, text=True, capture_output=True, timeout=35)


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class AgentsIleHorsEcran(unittest.TestCase):
    def test_cohabitation_priorite_panneau_modes_et_themes(self):
        with tempfile.TemporaryDirectory(prefix="nc-agents-qml-") as dossier:
            root = Path(dossier)
            r = lancer_qml(root, SCENARIO)
            journal = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, journal)
            for erreur in (*ECHECS_QML, "Unable to assign", "Binding loop"):
                self.assertNotIn(erreur, journal)
            self.assertIn("AGENTS_ILE_OK", journal)


SCENARIO = r'''
    id: test
    property int largeurE1: 900
    property int largeurE2: 240
    property string etape: "repos"
    property real xSatVeloursAvant: -1

    Ile { id: ile1; visible: true; modelData: ({ name: "ECRAN-1", width: test.largeurE1, height: 680 }) }
    Ile { id: ile2; visible: true; modelData: ({ name: "ECRAN-2", width: test.largeurE2, height: 680 }) }

    Loader {
        id: chargeurAgents
        active: !!(Agents.panneauOuvert ?? false)
        sourceComponent: PanneauAgents {
            visible: true
            ancre: Agents.panneauAncre
            bord: Agents.panneauBord
            hautReserve: 46
            onFermer: rendreFocus => Agents.fermerPanneau(rendreFocus)
        }
    }

    TestCase { id: souris; when: false }

    function luminance(c) {
        const lineaire = v => v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
        return 0.2126 * lineaire(c.r) + 0.7152 * lineaire(c.g) + 0.0722 * lineaire(c.b)
    }
    function contraste(a, b) {
        const l1 = luminance(a), l2 = luminance(b)
        return (Math.max(l1, l2) + 0.05) / (Math.min(l1, l2) + 0.05)
    }
    function verifierContrastes(item, fond) {
        if (!item || !item.visible) return 0
        const sous = item instanceof Rectangle && item.color.a === 1 ? item.color : fond
        let n = 0
        if (item instanceof Text && item.text && item.color.a > 0.5) {
            if (!verifier(contraste(sous, item.color) >= 4.5, "Contraste < 4.5 sur texte '" + item.text + "' : " + contraste(sous, item.color)))
                return -1
            n++
        }
        for (let i = 0; i < item.children.length; i++) {
            const k = verifierContrastes(item.children[i], sous)
            if (k < 0) return -1
            n += k
        }
        return n
    }
    function injecter6Sessions(maintenant) {
        Agents.donnees = {
            sessions: {
                "antigravity-1": { id: "antigravity-1", agent: "antigravity", projet: "site", etat: "travail", etape: "Analyse src/", maj: maintenant - 5 },
                "codex-1": { id: "codex-1", agent: "codex", projet: "api", etat: "terminal", etape: "pytest", question: { titre: "Autorisation Codex", texte: "Lancer pytest ?", t: maintenant - 40 }, terminal: 4242, maj: maintenant - 40 },
                "codex-2": { id: "codex-2", agent: "codex", projet: "api", etat: "travail", etape: "cargo test", maj: maintenant - 2 },
                "omp-1": { id: "omp-1", agent: "omp", projet: "ui", etat: "travail", etape: "Édition vue", maj: maintenant - 8 },
                "claude-1": { id: "claude-1", agent: "claude", projet: "docs", etat: "travail", etape: "Lecture README", maj: maintenant - 12 },
                "claude-2": { id: "claude-2", agent: "claude", projet: "core", etat: "travail", etape: "Vérification diff", maj: maintenant - 1 }
            },
            demandes: {}
        }
    }
    function pastilleVisible(fen) {
        const integre = trouver(fen.contentItem, "nc-agents-pastille")
        if (integre && integre.visible) return integre
        const sat = trouver(fen.contentItem, "nc-agents-pastille-satellite")
        if (sat && sat.visible) return sat
        return null
    }

    Timer {
        interval: 60; running: true; repeat: true
        onTriggered: {
            const tNow = Date.now() / 1000
            switch (etape) {
            case "repos":
                if (Couleurs.themeActif !== "gruvbox") return
                if (!verifier(!Agents.aActivite && !pastilleVisible(ile1) && !pastilleVisible(ile2) && !chargeurAgents.item,
                    "Une pastille ou un panneau apparaît sans activité")) return
                injecter6Sessions(tNow)
                etape = "six-sessions"
                break
            case "six-sessions": {
                const p1 = pastilleVisible(ile1)
                const p2 = pastilleVisible(ile2)
                if (!p1 || !p2) return
                if (!verifier(Agents.nbActives === 6 && Agents.nbAutres === 5 && Agents.principaleActive.id === "codex-1",
                    "La priorité ou le décompte +N est incorrect : " + Agents.nbActives)) return
                if (!verifier(p2.compacte && Etat.pilules["ECRAN-2"].width <= test.largeurE2 + 0.5,
                    "Écran étroit ECRAN-2 en débordement : " + Etat.pilules["ECRAN-2"].width)) return
                souris.mouseClick(p1, p1.width / 2, p1.height / 2)
                etape = "panneau-ouvert"
                break
            }
            case "panneau-ouvert": {
                const pan = chargeurAgents.item
                if (!pan || !pan.visible || !Agents.panneauOuvert) return
                if (!verifier(Agents.panneauEcran === "ECRAN-1" && !Etat.controleOuvert && !ile1.ouverte,
                    "Le panneau Agents doit s'ouvrir sans ouvrir PanneauControle")) return
                const c1 = trouver(pan.contentItem, "nc-agents-ligne-codex-1")
                const c2 = trouver(pan.contentItem, "nc-agents-ligne-codex-2")
                const omp = trouver(pan.contentItem, "nc-agents-ligne-omp-1")
                const cl2 = trouver(pan.contentItem, "nc-agents-ligne-claude-2")
                if (!c1 || !c2 || !omp || !cl2) return
                if (!verifier(c1.y < cl2.y && Agents.sessionsActives.length === 6,
                    "L'attente Codex n'est pas prioritaire ou liste plafonnée")) return
                const fond = trouver(pan.contentItem, "nc-agents-fond")
                if (verifierContrastes(fond, fond.color) <= 0) return
                const btnTerm = trouver(pan.contentItem, "nc-agents-terminal")
                if (!btnTerm || !btnTerm.visible) return
                const rowTerm = btnTerm.contentItem && btnTerm.contentItem.children.length > 0 ? btnTerm.contentItem.children[0] : null
                if (!rowTerm) return
                const pTerm = rowTerm.mapToItem(btnTerm, 0, 0)
                const dxTerm = Math.abs((pTerm.x + rowTerm.width / 2) - btnTerm.width / 2)
                const dyTerm = Math.abs((pTerm.y + rowTerm.height / 2) - btnTerm.height / 2)
                if (!verifier(dxTerm <= 1.5 && dyTerm <= 1.5,
                    "Bouton Terminal non centré dans son rectangle (dx=" + dxTerm + ", dy=" + dyTerm + ")")) return
                const liste = trouver(pan.contentItem, "nc-agents-liste")
                if (liste && liste.contentHeight > liste.height)
                    liste.contentY = Math.min(80, liste.contentHeight - liste.height)
                souris.mouseClick(omp, omp.width / 2, omp.height / 2)
                etape = "selection-stable"
                break
            }
            case "selection-stable": {
                if (Agents.selectionId !== "omp-1") return
                // Mise à jour en direct d'une autre session : la sélection manuelle doit tenir
                const copie = Object.assign({}, Agents.donnees.sessions)
                copie["claude-2"] = Object.assign({}, copie["claude-2"], { etape: "Commit final", maj: tNow + 5 })
                Agents.donnees = { sessions: copie, demandes: {} }
                souris.wait(30)
                if (!verifier(Agents.selectionId === "omp-1", "Mise à jour en direct a écrasé la sélection manuelle")) return
                const card = trouver(chargeurAgents.item.contentItem, "nc-agents-panneau")
                if (card) card.forceActiveFocus()
                souris.keyClick(Qt.Key_Down)
                souris.wait(20)
                if (!verifier(Agents.selectionId !== "omp-1", "Flèche bas ne déplace pas la sélection")) return
                // Escape ferme le panneau et rend le focus à la pastille
                if (card) card.forceActiveFocus()
                souris.keyClick(Qt.Key_Escape)
                etape = "apres-escape"
                break
            }
            case "apres-escape": {
                if (Agents.panneauOuvert || chargeurAgents.item) return
                const p2 = pastilleVisible(ile2)
                if (!p2) return
                // Clic sur ECRAN-2 => ouvre sur ECRAN-2, dans les bornes de l'écran étroit
                souris.mouseClick(p2, p2.width / 2, p2.height / 2)
                etape = "ecran-2"
                break
            }
            case "ecran-2": {
                const pan = chargeurAgents.item
                if (!pan || !pan.visible) return
                const card = trouver(pan.contentItem, "nc-agents-panneau")
                if (!card) return
                if (!verifier(Agents.panneauEcran === "ECRAN-2" && card.x >= 0 && card.x + card.width <= 800,
                    "Panneau hors écran ou mauvais moniteur")) return
                // Clic extérieur ferme le panneau
                const ext = trouver(pan.contentItem, "nc-agents-exterieur")
                souris.mouseClick(ext, 4, 4)
                etape = "split-sceau"
                break
            }
            case "split-sceau":
                if (Agents.panneauOuvert) return
                Reglages.style = { STYLE: "penombre" }
                Reglages.valeurs = { STYLE: "penombre", ILE_PENOMBRE_VARIANTE: "sceau" }
                etape = "verifier-sceau"
                break
            case "verifier-sceau": {
                const sceau = trouver(ile1.contentItem, "nc-penombre-sceau")
                const sat = trouver(ile1.contentItem, "nc-agents-pastille-satellite")
                if (!sceau || !sat || !sat.visible) return
                const bande = sceau.zonePrincipale
                if (!bande) return
                const cx = bande.mapToItem(ile1.contentItem, bande.width / 2, 0).x
                if (!verifier(Math.abs(cx - ile1.width / 2) < 2,
                    "Pénombre/Sceau : l'horloge centrée a dévié avec le satellite (" + cx + " vs " + (ile1.width / 2) + ")")) return
                Reglages.style = { STYLE: "penombre" }
                Reglages.valeurs = { STYLE: "penombre", ILE_PENOMBRE_VARIANTE: "grue", ILE_FORME: "point" }
                etape = "verifier-point"
                break
            }
            case "verifier-point": {
                const sat = trouver(ile1.contentItem, "nc-agents-pastille-satellite")
                const compact = trouver(ile1.contentItem, "nc-ile-fond-compact")
                if (!sat || !sat.visible || !compact || !compact.pointFerme || Math.round(compact.width) !== 10) return
                Reglages.style = { STYLE: "nord" }
                Reglages.valeurs = { STYLE: "nord", ILE_NORD_VARIANTE: "banquise", ILE_FORME: "etiree", ILE_BANDE: "non" }
                etape = "verifier-bas-nord"
                break
            }
            case "verifier-bas-nord": {
                const banquise = trouver(ile1.contentItem, "nc-nord-banquise")
                const p = pastilleVisible(ile1)
                if (!banquise || !p || ile1.empriseEnMouvement || p.opacity < 0.99 || p.scale < 0.99 || p.mapToItem(ile1.contentItem, 0, 0).y < 600) return
                if (!verifier(ile1.bordPourPanneauAgents() === "bottom", "Nord en bas doit produire bord 'bottom'")) return
                souris.mouseClick(p, p.width / 2, p.height / 2)
                etape = "verifier-bande-brut"
                break
            }
            case "verifier-bande-brut": {
                const pan = chargeurAgents.item
                if (!pan || !pan.visible || Agents.panneauBord !== "bottom") return
                const card = trouver(pan.contentItem, "nc-agents-panneau")
                if (!card || !verifier(card.y + card.height <= Agents.panneauAncre.y,
                    "Panneau en bas doit s'ouvrir au-dessus de l'ancre")) return
                Agents.fermerPanneau(false)
                Reglages.style = { STYLE: "brutaliste" }
                Reglages.valeurs = { STYLE: "brutaliste", ILE_BRUT_VARIANTE: "socle", ILE_FORME: "etiree", ILE_BANDE: "oui" }
                etape = "verifier-brut-bande"
                break
            }
            case "verifier-brut-bande": {
                const socle = trouver(ile1.contentItem, "nc-brut-socle")
                const p = pastilleVisible(ile1)
                const pilule = Etat.pilules["ECRAN-1"]
                if (!socle || !p || !pilule || Agents.panneauOuvert) return
                if (!verifier(ile1.bordPourPanneauAgents() === "top", "ILE_BANDE=oui doit centrer Brut en haut ('top')")) return
                if (!verifier(Math.abs(pilule.xEcran + pilule.width / 2 - test.largeurE1 / 2) <= 2,
                    "Brut centré attendu sur ECRAN-1")) return
                Reglages.valeurs = { STYLE: "brutaliste", ILE_BRUT_VARIANTE: "socle", ILE_FORME: "etiree", ILE_BANDE: "non" }
                etape = "verifier-brut-gauche"
                break
            }
            case "verifier-brut-gauche": {
                const socle = trouver(ile1.contentItem, "nc-brut-socle")
                const p = pastilleVisible(ile1)
                const pilule = Etat.pilules["ECRAN-1"]
                if (!socle || !p || !pilule || ile1.empriseEnMouvement) return
                if (!verifier(ile1.bordPourPanneauAgents() === "top" && Math.abs(pilule.xEcran + pilule.width / 2 - test.largeurE1 / 2) <= 2,
                    "Brut sans bande doit aussi être centré en haut")) return
                souris.mouseClick(p, p.width / 2, p.height / 2)
                etape = "theme-en-direct"
                break
            }
            case "theme-en-direct": {
                const pan = chargeurAgents.item
                if (!pan || !pan.visible || Agents.panneauBord !== "top") return
                Reglages.style = { STYLE: "solarized-clair" }
                Reglages.valeurs = { STYLE: "solarized-clair", ILE_SOLEIL_VARIANTE: "heliographe" }
                etape = "theme-clair"
                break
            }
            case "theme-clair": {
                if (Couleurs.themeActif !== "solarized-clair") return
                const pan = chargeurAgents.item
                const fond = pan ? trouver(pan.contentItem, "nc-agents-fond") : null
                if (!fond) return
                if (verifierContrastes(fond, fond.color) <= 0) return
                Reglages.style = { STYLE: "oled" }
                Reglages.valeurs = { STYLE: "oled", ILE_OLED_VARIANTE: "obturateur" }
                etape = "theme-oled"
                break
            }
            case "theme-oled": {
                if (Couleurs.themeActif !== "oled") return
                const pan = chargeurAgents.item
                const fond = pan ? trouver(pan.contentItem, "nc-agents-fond") : null
                if (!fond) return
                if (verifierContrastes(fond, fond.color) <= 0) return
                Agents.fermerPanneau(false)
                Reglages.style = { STYLE: "catppuccin" }
                Reglages.valeurs = { STYLE: "catppuccin", ILE_CATPPUCCIN_VARIANTE: "macaron" }
                etape = "catppuccin-macaron"
                break
            }
            case "catppuccin-macaron": {
                if (Couleurs.themeActif !== "catppuccin") return
                const p = trouver(ile1.contentItem, "nc-agents-pastille")
                if (!p || !p.visible) return
                if (!verifier(p.rayonEffectif >= 10, "Catppuccin macaron doit garder une pastille arrondie (rayon=" + p.rayonEffectif + ")")) return
                const capsule = trouver(ile1.contentItem, "nc-catppuccin-macaron")
                if (capsule && verifierContrastes(p, PetalePanneaux.papier) <= 0) return
                Reglages.style = { STYLE: "sakura" }
                Reglages.valeurs = { STYLE: "sakura", ILE_SAKURA_VARIANTE: "petale" }
                Appel.debut = Date.now() - 206000
                Appel.enCours = true
                ile1.limiteBarreGauche = 95
                ile1.limiteBarreDroite = 720
                etape = "sakura-appel-collision"
                break
            }
            case "sakura-appel-collision": {
                if (Couleurs.themeActif !== "sakura") return
                const capsuleSakura = trouver(ile1.contentItem, "nc-sakura")
                const pastilleAppel = trouver(ile1.contentItem, "nc-appel-pastille")
                const sat = trouver(ile1.contentItem, "nc-agents-pastille-satellite")
                const integre = trouver(ile1.contentItem, "nc-agents-pastille")
                if (!capsuleSakura || !capsuleSakura.visible || !pastilleAppel || !pastilleAppel.visible
                    || !sat || !sat.visible || ile1.empriseEnMouvement || (integre && integre.visible)) return
                if (!verifier(ile1.capsuleActive, "Sakura en appel doit conserver la capsule thématique")) return
                if (verifierContrastes(pastilleAppel, capsuleSakura.papier) <= 0) return
                if (!verifier(sat.aGauche && sat.x + sat.width < capsuleSakura.x + ile1.ilot.x,
                    "Pendant un appel, la pastille agents doit basculer à gauche de l'île (sat.x=" + sat.x + ", w=" + sat.width + ")")) return
                if (!verifier(ile1.empriseLive.x + ile1.empriseLive.width < 712 && ile1.empriseLive.x <= ile1.origineX + sat.x,
                    "L'emprise déborde encore à droite : " + (ile1.empriseLive.x + ile1.empriseLive.width))) return
                Etat.activite("appel-muet", 5000)
                etape = "sakura-toast-gauche"
                break
            }
            case "sakura-toast-gauche": {
                const compact = trouver(ile1.contentItem, "nc-ile-fond-compact")
                const sat = trouver(ile1.contentItem, "nc-agents-pastille-satellite")
                if (!compact || ile1.capsuleActive || !sat || !sat.visible || ile1.empriseEnMouvement
                    || Math.abs(sat.x - (compact.x - sat.width - 8)) > 2) return
                if (!verifier(compact.color.toString() === "#fff8f5" && ile1.piluleThematique && ile1.surfaceThematique,
                    "Sakura toast doit suivre le thème clair (#fff8f5, obtenu " + compact.color + ")")) return
                if (verifierContrastes(compact, compact.color) <= 0) return
                if (!verifier(sat.aGauche && sat.x + sat.width < compact.x,
                    "La pastille agents doit apparaître directement à gauche (sat.x=" + sat.x + ", w=" + sat.width + ", compact.x=" + compact.x + ")")) return
                if (!verifier(ile1.empriseLive.x + ile1.empriseLive.width < 712
                    && ile1.empriseLive.x <= ile1.origineX + sat.x,
                    "L'emprise déborde encore à droite : " + (ile1.empriseLive.x + ile1.empriseLive.width))) return
                Etat.activiteType = ""
                Appel.enCours = false
                ile1.limiteBarreGauche = 95
                ile1.limiteBarreDroite = 690
                Notifs.lus = ({})
                Notifs.revenues = [{ id: "demo", appName: "Test", summary: "Msg", body: "Corps", actions: [], synthetique: true }]
                Reglages.style = { STYLE: "dracula" }
                Reglages.valeurs = { STYLE: "dracula", ILE_DRACULA_VARIANTE: "velours", ILE_BANDE: "oui" }
                etape = "dracula-velours-avant-notifs"
                break
            }
            case "dracula-velours-avant-notifs": {
                const velours = trouver(ile1.contentItem, "nc-dracula-velours")
                const sat = trouver(ile1.contentItem, "nc-agents-pastille-satellite")
                if (!velours || !sat || !sat.visible || !sat.aGauche || ile1.empriseEnMouvement || ile1.ouverte) return
                const cibleAvant = Math.max(4, Math.min(ile1.width - sat.width - 6, sat.bordGauchePilule - sat.width - 8))
                if (Math.abs(sat.x - cibleAvant) > 0.5) return
                test.xSatVeloursAvant = sat.x
                Etat.ouvrirContexte("ECRAN-1", "notifications")
                etape = "dracula-velours-notifs"
                break
            }
            case "dracula-velours-notifs": {
                const sat = trouver(ile1.contentItem, "nc-agents-pastille-satellite")
                if (!ile1.ouverte || !ile1.capsuleOuverte || !sat || !sat.visible || ile1.empriseEnMouvement) return
                if (!verifier(Math.abs(sat.x - test.xSatVeloursAvant) <= 1,
                    "La pastille satellite ne doit pas sauter à gauche à l'ouverture des notifications (" + test.xSatVeloursAvant + " -> " + sat.x + ")")) return
                Etat.fermer()
                Notifs.revenues = []
                ile1.limiteBarreGauche = 0
                ile1.limiteBarreDroite = 0
                // Disparition de la dernière session -> fermeture automatique du panneau et disparition de la pastille
                Agents.donnees = { sessions: {}, demandes: {} }
                etape = "fin-vide"
                break
            }
            case "fin-vide":
                if (Agents.aActivite || Agents.panneauOuvert || pastilleVisible(ile1) || chargeurAgents.item) return
                console.warn("AGENTS_ILE_OK")
                Qt.quit()
                break
            }
        }
    }
    Timer { interval: 30000; running: true; onTriggered: verifier(false, "Agents bloqués : " + test.etape) }
}
'''


if __name__ == "__main__":
    unittest.main()
