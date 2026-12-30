"""install.sh --restore --origine : le bureau d'avant la toute première installation, même après des mises à jour.

Vrais install.sh et nc-maj, dépôt publié et clone jetables, HOME jetable, faux outils (banc de test_install_nixos).
Aussi, de bout en bout : une mise à jour continue malgré un fichier fourni supprimé ou impossible à fusionner.
"""
import os
import re
import shutil
import stat
import subprocess
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from test_install_nixos import REPO, Banc  # noqa: E402

STATE = ".local/state/noctalia-config"
ANCIEN = ".local/state/legion-dotfiles"
A_FUSIONNER = STATE + "/a-fusionner/"
KITTY = ".config/kitty/kitty.conf"
OUTIL = ".local/bin/cmatrix"
REMETTRE = rb"(Remettre|Restaurer|On y va|Appliquer)"
# Ce que la personne avait avant : remplacé par l'installation, touché en passant, ou à elle seule
AVANT = {KITTY: ("MA CONFIG KITTY\n", 0o600), ".config/noctalia/config.toml": ("a = 1\n", 0o644),
         ".bashrc": ("alias a=b\n", 0o644), ".config/kitty/a-moi.conf": ("à moi\n", 0o644),
         ".local/bin/perso": ("#!/bin/sh\n", 0o755)}


class Depot(unittest.TestCase):
    """Un dépôt publié, sa copie et un HOME : installer(), publier(), maj()."""
    FAMILLE = "arch"

    def setUp(self):
        self.b = Banc(famille=self.FAMILLE)
        self.addCleanup(self.b.fin)
        (self.b.bin / "git").unlink()
        (self.b.bin / "git").symlink_to(shutil.which("git"))
        self.env = dict(GIT_CONFIG_GLOBAL=os.devnull, GIT_CONFIG_NOSYSTEM="1",
                        GIT_AUTHOR_NAME="Test", GIT_AUTHOR_EMAIL="test@example.invalid",
                        GIT_COMMITTER_NAME="Test", GIT_COMMITTER_EMAIL="test@example.invalid")
        self.amont, self.depot = self.b.d / "publie", self.b.d / "copie"
        self.amont.mkdir()
        shutil.copy2(REPO / "install.sh", self.amont)
        for dossier in ("home", "installeur", "plugins"):
            shutil.copytree(REPO / dossier, self.amont / dossier, symlinks=True,
                            ignore=shutil.ignore_patterns("__pycache__", "Wallpapers"))
        self.git("init", "-q", "-b", "main")
        self.publier("Départ")
        subprocess.run(["git", "clone", "-q", str(self.amont), str(self.depot)], env=dict(os.environ, **self.env),
                       check=True, capture_output=True, timeout=30)
        self.home = self.b.home
        self.state = self.home / STATE
        for rel, (contenu, mode) in AVANT.items():
            self.ecrire(self.home / rel, contenu).chmod(mode)

    def git(self, *a, dans=None):
        return subprocess.run(["git", "-C", str(dans or self.amont), *a], env=dict(os.environ, **self.env), check=True,
                              capture_output=True, text=True, timeout=30).stdout.strip()

    @staticmethod
    def ecrire(p, contenu):
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(contenu)
        return p

    def publier(self, sujet, **fichiers):
        for rel, contenu in fichiers.items():
            p = self.amont / "home" / rel
            if contenu is None:
                p.unlink()
            else:
                self.ecrire(p, contenu)
        self.git("add", "-A")
        self.git("commit", "-qm", sujet)

    def lance(self, *a, script=None, code=0, tty="o", motif=REMETTRE):
        r = self.b.lance(*a, tty=tty, motif=motif, script=script or self.depot / "install.sh", env=self.env)
        self.assertEqual(r.returncode, code, r.stdout + r.stderr)
        return r.stdout + r.stderr

    def installer(self):
        return self.lance("--files-only")

    def maj(self, *a, **k):
        return self.lance(*(a or ("--files-only",)), script=self.home / ".local/bin/nc-maj", **k)

    def sauvegardes(self):
        return sorted(p for p in self.state.glob("backup-*"))

    def inventaire(self):
        return {str(p.relative_to(self.home)): (p.read_bytes(), stat.S_IMODE(p.stat().st_mode))
                for p in self.home.rglob("*") if p.is_file() and not str(p.relative_to(self.home)).startswith((STATE + "/", ANCIEN + "/"))}


