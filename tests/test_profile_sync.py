"""nc-profile-sync sur batterie : relevés de la barre Noctalia espacés (zz-batterie.toml, réglage BAT_RELEVES), section
[system.monitor] de zz-economie.toml en Économie, un seul config-reload par vrai changement, clavier lumineux ramené au
niveau 1 puis rendu au branchement (BAT_CLAVIER) ; nc-paquets.service attend le secteur.

Faux gdbus (profil voulu ; le flux D-Bus s'arrête aussitôt, le script fait un passage puis sort), hyprctl, noctalia,
brightnessctl, bluetoothctl et notify-send ; alimentation et clavier lumineux dans de faux dossiers /sys ; HOME et
XDG_RUNTIME_DIR temporaires.
"""
import os
import signal
from pathlib import Path
import subprocess
import tempfile
import time
import unittest

REPO = Path(__file__).resolve().parents[1]
SCRIPT = REPO / "home/.local/bin/nc-profile-sync"
UNITES = REPO / "home/.config/systemd/user"
BIN = REPO / "home/.local/bin"

FAUX = {
    # call … Get : le profil de NC_TEST_PROFIL ; monitor : rien (le flux se ferme, le script sort après un passage)
    "gdbus": 'case "$*" in *Properties.Set*) echo "gdbus $*" >> "$JOURNAL" ;; *Properties.Get*) echo "(<\'$NC_TEST_PROFIL\'>,)" ;; esac\nexit 0',
    "hyprctl": 'echo "hyprctl $*" >> "$JOURNAL"\nexit 0',
    "noctalia": 'echo "noctalia $*" >> "$JOURNAL"\nexit 0',
    # Le clavier lumineux : « set N » écrit vraiment dans le faux /sys (comme le vrai brightnessctl)
    "brightnessctl": 'echo "brightnessctl $*" >> "$JOURNAL"\n'
                     'case "$*" in *" get") echo 50 ;; *" max") echo 100 ;;\n'
                     '  *kbd_backlight*" set "*) for a; do n=$a; done; echo "$n" > "$NC_LEDS/test::kbd_backlight/brightness" ;; esac\nexit 0',
    "bluetoothctl": "exit 0",
    "notify-send": "exit 0",
    # sudo -n : NC_TEST_SUDO=refus imite l'absence de règle (« a password is required », code 1) ; sinon lance la commande
    "sudo": 'echo "sudo $*" >> "$JOURNAL"\n[ "$1" = -n ] || exit 9\n[ "${NC_TEST_SUDO:-}" = refus ] && { echo "sudo: a password is required" >&2; exit 1; }\nshift; exec "$@"',
}


