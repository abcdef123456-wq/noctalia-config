"""nc-maj ouvre la fenêtre par défaut, et la fenêtre demande d'abord « Ce que tu acceptes ».

- nc-maj sans option, lancé à la main (terminal) dans une session graphique avec GTK : la fenêtre ; --terminal, une
  entrée non interactive, --no-system, --files-only, sans session graphique ou depuis la fenêtre : le terminal.
- La fenêtre relance nc-maj en mode texte (--terminal) : pas de boucle.
- install.sh --lister-choix : la liste des choix, sans rien faire ; NC_REPONSES : un choix décoché n'est ni fait ni
  redemandé, un choix coché est fait, une question hors liste est toujours posée.
Faux python3, faux nc-installeur, faux outils, HOME temporaire : aucun vrai nc-maj ni install.sh sur ce PC, aucune
fenêtre (la classe Fenetre ne tourne qu'avec un écran, et ne présente jamais la fenêtre).
"""
import fcntl
import json
import os
import pathlib
import pty
import shutil
import subprocess
import sys
import tempfile
import termios
import time
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import test_maj_gui as G  # noqa: E402
from test_install_ui import Banc  # noqa: E402

REPO = pathlib.Path(__file__).resolve().parents[1]
M = G.M


def lire_pty(maitre):
    sortie = b""
    try:
        while True:
            morceau = os.read(maitre, 4096)
            if not morceau:
                break
            sortie += morceau
    except OSError:
        pass
    return sortie.decode(errors="replace")


