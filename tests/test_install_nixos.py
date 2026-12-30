"""install.sh sur NixOS : aucune étape du système, outils vérifiés avant la copie, unités réécrites.

Faux os-release, faux outils dans le PATH ; faux sudo, curl, wget, git, chsh et gestionnaires de
paquets qui notent leurs appels dans un journal : ils ne doivent jamais être lancés.
HOME et XDG_* pointent vers un dossier temporaire.
"""
import fcntl
import os
import pty
import re
import select
import time
import shutil
import stat
import subprocess
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
OUTILS = ["Hyprland", "hyprctl", "noctalia", "qs", "jq", "kitty", "uwsm"]
INTERDITS = ["sudo", "curl", "wget", "git", "chsh", "dnf", "apt-get", "pacman", "zypper"]
UNITES = ["noctalia.service", "nc-theme-sync.service", "nc-ile.service"]
BASE = ["python3", "bash", "sed", "find", "cmp", "awk", "timeout", "cat", "cp", "mv", "rm", "mkdir", "chmod",
        "dirname", "basename", "date", "env", "grep", "head", "tail", "tr", "sort", "uname", "id", "ln",
        "mktemp", "touch", "wc", "cut", "tee", "readlink", "stat", "diff", "ls", "printf", "sleep", "xargs",
        "install", "sh", "true", "false", "test", "uniq", "realpath", "whoami", "hostname", "sync", "df",
        "getent", "rmdir", "chown", "expr", "od", "base64", "sha256sum", "md5sum", "tar", "tput", "stty", "flock"]


def outil(dossier, nom, corps):
    p = Path(dossier) / nom
    p.unlink(missing_ok=True)       # un lien de BASE vers le vrai outil : ne jamais écrire à travers
    p.write_text("#!/bin/sh\n" + corps + "\n")
    p.chmod(p.stat().st_mode | stat.S_IEXEC)


