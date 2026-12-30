"""Fond du jour / fond de la nuit (nc-fond-jour-nuit, réglage FONDS_JOUR_NUIT, FondJourNuit.qml).

- Le script est chargé dans un HOME, des XDG_* et un TMPDIR jetables ; « noctalia », « systemd-run » et « systemctl » sont de faux
  outils qui notent leurs arguments (jamais les vrais). L'heure est donnée au script : aucun minuteur réel, aucune attente.
- Thème du jour, thème de la nuit (THEMES_JOUR_NUIT, même script, même minuteur) : faux « nc-reglages » qui note et écrit STYLE,
  puis le vrai dans un HOME jetable ; FondJourNuit.qml est chargé hors écran par le vrai qs (qs -p, jamais la vraie île).
- Vérifié : période et prochaine échéance, fond choisi dans le bon sous-dossier, rien écran éteint ou verrouillé, un seul
  minuteur (l'ancien est retiré), pas de nouveau changement dans la même période, rattrapage, arrêt ; le réglage passe devant la
  rotation de Noctalia ; la source QML n'a ni minuteur ni sondage."""
import contextlib
import datetime
import io
import json
import os
from pathlib import Path
import re
import runpy
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
import warnings

from tests import _ile_hors_ecran as H
from tests.test_transition_par_theme import BaseTransition

REPO = Path(__file__).resolve().parents[1]
SCRIPT = REPO / "home/.local/bin/nc-fond-jour-nuit"
QML = REPO / "home/.config/quickshell/nc-ile/FondJourNuit.qml"
D = datetime.datetime