class NcMajFenetre(unittest.TestCase):
    """Le vrai nc-maj dans un dépôt de test (même banc que test_maj_gui), lancé dans un vrai terminal (pty)."""
    setUp = G.NcMaj.setUp
    git = G.NcMaj.git
    nc_maj = G.NcMaj.nc_maj      # entrée standard /dev/null : comme un script, un service ou un agent
    journal = G.NcMaj.journal

    def nc_maj_terminal(self, *args, prog=None, reponse="n\n", pendant=None, **sup):
        env = dict(self.env, **sup)
        maitre, esclave = pty.openpty()

        def terminal_de_controle():
            os.setsid()
            fcntl.ioctl(esclave, termios.TIOCSCTTY, 0)

        p = subprocess.Popen(["bash", str(prog or G.NC_MAJ), *args], env=env, stdin=esclave, stdout=esclave,
                             stderr=esclave, close_fds=True, preexec_fn=terminal_de_controle)
        os.close(esclave)
        try:
            os.write(maitre, reponse.encode())
            if pendant is not None:
                pendant(maitre)
            p.wait(timeout=60)
            return p.returncode, lire_pty(maitre)
        finally:
            if p.poll() is None:
                p.kill()
                p.wait()
            os.close(maitre)

    def fenetres(self):
        return [l for l in self.journal() if "installeur/nc-installeur" in l]

    def test_sans_option_dans_un_terminal_graphique_ouvre_la_fenetre(self):
        code, sortie = self.nc_maj_terminal(WAYLAND_DISPLAY="wayland-test")
        self.assertEqual(code, 0, sortie)
        self.assertEqual(len(self.fenetres()), 1, self.journal())
        self.assertTrue(self.fenetres()[0].startswith("python3 ") and self.fenetres()[0].endswith("--maj"), self.journal())
        self.assertEqual([l for l in self.journal() if l.startswith("install ")], [], "install.sh lancé en plus")
        self.assertIn("nc-maj --terminal", sortie)

    def test_langue_seule_ouvre_aussi_la_fenetre(self):
        self.nc_maj_terminal("--en", DISPLAY=":9")
        self.assertEqual(len(self.fenetres()), 1, self.journal())
        self.assertTrue(self.fenetres()[0].endswith("--maj --en"), self.journal())

    def test_restent_au_terminal(self):
        cas = [
            ("--terminal", ["--terminal"], dict(WAYLAND_DISPLAY="w"), "install |||"),
            ("--no-system", ["--no-system"], dict(WAYLAND_DISPLAY="w"), "install |||--no-system"),
            ("--files-only", ["--files-only"], dict(WAYLAND_DISPLAY="w"), "install |||--files-only"),
            ("sans session graphique", [], {}, "install |||"),
            ("sans GTK", [], dict(WAYLAND_DISPLAY="w", GI_OK="0"), "install |||"),
            ("depuis la fenêtre (NC_UI=1)", [], dict(WAYLAND_DISPLAY="w", NC_UI="1"), "install 1|||"),
        ]
        for nom, args, env, attendu in cas:
            with self.subTest(nom):
                self.j.unlink(missing_ok=True)
                code, sortie = self.nc_maj_terminal(*args, **env)
                self.assertEqual(code, 0, sortie)
                self.assertEqual(self.fenetres(), [], self.journal())
                self.assertEqual([l for l in self.journal() if l.startswith("install ")], [attendu])

    d: pathlib.Path
    ami: pathlib.Path
    faux: pathlib.Path
    j: pathlib.Path
    env: dict[str, str]

    def sans_preparation_gtk(self, retour, message):
        code, sortie = self.nc_maj_terminal(WAYLAND_DISPLAY="w", GI_OK="0", reponse="o\n",
                                            GTK_RESTE_INDISPONIBLE="1", JOURNAL_GTK="1")
        self.assertIn(message, sortie)
        self.assertEqual(code, retour, sortie)
        self.assertEqual(self.journal(), [], sortie)
        self.assertNotIn("Installer les paquets GTK4", sortie)

    def test_branche_non_suivie_ou_head_detache_sans_gtk_n_installe_rien(self):
        for options in (("-c", "locale"), ("--detach", "HEAD")):
            with self.subTest(options=options):
                self.j.unlink(missing_ok=True)
                self.git("-C", str(self.ami), "switch", "-q", *options)
                self.sans_preparation_gtk(1, "Tu n'es pas sur une branche suivie")

    def test_non_main_suivie_peut_preparer_gtk(self):
        self.git("-C", str(self.ami), "switch", "-q", "-c", "autre")
        self.git("-C", str(self.ami), "branch", "--set-upstream-to=origin/main")
        code, sortie = self.nc_maj_terminal(WAYLAND_DISPLAY="w", GI_OK="0", reponse="o\n", JOURNAL_GTK="1")
        self.assertEqual(code, 0, sortie)
        self.assertIn("install.sh --preparer-gtk", self.journal())
        self.assertEqual(len(self.fenetres()), 1, self.journal())

    def test_depot_absent_ou_gere_par_le_systeme_n_installe_rien(self):
        (self.ami / ".git").rename(self.ami / ".git-copie")
        self.sans_preparation_gtk(1, "Dépôt noctalia-config introuvable")
        (self.ami / "VERSION").write_text("abcdef0 2026-01-01\n")
        self.sans_preparation_gtk(0, "est mise à jour par le gestionnaire du système")

    def test_depot_modifie_avec_gtk_ouvre_toujours_la_fenetre(self):
        (self.ami / "install.sh").write_text("# modification locale\n")
        code, sortie = self.nc_maj_terminal(WAYLAND_DISPLAY="w")
        self.assertEqual(code, 0, sortie)
        self.assertEqual(len(self.fenetres()), 1, self.journal())
        self.assertNotIn("mise à jour annulée", sortie)
        code, sortie = self.nc_maj_terminal("--terminal", WAYLAND_DISPLAY="w")
        self.assertEqual(code, 1, sortie)
        self.verifier_message_refus_modifications(sortie)

    def verifier_message_refus_modifications(self, sortie):
        message = (f"Conflits : modifications non commitées dans {self.ami}. "
                   "Consulte git status et enregistre tes changements avant de relancer.")
        self.assertEqual(sortie.splitlines().count(message), 1, sortie)

    def test_depot_modifie_sans_gtk_refuse_avant_la_preparation(self):
        installeur = self.ami / "installeur/nc-installeur"
        installeur.write_text(installeur.read_text() + "# modification locale\n")
        for indexee in (False, True):
            with self.subTest(indexee=indexee):
                self.j.unlink(missing_ok=True)
                if indexee:
                    self.git("-C", str(self.ami), "add", "--", str(installeur))
                code, sortie = self.nc_maj_terminal(WAYLAND_DISPLAY="w", GI_OK="0", reponse="o\n",
                                                    GTK_RESTE_INDISPONIBLE="1", JOURNAL_GTK="1")
                self.assertEqual(code, 1, (sortie, self.journal()))
                self.assertEqual(self.journal(), [], sortie)
                self.assertNotIn("Installer les paquets GTK4", sortie)
                self.verifier_message_refus_modifications(sortie)

    def publier_amont(self, nom, contenu):
        auteur = self.d / "auteur"
        (auteur / nom).write_text(contenu)
        self.git("-C", str(auteur), "add", "--", nom)
        self.git("-C", str(auteur), "commit", "-qm", "Mise à jour de test")
        self.git("-C", str(auteur), "push", "-q", "origin", "main")

    def test_collision_sans_gtk_refuse_avant_la_preparation(self):
        f = self.ami / "fichier.txt"
        f.write_text("personnel")
        self.publier_amont(f.name, "amont")
        for notifier in (False, True):
            with self.subTest(notifier=notifier):
                self.j.unlink(missing_ok=True)
                env = dict(GI_OK="0", JOURNAL_GTK="1", GTK_RESTE_INDISPONIBLE="1")
                if notifier:
                    code, sortie = self.annoncer_depuis_un_terminal(**env)
                else:
                    code, sortie = self.nc_maj_terminal(WAYLAND_DISPLAY="w", reponse="o\n", **env)
                self.assertEqual(code, 0 if notifier else 1, (sortie, self.journal()))
                self.assertEqual(sortie.count("elle écraserait des fichiers à toi"), 1, sortie)
                self.assertIn(f.name, sortie)
                self.assertEqual(f.read_text(), "personnel")
                self.assertEqual(self.journal(), ["terminal"] if notifier else [], sortie)
                self.assertNotIn("Installer les paquets GTK4", sortie)

    def test_reponse_preparation_gtk_dans_un_terminal(self):
        for notifier in (False, True):
            # En mode canonique, le premier Ctrl+D libère « oui » sans retour à la ligne ; le second finit le read.
            for reponse, accord in (("\n", True), ("o\n", True), ("n\n", False), ("\x04", False), ("oui\x04\x04", False)):
                with self.subTest(notifier=notifier, reponse=reponse):
                    self.j.unlink(missing_ok=True)
                    env = dict(GI_OK="0", GTK_RESTE_INDISPONIBLE="1", JOURNAL_GTK="1")
                    if notifier:
                        code, sortie = self.annoncer_depuis_un_terminal(reponse=reponse, **env)
                    else:
                        code, sortie = self.nc_maj_terminal(WAYLAND_DISPLAY="w", reponse=reponse, **env)
                    self.assertEqual(code, 0, (sortie, self.journal()))
                    self.assertEqual(sortie.count("Installer les paquets GTK4"), 1, sortie)
                    attendu = ["terminal"] if notifier else []
                    attendu.append("install.sh --preparer-gtk")
                    if accord:
                        attendu.append("sudo pacman -S --needed python-gobject gtk4 libadwaita")
                    self.assertEqual(self.journal(), attendu + ["install |||"], sortie)

    def test_collision_ignoree_sans_gtk_n_installe_rien(self):
        self.publier_amont("ignore.txt", "amont")
        (self.ami / ".git/info/exclude").write_text("ignore.txt\n")
        fichier = self.ami / "ignore.txt"
        fichier.write_text("personnel")
        self.sans_preparation_gtk(1, "ignoré par git ici, mais la mise à jour se met à le suivre")
        self.assertEqual(fichier.read_text(), "personnel")

    def test_gtk_prepare_libere_le_verrou_et_le_candidat_avant_la_fenetre(self):
        self.publier_amont("neuf.txt", "amont")
        python = self.faux / "python3"
        python.write_text(python.read_text() + 'flock -n .git/nc-maj.lock true || exit 29\n'
                          'test "$(git worktree list --porcelain | grep -c "^worktree ")" -eq 1 || exit 30\n')
        trace = self.d / "git.trace"
        code, sortie = self.nc_maj_terminal(WAYLAND_DISPLAY="w", GI_OK="0", reponse="o\n", GIT_TRACE=str(trace))
        self.assertEqual(code, 0, (sortie, self.journal()))
        self.assertEqual(len(self.fenetres()), 1, self.journal())
        self.assertEqual(trace.read_text().count("fetch -q origin main"), 1)
        self.assertFalse((self.ami / "neuf.txt").exists())

    def git_ami(self, *args):
        return subprocess.check_output(["git", "-C", str(self.ami), *args], env=self.env, text=True).strip()

    def simuler_fenetre_avec_relance(self):
        # Le faux Python ne remplace que l'écran : il lance la vraie Session et le vrai nc-maj.
        lanceur = self.d / "fenetre-sans-ecran.py"
        lanceur.write_text('''import runpy, sys
installeur = runpy.run_path(sys.argv[1])
mode, langue, reste = installeur["analyser_args"](sys.argv[3:])
options = installeur["options_install"](mode, langue, reste)
fin = []
s = installeur["Session"](options, lambda e: None, print, lambda c, i: fin.append((c, i)), maj=True)
s.demarrer()
if not s.termine.wait(20):
    s.annuler()
    raise SystemExit(99)
raise SystemExit(fin[0][0])
''')
        python = self.faux / "python3"
        python.write_text(python.read_text() + 'exec "$PYTHON_REEL" "$FENETRE_TEST" "$INSTALLEUR_REEL" "$@"\n')
        return dict(PYTHON_REEL=sys.executable, FENETRE_TEST=str(lanceur),
                    INSTALLEUR_REEL=str(REPO / "installeur/nc-installeur"), NC_MAJ_SCRIPT=str(G.NC_MAJ))

    def utiliser_installateur_reel(self):
        auteur = self.d / "auteur"
        for nom in ("install.sh", "installeur/nc-maj-fichiers.py", "home/.local/bin/nc-langue"):
            cible = auteur / nom
            cible.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(REPO / nom, cible)
        fichier = auteur / "home/.config/hypr/test.conf"
        fichier.parent.mkdir(parents=True, exist_ok=True)
        fichier.write_text("version=base\n")
        self.git("-C", str(auteur), "add", ".")
        self.git("-C", str(auteur), "commit", "-qm", "Installateur réel")
        self.git("-C", str(auteur), "push", "-q", "origin", "main")
        self.git_ami("pull", "--ff-only", "-q")
        # Aucun appel à la session réelle, même si les outils existent sur l'hôte.
        for outil in ("hyprctl", "qs", "systemctl", "localectl", "xdg-settings", "noctalia"):
            G.ecrire(self.faux / outil, "exit 1")
        python = self.faux / "python3"
        entete, corps = python.read_text().split("\n", 1)
        python.write_text(entete + '\nif [ "$1" = -I ]; then exec ' + sys.executable + ' "$@"; fi\n' + corps)
        sudo = self.faux / "sudo"
        sudo.write_text(sudo.read_text().replace('echo "sudo $*" >> "$J"', 'echo "sudo $*" | tee -a "$J"'))
        home = pathlib.Path(self.env["HOME"])
        sauvegarde = home / ".local/state/noctalia-config/backup-20260101-000000-1"
        sauvegarde.mkdir(parents=True)
        subprocess.run([sys.executable, "-I", str(self.ami / "installeur/nc-maj-fichiers.py"), "copy",
                        str(self.ami), str(home), str(sauvegarde), "arch", "full", "o", "o"],
                       env=self.env, check=True, capture_output=True)
        for nom in ("version-amont", "version-installee"):
            (home / ".config/nc" / nom).write_text(self.git_ami("rev-parse", "HEAD") + "\n")
        p = home / ".config/hypr/test.conf"
        self.assertEqual(p.read_text(), "version=base\n")
        self.publier_amont("home/.config/hypr/test.conf", "version=amont\n")
        return p

    def verifier_refus_installateur_reel(self, message):
        code, sortie = self.nc_maj_terminal(WAYLAND_DISPLAY="w", GI_OK="0", GTK_RESTE_INDISPONIBLE="1", reponse="o\no\n")
        self.assertEqual(code, 1, (sortie, self.journal()))
        self.assertEqual(sortie.count(message), 1, sortie)
        self.assertEqual(self.journal(), [], sortie)
        self.assertNotIn("Installer les paquets GTK4", sortie)

    def test_interruption_installateur_reel_avant_gtk(self):
        fichier = self.utiliser_installateur_reel()
        marqueur = fichier.parent.parent / "nc/installation-en-cours"
        marqueur.write_text("backup-20260101-000000-1\n")
        self.verifier_refus_installateur_reel("Installation interrompue (backup-20260101-000000-1)")

    def test_conflit_installateur_reel_avant_gtk(self):
        fichier = self.utiliser_installateur_reel()
        fichier.write_text("version=perso\n")
        self.verifier_refus_installateur_reel("Conflits dans les fichiers installés : aucun fichier n'a été remplacé.")
        self.assertEqual(fichier.read_text(), "version=perso\n")

    def test_verrou_installateur_reel_avant_gtk(self):
        self.utiliser_installateur_reel()
        verrou = pathlib.Path(self.env["HOME"]) / ".local/state/noctalia-config/verrou-maj"
        verrou.parent.mkdir(parents=True, exist_ok=True)
        with verrou.open("w") as f:
            fcntl.flock(f, fcntl.LOCK_EX | fcntl.LOCK_NB)
            self.verifier_refus_installateur_reel("Une installation ou une restauration est déjà en cours.")

    def test_apercu_installateur_reel_ne_modifie_pas_le_home(self):
        fichier = self.utiliser_installateur_reel()
        home = pathlib.Path(self.env["HOME"])

        def inventaire():
            return {p.relative_to(home): p.read_bytes() if p.is_file() else None for p in home.rglob("*")}

        avant = inventaire()
        code, sortie = self.nc_maj_terminal("--apercu", WAYLAND_DISPLAY="w", GI_OK="0", reponse="o\n")
        self.assertEqual(code, 0, (sortie, self.journal()))
        self.assertIn("Fichiers installés : aperçu de la mise à jour", sortie)
        self.assertIn(str(fichier.relative_to(home)), sortie)
        self.assertNotIn("On y va ?", sortie)
        self.assertNotIn("Installer les paquets GTK4", sortie)
        self.assertEqual(self.journal(), [], sortie)
        self.assertEqual(avant, inventaire(), sortie)

    def test_graphique_avec_options_sans_gtk_explique_sans_preparer(self):
        for args in (("--no-system",), ("--files-only",), ("--apercu",), ("revenir",), ("--garmin",)):
            with self.subTest(args=args):
                self.j.unlink(missing_ok=True)
                code, sortie = self.nc_maj_terminal("--graphique", *args, WAYLAND_DISPLAY="w", GI_OK="0",
                                                    JOURNAL_GTK="1", reponse="o\n")
                self.assertEqual(sortie.count("Fenêtre de mise à jour indisponible : GTK4 et libadwaita ne sont pas utilisables (paquets : python-gobject gtk4 libadwaita)."), 1,
                                 (code, sortie, self.journal()))
                self.assertNotIn("Installer les paquets GTK4", sortie)
                self.assertFalse(any(l.startswith("sudo ") for l in self.journal()), self.journal())
                self.assertEqual(self.fenetres(), [], self.journal())

    def test_preparation_gtk_reussie_mais_import_impossible_explique_le_repli(self):
        code, sortie = self.nc_maj_terminal(WAYLAND_DISPLAY="w", GI_OK="0", GTK_RESTE_INDISPONIBLE="1", reponse="o\n")
        self.assertEqual(code, 0, (sortie, self.journal()))
        self.assertEqual(self.journal(), ["sudo pacman -S --needed python-gobject gtk4 libadwaita", "install |||"])
        self.assertIn("GTK4 reste inutilisable après l'installation des paquets. Mise à jour dans le terminal.", sortie)

    def test_ctrl_c_pendant_sudo_arrete_la_mise_a_jour(self):
        self.publier_amont("amont.txt", "amont")
        G.ecrire(self.faux / "sudo", 'trap \'echo sudo-interrompu >> "$J"; exit 1\' INT\n'
                 'echo sudo-attend >> "$J"\nread -r _ </dev/tty')

        def interrompre(maitre):
            limite = time.monotonic() + 10
            while "sudo-attend" not in self.journal():
                self.assertLess(time.monotonic(), limite, self.journal())
                time.sleep(0.01)
            os.write(maitre, b"\x03")

        code, sortie = self.nc_maj_terminal(WAYLAND_DISPLAY="w", GI_OK="0", reponse="o\n", pendant=interrompre)
        self.assertEqual(code, 130, (sortie, self.journal()))
        self.assertEqual(self.journal(), ["sudo-attend", "sudo-interrompu"])
        self.assertFalse((self.ami / "amont.txt").exists())
        self.assertEqual(self.git_ami("worktree", "list", "--porcelain").count("worktree "), 1)
        with (self.ami / ".git/nc-maj.lock").open("r") as verrou:
            fcntl.flock(verrou, fcntl.LOCK_EX | fcntl.LOCK_NB)

    def test_amont_reecrit_sans_reflog_ne_reintegre_pas_le_commit_retire(self):
        a = self.git_ami("rev-parse", "HEAD")
        self.publier_amont("retire.txt", "B")
        self.git_ami("pull", "--ff-only", "-q")
        b = self.git_ami("rev-parse", "HEAD")
        self.assertEqual(self.git_ami("rev-parse", "origin/main"), b)
        self.git_ami("config", "core.logAllRefUpdates", "false")
        reflog = self.ami / ".git/logs/refs/remotes/origin/main"
        reflog.unlink(missing_ok=True)
        self.assertFalse((self.ami.parent / "home/.config/nc/version-amont").exists())
        auteur = self.d / "auteur"
        self.git("-C", str(auteur), "reset", "--hard", a)
        (auteur / "amont.txt").write_text("C")
        self.git("-C", str(auteur), "add", "--", "amont.txt")
        self.git("-C", str(auteur), "commit", "-qm", "Commit C")
        c = subprocess.check_output(["git", "-C", str(auteur), "rev-parse", "HEAD"], env=self.env, text=True).strip()
        distant = self.d / "amont.git"
        self.git("-C", str(distant), "fetch", "-q", str(auteur), c)
        self.git("-C", str(distant), "update-ref", "refs/heads/main", c, b)
        code, sortie = self.nc_maj_terminal(WAYLAND_DISPLAY="w", GI_OK="0", reponse="o\n", JOURNAL_GTK="1",
                                            **self.simuler_fenetre_avec_relance())
        self.assertEqual(code, 0, (sortie, self.journal()))
        self.assertFalse(reflog.exists())
        self.assertFalse((self.ami / "retire.txt").exists(), (sortie, self.journal(), self.git_ami("log", "-3", "--format=%s")))
        self.assertEqual(self.git_ami("log", "-2", "--format=%s"), "Commit C\nDépart", (sortie, self.journal()))
        self.assertEqual((self.ami / "amont.txt").read_text(), "C")
        self.assertEqual(self.git_ami("rev-parse", "HEAD"), self.git_ami("rev-parse", "origin/main"))
        self.assertEqual(self.git_ami("for-each-ref", "--format=%(objectname)", "refs/heads/nc-sauvegarde-*"), b)
        self.assertEqual(self.fenetres(), [], (sortie, self.journal()))
        self.assertIn("GTK4 installé. Cette mise à jour continue dans le terminal.", sortie)

    def relever_les_bases_installees(self):
        auteur = self.d / "auteur"
        script = auteur / "install.sh"
        script.write_text(script.read_text() + 'printf "%s\\n" "$NC_MAJ_BASE" "$NC_MAJ_BASE_AMONT" '
                          '"$(git rev-parse HEAD)" > "$J.plan"\n')
        self.git("-C", str(auteur), "commit", "-qam", "Noter les bases dans le banc de test")
        self.git("-C", str(auteur), "push", "-q", "origin", "main")
        self.git_ami("pull", "--ff-only", "-q")
        return self.j.with_suffix(".plan")

    def test_avance_simple_par_la_fenetre_identique_au_terminal_direct(self):
        plan = self.relever_les_bases_installees()
        base = self.git_ami("rev-parse", "HEAD")
        self.publier_amont("amont.txt", "nouveau")
        copie = self.d / "depot-initial"
        shutil.copytree(self.ami, copie)
        code, texte_direct = self.nc_maj_terminal("--terminal", WAYLAND_DISPLAY="w", GI_OK="0")
        self.assertEqual(code, 0, (texte_direct, self.journal()))
        self.assertIn("Nouveautés :", texte_direct)
        attendu = (self.git_ami("rev-parse", "HEAD"), self.git_ami("rev-parse", "HEAD^{tree}"))
        self.assertEqual(plan.read_text().splitlines(), [base, base, attendu[0]])
        shutil.rmtree(self.ami)
        shutil.copytree(copie, self.ami)
        self.j.unlink(); plan.unlink()
        code, sortie = self.nc_maj_terminal(WAYLAND_DISPLAY="w", GI_OK="0", reponse="o\n", JOURNAL_GTK="1",
                                            **self.simuler_fenetre_avec_relance())
        self.assertEqual(code, 0, (sortie, self.journal()))
        self.assertEqual(len(self.fenetres()), 1, (sortie, self.journal()))
        self.assertTrue(any(l.startswith("install 1|") for l in self.journal()), self.journal())
        self.assertEqual((self.git_ami("rev-parse", "HEAD"), self.git_ami("rev-parse", "HEAD^{tree}")), attendu)
        self.assertEqual(plan.read_text().splitlines(), [base, base, attendu[0]])
        self.assertEqual((self.ami / "amont.txt").read_text(), "nouveau")

    def test_avance_sans_repere_qui_change_la_base_amont_reste_en_terminal(self):
        plan = self.relever_les_bases_installees()
        ancien = self.git_ami("rev-parse", "origin/main")
        auteur = self.d / "auteur"
        (auteur / "b.txt").write_text("B")
        self.git("-C", str(auteur), "add", "--", "b.txt")
        self.git("-C", str(auteur), "commit", "-qm", "Commit B")
        self.git_ami("fetch", "-q", str(auteur), "main")
        self.git_ami("merge", "--ff-only", "-q", "FETCH_HEAD")
        b = self.git_ami("rev-parse", "HEAD")
        self.assertEqual(self.git_ami("rev-parse", "origin/main"), ancien)
        self.publier_amont("c.txt", "C")
        code, sortie = self.nc_maj_terminal(WAYLAND_DISPLAY="w", GI_OK="0", reponse="o\n",
                                            **self.simuler_fenetre_avec_relance())
        self.assertEqual(code, 0, (sortie, self.journal()))
        self.assertEqual(plan.read_text().splitlines(), [b, ancien, self.git_ami("rev-parse", "origin/main")], sortie)
        self.assertEqual(self.fenetres(), [], (sortie, self.journal()))
        self.assertIn("GTK4 installé. Cette mise à jour continue dans le terminal.", sortie)

    def test_fusion_sans_conflit_reste_en_terminal_et_garde_les_commits_locaux(self):
        (self.ami / "local.txt").write_text("local")
        self.git_ami("add", "--", "local.txt")
        self.git_ami("commit", "-qm", "Commit local")
        self.publier_amont("amont.txt", "amont")
        langue = pathlib.Path(self.env["HOME"]) / ".local/bin/nc-langue"
        langue.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy(REPO / "home/.local/bin/nc-langue", langue)
        code, sortie = self.nc_maj_terminal(WAYLAND_DISPLAY="w", GI_OK="0", NC_LANGUE="en", reponse="o\n",
                                            **self.simuler_fenetre_avec_relance())
        self.assertEqual(code, 0, (sortie, self.journal()))
        self.assertEqual(self.fenetres(), [], (sortie, self.journal()))
        self.assertIn("GTK4 installed. This update will continue in the terminal.", sortie)
        self.assertEqual((self.ami / "local.txt").read_text(), "local")
        self.assertEqual((self.ami / "amont.txt").read_text(), "amont")
        self.assertEqual(self.git_ami("log", "-1", "--format=%s"), "nc-maj : intègre main")

    def test_amont_injoignable_sans_gtk_n_installe_rien(self):
        self.git("-C", str(self.ami), "remote", "set-url", "origin", str(self.d / "absent"))
        self.sans_preparation_gtk(2, "GitHub injoignable")

    def test_reference_amont_introuvable_sans_gtk_n_installe_rien(self):
        self.git("-C", str(self.ami), "config", "remote.origin.fetch", "refs/heads/main:refs/remotes/origin/autre")
        self.git("-C", str(self.ami), "update-ref", "-d", "refs/remotes/origin/main")
        self.sans_preparation_gtk(128, "refs/remotes/origin/main")

    def test_index_verrouille_sans_gtk_n_installe_rien(self):
        (self.ami / ".git/index.lock").touch()
        self.sans_preparation_gtk(1, "le dépôt a changé ou est verrouillé")

    def test_maj_deja_verrouillee_sans_gtk_n_installe_rien(self):
        with (self.ami / ".git/nc-maj.lock").open("w") as verrou:
            fcntl.flock(verrou, fcntl.LOCK_EX | fcntl.LOCK_NB)
            self.sans_preparation_gtk(1, "Une mise à jour ou une restauration est déjà en cours")

    def test_recul_amont_sans_gtk_reste_dans_le_terminal(self):
        self.git("-C", str(self.ami), "commit", "--allow-empty", "-qm", "Ancien amont plus récent")
        self.git("-C", str(self.ami), "update-ref", "refs/remotes/origin/main", "HEAD")
        code, sortie = self.nc_maj_terminal(WAYLAND_DISPLAY="w", GI_OK="0", reponse="n\nn\n", JOURNAL_GTK="1")
        self.assertEqual(code, 1, (sortie, self.journal()))
        self.assertIn("Rien n'a changé", sortie)
        self.assertEqual(self.journal(), [], sortie)
        self.assertNotIn("Installer les paquets GTK4", sortie)

    def test_fusion_en_conflit_sans_gtk_n_installe_rien(self):
        fichier = self.ami / "installeur/nc-installeur"
        fichier.write_text("#!/bin/sh\necho perso\n")
        self.git("-C", str(self.ami), "commit", "-qam", "Commit personnel")
        self.publier_amont("installeur/nc-installeur", "#!/bin/sh\necho amont\n")
        self.sans_preparation_gtk(1, "Conflits entre l'amont et tes commits locaux")

    def test_historique_reecrit_avec_commit_local_sans_gtk_n_installe_rien(self):
        self.git("-C", str(self.ami), "commit", "--allow-empty", "-qm", "Ancien amont")
        self.git("-C", str(self.ami), "update-ref", "refs/remotes/origin/main", "HEAD")
        (self.ami / "local.txt").write_text("perso")
        self.git("-C", str(self.ami), "add", "--", "local.txt")
        self.git("-C", str(self.ami), "commit", "-qm", "Commit personnel")
        self.publier_amont("amont.txt", "amont")
        self.sans_preparation_gtk(1, "Historique amont réécrit : tes commits à toi sont intacts")

    def test_installeur_supprime_ou_non_executable_sans_gtk_n_installe_rien(self):
        auteur = self.d / "auteur"
        for supprimer in (False, True):
            with self.subTest(supprimer=supprimer):
                self.j.unlink(missing_ok=True)
                if supprimer:
                    self.git("-C", str(auteur), "rm", "-q", "install.sh")
                else:
                    (auteur / "install.sh").chmod(0o644)
                    self.git("-C", str(auteur), "add", "--", "install.sh")
                self.git("-C", str(auteur), "commit", "-qm", "Installeur indisponible")
                self.git("-C", str(auteur), "push", "-q", "origin", "main")
                self.sans_preparation_gtk(127 if supprimer else 126, "install.sh")

    def test_un_seul_fetch_si_les_paquets_sont_refuses(self):
        self.publier_amont("amont.txt", "amont")
        trace = self.d / "git.trace"
        code, sortie = self.nc_maj_terminal(WAYLAND_DISPLAY="w", GI_OK="0", reponse="n\n", GIT_TRACE=str(trace))
        self.assertEqual(code, 0, (sortie, self.journal()))
        self.assertEqual(self.journal(), ["install |||"])
        self.assertEqual(trace.read_text().count("fetch -q origin main"), 1)
        self.assertEqual((self.ami / "amont.txt").read_text(), "amont")

    def test_sans_gtk_propose_les_paquets_et_ouvre_la_fenetre_apres_installation(self):
        cas = {
            'ID=arch': ('pacman -S --needed', 'python-gobject gtk4 libadwaita'),
            'ID=debian\nVERSION_CODENAME=trixie': ('apt-get -o Acquire::Retries=3 -o Acquire::Retries::Delay=false install -y',
                                                  'python3-gi gir1.2-gtk-4.0 gir1.2-adw-1'),
            'ID=fedora': ('dnf install -y', 'python3-gobject gtk4 libadwaita'),
            'ID=opensuse-tumbleweed\nID_LIKE="opensuse suse"': ('zypper --non-interactive install',
                'python3-gobject python3-gobject-Gdk typelib-1_0-Gtk-4_0 typelib-1_0-Adw-1'),
        }
        for os_release, (commande, paquets) in cas.items():
            with self.subTest(os_release):
                self.j.unlink(missing_ok=True)
                self.j.with_suffix('.gtk').unlink(missing_ok=True)
                pathlib.Path(self.env['NC_OS_RELEASE']).write_text(os_release + '\n')
                code, sortie = self.nc_maj_terminal(WAYLAND_DISPLAY="w", GI_OK="0", reponse="o\n")
                self.assertEqual(code, 0, sortie)
                self.assertIn(f"Fenêtre de mise à jour indisponible : GTK4 et libadwaita ne sont pas utilisables (paquets : {paquets}).", sortie)
                self.assertIn(f"Installer les paquets GTK4 de l'installeur graphique ({paquets}) ? [O/n]", sortie)
                self.assertIn(f"sudo {commande} {paquets}", self.journal())
                self.assertEqual(self.fenetres(), [f"python3 {self.ami}/installeur/nc-installeur --maj"])
                self.assertNotIn("install |||", self.journal())

    def test_sans_gtk_refus_ou_echec_reste_au_terminal(self):
        for reponse, echec, inutilisable in (("n", "0", "0"), ("o", "1", "0"), ("o", "0", "1")):
            with self.subTest(reponse=reponse, echec=echec, inutilisable=inutilisable):
                self.j.unlink(missing_ok=True)
                code, sortie = self.nc_maj_terminal("--en", WAYLAND_DISPLAY="w", GI_OK="0", reponse=reponse + "\n",
                                                    ECHEC_GTK=echec, GTK_RESTE_INDISPONIBLE=inutilisable)
                self.assertEqual(code, 0, sortie)
                self.assertIn("Update window unavailable: GTK4 and libadwaita cannot be used (packages: python-gobject gtk4 libadwaita).", sortie)
                self.assertIn("Install the GTK4 packages for the graphical installer (python-gobject gtk4 libadwaita)? [Y/n]", sortie)
                attendu = ["sudo pacman -S --needed python-gobject gtk4 libadwaita"] if reponse == "o" else []
                self.assertEqual(self.journal(), attendu + ["install |||--en"])

    def test_nixos_et_distribution_inconnue_expliquent_sans_proposer_d_installation(self):
        for distro in ("nixos", "autre"):
            with self.subTest(distro):
                self.j.unlink(missing_ok=True)
                pathlib.Path(self.env['NC_OS_RELEASE']).write_text(f'ID={distro}\n')
                code, sortie = self.nc_maj_terminal(WAYLAND_DISPLAY="w", GI_OK="0", reponse="o\n")
                self.assertEqual(code, 0, sortie)
                self.assertIn("Fenêtre de mise à jour indisponible : GTK4 et libadwaita ne sont pas utilisables. Mise à jour dans le terminal.", sortie)
                self.assertNotIn("Installer les paquets", sortie)
                self.assertEqual(self.journal(), ["install |||"])

    def test_graphique_non_interactif_explique_sans_proposer_d_installation(self):
        r = self.nc_maj("--graphique", WAYLAND_DISPLAY="w", GI_OK="0")
        self.assertIn("Fenêtre de mise à jour indisponible", r.stderr)
        self.assertNotIn("Installer les paquets", r.stdout + r.stderr)
        self.assertEqual(self.journal(), ["install |||"])

    def test_entree_non_interactive_reste_au_terminal(self):
        r = self.nc_maj(WAYLAND_DISPLAY="w")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(self.fenetres(), [])
        self.assertEqual(self.journal(), ["install |||"])

    def test_aide_et_verifier_sans_fenetre(self):
        code, sortie = self.nc_maj_terminal("--help", WAYLAND_DISPLAY="w")
        self.assertEqual(code, 0)
        self.assertIn("--terminal", sortie)
        self.assertIn("--no-system", sortie)
        self.assertEqual(self.journal(), [])
        self.nc_maj_terminal("verifier", WAYLAND_DISPLAY="w")
        self.assertEqual(self.fenetres(), [])

    def test_la_fenetre_lance_nc_maj_en_mode_texte(self):
        """Pas de boucle : la commande que la fenêtre lance (construire_commande), exécutée dans un terminal d'une
        session graphique avec GTK, ne rouvre pas la fenêtre et va jusqu'à install.sh."""
        argv, env = M.construire_commande(M.options_install("complet", "fr"), "/s", "/e",
                                          dict(self.env, NC_MAJ_SCRIPT=str(G.NC_MAJ)), maj=True)
        self.assertEqual(argv[:2], [str(G.NC_MAJ), "--terminal"])
        env.update(WAYLAND_DISPLAY="w", GI_OK="1")
        maitre, esclave = pty.openpty()
        p = subprocess.Popen(["bash"] + argv, env=env, stdin=subprocess.DEVNULL, stdout=esclave, stderr=esclave,
                             close_fds=True, start_new_session=True)
        os.close(esclave)
        sortie = lire_pty(maitre)
        os.close(maitre)
        self.assertEqual(p.wait(timeout=60), 0, sortie)
        self.assertEqual(self.fenetres(), [])
        self.assertEqual(self.journal(), ["install 1|/s|/e|--fr"])

    def test_notification_sans_fenetre_ouvre_le_terminal(self):
        self.nc_maj("annoncer", "texte")
        j = self.journal()
        self.assertEqual(len(j), 1, j)
        self.assertTrue(j[0].startswith("terminal "), j)

    def annoncer_depuis_un_terminal(self, reponse="o\n", **env):
        dossier = self.home / ".local/bin"
        dossier.mkdir(parents=True, exist_ok=True)
        nc_maj_installe = dossier / "nc-maj"
        shutil.copy(G.NC_MAJ, nc_maj_installe)
        G.ecrire(self.faux / "kitty", 'echo "terminal" >> "$J"; shift; exec "$@"')
        return self.nc_maj_terminal("annoncer", "texte", prog=nc_maj_installe, WAYLAND_DISPLAY="w",
                                    reponse=reponse + "\n", **env)

    def test_notification_depot_modifie_avec_et_sans_gtk(self):
        installeur = self.ami / "installeur/nc-installeur"
        installeur.write_text(installeur.read_text() + "# modification locale\n")
        code, sortie = self.annoncer_depuis_un_terminal(GI_OK="1")
        self.assertEqual(code, 0, sortie)
        self.assertEqual(len(self.fenetres()), 1, self.journal())
        self.j.unlink()
        code, sortie = self.annoncer_depuis_un_terminal(GI_OK="0", JOURNAL_GTK="1", GTK_RESTE_INDISPONIBLE="1")
        self.assertEqual(code, 0, sortie)  # la commande du terminal attend Entrée après le refus
        self.assertEqual(self.journal(), ["terminal"], sortie)
        self.assertNotIn("Installer les paquets GTK4", sortie)
        self.verifier_message_refus_modifications(sortie)
        self.assertIn("Entrée pour fermer", sortie)

    def test_notification_sans_gtk_propose_le_rattrapage_dans_le_terminal_ouvert(self):
        code, sortie = self.annoncer_depuis_un_terminal(GI_OK="0")
        self.assertEqual(code, 0, sortie)
        self.assertEqual(sortie.count("Installer les paquets GTK4"), 1, sortie)
        self.assertEqual(self.journal(), ["terminal", "sudo pacman -S --needed python-gobject gtk4 libadwaita",
                                           f"python3 {self.ami}/installeur/nc-installeur --maj"])
        self.assertIn("Entrée pour fermer", sortie)


