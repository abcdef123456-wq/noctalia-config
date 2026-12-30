"""install.sh, étapes sensibles : --restore déplace sans rien supprimer, sources épinglées par commit et vérifiées,
empreinte de la clé du dépôt Noctalia (Debian) vérifiée avant toute installation, dépôts tiers (COPR, zypper) annoncés.
Morceaux d'install.sh extraits et lancés avec de faux outils (git, gpg, sudo) ; faux HOME ; rien de réel."""
import os
from pathlib import Path
import re
import stat
import subprocess
import tempfile
import unittest

REPO = Path(__file__).resolve().parents[1]
SOURCE = (REPO / "install.sh").read_text()
PREAMBULE = r'''
set -euo pipefail
NC_LANGUE=fr
t() { printf '%s' "$1"; }
info() { printf '   %s\n' "$*"; }
warn() { printf '   ! %s\n' "$*"; }
ok() { printf '   ok %s\n' "$*"; }
die() { printf 'ERREUR %s\n' "$*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }
'''


def entre(debut, fin):
    return SOURCE[SOURCE.index(debut):SOURCE.index(fin)]


def faux(dossier, nom, corps):
    p = Path(dossier) / nom
    p.write_text("#!/usr/bin/env bash\n" + corps + "\n")
    p.chmod(p.stat().st_mode | stat.S_IEXEC)