class ProfileSync(unittest.TestCase):
    def setUp(self):
        d = tempfile.TemporaryDirectory(prefix="nc-profile-sync-")
        self.addCleanup(d.cleanup)
        self.home = Path(d.name)
        self.faux = self.home / "faux"
        self.faux.mkdir()
        for nom, corps in FAUX.items():
            f = self.faux / nom
            f.write_text("#!/bin/sh\n" + corps + "\n")
            f.chmod(0o755)
        (self.home / ".config/nc").mkdir(parents=True)
        (self.home / ".config/noctalia").mkdir(parents=True)
        self.reglages("")
        self.run_dir = self.home / "run"
        self.run_dir.mkdir(mode=0o700)
        self.journal = self.home / "journal"
        # Faux /sys : un chargeur et une batterie, un clavier lumineux au niveau 3
        self.alim = self.home / "sys/power_supply"
        for nom, contenu in (("AC", {"type": "Mains", "online": "1"}), ("BAT0", {"type": "Battery", "capacity": "80"})):
            (self.alim / nom).mkdir(parents=True)
            for k, v in contenu.items():
                (self.alim / nom / k).write_text(v + "\n")
        self.leds = self.home / "sys/leds"
        (self.leds / "test::kbd_backlight").mkdir(parents=True)
        self.clavier(3)
        self.batt = self.home / ".config/noctalia/zz-batterie.toml"
        self.eco = self.home / ".config/noctalia/zz-economie.toml"
        self.env_plus = {}
        # Faux assistant root : note sa sous-commande (le vrai est testé dans test_energie_root)
        a = self.home / "nc-energie-root"
        a.write_text('#!/bin/sh\necho "assistant $*" >> "$JOURNAL"\nexit 0\n')
        a.chmod(0o755)

    def reglages(self, texte):
        (self.home / ".config/nc/reglages.conf").write_text("LANGUE=fr\n" + texte)

    def secteur(self, branche):
        (self.alim / "AC/online").write_text("1\n" if branche else "0\n")

    def clavier(self, niveau=None):
        f = self.leds / "test::kbd_backlight/brightness"
        if niveau is not None:
            f.write_text(f"{niveau}\n")
        return int(f.read_text())

    def lancer(self, profil, config=None):
        self.journal.write_text("")
        env = dict(HOME=str(self.home), PATH=f"{self.faux}:/usr/bin:/bin", NC_LANGUE="fr", JOURNAL=str(self.journal),
                   XDG_RUNTIME_DIR=str(self.run_dir), XDG_CONFIG_HOME=str(config or self.home / ".config"),
                   NC_POWER_SUPPLY=str(self.alim), NC_LEDS=str(self.leds), NC_TEST_PROFIL=profil,
                   NC_ENERGIE_ROOT_CHEMIN=str(self.home / "nc-energie-root"), **self.env_plus)
        r = subprocess.run(["bash", str(SCRIPT)], env=env, capture_output=True, text=True, timeout=30,
                           stdin=subprocess.DEVNULL)
        self.assertIn("flux D-Bus interrompu", r.stdout, r.stdout + r.stderr)   # un passage, puis la fin du flux
        return r

    def rechargements(self):
        return self.journal.read_text().count("noctalia msg config-reload")

    def test_economie_auto_reessaie_apres_echec_du_profil(self):
        self.reglages("ECO_AUTO=20\n")
        self.secteur(False)
        (self.alim / "BAT0/capacity").write_text("15\n")
        for nom in ("noctalia", "gdbus"):
            outil = self.faux / nom
            original = outil.read_text()
            outil.write_text('#!/bin/sh\ncase "$*" in *power-set*|*Properties.Set*) exit 1 ;; esac\n' + original)
        self.lancer("balanced")
        marque = self.run_dir / "nc-eco-auto"
        self.assertFalse(marque.exists())
        self.assertIn('profil = "balanced"', (self.home / ".config/hypr/nc/profil.lua").read_text())
        profil = self.home / "profil-service"
        profil.write_text("balanced\n")
        self.env_plus = {"NC_TEST_FICHIER": str(profil)}
        (self.faux / "gdbus").write_text(
            '#!/bin/sh\n'
            'case "$*" in\n'
            '  *Properties.Set*) echo power-saver > "$NC_TEST_FICHIER" ;;\n'
            '  *Properties.Get*) echo "(<\'$(cat "$NC_TEST_FICHIER")\'>,)" ;;\n'
            'esac\nexit 0\n'
        )
        self.lancer("balanced")
        self.assertEqual(marque.read_text(), "balanced\n")
        self.assertIn('profil = "power-saver"', (self.home / ".config/hypr/nc/profil.lua").read_text())

    def test_reprise_sur_secteur_au_demarrage_et_jusqu_a_confirmation(self):
        marque = self.run_dir / "nc-eco-auto"
        marque.write_text("balanced\n")
        self.secteur(True)
        (self.faux / "gdbus").write_text(
            '#!/bin/sh\ncase "$*" in\n'
            '  *Properties.Set*) echo "$*" >> "$JOURNAL"; [ "$NC_TEST_REPRISE" = oui ] || exit 1\n'
            '    echo balanced > "$HOME/profil" ;;\n'
            '  *Properties.Get*) echo "(<\'$(cat "$HOME/profil")\'>,)" ;;\n'
            'esac\n'
        )
        (self.home / "profil").write_text("power-saver\n")
        for reprise, attendu in (("non", "power-saver"), ("oui", "balanced")):
            with self.subTest(reprise=reprise):
                self.env_plus = {"NC_TEST_REPRISE": reprise}
                self.lancer("power-saver")
                self.assertIn("Properties.Set", self.journal.read_text())
                self.assertEqual(marque.exists(), reprise == "non")
                self.assertIn(f'profil = "{attendu}"', (self.home / ".config/hypr/nc/profil.lua").read_text())

    def test_equilibre_sur_batterie_releves_espaces(self):
        self.secteur(False)
        self.lancer("balanced")
        texte = self.batt.read_text()
        self.assertIn("[system.monitor]", texte)
        for ligne in ("cpu_poll_seconds = 5.0", "memory_poll_seconds = 6.0", "network_poll_seconds = 6.0",
                      "disk_poll_seconds = 30.0", "gpu_poll_seconds = 0.0"):
            self.assertIn(ligne, texte)
        self.assertFalse(self.eco.exists())
        self.assertEqual(self.rechargements(), 1)
        # Même état au passage suivant : rien n'est réécrit, Noctalia n'est pas rechargée
        self.lancer("balanced")
        self.assertEqual(self.rechargements(), 0)
        # Branché : le fichier part, un rechargement
        self.secteur(True)
        self.lancer("balanced")
        self.assertFalse(self.batt.exists())
        self.assertEqual(self.rechargements(), 1)

    def test_config_derniere_ligne_sans_retour_et_blancs(self):
        """« HZ_ECO=60  \\r » en dernière ligne, sans \\n final (fichier édité sous Windows) : la valeur 60 est prise."""
        (self.home / ".config/nc-profile.conf").write_bytes(b"HZ_PERFORMANCE=  max \t\r\nHZ_ECO=60  \r")
        r = self.lancer("power-saver")
        sortie = (self.home / ".config/hypr/nc/profil.lua").read_text()
        self.assertIn('hz = "60"', sortie, r.stderr)
        (self.home / ".config/hypr/nc/profil.lua").unlink()
        self.lancer("performance")
        self.assertIn('hz = "max"', (self.home / ".config/hypr/nc/profil.lua").read_text())
        self.assertNotIn("valeur ignorée", r.stderr)

    def test_secteur_rien(self):
        self.lancer("balanced")
        self.assertFalse(self.batt.exists())
        self.assertFalse(self.eco.exists())
        self.assertEqual(self.rechargements(), 0)

    def test_performance_sur_batterie_rien(self):
        self.secteur(False)
        self.lancer("performance")
        self.assertFalse(self.batt.exists())
        self.assertEqual(self.clavier(), 3)

    def test_economie_section_monitor(self):
        self.lancer("power-saver")
        texte = self.eco.read_text()
        self.assertIn("[shell.animation]", texte)
        self.assertIn("[system.monitor]", texte)
        for ligne in ("cpu_poll_seconds = 10.0", "memory_poll_seconds = 10.0", "network_poll_seconds = 10.0",
                      "disk_poll_seconds = 60.0", "gpu_poll_seconds = 0.0"):
            self.assertIn(ligne, texte)
        self.assertFalse(self.batt.exists())                      # sur secteur
        # Économie sur batterie : les deux fichiers (zz-economie gagne, ordre alphabétique), un seul rechargement
        self.eco.unlink()
        self.secteur(False)
        self.lancer("power-saver")
        self.assertTrue(self.eco.exists())
        self.assertTrue(self.batt.exists())
        self.assertLess("zz-batterie.toml", "zz-economie.toml")
        self.assertEqual(self.rechargements(), 1)

    def test_dossier_de_noctalia_suit_xdg_config_home(self):
        # Noctalia lit $XDG_CONFIG_HOME/noctalia (sans NOCTALIA_CONFIG_HOME) : zz-economie.toml doit y être, sinon
        # le profil Économie ne fait rien
        ailleurs = self.home / "config-ailleurs"
        (ailleurs / "noctalia").mkdir(parents=True)
        self.secteur(False)
        self.lancer("power-saver", config=ailleurs)
        self.assertTrue((ailleurs / "noctalia/zz-economie.toml").exists())
        self.assertFalse(self.eco.exists())

    def test_releves_non(self):
        self.reglages("BAT_RELEVES=non\n")
        self.secteur(False)
        self.lancer("balanced")
        self.assertFalse(self.batt.exists())

    def test_clavier_batterie_puis_branchement(self):
        self.secteur(False)
        self.lancer("balanced")
        self.assertEqual(self.clavier(), 1)
        self.secteur(True)
        self.lancer("balanced")
        self.assertEqual(self.clavier(), 3)
        self.assertFalse((self.run_dir / "nc-kbd-saved").exists())

    def test_clavier_deja_bas_ou_reglage_non(self):
        self.clavier(1)
        self.secteur(False)
        self.lancer("balanced")
        self.assertEqual(self.clavier(), 1)
        self.assertNotIn("kbd_backlight", self.journal.read_text())   # rien à faire, rien n'est touché
        self.clavier(2)
        self.reglages("BAT_CLAVIER=non\n")
        self.lancer("balanced")
        self.assertEqual(self.clavier(), 2)

    def test_clavier_restauration_ratee_puis_reessayee(self):
        self.secteur(False)
        self.lancer("balanced")
        bon = (self.faux / "brightnessctl").read_text()
        (self.faux / "brightnessctl").write_text("#!/bin/sh\nexit 1\n")
        self.secteur(True)
        self.lancer("balanced")
        self.assertEqual((self.run_dir / "nc-kbd-saved").read_text().strip(), "3", "le niveau d'avant reste à remettre")
        (self.faux / "brightnessctl").write_text(bon)
        self.lancer("balanced")
        self.assertEqual(self.clavier(), 3)
        self.assertFalse((self.run_dir / "nc-kbd-saved").exists())

    def test_economie_auto_sur_le_total_des_batteries(self):
        self.reglages("ECO_AUTO=20\n")
        self.secteur(False)
        bat1 = self.alim / "BAT1"
        bat1.mkdir()
        for f, v in ((self.alim / "BAT0/capacity", 8), (self.alim / "BAT0/energy_full", 20000000), (bat1 / "type", "Battery"),
                     (bat1 / "capacity", 90), (bat1 / "energy_full", 60000000)):
            f.write_text(f"{v}\n")
        self.lancer("balanced")
        self.assertNotIn("Properties.Set", self.journal.read_text(), "70 % en tout : pas d'Économie")
        (bat1 / "capacity").write_text("20\n")                 # (8 × 20 + 20 × 60) / 80 = 17 %
        self.lancer("balanced")
        self.assertIn("Properties.Set", self.journal.read_text())

    def test_clavier_economie_eteint(self):
        self.lancer("power-saver")
        self.assertEqual(self.clavier(), 0)
        self.lancer("balanced")
        self.assertEqual(self.clavier(), 3)

    def test_economie_auto_noctalia_ok_sans_changement_refuse(self):
        self.reglages("ECO_AUTO=90\n")
        self.secteur(False)
        profil = self.home / "profil-service"
        profil.write_text("balanced\n")
        self.env_plus = {"NC_TEST_FICHIER": str(profil)}
        for code in (0, 1):
            with self.subTest(code=code):
                (self.faux / "gdbus").write_text(
                    '#!/bin/sh\n'
                    'echo "gdbus $*" >> "$JOURNAL"\n'
                    'case "$*" in\n'
                    '  *Properties.Get*) echo "(<\'$(cat "$NC_TEST_FICHIER")\'>,)" ;;\n'
                    f'  *Properties.Set*) exit {code} ;;\n'
                    'esac\nexit 0\n'
                )
                r = self.lancer("balanced")
                journal = self.journal.read_text()
                self.assertIn("Properties.Set", journal)
                self.assertNotIn("powerprofilesctl", journal)
                self.assertNotIn("noctalia msg power-set", journal)
                self.assertNotIn("profil automatique", r.stdout)
                self.assertFalse((self.run_dir / "nc-eco-auto").exists())
                self.assertIn('profil = "balanced"', (self.home / ".config/hypr/nc/profil.lua").read_text())
                self.assertFalse(self.eco.exists())

    def test_economie_auto_confirmee_apres_latence(self):
        self.reglages("ECO_AUTO=90\n")
        self.secteur(False)
        profil = self.home / "profil-service"
        profil.write_text("balanced\n")
        lectures = self.home / "lectures"
        lectures.write_text("0\n")
        (self.faux / "gdbus").write_text(
            '#!/bin/sh\n'
            'echo "gdbus $*" >> "$JOURNAL"\n'
            'case "$*" in\n'
            '  *Properties.Set*) echo power-saver > "$NC_TEST_ATTENTE"; exit 0 ;;\n'
            '  *Properties.Get*) n=$(cat "$NC_TEST_LECTURES"); n=$((n + 1)); echo "$n" > "$NC_TEST_LECTURES";\n'
            '    [ "$n" -ge 3 ] && cat "$NC_TEST_ATTENTE" > "$NC_TEST_FICHIER";\n'
            '    echo "(<\'$(cat "$NC_TEST_FICHIER")\'>,)" ;;\n'
            'esac\nexit 0\n'
        )
        self.env_plus = {"NC_TEST_FICHIER": str(profil), "NC_TEST_LECTURES": str(lectures),
                         "NC_TEST_ATTENTE": str(self.home / "attente")}
        r = self.lancer("balanced")
        self.assertIn("profil automatique : power-saver", r.stdout)
        self.assertEqual((self.run_dir / "nc-eco-auto").read_text().strip(), "balanced")
        self.assertIn('profil = "power-saver"', (self.home / ".config/hypr/nc/profil.lua").read_text())
        self.assertTrue(self.eco.exists())

    def service_ouvert(self, secours, initial="balanced"):
        """Lance le service avec un flux D-Bus qui reste ouvert sans événement ; le profil se lit dans un fichier."""
        profil = self.home / "profil-voulu"
        profil.write_text(initial + "\n")
        # Chaque faux moniteur note son pid : le nettoyage les ferme pour que le service finisse de lui-même (fin du flux).
        # Un moniteur lancé après la demande d'arrêt (marqueur « arret », vu après avoir publié son pid) sort tout seul.
        (self.faux / "gdbus").write_text("#!/bin/sh\ncase \"$*\" in *Properties.Get*) echo \"(<'$(cat \"$NC_TEST_FICHIER\")'>,)\" ;;\n"
                                         '*Properties.Set*) echo "reprise" >> "$JOURNAL"; [ -e "$HOME/reprise-ok" ] || exit 1\n'
                                         '  echo balanced > "$NC_TEST_FICHIER" ;;\n'
                                         "*monitor*) echo $$ >> \"$NC_TEST_MONITEURS\"; [ -e \"$NC_TEST_MONITEURS.arret\" ] && exit 0\n"
                                         "  exec sleep 20 ;; esac\nexit 0\n")
        self.journal.write_text("")
        env = dict(HOME=str(self.home), PATH=f"{self.faux}:/usr/bin:/bin", NC_LANGUE="fr", JOURNAL=str(self.journal),
                   XDG_RUNTIME_DIR=str(self.run_dir), XDG_CONFIG_HOME=str(self.home / ".config"),
                   NC_POWER_SUPPLY=str(self.alim), NC_LEDS=str(self.leds), NC_TEST_FICHIER=str(profil),
                   NC_SYNC_SECOURS=str(secours), NC_SYNC_VEILLE=str(secours), NC_TEST_MONITEURS=str(self.home / "moniteurs"))
        p = subprocess.Popen(["bash", str(SCRIPT)], env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                             stdin=subprocess.DEVNULL, start_new_session=True)
        self.addCleanup(self.arreter, p, self.home / "moniteurs")
        return p, profil

    def arreter(self, p, moniteurs):
        """Ferme les deux faux moniteurs : le flux D-Bus finit, le service sort (« flux D-Bus interrompu ») après son
        passage en cours, et chaque shell récolte ses enfants. Un enfant encore vivant écrivait dans le dossier
        temporaire pendant son effacement (« Directory not empty »). SIGKILL au groupe seulement en secours."""
        # Marqueur d'abord, liste ensuite : un moniteur est soit dans la liste (fermé ici), soit voit le marqueur
        moniteurs.with_suffix(".arret").touch()
        for pid in (moniteurs.read_text().split() if moniteurs.exists() else ()):
            try:
                os.kill(int(pid), signal.SIGTERM)
            except ProcessLookupError:
                pass
        try:
            p.wait(timeout=10)
        except subprocess.TimeoutExpired:
            os.killpg(p.pid, signal.SIGKILL)
            p.wait()
            self.fail("nc-profile-sync ne s'est pas arrêté à la fin de son flux D-Bus")

    def passages(self):
        return self.journal.read_text().count("hyprctl monitors")

    def test_reveil_de_secours_rien_ne_change_rien_n_est_applique(self):
        self.service_ouvert(1)
        time.sleep(4.5)                                   # plusieurs réveils de secours (1 s), rien de changé
        self.assertEqual(self.passages(), 1, self.journal.read_text())

    def test_reveil_de_secours_profil_change_applique(self):
        _, profil = self.service_ouvert(1)
        time.sleep(1.5)
        profil.write_text("power-saver\n")
        # Attendre le contenu, pas le compte des passages : « hyprctl monitors » est appelé au début du passage, avant
        # l'écriture de profil.lua (nc-profile-sync), qu'on lisait parfois trop tôt
        sortie = self.home / ".config/hypr/nc/profil.lua"
        lire = lambda: sortie.read_text() if sortie.exists() else ""
        fin = time.time() + 6
        while time.time() < fin and 'profil = "power-saver"' not in lire():
            time.sleep(0.2)
        self.assertGreaterEqual(self.passages(), 2, self.journal.read_text())
        self.assertIn('profil = "power-saver"', lire())

    def attendre(self, condition):
        fin = time.monotonic() + 6
        while not condition() and time.monotonic() < fin:
            time.sleep(0.1)
        self.assertTrue(condition(), self.journal.read_text())

    def test_profil_choisi_pendant_la_reprise_est_garde(self):
        marque = self.run_dir / "nc-eco-auto"
        marque.write_text("balanced\n")
        _, profil = self.service_ouvert(1, initial="power-saver")
        self.attendre(lambda: "reprise" in self.journal.read_text())
        profil.write_text("performance\n")          # choisi à la main pendant que la reprise est refusée
        self.attendre(lambda: not marque.exists())
        (self.home / "reprise-ok").touch()
        time.sleep(1.5)
        self.assertEqual(profil.read_text().strip(), "performance")

    def test_reprise_au_demarrage_selon_le_profil_lu(self):
        marque = self.run_dir / "nc-eco-auto"
        for lu, garde in (("performance", False), ("", True)):     # déjà un autre profil ; profil illisible
            with self.subTest(lu=lu):
                marque.write_text("balanced\n")
                _, profil = self.service_ouvert(1, initial=lu)
                self.attendre(lambda: marque.exists() == garde)
                time.sleep(1.5)
                self.assertEqual(marque.exists(), garde)
                self.assertEqual(profil.read_text().strip(), lu)
                self.assertNotIn("reprise", self.journal.read_text())

    def test_reveil_de_secours_reessaie_les_restaurations_sans_evenement(self):
        marque_eco = self.run_dir / "nc-eco-auto"
        marque_bt = self.run_dir / "nc-bt-off"
        marque_eco.write_text("balanced\n")
        marque_bt.touch()
        (self.faux / "bluetoothctl").write_text(
            '#!/bin/sh\ncase "$*" in\n'
            '  show) if [ -e "$HOME/bt-allume" ]; then echo "Powered: yes"; else echo "Powered: no"; fi ;;\n'
            '  "power on") echo "rallumage" >> "$JOURNAL"; [ -e "$HOME/bt-ok" ] || exit 1; touch "$HOME/bt-allume" ;;\n'
            'esac\n'
        )

        _, profil = self.service_ouvert(1, initial="power-saver")
        self.attendre(lambda: "reprise" in self.journal.read_text())
        self.assertTrue(marque_eco.exists())
        (self.home / "reprise-ok").touch()
        self.attendre(lambda: not marque_eco.exists() and "rallumage" in self.journal.read_text())
        self.assertEqual(profil.read_text().strip(), "balanced")
        self.assertTrue(marque_bt.exists())
        (self.home / "bt-ok").touch()
        self.attendre(lambda: not marque_bt.exists())

    def test_bluetooth_arrete_ne_bloque_pas(self):
        # bluetooth.service arrêté : « bluetoothctl show » attend sans fin ; le passage doit quand même finir
        (self.faux / "bluetoothctl").write_text('#!/bin/sh\necho "bluetoothctl $*" >> "$JOURNAL"\nexec sleep 600\n')
        debut = time.time()
        self.lancer("power-saver")
        self.assertLess(time.time() - debut, 20)
        self.assertIn('profil = "power-saver"', (self.home / ".config/hypr/nc/profil.lua").read_text())
        self.assertIn("bluetoothctl show", self.journal.read_text())

    def test_bluetooth_coupe_seulement_si_la_liste_est_vide_et_confirmee(self):
        (self.faux / "bluetoothctl").write_text(
            '#!/bin/sh\necho "bluetoothctl $*" >> "$JOURNAL"\n'
            'case "$*" in\n'
            '  show) echo "  Powered: yes" ;;\n'
            '  "devices Connected") printf "%s" "$NC_TEST_APPAREILS"; exit "$NC_TEST_CODE" ;;\n'
            'esac\n'
        )
        for code, appareils, coupe in (("124", "", False), ("1", "", False),
                                        ("0", "Device clavier", False), ("0", "", True)):
            with self.subTest(code=code, appareils=appareils):
                (self.run_dir / "nc-bt-off").unlink(missing_ok=True)
                self.env_plus = {"NC_TEST_CODE": code, "NC_TEST_APPAREILS": appareils}
                self.lancer("power-saver")
                self.assertEqual("bluetoothctl power off" in self.journal.read_text(), coupe)
                self.assertEqual((self.run_dir / "nc-bt-off").exists(), coupe)

    def test_bluetooth_garde_la_marque_jusqu_a_la_confirmation_du_rallumage(self):
        marque = self.run_dir / "nc-bt-off"
        marque.touch()
        (self.faux / "bluetoothctl").write_text(
            '#!/bin/sh\necho "bluetoothctl $*" >> "$JOURNAL"\n'
            'case "$*" in\n'
            '  show) echo "  Powered: $(cat "$HOME/bluetooth")" ;;\n'
            '  "power on") [ "$NC_TEST_CODE" = 0 ] || exit 1; echo "$NC_TEST_ALLUME" > "$HOME/bluetooth" ;;\n'
            'esac\n'
        )
        for code, allume in (("1", "no"), ("0", "no"), ("0", "yes")):
            with self.subTest(code=code, allume=allume):
                (self.home / "bluetooth").write_text("no\n")
                self.env_plus = {"NC_TEST_CODE": code, "NC_TEST_ALLUME": allume}
                self.lancer("balanced")
                self.assertIn("bluetoothctl power on", self.journal.read_text())
                self.assertEqual(marque.exists(), allume == "no")

    # Carte Ethernet : veille permise en Économie seulement (eth-pm on), jamais ailleurs (eth-pm off) ; dès le premier
    # passage ; une fois par changement ; sans règle sudo, ni message ni nouvel essai.
    def appels(self):
        return [l for l in self.journal.read_text().splitlines() if l.startswith(("assistant", "sudo"))]

    def test_demarrage_deja_en_economie(self):
        r = self.lancer("power-saver")
        self.assertEqual(self.appels(), [f"sudo -n {self.home}/nc-energie-root eth-pm on", "assistant eth-pm on"], r.stderr)

    def test_equilibre_et_performance_jamais_en_veille(self):
        for profil in ("balanced", "performance"):
            self.lancer(profil)
            self.assertIn("assistant eth-pm off", self.appels(), profil)

    def test_sans_regle_sudo_silencieux_un_seul_essai(self):
        self.env_plus = {"NC_TEST_SUDO": "refus"}
        r = self.lancer("power-saver")
        self.assertEqual(self.appels(), [f"sudo -n {self.home}/nc-energie-root eth-pm on"], "un seul essai")
        self.assertNotIn("password", r.stdout + r.stderr)
        self.assertNotIn("eth", r.stdout + r.stderr)

    def test_sans_assistant_rien(self):
        (self.home / "nc-energie-root").unlink()
        r = self.lancer("power-saver")
        self.assertEqual(self.appels(), [])
        self.assertNotIn("eth", r.stdout + r.stderr)

    def test_une_seule_fois_par_changement(self):
        # Deux passages dans le même processus (le second sans changement de profil) : un seul appel
        source = SCRIPT.read_text()
        m = source.split("rm -f \"$GPU_STATE\" \"$RTX_GUET\"\napply\n", 1)
        self.assertEqual(len(m), 2, "le premier passage a bougé")
        (self.home / "nc-gpu-regle").symlink_to(BIN / "nc-gpu-regle")   # cherché à côté du script
        script = self.home / "deux-passages"
        # Économie deux fois (un seul appel), puis Équilibré dans le même processus : « off »
        script.write_text(m[0] + "apply\napply\nexport NC_TEST_PROFIL=balanced\napply\n")
        self.journal.write_text("")
        env = dict(HOME=str(self.home), PATH=f"{self.faux}:/usr/bin:/bin", NC_LANGUE="fr", JOURNAL=str(self.journal),
                   XDG_RUNTIME_DIR=str(self.run_dir), XDG_CONFIG_HOME=str(self.home / ".config"),
                   NC_POWER_SUPPLY=str(self.alim), NC_LEDS=str(self.leds), NC_TEST_PROFIL="power-saver",
                   NC_ENERGIE_ROOT_CHEMIN=str(self.home / "nc-energie-root"))
        r = subprocess.run(["bash", str(script)], env=env, capture_output=True, text=True, timeout=30, stdin=subprocess.DEVNULL)
        self.assertEqual([l for l in self.appels() if l.startswith("assistant")], ["assistant eth-pm on", "assistant eth-pm off"],
                         r.stderr)


class Paquets(unittest.TestCase):
    def test_paquets_decide_lui_meme_du_secteur(self):
        # Une condition dans l'unité empêcherait la cadence batterie (3 h) que nc-paquets calcule lui-même ;
        # network-online.target n'existe pas dans le gestionnaire utilisateur
        unite = (UNITES / "nc-paquets.service").read_text()
        for ligne in unite.splitlines():
            if not ligne.lstrip().startswith("#"):
                self.assertNotIn("ConditionACPower", ligne)
                self.assertNotIn("network-online", ligne)
        self.assertIn("-p ConditionACPower=true", (BIN / "nc-paquets").read_text())
        self.assertIn("AccuracySec=10min", (UNITES / "nc-maj-verif.timer").read_text())
        self.assertIn("AccuracySec=1min", (UNITES / "nc-alertes.timer").read_text())
        # La vérification des nouvelles versions de la config, elle, passe aussi sur batterie
        self.assertNotIn("ConditionACPower", (UNITES / "nc-maj-verif.service").read_text())


if __name__ == "__main__":
    unittest.main()