class Pur(unittest.TestCase):
    def test_lire_choix(self):
        texte = ("firefox\tplus\tn\t0\tConfig Firefox\tDans ton profil\n"
                 "grub\tsysteme\to\t1\tThème GRUB\tLe menu\n"
                 "grub\tsysteme\tn\t1\tEn double\tx\n"            # un id une seule fois
                 "Mauvais Id\tplus\to\t0\tT\tx\n"
                 "x\tautre\to\t0\tT\tx\n"                          # groupe inconnu
                 "y\tplus\toui\t0\tT\tx\n"                         # défaut inconnu
                 "z\tplus\to\t0\t\tx\n"                            # sans titre
                 "trop\tde\tcolonnes\ta\tb\tc\td\n"
                 "w\tplus\to\t0\tTitre \x1b[31mrouge\x1b[0m\x07\tdétail\n")
        c = M.lire_choix(texte)
        self.assertEqual([x["id"] for x in c], ["firefox", "grub", "w"])
        self.assertEqual(c[0], {"id": "firefox", "groupe": "plus", "defaut": "n", "sensible": False,
                                "titre": "Config Firefox", "detail": "Dans ton profil"})
        self.assertTrue(c[1]["sensible"])
        self.assertEqual(c[2]["titre"], "Titre rouge")
        self.assertEqual(M.lire_choix(""), [])

    def test_titre_de_la_fenetre(self):
        self.assertEqual(M.titre_fenetre(M.T["fr"], True), "Mise à jour")
        self.assertEqual(M.titre_fenetre(M.T["en"], True), "Update")
        self.assertEqual(M.titre_fenetre(M.T["fr"], False), "Installation")
        self.assertEqual(M.titre_fenetre(M.T["en"], False), "Installation")

    def test_reponses(self):
        c = M.lire_choix("a\tplus\to\t0\tA\t\nb\tsysteme\to\t1\tB\t\nc\tplus\tn\t0\tC\t\n")
        self.assertEqual(M.reponses_choix(c, ["b", "c", "pas-affiche"]), "a=n b=o c=o")
        self.assertEqual(M.reponses_choix(c, []), "a=n b=n c=n")
        self.assertEqual(M.reponses_choix([], ["a"]), "")

    def test_lister_choix_avec_un_faux_install_sh(self):
        with tempfile.TemporaryDirectory() as d:
            faux = pathlib.Path(d, "install.sh")
            faux.write_text('#!/bin/sh\necho "$*" > "$J"; env | grep -c "^NC_UI\\|^NC_REPONSES" >> "$J"\n'
                            'printf "firefox\\tplus\\tn\\t0\\tFirefox\\tx\\n"\n')
            faux.chmod(0o755)
            env = dict(os.environ, NC_INSTALLEUR_SCRIPT=str(faux), J=str(pathlib.Path(d, "j")), NC_UI="1",
                       NC_UI_SORTIE="/s", NC_REPONSES="a=o")
            self.assertEqual([c["id"] for c in M.lister_choix("no-system", "en", env)], ["firefox"])
            args, n = pathlib.Path(d, "j").read_text().split("\n")[:2]
            self.assertEqual(args, "--lister-choix --no-system --en")
            self.assertEqual(n, "0", "NC_UI ou NC_REPONSES passés à la liste")
            faux.write_text("#!/bin/sh\necho 'firefox\tplus\tn\t0\tFirefox\tx'\nexit 1\n")
            self.assertEqual(M.lister_choix("complet", "fr", env), [], "un échec ne propose rien")
            env["NC_INSTALLEUR_SCRIPT"] = str(pathlib.Path(d, "absent"))
            self.assertEqual(M.lister_choix("complet", "fr", env), [])