class Base(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory(prefix="nc-sures-")
        self.addCleanup(self._tmp.cleanup)
        self.r = Path(self._tmp.name)
        self.home = self.r / "home/user"
        self.home.mkdir(parents=True)
        self.bin = self.r / "bin"
        self.bin.mkdir()
        self.journal = self.r / "journal.txt"
        for nom in ("systemctl", "sudo"):
            faux(self.bin, nom, f'echo "{nom} $*" >> "{self.journal}"')
        (self.r / "run").mkdir()
        self.env = {"HOME": str(self.home), "XDG_CONFIG_HOME": str(self.home / ".config"), "XDG_DATA_HOME": str(self.home / ".local/share"),
                    "XDG_STATE_HOME": str(self.home / ".local/state"), "XDG_CACHE_HOME": str(self.home / ".cache"),
                    "XDG_RUNTIME_DIR": str(self.r / "run"), "TMPDIR": str(self.r), "PATH": f"{self.bin}:/usr/bin:/bin", "NC_LANGUE": "fr"}

    def bash(self, script, **extra):
        return subprocess.run(["bash", "-c", script], capture_output=True, text=True, stdin=subprocess.DEVNULL,
                              start_new_session=True, env=dict(self.env, **extra), timeout=30)

    def log(self):
        return self.journal.read_text() if self.journal.exists() else ""


class PresseBackports(Base):
    """Le paquet trixie 2.2.1 ne suffit pas, y compris lorsqu'il est déjà installé."""

    def lance(self, distribution="debian", version="trixie", depot=True, installe=True, bpo_ok=True):
        selection = entre('  for g in "${GENERIC[@]}"; do', '  if [ ${#missing[@]} -eq 0 ]')
        installation = entre('bpo_install() {', '# Sans terminal')
        prelude = (PREAMBULE + f'FAMILY={distribution}; OSID={distribution}; OSCODE={version}\n'
                   'GENERIC=(wl-clipboard); missing=(); missing_opt=(); manual=()\n'
                   'pname() { printf "%s" "$1"; }\n'
                   f'pkg_installed() {{ return {0 if installe else 1}; }}\n'
                   'pkg_install() { printf "pkg %s : %s\\n" "$BPO" "$*"; '
                   + ('' if bpo_ok else '[ -z "$BPO" ]; ') + '}\n'
                   f'bpo_on() {{ {"return 0" if depot else "return 1"}; }}\n'
                   'BPO=""\n')
        return self.bash(prelude + installation + selection + 'printf "manque : %s\\nfin\\n" "${missing[*]}"')

    def test_trixie_meme_paquet_installe_passe_par_backports(self):
        r = self.lance()
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("pkg -t trixie-backports : wl-clipboard", r.stdout)

    def test_autres_distributions_et_depot_absent(self):
        self.assertNotIn("pkg ", self.lance("debian", "bookworm").stdout, "paquet déjà installé")
        r = self.lance(depot=False)
        self.assertNotIn("pkg ", r.stdout)
        self.assertIn("sudo apt install -t trixie-backports wl-clipboard", r.stdout)

    def test_sans_backports_le_paquet_stable_reste_installe(self):
        """Backports refusés ou en échec, wl-clipboard absent : le paquet stable s'installe (copie d'images, recopie…)."""
        for depot, bpo_ok in ((False, True), (True, False)):
            r = self.lance(depot=depot, installe=False, bpo_ok=bpo_ok)
            self.assertEqual(r.returncode, 0, r.stderr)
            self.assertIn("manque : wl-clipboard\n", r.stdout, (depot, bpo_ok))
            self.assertIn("historique du presse-papiers de l'île indisponibles", r.stdout)


class Demarrage(Base):
    """Fichiers de démarrage du système : morceaux extraits, /etc remplacé par un dossier jetable, sudo qui lance vraiment."""

    def setUp(self):
        super().setUp()
        (self.r / "etc/default").mkdir(parents=True)
        faux(self.bin, "sudo", 'exec "$@"')

    def morceau(self, debut, fin):
        return entre(debut, fin).replace("/etc/", f"{self.r}/etc/")

    def initramfs(self, echecs, hooks="HOOKS=(base udev kms block)"):
        conf = self.r / "etc/mkinitcpio.conf"
        conf.write_text(f"# HOOKS=(plymouth)\n{hooks}\n")
        faux(self.bin, "mkinitcpio", f'grep ^HOOKS "{conf}" >> "{self.journal}"; [ "$(wc -l < "{self.journal}")" -gt {echecs} ]')
        r = self.bash(PREAMBULE + "INITRD=mkinitcpio; rebuilt=0\n"
                      + self.morceau('        case "$INITRD" in\n          mkinitcpio)', '        if [ "$rebuilt" = 1 ]; then') + "echo rebuilt=$rebuilt")
        self.assertEqual(r.returncode, 0, r.stderr)
        return r.stdout, conf.read_text()

    def test_initramfs_reussi(self):
        sortie, conf = self.initramfs(0)
        self.assertIn("rebuilt=1", sortie)
        self.assertIn("HOOKS=(base udev kms plymouth block)\n", conf)

    def test_initramfs_en_echec_remis_comme_avant(self):
        for hooks in ("HOOKS=(base udev kms block)", "HOOKS=(base systemd block)"):
            with self.subTest(hooks):
                self.journal.unlink(missing_ok=True)
                sortie, conf = self.initramfs(1, hooks)
                self.assertIn("rebuilt=0", sortie)
                self.assertEqual(conf, f"# HOOKS=(plymouth)\n{hooks}\n")
                self.assertEqual(self.log().splitlines()[-1], hooks, "l'initramfs est refait avec le fichier d'avant")
                self.assertIn("remis comme avant et l'initramfs refait", sortie)

    def test_initramfs_toujours_en_echec_previent(self):
        sortie, _ = self.initramfs(9)
        self.assertIn("ne redémarre pas avant que « sudo mkinitcpio -P » réussisse", sortie)
        self.journal.unlink()
        sortie, conf = self.initramfs(9, "HOOKS=(base udev plymouth block)")
        self.assertIn("HOOKS=(base udev plymouth block)\n", conf, "un crochet déjà là n'est pas retiré")
        self.assertEqual(len(self.log().splitlines()), 1)

    def test_option_splash_quels_que_soient_les_guillemets(self):
        grub = self.r / "etc/default/grub"
        for avant, apres in (('"quiet"', '"quiet splash"'), ("'quiet loglevel=3'", "'quiet loglevel=3 splash'")):
            grub.write_text(f"GRUB_CMDLINE_LINUX_DEFAULT={avant}\n")
            r = self.bash(PREAMBULE + self.morceau("    if ! grep -qE '^GRUB_CMDLINE_LINUX(_DEFAULT)?=", "    # Thème GRUB : nom du PC"))
            self.assertEqual(r.returncode, 0, r.stderr)
            self.assertEqual(grub.read_text(), f"GRUB_CMDLINE_LINUX_DEFAULT={apres}\n")


class Refus(Base):
    def test_ancienne_barre_cachee_dans_le_bon_groupe(self):
        f = self.home / ".config/autostart/waybar.desktop"
        f.parent.mkdir(parents=True)
        f.write_text("[Desktop Entry]\nExec=waybar\nHidden=false\n\n[Desktop Action x]\nExec=waybar -x\n")
        r = self.bash(PREAMBULE + f'backup() {{ :; }}; demarrages=("{f}")\n'
                      + entre('      for f in "${demarrages[@]}"; do', "      for b in waybar hyprpanel eww polybar; do pkill"))
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(f.read_text(), "[Desktop Entry]\nHidden=true\nExec=waybar\n\n[Desktop Action x]\nExec=waybar -x\n")

    def test_un_premier_choix_refuse_n_arrete_pas_l_installation(self):
        faux(self.bin, "nc-reglages", "exit 1")
        (self.home / ".local/bin").mkdir(parents=True)
        (self.bin / "nc-reglages").rename(self.home / ".local/bin/nc-reglages")
        r = self.bash(PREAMBULE + 'say() { :; }; choisir() { CHOIX=2; }; ask() { [ "$2" = n ]; }; LAPTOP=1\n'
                      + entre("    regle() {", '    ask "$(t "Tableau de bord Santé Garmin') + "echo suite")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("suite", r.stdout)
        for cle in ("STYLE", "THEME_MODE", "NPD_NUIT", "COUVERCLE", "BOUTON_ARRET"):
            self.assertIn(f"Réglage non enregistré : {cle}", r.stdout)

    def test_chsh_refuse_le_dit(self):
        faux(self.bin, "zsh", "")
        for code, attendu in ((1, "! Shell par défaut inchangé"), (0, "ok zsh est ton shell")):
            faux(self.bin, "chsh", f"exit {code}")
            r = self.bash(PREAMBULE + entre("      changer_shell() {", "      if ! have chsh; then") + "changer_shell")
            self.assertEqual(r.returncode, 0, r.stderr)
            self.assertIn(attendu, r.stdout)


class Restauration(Base):
    BLOC = (entre("maj_verrou() {", 'if [ "${NC_MAJ_RETOUR:-0}" = 1 ]; then')
            + entre("# ── Retour arrière", "# ── Une seule étape root facultative"))

    def prepare(self):
        self.state = self.home / ".local/state/noctalia-config"
        self.sauv = self.state / "backup-20260101-000000"
        (self.sauv / ".config/hypr").mkdir(parents=True)
        (self.sauv / ".config/hypr/hyprland.lua").write_text("ancien\n")
        (self.sauv / "system").mkdir()
        (self.sauv / "system/sudo.conf").write_text("systeme\n")
        (self.sauv / "silencieux").mkdir()
        (self.sauv / "silencieux/resume.txt").write_text("resume\n")
        # fichiers ajoutés par l'installation, puis modifiés par l'utilisateur
        (self.home / ".config/nc").mkdir(parents=True)
        (self.home / ".config/nc/travail.conf").write_text("mon travail\n")
        (self.home / ".config/hypr").mkdir(parents=True)
        (self.home / ".config/hypr/hyprland.lua").write_text("nouveau\n")
        (self.home / "dossier-ajoute/sous").mkdir(parents=True)
        (self.home / "dossier-ajoute/sous/a.txt").write_text("a\n")
        (self.sauv / ".created").write_text(".config/nc/travail.conf\ndossier-ajoute\n../dehors\n/etc/passwd\n.config/inexistant\n")
        (self.sauv / ".config/nvim").mkdir()
        (self.sauv / ".config/nvim/init.lua").write_text("ancienne config\n")
        (self.home / ".config/nvim").mkdir()
        (self.home / ".config/nvim/init.lua").write_text("nouvelle config\n")
        (self.home / ".config/nvim/ajoute.lua").write_text("ajout local\n")
        (self.r / "dehors").write_text("ne pas toucher\n")

    def lance(self, avant=""):
        script = (PREAMBULE + avant + f'STATE="{self.state}"; OLD_STATE="{self.home}/.local/state/legion-dotfiles"; ANNULE=10; MODE=restore\n'
                  'ask() { return 0; }; say() { printf "== %s\\n" "$*"; }\n' + self.BLOC)
        return self.bash(script)

    def test_restore_remet_barre_notifications_et_reglages_d_avant(self):
        self.prepare()
        faux(self.bin, "gsettings", f'echo "gsettings $*" >> "{self.journal}"')
        faux(self.bin, "systemctl", f'echo "systemctl $*" >> "{self.journal}"; [ "$3" != mako.service ]')
        recente = self.state / "backup-20260201-000000/silencieux"
        recente.mkdir(parents=True)
        (recente / "resume.txt").write_text("mako.service masked\n    to undo: systemctl --user unmask mako.service\n")
        (recente / "gsettings-avant.sh").write_text("gsettings set org.x icon-theme 'NC'\n")
        (self.sauv / "silencieux/resume.txt").write_text(
            "waybar.service masqué (ancienne barre)\n    pour revenir : systemctl --user unmask waybar.service\n"
            "services et minuteries\n    pour les arrêter : systemctl --user disable --now NOM\n")
        (self.sauv / "silencieux/gsettings-avant.sh").write_text("gsettings set org.x icon-theme 'Adwaita'\n")
        (self.state / "origine").write_text("noctalia-config/backup-20260101-000000\n")
        r = self.lance("ORIGINE=1\n")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        lignes = [x for x in self.log().splitlines() if "unmask" in x or "gsettings" in x]
        self.assertEqual(lignes, ["gsettings set org.x icon-theme NC", "systemctl --user unmask mako.service",
                                  "gsettings set org.x icon-theme Adwaita", "systemctl --user unmask waybar.service"])
        self.assertIn("ok waybar.service réactivé", r.stdout)
        self.assertIn("! mako.service encore bloqué. Dans ta session : systemctl --user unmask mako.service", r.stdout)

    def test_restore_deplace_sans_rien_supprimer(self):
        self.prepare()
        r = self.lance()
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        # le fichier ajouté n'est plus à sa place mais n'est pas perdu : mis de côté, avec son chemin, dans la sauvegarde
        self.assertFalse((self.home / ".config/nc/travail.conf").exists())
        self.assertFalse((self.home / "dossier-ajoute").exists())
        ecartes = sorted(self.sauv.glob("ecarte-*"))
        self.assertEqual(len(ecartes), 1)
        self.assertEqual((ecartes[0] / ".config/nc/travail.conf").read_text(), "mon travail\n")
        self.assertEqual((ecartes[0] / "dossier-ajoute/sous/a.txt").read_text(), "a\n")
        # l'ancien fichier est remis, la sauvegarde reste intacte
        self.assertEqual((self.home / ".config/hypr/hyprland.lua").read_text(), "ancien\n")
        self.assertEqual((self.sauv / ".config/hypr/hyprland.lua").read_text(), "ancien\n")
        self.assertEqual((self.home / ".config/nvim/init.lua").read_text(), "ancienne config\n")
        self.assertFalse((self.home / ".config/nvim/ajoute.lua").exists())
        self.assertEqual((ecartes[0] / ".config/nvim/ajoute.lua").read_text(), "ajout local\n")
        # les chemins dangereux sont ignorés
        self.assertEqual((self.r / "dehors").read_text(), "ne pas toucher\n")
        self.assertIn("chemin ignoré", r.stdout)
        # ni le dossier mis de côté, ni system/, ni le résumé ne sont recopiés dans le HOME
        self.assertFalse(list(self.home.glob("ecarte-*")))
        self.assertFalse((self.home / "system").exists())
        self.assertFalse((self.home / "silencieux").exists())
        self.assertIn("mis de côté (pas supprimés)", r.stdout)

    def test_deux_retours_dans_la_meme_seconde_gardent_chaque_version(self):
        self.prepare()
        faux(self.bin, "date", "echo 20991231-235959")
        ajoute, remplace = self.home / ".config/nc/travail.conf", self.home / ".config/hypr/hyprland.lua"
        for n in (1, 2):
            ajoute.write_text(f"travail {n}\n")
            remplace.write_text(f"retouche {n}\n")
            r = self.lance()
            self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        for p, textes in ((ajoute, {"travail 1\n", "travail 2\n"}), (remplace, {"retouche 1\n", "retouche 2\n"})):
            self.assertEqual({x.read_text() for x in self.sauv.glob(f"ecarte-*/{p.relative_to(self.home)}")}, textes)

    def test_echec_mise_de_cote_nvim_interrompt_avant_la_copie(self):
        self.prepare()
        script = (PREAMBULE + f'STATE="{self.state}"; OLD_STATE="{self.home}/.local/state/legion-dotfiles"; ANNULE=10; MODE=restore\n'
                  'ask() { return 0; }; say() { :; }\n'
                  'mv() { if [ "$1" = -- ] && [ "$2" = "$HOME/.config/nvim" ]; then return 1; fi; command mv "$@"; }\n'
                  + self.BLOC)
        r = self.bash(script)
        self.assertEqual(r.returncode, 1)
        self.assertIn("restauration interrompue", r.stderr)
        self.assertNotIn("Fichiers restaurés", r.stdout)
        self.assertEqual((self.home / ".config/nvim/init.lua").read_text(), "nouvelle config\n")
        self.assertEqual((self.home / ".config/nvim/ajoute.lua").read_text(), "ajout local\n")
        self.assertEqual((self.sauv / ".config/nvim/init.lua").read_text(), "ancienne config\n")
        self.assertEqual(self.log().splitlines(), ["systemctl --user is-active --quiet noctalia.service",
                                                  "systemctl --user stop noctalia.service",
                                                  "systemctl --user daemon-reload",
                                                  "systemctl --user start noctalia.service"])

    def test_echec_mise_de_cote_creation_relance_noctalia(self):
        self.prepare()
        script = (PREAMBULE + f'STATE="{self.state}"; OLD_STATE="{self.home}/.local/state/legion-dotfiles"; ANNULE=10; MODE=restore\n'
                  'ask() { return 0; }; say() { :; }\n'
                  'mv() { if [ "$2" = "$HOME/.config/nc/travail.conf" ]; then return 1; fi; command mv "$@"; }\n'
                  + self.BLOC)
        r = self.bash(script)
        self.assertEqual(r.returncode, 1)
        self.assertIn("restauration interrompue", r.stderr)
        self.assertNotIn("Fichiers restaurés", r.stdout)
        self.assertEqual((self.home / ".config/nc/travail.conf").read_text(), "mon travail\n")
        self.assertEqual((self.home / ".config/hypr/hyprland.lua").read_text(), "nouveau\n")
        self.assertEqual(self.log().splitlines(), ["systemctl --user is-active --quiet noctalia.service",
                                                  "systemctl --user stop noctalia.service",
                                                  "systemctl --user daemon-reload",
                                                  "systemctl --user start noctalia.service"])


    def test_aucun_rm_rf_dans_la_restauration(self):
        self.assertNotIn("rm -rf", self.BLOC)
        self.assertNotIn("rm -r", self.BLOC)

    def test_refus_ne_touche_a_rien(self):
        self.prepare()
        script = (PREAMBULE + f'STATE="{self.state}"; OLD_STATE="/x"; ANNULE=10; MODE=restore\nask() {{ return 1; }}; say() {{ :; }}\n' + self.BLOC)
        r = self.bash(script)
        self.assertEqual(r.returncode, 10)
        self.assertEqual((self.home / ".config/nc/travail.conf").read_text(), "mon travail\n")
        self.assertFalse(list(self.sauv.glob("ecarte-*")))


class SauvegardesUniques(Base):
    BLOC = entre("declare -A SAUVEGARDES_FAITES=()", "# Écriture d'un seul coup")

    def test_deux_migrations_gardent_la_premiere_version(self):
        cible = self.home / ".local/state/noctalia/settings.toml"
        cible.parent.mkdir(parents=True)
        cible.write_text("original\n")
        bk = self.r / "backup"
        script = (PREAMBULE + f'BK="{bk}"\n' + self.BLOC +
                  '\nbackup .local/state/noctalia/settings.toml\n'
                  f'printf "modifie\\n" > "{cible}"\n'
                  'backup .local/state/noctalia/settings.toml\n')
        r = self.bash(script)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual((bk / ".local/state/noctalia/settings.toml").read_text(), "original\n")

    def test_copie_ratee_ne_marque_pas_la_sauvegarde(self):
        cible = self.home / ".config/gtk-3.0/bookmarks"
        cible.parent.mkdir(parents=True)
        cible.write_text("signet personnel\n")
        bk = self.r / "backup"
        script = (PREAMBULE + f'BK="{bk}"\n' + self.BLOC +
                  'cp() { if [ "$ECHEC" = 1 ]; then return 1; fi; command cp "$@"; }\n'
                  'ECHEC=1\nif backup .config/gtk-3.0/bookmarks; then exit 7; fi\n'
                  'ECHEC=0\nbackup .config/gtk-3.0/bookmarks\n')
        r = self.bash(script)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual((bk / ".config/gtk-3.0/bookmarks").read_text(), "signet personnel\n")

    def test_signets_non_sauvegardes_ne_sont_ni_modifies_ni_crees(self):
        cible = self.home / ".config/gtk-3.0/bookmarks"
        cible.parent.mkdir(parents=True)
        cible.write_text("signet personnel\n")
        bk = self.r / "backup"
        bloc = entre("# Barre latérale de Nautilus", "# Icônes sobres")
        script = (PREAMBULE + f'BK="{bk}"; mkdir -p "$BK"\n'
                  + self.BLOC + 'cp() { return 1; }\n' + bloc)
        r = self.bash(script)
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("Sauvegarde des signets impossible", r.stderr)
        self.assertEqual(cible.read_text(), "signet personnel\n")
        self.assertFalse((bk / ".created").exists())



class DepotsTerminal(Base):

    def remplace_parent(self):
        debut = SOURCE.index("ZSH_DIR=")
        detection = SOURCE[debut:SOURCE.index("has_font()", debut)]
        clone = entre('    if [ ${#need[@]} -gt 0 ]; then', '    for f in .zshrc .p10k.zsh; do')
        self.state = self.home / ".local/state/noctalia-config"
        self.sauv = self.state / "backup-20260101-000000"
        self.sauv.mkdir(parents=True)
        script = (PREAMBULE + f'BK="{self.sauv}"\n'
                  'ask() { return 0; }\n'
                  'avec_progres() { local cible="${@: -1}"; mkdir -p "$cible/.git/objects"; '
                  'printf "clone prêt\\n" > "$cible/clone.txt"; '
                  'printf "nouvel index\\n" > "$cible/.git/index"; }\n'
                  + detection + clone)
        r = self.bash(script)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertTrue((self.home / ".oh-my-zsh/clone.txt").exists())

    def test_restore_remet_depot_remplace_sans_fichiers_du_clone(self):
        incomplet = self.home / ".oh-my-zsh"
        subprocess.run(["git", "init", "-q", str(incomplet)], check=True, env=self.env)
        (incomplet / "custom/vide").mkdir(parents=True)
        (incomplet / "custom/mon-plugin.zsh").write_text("mon plugin\n")
        self.remplace_parent()
        r = self.bash(PREAMBULE + f'STATE="{self.state}"; OLD_STATE="{self.home}/.local/state/legion-dotfiles"; ANNULE=10; MODE=restore\n'
                      'ask() { return 0; }; say() { :; }\n' + Restauration.BLOC)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertFalse((incomplet / "clone.txt").exists())
        self.assertFalse((incomplet / ".git/index").exists())
        self.assertTrue((incomplet / "custom/vide").is_dir())
        self.assertEqual((incomplet / "custom/mon-plugin.zsh").read_text(), "mon plugin\n")
        self.assertEqual((self.sauv / ".oh-my-zsh/custom/mon-plugin.zsh").read_text(), "mon plugin\n")
        ecartes = list(self.sauv.glob("ecarte-*"))
        self.assertEqual(len(ecartes), 1)
        self.assertTrue((ecartes[0] / ".oh-my-zsh/clone.txt").is_file())
        self.assertFalse((self.home / ".remplaces").exists())

    def test_parent_remplace_conserve_theme_valide_et_modifications_locales(self):
        incomplet = self.home / ".oh-my-zsh"
        subprocess.run(["git", "init", "-q", str(incomplet)], check=True, env=self.env)
        theme = incomplet / "custom/themes/powerlevel10k"
        subprocess.run(["git", "init", "-q", str(theme)], check=True, env=self.env)
        subprocess.run(["git", "-C", str(theme), "-c", "user.name=Essai", "-c", "user.email=",
                        "commit", "--allow-empty", "-qm", "Créer le thème témoin"], check=True, env=self.env)
        (theme / "personnel.zsh").write_text("réglage local\n")
        self.remplace_parent()
        self.assertTrue((theme / "personnel.zsh").is_file())
        self.assertEqual((theme / "personnel.zsh").read_text(), "réglage local\n")
        self.assertEqual(subprocess.run(["git", "-C", str(theme), "rev-parse", "--verify", "HEAD"],
                                       env=self.env, capture_output=True).returncode, 0)
        sauvegarde = self.sauv / ".oh-my-zsh/custom/themes/powerlevel10k/personnel.zsh"
        self.assertEqual(sauvegarde.read_text(), "réglage local\n")
        (theme / "personnel.zsh").write_text("réglage après installation\n")
        self.assertEqual(sauvegarde.read_text(), "réglage local\n")
        self.assertNotIn(".oh-my-zsh/custom/themes/powerlevel10k",
                         (self.sauv / ".created").read_text().splitlines())

    def test_refus_terminal_garde_depot_sans_commit_et_fichier_local(self):
        bloc = entre("ZSH_DIR=", "# ── 3b. Neovim")
        incomplet = self.home / ".oh-my-zsh"
        subprocess.run(["git", "init", "-q", str(incomplet)], check=True)
        (incomplet / "custom").mkdir()
        (incomplet / "custom/mon-plugin.zsh").write_text("mon plugin\n")
        script = (PREAMBULE + 'FAMILY=other; REPO="$HOME"; BK="$HOME/backup"; OUI=0\n'
                  'say() { :; }; ask() { return 1; }; pkg_try() { :; }; '
                  'avec_progres() { return 1; }; sans_tty() { return 0; }\n' + bloc)
        r = self.bash(script)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual((incomplet / "custom/mon-plugin.zsh").read_text(), "mon plugin\n")

    def test_clone_rate_apres_accord_garde_fichier_local(self):
        debut = SOURCE.index("ZSH_DIR=")
        fin = SOURCE.index("has_font()", debut)
        detection = SOURCE[debut:fin]
        clone = entre('    if [ ${#need[@]} -gt 0 ]; then', '    for f in .zshrc .p10k.zsh; do')
        incomplet = self.home / ".oh-my-zsh"
        subprocess.run(["git", "init", "-q", str(incomplet)], check=True)
        (incomplet / "custom").mkdir()
        (incomplet / "custom/mon-plugin.zsh").write_text("mon plugin\n")
        script = (PREAMBULE + 'BK="$HOME/backup"; mkdir -p "$BK"\n'
                  'ask() { return 0; }; avec_progres() { return 1; }\n'
                  + detection + clone)
        r = self.bash(script)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual((incomplet / "custom/mon-plugin.zsh").read_text(), "mon plugin\n")
        self.assertFalse((self.home / "backup/.oh-my-zsh").exists())

    def test_clone_pret_avant_mise_de_cote_du_depot_local(self):
        debut = SOURCE.index("ZSH_DIR=")
        detection = SOURCE[debut:SOURCE.index("has_font()", debut)]
        clone = entre('    if [ ${#need[@]} -gt 0 ]; then', '    for f in .zshrc .p10k.zsh; do')
        incomplet = self.home / ".oh-my-zsh"
        subprocess.run(["git", "init", "-q", str(incomplet)], check=True)
        (incomplet / "custom").mkdir()
        (incomplet / "custom/mon-plugin.zsh").write_text("mon plugin\n")
        script = (PREAMBULE + 'BK="$HOME/backup"; mkdir -p "$BK"\n'
                  'ask() { return 0; }\n'
                  'avec_progres() { [ -f "$HOME/.oh-my-zsh/custom/mon-plugin.zsh" ] || return 1; '
                  'local cible="${@: -1}"; mkdir -p "$cible"; printf "clone prêt\\n" > "$cible/clone.txt"; }\n'
                  + detection + clone)
        r = self.bash(script)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual((incomplet / "clone.txt").read_text(), "clone prêt\n")
        self.assertEqual((self.home / "backup/.oh-my-zsh/custom/mon-plugin.zsh").read_text(), "mon plugin\n")
        self.assertFalse((self.home / "backup/.created").exists() and
                         ".oh-my-zsh" in (self.home / "backup/.created").read_text().splitlines())



class ArchiveNeovim(Base):
    def test_extraction_ratee_garde_la_version_precedente(self):
        bloc = entre('    if [ -n "$na" ] && have curl && NC_QID=neovim ask', '    if [ -z "$nv" ] || ! ver_ge')
        na = "nvim-linux-x86_64"
        ancien = self.home / ".local/opt" / na / "bin/nvim"
        ancien.parent.mkdir(parents=True)
        ancien.write_text("ancienne version\n")
        ancien.chmod(0o755)
        archive = self.r / "invalide.tar.gz"
        archive.write_text("pas une archive\n")
        script = (PREAMBULE + f'na="{na}"; url=test; ARCHIVE="{archive}"; nv="0.10.0"\n'
                  'ask() { return 0; }\n'
                  'curl() { local sortie=""; while [ "$#" -gt 0 ]; do '
                  'if [ "$1" = -o ]; then sortie="$2"; shift 2; else shift; fi; done; cp "$ARCHIVE" "$sortie"; }\n'
                  'nv_ver() { printf "0.10.0"; }\n' + bloc)
        r = self.bash(script)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual(ancien.read_text(), "ancienne version\n")

    def test_echec_bascule_apres_extraction_garde_binaire_precedent(self):
        bloc = entre('    if [ -n "$na" ] && have curl && NC_QID=neovim ask', '    if [ -z "$nv" ] || ! ver_ge')
        na = "nvim-linux-x86_64"
        ancien = self.home / ".local/opt" / na / "bin/nvim"
        ancien.parent.mkdir(parents=True)
        ancien.write_text("ancienne version\n")
        ancien.chmod(0o755)
        lien = self.home / ".local/bin/nvim"
        lien.parent.mkdir(parents=True)
        lien.symlink_to(ancien)
        livraison = self.r / na / "bin"
        livraison.mkdir(parents=True)
        nouveau = livraison / "nvim"
        nouveau.write_text("nouvelle version\n")
        nouveau.chmod(0o755)
        archive = self.r / "valide.tar.gz"
        subprocess.run(["tar", "-czf", str(archive), "-C", str(self.r), na], check=True)
        script = (PREAMBULE + f'na="{na}"; url=test; ARCHIVE="{archive}"; nv="0.10.0"\n'
                  'curl() { local sortie=""; while [ "$#" -gt 0 ]; do '
                  'if [ "$1" = -o ]; then sortie="$2"; shift 2; else shift; fi; done; cp "$ARCHIVE" "$sortie"; }\n'
                  'ask() { return 0; }\n'
                  'mv() { local src="${@: -2:1}" dest="${@: -1}"; '
                  'if [ "$dest" = "$HOME/.local/opt/$na" ] && [[ "$src" == */nvim-linux-x86_64 ]] '
                  '&& [[ "$src" != */.nvim-ancien-*/nvim-linux-x86_64 ]]; '
                  'then return 1; fi; command mv "$@"; }\n'
                  'nv_ver() { printf "0.10.0"; }\n' + bloc)
        r = self.bash(script)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual(ancien.read_text(), "ancienne version\n")
        self.assertEqual(lien.read_text(), "ancienne version\n")
        self.assertIn("Mise en service de Neovim impossible", r.stdout)
        self.assertFalse(list((self.home / ".local/opt").glob(".nvim-*")))


class CommitsEpingles(Base):
    FONCTION = entre("verifier_commit() {", "# Debian / Ubuntu : Quickshell n'est pas dans les dépôts")

    def test_les_deux_sources_sont_epinglees(self):
        self.assertRegex(SOURCE, r"(?m)^QS_COMMIT=[0-9a-f]{40}$")
        self.assertRegex(SOURCE, r"(?m)^SDDM_ASTRO_COMMIT=[0-9a-f]{40}$")
        # Quickshell : chaque clone est suivi de la vérification
        for m in re.finditer(r'git clone [^\n]*quickshell\.git "\$wd/qs"', SOURCE):
            self.assertIn('verifier_commit "$wd/qs" "$QS_COMMIT"', SOURCE[m.end():m.end() + 120])
        # sddm : récupéré par son empreinte, vérifié, et plus de « git clone --depth 1 » non épinglé
        self.assertIn('fetch -q --depth 1 origin "$SDDM_ASTRO_COMMIT"', SOURCE)
        self.assertIn('verifier_commit "$T" "$SDDM_ASTRO_COMMIT" sudo', SOURCE)
        self.assertNotIn("sudo git clone", SOURCE)
        # le compilateur n'est lancé qu'après les clones vérifiés
        i = SOURCE.index('verifier_commit "$wd/qs" "$QS_COMMIT"; }; } &&')
        self.assertLess(i, SOURCE.index('cmake -S "$wd/qs"'))

    def lance(self, vu, voulu, sudo=""):
        faux(self.bin, "git", 'if [ "$1" = -C ] && [ "$3" = rev-parse ]; then echo "$FAUX_SHA"; fi')
        faux(self.bin, "sudo", 'echo "sudo $*" >> "' + str(self.journal) + '"; exec "$@"')
        return self.bash(PREAMBULE + self.FONCTION + f'verifier_commit /faux "{voulu}" {sudo}', FAUX_SHA=vu)

    def test_commit_conforme_accepte(self):
        sha = "4f508be500dea6e5732cc3d50382a0048b17e7b1"
        self.assertEqual(self.lance(sha, sha).returncode, 0)
        self.assertEqual(self.lance(sha, sha, "sudo").returncode, 0)
        self.assertIn("sudo git -C /faux rev-parse HEAD", self.log())

    def test_commit_different_refuse(self):
        r = self.lance("0" * 40, "4f508be500dea6e5732cc3d50382a0048b17e7b1")
        self.assertEqual(r.returncode, 1)
        self.assertIn("Commit inattendu", r.stdout)
        self.assertIn("rien n'est compilé ni installé", r.stdout)

    def test_pas_de_commit_refuse(self):
        self.assertEqual(self.lance("", "4f508be500dea6e5732cc3d50382a0048b17e7b1").returncode, 1)


class EmpreinteDebian(Base):
    FONCTIONS = entre("NOCT_DEB_EMPREINTE=", "# Fedora (COPR) et openSUSE")
    BONNE = "C2A7E07FB3D746BDF2A245CD683B67D7BC99A9B7"

    def lance(self, sortie_gpg, contenu=b"\x99\x02\x0d"):
        faux(self.bin, "gpg", 'printf "%s" "$FAUX_GPG"')
        cle = self.r / "cle.gpg"
        cle.write_bytes(contenu)
        return self.bash(PREAMBULE + self.FONCTIONS + f'verifier_empreinte_cle "{cle}" "$NOCT_DEB_EMPREINTE"', FAUX_GPG=sortie_gpg)

    @staticmethod
    def cles(*fprs):
        # sortie « --with-colons » : une clé principale, sa sous-clé (qui a sa propre empreinte), puis l'identité
        return "".join(f"pub:-:4096:1:AAAA:1:2::-:::scSC::::::23::0:\nfpr:::::::::{f}:\nuid:-::::1::HASH::Nom::::::::::0:\n"
                       f"sub:-:4096:1:BBBB:1:2:::::s::::::23:\nfpr:::::::::{'E' * 40}:\n" for f in fprs)

    def test_la_bonne_empreinte_est_acceptee(self):
        r = self.lance(self.cles(self.BONNE))
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)

    def test_une_autre_empreinte_est_refusee(self):
        r = self.lance(self.cles("D" * 40))
        self.assertEqual(r.returncode, 1)
        self.assertIn("Empreinte de la clé du dépôt différente", r.stdout)
        self.assertIn(self.BONNE, r.stdout)
        self.assertIn("D" * 40, r.stdout)

    def test_la_sous_cle_ne_remplace_pas_la_cle_principale(self):
        # une sous-clé portant la bonne empreinte ne suffit pas : seule la clé principale compte
        sortie = f"pub:-:4096:1:AAAA:1:2::-:::scSC::::::23::0:\nfpr:::::::::{'D' * 40}:\nsub:-:4096:1:BBBB:1:2:::::s::::::23:\nfpr:::::::::{self.BONNE}:\n"
        self.assertEqual(self.lance(sortie).returncode, 1)

    def test_une_cle_en_plus_est_refusee(self):
        self.assertEqual(self.lance(self.cles(self.BONNE, "D" * 40)).returncode, 1)

    def test_aucune_cle_est_refusee(self):
        r = self.lance("")
        self.assertEqual(r.returncode, 1)
        self.assertIn("aucune", r.stdout)

    def test_cle_en_texte_refusee(self):
        # apt ne lit un .gpg qu'en binaire : une clé « -----BEGIN PGP » est refusée, même avec la bonne empreinte
        r = self.lance(self.cles(self.BONNE), b"-----BEGIN PGP PUBLIC KEY BLOCK-----\n")
        self.assertEqual(r.returncode, 1)

    def bloc(self):
        return SOURCE[SOURCE.index("empreinte attendue de la clé"):SOURCE.index("have noctalia || die")]

    def test_la_cle_est_verifiee_avant_toute_installation(self):
        bloc = self.bloc()
        self.assertLess(bloc.index("verifier_empreinte_cle"), bloc.index("sudo install -Dm0644"))
        self.assertLess(bloc.index("die "), bloc.index("sudo install -Dm0644"))
        # le fichier vérifié est celui qui est installé (pas un second téléchargement)
        self.assertIn('verifier_empreinte_cle "$kd/cle.gpg"', bloc)
        self.assertIn('sudo install -Dm0644 "$kd/cle.gpg" "$NOCT_DEB_CLE"', bloc)
        self.assertEqual(bloc.count("wget "), 1)
        self.assertRegex(SOURCE, r"(?m)^NOCT_DEB_EMPREINTE=[0-9A-F]{40}$")

    def test_aucun_paquet_de_cle_installe(self):
        # un .deb avec la bonne clé peut porter un postinst lancé en root par dpkg -i : il n'est ni téléchargé ni installé
        self.assertNotRegex(SOURCE, r"(?m)^[^#\n]*dpkg\s+(-i|--install)\b")
        self.assertNotIn("keyring.deb\"", SOURCE)
        self.assertNotIn("-O \"$kd/keyring.deb\"", SOURCE)
        self.assertNotIn("dpkg-deb -x", SOURCE)

    def test_fichier_de_source_ecrit_ici_jamais_telecharge(self):
        bloc = self.bloc()
        self.assertNotRegex(bloc, r"wget[^\n]*\.sources")
        self.assertNotIn("sudo wget", bloc)
        self.assertIn('source_noctalia "$suites" > "$kd/$src"', bloc)

    def test_fichier_de_source_strict(self):
        fn = entre("NOCT_DEB_EMPREINTE=", "# Fedora (COPR) et openSUSE")
        r = self.bash(PREAMBULE + fn + 'source_noctalia "trixie/ trixie-backports/"')
        self.assertEqual(r.returncode, 0, r.stderr)
        champs = dict(l.split(": ", 1) for l in r.stdout.strip().split("\n"))
        self.assertEqual(champs, {"Types": "deb", "URIs": "https://pkg.noctalia.dev/deb/", "Suites": "trixie/ trixie-backports/",
                                  "Architectures": "amd64", "Signed-By": "/usr/share/keyrings/nickh-archive-keyring.gpg"})
        self.assertNotIn("Trusted", r.stdout)
        self.assertNotIn("\n\n", r.stdout.strip())          # un seul paragraphe

    def test_suites_par_version(self):
        bloc = SOURCE[SOURCE.index('trixie) src=noctalia-trixie.sources'):SOURCE.index("[ -n \"$src\" ] || die")]
        self.assertIn('suites="trixie/ trixie-backports/"', bloc)
        self.assertIn('suites="resolute/ resolute-backports/"', bloc)
        self.assertIn('suites="unstable/"', bloc)


