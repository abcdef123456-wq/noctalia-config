"""Question d'un agent (Claude, Gemini, Copilot, Codex…) laissée dans son terminal : jamais perdue.

Chaque notification d'attente garde le texte entier de la question dans l'état (pas l'extrait de la notification) et
porte « Voir », qui ouvre l'île sur cette session (faux notify-send qui répond « default », faux qs qui journalise) ;
la pilule garde l'indicateur et un clic dessus ouvre la page des agents sur cette session (QML hors écran).
Rien dans le vrai HOME : dossier temporaire, programmes simulés."""
import contextlib
import io
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import textwrap
import time
import types
import unittest
from unittest.mock import patch

REPO = Path(__file__).resolve().parents[1]
BIN = REPO / "home/.local/bin"
QML = REPO / "home/.config/quickshell/nc-ile"
LONG = ("Puis-je supprimer le dossier build/ puis relancer toute la suite de tests, sachant que cela prendra environ "
        "dix minutes et effacera les artefacts générés hier soir ? Réponds oui ou non.")


class Module(unittest.TestCase):
    """nc-claude chargé comme module, dans un dossier temporaire."""
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        m = self.m = types.ModuleType("nc_question")
        m.__file__ = str(BIN / "nc-claude")
        exec(compile((BIN / "nc-claude").read_text(), m.__file__, "exec"), m.__dict__)
        m.HOME = str(self.root)
        m.RUN = str(self.root / "run")
        m.ETAT, m.VERROU, m.REPONSES = (str(Path(m.RUN) / n) for n in ["etat.json", "etat.lock", "reponses"])
        m.JOURNAL = str(Path(m.RUN) / "agents.log")
        m.reglage = lambda k, defaut: defaut
        m.ile_active = lambda: True
        m.terminal_actif = lambda pid: False
        m.reperer_terminal = lambda s: s.update(terminal=50, shell=60, classe="kitty")
        self.notifs = []
        m.notifier = lambda s, titre, texte, voir=False: self.notifs.append((s["id"], titre, texte, voir))
        # Codex : jamais le vrai « codex --version » ni la vraie ~/.codex (CODEX_HOME retiré, HOME temporaire)
        m.version_codex = lambda: (0, 163, 0)
        env = patch.dict(os.environ)
        env.start()
        self.addCleanup(env.stop)
        os.environ.pop("CODEX_HOME", None)

    def hook(self, **ev):
        with contextlib.redirect_stdout(io.StringIO()) as sortie, patch("sys.stdin", io.StringIO(json.dumps(ev))):
            self.m.hook()
        return sortie.getvalue()

    def session(self, sid):
        return json.loads(Path(self.m.ETAT).read_text())["sessions"][sid]


class Claude(Module):
    def test_session_garde_le_chemin_reel_du_dossier(self):
        """L'espace de code de l'île compare le chemin réel (cwd_reel) au dossier du projet : un lien symbolique y mène."""
        vrai = self.root / "vrai"
        vrai.mkdir()
        lien = self.root / "lien"
        lien.symlink_to(vrai)
        self.hook(hook_event_name="UserPromptSubmit", session_id="R", cwd=str(lien))
        s = self.session("R")
        self.assertEqual(s["cwd_reel"], str(vrai.resolve()))
        self.assertEqual(s["cwd"], "~/lien")

    def test_chaque_attente_garde_la_question_entiere_et_porte_voir(self):
        for t, etat in (("permission_prompt", "terminal"), ("elicitation_dialog", "terminal"),
                        ("agent_needs_input", "terminal"), ("idle_prompt", "attente")):
            with self.subTest(t=t):
                self.notifs.clear()
                self.hook(hook_event_name="UserPromptSubmit", session_id=t, cwd="/p")
                self.hook(hook_event_name="Notification", session_id=t, cwd="/p", notification_type=t, message=LONG)
                s = self.session(t)
                self.assertEqual(s["etat"], etat)
                self.assertEqual(s["question"]["texte"], LONG)            # pas l'extrait de 120 caractères
                self.assertEqual(len(self.notifs), 1, "notification d'attente absente")
                self.assertTrue(self.notifs[0][3], "action « Voir » absente")
                self.assertLess(len(self.notifs[0][2]), len(LONG))       # la notification, elle, reste courte

    def test_idle_prompt_montre_la_derniere_reponse_entiere(self):
        reponse = "J'ai fini. " + LONG * 3
        self.hook(hook_event_name="UserPromptSubmit", session_id="A", cwd="/p")
        self.hook(hook_event_name="Stop", session_id="A", cwd="/p", last_assistant_message=reponse)
        self.hook(hook_event_name="Notification", session_id="A", cwd="/p", notification_type="idle_prompt",
                  message="Claude is waiting for your input")
        self.assertEqual(self.session("A")["question"]["texte"], reponse)

    def test_la_question_part_quand_claude_repart(self):
        # Un PostToolUse ne suffit pas : avec des outils en parallèle, un autre peut finir pendant que la question attend
        self.hook(hook_event_name="Notification", session_id="P", cwd="/p", notification_type="permission_prompt", message=LONG)
        self.hook(hook_event_name="PostToolUse", session_id="P", cwd="/p", tool_name="Read", tool_input={})
        self.assertEqual(self.session("P")["question"]["texte"], LONG)
        for suite in (dict(hook_event_name="PreToolUse", tool_name="Read", tool_input={}),
                      dict(hook_event_name="UserPromptSubmit"), dict(hook_event_name="Stop")):
            with self.subTest(suite=suite["hook_event_name"]):
                self.hook(hook_event_name="Notification", session_id="B", cwd="/p",
                          notification_type="permission_prompt", message=LONG)
                self.hook(session_id="B", cwd="/p", **suite)
                s = self.session("B")
                self.assertNotIn(s["etat"], ("terminal", "demande"))
                self.assertNotIn("question", s)

    def test_question_de_l_ile_laissee_au_terminal(self):
        # AskUserQuestion : carte dans l'île ; pas de réponse (retour au terminal) : la question reste en vue
        self.m.attendre = lambda ident, pid: None
        os.environ["NC_CLAUDE_SYNC"] = "1"
        self.addCleanup(os.environ.pop, "NC_CLAUDE_SYNC", None)
        self.hook(hook_event_name="PreToolUse", session_id="C", cwd="/p", tool_name="AskUserQuestion",
                  tool_input={"questions": [{"question": "Quelle base ?", "options": [{"label": "Postgres"}, {"label": "SQLite"}]}]})
        s = self.session("C")
        self.assertEqual(s["etat"], "terminal")
        self.assertEqual(s["question"]["texte"], "Quelle base ?\n• Postgres\n• SQLite")

    def test_reponse_longue_rendue_entiere(self):
        """L'île renvoie le libellé qu'elle a reçu : coupé, Claude recevrait une réponse qui n'existe pas."""
        longue = "PostgreSQL avec réplication logique et sauvegarde chaque nuit"
        vues = []

        def attendre(ident, pid):
            vues.append(json.loads(Path(self.m.ETAT).read_text())["demandes"][ident])
            return "choix:" + vues[0]["options"][0]
        self.m.attendre = attendre
        os.environ["NC_CLAUDE_SYNC"] = "1"
        self.addCleanup(os.environ.pop, "NC_CLAUDE_SYNC", None)
        sortie = self.hook(hook_event_name="PreToolUse", session_id="C", cwd="/p", tool_name="AskUserQuestion",
                           tool_input={"questions": [{"question": "Quelle base ?", "options": [{"label": longue}, {"label": "SQLite"}]}]})
        self.assertEqual(json.loads(sortie)["hookSpecificOutput"]["updatedInput"]["answers"], {"Quelle base ?": longue})

    def test_notif_ouverte_sans_notification(self):
        # os.kill(-1, 0) réussissait toujours : idle_prompt ne notifiait jamais
        self.assertFalse(self.m.notif_ouverte({}, "X"))
        moi = "%d:%s" % (os.getpid(), self.m.debut_pid(os.getpid()))      # « pid:démarrage », comme notification()
        self.assertTrue(self.m.notif_ouverte({"notifs": {"X": moi}}, "X"))
        self.assertFalse(self.m.notif_ouverte({"notifs": {"X": "%d:1" % os.getpid()}}, "X"))   # pid repris par un autre