class Banc:
    """Un HOME, un PATH de faux outils et un os-release jetables."""

    def __init__(self, famille="nixos", absents=(), groupes=None):
        self.d = Path(tempfile.mkdtemp(prefix="nc-nixos-"))
        self.home = self.d / "home"
        self.bin = self.d / "bin"
        self.journal = self.d / "appels"
        self.home.mkdir()
        self.bin.mkdir()
        (self.d / "osr").write_text(f'ID={famille}\nNAME={famille}\nVERSION_ID="25.11"\n')
        for n in OUTILS:
            if n not in absents:
                outil(self.bin, n, 'case "$1" in --version) echo "Hyprland v0.55.1"; echo "Tag: v0.55.1";; esac')
        for n in INTERDITS:
            if n != "git":
                outil(self.bin, n, f'echo "{n} $*" >> "{self.journal}"; exit 1')
        # git : les lectures du dépôt (version installée, commit) sont permises ; tout ce qui écrit ou va sur le
        # réseau est noté. En CI le dépôt est un vrai clone (.git dossier) : install.sh y lit sa version.
        outil(self.bin, "git", 'for a in "$@"; do case "$a" in rev-parse|log|diff|ls-files|status|show) '
                               'case "$a" in rev-parse) echo 0123456789abcdef0123456789abcdef01234567;; esac; exit 0;; '
                               'merge-base) exit 1;; '
                               'clone|fetch|pull|push|submodule|init|remote|checkout|reset|merge|config|am|apply) break;; esac; done; '
                               f'echo "git $*" >> "{self.journal}"; exit 1')
        outil(self.bin, "fc-match", 'echo "MaterialSymbolsRounded.ttf: Material Symbols Rounded"')
        # Groupes de l'utilisateur toujours faux (install.sh change de message selon « wheel ») : jamais ceux du compte
        # qui lance les tests. NC_TEST_GROUPES change le défaut (contrôle : le fichier passe avec et sans wheel)
        groupes = groupes or os.environ.get("NC_TEST_GROUPES", "users wheel")
        outil(self.bin, "id", f'case "$1" in -nG|-Gn) echo "{groupes}";; *) exec "{shutil.which("id")}" "$@";; esac')
        for n in BASE:
            w = shutil.which(n)
            if w and not (self.bin / n).exists():
                (self.bin / n).symlink_to(w)

    def lance(self, *args, tty=None, script=None, motif=rb"(Remplacer|Replace|On y va|Proceed)", env=None):
        """tty : réponse (« o ») tapée aux questions qui contiennent motif, dans un vrai terminal (« n » aux autres), ou
        une fonction question -> réponse ; sinon aucun terminal. script : une copie modifiée d'install.sh à lancer à la place du vrai."""
        env = {**self.env(), **(env or {})}
        cmd = ["bash", str(script or REPO / "install.sh"), *args]
        if tty is None:
            return subprocess.run(cmd, capture_output=True, text=True, stdin=subprocess.DEVNULL,
                                  start_new_session=True, env=env, timeout=120)
        pid, fd = pty.fork()
        if pid == 0:
            os.execvpe("bash", cmd, env)
        sortie = b""
        fin = time.monotonic() + 90
        while time.monotonic() < fin:
            if select.select([fd], [], [], 0.2)[0]:
                try:
                    bout = os.read(fd, 4096)
                except OSError:
                    break
                if not bout:
                    break
                sortie += bout
                if re.search(rb"\[[oOyY]/[nN]\] $", sortie):
                    question = sortie.rsplit(b"\n", 1)[-1]
                    rep = tty(question.decode(errors="replace")) if callable(tty) else tty if re.search(motif + rb"[^\n]*$", question) else "n"
                    os.write(fd, (rep + "\n").encode())
        else:
            os.kill(pid, 9)
        _, st = os.waitpid(pid, 0)
        os.close(fd)
        return subprocess.CompletedProcess(cmd, os.waitstatus_to_exitcode(st), sortie.decode(errors="replace"), "")

    def env(self):
        return {"HOME": str(self.home), "PATH": str(self.bin), "TMPDIR": str(self.d), "LANG": "C",
               "XDG_CONFIG_HOME": str(self.home / ".config"), "XDG_DATA_HOME": str(self.home / ".local/share"),
               "XDG_STATE_HOME": str(self.home / ".local/state"), "XDG_CACHE_HOME": str(self.home / ".cache"),
               "NC_INSTALLER_TEST": "1", "NC_OS_RELEASE": str(self.d / "osr"), "NC_LANGUE": "fr"}

    def appels(self):
        return self.journal.read_text() if self.journal.exists() else ""

    def fin(self):
        shutil.rmtree(self.d, ignore_errors=True)


