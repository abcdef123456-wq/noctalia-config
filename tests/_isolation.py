"""Garde-fou des tests : aucun test ne touche la vraie session. Posé une seule fois, au chargement des tests
(tests/__init__.py pour python -m unittest, tests/conftest.py pour pytest), avant tout test.

1. Les dossiers XDG (cache, réglages, état, données, runtime) pointent vers un dossier temporaire.
   Un test qui passe dict(os.environ, HOME=…) à un script hérite alors de valeurs sûres, jamais de ~/.cache ni de
   ~/.config de la vraie session (un test de nc-maj avait écrit dans le vrai ~/.cache/nc/maj-annoncee).

2. Un dossier de faux programmes passe en TÊTE du PATH : notify-send, hyprctl, noctalia, wl-copy, wl-paste, wtype,
   grim, playerctl, wpctl, brightnessctl et systemctl (un relecteur avait vu de vraies notifications « Sessions »
   apparaître sur le bureau). Chaque faux écrit « nom arguments » dans le journal ($NC_TEST_JOURNAL) et sort avec 0.
   hyprctl répond « ok », et en JSON (-j) une liste vide ou un objet vide selon la question ; wl-paste ne colle rien.
   - Un test qui veut son propre faux le met devant, dans son PATH, comme avant : le sien passe en premier.
   - Un test qui se fait un PATH minimal (sans /usr/bin) ne voit pas ces faux : il a déjà les siens.
   - Les vrais outils (sh, bash, dash, python, git, flock, timeout…) ne sont pas remplacés.

3. qs (Quickshell) : certains tests ont besoin du vrai, pour charger un fichier QML hors écran (qs -p FICHIER).
   Le faux qs renvoie donc vers le vrai quand il y a -p ou --path, sauf pour l'ipc. Tout le reste (qs ipc …,
   qs -c nc-ile ipc …, qs -c nc-ile qui lancerait la vraie île, qs kill…) est seulement noté au journal.
   Sans vrai qs sur la machine, pas de faux qs : il n'y a pas d'île à protéger, et les tests marqués
   skipUnless(shutil.which("qs")) restent sautés.

4. Un test qui a besoin d'un vrai programme dans un cadre sûr le demande à vrai(nom) (le PATH d'avant le garde-fou) :
   test_notifs met le vrai notify-send devant, sur un bus de session privé (dbus-run-session).
   Un test qui veut la branche « sans session graphique » retire WAYLAND_DISPLAY et HYPRLAND_INSTANCE_SIGNATURE :
   avec le faux qs, l'île répond toujours.

5. NC_SYSFS pointe vers un faux /sys de portable (écran rétroéclairé, batterie BAT0, secteur) : les scripts qui le
   lisent (nc-reglages, nc-conso, nc-gpu-mode, nc-video…) ne dépendent plus de la machine des tests (un runner de CI
   n'a ni batterie ni rétroéclairage, et « Écran en Économie » n'y apparaît pas). Un test qui veut un autre /sys
   met le sien dans son environnement.

6. La langue est celle de la CI : anglais (LANG=C.UTF-8, sans NC_LANGUE, LC_ALL, LC_MESSAGES ni LANGUAGE). Sur un PC en
   français, un test qui cherchait une phrase française sans fixer la langue passait ici et cassait en CI (deux fois le
   2026-10-28). Un test qui vérifie un texte français pose lui-même NC_LANGUE=fr (ou LANGUE=fr dans son reglages.conf,
   ou module.EN = False) : les versions françaises restent testées (île, nc-reglages, nc-ia…).

7. Limite de processus : ulimit -u compte TOUS les fils de l'utilisateur, ceux de ses applications comprises. Trop près de la
   limite, fork échoue au hasard : Quickshell ne lance pas ses programmes, en silence, et des tests sans rapport échouent
   (reproduit le 2026-11-03 : test_presse garde un fichier jamais supprimé). Un avertissement le dit au départ.

8. Git ne travaille plus en arrière-plan : un git fetch (nc-maj…) lançait « git maintenance --auto » détaché, qui écrivait
   encore objects/info/commit-graphs quand le test effaçait son dossier temporaire (« Directory not empty », au hasard,
   test_paquets sur Debian puis test_maj_reecriture sur Arch, 2026-11-17 et 18). gc.auto=0, maintenance.auto=false et
   fetch.writeCommitGraph=false passent par GIT_CONFIG_COUNT, hérité par chaque script lancé avec dict(os.environ, …).

Le dossier temporaire est effacé à la fin des tests."""
import atexit
import os
from pathlib import Path
import resource
import shlex
import shutil
import signal
import subprocess
import sys
import tempfile

