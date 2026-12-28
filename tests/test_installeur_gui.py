"""Tests de installeur/nc-installeur : logique pure, session contre un FAUX install.sh, fenêtre hors écran si GTK."""
import importlib.machinery
import importlib.util
import os
import pathlib
import shutil
import stat
import subprocess
import sys
import tempfile
import textwrap
import unittest
from unittest import mock

BIN = pathlib.Path(__file__).resolve().parent.parent / "installeur"
_TMP = None  # créé par setUpModule : rien ne change à l'import (la découverte importe tous les modules avant le premier test)


def setUpModule():
    global _TMP
    _TMP = tempfile.mkdtemp(prefix="nc-ig-test-")


def tearDownModule():
    shutil.rmtree(_TMP, ignore_errors=True)


class Isole(unittest.TestCase):
    """HOME, XDG_* et TMPDIR vers le dossier du module, le temps d'un test seulement."""

    def setUp(self):
        p = mock.patch.dict(os.environ, dict({k: _TMP for k in ("HOME", "XDG_CACHE_HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME",
                                                                 "XDG_STATE_HOME", "XDG_RUNTIME_DIR", "TMPDIR")}, NC_LANGUE="fr"))
        p.start()
        self.addCleanup(p.stop)


_l = importlib.machinery.SourceFileLoader("nc_installeur", str(BIN / "nc-installeur"))
M = importlib.util.module_from_spec(importlib.util.spec_from_loader("nc_installeur", _l))
_l.exec_module(M)


def os_release(texte):
    d = tempfile.mkdtemp(dir=_TMP)
    p = os.path.join(d, "os-release")
    pathlib.Path(p).write_text(textwrap.dedent(texte))
    return M.lire_os_release({"NC_OS_RELEASE": p})