class Origine(Depot):
    def verifier_origine(self):
        """Les fichiers d'avant sont là, exacts ; plus rien de la config n'est resté."""
        reste = self.inventaire()
        for rel, (contenu, mode) in AVANT.items():
            self.assertEqual(reste.pop(rel), (contenu.encode(), mode), rel)
        fournis = {str(p.relative_to(self.amont / "home")) for p in (self.amont / "home").rglob("*")}
        self.assertEqual(sorted(set(reste) & fournis), [])
        # Restent exprès : la clé du coffre de Noctalia (sans elle, ses secrets sont perdus), polices et cache
        self.assertEqual({r for r in reste if not r.startswith((".cache/", ".local/share/fonts/"))},
                         {".local/state/noctalia/storage.key"})
        self.assertEqual([p.name for p in (self.home / ".local/bin").iterdir()], ["perso"])     # liens anglais compris
        self.assertFalse((self.state / "rendu-installe.json").exists())
        self.assertEqual([p for p in (self.home / A_FUSIONNER).rglob("*") if p.is_file()], [])

    def test_une_installation(self):
        self.installer()
        self.assertEqual((self.state / "origine").read_text(), f"noctalia-config/{self.sauvegardes()[0].name}\n")
        self.ecrire(self.home / KITTY, "réglé depuis\n")
        self.ecrire(self.home / ".config/hypr/perso.lua", "-- à moi\n")
        installe = self.inventaire()
        # Sans terminal, ou sur un « non » : rien ne bouge
        r = self.b.lance("--restore", "--origine", script=self.depot / "install.sh", env=self.env)
        self.assertEqual(r.returncode, 10, r.stdout + r.stderr)
        self.lance("--restore", "--origine", tty="n", code=10)
        self.assertEqual(self.inventaire(), installe)
        self.lance("--restore", "--origine")
        self.verifier_origine()
        # Ce qui a été écrit depuis l'installation n'est pas perdu
        ecarte, = self.sauvegardes()[0].glob("ecarte-*")
        self.assertEqual((ecarte / KITTY).read_text(), "réglé depuis\n")
        self.assertEqual((ecarte / ".config/hypr/perso.lua").read_text(), "-- à moi\n")
        self.assertIn("déjà remis", self.lance("--restore", "--origine", code=1))
        self.assertIn("déjà remis", self.lance("--restore", code=1))
        self.verifier_origine()

        # Réinstaller plus tard repart de l'état du moment, pas de la vieille sauvegarde
        self.ecrire(self.home / KITTY, "NOUVELLE CONFIG\n")
        self.installer()
        self.lance("--restore", "--origine")
        self.assertEqual((self.home / KITTY).read_text(), "NOUVELLE CONFIG\n")
        self.assertFalse((self.home / ".local/bin/nc-maj").exists())

    def test_deux_installations(self):
        self.installer()
        self.publier("Kitty", **{KITTY: "# version 2\n", ".config/kitty/ajout.conf": "ajout\n"})
        self.git("pull", "-q", "--ff-only", dans=self.depot)
        self.installer()
        self.assertEqual((self.home / KITTY).read_text(), "# version 2\n")
        self.ecrire(self.home / KITTY, "# version 2, retouchée\n")
        sortie = self.lance("--restore")
        self.assertNotIn((self.home / KITTY).read_text(), ("# version 2, retouchée\n", AVANT[KITTY][0]))
        ecarte, = self.sauvegardes()[1].glob("ecarte-*")
        self.assertEqual((ecarte / KITTY).read_text(), "# version 2, retouchée\n")     # retouche gardée, pas écrasée
        self.assertIn("install.sh --restore --origine", sortie)
        self.lance("--restore", "--origine")
        self.verifier_origine()

    def test_installation_mise_a_jour_puis_retour(self):
        self.installer()
        (self.home / OUTIL).unlink()
        self.ecrire(self.home / KITTY, "# tout à moi\n")
        avant_maj = self.inventaire()
        self.publier("Suite", **{KITTY: "# version 2\n", ".config/kitty/ajout.conf": "ajout\n", OUTIL: "v2\n",
                                 ".config/hypr/hypridle.conf": "# hypridle 2\n"})
        apercu = self.maj("--apercu", "--files-only")
        self.assertEqual(self.inventaire(), avant_maj)
        self.assertFalse((self.home / A_FUSIONNER).exists())
        sortie = self.maj()
        bilan = sortie[sortie.index("Fichiers à toi laissés de côté"):]
        for ligne in (f"Garder ta version, impossible à fusionner : ~/{KITTY}",
                      f"Nouvelle version : ~/{A_FUSIONNER}{KITTY}", f"Supprimé par toi, laissé supprimé : ~/{OUTIL}"):
            self.assertIn(ligne, apercu)
            self.assertIn(ligne, bilan)
        self.assertEqual((self.home / KITTY).read_text(), "# tout à moi\n")
        self.assertEqual((self.home / A_FUSIONNER / KITTY).read_text(), "# version 2\n")
        self.assertFalse((self.home / OUTIL).exists())
        self.assertEqual((self.home / ".config/hypr/hypridle.conf").read_text(), "# hypridle 2\n")

        refus = self.lance("--restore", code=1)
        commande = re.search(r"(\S+/install\.sh) --restore --origine", refus)
        self.assertEqual(commande[1], str(self.depot / "install.sh"))
        self.assertIn("nc-maj revenir", refus)

        with self.subTest("nc-maj revenir remet l'état d'avant la mise à jour, puis --origine celui d'avant l'installation"):
            copie = self.b.d / "home-maj"
            shutil.copytree(self.home, copie, symlinks=True)
            self.maj("revenir")
            self.assertEqual(self.inventaire(), avant_maj)
            self.assertFalse((self.home / A_FUSIONNER / KITTY).exists())
            self.assertIn("--restore --origine", self.lance("--restore", code=1))
            self.lance("--restore", "--origine")
            self.verifier_origine()
            shutil.rmtree(self.home)
            copie.rename(self.home)

        self.lance("--restore", "--origine")
        self.verifier_origine()

    def test_anciennes_sauvegardes_sans_repere(self):
        """Installations d'avant $STATE/origine, première sauvegarde dans l'ancien dossier « legion-dotfiles »."""
        self.installer()
        (self.state / "origine").unlink()
        premiere, = self.sauvegardes()
        ancien = self.home / ANCIEN / "backup-20250101-000000"
        ancien.parent.mkdir()
        premiere.rename(ancien)
        cree = ancien / ".created"
        cree.write_text("".join(x for x in cree.read_text().splitlines(True) if "/version-" not in x and "/depot" not in x))
        self.publier("Kitty", **{KITTY: "# version 2\n"})
        self.maj()
        self.assertEqual((self.state / "origine").read_text(), f"legion-dotfiles/{ancien.name}\n")
        self.maj("--restore", "--origine")
        self.verifier_origine()

    def test_premiere_sauvegarde_effacee(self):
        self.installer()
        self.publier("Kitty", **{KITTY: "# version 2\n"})
        self.maj()
        shutil.rmtree(self.sauvegardes()[0])
        avant = self.inventaire()
        for note in (True, False):
            with self.subTest(note=note):
                if not note:
                    (self.state / "origine").unlink()
                sortie = self.lance("--restore", "--origine", code=1)
                self.assertIn("La première sauvegarde a été effacée", sortie)
                self.assertEqual(self.inventaire(), avant)
        # Une mise à jour de plus ne prend pas une autre sauvegarde pour la première
        self.publier("Encore", **{KITTY: "# version 3\n"})
        self.maj()
        self.assertFalse((self.state / "origine").exists())
        self.assertIn("La première sauvegarde a été effacée", self.lance("--restore", "--origine", code=1))

    def test_sauvegardes_sans_preuve(self):
        """Sans repère : une première tentative ratée compte, une vieille mise à jour qui n'a presque rien changé non."""
        self.installer()
        (self.state / "origine").unlink()
        premiere, = self.sauvegardes()
        self.ecrire(self.state / "backup-20250101-000000/.bashrc", "avant la tentative ratée\n").chmod(0o644)      # umask 002 sous Debian
        avant = self.inventaire()
        with self.subTest("première sauvegarde effacée, il reste une petite mise à jour"):
            ailleurs = premiere.rename(self.b.d / "ailleurs")
            self.assertIn("La première sauvegarde a été effacée", self.lance("--restore", "--origine", code=1))
            self.assertEqual(self.inventaire(), avant)
            ailleurs.rename(premiere)
        self.lance("--restore", "--origine")
        self.assertEqual((self.home / ".bashrc").read_text(), "avant la tentative ratée\n")
        self.ecrire(self.home / ".bashrc", AVANT[".bashrc"][0])
        self.verifier_origine()

    def test_deux_sauvegardes_du_meme_nom(self):
        """~/.local/state/noctalia-config et l'ancien legion-dotfiles : le repère dit lequel ; un nom seul est refusé."""
        self.installer()
        premiere, = self.sauvegardes()
        self.ecrire(self.home / ANCIEN / premiere.name / KITTY, "une autre sauvegarde\n")
        self.ecrire(self.home / ANCIEN / premiere.name / ".created", ".local/bin/perso\n")
        avant, note = self.inventaire(), (self.state / "origine").read_text()
        for ancien_repere in (premiere.name + "\n", None):
            with self.subTest(repere=ancien_repere):
                if ancien_repere:
                    (self.state / "origine").write_text(ancien_repere)
                else:
                    (self.state / "origine").unlink()
                self.assertIn("portent le même nom", self.lance("--restore", "--origine", code=1))
                self.assertEqual(self.inventaire(), avant)
        (self.state / "origine").write_text(note)
        self.lance("--restore", "--origine")
        self.verifier_origine()

    @unittest.skipIf(os.geteuid() == 0, "root lit tout")
    def test_sauvegarde_illisible_refusee_avant_le_premier_deplacement(self):
        self.installer()
        self.publier("Kitty", **{KITTY: "# version 2\n", ".config/kitty/a-moi.conf": "fourni\n"})
        self.git("pull", "-q", "--ff-only", dans=self.depot)
        self.installer()
        derniere = self.sauvegardes()[1]
        self.assertEqual((derniere / ".config/kitty/a-moi.conf").read_text(), "à moi\n")
        avant = self.inventaire()
        for cible in (derniere, derniere / ".config/kitty", derniere / ".config/kitty/a-moi.conf"):
            for options in (("--restore", "--origine"), ("--restore",)):
                with self.subTest(cible=cible.name, options=options):
                    mode = stat.S_IMODE(cible.stat().st_mode)
                    cible.chmod(0)
                    try:
                        sortie = self.lance(*options, code=1)
                    finally:
                        cible.chmod(mode)
                    self.assertIn("Sauvegarde illisible", sortie)
                    self.assertEqual(self.inventaire(), avant)
        # Les copies de fichiers système ne servent pas ici : illisibles, elles ne bloquent rien
        self.ecrire(derniere / "system/secret", "x\n").chmod(0)
        self.lance("--restore", "--origine")
        self.verifier_origine()

    def test_restore_simple_apres_une_seule_installation(self):
        self.installer()
        self.lance("--restore")
        self.verifier_origine()
        self.assertIn("déjà remis", self.lance("--restore", "--origine", code=1))

    def test_origine_seule_refusee(self):
        self.assertIn("--restore --origine", self.lance("--origine", code=1))
        self.assertEqual(len(self.inventaire()), len(AVANT))


if __name__ == "__main__":
    unittest.main()