# Les faux : nom -> ce qu'ils affichent (après avoir noté leurs arguments au journal)
FAUX = ("notify-send", "hyprctl", "noctalia", "wl-copy", "wl-paste", "wtype", "grim", "playerctl", "wpctl",
        "brightnessctl", "systemctl")

_HYPRCTL = """case " $* " in
  *" -j "*|*" --json "*)
    case " $* " in
      *" activewindow "*|*" activeworkspace "*|*" layers "*|*" devices "*|*" getoption "*|*" version "*|*" cursorpos "*|*" splash "*) echo '{}' ;;
      *) echo '[]' ;;
    esac ;;
  *) echo ok ;;
esac
"""


def dossier_court():
    """Dossier temporaire court et neutre pour les tests dont les chemins doivent rester courts (sockets de Quickshell :
    108 octets au plus) : /tmp/nct-<uid>, en 0700, à nous et pas un lien. Sinon (pris par un autre, droits trop larges,
    /tmp absent) : le dossier temporaire du système. Chaque test y crée son propre TemporaryDirectory."""
    import stat
    d = "/tmp/nct-%d" % os.getuid()
    try:
        os.mkdir(d, 0o700)
    except FileExistsError:
        pass
    except OSError:
        return tempfile.gettempdir()
    try:
        st = os.lstat(d)
    except OSError:
        return tempfile.gettempdir()
    if not stat.S_ISDIR(st.st_mode) or st.st_uid != os.getuid() or st.st_mode & 0o077:
        return tempfile.gettempdir()
    return d


def vrai(nom):
    """Le vrai programme, cherché dans le PATH d'avant le garde-fou (None s'il manque) : pour un test qui en a besoin
    dans un cadre sûr, comme test_notifs avec notify-send sur un bus de session privé."""
    return shutil.which(nom, path=os.environ.get("NC_TEST_VRAI_PATH", os.environ.get("PATH")))


def _ecrire(chemin, corps):
    chemin.write_text(corps)
    chemin.chmod(0o755)


def _poser_faux(dossier, journal, vrai_qs):
    dossier.mkdir(mode=0o700)
    def note(nom):
        return f'printf "%s\\n" "{nom} $*" >> {shlex.quote(str(journal))}\n'
    for nom in FAUX:
        _ecrire(dossier / nom, "#!/bin/sh\n" + note(nom) + (_HYPRCTL if nom == "hyprctl" else "") + "exit 0\n")
    # Faux systemd-run : toujours en échec, donc « pas de bac » pour nc-ia (sinon les moteurs d'IA factices des tests,
    # dans un faux HOME sous /tmp, seraient lancés dans un vrai bac où /tmp est privé). Les tests du vrai bac
    # (BacReel, tests/test_bac_ia.py) prennent le vrai programme avec leur propre PATH.
    _ecrire(dossier / "systemd-run", "#!/bin/sh\n" + note("systemd-run") + "exit 1\n")
    if vrai_qs:
        note_qs = note("qs")
        _ecrire(dossier / "qs", f"""#!/bin/sh
# Faux qs des tests : le vrai seulement pour un fichier QML (-p, --path), jamais pour l'ipc ni la vraie île
ipc=0; fichier=0
for a in "$@"; do
  case "$a" in
    ipc) ipc=1 ;;
    -p|--path|--path=*) fichier=1 ;;
  esac
done
if [ "$fichier" = 1 ] && [ "$ipc" = 0 ]; then
  exec {shlex.quote(vrai_qs)} "$@"
fi
{note_qs}exit 0
""")


def avis_limite_de_processus(limite=None, fils=None):
    """Le texte à afficher si la marge de RLIMIT_NPROC est trop faible pour une suite, sinon une chaîne vide."""
    if limite is None:
        limite = resource.getrlimit(resource.RLIMIT_NPROC)[0]
    if limite == resource.RLIM_INFINITY:
        return ""
    if fils is None:
        try:
            sortie = subprocess.run(["ps", "-L", "-u", str(os.getuid()), "-o", "lwp="], capture_output=True, text=True, timeout=10).stdout
        except (OSError, subprocess.SubprocessError):
            return ""
        fils = len(sortie.splitlines())
    if limite - fils >= 300:
        return ""
    return (f"Attention : ulimit -u {limite} pour {fils} fils déjà ouverts par cet utilisateur. Près de la limite, fork échoue au hasard "
            "et des tests sans rapport échouent : monte la limite (fils ouverts + 3000).\n")