class EtapeDemandee(unittest.TestCase):
    """--restore et --seulement : pas de page « Ce que tu acceptes » (aucune case ne doit répondre à leur place)."""

    def setUp(self):
        d = tempfile.TemporaryDirectory()
        self.addCleanup(d.cleanup)
        self.j = pathlib.Path(d.name, "j")
        faux = pathlib.Path(d.name, "install.sh")
        faux.write_text('#!/bin/sh\necho "$*" >> "$J"\nprintf "assistant-vpn\\tsysteme\\tn\\t1\\tKill switch\\tx\\n"\n')
        faux.chmod(0o755)
        self.env = dict(os.environ, NC_INSTALLEUR_SCRIPT=str(faux), J=str(self.j))

    def test_restore_et_seulement_sans_liste(self):
        for reste in (["--seulement", "killswitch"], ["--seulement", "energie"], ["--seulement=killswitch"],
                      ["--restore"], ["--oui", "--seulement", "killswitch"]):
            with self.subTest(reste=reste):
                self.assertEqual(M.lister_choix("complet", "fr", self.env, reste=reste), [])
        self.assertFalse(self.j.exists(), "install.sh --lister-choix lancé quand même")

    def test_autres_options_transmises(self):
        self.assertEqual([c["id"] for c in M.lister_choix("complet", "fr", self.env, reste=["--garmin"])],
                         ["assistant-vpn"])
        self.assertEqual(self.j.read_text().split("\n")[0], "--lister-choix --fr --garmin")