class Autorisation(Module):
    """Ce qu'on autorise depuis l'île est montré en entier ; sinon, l'accord ne compte pas."""
    FIN = "; rm -rf ~/Documents"
    REGLES = [{"type": "addRules", "rules": [{"toolName": "Bash", "ruleContent": "npm test:*"}, {"toolName": "Read"}],
               "behavior": "allow", "destination": "localSettings"}]
    SUITE = "\n“Always”: Bash(npm test:*), Read"

    def demander(self, reponse, outil, **args):
        """La demande telle que l'île la lit, et la sortie du hook après cette réponse."""
        vues = []

        def attendre(ident, pid):
            vues.append(json.loads(Path(self.m.ETAT).read_text())["demandes"][ident])
            return reponse
        self.m.attendre = attendre
        sortie = self.hook(hook_event_name="PermissionRequest", session_id="S", cwd="/p", tool_name=outil, tool_input=args,
                           permission_suggestions=self.REGLES)
        return vues[0], sortie

    def test_commande_longue_montree_jusqu_a_la_fin(self):
        for outil, args in (("Bash", {"command": "x" * 900 + self.FIN}), ("WebFetch", {"url": "https://exemple.org/?" + "a=1&" * 200 + self.FIN}),
                            ("mcp__serveur__executer", {"sql": "y" * 900 + self.FIN}), ("Inconnu", {"texte": "z" * 900 + self.FIN})):
            with self.subTest(outil=outil):
                d, sortie = self.demander("oui", outil, **args)
                self.assertIn(self.FIN, d["detail"])
                self.assertFalse(d["coupe"])
                self.assertEqual(json.loads(sortie)["hookSpecificOutput"]["decision"]["behavior"], "allow")

    def test_outil_mcp_nomme(self):
        d, _ = self.demander("non", "mcp__github__delete_repository", repo="site")
        self.assertIn("delete_repository", d["detail"])

    def test_rien_d_invisible_ne_cache_la_fin(self):
        d, _ = self.demander("non", "Bash", command="ls" + " " * 30 + "\n\n\tvrai\u00a0\u202e\u200b\x1b[8m\r" + self.FIN)
        self.assertEqual(d["detail"], "ls" + "·" * 30 + "↵\n↵\n⇥vrai\\xa0\\u202e\\u200b\\x1b[8m\\r" + self.FIN + self.SUITE)
        self.assertIn("a\\u3164b", self.demander("non", "Bash", command="a\u3164b")[0]["detail"])

    def test_portee_de_l_accord_montree(self):
        """Hors du bac à sable, et ce que « Toujours » enregistre (une règle, ou un mode entier)."""
        d, _ = self.demander("non", "Bash", command="ls", dangerouslyDisableSandbox=True)
        self.assertIn("outside the sandbox", d["titre"])
        d, _ = self.demander("non", "Bash", command="ls")
        self.assertEqual((d["titre"], d["detail"]), ("Wants to run a command", "ls" + self.SUITE))
        self.REGLES = [{"type": "setMode", "mode": "acceptEdits", "destination": "session"}]
        self.assertIn("acceptEdits", self.demander("non", "Bash", command="ls")[0]["detail"])

    def test_deux_demandes_celle_du_terminal_n_est_pas_oubliee(self):
        """Outils en parallèle : la première passe au terminal, la seconde est autorisée ici ; écrire reste refusé."""
        def demande(commande, reponse, pendant=lambda: None):
            def attendre(ident, pid):
                pendant()
                return reponse
            self.m.attendre = attendre
            self.hook(hook_event_name="PermissionRequest", session_id="S", cwd="/p", tool_name="Bash", tool_input={"command": commande})
        for nom, jouer in (("l'une pendant l'autre", lambda: demande("b", "oui", lambda: demande("a", "terminal"))),
                           ("l'une après l'autre", lambda: (demande("a", "terminal"), demande("b", "oui")))):
            with self.subTest(nom):
                self.hook(hook_event_name="SessionStart", session_id="S", cwd="/p")
                jouer()
                self.assertEqual(self.session("S")["etat"], "terminal")
        self.hook(hook_event_name="PreToolUse", session_id="S", cwd="/p", tool_name="Bash", tool_input={"command": "c"})
        demande("c", "oui")
        self.assertEqual(self.session("S")["etat"], "travail", "réglée au terminal : on peut réécrire")

    def test_sans_la_commande_tous_les_arguments(self):
        d, _ = self.demander("non", "Bash", cmd=["rm", "-rf", "build"])
        self.assertIn('"rm", "-rf", "build"', d["detail"])

    def test_trop_long_pour_l_ile_jamais_autorise(self):
        for reponse in ("oui", "toujours"):
            with self.subTest(reponse=reponse):
                d, sortie = self.demander(reponse, "Bash", command="x" * 9000 + self.FIN)
                self.assertTrue(d["coupe"])
                self.assertEqual(sortie, "", "la question repasse dans le terminal")
                self.assertEqual(self.session("S")["etat"], "terminal")
        self.assertIn("deny", self.demander("non", "Bash", command="x" * 9000)[1], "refuser reste possible")


