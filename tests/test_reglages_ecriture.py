"""nc-reglages set : écriture sûre de reglages.conf. 20 « set » en parallèle ne perdent rien (verrou + fichier
temporaire + os.replace), un saut de ligne ou un caractère nul est refusé, un octet non UTF-8 est toléré, le dossier
n'est remplacé que s'il est au début du chemin, le mode du fichier est gardé, et une valeur invalide écrite à la main
rend la valeur par défaut. Faux HOME ; jamais le vrai."""
import importlib.machinery
import importlib.util
import os
from pathlib import Path
import shutil
import stat
import subprocess
import sys
import tempfile
import unittest
from unittest import mock
from unittest.mock import patch
import warnings

REPO = Path(__file__).resolve().parents[1]
NC_REGLAGES = REPO / "home/.local/bin/nc-reglages"


def charger(home):
    with patch.dict(os.environ, HOME=str(home), NC_LANGUE="fr"), warnings.catch_warnings():
        warnings.simplefilter("ignore", ResourceWarning)
        chargeur = importlib.machinery.SourceFileLoader("nc_reglages_ecriture", str(NC_REGLAGES))
        spec = importlib.util.spec_from_loader(chargeur.name, chargeur)
        mod = importlib.util.module_from_spec(spec)
        chargeur.exec_module(mod)
    return mod