def fonctions_ask():
    src = (REPO / "install.sh").read_text()
    d = src.index("nc_json_echappe() {")
    f = src.index("\nsay()", d)
    a = src.index("ask() {")
    z = src.index("\nANNULE=10", a)
    return src[d:f] + "\nsans_tty() { true; }\n" + src[a:z]


class ReponsesDAvance(unittest.TestCase):
    """La vraie fonction ask() d'install.sh, extraite : NC_QID + NC_REPONSES."""

    def setUp(self):
        self.b = Banc()
        self.addCleanup(self.b.fin)

    def lancer(self, reponses, ui="1", live=("1 o", "2 o")):
        e = self.b.env(entree=None)
        e.update(NC_UI_ENTREE=str(self.b.entree), NC_REPONSES=reponses)
        os.mkfifo(self.b.entree)
        fd = os.open(self.b.entree, os.O_RDWR)
        for ligne in live:
            os.write(fd, (ligne + "\n").encode())
        script = (f"MODE={getattr(self, 'mode', 'full')}; NC_UI={ui}; NC_UI_ID=0; NC_UI_IN=1; OUI=0; t(){{ echo \"$1\"; }}; info(){{ echo \"INFO $*\"; }}\n"
                  'exec 3>>"$NC_UI_SORTIE"; exec 4<>"$NC_UI_ENTREE"\n' + fonctions_ask() + "\n"
                  'NC_QID=firefox ask "Firefox ?" o && echo FAIT_firefox\n'
                  'NC_QID=grub ask "GRUB ?" n sensible && echo FAIT_grub\n'
                  'NC_QID=autre ask "Pas dans la liste ?" n && echo FAIT_autre\n'
                  'ask "Sans identifiant ?" n && echo FAIT_sansid\n'
                  'echo "QID=[${NC_QID:-}]"\n')
        r = subprocess.run(["bash", "-c", script], env=e, capture_output=True, text=True, timeout=20)
        os.close(fd)
        evs = [json.loads(l) for l in self.b.sortie.read_text().splitlines()] if self.b.sortie.exists() else []
        return r, [ev["question"] for ev in evs if ev["type"] == "question"]

    def test_decoche_pas_fait_ni_redemande_coche_fait_hors_liste_pose(self):
        r, questions = self.lancer("firefox=n grub=o")
        self.assertNotIn("FAIT_firefox", r.stdout, "décoché : pas fait")
        self.assertIn("FAIT_grub", r.stdout, "coché : fait, même sensible et non par défaut")
        self.assertEqual(questions, ["Pas dans la liste ?", "Sans identifiant ?"], "seules les questions hors liste")
        self.assertIn("FAIT_autre", r.stdout)       # réponses « o » de la fenêtre, en direct
        self.assertIn("FAIT_sansid", r.stdout)
        self.assertIn("INFO Firefox ? -> non", r.stdout)
        self.assertIn("QID=[]", r.stdout, "NC_QID ne déborde pas sur la suite")

    def test_mode_seulement_toujours_pose(self):
        """--seulement : l'étape demandée exprès ; une case (même décochée) ne répond jamais à sa place."""
        self.mode = "seulement"
        r, questions = self.lancer("firefox=n grub=n")
        self.assertIn("Firefox ?", questions)
        self.assertIn("GRUB ?", questions)
        self.assertIn("FAIT_firefox", r.stdout)       # réponse « o » donnée en direct

    def test_en_double_non_l_emporte(self):
        r, _ = self.lancer("grub=o grub=n firefox=n")
        self.assertNotIn("FAIT_grub", r.stdout)

    def test_hors_fenetre_ignore(self):
        """Sans NC_UI=1 (terminal, script) : NC_REPONSES ne compte pas ; une étape sensible reste à non sans --oui."""
        r, questions = self.lancer("firefox=n grub=o", ui="0", live=())
        self.assertIn("FAIT_firefox", r.stdout)   # réponse par défaut (o), pas la case décochée
        self.assertNotIn("FAIT_grub", r.stdout)
        self.assertEqual(questions, [])


