"""install.sh et nc-maj, services de la session : une mise à jour ne rallume pas ce que la personne a coupé, --restore rend
l'ancienne barre et les anciennes notifications, Ctrl+C à une question facultative ne défait pas la mise à jour.

Vrais install.sh et nc-maj de bout en bout (banc de test_restore_origine), faux systemctl qui garde l'état de chaque unité.
"""
import subprocess
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from test_install_nixos import Banc, outil  # noqa: E402
import test_restore_origine as origine  # noqa: E402

UNITES = ".config/systemd/user/"
SYSTEMCTL = r'''
[ "$1" != --user ] || shift
echo "$*" >> "$E/journal"
verbe=$1; shift; now=0; unites=""
for a in "$@"; do case "$a" in --now) now=1 ;; --quiet) exec >/dev/null ;; -*) ;; *) unites="$unites $a" ;; esac; done
etat() { if [ -e "$E/masked/$1" ]; then echo masked; elif [ -e "$E/enabled/$1" ]; then echo enabled; else echo disabled; fi; }
case "$verbe" in
  list-unit-files)
    for f in "$HOME"/.config/systemd/user/*.* "$E"/fournies/*; do
      u="${f##*/}"; [ -f "$f" ] || continue
      if [ -z "$unites" ] || [ "$unites" = " $u" ]; then echo "$u $(etat "$u") enabled"; fi
    done ;;
  is-enabled) etat $unites; [ "$(etat $unites)" = enabled ]; exit $? ;;
  is-active) if [ -e "$E/active/${unites# }" ]; then echo active; exit 0; else echo inactive; exit 3; fi ;;
  *) for u in $unites; do
       case "$verbe" in
         enable) : > "$E/enabled/$u"; [ $now = 0 ] || : > "$E/active/$u" ;;
         disable) rm -f "$E/enabled/$u"; [ $now = 0 ] || rm -f "$E/active/$u" ;;
         mask) : > "$E/masked/$u"; [ $now = 0 ] || rm -f "$E/active/$u" ;;
         unmask) rm -f "$E/masked/$u" ;;
         start|restart) : > "$E/active/$u" ;;
         stop) rm -f "$E/active/$u" ;;
       esac
     done ;;
esac
exit 0'''