def executer_sans_orphelin(commande, timeout, **options):
    """subprocess.run ne tue que le premier processus au délai : derrière dbus-run-session, qs restait seul, sans bus, sur un cœur
    entier (vu 2 h 23). Ici, tout le groupe part. Capture la sortie en texte, comme capture_output=True, text=True."""
    p = subprocess.Popen(commande, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, start_new_session=True, **options)
    try:
        sortie, erreur = p.communicate(timeout=timeout)
    except subprocess.TimeoutExpired:
        os.killpg(p.pid, signal.SIGKILL)
        sortie, erreur = p.communicate()
        raise subprocess.TimeoutExpired(commande, timeout, output=sortie, stderr=erreur) from None
    return subprocess.CompletedProcess(commande, p.returncode, sortie, erreur)


if not os.environ.get("NC_TEST_ISOLE"):
    sys.stderr.write(avis_limite_de_processus())
    _racine = Path(tempfile.mkdtemp(prefix="nc-tests-"))
    atexit.register(shutil.rmtree, _racine, True)
    os.environ["NC_TEST_VRAI_RUNTIME"] = os.environ.get("XDG_RUNTIME_DIR", "")
    for _cle, _nom in (("XDG_CACHE_HOME", "cache"), ("XDG_CONFIG_HOME", "config"), ("XDG_STATE_HOME", "state"),
                       ("XDG_DATA_HOME", "data"), ("XDG_RUNTIME_DIR", "run")):
        (_racine / _nom).mkdir(mode=0o700)
        os.environ[_cle] = str(_racine / _nom)
    _vrai_qs = shutil.which("qs") or ""                  # cherché avant de poser les faux
    _faux, _journal = _racine / "faux-bin", _racine / "faux-appels"
    _journal.touch()
    _poser_faux(_faux, _journal, _vrai_qs)
    os.environ["NC_TEST_VRAI_PATH"] = os.environ.get("PATH", "")
    os.environ["PATH"] = str(_faux) + os.pathsep + os.environ.get("PATH", "")
    os.environ["NC_TEST_FAUX"] = str(_faux)
    os.environ["NC_TEST_JOURNAL"] = str(_journal)
    os.environ["NC_TEST_VRAI_QS"] = _vrai_qs
    _sys = _racine / "sys"
    for _d, _fichiers in (("class/backlight/intel_backlight", {"brightness": "50", "max_brightness": "100"}),
                          ("class/power_supply/BAT0", {"type": "Battery", "status": "Discharging", "capacity": "80"}),
                          ("class/power_supply/AC", {"type": "Mains", "online": "0"})):
        (_sys / _d).mkdir(parents=True)
        for _f, _v in _fichiers.items():
            (_sys / _d / _f).write_text(_v + "\n")
    os.environ.setdefault("NC_SYSFS", str(_sys))
    # Dossiers d'agents (nc-bac, DEPLACEMENTS) posés par Claude Code, Codex ou omp quand ils lancent les tests : hors du
    # faux HOME d'un test, ils rendent les protections de nc-assistant incalculables (tout fichier « protégé »)
    for _cle in ("NC_LANGUE", "LC_ALL", "LC_MESSAGES", "LANGUAGE", "CLAUDE_CONFIG_DIR", "CODEX_HOME", "PI_CODING_AGENT_DIR",
                 "PI_CONFIG_DIR"):
        os.environ.pop(_cle, None)
    os.environ["LANG"] = "C.UTF-8"
    os.environ["NC_LID_DIR"] = str(_racine / "capot")     # absent : le vrai capot, fermé, changeait la disposition attendue
    # Fedora coupe *.debug dans son qtlogging.ini : console.log, donc le « FINI » des tests hors écran, ne sortait plus
    os.environ["QT_LOGGING_RULES"] = "qml.debug=true;js.debug=true"
    _n = int(os.environ.get("GIT_CONFIG_COUNT", "0") or 0)
    for _k, _v in (("gc.auto", "0"), ("maintenance.auto", "false"), ("fetch.writeCommitGraph", "false")):
        os.environ[f"GIT_CONFIG_KEY_{_n}"], os.environ[f"GIT_CONFIG_VALUE_{_n}"] = _k, _v
        _n += 1
    os.environ["GIT_CONFIG_COUNT"] = str(_n)
    os.environ["NC_TEST_ISOLE"] = str(_racine)
