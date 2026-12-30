"""Section « Composants » de nc-reglages : état de chaque composant optionnel, boutons à argv fixe, plugins nc-* manquants.
Tout est isolé (faux HOME, faux outils, faux noctalia) ; rien ne touche au vrai ~ ni à la vraie config."""
import contextlib
import io
import os
import re
import runpy
import shutil
import subprocess
import tempfile
import unittest
import warnings
from pathlib import Path
from unittest.mock import patch

REPO = Path(__file__).resolve().parents[1]
NC_REGLAGES = REPO / "home/.local/bin/nc-reglages"
PLUG = ".local/share/noctalia/plugins"


class Base(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        h = self.home = Path(self.tmp.name)
        (h / ".config/noctalia").mkdir(parents=True)
        (h / "tmp").mkdir()
        (h / "bin").mkdir()
        self.env = dict(HOME=str(h), XDG_CONFIG_HOME=str(h / ".config"), XDG_DATA_HOME=str(h / ".local/share"),
                        XDG_STATE_HOME=str(h / ".local/state"), XDG_CACHE_HOME=str(h / ".cache"), TMPDIR=str(h / "tmp"),
                        NC_LANGUE="fr", PATH=str(h / "bin"))
        with patch.dict(os.environ, self.env), warnings.catch_warnings():
            warnings.simplefilter("ignore", ResourceWarning)
            self.nc = runpy.run_path(str(NC_REGLAGES))
        faux = type("S", (), {k: getattr(subprocess, k) for k in dir(subprocess) if not k.startswith("__")})
        faux.run = staticmethod(lambda *a, **k: subprocess.CompletedProcess(a, 0, "", ""))
        self.nc["appliquer_noctalia"].__globals__["subprocess"] = faux
        # un faux dépôt avec trois plugins
        self.depot = h / "depot"
        for n in ("nc-aaa", "nc-bbb", "nc-garmin"):
            (self.depot / "home" / PLUG / n).mkdir(parents=True)
            (self.depot / "home" / PLUG / n / "plugin.toml").write_text('id = "x"\n')
        (h / ".config/nc").mkdir(parents=True)
        (h / ".config/nc/depot").write_text(str(self.depot) + "\n")

    def appel(self, nom, *a):
        with patch.dict(os.environ, self.env):
            return self.nc[nom](*a)

    def outil(self, nom):
        f = self.home / "bin" / nom
        f.write_text("#!/bin/sh\n")
        f.chmod(0o755)

    def conf(self, enabled):
        (self.home / ".config/noctalia/config.toml").write_text(
            "[plugins]\nenabled = [%s]\n" % ", ".join('"%s"' % e for e in enabled))


class Detection(Base):
    def manquants(self, depot, installes, actifs):
        return self.nc["plugins_manquants"](depot, installes, actifs)

    def test_present_et_active(self):
        self.assertEqual(self.manquants(["nc-aaa"], {"nc-aaa"}, ["nc/aaa"]), [])

    def test_present_pas_active(self):
        self.assertEqual(self.manquants(["nc-aaa"], {"nc-aaa"}, []), ["nc-aaa"])

    def test_dossier_absent(self):
        self.assertEqual(self.manquants(["nc-aaa"], set(), ["nc/aaa"]), ["nc-aaa"])

    def test_optionnels_ignores(self):
        self.assertEqual(self.manquants(["nc-garmin", "nc-ile"], set(), []), [])

    def test_noms_hostiles_dans_la_config(self):
        for h in ("../x", "nc-a/b", "", "nc/../x"):
            self.assertEqual(self.manquants(["nc-aaa"], {"nc-aaa"}, [h, "nc/aaa"]), [], h)

    def test_depot_ignore_les_noms_hostiles(self):
        (self.depot / "home" / PLUG / "nc-A b").mkdir()
        (self.depot / "home" / PLUG / "autre").mkdir()
        self.assertEqual(sorted(self.appel("plugins_depot")), ["nc-aaa", "nc-bbb", "nc-garmin"])


class Etats(Base):
    def etats(self, vals=None):
        return {c[0]: c for c in self.appel("composants", vals or {})}

    def test_garmin(self):
        self.assertEqual(self.etats()["garmin"][3], "absent")
        py = self.home / ".local/share/nc/garmin-venv/bin/python"
        py.parent.mkdir(parents=True)
        py.write_text("")
        py.chmod(0o755)
        e = self.etats()["garmin"]
        self.assertEqual((e[3], e[5]), ("desactive", ["nc-reglages", "set", "GARMIN_ACTIF", "oui"]))
        self.assertEqual(self.etats({"GARMIN_ACTIF": "oui"})["garmin"][3], "installe")

    def test_garmin_installer_est_laction_existante(self):
        e = self.etats()["garmin"]
        self.assertEqual(e[5], self.appel("garmin_installer_argv"))
        self.assertIn("nc-garmin installer --texte", " ".join(e[5]))

    def test_vpn_et_outils(self):
        self.assertEqual(self.etats()["vpn-nord"][5], ["nc-vpn", "installer-client", "nord"])
        self.outil("mullvad")
        e = self.etats()
        self.assertEqual((e["vpn-mullvad"][3], e["vpn-mullvad"][5]), ("installe", None))
        self.assertEqual(e["vpn-proton"][5], ["nc-vpn", "installer-client", "proton"])

    def test_claude_firefox_jarvis(self):
        e = self.etats()
        self.assertEqual(e["claude"][5], ["nc-claude", "installer"])
        self.assertEqual(e["firefox"][5], ["nc-reglages", "set", "FIREFOX_STYLE", "oui"])
        self.assertEqual(e["jarvis"][5], ["nc-reglages", "set", "NOEUD_JARVIS", "oui"])
        # Firefox : l'état du profil, pas celui du réglage (audit : installation refusée, mais « Installé » affiché)
        e = self.etats({"FIREFOX_STYLE": "oui", "NOEUD_JARVIS": "oui"})
        self.assertEqual((e["firefox"][3], e["jarvis"][3]), ("absent", "installe"))
        profil = self.home / "profil"
        (profil / "chrome").mkdir(parents=True)
        for f in ("user.js", "chrome/userChrome.css", "chrome/userContent.css"):
            (profil / f).write_text("/* posé par nc-firefox */\n")
        self.env["NC_FIREFOX_PROFIL"] = str(profil)
        (self.home / ".local/bin").mkdir(parents=True)
        shutil.copy2(NC_REGLAGES.with_name("nc-firefox"), self.home / ".local/bin/nc-firefox")
        self.assertEqual(self.etats()["firefox"][3:], ("installe", None, None))

    def test_firefox_refus_remonte(self):
        """Audit : l'extension refusée par Firefox (code 4) ou un profil absent passaient pour appliqués."""
        g = self.nc["appliquer"].__globals__
        for vals, reponses, attendu, dit in (
                ({"FIREFOX_STYLE": "oui", "FIREFOX_COULEURS": "oui"}, {"extension": (4, "refus")}, ["firefox"], "non signées"),
                ({"FIREFOX_STYLE": "oui"}, {"installer": (1, "")}, ["firefox"], "aucun profil"),
                ({"FIREFOX_STYLE": "non"}, {"desinstaller": (1, "")}, [], ""),
                ({"FIREFOX_STYLE": "non"}, {"desinstaller": (1, "PermissionError: x")}, ["firefox"], "PermissionError"),
                ({"FIREFOX_STYLE": "oui", "FIREFOX_COULEURS": "oui"}, {}, [], "")):
            g["subprocess"].run = staticmethod(lambda cmd, **k: subprocess.CompletedProcess(
                cmd, *(lambda c, e: (c, "", e))(*reponses.get(cmd[1], (0, "")))))
            err = io.StringIO()
            with contextlib.redirect_stderr(err):
                self.assertEqual(self.appel("appliquer", ["firefox"], vals), attendu, vals)
            self.assertIn(dit, err.getvalue())

    def test_assistant(self):
        self.assertEqual(self.etats()["assistant"][3], "absent")
        (self.home / ".config/nc/assistant.conf").write_text("x\n")
        self.assertEqual(self.etats()["assistant"][3], "installe")

    def test_chaque_argv_est_fixe_et_sans_texte_libre(self):
        for c in self.appel("composants", {}):
            if c[5]:
                self.assertTrue(all(isinstance(x, str) for x in c[5]))
                self.assertNotIn("shell", " ".join(c[5]))


class Plugins(Base):
    def lignes(self):
        self.conf(["nc/aaa"])
        (self.home / PLUG / "nc-aaa").mkdir(parents=True)
        return {x["cle"]: x for x in self.appel("catalogue_composants", {})}

    def test_bouton_plugin_argv_fixe(self):
        l = self.lignes()
        self.assertNotIn("plugin:nc-aaa", l)
        self.assertEqual(l["plugin:nc-bbb"]["commande"], ["nc-reglages", "activer-plugin", "nc-bbb"])
        self.assertNotIn("plugin:nc-garmin", l)

    def test_nom_inconnu_refuse(self):
        for h in ("nc-zzz", "nc-aa", "nc-aaa/../x", "../nc-aaa", "nc-aaa ", ""):
            with self.assertRaises(ValueError, msg=h):
                self.appel("activer_plugin", {}, h)
        self.assertFalse((self.home / PLUG).exists())

    def faux_noctalia(self):
        """Remplace subprocess.run : note chaque argv et fait comme Noctalia (écrit settings.toml)."""
        appels = []
        etat = self.home / ".local/state/noctalia/settings.toml"

        def run(argv, *a, **k):
            appels.append(list(argv))
            if argv[:4] == ["noctalia", "msg", "plugins", "enable"]:
                etat.parent.mkdir(parents=True, exist_ok=True)
                deja = re.findall(r'"([^"]+)"', etat.read_text()) if etat.exists() else []
                etat.write_text("[plugins]\nenabled = [%s]\n" % ", ".join('"%s"' % x for x in deja + [argv[4]]))
            return subprocess.CompletedProcess(argv, 0, *(("", "") if k.get("text") else (b"", b"")))
        self.nc["appliquer_noctalia"].__globals__["subprocess"].run = staticmethod(run)
        return appels

    def zy(self):
        f = self.home / ".config/noctalia/zy-reglages.toml"
        return f.read_text() if f.exists() else ""

    def test_activation_par_ipc_argv_fixe_sans_toucher_aux_fichiers(self):
        self.conf(["nc/aaa", "nc/launcher"])
        avant = (self.home / ".config/noctalia/config.toml").read_text()
        appels = self.faux_noctalia()
        self.appel("activer_plugin", {}, "nc-bbb")
        self.assertTrue((self.home / PLUG / "nc-bbb/plugin.toml").is_file())
        self.assertEqual(appels, [["noctalia", "msg", "plugins", "enable", "nc/bbb"]])
        self.appel("appliquer_noctalia", self.appel("lire"))
        self.assertNotIn("[plugins]", self.zy())
        self.assertEqual((self.home / ".config/noctalia/config.toml").read_text(), avant)

    def test_activation_refusee_par_noctalia_leve_une_erreur(self):
        self.nc["appliquer_noctalia"].__globals__["subprocess"].run = staticmethod(
            lambda a, *k, **kw: subprocess.CompletedProcess(a, 1, b"", b"non"))
        with self.assertRaises(OSError):
            self.appel("activer_plugin", {}, "nc-bbb")

    def test_scenario_c1_puis_autre_plugin_dans_config_puis_reappliquer(self):
        self.conf(["nc/aaa"])
        self.faux_noctalia()
        self.appel("activer_plugin", {}, "nc-bbb")
        self.conf(["nc/aaa", "autre/plugin"])  # l'utilisateur édite config.toml
        self.appel("appliquer_noctalia", self.appel("lire"))
        self.assertNotIn("[plugins]", self.zy())
        etat = (self.home / ".local/state/noctalia/settings.toml").read_text()
        self.assertIn("nc/bbb", etat)
        self.assertIn("autre/plugin", (self.home / ".config/noctalia/config.toml").read_text())
        # le bouton d'activation de nc-bbb a disparu : l'état de Noctalia compte
        (self.home / PLUG / "nc-aaa").mkdir(parents=True, exist_ok=True)
        l = {x["cle"] for x in self.appel("catalogue_composants", {})}
        self.assertNotIn("plugin:nc-bbb", l)

    def test_nouveautes_ferme_le_fichier_depot(self):
        with warnings.catch_warnings():
            warnings.simplefilter("error", ResourceWarning)
            for nom in ("nouveautes", "maj_disponible"):
                self.appel(nom)
        src = NC_REGLAGES.read_text(encoding="utf-8")
        self.assertIsNone(re.search(r"open\([^\n]*(depot|maj-annoncee)[^\n]*\)\.read\(", src))

    def test_catalogue_complet_a_la_section(self):
        self.conf([])
        cat = self.appel("catalogue", {})
        self.assertTrue(any(x["section"] == "Composants" for x in cat))
        self.assertFalse(any(x["cle"] == "PLUGINS_NC" for x in cat))
        self.assertNotIn("PLUGINS_NC", self.nc["PAR_CLE"])


class Nouveautes(Base):
    def setUp(self):
        super().setUp()
        self.nc["nouveautes"].__globals__["subprocess"] = subprocess
        self.env.update(PATH=os.environ["PATH"], GIT_CONFIG_GLOBAL=os.devnull, GIT_CONFIG_NOSYSTEM="1",
                        GIT_AUTHOR_NAME="Test", GIT_AUTHOR_EMAIL="test@example.invalid",
                        GIT_COMMITTER_NAME="Test", GIT_COMMITTER_EMAIL="test@example.invalid")
        self.git("init", "--quiet", "--object-format=sha1")
        self.git("commit", "--quiet", "--allow-empty", "-m", "Version publiée")
        self.publiee = self.git("rev-parse", "HEAD")
        self.git("commit", "--quiet", "--allow-empty", "-m", "Commit local")
        self.head = self.git("rev-parse", "HEAD")
        self.config = self.home / ".config/nc"
        self.version = self.config / "version-amont"
        cache = self.home / ".cache/nc"
        cache.mkdir(parents=True)
        (cache / "maj-annoncee").write_text(self.head + "\n")

    def git(self, *args):
        return subprocess.check_output(["git", "-C", self.depot, *args], text=True,
                                       env={**os.environ, **self.env}).strip()

    def test_nouveautes_prefere_la_version_publiee_sinon_head(self):
        for version, titre in ((self.publiee, "Version publiée"), ("0" * 40, "Commit local")):
            with self.subTest(version=version):
                self.version.write_text(version + "\n")
                self.assertEqual([x["titre"] for x in self.appel("nouveautes", 1)], [titre])

    def test_maj_compare_a_head_si_la_version_publiee_est_introuvable(self):
        (self.config / "installation-en-cours").touch()
        (self.config / "version-installee").write_text(self.publiee + "\n")
        self.version.write_text("0" * 40 + "\n")
        self.assertFalse(self.appel("maj_disponible"))
        self.version.write_text(self.publiee + "\n")
        self.assertTrue(self.appel("maj_disponible"))

    def test_maj_ancienne_installation_garde_la_version_installee_si_valide(self):
        (self.config / "installation-en-cours").touch()
        installee = self.config / "version-installee"
        installee.write_text(self.publiee + "\n")
        self.assertTrue(self.appel("maj_disponible"))
        installee.write_text("0" * 40 + "\n")
        self.assertFalse(self.appel("maj_disponible"))


if __name__ == "__main__":
    unittest.main()