class Pur(Isole):
    def test_distributions(self):
        cas = [('NAME="Arch Linux"\nPRETTY_NAME="Arch Linux"\nID=arch\nLOGO=archlinux-logo\n', "#1793d1"),
               ('PRETTY_NAME="Debian GNU/Linux 13 (trixie)"\nID=debian\n', "#d70a53"),
               ('NAME=Fedora\nPRETTY_NAME="Fedora Linux 42"\nID=fedora\n', "#3c6eb4"),
               ('PRETTY_NAME="openSUSE Tumbleweed"\nID="opensuse-tumbleweed"\nID_LIKE="opensuse suse"\n', "#73ba25")]
        for texte, couleur in cas:
            o = os_release(texte)
            self.assertEqual(M.couleur_accent(o), couleur, texte)
            self.assertTrue(M.nom_distribution(o))
        self.assertEqual(M.nom_distribution(os_release('PRETTY_NAME="Arch Linux"\nID=arch\n')), "Arch Linux")

    def test_ansi_color(self):
        self.assertEqual(M.couleur_accent({"ANSI_COLOR": "38;2;23;147;209"}), "#1793d1")
        self.assertEqual(M.couleur_accent({"ANSI_COLOR": "38;5;196"}), "#ff0000")
        self.assertEqual(M.couleur_accent({"ANSI_COLOR": "38;5;33"}), "#0087ff")
        self.assertEqual(M.couleur_accent({"ANSI_COLOR": "0;34", "ID": "debian"}), "#3465a4")
        self.assertEqual(M.couleur_accent({"ANSI_COLOR": "n'importe quoi", "ID_LIKE": "arch"}), "#1793d1")
        self.assertEqual(M.couleur_accent({}), M.DEFAUT_ACCENT)
        self.assertEqual(M.lire_os_release({"NC_OS_RELEASE": "/nulle/part"}) is not None, True)

    def test_json_hostile(self):
        p = M.parse_evenement
        e = p('{"type":"info","texte":"<b>gras</b> \\u202e\\n"}')
        self.assertEqual(e["texte"], "<b>gras</b>")  # gardé tel quel : c'est la fenêtre qui n'interprète pas
        for mauvais in ('{"type":"info","texte":"x', "", "pas du json", "[1]", '{"type":"inconnu"}',
                        '{"type":"question","id":"a","question":"?"}', '{"type":"question","id":true,"question":"?"}',
                        '{"type":"choix","id":1,"question":"?","options":[]}', '{"type":"progres","x":1,"y":0}',
                        '{"type":"fin","code":"0"}', "[" * 100000):
            self.assertIsNone(p(mauvais), mauvais[:30])
        self.assertEqual(p('{"type":"question","id":3,"question":"Go ?","defaut":"n","sensible":true}'),
                         {"type": "question", "id": 3, "question": "Go ?", "defaut": "n", "sensible": True})
        self.assertEqual(p('{"type":"choix","id":4,"question":"?","options":["a","b"],"defaut":9}')["defaut"], 1)

    def test_reponse(self):
        self.assertEqual(M.formater_reponse(2, True), "2 o\n")
        self.assertEqual(M.formater_reponse(2, 3), "2 3\n")
        self.assertEqual(M.formater_reponse(5, "a\nb\x1b[31m\r6 o"), "5 a b 6 o\n".replace("b 6", "b 6"))
        self.assertEqual(M.formater_reponse(5, "x\ny").count("\n"), 1)
        with self.assertRaises(ValueError):
            M.formater_reponse("1; rm", "o")

    def test_ansi_journal(self):
        self.assertEqual(M.retirer_ansi("\x1b[1;32mok\x1b[0m fini"), "ok fini")
        self.assertEqual(M.retirer_ansi("10%\r50%\r100%"), "100%")

    def test_commande(self):
        argv, env = M.construire_commande(["--no-system", "--fr", "a b;rm"], "/s", "/e",
                                          {"NC_INSTALLEUR_SCRIPT": "/x/install.sh", "PATH": "/bin"})
        self.assertEqual(argv, ["/x/install.sh", "--no-system", "--fr", "a b;rm"])
        self.assertEqual((env["NC_UI"], env["NC_UI_SORTIE"], env["NC_UI_ENTREE"]), ("1", "/s", "/e"))
        self.assertTrue(M.chemin_script({}).endswith("install.sh"))
        self.assertEqual(M.analyser_args(["--files-only", "--en", "--autre"], {}), ("files-only", "en", ["--autre"]))
        self.assertEqual(M.options_install("complet", "fr", ["--x"]), ["--fr", "--x"])

    def test_nouveautes_prefere_la_version_publiee_sinon_head(self):
        with tempfile.TemporaryDirectory(dir=_TMP) as d, mock.patch.dict(os.environ, HOME=d):
            depot = pathlib.Path(d, "depot")
            depot.mkdir()
            env = dict(os.environ, GIT_CONFIG_GLOBAL=os.devnull, GIT_CONFIG_NOSYSTEM="1",
                       GIT_AUTHOR_NAME="Test", GIT_AUTHOR_EMAIL="test@example.invalid",
                       GIT_COMMITTER_NAME="Test", GIT_COMMITTER_EMAIL="test@example.invalid",
                       GIT_AUTHOR_DATE="2025-01-03T12:00:00+00:00", GIT_COMMITTER_DATE="2025-01-03T12:00:00+00:00")

            def git(*args):
                return subprocess.check_output(["git", "-C", depot, *args], env=env, text=True).strip()

            git("init", "--quiet", "--object-format=sha1")
            git("commit", "--quiet", "--allow-empty", "-m", "Version publiée")
            publiee = git("rev-parse", "HEAD")
            git("commit", "--quiet", "--allow-empty", "-m", "Commit local")
            version = pathlib.Path(d, ".config/nc/version-amont")
            version.parent.mkdir(parents=True)
            for ref, titre in ((publiee, "Version publiée"), ("0" * 40, "Commit local")):
                with self.subTest(ref=ref):
                    version.write_text(ref + "\n")
                    self.assertEqual(M.nouveautes(depot, 1), [("2025-01-03", titre)])

    def test_fin(self):
        self.assertEqual(M.message_fin(0), (True, "Installation terminée"))
        self.assertIn("annulée", M.message_fin(130)[1])
        self.assertIn("annulée", M.message_fin(10)[1])
        self.assertIn("7", M.message_fin(7)[1])
        self.assertFalse(M.message_fin(0, inattendu=True)[0])