class DepotsTiers(Base):
    def test_annonce_avant_chaque_question(self):
        for question, motif in (("Activer ce dépôt et installer Hyprland", "dnf -y copr enable"),
                                ("Activer ce dépôt pour l'île dynamique", "dnf -y copr enable"),
                                ("Ajouter ce dépôt et installer Noctalia ?\" \"Add this repository and install Noctalia?\")\" o || die \"$(t \"Noctalia v5 est nécessaire : $NOCT_DOCS\" \"Noctalia v5 is required: $NOCT_DOCS\")\"\n        sudo zypper",
                                 "zypper --gpg-auto-import-keys")):
            i = SOURCE.index(question)
            avant = SOURCE[max(0, i - 400):i]
            self.assertIn("avertir_depot_tiers", avant, question)
            self.assertIn(motif, avant, question)

    def test_message_dit_la_cle_et_le_depot(self):
        fonction = entre("avertir_depot_tiers() {", "# Debian 13 (trixie) : Hyprland 0.55+")
        r = self.bash(PREAMBULE + fonction + 'avertir_depot_tiers "COPR exemple/depot" "dnf -y copr enable"')
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("COPR exemple/depot", r.stdout)
        self.assertIn("communautaire", r.stdout)
        self.assertIn("clé GPG sera importée automatiquement (dnf -y copr enable)", r.stdout)
        self.assertEqual(self.log(), "")                # rien n'est fait, seulement dit


if __name__ == "__main__":
    unittest.main()