class AutresAgents(Module):
    def test_attente_des_autres_ia_garde_leur_question(self):
        for ia, nom, ev, fin in (("gemini", "Notification", {"notification_type": "ToolPermission", "message": LONG}, "AfterAgent"),
                                 ("copilot", "notification", {"notification_type": "permission_prompt", "message": LONG}, "agentStop"),
                                 ("qwen", "Notification", {"notification_type": "permission_prompt", "details": LONG}, "Stop")):
            with self.subTest(ia=ia):
                self.m.lire_entree = lambda: {"session_id": "X", "cwd": "/p"}
                with contextlib.redirect_stdout(io.StringIO()):
                    self.m.hook_ia(ia, "UserPromptSubmit")
                    self.m.lire_entree = lambda: dict(ev, session_id="X", cwd="/p")
                    self.m.hook_ia(ia, nom)
                s = self.session(ia + "-X")
                self.assertEqual((s["etat"], s["question"]["texte"]), ("terminal", LONG))
                self.m.lire_entree = lambda: {"session_id": "X", "cwd": "/p", "tool_name": "read_file", "tool_input": {}}
                with contextlib.redirect_stdout(io.StringIO()):
                    self.m.hook_ia(ia, "PostToolUse" if ia != "gemini" else "AfterTool")
                # Outil attendu inconnu : une fin d'outil ne lève pas l'attente, seule la fin de l'agent le fait
                s = self.session(ia + "-X")
                self.assertEqual((s["etat"], s["question"]["texte"]), ("terminal", LONG))
                self.m.lire_entree = lambda: {"session_id": "X", "cwd": "/p"}
                with contextlib.redirect_stdout(io.StringIO()):
                    self.m.hook_ia(ia, fin)
                s = self.session(ia + "-X")
                self.assertEqual(s["etat"], "fini")
                self.assertNotIn("question", s)
        self.assertEqual(self.notifs, [], "Gemini, Copilot et Qwen ont leur propre notification : pas de doublon")

    def evenements(self, ia, *noms, **ev):
        for nom in noms:
            self.m.lire_entree = lambda: dict(ev, session_id="O", cwd="/projets/site")
            with contextlib.redirect_stdout(io.StringIO()):
                self.m.hook_ia(ia, nom)

    def test_agent_sans_notification_propre_recoit_voir(self):
        # OpenCode (son extension : permission.asked → « permission ») n'avertit pas lui-même : notre « Voir »
        self.evenements("opencode", "prompt", "permission")
        s = self.session("opencode-O")
        self.assertEqual(s["etat"], "terminal")
        self.assertEqual(len(self.notifs), 1, "notification « Voir » absente pour OpenCode")
        sid, titre, texte, voir = self.notifs[0]
        self.assertEqual((sid, voir), ("opencode-O", True))
        self.assertIn("OpenCode", titre)
        self.assertIn("site", texte)
        # Reprise (réponse donnée dans son terminal) : la session repart, et la notification sait qu'elle peut partir
        avant = s["maj"]
        time.sleep(0.01)
        self.evenements("opencode", "reprise")
        s = self.session("opencode-O")
        self.assertEqual(s["etat"], "travail")
        self.assertGreater(s["maj"], avant)

    def codex_attend(self, config=None, version=(0, 163, 0)):
        """Demande de Codex sans île (elle reste dans son terminal) ; config : contenu de ~/.codex/config.toml."""
        self.notifs.clear()
        f = self.root / ".codex/config.toml"
        if config is None:
            with contextlib.suppress(FileNotFoundError):
                f.unlink()
        else:
            f.parent.mkdir(exist_ok=True)
            f.write_text(config)
        self.m.version_codex = lambda: version
        self.m.ile_active = lambda: False
        self.m.demande(dict(session_id="Z", cwd="/p", tool_name="Bash", tool_input={"command": "ls"}), "permission", "codex")
        self.assertEqual(self.session("codex-Z")["etat"], "terminal")
        return [n for n in self.notifs if n[0] == "codex-Z" and n[3]]

    def test_codex_notifications_par_defaut_pas_de_doublon(self):
        # tui.notifications actif par défaut depuis Codex 0.59.0 : il a sa propre notification
        self.assertEqual(self.codex_attend(), [])
        self.assertEqual(self.codex_attend("[tui]\nscreen_reader_detection_done = true\n"), [])
        self.assertEqual(self.codex_attend(version=None), [], "version inconnue : pas de doublon")

    def test_codex_ancien_ou_notifications_coupees_recoit_voir(self):
        self.assertEqual(len(self.codex_attend(version=(0, 58, 0))), 1, "défaut coupé jusqu'à 0.58.0")
        self.assertEqual(len(self.codex_attend("[tui]\nnotifications = false\n")), 1)
        self.assertEqual(len(self.codex_attend('[tui]\nnotifications = ["agent-turn-complete"]\n')), 1,
                         "liste sans approval-requested")

    def test_codex_notifications_activees_dans_sa_config(self):
        self.assertEqual(self.codex_attend("[tui]\nnotifications = true\n", version=(0, 58, 0)), [])
        self.assertEqual(self.codex_attend('[tui]\nnotifications = ["approval-requested"]\n', version=(0, 58, 0)), [])
        # Config illisible : le défaut de la version
        self.assertEqual(len(self.codex_attend("[tui\n", version=(0, 50, 0))), 1)
        # $CODEX_HOME l'emporte sur ~/.codex
        autre = self.root / "codex-home"
        autre.mkdir()
        (autre / "config.toml").write_text("[tui]\nnotifications = false\n")
        os.environ["CODEX_HOME"] = str(autre)
        self.assertEqual(len(self.codex_attend("[tui]\nnotifications = true\n")), 1)

    def test_antigravity_cursor_kiro_amp_sans_attente(self):
        """Aucun de leurs événements n'est une attente : jamais de notification « Voir »."""
        for nom in self.m.AGY_EVENEMENTS:
            self.m.lire_entree = lambda: {"conversationId": "A", "workspacePaths": ["/p"],
                                          "toolCall": {"name": "run_command", "args": {"CommandLine": "ls"}}}
            with contextlib.redirect_stdout(io.StringIO()):
                self.m.hook_agy(nom)
        for ia in ("cursor", "kiro"):
            self.evenements(ia, *self.m.EVENEMENTS[ia], tool_name="read_file", tool_input={})
        self.evenements("amp", "prompt", "tool", "stop", tool="read", args={})
        self.assertEqual(self.notifs, [])
        sessions = json.loads(Path(self.m.ETAT).read_text())["sessions"]   # (cursor : sessionEnd l'a retirée)
        self.assertTrue({"antigravity-A", "kiro-O", "amp-O"} <= set(sessions))
        self.assertFalse([k for k, s in sessions.items() if s["etat"] == "terminal"])

    def test_demande_codex_sans_reponse_reste_en_vue(self):
        self.m.attendre = lambda ident, pid: None
        self.m.demande(dict(session_id="Y", cwd="/p", tool_name="Bash", tool_input={"command": "rm -rf build"}),
                       "permission", "codex")
        s = self.session("codex-Y")
        self.assertEqual(s["etat"], "terminal")
        self.assertIn("rm -rf build", s["question"]["texte"])