class NixosTest(unittest.TestCase):
    def banc(self, **kw):
        b = Banc(**kw)
        self.addCleanup(b.fin)
        return b

    def test_de_bout_en_bout_rien_du_systeme(self):
        b = self.banc()
        r = b.lance("--oui")
        sortie = r.stdout + r.stderr
        self.assertEqual(r.returncode, 0, sortie)
        self.assertEqual(b.appels(), "", "un outil du système a été lancé")
        self.assertTrue((b.home / ".config/systemd/user/noctalia.service").is_file(), sortie)

    def test_theme_icone_applique_via_gsettings(self):
        b = self.banc()
        icon = b.d / "icones"
        icon.write_text("Adwaita\n")
        outil(b.bin, "gsettings", f'''
case "$1 $2 $3" in
    'get org.gnome.desktop.interface icon-theme') cat "{icon}";;
    'set org.gnome.desktop.interface icon-theme') printf '%s\\n' "$4" > "{icon}";;
    *) exit 1;;
esac
''')
        r = b.lance("--files-only")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual(icon.read_text(), "NC\n")

    def test_installation_et_restore_refusent_un_verrou_deja_pris(self):
        b = self.banc()
        state = b.home / ".local/state/noctalia-config"
        state.mkdir(parents=True)
        with (state / "verrou-maj").open("w") as verrou:
            fcntl.flock(verrou, fcntl.LOCK_EX)
            for option in ("--files-only", "--restore"):
                with self.subTest(option=option):
                    r = b.lance(option)
                    self.assertNotEqual(r.returncode, 0, r.stdout + r.stderr)
                    self.assertIn("déjà en cours", r.stdout + r.stderr)
                    self.assertEqual(list(state.glob("backup-*")), [])

    def test_unites_reecrites_sur_nixos(self):
        b = self.banc()
        r = b.lance("--oui")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        for u in UNITES:
            texte = (b.home / ".config/systemd/user" / u).read_text()
            self.assertNotIn("/usr/bin/", texte, u)
        self.assertIn("ExecStart=%h/.local/bin/nc-noctalia-session",
                      (b.home / ".config/systemd/user/noctalia.service").read_text())
        self.assertTrue((b.home / ".local/bin/nc-noctalia-session").stat().st_mode & stat.S_IXUSR)

    def test_installeur_migre_les_variables_uwsm_avant_remplacement(self):
        b = self.banc()
        uwsm = b.home / ".config/uwsm"
        uwsm.mkdir(parents=True)
        personnalisation = "export NC_TEST_UWSM=mes-variables\n"
        (uwsm / "env").write_text(personnalisation)
        r = b.lance("--oui")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn(personnalisation, (uwsm / "env.d/perso").read_text())
        self.assertNotIn(personnalisation, (uwsm / "env").read_text())
        self.assertIn('. "$HOME/.config/uwsm/env.d/perso"', (uwsm / "env").read_text())

    def test_maj_puis_retour_du_bureau_avec_une_retouche_hyprland(self):
        b = self.banc()
        git = shutil.which("git")
        (b.bin / "git").unlink()
        (b.bin / "git").symlink_to(git)
        env = dict(b.env(), GIT_CONFIG_GLOBAL=os.devnull, GIT_CONFIG_NOSYSTEM="1",
                   GIT_AUTHOR_NAME="Test", GIT_AUTHOR_EMAIL="test@example.invalid",
                   GIT_COMMITTER_NAME="Test", GIT_COMMITTER_EMAIL="test@example.invalid")

        def faire_git(*args):
            return subprocess.run([git, *args], env=env, capture_output=True, text=True,
                                  check=True, timeout=15).stdout.strip()

        amont, depot = b.d / "publie", b.d / "copie"
        amont.mkdir()
        shutil.copy2(REPO / "install.sh", amont)
        for dossier in ("home", "installeur", "plugins"):
            shutil.copytree(REPO / dossier, amont / dossier, symlinks=True,
                            ignore=shutil.ignore_patterns("__pycache__"))
        rel = Path(".config/hypr/nc/ecrans-test.lua")
        publie = amont / "home" / rel
        milieu = "".join(f"-- Ligne séparatrice {i}\n" for i in range(12))
        initial = "-- Miroir : désactivé\n" + milieu + "-- Thème : origine\n"
        publie.write_text(initial)
        faire_git("-C", str(amont), "init", "-q", "-b", "main")
        faire_git("-C", str(amont), "add", ".")
        faire_git("-C", str(amont), "commit", "-qm", "Départ")
        faire_git("clone", "-q", str(amont), str(depot))
        avant = faire_git("-C", str(depot), "rev-parse", "HEAD")

        r = b.lance("--no-system", script=depot / "install.sh", env=env)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        actif = b.home / rel
        maj = b.home / ".local/bin/nc-maj"
        outil(b.bin, "systemctl", '''
case "$*" in
    '--user is-active --quiet noctalia.service'|'--user daemon-reload'|'--user stop noctalia.service'|\
'--user is-active --quiet graphical-session.target') exit 0;;
    *) exit 1;;
esac
''')
        r = b.lance("--no-system", script=maj, env=env)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("0 fichier(s) installé(s)", r.stdout)

        # Le checkout peut perdre le droit d'exécution sans que Git le signale.
        faire_git("-C", str(depot), "config", "core.fileMode", "false")
        (depot / "home/.local/bin/nc-maj").chmod(0o644)
        r = b.lance("--files-only", script=maj, env=env)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual(stat.S_IMODE(maj.stat().st_mode), 0o755)

        uwsm = b.home / ".config/uwsm"
        (uwsm / "env.d/perso").unlink()
        ancien_env = "\n".join((uwsm / "env").read_text().splitlines()[:14]) + "\nexport NC_TEST_UWSM=conserver\n"
        (uwsm / "env").write_text(ancien_env)
        perso = initial.replace("Miroir : désactivé", "Miroir : HDMI")
        actif.write_text(perso)
        publie.write_text(initial.replace("Thème : origine", "Thème : nouveau"))
        faire_git("-C", str(amont), "commit", "-qam", "Nouveau thème")

        r = b.lance("--apercu", "--files-only", script=maj, env=env)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn(rel.name, r.stdout)
        self.assertIn("Ancien fichier UWSM", r.stdout)
        self.assertFalse((uwsm / "env.d/perso").exists())
        self.assertEqual(actif.read_text(), perso)
        self.assertEqual(faire_git("-C", str(depot), "rev-parse", "HEAD"), avant)

        r = b.lance("--files-only", script=maj, env=env)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual(actif.read_text(), perso.replace("Thème : origine", "Thème : nouveau"))
        self.assertEqual((uwsm / "env").read_text(), ancien_env)
        apres = faire_git("-C", str(depot), "rev-parse", "HEAD")
        self.assertNotEqual(apres, avant)
        self.assertEqual((b.home / ".config/nc/version-amont").read_text().strip(), apres)

        r = b.lance("--restore", tty="o", motif=rb"(Remettre|Restore)", script=maj, env=env)
        self.assertNotEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("nc-maj revenir", r.stdout + r.stderr)
        self.assertEqual(actif.read_text(), perso.replace("Thème : origine", "Thème : nouveau"))
        self.assertEqual((b.home / ".config/nc/version-installee").read_text().strip(), apres)

        service = b.d / "noctalia"
        outil(b.bin, "systemctl", f'''
case "$*" in
    '--user is-active --quiet noctalia.service'|'--user daemon-reload') ;;
    '--user stop noctalia.service'|'--user start noctalia.service')
        printf '%s ' "$2" >> "{service}"; tail -1 "{actif}" >> "{service}";;
    *) exit 1;;
esac
''')

        r = b.lance("revenir", tty="o", motif=rb"(Remettre|Revenir|Restaurer|Restore|Return)", script=maj, env=env)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual(actif.read_text(), perso)
        self.assertEqual((b.home / ".config/nc/version-installee").read_text().strip(), avant)
        self.assertEqual((b.home / ".config/nc/version-amont").read_text().strip(), avant)
        self.assertEqual(faire_git("-C", str(depot), "rev-parse", "HEAD"), apres)
        self.assertEqual(service.read_text().splitlines(), ["stop -- Thème : nouveau", "start -- Thème : origine"])

        rendu = b.home / ".local/state/noctalia-config/rendu-installe.json"
        rendu_avant = rendu.read_bytes()
        r = b.lance("--files-only", script=depot / "install.sh", env=env)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual((b.home / ".config/nc/version-amont").read_text().strip(), apres)
        self.assertNotEqual(rendu.read_bytes(), rendu_avant)
        r = b.lance("--restore", tty="o", motif=rb"(Remettre|Restore)", script=depot / "install.sh", env=env)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual((b.home / ".config/nc/version-amont").read_text().strip(), avant)
        self.assertEqual(rendu.read_bytes(), rendu_avant)
        self.assertEqual(actif.read_text(), perso)
        self.assertEqual(b.appels(), "", "aucun paquet ni accès système")

    def test_sources_en_lecture_seule_fichiers_modifiables(self):
        # Comme lancé depuis /nix/store : une copie du dépôt sans droit d'écriture
        b = self.banc()
        depot = b.d / "store-depot"
        shutil.copytree(REPO, depot, ignore=shutil.ignore_patterns(".git", "__pycache__"), symlinks=True)
        for p in [depot, *depot.rglob("*")]:
            if not p.is_symlink():
                p.chmod(stat.S_IMODE(p.stat().st_mode) & ~0o222)
        self.addCleanup(lambda: [p.chmod(stat.S_IMODE(p.stat().st_mode) | 0o200)
                                 for p in [depot, *depot.rglob("*")] if not p.is_symlink()])
        env = b.env()
        for _ in range(2):   # la 2e fois, les fichiers sont déjà à jour : ils restent modifiables
            r = subprocess.run(["bash", str(depot / "install.sh"), "--oui"], capture_output=True, text=True,
                               stdin=subprocess.DEVNULL, start_new_session=True, env=env, timeout=120)
            self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
            figes = [str(f.relative_to(b.home)) for f in (b.home / ".config").rglob("*")
                     if f.is_file() and not f.is_symlink() and not f.stat().st_mode & stat.S_IWUSR]
            self.assertEqual(figes, [], "fichiers installés en lecture seule")
        # le reste des droits suit la source : un programme reste exécutable
        self.assertTrue((b.home / ".local/bin/nc-verrou-place").stat().st_mode & stat.S_IXUSR)
        self.assertEqual(b.appels(), "")

    def test_outils_absents_sans_root(self):
        b = self.banc(absents=("uwsm",), groupes="eleves users")
        r = b.lance("--oui")
        sortie = r.stdout + r.stderr
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("uwsm", sortie)
        self.assertIn("sans root", sortie)
        self.assertNotIn("configuration Nix", sortie)

    def test_outils_absents_avec_wheel(self):
        b = self.banc(absents=("uwsm",), groupes="users wheel")
        r = b.lance("--oui")
        sortie = r.stdout + r.stderr
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("configuration Nix", sortie)

    def test_unites_inchangees_ailleurs(self):
        for fam in ["arch", "debian", "fedora", "opensuse-tumbleweed"]:
            with self.subTest(fam):
                b = self.banc(famille=fam)
                r = b.lance("--oui", "--files-only")
                self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
                texte = (b.home / ".config/systemd/user/noctalia.service").read_text()
                self.assertIn("ExecStart=%h/.local/bin/nc-noctalia-session", texte)
                self.assertNotIn("/run/current-system", texte)

    def _existants(self, b):
        (b.home / ".zshrc").write_text("ancien\n")
        (b.home / ".config/nvim").mkdir(parents=True)
        (b.home / ".config/nvim/init.lua").write_text("ancien nvim\n")

    def test_zshrc_existant_inchange_par_defaut(self):
        b = self.banc()
        self._existants(b)
        r = b.lance("--oui")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual((b.home / ".zshrc").read_text(), "ancien\n")
        self.assertEqual((b.home / ".config/nvim/init.lua").read_text(), "ancien nvim\n")
        self.assertEqual(sorted(p.name for p in (b.home / ".config/nvim").iterdir()), ["init.lua"])

    def test_zshrc_existant_remplace_si_oui(self):
        b = self.banc()
        self._existants(b)
        r = b.lance("--oui", tty="o")
        self.assertEqual(r.returncode, 0, r.stdout)
        self.assertNotEqual((b.home / ".zshrc").read_text(), "ancien\n")
        self.assertNotEqual((b.home / ".config/nvim/init.lua").read_text(), "ancien nvim\n")
        sauvegardes = [p for p in b.home.rglob("*") if p.is_file() and "ancien" in p.read_text(errors="ignore")]
        self.assertTrue(sauvegardes, "pas de sauvegarde de l'ancien .zshrc")

    def test_zshrc_nvim_absents_copies(self):
        b = self.banc()
        r = b.lance("--oui")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertTrue((b.home / ".zshrc").is_file())
        self.assertTrue((b.home / ".p10k.zsh").is_file())
        self.assertTrue((b.home / ".config/nvim").is_dir())

    def test_zshrc_lien_symbolique_inchange_par_defaut(self):
        b = self.banc()
        cible = b.d / "store-zshrc"
        cible.write_text("du store\n")
        (b.home / ".zshrc").symlink_to(cible)
        r = b.lance("--oui")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertTrue((b.home / ".zshrc").is_symlink())
        self.assertEqual(cible.read_text(), "du store\n")

    def test_outil_manquant_arret_avant_copie(self):
        b = self.banc(absents=["kitty"], groupes="users wheel")   # avec root possible : lien vers l'adaptateur
        r = b.lance("--oui")
        sortie = r.stdout + r.stderr
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("kitty", sortie)
        self.assertIn("noctalia-config-nixos", sortie)
        self.assertEqual(b.appels(), "")
        self.assertFalse((b.home / ".config/systemd").exists(), "copie faite malgré l'outil manquant")

    def test_seulement_energie_arret(self):
        b = self.banc()
        r = b.lance("--oui", "--seulement", "energie")
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("NixOS", r.stdout + r.stderr)
        self.assertEqual(b.appels(), "")


