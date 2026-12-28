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

    def test_preinvocation_rafraichit_heartbeat_sans_effacer_etapes(self):
        self.m.lire_entree = lambda: {"conversationId": "c1", "workspacePaths": ["/home/user/site"]}
        with contextlib.redirect_stdout(io.StringIO()):
            self.m.hook_agy("PreInvocation")
        self.m.lire_entree = lambda: {"conversationId": "c1", "workspacePaths": ["/home/user/site"],
                                      "toolCall": {"name": "read_file", "args": {"path": "a.py"}}}
        with contextlib.redirect_stdout(io.StringIO()):
            self.m.hook_agy("PostToolUse")
        avant = json.loads(Path(self.m.ETAT).read_text())["sessions"]["antigravity-c1"]
        with self.m.Etat() as d:
            d["sessions"]["antigravity-c1"]["maj"] = avant["maj"] - 100
        self.m.lire_entree = lambda: {"conversationId": "c1", "workspacePaths": ["/home/user/site"]}
        with contextlib.redirect_stdout(io.StringIO()):
            self.m.hook_agy("PreInvocation")
        apres = json.loads(Path(self.m.ETAT).read_text())["sessions"]["antigravity-c1"]
        self.assertEqual(apres["etat"], "travail")
        self.assertGreater(apres["maj"], avant["maj"] - 50)
        self.assertEqual(len(apres["etapes"]), len(avant["etapes"]))

    def test_id_secours_stable_par_panneau_meme_avec_ppid_different(self):
        with patch.dict(os.environ, KITTY_WINDOW_ID="77"):
            with patch("os.getppid", return_value=7001):
                self.m.lire_entree = lambda: {"workspacePaths": ["/home/user/site"]}
                with contextlib.redirect_stdout(io.StringIO()):
                    self.m.hook_agy("PreInvocation")
            with patch("os.getppid", return_value=7002):
                self.m.lire_entree = lambda: {"workspacePaths": ["/home/user/site"],
                                              "toolCall": {"name": "run_command", "args": {"CommandLine": "ls"}}}
                with contextlib.redirect_stdout(io.StringIO()):
                    self.m.hook_agy("PostToolUse")
            self.assertEqual(len([s for s in self.etat() if s["agent"] == "antigravity"]), 1)
            with patch("os.getppid", return_value=7003):
                self.m.lire_entree = lambda: {"workspacePaths": ["/home/user/site"], "fullyIdle": True}
                with contextlib.redirect_stdout(io.StringIO()):
                    self.m.hook_agy("Stop")
        s = [s for s in self.etat() if s["agent"] == "antigravity"][0]
        self.assertEqual(s["etat"], "fini")

    def test_nom_commande_ne_fuite_pas_arguments_prives(self):
        self.assertEqual(self.m.nom_commande("printf ExemplePrive"), "printf")
        self.assertEqual(self.m.nom_commande("echo SECRET_TOKEN"), "echo")
        self.assertEqual(self.m.nom_commande("git status -sb"), "git status")
        self.assertEqual(self.m.nom_commande("sudo --user=ComptePrive true"), "true")
        self.assertEqual(self.m.nom_commande("sudo -u ComptePrive true"), "true")
        self.assertEqual(self.m.nom_commande("env -u NOM_PRIVE printf ok"), "printf")
        self.assertEqual(self.m.nom_commande("nice -n 5 make"), "make")
        self.assertEqual(self.m.nom_commande("timeout -k 5 30s pytest"), "pytest")
        self.assertEqual(self.m.nom_commande("sudo --user=ComptePrive"), self.m.T("commande", "command"))

    def test_id_secours_distingue_tmux_dans_meme_fenetre_kitty(self):
        with patch.dict(os.environ, KITTY_WINDOW_ID="99", TMUX_PANE="%1"), patch("os.getppid", return_value=5001):
            self.m.lire_entree = lambda: {"cwd": "/home/user/site", "tool_name": "Bash", "tool_input": {"command": "ls"}}
            with contextlib.redirect_stdout(io.StringIO()):
                self.m.hook_ia("codex", "tool")
        with patch.dict(os.environ, KITTY_WINDOW_ID="99", TMUX_PANE="%2"), patch("os.getppid", return_value=5001):
            self.m.lire_entree = lambda: {"cwd": "/home/user/site", "tool_name": "Bash", "tool_input": {"command": "pwd"}}
            with contextlib.redirect_stdout(io.StringIO()):
                self.m.hook_ia("codex", "tool")
        codex = [s for s in self.etat() if s.get("agent") == "codex"]
        self.assertEqual(len(codex), 2, codex)

    def test_omp_echec_ne_compte_pas_les_modifications(self):
        self.m.lire_entree = lambda: {"session_id": "omp-diff", "cwd": "/home/user/site",
                                      "tool_name": "edit", "toolCallId": "c1",
                                      "tool_input": {"new_string": "a\nb\n", "old_string": "c\n"}}
        with contextlib.redirect_stdout(io.StringIO()):
            self.m.hook_ia("omp", "tool_debut")
            s_deb = json.loads(Path(self.m.ETAT).read_text())["sessions"]["omp-omp-diff"]
            self.assertTrue(s_deb.get("outil_actif"))
            self.m.lire_entree = lambda: {"session_id": "omp-diff", "cwd": "/home/user/site",
                                          "tool_name": "edit", "toolCallId": "c1", "erreur": True}
            self.m.hook_ia("omp", "tool_fin")
        s = json.loads(Path(self.m.ETAT).read_text())["sessions"]["omp-omp-diff"]
        self.assertEqual((s["ajouts"], s["retraits"]), (0, 0))
        self.assertFalse(s.get("outil_actif"))
        with contextlib.redirect_stdout(io.StringIO()):
            self.m.lire_entree = lambda: {"session_id": "omp-diff", "cwd": "/home/user/site",
                                          "tool_name": "edit", "toolCallId": "c2",
                                          "tool_input": {"new_string": "a\nb\n", "old_string": "c\n"}}
            self.m.hook_ia("omp", "tool_debut")
            self.m.lire_entree = lambda: {"session_id": "omp-diff", "cwd": "/home/user/site",
                                          "tool_name": "edit", "toolCallId": "c2", "erreur": False}
            self.m.hook_ia("omp", "tool_fin")
        s = json.loads(Path(self.m.ETAT).read_text())["sessions"]["omp-omp-diff"]
        self.assertEqual((s["ajouts"], s["retraits"]), (2, 1))
        self.assertFalse(s.get("outil_actif"))

    def test_parallel_posttooluse_ne_leve_pas_permission_autre_outil(self):
        # Gemini ToolPermission avec outil dans details + collision même nom d'outil
        self.m.lire_entree = lambda: {
            "session_id": "g1", "cwd": "/home/user/site", "notification_type": "ToolPermission",
            "message": "Confirm bash", "details": {"tool_name": "run_shell_command", "command": "rm -rf build"},
        }
        with contextlib.redirect_stdout(io.StringIO()):
            self.m.hook_ia("gemini", "Notification")
        for ev_faux in (
            {"session_id": "g1", "cwd": "/home/user/site", "tool_name": "read_file", "tool_input": {"path": "a.py"}},
            {"session_id": "g1", "cwd": "/home/user/site", "tool_name": "run_shell_command", "tool_input": {"command": "ls"}},
        ):
            self.m.lire_entree = lambda ev=ev_faux: ev
            with contextlib.redirect_stdout(io.StringIO()):
                self.m.hook_ia("gemini", "AfterTool")
            self.assertEqual({x["id"]: x for x in self.etat()}["gemini-g1"]["etat"], "terminal")
        self.m.lire_entree = lambda: {
            "session_id": "g1", "cwd": "/home/user/site",
            "tool_name": "run_shell_command", "tool_input": {"command": "rm -rf build"},
        }
        with contextlib.redirect_stdout(io.StringIO()):
            self.m.hook_ia("gemini", "AfterTool")
        self.assertEqual({x["id"]: x for x in self.etat()}["gemini-g1"]["etat"], "travail")

        # Attente sans outil connu (Notification) : aucune fin d'outil ne la lève, seul AfterAgent/Stop la clôt
        for ia, ntype, ev_post, ev_fin in (
            ("gemini", "ToolPermission", "AfterTool", "AfterAgent"),
            ("qwen", "permission_prompt", "PostToolUse", "Stop"),
        ):
            with self.subTest(sans_outil=ia):
                self.m.lire_entree = lambda nt=ntype: {"session_id": "s0", "cwd": "/home/user/site",
                                                       "notification_type": nt, "message": "Approve"}
                with contextlib.redirect_stdout(io.StringIO()):
                    self.m.hook_ia(ia, "Notification")
                self.m.lire_entree = lambda: {"session_id": "s0", "cwd": "/home/user/site",
                                              "tool_name": "run_shell_command", "tool_input": {"command": "ls"}}
                with contextlib.redirect_stdout(io.StringIO()):
                    self.m.hook_ia(ia, ev_post)
                self.assertEqual({x["id"]: x for x in self.etat()}[f"{ia}-s0"]["etat"], "terminal")
                self.m.lire_entree = lambda: {"session_id": "s0", "cwd": "/home/user/site"}
                with contextlib.redirect_stdout(io.StringIO()):
                    self.m.hook_ia(ia, ev_fin)
                self.assertEqual({x["id"]: x for x in self.etat()}[f"{ia}-s0"]["etat"], "fini")

        # Qwen PermissionRequest quand l'île n'est pas active
        self.m.ile_active = lambda: False
        self.m.lire_entree = lambda: {
            "session_id": "q1", "cwd": "/home/user/site",
            "tool_name": "Bash", "tool_input": {"command": "rm -rf build"},
        }
        with contextlib.redirect_stdout(io.StringIO()):
            self.m.hook_ia("qwen", "PermissionRequest")
        self.assertEqual({x["id"]: x for x in self.etat()}["qwen-q1"]["etat"], "terminal")
        for ev_faux in (
            {"session_id": "q1", "cwd": "/home/user/site", "tool_name": "Read", "tool_input": {}},
            {"session_id": "q1", "cwd": "/home/user/site", "tool_name": "Bash", "tool_input": {"command": "ls"}},
        ):
            self.m.lire_entree = lambda ev=ev_faux: ev
            with contextlib.redirect_stdout(io.StringIO()):
                self.m.hook_ia("qwen", "PostToolUse")
            self.assertEqual({x["id"]: x for x in self.etat()}["qwen-q1"]["etat"], "terminal")
        self.m.lire_entree = lambda: {
            "session_id": "q1", "cwd": "/home/user/site",
            "tool_name": "Bash", "tool_input": {"command": "rm -rf build"},
        }
        with contextlib.redirect_stdout(io.StringIO()):
            self.m.hook_ia("qwen", "PostToolUse")
        self.assertEqual({x["id"]: x for x in self.etat()}["qwen-q1"]["etat"], "travail")

        # Gemini Notification sans tool_name (forme toSerializableDetails : command ou filePath)
        self.m.lire_entree = lambda: {
            "session_id": "g2", "cwd": "/home/user/site", "notification_type": "ToolPermission",
            "message": "Confirm bash",
            "details": {"type": "exec", "title": "Confirm", "command": "rm -rf build", "rootCommand": "rm"},
        }
        with contextlib.redirect_stdout(io.StringIO()):
            self.m.hook_ia("gemini", "Notification")
        for ev_faux in (
            {"session_id": "g2", "cwd": "/home/user/site", "tool_name": "read_file", "tool_input": {"file_path": "a.py"}},
            {"session_id": "g2", "cwd": "/home/user/site", "tool_name": "run_shell_command", "tool_input": {"command": "ls"}},
        ):
            self.m.lire_entree = lambda ev=ev_faux: ev
            with contextlib.redirect_stdout(io.StringIO()):
                self.m.hook_ia("gemini", "AfterTool")
            self.assertEqual({x["id"]: x for x in self.etat()}["gemini-g2"]["etat"], "terminal")
        self.m.lire_entree = lambda: {
            "session_id": "g2", "cwd": "/home/user/site",
            "tool_name": "run_shell_command", "tool_input": {"command": "rm -rf build", "directory": "/home/user/site"},
        }
        with contextlib.redirect_stdout(io.StringIO()):
            self.m.hook_ia("gemini", "AfterTool")
        self.assertEqual({x["id"]: x for x in self.etat()}["gemini-g2"]["etat"], "travail")

        # Gemini Notification modification (filePath -> AfterTool avec file_path / absolute_path)
        for cle_chemin in ("file_path", "absolute_path"):
            with self.subTest(cle_chemin=cle_chemin):
                self.m.lire_entree = lambda: {
                    "session_id": "g3", "cwd": "/home/user/site", "notification_type": "ToolPermission",
                    "message": "Confirm edit",
                    "details": {"type": "edit", "title": "Edit", "filePath": "/home/user/site/a.py"},
                }
                with contextlib.redirect_stdout(io.StringIO()):
                    self.m.hook_ia("gemini", "Notification")
                self.m.lire_entree = lambda k=cle_chemin: {
                    "session_id": "g3", "cwd": "/home/user/site",
                    "tool_name": "replace", "tool_input": {k: "/home/user/site/b.py"},
                }
                with contextlib.redirect_stdout(io.StringIO()):
                    self.m.hook_ia("gemini", "AfterTool")
                self.assertEqual({x["id"]: x for x in self.etat()}["gemini-g3"]["etat"], "terminal")
                self.m.lire_entree = lambda k=cle_chemin: {
                    "session_id": "g3", "cwd": "/home/user/site",
                    "tool_name": "replace", "tool_input": {k: "/home/user/site/a.py", "old_string": "x"},
                }
                with contextlib.redirect_stdout(io.StringIO()):
                    self.m.hook_ia("gemini", "AfterTool")
                self.assertEqual({x["id"]: x for x in self.etat()}["gemini-g3"]["etat"], "travail")

        # Qwen : Notification permission_prompt sans outil après PermissionRequest ne doit pas effacer l'outil attendu
        self.m.lire_entree = lambda: {
            "session_id": "q2", "cwd": "/home/user/site",
            "tool_name": "Bash", "tool_input": {"command": "rm -rf build"},
        }
        with contextlib.redirect_stdout(io.StringIO()):
            self.m.hook_ia("qwen", "PermissionRequest")
        self.m.lire_entree = lambda: {
            "session_id": "q2", "cwd": "/home/user/site",
            "notification_type": "permission_prompt", "message": "Approve",
        }
        with contextlib.redirect_stdout(io.StringIO()):
            self.m.hook_ia("qwen", "Notification")
        self.m.lire_entree = lambda: {
            "session_id": "q2", "cwd": "/home/user/site",
            "tool_name": "Read", "tool_input": {"path": "a.py"},
        }
        with contextlib.redirect_stdout(io.StringIO()):
            self.m.hook_ia("qwen", "PostToolUse")
        self.assertEqual({x["id"]: x for x in self.etat()}["qwen-q2"]["etat"], "terminal")
        self.m.lire_entree = lambda: {
            "session_id": "q2", "cwd": "/home/user/site",
            "tool_name": "Bash", "tool_input": {"command": "rm -rf build"},
        }
        with contextlib.redirect_stdout(io.StringIO()):
            self.m.hook_ia("qwen", "PostToolUse")
        self.assertEqual({x["id"]: x for x in self.etat()}["qwen-q2"]["etat"], "travail")

    def test_codex_pretooluse_ne_laisse_pas_outil_actif_permanent(self):
        for cmd in ("ls", "pwd"):
            self.m.lire_entree = lambda c=cmd: {
                "session_id": "cx1", "cwd": "/home/user/site",
                "tool_name": "Bash", "tool_input": {"command": c},
            }
            with contextlib.redirect_stdout(io.StringIO()):
                self.m.hook_ia("codex", "PreToolUse")
        s = json.loads(Path(self.m.ETAT).read_text())["sessions"]["codex-cx1"]
        self.assertEqual(s["etat"], "travail")
        self.assertFalse(s.get("outil_actif"))
        self.assertNotIn("outils_en_cours", s)