class HookMort(Module):
    """Une demande dont le hook meurt sans passer par son finally (SIGKILL, SIGTERM) ne reste pas bloquée dans l'île."""
    def setUp(self):
        super().setUp()
        os.makedirs(self.m.REPONSES, mode=0o700)

    def processus(self):
        p = subprocess.Popen(["sleep", "60"])
        self.addCleanup(p.wait)
        self.addCleanup(p.kill)
        return p

    def poser(self, *demandes, etat="demande"):
        with self.m.Etat() as d:
            d["sessions"]["S"] = {"id": "S", "etat": etat, "projet": "p", "maj": time.time()}
            for ident, plus in demandes:
                d["demandes"][ident] = dict({"id": ident, "session": "S", "genre": "permission", "titre": "t", "t": time.time()}, **plus)

    def hook(self, p):
        return {"hook": f"{p.pid}:{self.m.debut_pid(p.pid)}"}

    def lire(self):
        return json.loads(Path(self.m.ETAT).read_text())

    def test_hook_tue_puis_evenement_suivant(self):
        p = self.processus()
        self.poser(("a", self.hook(p)))
        self.assertIn("a", self.lire()["demandes"], "vivant : gardée")
        p.kill()
        p.wait()
        with self.m.Etat():
            pass
        d = self.lire()
        self.assertEqual(d["demandes"], {})
        self.assertEqual(d["sessions"]["S"]["etat"], "pret", "ni « demande » ni « terminal » : plus rien n'attend")

    def test_hook_vivant_demande_et_reponse_gardees_apres_purger(self):
        p = self.processus()
        self.poser(("a", self.hook(p)))
        f = Path(self.m.REPONSES) / "a"
        f.write_text("oui")
        self.m.purger()
        self.assertIn("a", self.lire()["demandes"])
        self.assertEqual(f.read_text(), "oui")
        self.assertEqual(self.lire()["sessions"]["S"]["etat"], "demande")

    def test_pid_reutilise_purgee(self):
        p = self.processus()
        self.poser(("a", {"hook": f"{p.pid}:1"}))
        self.assertEqual(self.lire()["demandes"], {})

    def test_ancien_format_selon_son_age(self):
        self.poser(("recente", {"t": time.time() - 590}), ("vieille", {"t": time.time() - 601}))
        self.assertEqual(list(self.lire()["demandes"]), ["recente"])
        self.assertEqual(self.lire()["sessions"]["S"]["etat"], "demande", "une demande reste")

    def test_morte_d_abord_session_gardee_tant_qu_une_autre_vit(self):
        vivant, mort = self.processus(), self.processus()
        self.poser(("v", self.hook(vivant)), ("m", self.hook(mort)))
        mort.kill()
        mort.wait()
        with self.m.Etat():
            pass
        self.assertEqual(list(self.lire()["demandes"]), ["v"])
        self.assertEqual(self.lire()["sessions"]["S"]["etat"], "demande")

    def test_session_dans_un_autre_etat_pas_touchee(self):
        p = self.processus()
        self.poser(("a", self.hook(p)), etat="travail")
        p.kill()
        p.wait()
        with self.m.Etat():
            pass
        self.assertEqual(self.lire()["sessions"]["S"]["etat"], "travail")

    def test_clic_sur_une_demande_morte(self):
        p = self.processus()
        self.poser(("a", self.hook(p)))
        p.kill()
        p.wait()
        f = Path(self.m.REPONSES) / "a"
        f.write_text("non")
        orpheline = Path(self.m.REPONSES) / "ancienne"
        orpheline.write_text("non")
        self.m.purger()
        self.assertFalse(f.exists(), "personne ne la lira")
        self.assertFalse(orpheline.exists())
        self.assertEqual(self.lire()["demandes"], {})

    def test_purger_sans_dossier_de_reponses(self):
        os.rmdir(self.m.REPONSES)
        self.m.purger()

    def test_le_hook_se_note_et_le_chemin_normal_ne_change_pas(self):
        vus = []

        def attendre(ident, pid, delai=590):
            d = self.lire()["demandes"][ident]
            vus.append(d["hook"])
            return reponse
        self.m.attendre = attendre
        for reponse, etat, sortie in (("oui", "travail", True), ("non", "travail", True), ("terminal", "terminal", False)):
            with self.subTest(reponse=reponse):
                sorties = io.StringIO()
                with contextlib.redirect_stdout(sorties):
                    self.m.demande({"session_id": "x" + reponse, "cwd": "/tmp", "tool_name": "Bash", "tool_input": {"command": "ls"}}, "permission")
                self.assertEqual(vus[-1], f"{os.getpid()}:{self.m.debut_pid(os.getpid())}")
                self.assertEqual(self.lire()["demandes"], {})
                self.assertEqual(bool(sorties.getvalue().strip()), sortie)
                s = next(v for k, v in self.lire()["sessions"].items() if "x" + reponse in k)
                self.assertEqual(s["etat"], etat)

    def test_l_ile_appelle_purger_apres_avoir_ecrit(self):
        q = (QML / "Agents.qml").read_text()
        self.assertIn("> \\\"$1/$3\\\"; exec \\\"$4\\\" purger", q)
        self.assertIn('Quickshell.env("HOME") + "/.local/bin/nc-claude"])', q)