REV = "0123456789abcdef0123456789abcdef01234567"
ADAPTATEUR = "github:RaphaelBlanc/noctalia-config-nixos/" + REV + "#poste"


class AdaptateurTest(unittest.TestCase):
    """Sans root et sans outils : proposer l'adaptateur seulement si une révision relue est écrite dans le script."""

    def banc(self, rev=None, nix=True, groupes="eleves users"):
        b = Banc(absents=("uwsm",), groupes=groupes)
        self.addCleanup(b.fin)
        b.nix = b.d / "nix-args"
        if nix:   # faux nix : note un argument par ligne
            outil(b.bin, "nix", f'printf "%s\\n" "$@" > "{b.nix}"')
        b.script = None
        if rev is not None:   # copie d'install.sh avec la révision écrite dedans ; home/ reste celui du dépôt
            depot = b.d / "depot"
            depot.mkdir()
            texte = (REPO / "install.sh").read_text()
            self.assertEqual(texte.count('ADAPTATEUR_REV=""\n'), 1)
            (depot / "install.sh").write_text(texte.replace('ADAPTATEUR_REV=""\n', f'ADAPTATEUR_REV="{rev}"\n'))
            (depot / "home").symlink_to(REPO / "home")
            b.script = depot / "install.sh"
        return b

    def refuse(self, b, r):
        sortie = r.stdout + r.stderr
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("fournis-les par un environnement Nix", sortie)
        self.assertFalse(b.nix.exists(), "nix lancé")
        self.assertEqual(b.appels(), "")
        return sortie

    def test_oui_lance_la_bonne_reference(self):
        b = self.banc(rev=REV)
        r = b.lance(tty="o", script=b.script, motif=rb"communautaire \?")
        self.assertEqual(r.returncode, 0, r.stdout)
        self.assertIn(REV, r.stdout)
        self.assertEqual(b.nix.read_text().splitlines(),
                         ["--extra-experimental-features", "nix-command flakes", "run", ADAPTATEUR])

    def test_non_arret_comme_avant(self):
        b = self.banc(rev=REV)
        self.refuse(b, b.lance(tty="n", script=b.script, motif=rb"communautaire \?"))

    def test_oui_ne_lance_rien(self):
        b = self.banc(rev=REV)
        self.refuse(b, b.lance("--oui", script=b.script))

    def test_revision_vide_rien_propose(self):
        b = self.banc()
        self.assertNotIn("communautaire", self.refuse(b, b.lance(tty="o", motif=rb"")))

    def test_revision_mal_formee_comme_vide(self):
        for rev in ("abc", REV.upper(), REV + "0", REV[:-1] + "g", "main"):
            with self.subTest(rev=rev):
                b = self.banc(rev=rev)
                self.assertNotIn("communautaire", self.refuse(b, b.lance(tty="o", script=b.script, motif=rb"")))

    def test_sans_nix_comme_vide(self):
        b = self.banc(rev=REV, nix=False)
        self.assertNotIn("communautaire", self.refuse(b, b.lance(tty="o", script=b.script, motif=rb"")))

    def test_revision_de_l_environnement_ignoree(self):
        b = self.banc()
        r = b.lance(tty="o", motif=rb"", env={"ADAPTATEUR_REV": REV})
        self.assertNotIn("communautaire", self.refuse(b, r))

    def test_avec_wheel_jamais_propose(self):
        b = self.banc(rev=REV, groupes="users wheel")
        r = b.lance(tty="o", script=b.script, motif=rb"")
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("configuration Nix", r.stdout)
        self.assertNotIn("Lancer ce code", r.stdout)
        self.assertFalse(b.nix.exists())


if __name__ == "__main__":
    unittest.main()