class Ecriture(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory(prefix="nc-reglages-ecriture-")
        self.addCleanup(self._tmp.cleanup)
        self.home = Path(self._tmp.name) / "home"
        (self.home / ".config/nc").mkdir(parents=True)
        (self.home / ".config/hypr").mkdir(parents=True)
        shutil.copy(REPO / "home/.config/hypr/hypridle.conf", self.home / ".config/hypr/hypridle.conf")
        self.conf = self.home / ".config/nc/reglages.conf"
        self.env = {k: v for k, v in os.environ.items() if not k.startswith(("NOCTALIA_", "XDG_CONFIG", "XDG_STATE"))}
        self.env.pop("HYPRLAND_INSTANCE_SIGNATURE", None)
        self.env.update(HOME=str(self.home), NC_LANGUE="fr", XDG_CACHE_HOME=str(self.home / ".cache"))
        self.mod = charger(self.home)

    def nc(self, *args):
        return subprocess.run([sys.executable, str(NC_REGLAGES), *args], env=self.env, capture_output=True,
                              text=True, timeout=60, cwd=str(self.home))

    def test_survol_ouvrir_et_defaut_oui(self):
        self.assertEqual(self.nc("get", "ILE_SURVOL").stdout.strip(), "oui")
        for valeur in ("ouvrir", "non", "oui"):
            with self.subTest(valeur=valeur):
                r = self.nc("set", "ILE_SURVOL", valeur)
                self.assertEqual(r.returncode, 0, r.stderr)
                self.assertEqual(self.nc("get", "ILE_SURVOL").stdout.strip(), valeur)

    def cles_simples(self, n):
        """n réglages oui/non, « oui » par défaut, sans groupe d'application (set ne lance rien d'autre)."""
        cles = [r.cle for r in self.mod.REGLAGES if r.genre == "ouinon" and r.defaut == "oui" and not r.groupe]
        self.assertGreaterEqual(len(cles), n)
        return cles[:n]

    def test_vingt_set_en_parallele_rien_de_perdu(self):
        cles = self.cles_simples(20)
        for essai in range(3):
            if self.conf.exists():
                self.conf.unlink()
            procs = [subprocess.Popen([sys.executable, str(NC_REGLAGES), "set", c, "non"], env=self.env,
                                      stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True, cwd=str(self.home))
                     for c in cles]
            for p in procs:
                _, err = p.communicate(timeout=120)
                self.assertEqual(p.returncode, 0, err)
            ecrites = self.mod.lire()
            self.assertEqual(sorted(ecrites), sorted(cles), f"essai {essai}")
            self.assertTrue(all(v == "non" for v in ecrites.values()))
        restes = [p.name for p in self.conf.parent.iterdir() if p.name.endswith(".tmp")]
        self.assertEqual(restes, [])

    def test_saut_de_ligne_refuse(self):
        for mauvais in ("bonjour\nGPU_REGLE=toujours", "a\rb", "a\0b"):
            if "\0" in mauvais:
                continue                              # un argument de programme ne peut pas porter de \0 (testé en direct plus bas)
            r = self.nc("set", "VERROU_MESSAGE", mauvais)
            self.assertNotEqual(r.returncode, 0)
            self.assertFalse(self.conf.exists() and "GPU_REGLE" in self.conf.read_text())
        with self.assertRaises(ValueError):
            self.mod.PAR_CLE["VERROU_MESSAGE"].valider("a\0b")
        with self.assertRaises(ValueError):
            self.mod.PAR_CLE["FONDS_DOSSIER"].valider("/tmp/a\nb")
        with self.assertRaises(ValueError):                         # garde-fou d'ecrire, sans passer par valider
            self.mod.ecrire({"VERROU_MESSAGE": "x\nGPU_REGLE=toujours"})
        with self.assertRaises(ValueError):
            self.mod.ecrire({"VERROU_MESSAGE": "x\0y"})
        self.assertFalse(self.conf.exists())

    def test_octet_invalide_tolere(self):
        self.conf.write_bytes(b"# caf\xe9\nILE_DATE=non\nVERROU_MESSAGE=\xff\xfe\n")
        r = self.nc("get", "ILE_DATE")
        self.assertEqual((r.returncode, r.stdout.strip()), (0, "non"), r.stderr)
        r = self.nc("set", "ILE_SURVOL", "non")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(self.mod.lire()["ILE_SURVOL"], "non")

    def test_fichier_illisible_garde_octet_pour_octet(self):
        avant = b"ILE_DATE=non\nILE_SURVOL=ouvrir\nFENETRES_MARGE=8\n"
        self.conf.write_bytes(avant)
        self.conf.chmod(0)
        try:
            if os.access(self.conf, os.R_OK):
                self.skipTest("les permissions du fichier ne sont pas appliquées")
            r = self.nc("get", "ILE_DATE")
            self.assertEqual((r.returncode, r.stdout.strip()), (0, "oui"), r.stderr)
            r = self.nc("set", "FENETRES_MARGE", "12")
        finally:
            self.conf.chmod(0o600)
        self.assertNotEqual(r.returncode, 0, r.stdout)
        self.assertIn("reglages.conf", r.stderr)
        self.assertEqual(self.conf.read_bytes(), avant)

    def test_dossier_des_fonds_jamais_auto(self):
        r = self.nc("set", "FONDS_DOSSIER", "auto")
        self.assertNotEqual(r.returncode, 0)
        self.assertNotIn("ou auto", r.stderr)
        self.assertEqual(self.nc("set", "CAPTURES_DOSSIER", "auto").returncode, 0)

    def test_texte_a_defaut_vide_se_vide(self):
        for cle, valeur in (("HORLOGES_VILLES", "Tokyo"), ("PANNES_IGNORER", "cups.service"), ("VERROU_POLICE", "Inter")):
            with self.subTest(cle=cle):
                self.assertEqual(self.nc("set", cle, valeur).returncode, 0)
                r = self.nc("set", cle, "")
                self.assertEqual(r.returncode, 0, r.stderr)
                self.assertNotIn(cle, self.conf.read_text())
        self.assertNotEqual(self.nc("set", "METEO_VILLE", "").returncode, 0, "défaut non vide : toujours refusé")

    def test_echec_dit_en_quittant_l_ecran_texte(self):
        with mock.patch.object(self.mod.curses, "wrapper", return_value=["hypr"]), \
                mock.patch.object(self.mod, "sortie", return_value=""), mock.patch.object(self.mod.signal, "signal"), \
                self.assertRaises(SystemExit) as e:
            self.mod.tui()
        self.assertIn("pas appliqué : hypr", str(e.exception))
        ecran = self.mod.Ecran.__new__(self.mod.Ecran)
        ecran.e, ecran.focus, ecran.vals, ecran.attente = mock.Mock(), "sections", {}, {"hypr"}
        ecran.derniere = float("inf")                       # rien n'est appliqué avant de quitter
        ecran.dessiner, ecran.e.get_wch.return_value = mock.Mock(), "q"
        with mock.patch.object(self.mod, "appliquer", return_value=["hypr"]):
            self.assertEqual(ecran.boucle(), ["hypr"])

    def test_service_refuse_dit_pas_applique(self):
        faux = self.home / "bin"
        faux.mkdir()
        (faux / "systemctl").write_text('#!/bin/sh\ncase "$*" in *"restart "*) exit 5 ;; esac\n')
        (faux / "systemctl").chmod(0o755)
        self.env["PATH"] = f"{faux}:{self.env['PATH']}"
        for session in (True, False):
            if session:
                self.env["HYPRLAND_INSTANCE_SIGNATURE"] = "essai"
            else:
                del self.env["HYPRLAND_INSTANCE_SIGNATURE"]
            for cle, valeur, groupe in (("COUVERCLE", "ecran", "couvercle"), ("BT_APPEL_REPARE", "non", "bt-appel"),
                                        ("VEILLE_VERROU", "9", "veille")):
                with self.subTest(cle=cle, session=session):
                    r = self.nc("set", cle, valeur)
                    self.assertEqual(r.returncode, 0, r.stderr)
                    attendu = session or groupe != "veille"      # hypridle n'existe que dans la session
                    self.assertEqual(f"pas appliqué : {groupe}" in r.stdout, attendu, r.stdout)

    def test_application_refusee_mais_reglage_enregistre(self):
        faux = self.home / "bin"
        faux.mkdir()
        for outil in ("hyprctl", "systemctl"):
            script = faux / outil
            script.write_text("#!/bin/sh\nexit 1\n")
            script.chmod(0o755)
        self.env["PATH"] = f"{faux}:{self.env['PATH']}"
        self.env["HYPRLAND_INSTANCE_SIGNATURE"] = "essai"
        for args, groupe, valeur in (
            (("set", "FENETRES_MARGE", "12"), "hypr", "12"),
            (("reset", "FENETRES_MARGE"), "hypr", "10"),
            (("set", "ECO_AUTO", "20"), "energie", "20"),
        ):
            with self.subTest(args=args):
                r = self.nc(*args)
                self.assertEqual(r.returncode, 0, r.stderr)
                self.assertIn(f"Enregistré, mais pas appliqué : {groupe}", r.stdout)
                self.assertEqual(self.nc("get", args[1]).stdout.strip(), valeur)

        del self.env["HYPRLAND_INSTANCE_SIGNATURE"]
        r = self.nc("set", "FENETRES_MARGE", "12")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertNotIn("pas appliqué", r.stdout)
        self.assertEqual(r.stderr, "")

    def test_home_au_milieu_du_chemin(self):
        r = self.mod.PAR_CLE["FONDS_DOSSIER"]
        h = self.mod.HOME
        self.assertEqual(r.valider(f"/mnt{h}/x"), f"/mnt{h}/x")
        self.assertEqual(r.valider(f"{h}-autre/x"), f"{h}-autre/x")
        self.assertEqual(r.valider(f"{h}/Images"), "~/Images")
        self.assertEqual(r.valider(h), "~")

    def test_mode_garde(self):
        self.conf.write_text("ILE_DATE=non\n")
        os.chmod(self.conf, 0o600)
        r = self.nc("set", "ILE_SURVOL", "non")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(stat.S_IMODE(self.conf.stat().st_mode), 0o600)
        self.conf.unlink()
        self.assertEqual(self.nc("set", "ILE_SURVOL", "non").returncode, 0)
        self.assertEqual(stat.S_IMODE(self.conf.stat().st_mode), 0o644)     # fichier neuf : comme install.sh

    def test_valeur_invalide_rend_le_defaut(self):
        defaut = self.mod.PAR_CLE["ILE_BANNIERE_DUREE"].defaut
        self.conf.write_text("ILE_BANNIERE_DUREE=abc\nILE_DATE=peut-etre\n")
        r = self.nc("get", "ILE_BANNIERE_DUREE")
        self.assertEqual(r.stdout.strip(), defaut)
        self.assertEqual(self.nc("get", "ILE_DATE").stdout.strip(), "oui")
        self.conf.write_text("SPOTLIGHT_RESULTATS=abc\n")
        # « liste » ne montre que les réglages utiles ici : ceux de l'île demandent l'île Quickshell (garde « ile »)
        (self.home / ".config/quickshell/nc-ile").mkdir(parents=True)
        (self.home / ".config/quickshell/nc-ile/shell.qml").write_text("")
        ligne = [l for l in self.nc("liste").stdout.splitlines() if l.endswith("SPOTLIGHT_RESULTATS")]
        self.assertTrue(ligne and "valeur invalide ignorée" in ligne[0])
        self.assertEqual(self.nc("get", "SPOTLIGHT_RESULTATS").stdout.strip(), "6")
        self.conf.write_text("ILE_BANNIERE_DUREE=7\n")
        self.assertEqual(self.nc("get", "ILE_BANNIERE_DUREE").stdout.strip(), defaut)

    def test_entier_manuel_valide_comme_a_la_saisie(self):
        cle = "SPOTLIGHT_RESULTATS"
        r = self.mod.PAR_CLE[cle]
        for mauvais in ("6.5", str(r.maxi + 1)):
            with self.subTest(valeur=mauvais):
                with self.assertRaises(ValueError):
                    r.valider(mauvais)
                self.conf.write_text(f"{cle}={mauvais}\n")
                self.assertEqual(self.nc("get", cle).stdout.strip(), r.defaut)
                self.assertEqual(self.mod.montrer_sure({cle: mauvais}, cle),
                                 r.montrer(r.defaut) + " (valeur invalide ignorée)")
        self.assertEqual(self.mod.valeur_sure({cle: "7"}, cle), ("7", False))


if __name__ == "__main__":
    unittest.main()