FAUX = r'''#!/bin/sh
printf '%s\n' "$*" > "$NC_FAUX_DIR/args"
env | grep '^NC_UI' | sort > "$NC_FAUX_DIR/env"
e() { printf '%s\n' "$1" > "$NC_UI_SORTIE"; }
a() { read -r l < "$NC_UI_ENTREE"; printf '%s\n' "$l" >> "$NC_FAUX_DIR/reponses"; }
case "$NC_FAUX_MODE" in
 normal)
  e '{"type":"etape","n":1,"titre":"Paquets"}'
  printf 'texte \033[31mrouge\033[0m\n'; echo "erreur" >&2
  e 'bruit pas json'
  e '{"type":"progres","x":1,"y":4}'
  e '{"type":"question","id":1,"question":"On y va ?","defaut":"o","sensible":false}'; a
  e '{"type":"choix","id":2,"question":"Quoi ?","options":["a","b"],"defaut":1}'; a
  e '{"type":"saisie","id":3,"question":"Nom ?","defaut":""}'; a
  e '{"type":"fin","code":0}'; exit 0;;
 lent) trap 'exit 130' INT; e '{"type":"etape","n":1,"titre":"Long"}'; while :; do sleep 0.1; done;;
 commande) trap 'exit 130' INT; e '{"type":"etape","n":1,"titre":"Compilation"}'; sleep 60; exit 0;;
 ctty)
  { [ -t 1 ] && echo "out_tty" >> "$NC_FAUX_DIR/ctty"; [ -t 0 ] && echo "in_tty" >> "$NC_FAUX_DIR/ctty"
    { : < /dev/tty; } 2>/dev/null && echo "ctl_tty" >> "$NC_FAUX_DIR/ctty"; }
  e '{"type":"fin","code":0}'; exit 0;;
 muet)
  e '{"type":"question","id":1,"question":"Q ?","defaut":"o","sensible":false}'; a
  bash -c 'IFS= read -r -t 1 x < /dev/tty; echo "lu:[$x]" > "$NC_FAUX_DIR/tty_lu"'
  e '{"type":"fin","code":0}'; exit 0;;
 sortie)
  printf 'a\rb\rfinal\n'; head -c 200000 /dev/zero | tr '\0' x; echo
  e '{"type":"fin","code":0}'; exit 0;;
 sans_fin) e '{"type":"info","texte":"salut"}'; exit 3;;
esac
'''