class InstallFichiers(unittest.TestCase):
    """Le vrai install.sh --files-only (banc de test_install_ui) : les lignes de ~/.zshrc proposées à chaque mise à jour."""

    def setUp(self):
        self.b = Banc()
        self.addCleanup(self.b.fin)
        self.zshrc = self.b.home / ".zshrc"
        self.zshrc.write_text("# à moi\n[[ -r ~/.config/nc/ia.zsh ]] && source ~/.config/nc/ia.zsh\n")

    def oui(self, ev):
        return f"{ev['id']} o" if ev["type"] == "question" else None

    def test_decoche_pas_fait_ni_demande(self):
        code, sortie, evs = self.b.lance("--files-only", repond=self.oui, env_plus={"NC_REPONSES": "zsh-outils=n"})
        self.assertEqual(code, 0, sortie)
        self.assertFalse([e for e in evs if e["type"] == "question" and "outils modernes" in e["question"]])
        self.assertNotIn("outils.zsh", self.zshrc.read_text())

    def test_coche_fait_et_question_hors_liste_posee(self):
        code, sortie, evs = self.b.lance("--files-only", repond=self.oui, env_plus={"NC_REPONSES": "zsh-outils=o"})
        self.assertEqual(code, 0, sortie)
        questions = [e["question"] for e in evs if e["type"] == "question"]
        self.assertFalse([q for q in questions if "outils modernes" in q], questions)
        self.assertTrue([q for q in questions if "commandes longues" in q], "zsh-terminal, hors liste : posée")
        self.assertTrue([q for q in questions if "On y va" in q], "On y va : toujours posée")
        texte = self.zshrc.read_text()
        self.assertIn("source ~/.config/nc/outils.zsh", texte)
        self.assertIn("source ~/.config/nc/terminal.zsh", texte)


class Lister(unittest.TestCase):
    """install.sh --lister-choix dans le banc : la liste, et rien d'autre (ni sudo, ni fichier, ni question)."""

    def setUp(self):
        self.b = Banc()
        self.addCleanup(self.b.fin)

    def etat(self):   # sans les journaux du banc (appels, vars)
        return sorted(str(p.relative_to(self.b.d)) for p in self.b.d.rglob("*") if p.name not in ("appels", "vars"))

    def lister(self, *args, banc=None):
        b = banc or self.b
        e = b.env(ui=False, entree=None)
        r = subprocess.run(["bash", str(REPO / "install.sh"), "--lister-choix", *args], env=e,
                           stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=60)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        choix = M.lire_choix(r.stdout)
        self.assertEqual(len(choix), len(r.stdout.splitlines()), "ligne illisible : " + r.stdout)
        return choix

    def test_zshrc_et_firefox(self):
        (self.b.home / ".zshrc").write_text("source ~/.config/nc/ia.zsh\n")
        self.assertEqual([c["id"] for c in self.lister("--files-only")], ["zsh-outils", "zsh-terminal"])
        (self.b.home / ".zshrc").write_text("source ~/.config/nc/ia.zsh\nsource ~/.config/nc/outils.zsh\n"
                                             "source ~/.config/nc/terminal.zsh\n")
        self.assertEqual(self.lister("--files-only"), [], "déjà fait : pas proposé")
        bin_ = self.b.home / ".local/bin"
        bin_.mkdir(parents=True)
        (bin_ / "nc-firefox").write_text('#!/bin/sh\ncase "$1" in profil) exit 0;; *) exit 1;; esac\n')
        (bin_ / "nc-firefox").chmod(0o755)
        ids = [c["id"] for c in self.lister("--no-system")]
        self.assertIn("firefox", ids)
        self.assertNotIn("firefox", [c["id"] for c in self.lister("--files-only")])
        c = next(c for c in self.lister("--no-system", "--fr") if c["id"] == "firefox")
        self.assertEqual((c["groupe"], c["defaut"], c["sensible"]), ("plus", "n", False))
        self.assertIn("Firefox", c["titre"])

    def test_rien_pour_restore_et_seulement(self):
        (self.b.home / ".zshrc").write_text("source ~/.config/nc/ia.zsh\n")
        self.assertTrue(self.lister())                       # témoin : il y a bien des choix en installation
        for args in (["--restore"], ["--seulement", "killswitch"], ["--seulement=energie"]):
            self.assertEqual(self.lister(*args), [], args)

    def test_sans_systeme_hors_installation_complete(self):
        for mode in ("--no-system", "--files-only"):
            self.assertEqual([c for c in self.lister(mode) if c["groupe"] == "systeme"], [], mode)

    def test_nixos_ni_systeme_ni_terminal(self):
        b = Banc(famille="nixos")
        self.addCleanup(b.fin)
        ids = [c["id"] for c in self.lister(banc=b)]
        for i in ("terminal", "neovim", "energie", "grub", "sddm", "nvidia", "paccache"):
            self.assertNotIn(i, ids)

    def test_ne_fait_rien(self):
        (self.b.home / ".zshrc").write_text("source ~/.config/nc/ia.zsh\n")
        avant = self.etat()
        t0 = time.monotonic()
        choix = self.lister()      # installation complète : étapes système comprises (lues sur ce PC, sans rien écrire)
        self.assertLess(time.monotonic() - t0, 30)
        self.assertEqual(self.etat(), avant, "un fichier a été écrit")
        # Seule lecture permise du gestionnaire de paquets : « pacman -Si tlp-pd » (portable, sans rafraîchir les listes)
        appels = [l for l in self.b.appels().splitlines() if l != "pacman -Si tlp-pd"]
        self.assertEqual(appels, [], "sudo, gestionnaire de paquets ou réseau appelé")
        self.assertTrue(all(c["groupe"] in ("plus", "systeme") for c in choix))
        self.assertIn("energie", [c["id"] for c in choix])   # aucun service de profils actif dans le banc

    def test_lister_choix_de_la_fenetre_avec_le_vrai_install_sh(self):
        (self.b.home / ".zshrc").write_text("source ~/.config/nc/ia.zsh\n")
        env = dict(self.b.env(ui=False, entree=None), NC_INSTALLEUR_SCRIPT=str(REPO / "install.sh"))
        self.assertEqual([c["id"] for c in M.lister_choix("files-only", "en", env)], ["zsh-outils", "zsh-terminal"])
        self.assertEqual(M.lister_choix("files-only", "en", env)[0]["titre"], "Modern terminal tools")

    def test_chaque_choix_a_sa_question(self):
        """Chaque id listé correspond à au moins un « NC_QID=id ask » d'install.sh (et inversement)."""
        import re
        src = (REPO / "install.sh").read_text()
        bloc = src[src.index('if [ "$LISTER" = 1 ]; then'):src.index("# ── Retour arrière")]
        listes = set(re.findall(r"\blc ([a-z0-9-]+) (?:plus|systeme) [on] [01] ", bloc))
        poses = set(re.findall(r"NC_QID=([a-z0-9-]+) ask \"", src))
        # Choix sans question en mode terminal (aucune question nouvelle) : réponse lue directement dans NC_REPONSES
        lus = set(re.findall(r'"1:"\*" ([a-z0-9-]+)=n "\*\)', src))
        self.assertEqual(lus, {"plugin-gestes"})
        self.assertTrue(listes)
        self.assertEqual(listes, poses | lus)