def lancer_qml(root, scenario, ecrire_log=None, refus=""):
    outil = runpy.run_path(str(H.REPO / "outils/rendu-ile.py"))
    reglages = root / "reglages.conf"
    reglages.write_text("ILE_ANIM=vif\nILE_RESUME_REVEIL=non\nILE_METEO=non\n")
    qml = outil["preparer"](root, "fermee", reglages, None)
    if ecrire_log is not None:
        stub = root / "home/.local/bin/nc-claude"
        if stub.exists() or stub.is_symlink():
            stub.unlink()
        stub.write_text("#!/bin/sh\nprintf '%s\\n' \"$*\" >> \"" + str(ecrire_log) + "\"\n"
                        + ("echo '" + refus + "' >&2; exit 4\n" if refus else ""))
        stub.chmod(0o755)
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
            self.assertIn("AGENTS_ILE_OK", journal)
            for erreur in (*ECHECS_QML, "Unable to assign", "Binding loop"):
                self.assertNotIn(erreur, journal)

    def test_brouillon_ne_part_pas_a_un_autre_agent(self):
        with tempfile.TemporaryDirectory(prefix="nc-brouillon-") as dossier:
            root = Path(dossier)
            ecrire_log = root / "ecrire.log"
            scenario = r'''
    id: test
    property string etape: "init"
    Window { visible: true; width: 460; height: 700; Claude { id: page; width: 420; height: 660 } }
    TestCase { id: souris; when: false }
    Timer {
        interval: 60; running: true; repeat: true
        onTriggered: {
            const tNow = Date.now() / 1000
            switch (etape) {
            case "init":
                Agents.donnees = {
                    sessions: {
                        "sA": { id: "sA", agent: "claude", projet: "alpha", etat: "travail", etape: "A", terminal: 11, shell: 12, ecrire: true, maj: tNow - 1 },
                        "sB": { id: "sB", agent: "codex", projet: "beta", etat: "travail", etape: "B", terminal: 21, shell: 22, ecrire: true, maj: tNow - 5 }
                    }, demandes: {}
                }
                etape = "saisir"
                break
            case "saisir": {
                const msg = trouver(page, "nc-agents-msg")
                if (!msg || !msg.visible) return
                msg.forceActiveFocus()
                msg.text = "brouillon sA"
                etape = "promouvoir-b"
                break
            }
            case "promouvoir-b":
                // B passe devant A automatiquement : la carte passe à sB, le champ est vidé et Entrée n'envoie rien
                Agents.donnees = {
                    sessions: {
                        "sA": { id: "sA", agent: "claude", projet: "alpha", etat: "travail", etape: "A", terminal: 11, shell: 12, ecrire: true, maj: tNow - 5 },
                        "sB": { id: "sB", agent: "codex", projet: "beta", etat: "travail", etape: "B2", terminal: 21, shell: 22, ecrire: true, maj: tNow + 1 }
                    }, demandes: {}
                }
                etape = "verifier-apres-b"
                break
            case "verifier-apres-b": {
                const msg = trouver(page, "nc-agents-msg")
                if (!verifier(Agents.selectionId === "sB" && msg && msg.text === "",
                    "La carte sB doit vider le brouillon de sA")) return
                msg.forceActiveFocus()
                msg.accepted()
                // Retour sur sA : le brouillon de sA revient
                const ligneA = trouver(page, "nc-agents-ligne-sA")
                if (!verifier(!!ligneA, "Ligne sA introuvable")) return
                souris.mouseClick(ligneA, ligneA.width / 2, ligneA.height / 2)
                etape = "verifier-retour-a"
                break
            }
            case "verifier-retour-a": {
                const msg = trouver(page, "nc-agents-msg")
                if (!msg || msg.text !== "brouillon sA") { verifier(false, "Brouillon de sA perdu au retour sur sA"); return }
                // Maintenant sA disparaît : Entrée ne doit RIEN envoyer à sB et le texte reste
                Agents.donnees = {
                    sessions: {
                        "sB": { id: "sB", agent: "codex", projet: "beta", etat: "travail", etape: "B2", terminal: 21, shell: 22, ecrire: true, maj: tNow + 2 }
                    }, demandes: {}
                }
                etape = "taper-entree"
                break
            }
            case "taper-entree": {
                const msg = trouver(page, "nc-agents-msg")
                if (!msg) return
                msg.forceActiveFocus()
                msg.accepted()
                etape = "verifier-blocage"
                break
            }
            case "verifier-blocage": {
                const msg = trouver(page, "nc-agents-msg")
                const orph = trouver(page, "nc-agents-brouillon-orphelin")
                if (!verifier(msg && msg.text === "brouillon sA" && orph && orph.visible,
                    "Brouillon orphelin ou avis absent")) return
                console.warn("BROUILLON_OK")
                Qt.quit()
                break
            }
            }
        }
    }
    Timer { interval: 10000; running: true; onTriggered: { verifier(false, "Brouillon bloqué : " + etape); Qt.quit() } }
}
'''
            r = lancer_qml(root, scenario, ecrire_log=ecrire_log)
            journal = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, journal)
            self.assertIn("BROUILLON_OK", journal)
            for erreur in (*ECHECS_QML, "Unable to assign", "Binding loop"):
                self.assertNotIn(erreur, journal)
            ecrit = ecrire_log.read_text() if ecrire_log.exists() else ""
            self.assertEqual(ecrit, "", f"Un brouillon ne devait pas partir vers sB : {ecrit}")

    def test_envoi_refuse_rend_le_texte_et_autorisation_bloque(self):
        """nc-claude refuse (une autorisation vient de s'ouvrir) : le texte revient avec la raison ; et tant que l'état le dit, rien
        ne part : l'Entrée validerait le choix surligné."""
        with tempfile.TemporaryDirectory(prefix="nc-refus-") as dossier:
            root = Path(dossier)
            ecrire_log = root / "ecrire.log"
            scenario = r'''
    id: test
    property int etape: 0
    property real arret: 0
    Window { visible: true; width: 460; height: 700; Claude { id: page; width: 420; height: 660 } }
    function etat(e) {
        Agents.donnees = { sessions: { sA: { id: "sA", agent: "claude", projet: "alpha", etat: e, etape: "A", terminal: 11, shell: 12, ecrire: true, maj: Date.now() / 1000 } }, demandes: {} }
    }
    Timer {
        interval: 60; running: true; repeat: true
        onTriggered: {
            const msg = trouver(page, "nc-agents-msg"), avis = trouver(page, "nc-agents-brouillon-orphelin"), bouton = trouver(page, "nc-agents-envoi")
            if (etape === 0) { etat("travail"); etape++; return }
            if (etape === 1) { if (!msg || !msg.visible) return; msg.text = "continue"; msg.accepted(); verifier(msg.text === "", "champ pas vidé à l'envoi"); etape++; return }
            if (etape === 2) {
                if (msg.text === "") return
                verifier(msg.text === "continue" && avis.visible && avis.text === "texte refusé par nc-claude", "refus : " + msg.text + " / " + avis.text)
                etat("terminal"); etape++; return
            }
            if (etape === 3) {
                verifier(!bouton.enabled && avis.visible && avis.text === "Une autorisation attend : réponds-y d'abord", "envoi offert : " + avis.text)
                msg.accepted(); arret = Date.now(); etape++; return
            }
            if (etape === 4 && Date.now() - arret > 400) { verifier(msg.text === "continue", "brouillon perdu"); console.warn("REFUS_OK"); Qt.quit() }
        }
    }
    Timer { interval: 10000; running: true; onTriggered: { verifier(false, "bloqué : " + etape); Qt.quit() } }
}
'''
            r = lancer_qml(root, scenario, ecrire_log=ecrire_log, refus="nc-claude : texte refusé par nc-claude")
            journal = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, journal)
            self.assertIn("REFUS_OK", journal)
            for erreur in (*ECHECS_QML, "Unable to assign", "Binding loop"):
                self.assertNotIn(erreur, journal)
            self.assertEqual(ecrire_log.read_text(), "ecrire sA continue\n", "un seul essai, avant que l'autorisation soit connue")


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
            implicitWidth: Agents.panneauEcran === "ECRAN-2" ? test.largeurE2 : 800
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
                "antigravity-1": { id: "antigravity-1", agent: "antigravity", projet: "site", etat: "travail", etape: "Analyse src/", outil_actif: true, maj: maintenant - 300 },
                "stale-1": { id: "stale-1", agent: "claude", projet: "vieux", etat: "travail", etape: "Oubliée", outil_actif: false, maj: maintenant - 300 },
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
                if (!verifier(Agents.panneauEcran === "ECRAN-2" && card.x >= 0 && card.x + card.width <= test.largeurE2,
                    "Panneau hors écran ou mauvais moniteur (" + (card.x + card.width) + " > " + test.largeurE2 + ")")) return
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