class SansIaDuBureau(unittest.TestCase):
    """IA_MODE=non coupe l'IA du bureau, pas le suivi des agents de code ni leurs notifications (vrai nc-claude, HOME isolé,
    faux notify-send) : ce sont CLAUDE_ILE, CODEX_ILE… qui les coupent."""
    def setUp(self):
        d = tempfile.TemporaryDirectory(prefix="nc-sans-ia-")
        self.addCleanup(d.cleanup)
        self.home = Path(d.name)
        (self.home / "bin").mkdir()
        (self.home / "run").mkdir(mode=0o700)
        (self.home / ".config/nc").mkdir(parents=True)
        for nom, corps in (("notify-send", 'printf "%s\\n" "$*" >> "' + str(self.home) + '/notifs"'), ("hyprctl", "echo '[]'"),
                           ("systemctl", "exit 0")):
            f = self.home / "bin" / nom
            f.write_text("#!/bin/sh\n" + corps + "\n")
            f.chmod(0o755)

    def lancer(self, reglages, *args, **ev):
        (self.home / ".config/nc/reglages.conf").write_text(reglages)
        env = dict(HOME=str(self.home), XDG_RUNTIME_DIR=str(self.home / "run"), PATH=str(self.home / "bin") + ":/usr/bin:/bin", NC_LANGUE="fr",
                   TMPDIR=str(self.home))
        r = subprocess.run([sys.executable, str(BIN / "nc-claude"), *args], env=env, input=json.dumps(ev), capture_output=True,
                           text=True, timeout=30)
        self.assertEqual(r.returncode, 0, r.stderr)
        return r.stdout

    def sessions(self):
        f = self.home / "run/nc-claude/etat.json"
        return json.loads(f.read_text())["sessions"] if f.exists() else {}

    def test_claude_a_termine_est_annonce_et_suivi(self):
        self.lancer("IA_MODE=non\n", "hook", hook_event_name="Stop", session_id="S", cwd="/p/projet", last_assistant_message="fini")
        fin = time.monotonic() + 5
        notifs = self.home / "notifs"
        while time.monotonic() < fin and not notifs.exists():
            time.sleep(0.05)
        self.assertIn("Claude a terminé projet : fini", notifs.read_text() if notifs.exists() else "")
        self.assertEqual(self.sessions()["S"]["etat"], "fini")

    def test_autres_agents_suivis_jarvis_non(self):
        self.lancer("IA_MODE=non\n", "ia", "codex", "UserPromptSubmit", session_id="C", cwd="/p")
        self.lancer("IA_MODE=non\n", "agy", "PreInvocation", conversationId="A", workspacePaths=["/p"])
        self.lancer("IA_MODE=non\n", "assistant", "debut", session_id="a" * 32)
        self.assertEqual(sorted(self.sessions()), ["antigravity-A", "codex-C"])

    def test_leurs_reglages_les_coupent_toujours(self):
        self.lancer("CODEX_ILE=non\n", "ia", "codex", "UserPromptSubmit", session_id="C", cwd="/p")
        self.lancer("CLAUDE_ILE=non\n", "hook", hook_event_name="PermissionRequest", session_id="S", cwd="/p", tool_name="Bash",
                    tool_input={"command": "ls"})
        self.assertEqual(self.sessions(), {})

    def test_l_ile_ouvre_la_session_demandee(self):
        shell = (QML / "shell.qml").read_text()
        debut = shell.index("function agent(session: string)")
        self.assertNotIn("iaCoupee", shell[debut:shell.index("function pageOu(", debut)])