PG = ".local/share/nc/plugins/nc-gestes"


class PluginGestes(unittest.TestCase):
    """Case « plugin-gestes » : vrai install.sh (banc), faux pkg-config ; rien n'est compilé ni chargé ici."""

    def setUp(self):
        self.b = Banc()
        self.addCleanup(self.b.fin)
        # faux pkg-config : en-têtes d'Hyprland présents tant que le fichier « entetes » existe
        (self.b.d / "entetes").touch()
        p = self.b.bin / "pkg-config"
        p.write_text(f'#!/bin/sh\necho "pkg-config $*" >> "{self.b.d}/pkg"\n[ -e "{self.b.d}/entetes" ]\n')
        p.chmod(0o755)
        self.rc = self.b.home / ".config/nc/reglages.conf"
        self.marque = self.b.home / ".local/state/noctalia-config/plugin-gestes-propose"

    def get(self):
        """La valeur vue par nc-reglages (copié par install.sh dans le HOME du banc)."""
        r = subprocess.run([sys.executable, str(self.b.home / ".local/bin/nc-reglages"), "get", "PLUGIN_GESTES"],
                           env=self.b.env(ui=False, entree=None), capture_output=True, text=True, timeout=30)
        return r.stdout.strip()

    def sauvegardes(self):
        return sorted((self.b.home / ".local/state/noctalia-config").glob("backup-*/.config/nc/reglages.conf"))

    def oui(self, ev):
        return f"{ev['id']} o" if ev["type"] == "question" else None

    def session(self):
        """Fausse session Hyprland compatible : faux hyprctl (état « chargé » dans un fichier), faux make et g++,
        en-têtes du même commit ; le journal dit ce qui a été compilé ou chargé. Rien de vrai n'est lancé."""
        e = self.b.d / "hypr"
        (e / "inc/hyprland/src").mkdir(parents=True)
        (e / "inc/hyprland/src/version.h").write_text('#define GIT_COMMIT_HASH "abc123"\n')
        self.jh = self.b.d / "hypr.log"
        faux = {
            "hyprctl": f'''echo "hyprctl $*" >> "{self.jh}"
case "$1 $2" in
  "version -j") echo '{{"commit": "abc123"}}' ;;
  "plugin list") if [ -e "{e}/charge" ]; then echo '[{{"name": "nc-gestes"}}]'; else echo '[]'; fi ;;
  "plugin load") touch "{e}/charge"; echo ok ;;
  "plugin unload") rm -f "{e}/charge"; echo ok ;;
  *) echo ok ;;
esac''',
            "pkg-config": f'''echo "pkg-config $*" >> "{self.b.d}/pkg"
case "$1" in --cflags-only-I) echo "-I{e}/inc/hyprland/src" ;; *) [ -e "{self.b.d}/entetes" ] ;; esac''',
            "make": f'''echo "make $*" >> "{self.jh}"
for a in "$@"; do case "$a" in SORTIE=*) echo so > "${{a#SORTIE=}}" ;; esac; done''',
            "g++": "exit 0",
        }
        for nom, corps in faux.items():
            p = self.b.bin / nom
            p.unlink(missing_ok=True)
            p.write_text("#!/bin/sh\n" + corps + "\n")
            p.chmod(0o755)
        for nom in ("jq", "nice", "flock"):
            p = self.b.bin / nom
            p.unlink(missing_ok=True)
            p.symlink_to(shutil.which(nom))
        self.charge = e / "charge"
        return {"HYPRLAND_INSTANCE_SIGNATURE": "essai"}

    def journal_hypr(self):
        return self.jh.read_text().splitlines() if self.jh.exists() else []

    def sources_existantes(self):
        src = self.b.home / PG
        (src / "src").mkdir(parents=True)
        (src / "Makefile").write_text("all:\n")
        (src / "src/main.cpp").write_text("// ancien\n")

    def questions_plugin(self, evs):
        return [e for e in evs if e["type"] == "question" and "plugin" in e["question"].lower()]

    def test_listee_seulement_si_compilable_et_jamais_choisie(self):
        lister = Lister.lister.__get__(self)
        c = [c for c in lister("--files-only") if c["id"] == "plugin-gestes"]
        self.assertEqual(len(c), 1)
        self.assertEqual((c[0]["groupe"], c[0]["defaut"], c[0]["sensible"]), ("plus", "o", False))
        self.assertIn("Plugin Hyprland", c[0]["titre"])
        self.assertIn("pkg-config --exists hyprland", (self.b.d / "pkg").read_text())
        self.rc.parent.mkdir(parents=True)
        self.rc.write_text("PLUGIN_GESTES=non\nPLUGIN_GESTES=oui\n")          # la dernière ligne compte : oui
        self.assertIn("plugin-gestes", [c["id"] for c in lister("--files-only")])
        self.rc.write_text("PLUGIN_GESTES=non\n")                             # non choisi dans nc-reglages
        self.assertNotIn("plugin-gestes", [c["id"] for c in lister("--files-only")])
        # déjà répondu dans la fenêtre (marque), même si nc-reglages a depuis effacé la ligne en remettant « oui »
        self.rc.write_text("TAPOTER_CLIC=non\n")
        self.marque.parent.mkdir(parents=True)
        self.marque.touch()
        self.assertNotIn("plugin-gestes", [c["id"] for c in lister("--files-only")])
        self.marque.unlink()
        (self.b.d / "entetes").unlink()                                   # pas compilable ici : pas proposé
        self.assertNotIn("plugin-gestes", [c["id"] for c in lister("--files-only")])

    def test_decochee_ecrit_non_sources_gardees(self):
        """Écrit par nc-reglages (son verrou, son fichier temporaire), après la sauvegarde de reglages.conf. Les
        sources sont copiées quand même : c'est le réglage qui empêche compilation et chargement (réactivable)."""
        self.rc.parent.mkdir(parents=True)
        self.rc.write_text("TAPOTER_CLIC=non\n")
        code, sortie, evs = self.b.lance("--files-only", repond=self.oui, env_plus={"NC_REPONSES": "plugin-gestes=n"})
        self.assertEqual(code, 0, sortie)
        self.assertEqual(self.get(), "non")
        self.assertIn("TAPOTER_CLIC=non", self.rc.read_text())
        self.assertEqual([p.read_text() for p in self.sauvegardes()], ["TAPOTER_CLIC=non\n"], "pas de sauvegarde")
        self.assertTrue((self.b.home / PG / "Makefile").is_file(), "sources pas copiées : réactivation impossible")
        self.assertTrue(self.marque.exists())
        self.assertEqual(self.questions_plugin(evs), [])

    def test_decochee_lien_symbolique_garde(self):
        """reglages.conf en lien symbolique (stow…) : le lien reste, sa cible est modifiée."""
        cible = self.b.d / "dotfiles/reglages.conf"
        cible.parent.mkdir()
        cible.write_text("TAPOTER_CLIC=non\n")
        self.rc.parent.mkdir(parents=True)
        self.rc.symlink_to(cible)
        code, sortie, _ = self.b.lance("--files-only", repond=self.oui, env_plus={"NC_REPONSES": "plugin-gestes=n"})
        self.assertEqual(code, 0, sortie)
        self.assertTrue(self.rc.is_symlink(), "le lien a été remplacé par un fichier")
        self.assertIn("PLUGIN_GESTES=non", cible.read_text())

    def test_decochee_puis_restore_lien_et_contenu(self):
        """reglages.conf en lien vers des dotfiles : --restore remet les anciens octets dans la cible, le lien reste,
        et la marque « déjà proposé » est mise de côté (la case reviendra)."""
        cible = self.b.d / "dotfiles/reglages.conf"
        cible.parent.mkdir()
        cible.write_text("TAPOTER_CLIC=non\n")
        self.rc.parent.mkdir(parents=True)
        self.rc.symlink_to(cible)
        code, sortie, _ = self.b.lance("--files-only", repond=self.oui, env_plus={"NC_REPONSES": "plugin-gestes=n"})
        self.assertEqual(code, 0, sortie)
        self.assertIn("PLUGIN_GESTES=non", cible.read_text())
        self.assertTrue(self.marque.exists())
        self.b.entree.unlink()
        code, sortie, _ = self.b.lance("--restore", repond=self.oui)
        self.assertEqual(code, 0, sortie)
        self.assertTrue(self.rc.is_symlink(), "le lien a été remplacé par un fichier")
        self.assertEqual(self.rc.resolve(), cible.resolve())
        self.assertEqual(cible.read_text(), "TAPOTER_CLIC=non\n", "PLUGIN_GESTES=non a survécu au retour arrière")
        self.assertFalse(self.marque.exists())

    def test_sans_sources_refuser_puis_reactiver(self):
        """Jamais eu les sources -> case décochée -> « oui » dans nc-reglages : compilé et chargé tout de suite."""
        env = self.session()
        code, sortie, _ = self.b.lance("--files-only", repond=self.oui, env_plus={"NC_REPONSES": "plugin-gestes=n"})
        self.assertEqual(code, 0, sortie)
        self.assertEqual(self.get(), "non")
        self.assertEqual([l for l in self.journal_hypr() if l.startswith(("make", "hyprctl plugin load"))], [])
        r = subprocess.run([sys.executable, str(self.b.home / ".local/bin/nc-reglages"), "set", "PLUGIN_GESTES", "oui"],
                           env=dict(self.b.env(ui=False, entree=None), **env), capture_output=True, text=True,
                           timeout=30)
        self.assertEqual(r.returncode, 0, r.stderr)
        fin = time.monotonic() + 20                         # nc-plugin-sync tourne en arrière-plan
        while time.monotonic() < fin and not self.charge.exists():
            time.sleep(0.1)
        self.assertTrue(self.charge.exists(), self.journal_hypr())
        self.assertEqual(len([l for l in self.journal_hypr() if l.startswith("make")]), 1)

    def test_verrou_pris_mode_complet_rien_compile_ni_charge(self):
        """Case décochée, réglage pas écrit (verrou de nc-reglages tenu), sources déjà là, session compatible : le
        refus vaut pour toute cette mise à jour, synchronisation du plugin comprise."""
        import fcntl
        env = self.session()
        self.sources_existantes()
        self.rc.parent.mkdir(parents=True)
        self.rc.write_text("TAPOTER_CLIC=non\n")
        # faux pacman : tout est déjà installé (sinon install.sh s'arrête aux paquets, avant le plugin)
        (self.b.bin / "pacman").unlink()
        (self.b.bin / "pacman").write_text('#!/bin/sh\necho "pacman $*" >> "%s"\nexit 0\n' % self.b.journal)
        (self.b.bin / "pacman").chmod(0o755)
        fd = os.open(str(self.rc) + ".lock", os.O_RDWR | os.O_CREAT, 0o600)
        self.addCleanup(os.close, fd)
        fcntl.flock(fd, fcntl.LOCK_EX)
        code, sortie, _ = self.b.lance("--no-system", repond=self.oui,
                                       env_plus=dict(env, NC_REPONSES="plugin-gestes=n", NC_REGLAGES_ATTENTE="2"))
        self.assertEqual(code, 0, sortie)
        self.assertEqual(self.rc.read_text(), "TAPOTER_CLIC=non\n")
        self.assertTrue([l for l in self.journal_hypr() if l.startswith("hyprctl plugin list")],
                        "nc-plugin-sync pas lancé : l'essai ne prouve rien\n" + sortie[-3000:])
        self.assertEqual([l for l in self.journal_hypr() if l.startswith(("make", "hyprctl plugin load"))], [])
        self.assertFalse(self.charge.exists())

    def test_decochee_verrou_pris_rien_d_ecrase(self):
        """Verrou de nc-reglages tenu ailleurs : rien n'est écrit (pas de passage en force), et le plugin n'est quand
        même pas installé cette fois (la case décochée compte)."""
        import fcntl
        self.rc.parent.mkdir(parents=True)
        self.rc.write_text("TAPOTER_CLIC=non\n")
        fd = os.open(str(self.rc) + ".lock", os.O_RDWR | os.O_CREAT, 0o600)
        self.addCleanup(os.close, fd)
        fcntl.flock(fd, fcntl.LOCK_EX)
        code, sortie, _ = self.b.lance("--files-only", repond=self.oui,
                                       env_plus={"NC_REPONSES": "plugin-gestes=n", "NC_REGLAGES_ATTENTE": "2"})
        self.assertEqual(code, 0, sortie)
        self.assertEqual(self.rc.read_text(), "TAPOTER_CLIC=non\n")
        self.assertIn("PLUGIN_GESTES", sortie)                   # l'avertissement
        self.assertFalse(self.marque.exists(), "réponse pas enregistrée : la case sera reproposée")

    def test_cochee_copie_sans_rien_ecrire(self):
        """Cochée = le défaut : reglages.conf n'est pas touché, seule la marque « déjà proposé » est posée."""
        code, sortie, evs = self.b.lance("--files-only", repond=self.oui, env_plus={"NC_REPONSES": "plugin-gestes=o"})
        self.assertEqual(code, 0, sortie)
        self.assertNotIn("PLUGIN_GESTES", self.rc.read_text() if self.rc.exists() else "")
        self.assertTrue((self.b.home / PG / "Makefile").is_file())
        self.assertTrue(self.marque.exists())
        self.assertEqual(self.questions_plugin(evs), [])

    def test_terminal_ni_question_ni_reglage(self):
        """Mode terminal (et NC_REPONSES hors fenêtre ignoré) : comme avant, sources copiées, réglage pas touché."""
        code, sortie, evs = self.b.lance("--files-only", ui=False, entree=None,
                                         env_plus={"NC_REPONSES": "plugin-gestes=n"})
        self.assertEqual(code, 0, sortie)
        self.assertTrue((self.b.home / PG / "Makefile").is_file())
        self.assertNotIn("PLUGIN_GESTES", self.rc.read_text() if self.rc.exists() else "")
        self.assertFalse(self.marque.exists())
        # sans terminal, chaque question posée laisse « -> réponse par défaut » : aucune sur le plugin
        self.assertEqual([l for l in sortie.splitlines() if "réponse par défaut" in l and "plugin" in l.lower()], [])

    def test_non_puis_oui_la_derniere_ligne_compte(self):
        self.rc.parent.mkdir(parents=True)
        self.rc.write_text("PLUGIN_GESTES=non\nPLUGIN_GESTES=oui\n")
        code, sortie, _ = self.b.lance("--files-only", ui=False, entree=None)
        self.assertEqual(code, 0, sortie)
        self.assertTrue((self.b.home / PG / "Makefile").is_file())

    def test_reglage_non_existant_respecte_sans_fenetre(self):
        self.rc.parent.mkdir(parents=True)
        self.rc.write_text("PLUGIN_GESTES=non\n")
        code, sortie, _ = self.b.lance("--files-only", ui=False, entree=None)
        self.assertEqual(code, 0, sortie)
        self.assertTrue((self.b.home / PG / "Makefile").is_file())   # gardées, pas compilées (nc-plugin-sync)
        self.assertEqual(self.rc.read_text(), "PLUGIN_GESTES=non\n")