class Base(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory(prefix="nc-fjn-")
        self.addCleanup(self._tmp.cleanup)
        self.r = Path(self._tmp.name)
        for s in ("home", "run", "bin", "tmp"):
            (self.r / s).mkdir()
        self.home = self.r / "home"
        self.journal = self.r / "journal"
        for nom in ("noctalia", "systemd-run", "systemctl"):
            f = self.r / "bin" / nom
            f.write_text('#!/bin/sh\necho "%s $*" >> "%s"\n' % (nom, self.journal))
            f.chmod(0o755)
        for sous, noms in (("jour", ("a.jpg", "b.png")), ("nuit", ("n.webp",))):
            (self.home / "Pictures/Wallpapers" / sous).mkdir(parents=True)
            for n in noms:
                (self.home / "Pictures/Wallpapers" / sous / n).write_bytes(b"x")
        self.reglages(FONDS_JOUR_NUIT="oui")
        self.env = {"HOME": str(self.home), "XDG_CONFIG_HOME": str(self.home / ".config"), "XDG_DATA_HOME": str(self.home / ".local/share"),
                    "XDG_STATE_HOME": str(self.home / ".local/state"), "XDG_CACHE_HOME": str(self.home / ".cache"),
                    "XDG_RUNTIME_DIR": str(self.r / "run"), "TMPDIR": str(self.r / "tmp"), "PATH": str(self.r / "bin") + ":/usr/bin:/bin"}

    def reglages(self, **v):
        d = self.home / ".config/nc"
        d.mkdir(parents=True, exist_ok=True)
        (d / "reglages.conf").write_text("".join('%s="%s"\n' % kv for kv in v.items()))

    def lancer(self, quand, *args):
        with patch.dict(os.environ, self.env), warnings.catch_warnings(), patch("sys.argv", [str(SCRIPT)]):
            warnings.simplefilter("ignore", ResourceWarning)
            mod = runpy.run_path(str(SCRIPT))
            return mod["main"](list(args), quand)

    def appels(self):
        return self.journal.read_text().splitlines() if self.journal.exists() else []


class LigneDeCommande(Base):
    """Argument inconnu ou --help : usage, rien n'est fait (ni noctalia, ni systemd-run, ni systemctl) ; creer-dossiers."""

    def cli(self, *args):
        import subprocess
        import sys
        (self.r / "bin/xdg-open").write_text('#!/bin/sh\necho "xdg-open $*" >> "%s"\n' % self.journal)
        (self.r / "bin/xdg-open").chmod(0o755)
        return subprocess.run([sys.executable, str(SCRIPT), *args], env=self.env, capture_output=True, text=True, timeout=30,
                              stdin=subprocess.DEVNULL)

    def test_aide_code_0_et_rien_n_est_fait(self):
        for a in ("-h", "--help", "aide"):
            r = self.cli(a)
            self.assertEqual(r.returncode, 0, a)
            self.assertIn("nc-fond-jour-nuit", r.stdout)
        self.assertEqual(self.appels(), [])
        self.assertFalse((self.home / ".local/state/nc").exists())

    def test_argument_inconnu_usage_sur_stderr_code_2_rien_n_est_fait(self):
        for args in (("--aid",), ("forcer",), ("-x",), ("jour",), ("arreter", "x"), ("force", "x"), ("--help-moi",)):
            r = self.cli(*args)
            self.assertEqual(r.returncode, 2, args)
            self.assertIn("nc-fond-jour-nuit", r.stderr)
            self.assertEqual(r.stdout, "")
        self.assertEqual(self.appels(), [], "ni noctalia, ni systemd-run, ni systemctl")
        self.assertFalse((self.home / ".local/state/nc").exists(), "aucune marque écrite")

    def test_creer_dossiers_mkdir_et_xdg_open_seulement(self):
        import shutil
        shutil.rmtree(self.home / "Pictures/Wallpapers")
        (self.home / "Pictures/Wallpapers").mkdir()
        r = self.cli("creer-dossiers")
        self.assertEqual(r.returncode, 0, r.stderr)
        base = self.home / "Pictures/Wallpapers"
        self.assertTrue((base / "jour").is_dir() and (base / "nuit").is_dir())
        import time
        for _ in range(50):
            if self.appels():
                break
            time.sleep(0.1)
        self.assertEqual(self.appels(), ["xdg-open " + str(base)])
        r = self.cli("creer-dossiers")                      # déjà là : sans erreur
        self.assertEqual(r.returncode, 0, r.stderr)

    def test_creer_dossiers_dossier_regle_avec_tilde_et_refus(self):
        self.reglages(FONDS_JOUR_NUIT="oui", FONDS_DOSSIER="~/Fonds")
        r = self.cli("creer-dossiers")                      # n'existe pas : refusé, rien créé
        self.assertEqual(r.returncode, 1)
        self.assertFalse((self.home / "Fonds").exists())
        (self.home / "Fonds").mkdir()
        self.assertEqual(self.cli("creer-dossiers").returncode, 0)
        self.assertTrue((self.home / "Fonds/jour").is_dir() and (self.home / "Fonds/nuit").is_dir())
        (self.home / "fichier").write_text("x")
        self.reglages(FONDS_JOUR_NUIT="oui", FONDS_DOSSIER="~/fichier")        # pas un dossier
        self.assertEqual(self.cli("creer-dossiers").returncode, 1)
        self.reglages(FONDS_JOUR_NUIT="oui", FONDS_DOSSIER="relatif/chemin")    # ni absolu ni ~
        self.assertEqual(self.cli("creer-dossiers").returncode, 1)
        self.assertFalse((self.home / "fichier/jour").exists())
        self.assertFalse(any(x.startswith(("noctalia", "systemd-run", "systemctl")) for x in self.appels()))


class BoutonReglages(unittest.TestCase):
    def test_ligne_creer_les_dossiers_apres_fonds_dossier_dans_le_catalogue(self):
        import json
        import subprocess
        import sys
        with tempfile.TemporaryDirectory(prefix="nc-fjn-") as h:
            env = dict(os.environ, HOME=h, XDG_CONFIG_HOME=h + "/.config", XDG_STATE_HOME=h + "/.state", XDG_CACHE_HOME=h + "/.cache", NC_LANGUE="fr")
            r = subprocess.run([sys.executable, str(REPO / "home/.local/bin/nc-reglages"), "catalogue"], capture_output=True, text=True,
                               timeout=60, env=env, stdin=subprocess.DEVNULL)
        self.assertEqual(r.returncode, 0, r.stderr)
        cat = json.loads(r.stdout)
        cles = [x["cle"] for x in cat]
        i = cles.index("FONDS_DOSSIER")
        self.assertEqual(cles[i + 1], "action:fonds-jour-nuit-dossiers")
        ligne = cat[i + 1]
        self.assertEqual((ligne["genre"], ligne["commande"], ligne["section"]), ("action", ["nc-fond-jour-nuit", "creer-dossiers"], "Fonds d'écran"))
        self.assertIn("Créer les dossiers jour et nuit", ligne["nom"])
        self.assertTrue(ligne.get("relire"))


class Periode(Base):
    def periode(self):
        self.enterContext(patch.dict(os.environ, self.env))         # jamais le vrai ~/.config
        return runpy.run_path(str(SCRIPT))["periode"]

    def test_heures_reglables_nc_reglages(self):
        """FONDS_JOUR_DE et FONDS_NUIT_DE (nc-reglages → Fonds d'écran) décalent la bascule ; absurdes : 7 h et 19 h."""
        self.reglages(FONDS_JOUR_NUIT="oui", FONDS_JOUR_DE="9", FONDS_NUIT_DE="22")
        p = self.periode()
        self.assertEqual(p(D(2026, 10, 28, 8, 0)), ("nuit", D(2026, 10, 28, 9, 0)))
        self.assertEqual(p(D(2026, 10, 28, 12, 0)), ("jour", D(2026, 10, 28, 22, 0)))
        self.assertEqual(p(D(2026, 10, 28, 22, 0)), ("nuit", D(2026, 10, 29, 9, 0)))
        self.reglages(FONDS_JOUR_NUIT="oui", FONDS_JOUR_DE="20", FONDS_NUIT_DE="6")      # le jour après la nuit : par défaut
        self.assertEqual(self.periode()(D(2026, 10, 28, 12, 0)), ("jour", D(2026, 10, 28, 19, 0)))
        self.reglages(FONDS_JOUR_NUIT="oui", FONDS_JOUR_DE="abc")
        self.assertEqual(self.periode()(D(2026, 10, 28, 12, 0)), ("jour", D(2026, 10, 28, 19, 0)))

    def test_periodes_et_echeances(self):
        p = self.periode()
        self.assertEqual(p(D(2026, 10, 28, 3, 0)), ("nuit", D(2026, 10, 28, 7, 0)))
        self.assertEqual(p(D(2026, 10, 28, 6, 59)), ("nuit", D(2026, 10, 28, 7, 0)))
        self.assertEqual(p(D(2026, 10, 28, 7, 0)), ("jour", D(2026, 10, 28, 19, 0)))
        self.assertEqual(p(D(2026, 10, 28, 18, 59)), ("jour", D(2026, 10, 28, 19, 0)))
        self.assertEqual(p(D(2026, 10, 28, 19, 0)), ("nuit", D(2026, 10, 29, 7, 0)))
        self.assertEqual(p(D(2026, 12, 31, 22, 0)), ("nuit", D(2027, 1, 1, 7, 0)))


class Bascule(Base):
    def test_jour_applique_le_fond_du_jour_et_pose_un_minuteur(self):
        self.lancer(D(2026, 10, 28, 10, 0))
        a = self.appels()
        self.assertEqual(len([x for x in a if x.startswith("noctalia ")]), 1, a)
        self.assertRegex(a[0], r"^noctalia msg wallpaper-set .*/Wallpapers/jour/[ab]\.(jpg|png)$")
        m = [x for x in a if x.startswith("systemd-run")]
        self.assertEqual(len(m), 1, a)
        self.assertIn("--on-calendar=2026-10-28 19:00:00", m[0])
        self.assertIn("--user", m[0])

    def test_nuit_applique_le_fond_de_la_nuit_jusqu_au_lendemain(self):
        self.lancer(D(2026, 10, 28, 21, 30))
        a = self.appels()
        self.assertRegex(a[0], r"wallpaper-set .*/Wallpapers/nuit/n\.webp$")
        self.assertIn("--on-calendar=2026-10-29 07:00:00", [x for x in a if x.startswith("systemd-run")][0])

    def test_petit_matin_meme_nuit_une_seule_application(self):
        self.lancer(D(2026, 10, 28, 22, 0))
        self.lancer(D(2026, 10, 29, 3, 0))              # même nuit : pas de nouveau changement
        a = self.appels()
        self.assertEqual(len([x for x in a if x.startswith("noctalia ")]), 1, a)
        # mais l'échéance est reposée, et l'ancienne minuterie retirée si elle diffère
        self.assertEqual(len([x for x in a if x.startswith("systemd-run")]), 2, a)

    def test_bascule_suivante_change_le_fond_et_retire_l_ancien_minuteur(self):
        self.lancer(D(2026, 10, 28, 10, 0))
        self.lancer(D(2026, 10, 28, 19, 0))              # le minuteur a sonné
        a = self.appels()
        self.assertEqual(len([x for x in a if x.startswith("noctalia ")]), 2, a)
        self.assertIn("systemctl --user stop nc-fond-jn-202610281900.timer", a)
        self.assertRegex(a[-2], r"--on-calendar=2026-10-29 07:00:00")      # la nouvelle d'abord, l'ancienne retirée ensuite

    def test_un_fond_par_jour_a_tour_de_role(self):
        self.lancer(D(2026, 10, 28, 10, 0))
        self.lancer(D(2026, 10, 29, 10, 0))
        f = [x.split()[-1] for x in self.appels() if x.startswith("noctalia ")]
        self.assertEqual(len(f), 2)
        self.assertNotEqual(f[0], f[1])

    def test_rattrapage_apres_une_veille(self):
        self.lancer(D(2026, 10, 28, 10, 0))
        self.lancer(D(2026, 10, 28, 20, 15))             # réveil bien après 19 h
        a = [x for x in self.appels() if x.startswith("noctalia ")]
        self.assertEqual(len(a), 2)
        self.assertIn("/nuit/", a[1])

    def test_ecran_eteint_ou_verrouille_rien(self):
        (self.r / "run/nc-ecran-eteint").write_text("")
        self.lancer(D(2026, 10, 28, 10, 0))
        self.assertEqual(self.appels(), [])
        (self.r / "run/nc-ecran-eteint").unlink()
        (self.r / "run/nc-verrouille").write_text("")
        self.lancer(D(2026, 10, 28, 10, 0))
        self.assertEqual(self.appels(), [])
        (self.r / "run/nc-verrouille").unlink()
        self.lancer(D(2026, 10, 28, 10, 0))              # au réveil : rattrapé
        self.assertTrue(any(x.startswith("noctalia ") for x in self.appels()))

    def test_reglage_coupe_rien(self):
        self.reglages(FONDS_JOUR_NUIT="non")
        self.lancer(D(2026, 10, 28, 10, 0))
        self.assertEqual(self.appels(), [])

    def test_sous_dossier_absent_ou_vide_le_fond_ne_change_pas(self):
        for f in (self.home / "Pictures/Wallpapers/jour").iterdir():
            f.unlink()
        self.lancer(D(2026, 10, 28, 10, 0))
        self.assertFalse(any(x.startswith("noctalia ") for x in self.appels()))
        self.assertTrue(any(x.startswith("systemd-run") for x in self.appels()))       # l'échéance reste posée

    def test_force_reapplique(self):
        self.lancer(D(2026, 10, 28, 10, 0))
        self.lancer(D(2026, 10, 28, 11, 0), "force")
        self.assertEqual(len([x for x in self.appels() if x.startswith("noctalia ")]), 2)

    def test_arreter_retire_le_minuteur(self):
        self.lancer(D(2026, 10, 28, 10, 0))
        self.lancer(D(2026, 10, 28, 10, 5), "arreter")
        self.assertIn("systemctl --user stop nc-fond-jn-202610281900.timer", self.appels())
        n = len(self.appels())
        self.lancer(D(2026, 10, 28, 10, 6), "arreter")
        self.assertEqual(len(self.appels()), n)

    def test_dossier_choisi(self):
        autre = self.r / "autres"
        (autre / "jour").mkdir(parents=True)
        (autre / "jour/z.jpg").write_bytes(b"x")
        self.reglages(FONDS_JOUR_NUIT="oui", FONDS_DOSSIER=str(autre))
        self.lancer(D(2026, 10, 28, 10, 0))
        self.assertTrue(self.appels()[0].endswith("autres/jour/z.jpg"))


    def test_autre_dossier_dans_la_meme_periode(self):
        self.lancer(D(2026, 10, 28, 10, 0))
        autre = self.r / "autres"
        (autre / "jour").mkdir(parents=True)
        (autre / "jour/z.jpg").write_bytes(b"x")
        self.reglages(FONDS_JOUR_NUIT="oui", FONDS_DOSSIER=str(autre))
        for _ in range(2):
            self.lancer(D(2026, 10, 28, 11, 0))
        a = [x for x in self.appels() if x.startswith("noctalia ")]
        self.assertEqual(len(a), 2, a)
        self.assertTrue(a[1].endswith("autres/jour/z.jpg"))

    def test_reglages_lus_la_ou_nc_reglages_les_ecrit(self):
        self.env["XDG_CONFIG_HOME"] = str(self.r / "ailleurs")
        self.lancer(D(2026, 10, 28, 10, 0))
        self.assertTrue(any(x.startswith("noctalia ") for x in self.appels()))


class Refus(Base):
    """Un outil qui refuse : l'échéance d'avant reste armée, et « imposer » ne se dit pas réussi."""

    def refuser(self, nom, refuse=True):
        (self.r / "bin" / nom).write_text('#!/bin/sh\necho "%s $*" >> "%s"\nexit %d\n' % (nom, self.journal, refuse))

    def impose(self):
        f = self.home / ".local/state/nc/fond-impose"
        return f.read_text().strip() if f.exists() else ""

    def imposer(self, quoi, quand=D(2026, 10, 28, 10, 0)):
        with contextlib.redirect_stderr(io.StringIO()) as err:
            return self.lancer(quand, "imposer", quoi), bool(err.getvalue())

    def test_minuterie_refusee_l_ancienne_reste_armee(self):
        self.lancer(D(2026, 10, 28, 10, 0))
        self.refuser("systemd-run")
        self.lancer(D(2026, 10, 28, 19, 0))
        self.assertFalse(any(x.startswith("systemctl") for x in self.appels()), self.appels())
        self.refuser("systemd-run", False)
        self.lancer(D(2026, 10, 28, 19, 5))
        self.assertEqual(self.appels()[-1], "systemctl --user stop nc-fond-jn-202610281900.timer")

    def test_imposer_refuse_par_noctalia(self):
        self.refuser("noctalia")
        self.assertEqual(self.imposer("nuit"), (1, True))
        self.assertEqual(self.impose(), "")
        self.refuser("noctalia", False)
        self.assertEqual(self.imposer("nuit"), (0, False))
        self.refuser("noctalia")
        self.assertEqual(self.imposer("aucun"), (1, True))
        self.assertEqual(self.impose(), "nuit")                 # le fond de la nuit est toujours là : à réessayer
        self.refuser("noctalia", False)
        self.assertEqual(self.imposer("aucun"), (0, False))
        self.assertEqual(self.impose(), "")

    def test_imposer_sans_image(self):
        (self.home / "Pictures/Wallpapers/nuit/n.webp").unlink()
        self.assertEqual(self.imposer("nuit"), (1, True))
        self.assertEqual(self.impose(), "")
        self.assertEqual(self.imposer("jour"), (0, False))
        self.assertEqual(self.imposer("aucun", D(2026, 10, 28, 22, 0)), (0, False))       # rien à poser la nuit : main rendue
        self.assertEqual(self.impose(), "")

    def test_ecran_eteint_en_attente(self):
        (self.r / "run/nc-ecran-eteint").write_text("")
        self.refuser("noctalia")
        self.assertEqual(self.imposer("nuit"), (0, False))
        self.assertEqual(self.impose(), "nuit")


class Rotation(Base):
    def test_le_fond_jour_nuit_coupe_la_rotation_de_noctalia(self):
        # NC_LANGUE=fr : la description est lue en français, quelle que soit la langue du système (CI en anglais)
        with patch.dict(os.environ, dict(self.env, NC_LANGUE="fr")), warnings.catch_warnings():
            warnings.simplefilter("ignore", ResourceWarning)
            nc = runpy.run_path(str(REPO / "home/.local/bin/nc-reglages"))
            appliquer = nc["appliquer_noctalia"]
            appliquer.__globals__["subprocess"] = type("S", (), {"run": staticmethod(lambda *a, **k: subprocess.CompletedProcess(a, 0, "", ""))})
            for jn, attendu in (("oui", "enabled = false"), ("non", "enabled = true")):
                appliquer({"FONDS_ROTATION": "oui", "FONDS_INTERVALLE": "10", "FONDS_DOSSIER": "~/x", "FONDS_JOUR_NUIT": jn})
                toml = (self.home / ".config/noctalia/zy-reglages.toml").read_text()
                bloc = toml.split("[wallpaper.automation]")[1].split("[")[0]
                self.assertIn(attendu, bloc, toml)
            reg = nc["PAR_CLE"]["FONDS_JOUR_NUIT"]
        self.assertEqual(reg.defaut, "non")
        self.assertEqual(nc["MATERIEL"]["FONDS_JOUR_NUIT"], "ile")
        self.assertIn("passe devant", reg.aide_fr if hasattr(reg, "aide_fr") else str(reg.aide))


class Theme(Base):
    """THEMES_JOUR_NUIT : le thème de la période, par « nc-reglages set STYLE », une fois par bascule."""
    JOUR, SOIR, MATIN = D(2026, 10, 28, 10, 0), D(2026, 10, 28, 19, 0), D(2026, 10, 29, 7, 0)

    def setUp(self):
        super().setUp()
        self.conf = self.home / ".config/nc/reglages.conf"
        self.attente = self.r / "run/nc-theme-attend"
        (self.home / ".local/bin").mkdir(parents=True)
        self.faux("hyprctl", "echo '{}'")
        self.faux("nc-reglages", """[ "$3" = supprime ] && exit 1
grep -v '^STYLE=' "%s" > "%s.n"; echo "STYLE=$3" >> "%s.n"; mv "%s.n" "%s"
""" % ((self.conf,) * 5), self.home / ".local/bin")
        self.regler()

    def faux(self, nom, corps, dossier=None):
        f = (dossier or self.r / "bin") / nom
        f.write_text('#!/bin/sh\necho "%s $*" >> "%s"\n%s\n' % (nom, self.journal, corps))
        f.chmod(0o755)

    def regler(self, **v):
        self.reglages(**dict({"THEMES_JOUR_NUIT": "oui"}, **v))

    def themes(self):
        return [x.split()[-1] for x in self.appels() if x.startswith("nc-reglages set STYLE ")]

    def fonds(self):
        return [x.rsplit("/", 2)[-2] for x in self.appels() if "wallpaper-set" in x]

    def style(self, nom):
        """La personne choisit un thème à la main."""
        l = [x for x in self.conf.read_text().splitlines() if not x.startswith("STYLE=")]
        self.conf.write_text("\n".join(l + ["STYLE=" + nom]) + "\n")

    def test_coupe_par_defaut(self):
        for v in ({}, {"THEMES_JOUR_NUIT": "non"}, {"THEME_JOUR": "nord", "THEME_NUIT": "oled"}):
            self.reglages(**v)
            self.lancer(self.JOUR)
            self.lancer(self.SOIR)
        self.assertEqual(self.appels(), [])

    def test_jour_puis_nuit_un_seul_minuteur_et_aucun_fond(self):
        self.lancer(self.JOUR)
        self.lancer(self.SOIR)
        self.lancer(self.MATIN)
        self.assertEqual(self.themes(), ["sakura", "tokyo", "sakura"])
        self.assertEqual(self.fonds(), [])
        self.assertEqual([x.split("--on-calendar=")[1][:19] for x in self.appels() if x.startswith("systemd-run")],
                         ["2026-10-28 19:00:00", "2026-10-29 07:00:00", "2026-10-29 19:00:00"])

    def test_themes_et_heures_choisis(self):
        self.regler(THEME_JOUR="papier", THEME_NUIT="oled", FONDS_JOUR_DE="9", FONDS_NUIT_DE="22")
        self.lancer(D(2026, 10, 28, 8, 0))
        self.lancer(D(2026, 10, 28, 21, 0))
        self.assertEqual(self.themes(), ["oled", "papier"])

    def test_choix_a_la_main_garde_jusqu_a_la_bascule(self):
        self.lancer(self.JOUR)
        self.style("nord")
        for arg in ("", "force"):
            self.lancer(D(2026, 10, 28, 15, 0), *([arg] if arg else []))
        self.assertEqual(self.themes(), ["sakura"])
        self.lancer(self.SOIR)
        self.assertEqual(self.themes(), ["sakura", "tokyo"])

    def test_theme_deja_en_place_rien_n_est_relance(self):
        self.style("tokyo")
        self.lancer(self.SOIR)
        self.assertEqual(self.themes(), [])
        self.style("nord")                                   # choisi ensuite : gardé
        self.lancer(D(2026, 10, 28, 23, 0))
        self.lancer(D(2026, 10, 29, 2, 0))
        self.assertEqual(self.themes(), [])

    def test_theme_refuse_un_seul_essai_par_periode(self):
        self.regler(THEME_NUIT="supprime", STYLE="nord")
        for h in (19, 20, 21):
            self.lancer(D(2026, 10, 28, h, 0))
        self.assertEqual(self.themes(), ["supprime"])
        self.assertIn("STYLE=\"nord\"", self.conf.read_text())
        self.lancer(self.MATIN)
        self.assertEqual(self.themes(), ["supprime", "sakura"])

    def test_nc_reglages_absent_le_minuteur_est_pose_quand_meme(self):
        (self.home / ".local/bin/nc-reglages").unlink()
        self.lancer(self.JOUR)
        self.assertTrue(any(x.startswith("systemd-run") for x in self.appels()))

    def test_reglage_change_dans_la_periode(self):
        self.lancer(self.JOUR)
        self.regler(THEME_NUIT="oled", STYLE="nord")         # celui de l'autre période : rien maintenant
        self.lancer(self.JOUR)
        self.assertEqual(self.themes(), ["sakura"])
        self.regler(THEME_JOUR="papier", STYLE="nord")       # celui de la période en cours : tout de suite
        self.lancer(self.JOUR)
        self.assertEqual(self.themes(), ["sakura", "papier"])

    def test_coupe_puis_rallume_dans_la_meme_periode(self):
        for fond, arg in (("non", ["arreter"]), ("oui", [])):
            self.regler(FONDS_JOUR_NUIT=fond)
            self.lancer(self.JOUR)
            self.reglages(FONDS_JOUR_NUIT=fond, STYLE="nord")
            self.lancer(self.JOUR, *arg)
            n = len(self.themes())
            self.regler(FONDS_JOUR_NUIT=fond, STYLE="nord")
            self.lancer(self.JOUR)
            self.assertEqual(self.themes()[n:], ["sakura"])

    def test_ecran_eteint_ou_verrouille_rattrape_au_retour(self):
        for nom in ("nc-ecran-eteint", "nc-verrouille"):
            (self.r / "run" / nom).write_text("")
            self.lancer(self.SOIR)
            self.assertEqual(self.appels(), [])
            (self.r / "run" / nom).unlink()
        self.lancer(D(2026, 10, 28, 20, 0))
        self.assertEqual(self.themes(), ["tokyo"])

    def test_attend_la_fin_d_un_jeu_d_une_presentation_ou_d_un_partage(self):
        for jour, nom in enumerate(("nc-mode-jeu", "nc-presentation", "nc-partage-actif")):
            quand = D(2026, 10, 1 + jour, 19, 0)
            self.style("sakura")
            marque = self.r / "run" / nom
            marque.write_text("")
            n = len(self.themes())
            self.lancer(quand)
            self.assertEqual(self.themes()[n:], [], nom)
            self.assertEqual(self.attente.read_text().split("\n")[0], str(marque))
            self.assertTrue(self.appels()[-1].startswith("systemctl") or "systemd-run" in self.appels()[-1])      # échéance posée
            marque.unlink()
            self.lancer(quand.replace(hour=21))
            self.assertEqual(self.themes()[n:], ["tokyo"], nom)
            self.assertFalse(self.attente.exists())

    def test_attend_la_fin_du_plein_ecran(self):
        self.faux("hyprctl", "echo '{\"address\": \"0x1\", \"fullscreen\": 2}'")
        self.lancer(self.SOIR)
        self.assertEqual((self.themes(), self.attente.read_text().split("\n")[0]), ([], "plein-ecran"))
        self.faux("hyprctl", "echo '{\"address\": \"0x1\", \"fullscreen\": 1}'")       # maximisée : la barre se voit, on change
        self.lancer(self.SOIR)
        self.assertEqual(self.themes(), ["tokyo"])

    def test_hyprctl_muet_ou_illisible_ne_bloque_pas(self):
        for jour, corps in enumerate(("exit 1", "echo rien", "echo '[]'", "echo '{\"fullscreen\": \"x\"}'")):
            self.style("sakura")
            self.faux("hyprctl", corps)
            self.lancer(D(2026, 10, 1 + jour, 19, 0))
            self.assertEqual(self.themes(), ["tokyo"] * (jour + 1), corps)

    def test_attend_que_noctalia_reponde(self):
        self.faux("noctalia", "exit 1")
        self.lancer(self.SOIR)
        self.assertEqual((self.themes(), self.attente.read_text().split("\n")[0]), ([], "noctalia"))
        self.faux("noctalia", "")
        self.lancer(self.SOIR)
        self.assertEqual(self.themes(), ["tokyo"])

    def test_choix_a_la_main_pendant_l_attente_garde(self):
        self.style("sakura")
        jeu = self.r / "run/nc-mode-jeu"
        jeu.write_text("")
        self.lancer(self.SOIR)
        self.lancer(D(2026, 10, 28, 19, 30))
        self.style("nord")
        jeu.unlink()
        self.lancer(D(2026, 10, 28, 20, 0))
        self.assertEqual(self.themes(), [])
        self.assertFalse(self.attente.exists())
        self.lancer(self.MATIN)
        self.assertEqual(self.themes(), ["sakura"])

    def test_attente_jusqu_a_la_bascule_suivante(self):
        """Toujours en jeu à 7 h, thème choisi à la main dans la nuit : c'est une nouvelle bascule, le thème du jour viendra."""
        jeu = self.r / "run/nc-mode-jeu"
        jeu.write_text("")
        self.lancer(self.SOIR)
        self.style("nord")
        self.lancer(self.MATIN)
        jeu.unlink()
        self.lancer(D(2026, 10, 29, 8, 0))
        self.assertEqual(self.themes(), ["sakura"])

    def test_avec_le_fond_jour_nuit_le_theme_puis_le_fond_par_dessus(self):
        self.regler(FONDS_JOUR_NUIT="oui")
        self.lancer(self.JOUR)
        a = [x for x in self.appels() if x.startswith("nc-reglages") or "wallpaper-set" in x]
        self.assertEqual((len(a), self.themes(), self.fonds()), (2, ["sakura"], ["jour"]), a)
        self.assertTrue(a[0].startswith("nc-reglages"), a)
        # Le thème a attendu un jeu : il a posé son fond, celui de la nuit revient par-dessus
        jeu = self.r / "run/nc-mode-jeu"
        jeu.write_text("")
        self.lancer(self.SOIR)
        self.assertEqual((self.themes(), self.fonds()), (["sakura"], ["jour", "nuit"]))
        jeu.unlink()
        self.lancer(D(2026, 10, 28, 20, 0))
        self.lancer(D(2026, 10, 28, 21, 0))
        self.assertEqual((self.themes(), self.fonds()), (["sakura", "tokyo"], ["jour", "nuit", "nuit"]))

    def test_modes_concentration_ne_changent_pas_le_theme(self):
        self.regler(FONDS_JOUR_NUIT="oui")
        self.assertEqual(self.lancer(self.JOUR, "imposer", "nuit"), 0)
        self.assertEqual((self.themes(), self.fonds()), ([], ["nuit"]))
        self.lancer(self.JOUR)                               # l'heure décide du thème, le mode du fond
        self.assertEqual((self.themes(), self.fonds()), (["sakura"], ["nuit", "nuit"]))
        self.regler()
        self.assertEqual(self.lancer(self.JOUR, "imposer", "nuit"), 1)      # fond coupé : refusé, comme avant

    def test_deux_lancements_ensemble_un_seul_changement(self):
        self.faux("nc-reglages", "sleep 0.5", self.home / ".local/bin")
        p = [subprocess.Popen([sys.executable, str(SCRIPT)], env=self.env, stdin=subprocess.DEVNULL) for _ in range(2)]
        self.assertEqual([x.wait(timeout=30) for x in p], [0, 0])
        self.assertEqual(len(self.themes()), 1)


class ThemeVraiReglages(BaseTransition):
    """Le vrai nc-reglages : mêmes défauts que le script, mêmes règles de cloud que STYLE, fonds et transition du thème."""

    def test_catalogue(self):
        with patch.dict(os.environ, self.env), warnings.catch_warnings():
            warnings.simplefilter("ignore", ResourceWarning)
            script, nc = runpy.run_path(str(SCRIPT)), runpy.run_path(str(REPO / "home/.local/bin/nc-reglages"))
            self.assertEqual(nc["PAR_CLE"]["THEMES_JOUR_NUIT"].defaut, "non")
            for cle, defaut in script["THEMES"].values():
                self.assertEqual(nc["PAR_CLE"][cle].defaut, defaut)
                self.assertEqual(nc["PAR_CLE"][cle].choix(), nc["PAR_CLE"]["STYLE"].choix())
                self.assertIn(defaut, dict(nc["PAR_CLE"][cle].choix()))
                self.assertEqual(nc["pour_le_cloud"](cle, "nord"), "nord")
                self.assertIsNone(nc["pour_le_cloud"](cle, "supprime"))       # thème absent de ce PC : pas repris
            self.assertEqual(nc["pour_le_cloud"]("THEMES_JOUR_NUIT", "oui"), "oui")
            for cle in ("THEMES_JOUR_NUIT", "THEME_JOUR", "THEME_NUIT"):
                self.assertEqual((nc["MATERIEL"][cle], nc["PAR_CLE"][cle].groupe), ("ile", ""))

    def test_transition_et_fond_du_theme_puis_fond_de_la_periode(self):
        shutil.copy(SCRIPT, self.home / ".local/bin/nc-fond-jour-nuit")
        self.theme("sakura")
        self.choix("page")                                   # gardée pour sakura
        self.theme("nord")
        for s in ("jour", "nuit"):
            (self.home / "Pictures/Wallpapers" / s).mkdir(parents=True)
            (self.home / "Pictures/Wallpapers" / s / "moi.jpg").write_bytes(b"x")
        for cle, v in (("THEME_JOUR", "sakura"), ("THEME_NUIT", "sakura"), ("FONDS_JOUR_NUIT", "oui"), ("THEMES_JOUR_NUIT", "oui")):
            self.commande("set", cle, v)
        self.assertEqual(self.lignes()["STYLE"], "nord")     # rien ne change dans nc-reglages : l'île lance le script
        self.journal.write_text("")
        r = subprocess.run([sys.executable, str(self.home / ".local/bin/nc-fond-jour-nuit")], env=self.env, capture_output=True,
                           text=True, timeout=60, stdin=subprocess.DEVNULL)
        self.assertEqual((r.returncode, r.stderr), (0, ""))
        self.assertEqual(self.lignes()["STYLE"], "sakura")
        self.verifier("page")
        poses = [l for l in self.journal.read_text().splitlines() if "wallpaper-set" in l]
        self.assertIn("sakura-branche.jpg", poses[0])
        self.assertTrue(poses[-1].endswith("/moi.jpg"), poses)


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class HorsEcran(unittest.TestCase):
    """Le vrai FondJourNuit.qml et le vrai script : quand il est lancé, avec quel argument, et ce que le thème devient."""

    THEMES = {"THEMES_JOUR_NUIT": "oui", "THEME_JOUR": "nord", "THEME_NUIT": "nord"}      # le même : l'heure du test ne compte pas

    def jouer(self, etapes, conf=THEMES, avant=None):
        """Joue les étapes (JavaScript ; sh("…") pour toucher aux fichiers, regler({…}) pour les réglages de l'île) et rend, pour le
        départ puis pour chacune, les lignes « script ARG » et « STYLE nom » du journal. avant : {fichier: texte} déjà là."""
        with tempfile.TemporaryDirectory(prefix="nc-fjn-") as d:
            root = H.preparer(d, ("FondJourNuit",), etat='  readonly property string dossierSession: "%s/run"' % d)
            (root / "home/.config/nc").mkdir(parents=True)
            (root / "home/.config/nc/reglages.conf").write_text("".join("%s=%s\n" % kv for kv in conf.items()))
            for nom, texte in (avant or {}).items():
                (root / nom).write_text(texte)
            (root / "home/.local/bin").mkdir(parents=True)
            (root / "home/.local/bin/nc-reglages").write_text('#!/bin/sh\necho "STYLE $3" >> "%s/journal"\n' % d)
            (root / "home/.local/bin/nc-reglages").chmod(0o755)
            for nom, corps in (("hyprctl", 'cat "%s/fenetre" 2>/dev/null || echo "{}"' % d), ("noctalia", '[ ! -e "%s/muet" ]' % d),
                               ("systemd-run", ""), ("systemctl", "")):
                (root / "bin" / nom).write_text("#!/bin/sh\n%s\n" % corps)
                (root / "bin" / nom).chmod(0o755)
            (root / "bin/nc-fond-jour-nuit").write_text('#!/bin/sh\necho "script $*" >> "%s/journal"\nexec "%s" "%s" "$@"\n'
                                                        % (d, sys.executable, SCRIPT))
            (root / "bin/nc-fond-jour-nuit").chmod(0o755)
            (root / "shell.qml").write_text(H.ENTETE + """ShellRoot {
                FondJourNuit { id: fjn }
                function regler(v) { Reglages.valeurs = Object.assign({}, Reglages.valeurs, v) }
                function sh(c) { Quickshell.execDetached(["sh", "-c", "cd '%s'; " + c]) }
                property int i: 0
                property var etapes: [%s]
                Component.onCompleted: Reglages.valeurs = %s
                Timer { interval: 450; running: true; repeat: true; onTriggered: {
                    if (i %% 2 === 0) sh("echo -- >> journal")
                    else if (i < 2 * etapes.length) etapes[(i - 1) / 2]()
                    else Qt.exit(0)
                    i++
                } }
            }""" % (d, ", ".join("() => { %s }" % e for e in etapes), json.dumps(conf)))
            code, sortie = H.lancer(root)
            for e in H.ERREURS:
                self.assertNotIn(e, sortie, sortie)
            self.assertEqual(code, 0, sortie)
            blocs = [[l.strip() for l in b.split("\n") if l.strip()] for b in H.journal(root).split("--\n")]
            return blocs[:len(etapes) + 1]

    def test_coupe_rien_n_est_lance(self):
        self.assertEqual(self.jouer(["Etat.ecranVu = false", "Etat.ecranVu = true", "sh(': > run/nc-theme-attend')"], conf={}),
                         [[], [], [], []])

    def test_theme_seul_pose_au_depart_puis_rattrape_au_reveil(self):
        r = self.jouer(["Etat.ecranVu = false", "Etat.ecranVu = true"])
        self.assertEqual(r[0].count("STYLE nord"), 1, r)
        self.assertEqual(r[1:], [[], ["script"]])

    def test_relance_a_la_fin_d_un_jeu_ou_d_un_partage(self):
        for nom in ("nc-mode-jeu", "nc-presentation", "nc-partage-actif"):
            with self.subTest(nom):
                fin = "sh('echo x > run/t; mv -f run/t run/%s; rm run/%s')" % (nom, nom)      # remplacé puis retiré, comme nc-presentation
                r = self.jouer(["fjn.evenement('fullscreen'); fjn.evenement('openlayer')", fin, "sh(': > run/%s')" % nom, fin],
                               avant={"run/" + nom: ""})
                self.assertEqual(r[0], ["script"] * len(r[0]))
                self.assertEqual(r[1:], [[], ["script", "STYLE nord"], [], []])       # une fois, puis plus rien n'est suivi

    def test_un_obstacle_en_suit_un_autre(self):
        r = self.jouer(["sh(': > run/nc-partage-actif; rm run/nc-mode-jeu')", "sh('rm run/nc-partage-actif')"], avant={"run/nc-mode-jeu": ""})
        self.assertEqual(r[1:], [["script"], ["script", "STYLE nord"]])

    def test_relance_a_la_fin_du_plein_ecran_ou_quand_noctalia_repond(self):
        for fichier, texte, bon, autre in (("fenetre", '{"fullscreen": 2}', "fullscreen", "openlayer"), ("muet", "", "openlayer", "fullscreen")):
            with self.subTest(fichier):
                r = self.jouer(["fjn.evenement('windowtitle'); fjn.evenement('%s')" % autre, "fjn.evenement('%s')" % bon,
                                "sh('rm %s')" % fichier, "fjn.evenement('%s')" % bon, "fjn.evenement('%s')" % bon], avant={fichier: texte})
                self.assertEqual(r[0], ["script"] * len(r[0]))
                self.assertEqual(r[1:], [[], ["script"], [], ["script", "STYLE nord"], []])

    def test_reglages_changes_pendant_que_l_ile_tourne(self):
        r = self.jouer(["regler({FONDS_JOUR_NUIT: 'oui'})", "regler({FONDS_JOUR_NUIT: 'non'})", "regler({THEME_JOUR: 'oled'})",
                        "regler({FONDS_NUIT_DE: '22'})", "regler({THEMES_JOUR_NUIT: 'non'})", "regler({THEME_JOUR: 'nord'})",
                        "regler({THEMES_JOUR_NUIT: 'oui'})"])
        self.assertEqual(r[1:5], [["script force"], ["script force"], ["script"], ["script force"]])     # le minuteur commun reste posé
        self.assertEqual((r[5][-1], r[6]), ("script arreter", []))
        self.assertTrue(r[7], r)


class Source(unittest.TestCase):
    def test_qml_sans_minuteur_ni_sondage(self):
        code = re.sub(r"//.*", "", QML.read_text())
        self.assertNotRegex(code, r"\bTimer\b|repeat: true|running: true")
        self.assertEqual(len(re.findall(r"(?m)^\s*component ", code)), 0)
        self.assertEqual(len(re.findall(r"Component\.onCompleted", code)), 1)
        self.assertIn("FondJourNuit {}", (QML.parent / "shell.qml").read_text())

    def test_readme(self):
        self.assertIn("`THEMES_JOUR_NUIT`", (REPO / "README.md").read_text())

    def test_script_sans_boucle_ni_veille(self):
        code = SCRIPT.read_text()
        self.assertNotRegex(code, r"time\.sleep|while True|\bsleep\b")
        self.assertIn("wallpaper-set", code)


if __name__ == "__main__":
    unittest.main()