class Notification(unittest.TestCase):
    """« nc-claude notification … voir » lancé pour de vrai : faux notify-send qui répond « default »."""
    def lancer(self, reponse_qs, voir=True):
        with tempfile.TemporaryDirectory(prefix="nc-question-") as d:
            root = Path(d)
            b = root / "bin"
            b.mkdir()
            (root / "run/nc-claude").mkdir(parents=True, mode=0o700)
            (root / "run/nc-claude/etat.json").write_text(json.dumps({"sessions": {"S1": {
                "id": "S1", "etat": "terminal", "terminal": 50, "shell": 60, "classe": "kitty", "maj": time.time(),
                "question": {"titre": "Claude t'attend", "texte": LONG}}}, "demandes": {}}))
            (b / "notify-send").write_text('#!/bin/sh\nprintf "%s\\n" "$*" >> "$LOG/notify.log"; echo 7; sleep 0.3; echo default\n')
            (b / "qs").write_text(f'#!/bin/sh\nprintf "%s\\n" "$*" >> "$LOG/qs.log"\necho {reponse_qs}\n')
            (b / "hyprctl").write_text('#!/bin/sh\ncase "$*" in *clients*) echo "[]";; *activewindow*) echo "{}";;'
                                       ' *) printf "%s\\n" "$*" >> "$LOG/hyprctl.log";; esac\n')
            (b / "systemctl").write_text("#!/bin/sh\nexit 0\n")
            for f in b.iterdir():
                f.chmod(0o755)
            env = dict(PATH=f"{b}:/usr/bin:/bin", HOME=str(root / "home"), XDG_RUNTIME_DIR=str(root / "run"),
                       LOG=str(root), NC_LANGUE="fr")
            r = subprocess.run([str(BIN / "nc-claude"), "notification", "S1", "Claude t'attend", "extrait…"]
                               + (["voir"] if voir else []), env=env, capture_output=True, text=True, timeout=20)
            self.assertEqual(r.returncode, 0, r.stderr)
            lire = lambda n: (root / n).read_text() if (root / n).exists() else ""
            return lire("notify.log"), lire("qs.log"), lire("hyprctl.log")

    def test_voir_ouvre_l_ile_sur_la_session(self):
        notif, qs, hypr = self.lancer("oui")
        self.assertIn("default=Voir", notif)
        self.assertEqual(qs.strip(), "-c nc-ile ipc call ile agent S1")
        self.assertEqual(hypr, "", "le terminal ne doit pas passer devant l'île")

    def test_sans_page_des_agents_le_terminal(self):
        notif, qs, hypr = self.lancer("non")
        self.assertIn("agent S1", qs)
        self.assertIn("pid:50", hypr)

    def test_fin_de_travail_reste_sur_le_terminal(self):
        notif, qs, hypr = self.lancer("oui", voir=False)
        self.assertIn("default=Ouvrir", notif)
        self.assertEqual(qs, "")
        self.assertIn("pid:50", hypr)


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class Ile(unittest.TestCase):
    """Agents.qml, Claude.qml et la navigation réelle d'Etat.qml, hors écran."""
    def executer(self, etat, scenario, reglages="", plus=""):
        """Rend les réponses écrites pour les hooks ({ident: réponse})."""
        with tempfile.TemporaryDirectory(prefix="nc-question-qml-") as d:
            root = Path(d)
            (root / "runtime/nc-claude").mkdir(parents=True, mode=0o700)
            (root / "runtime/nc-claude/etat.json").write_text(json.dumps(etat))
            # La page des agents est coupée par défaut depuis le 22/11 (Reglages.pagesCoupees) : ces tests la naviguent.
            # Lue en arrière-plan (FileView) : les scénarios attendent que Reglages l'ait chargée.
            (root / ".config/nc").mkdir(parents=True)
            (root / ".config/nc/reglages.conf").write_text("ILE_PAGE_CLAUDE=oui\n" + reglages)
            for nom in ("Agents", "Reglages", "Claude", "VueAgents", "LogoAgent", "ControleAction",
                        "PetalePanneaux", "DemandeClaude", "Ressort", "Texte", "Ico", "Defilement", "Couleurs"):
                shutil.copy2(QML / (nom + ".qml"), root)
            shutil.copy2(QML / "ThemeAgents.js", root)
            (root / "Etincelle.qml").write_text("import QtQuick\nItem { property real taille: 16; property bool tourne: false; property string agent: \"claude\" }")
            source = (QML / "Etat.qml").read_text()
            bloc = source[source.index("    property string ecranOuvert:"):source.index("    // Spotlight (Super + R)")]
            (root / "Etat.qml").write_text(textwrap.dedent('''\
                pragma Singleton
                import QtQuick
                QtObject {
                 property var maintenant: new Date()
                 property bool ecranVu: true
                 property var lecteur: null
                 property var dernierLecteur: null
                 property string titre: ""
                 property bool joue: false
                 property real finLecture: 0
                 property real minuteurFin: 0
                 property bool enCharge: false
                 property bool batteriePc: false
                 property bool jeu: false
                 property var meteo: ({})
                 property string meteoErreur: ""
                 property bool recherche: false
                 property string activiteType: ""
                 function activite(n,d) {}
                 function lire() {}
                 function lireLuminosite(a) {}
                 function lirePage() {}
                ''') + bloc + "\n}")
            # Activités Appel et Terminal (Appel.qml, Terminal.qml) : lues par Etat.activites, ici sans appel ni commande
            for nom in ("Appel", "Terminal"):
                (root / (nom + ".qml")).write_text("pragma Singleton\nimport QtQuick\nQtObject { property bool enCours: false }")
            (root / "Modes.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject { property bool pagePossible: false; property bool pastille: false; property bool reglage: false; property string actifIcone: ""; property string nomVisible: "" }')
            (root / "Resume.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject { property bool actif: false; property bool ouvert: false; property bool soir: false; property string salut: ""; property string court: ""; property var contenu: ({}) }")
            singletons = ("Agents", "Reglages", "Couleurs", "PetalePanneaux", "Etat", "Appel", "Terminal", "Resume", "Modes")
            (root / "qmldir").write_text("\n".join(("singleton " if n in singletons else "") + n + " 1.0 " + n + ".qml"
                                                   for n in singletons + ("Claude", "VueAgents", "LogoAgent", "ControleAction", "DemandeClaude", "Ressort", "Texte", "Ico", "Defilement", "Etincelle")))
            (root / "shell.qml").write_text('''import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
ShellRoot {
 property int etape: 0
 TestCase { id: souris; when: false }
 function verifier(v,m) { if (!v) { console.error("ECHEC " + m); Qt.exit(2); throw new Error(m) } }
 function trouver(o, nom) { if (!o) return null; if (o.objectName === nom) return o
  var l = (o.children || []).concat(o.contentItem ? [o.contentItem] : [])
  for (var i = 0; i < l.length; i++) { var r = trouver(l[i], nom); if (r) return r } return null }
 Window { visible: true; width: 480; height: 900; Claude { id: page; width: 440; height: 880 } }
''' + plus + '''
 Timer { interval: 150; running: true; repeat: true; onTriggered: {
''' + scenario + '''
 } }
 Timer { interval: 6000; running: true; onTriggered: { console.error("ECHEC délai"); Qt.exit(9) } }
}''')
            env = dict(os.environ, HOME=d, XDG_RUNTIME_DIR=str(root / "runtime"), XDG_CACHE_HOME=str(root / "cache"),
                       QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software", NC_LANGUE="fr")
            env.pop("WAYLAND_DISPLAY", None)
            r = subprocess.run(["qs", "--no-color", "-p", str(root / "shell.qml")], env=env, text=True,
                               capture_output=True, timeout=15)
            out = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, out)
            for faute in ("ECHEC", "ReferenceError", "TypeError", "Binding loop", "is not a type"):
                self.assertNotIn(faute, out)
            return {f.name: f.read_text() for f in (root / "runtime/nc-claude/reponses").glob("*")}

    def etat(self, age_question=3600):
        t = time.time()
        return {"sessions": {
            "Q": {"id": "Q", "etat": "terminal", "projet": "projet-q", "maj": t - age_question, "terminal": 50,
                  "question": {"titre": "Claude t'attend", "texte": LONG}},
            "R": {"id": "R", "agent": "gemini", "etat": "travail", "projet": "projet-r", "maj": t}}, "demandes": {}}

    def test_clic_sur_la_pilule_ouvre_la_question(self):
        # Question vieille d'une heure : l'indicateur reste, et le clic sur la pilule l'ouvre (session en tête)
        self.executer(self.etat(), '''
 if (etape === 0) { if (Agents.sessions.length === 2 && Reglages.val("ILE_PAGE_CLAUDE", "non") === "oui") etape++; return }
 if (etape === 1) {
  verifier(Agents.attendTerminal && Agents.attend.id === "Q", "indicateur perdu après 15 min")
  verifier(Etat.vues.indexOf("claude") >= 0, "page des agents absente")
  verifier(Agents.ouvrirAttente("TEST") === true, "clic sur la pilule ignoré")
  etape++; return
 }
 if (etape === 2) {
  verifier(Etat.ecranOuvert === "TEST" && Etat.vueActive === "claude", "île pas sur la page des agents : " + Etat.vueActive)
  verifier(Agents.sessionsPage[0].id === "Q", "session pas en tête")
  var t = trouver(page, "nc-question-texte")
  verifier(t && t.visible && t.text === "''' + LONG + '''", "texte complet absent de la page")
  Etat.fermer(); etape++; return
 }
 if (etape === 3) { verifier(Agents.cible === "", "session voulue gardée après fermeture"); Qt.quit() }
''')

    def test_voir_ouvre_l_ile_sur_la_session(self):
        # ipc agent(session) : l'île s'ouvre (basculer), puis Agents.montrer place la session et va sur sa page
        self.executer(self.etat(age_question=10), '''
 if (etape === 0) { if (Agents.sessions.length === 2 && Reglages.val("ILE_PAGE_CLAUDE", "non") === "oui") etape++; return }
 if (etape === 1) {
  Etat.basculer("TEST", true)
  verifier(Etat.vueActive === "notifications", "départ : " + Etat.vueActive)
  Agents.montrer("Q"); etape++; return
 }
 if (etape === 2) {
  verifier(Etat.vueActive === "claude", "« Voir » n'a pas ouvert la page des agents")
  verifier(Agents.sessionsPage[0].id === "Q", "session pas en tête")
  Qt.quit()
 }
''')

    def test_demande_de_la_session_voulue_d_abord(self):
        etat = self.etat()
        t = time.time()
        etat["demandes"] = {"d1": {"id": "d1", "session": "R", "genre": "question", "titre": "Autre", "options": ["a"], "t": t - 2},
                            "d2": {"id": "d2", "session": "Q", "genre": "question", "titre": "La mienne", "options": ["b"], "t": t - 1}}
        self.executer(etat, '''
 if (etape === 0) { if (Agents.demandes.length === 2) etape++; return }
 if (etape === 1) { verifier(Agents.demande.id === "d1", "plus ancienne d'abord"); Agents.cible = "Q"; etape++; return }
 if (etape === 2) { verifier(Agents.demande.id === "d2", "demande de la session voulue pas montrée"); Qt.quit() }
''')

    def test_agents_montres_sans_ia_du_bureau(self):
        etat = self.etat(age_question=10)
        etat["demandes"] = {"d": {"id": "d", "session": "Q", "genre": "permission", "titre": "t", "detail": "ls", "t": time.time()}}
        self.executer(etat, '''
 if (etape === 0) { if (Agents.sessions.length === 2 && Reglages.iaCoupee) etape++; return }
 if (etape === 1) { verifier(Agents.aActivite && Agents.nbActives === 2 && Agents.demande !== null, "agents cachés avec IA_MODE=non : " + Agents.nbActives); Qt.quit() }
''', reglages="IA_MODE=non\n")

    def carte(self, detail, scenario, hauteur=146, **champs):
        """Une demande d'autorisation dans la bannière de l'île (460 px de large, 146 de haut par défaut)."""
        etat = self.etat(age_question=10)
        etat["demandes"] = {"d1": dict({"id": "d1", "session": "Q", "genre": "permission", "titre": "Veut lancer une commande", "detail": detail,
                                        "coupe": False, "toujours": True, "terminal": 0, "t": time.time()}, **champs)}
        return self.executer(etat, '''
 var bouton = trouver(carte, "nc-demande-principal"), toujours = trouver(carte, "nc-demande-toujours"), zone = trouver(carte, "nc-demande-zone")
 function cliquer(b) { souris.mouseClick(b, b.width / 2, b.height / 2) }
 if (Agents.demande === null || zone.width <= 0) return
''' + scenario, plus="Window { visible: true; width: 460; height: 400; DemandeClaude { id: carte; width: 460; height: %s } }" % hauteur)

    def test_commande_courte_autorisee_d_un_clic(self):
        self.assertEqual(self.carte("git status", '''
 if (etape === 0) { verifier(carte.implicitHeight === 146, "hauteur : " + carte.implicitHeight); cliquer(bouton); etape++; return }
 if (etape === 1) { if (!bouton.enabled) return; verifier(bouton.texte === "Autoriser" && toujours.enabled, bouton.texte); cliquer(bouton); etape++; return }
 if (++etape > 5) Qt.quit()
'''), {"d1": "oui"})

    def test_autoriser_seulement_apres_la_fin_du_texte(self):
        detail = " ".join("mot%d" % i for i in range(200)) + " ; rm -rf ~/Documents"
        for hauteur in (146, "implicitHeight"):
            with self.subTest(hauteur=hauteur):
                self.assertEqual(self.carte(detail, '''
 if (etape === 0) {
  verifier(trouver(carte, "nc-demande-detail").text === Agents.demande.detail, "texte pas entier")
  verifier(bouton.texte === "La suite" && !toujours.enabled, "autorisation offerte sans la fin : " + bouton.texte)
  cliquer(toujours); etape++; return
 }
 if (etape < 60) {
  if (!bouton.enabled) { verifier(bouton.texte === "Autoriser" && !toujours.enabled, "bloqué : " + bouton.texte); return }
  var avant = zone.contentY
  cliquer(bouton)
  if (bouton.texte === "Autoriser" && avant === zone.contentY) { verifier(zone.contentY + zone.height >= zone.contentHeight - 1, "fin pas affichée"); etape = 60 }
  else verifier(zone.contentY - avant <= zone.height, "lignes sautées sans être montrées")
  return
 }
 if (++etape > 64) Qt.quit()
''', hauteur=hauteur), {"d1": "oui"})

    def test_texte_coupe_renvoie_au_terminal(self):
        self.assertEqual(self.carte("x" * 4000 + "…", '''
 if (etape === 0) {
  verifier(bouton.texte === "Répondre au terminal" && !toujours.visible, "autorisation offerte sur un texte coupé : " + bouton.texte)
  cliquer(bouton); etape++; return
 }
 if (++etape > 5) Qt.quit()
''', coupe=True), {"d1": "terminal"})

    def test_la_demande_suivante_se_lit_aussi(self):
        """Une autre demande arrive sous le pointeur : le clic destiné à la première n'autorise pas la seconde."""
        self.assertEqual(self.carte("ls", '''
 if (etape === 0) {
  if (!bouton.enabled) return
  var suite = JSON.parse(JSON.stringify(Agents.donnees)); suite.demandes = { d2: Object.assign({}, suite.demandes.d1, { id: "d2", detail: "rm -rf x" }) }
  Agents.donnees = suite
  verifier(Agents.demande.id === "d2" && !bouton.enabled, "seconde demande autorisable tout de suite")
  cliquer(bouton); etape++; return
 }
 if (++etape > 3) Qt.quit()
'''), {})

    def test_demande_de_plus_de_600_s_ignoree(self):
        """Hook mort, sans événement ni clic pour la retirer de l'état : l'île ne la montre plus."""
        t = time.time()
        etat = self.etat()
        etat["demandes"] = {"vieille": {"id": "vieille", "session": "R", "genre": "question", "titre": "Morte", "options": ["a"], "t": t - 601},
                            "recente": {"id": "recente", "session": "Q", "genre": "question", "titre": "Vive", "options": ["b"], "t": t - 500}}
        self.executer(etat, '''
 if (etape === 0) { if (Agents.sessions.length === 2) etape++; return }
 if (etape === 1) { verifier(Agents.demandes.map(d => d.id).join() === "recente", "demandes : " + Agents.demandes.map(d => d.id).join()); Qt.quit() }
''')


if __name__ == "__main__":
    unittest.main()