class Services(origine.Depot):
    FAMILLE = "nixos"       # aucune étape du système ; les services sont les mêmes partout

    def setUp(self):
        super().setUp()
        self.etat = self.b.d / "systemd"
        for d in ("enabled", "active", "masked", "fournies"):
            (self.etat / d).mkdir(parents=True)
        (self.etat / "active/graphical-session.target").touch()
        self.fournie("hypridle.service")
        self.ecrire(self.home / ".config/nc/reglages.conf", "LANGUE=fr\n")        # pas les choix de la première installation
        outil(self.b.bin, "systemctl", f'E="{self.etat}"\n' + SYSTEMCTL)

    def fournie(self, unite, activee=False):
        (self.etat / "fournies" / unite).touch()
        if activee:
            (self.etat / "enabled" / unite).touch()

    def liste(self, dossier):
        return {p.name for p in (self.etat / dossier).iterdir()}

    def systemctl(self, *a):
        subprocess.run([str(self.b.bin / "systemctl"), "--user", *a], env=self.b.env(), check=True, timeout=20)

    @staticmethod
    def oui(question):
        return "n" if "assistant distant" in question else "o"

    def installer(self):
        return self.lance("--no-system", tty=self.oui)

    def maj(self, *a, **k):
        return super().maj(*(a or ("--no-system",)), **{"tty": self.oui, **k})

    def test_une_mise_a_jour_garde_les_services_coupes(self):
        nouvelle = "nc-paquets.timer"
        contenu = (self.amont / "home" / UNITES / nouvelle).read_text()
        self.publier("Sans la minuterie", **{UNITES + nouvelle: None})
        self.git("pull", "-q", "--ff-only", dans=self.depot)
        self.installer()
        attendues = {"noctalia.service", "nc-pouls.service", "nc-profile-sync.service", "nc-theme-sync.path", "nc-alertes.timer",
                     "hypridle.service"}
        self.assertLessEqual(attendues, self.liste("enabled"))
        self.assertLessEqual(attendues, self.liste("active"))

        coupees = {"nc-alertes.timer", "nc-theme-sync.path", "nc-pouls.service", "hypridle.service"}
        self.systemctl("disable", "--now", *coupees)
        self.systemctl("stop", "nc-ecran-externe.service")          # arrêtée d'elle-même, toujours activée
        self.publier("Minuterie et kitty", **{UNITES + nouvelle: contenu, origine.KITTY: "# version 2\n"})
        (self.etat / "journal").unlink()
        self.maj()
        self.assertEqual((self.home / origine.KITTY).read_text(), "# version 2\n")
        self.assertEqual(self.liste("enabled") & coupees, set())
        self.assertEqual(self.liste("active") & (coupees | {"nc-ecran-externe.service"}), set())
        self.assertIn(nouvelle, self.liste("enabled") & self.liste("active"))
        self.assertLessEqual(attendues - coupees, self.liste("active"))
        self.assertRegex((self.etat / "journal").read_text(), r"(?m)^restart .*\bnoctalia\.service nc-profile-sync\.service\b")

    def test_unites_jamais_activees_activees_par_la_mise_a_jour(self):
        """Installée par SSH, sans session : la première mise à jour faite dans la session active tout."""
        (self.b.bin / "systemctl").rename(self.b.d / "systemctl")
        self.assertIn("nc-alertes.timer", self.installer(), "la commande donnée active aussi les minuteries")
        (self.b.d / "systemctl").rename(self.b.bin / "systemctl")
        self.publier("Kitty", **{origine.KITTY: "# version 2\n"})
        self.maj()
        self.assertLessEqual({"noctalia.service", "nc-pouls.service", "nc-alertes.timer", "hypridle.service"}, self.liste("enabled"))

    def test_ctrl_c_a_une_question_facultative_garde_la_mise_a_jour(self):
        self.installer()
        self.publier("Kitty", **{origine.KITTY: "# version 2\n"})
        tete = self.git("rev-parse", "HEAD")
        sortie = self.maj(tty=lambda q: "\x03" if "assistant distant" in q else "o", code=130)
        self.assertEqual((self.home / origine.KITTY).read_text(), "# version 2\n")
        self.assertEqual((self.home / ".config/nc/version-installee").read_text().strip(), tete)
        self.assertFalse((self.home / ".config/nc/installation-en-cours").exists())
        self.assertIn("Le bureau est en place", sortie)
        self.assertNotIn("Arrêt imprévu", sortie)
        # La suivante termine normalement, et le retour à la version d'avant reste possible
        self.maj()
        self.assertEqual(self.git("rev-parse", "HEAD", dans=self.depot), tete)

    def test_ctrl_c_avant_la_fin_le_dit(self):
        self.installer()
        self.publier("Kitty", **{origine.KITTY: "# version 2\n"})
        avant = (self.home / origine.KITTY).read_text()
        outil(self.b.bin, "gsettings", 'kill -INT "$PPID"; sleep 1')
        sortie = self.maj(code=130)
        self.assertEqual((self.home / origine.KITTY).read_text(), avant)
        self.assertIn("Mise à jour annulée : tes fichiers sont ceux d'avant.", sortie)

    def test_restore_rend_l_ancienne_barre_et_les_notifications(self):
        self.fournie("waybar.service", activee=True)
        self.fournie("dunst.service")
        self.installer()
        self.assertEqual(self.liste("masked"), {"waybar.service", "dunst.service"})
        self.lance("--restore", "--origine")
        self.assertEqual(self.liste("masked"), set())
        self.assertIn("waybar.service", self.liste("enabled"))


class ArretsMuets(unittest.TestCase):
    def banc(self, **k):
        b = Banc(**k)
        self.addCleanup(b.fin)
        return b

    def test_xdg_mime_en_echec_n_arrete_rien(self):
        b = self.banc()
        outil(b.bin, "find", 'case "$*" in *org.gnome.Nautilus.desktop*) echo x ;; *) exec /usr/bin/env -i PATH=/usr/bin:/bin find "$@" ;; esac')
        outil(b.bin, "xdg-mime", "exit 4")
        r = b.lance("--files-only", tty="o")
        self.assertEqual(r.returncode, 0, r.stdout)
        self.assertIn("Terminé", r.stdout)

    def test_arret_imprevu_dit_la_commande(self):
        b = self.banc()
        copie = b.d / "copie"
        copie.mkdir()
        for nom in ("home", "installeur", "plugins", "system"):
            (copie / nom).symlink_to(origine.REPO / nom)
        source = (origine.REPO / "install.sh").read_text()
        repere = "# Barre latérale de Nautilus"
        self.assertEqual(source.count(repere), 1)
        (copie / "install.sh").write_text(source.replace(repere, "commande_absente argument\n" + repere))
        r = b.lance("--files-only", tty="o", script=copie / "install.sh")
        self.assertEqual(r.returncode, 127, r.stdout)
        self.assertIn("Arrêt imprévu (code 127)", r.stdout)
        self.assertIn("commande_absente argument", r.stdout)

    def test_arch_paquet_necessaire_refuse_par_pacman(self):
        b = self.banc(famille="arch")
        outil(b.bin, "pacman", 'case "$1" in -S*i*) exit 0 ;; *) exit 1 ;; esac')
        outil(b.bin, "sudo", '[ "$1" != -n ] || shift; exec "$@"')
        r = b.lance("--no-system", tty="o")
        self.assertEqual(r.returncode, 1, r.stdout)
        self.assertIn("Paquets nécessaires non installés", r.stdout)
        self.assertNotIn("Arrêt imprévu", r.stdout)
        self.assertFalse((b.home / ".config/hypr").exists(), "rien n'est copié")


if __name__ == "__main__":
    unittest.main()