def _gtk_ok():
    try:
        import gi
        gi.require_version("Gtk", "4.0")
        gi.require_version("Adw", "1")
        from gi.repository import Adw, Gtk  # noqa: F401
        return bool(os.environ.get("WAYLAND_DISPLAY") or os.environ.get("DISPLAY") or os.environ.get("BROADWAY_DISPLAY"))
    except Exception:
        return False


@unittest.skipUnless(_gtk_ok(), "GTK 4, libadwaita ou écran absents")
class Fenetre(unittest.TestCase):
    """La page « Ce que tu acceptes », construite sans être présentée (faux install.sh qui liste deux choix)."""

    def test_page_accepter(self):
        M.charger_gtk()
        if not M.Gtk.init_check():
            self.skipTest("pas d'écran")
        M.Adw.init()
        with tempfile.TemporaryDirectory() as d:
            faux = pathlib.Path(d, "install.sh")
            faux.write_text('#!/bin/sh\nprintf "firefox\\tplus\\tn\\t0\\tConfig Firefox\\tDans ton profil\\n'
                            'grub\\tsysteme\\to\\t1\\tThème GRUB\\tLe menu de démarrage\\n"\n')
            faux.chmod(0o755)
            app = M.Adw.Application(application_id="org.noctalia.config.installeur.testchoix")
            ui = M.Interface(app, ["--maj", "--fr"], {"NC_OS_RELEASE": "/nulle/part", "NC_INSTALLEUR_SCRIPT": str(faux),
                                                      "PATH": os.environ.get("PATH", "/usr/bin"), "HOME": d})
            self.assertEqual(ui.win.get_title(), "Mise à jour")
            self.assertTrue(ui._choix_prets.wait(20))
            ui._suite_maj()
            self.assertEqual(ui.pile.get_visible_child_name(), "accepter")
            self.assertEqual({i: c.get_active() for i, c in ui.cases.items()}, {"firefox": False, "grub": True})
            self.assertEqual(ui.reponses(), "firefox=n grub=o")
            ui.cases["firefox"].set_active(True)
            ui.cases["grub"].set_active(False)
            self.assertEqual(ui.reponses(), "firefox=o grub=n")
            # Double appel : une seule page « accepter », les cases déjà touchées gardées
            pages = ui.pile.get_pages().get_n_items()
            ui._suite_maj()
            self.assertEqual(ui.pile.get_pages().get_n_items(), pages)
            self.assertEqual(ui.reponses(), "firefox=o grub=n")
            # Double clic sur « Mettre à jour » : une seule session
            sessions = []

            class FausseSession:
                def __init__(self, *a):
                    sessions.append(a)

                def demarrer(self):
                    pass
            vrai, M.Session = M.Session, FausseSession
            maj = pathlib.Path(d, "nc-maj")
            maj.write_text("#!/bin/sh\n")
            ui.env["NC_MAJ_SCRIPT"] = str(maj)
            try:
                bouton = ui.bouton_accepter
                bouton.emit("clicked")
                bouton.emit("clicked")
                ui._lancer()
            finally:
                M.Session = vrai
            self.assertEqual(len(sessions), 1)
            self.assertFalse(bouton.get_sensitive())


if __name__ == "__main__":
    unittest.main()