class Bout(Isole):
    def lancer(self, mode, repondre=None, options=()):
        d = tempfile.mkdtemp(dir=_TMP)
        script = os.path.join(d, "install.sh")
        pathlib.Path(script).write_text(FAUX)
        os.chmod(script, stat.S_IRWXU)
        env = dict(os.environ, NC_INSTALLEUR_SCRIPT=script, NC_FAUX_DIR=d, NC_FAUX_MODE=mode)
        evs, jour, fin = [], [], []
        s = M.Session(options, lambda e: (evs.append(e), repondre and repondre(s, e)),
                      jour.append, lambda c, i: fin.append((c, i)), env)
        s.demarrer()
        return s, d, evs, jour, fin

    def test_normal(self):
        rep = {"question": True, "choix": 2, "saisie": "Zoé\nx"}
        s, d, evs, jour, fin = self.lancer("normal", lambda s, e: e["type"] in rep and s.repondre(e["id"], rep[e["type"]]),
                                           ["--no-system", "--fr"])
        self.assertTrue(s.termine.wait(15))
        self.assertEqual(fin, [(0, False)])
        self.assertEqual([e["type"] for e in evs], ["etape", "progres", "question", "choix", "saisie", "fin"])
        self.assertEqual(pathlib.Path(d, "reponses").read_text().split("\n")[:3], ["1 o", "2 2", "3 Zoé x"])
        self.assertEqual(pathlib.Path(d, "args").read_text().strip(), "--no-system --fr")
        self.assertIn("NC_UI=1", pathlib.Path(d, "env").read_text())
        self.assertIn("texte rouge", jour)
        self.assertIn("erreur", jour)
        self.assertFalse(os.path.isdir(s._dossier))

    def test_annulation(self):
        s, d, evs, jour, fin = self.lancer("lent")
        for _ in range(100):
            if evs:
                break
            import time
            time.sleep(0.1)
        s.annuler()
        self.assertTrue(s.termine.wait(15))
        self.assertEqual(fin[0][0], 130)
        self.assertIn("annulée", M.message_fin(*fin[0][:1])[1])

    def test_annulation_pendant_une_commande_longue(self):
        # SIGINT au seul bash attendrait la fin de « sleep 60 » ; au groupe, la commande s'arrête tout de suite
        import time
        s, d, evs, jour, fin = self.lancer("commande")
        for _ in range(100):
            if evs:
                break
            time.sleep(0.1)
        time.sleep(0.2)
        s.annuler()
        self.assertTrue(s.termine.wait(5), "Annuler attend la fin de la commande en cours")
        self.assertEqual(fin[0][0], 130)

    def test_fin_inattendue(self):
        s, d, evs, jour, fin = self.lancer("sans_fin")
        self.assertTrue(s.termine.wait(15))
        self.assertEqual(fin, [(3, True)])
        self.assertEqual(evs[0]["texte"], "salut")

    def test_terminal_de_controle(self):
        s, d, evs, jour, fin = self.lancer("ctty")
        self.assertTrue(s.termine.wait(15))
        # stdout et /dev/tty sont le pty ; stdin est /dev/null
        self.assertEqual(pathlib.Path(d, "ctty").read_text().split(), ["out_tty", "ctl_tty"])

    @unittest.skipUnless(os.access("/usr/bin/python3", os.X_OK), "pas de Python système")
    def test_session_maj_relance_le_meme_python_meme_si_le_path_en_contient_un_autre(self):
        d = pathlib.Path(tempfile.mkdtemp(dir=_TMP))
        faux_python = d / "python3"
        faux_python.write_text("#!/bin/sh\nexit 77\n")
        faux_python.chmod(0o700)
        faux_maj = d / "nc-maj"
        faux_maj.write_text(FAUX)
        faux_maj.chmod(0o700)
        env = dict(os.environ, PATH=f"{d}:{os.environ['PATH']}", NC_MAJ_SCRIPT=str(faux_maj),
                   NC_FAUX_DIR=str(d), NC_FAUX_MODE="ctty")
        code = """
import runpy, sys
session = runpy.run_path(sys.argv[1])["Session"]
fin = []
s = session(["--fr"], lambda e: None, lambda l: None, lambda c, i: fin.append((c, i)), maj=True)
s.demarrer()
assert s.termine.wait(10) and fin == [(0, False)], fin
"""
        r = subprocess.run(["/usr/bin/python3", "-I", "-c", code, str(BIN / "nc-installeur")], env=env,
                           text=True, capture_output=True, timeout=15)
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual((d / "args").read_text().strip(), "--terminal --fr")
        self.assertEqual((d / "ctty").read_text().split(), ["out_tty", "ctl_tty"])

    def test_rien_ecrit_sur_le_maitre(self):
        vrai, appels = os.write, []
        with mock.patch("os.write", lambda fd, b: (appels.append(fd), vrai(fd, b))[1]):
            s, d, evs, jour, fin = self.lancer("muet", lambda s, e: e["type"] == "question" and s.repondre(e["id"], True))
            maitre = s._maitre
            self.assertTrue(s.termine.wait(15))
        self.assertTrue(appels)  # la réponse passe bien par la FIFO
        self.assertNotIn(maitre, appels)
        self.assertEqual(pathlib.Path(d, "tty_lu").read_text().strip(), "lu:[]")

    def test_sortie_nettoyee_et_bornee(self):
        s, d, evs, jour, fin = self.lancer("sortie")
        self.assertTrue(s.termine.wait(15))
        self.assertIn("final", jour)
        self.assertTrue(all(len(l) <= M.LIGNE_MAX and "\r" not in l for l in jour))
        self.assertTrue(any(l.startswith("xxxx") for l in jour))


def _gtk_ok():
    try:
        import gi
        gi.require_version("Gtk", "4.0")
        gi.require_version("Adw", "1")
        from gi.repository import Adw, Gtk  # noqa: F401
        return bool(os.environ.get("WAYLAND_DISPLAY") or os.environ.get("DISPLAY"))
    except Exception:
        return False


@unittest.skipUnless(_gtk_ok(), "GTK 4, libadwaita ou écran absents")
class Fenetre(Isole):
    def test_construction(self):
        M.charger_gtk()
        if not M.Gtk.init_check():
            self.skipTest("pas d'écran")
        M.Adw.init()
        app = M.Adw.Application(application_id="org.noctalia.config.installeur.test")
        app.register(None)
        ui = M.Interface(app, ["--files-only", "--en"], {"NC_OS_RELEASE": "/nulle/part", "LANG": "fr_FR.UTF-8"})
        self.assertEqual((ui.mode, ui.langue), ("files-only", "en"))
        self.assertEqual(ui.win.get_title(), "Installation")     # « Update » seulement avec --maj
        ui._evenement({"type": "etape", "n": 1, "titre": "<b>x</b>"})
        ui._evenement({"type": "progres", "x": 1, "y": 2})
        self.assertEqual(len(ui.lignes_etapes), 1)
        ui._terminer(130, False)
        self.assertEqual(ui.fin_page.get_title(), M.T["en"]["annulee"])

    def interface_maj(self, *args):
        M.charger_gtk()
        if not M.Gtk.init_check():
            self.skipTest("pas d'écran")
        M.Adw.init()
        from gi.repository import Gio
        app = M.Adw.Application(application_id=f"org.noctalia.config.installeur.{self._testMethodName}",
                                flags=Gio.ApplicationFlags.NON_UNIQUE)
        app.register(None)
        with mock.patch.object(M, "lister_choix", return_value=[]), mock.patch.object(M, "nouveautes", return_value=[]):
            ui = M.Interface(app, ["--maj", "--fr", *args], {"NC_OS_RELEASE": "/nulle/part"})
            if not ui.apercu:
                self.assertTrue(ui._choix_prets.wait(5))
        self.addCleanup(ui.win.close)
        return ui

    def test_le_conflit_reste_visible_apres_arret(self):
        ui = self.interface_maj()
        ui._evenement({"type": "plan", "texte": "Conflit : .config/hypr/nc/ecrans.lua"})
        ui._terminer(1, False)
        self.assertEqual(ui.pile.get_visible_child_name(), "install")
        self.assertEqual(ui.liste.get_row_at_index(0).get_title(), "Conflit : .config/hypr/nc/ecrans.lua")
        self.assertEqual(ui.btn_annuler.get_label(), "Fermer")

    def test_fichiers_laisses_de_cote_lisibles_a_la_fin(self):
        ui = self.interface_maj()
        ui._evenement({"type": "plan", "texte": "Garder ta version, impossible à fusionner : ~/.config/a&b"})
        ui._evenement({"type": "plan", "texte": "Nouvelle version : ~/x ; puis supprime cette copie."})
        ui._terminer(0, False)
        self.assertEqual(ui.pile.get_visible_child_name(), "fin")
        self.assertEqual(ui.fin_page.get_description(), "Garder ta version, impossible à fusionner : ~/.config/a&amp;b\n"
                         "Nouvelle version : ~/x ; puis supprime cette copie.")

    def test_apercu_reste_visible_apres_succes(self):
        ui = self.interface_maj("--apercu")
        ui._terminer(0, False)
        self.assertEqual(ui.pile.get_visible_child_name(), "install")
        self.assertEqual(ui.etat.get_label(), M.T["fr"]["maj_apercu_fin"])


if __name__ == "__main__":
    unittest.main()
