"""Audit E4 : nc-ecran-externe nomme la bonne carte (session sur la NVIDIA seule = prise de la carte intégrée, sans le
bouton « both »), et nc-couvercle ne tue qu'un pid qui est bien le sien. Tout dans un HOME et un faux /sys temporaires."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
import unittest.mock

REPO = Path(__file__).resolve().parents[1]
BIN = REPO / "home/.local/bin"


def debut(pid):
    return Path(f"/proc/{pid}/stat").read_text().rsplit(") ", 1)[1].split()[19]


class Banc:
    def __init__(self):
        self._tmp = tempfile.TemporaryDirectory(prefix="nc-e4-")
        self.d = Path(self._tmp.name)
        self.home = self.d / "home"
        (self.home / ".local/bin").mkdir(parents=True)
        for n in ("nc-langue", "nc-pid", "nc-ecran", "nc-ecran-externe", "nc-couvercle"):
            shutil.copy(BIN / n, self.home / ".local/bin" / n)
        self.run = self.d / "run"
        self.run.mkdir()
        self.sys = self.d / "sys"
        self.journal = self.d / "journal"
        self.journal.touch()
        faux = self.d / "faux"
        faux.mkdir()
        for n in ("notify-send", "hyprctl", "loginctl"):
            f = faux / n
            f.write_text(f'#!/bin/sh\nprintf "%s\\n" "{n} $*" >> {self.journal}\nexit 0\n')
            f.chmod(0o755)
        self.env = dict(os.environ, HOME=str(self.home), XDG_RUNTIME_DIR=str(self.run), NC_LANGUE="fr",
                        NC_SYSFS=str(self.sys), PATH=f"{faux}:{os.environ['PATH']}")
        self.env.pop("AQ_DRM_DEVICES", None)

    def carte(self, nom, vendeur, connecteurs=()):
        c = self.sys / "class/drm" / nom
        (c / "device").mkdir(parents=True)
        (c / "device/vendor").write_text(vendeur + "\n")
        for k, etat in connecteurs:
            (self.sys / "class/drm" / f"{nom}-{k}").mkdir(parents=True)
            (self.sys / "class/drm" / f"{nom}-{k}/status").write_text(etat + "\n")

    def appels(self):
        return self.journal.read_text()

    def fermer(self):
        self._tmp.cleanup()


class EcranExterne(unittest.TestCase):
    def lancer(self, banc, aq, cartes_changees):
        flux = banc.d / "flux"
        flux.write_text("".join(f"UDEV  [1.0] change   /devices/pci0000:00/0000:00:02.0/drm/{c} (drm)\n" for c in cartes_changees))
        env = dict(banc.env, AQ_DRM_DEVICES=aq, NC_ECRAN_FLUX=str(flux))
        return subprocess.run(["bash", str(banc.home / ".local/bin/nc-ecran-externe")], env=env, timeout=30,
                              capture_output=True, text=True)

    def test_dediee_ecran_sur_la_carte_integree(self):
        b = Banc(); self.addCleanup(b.fermer)
        b.carte("card1", "0x10de", [("eDP-1", "connected")])
        b.carte("card0", "0x8086", [("HDMI-A-1", "connected")])
        r = self.lancer(b, "/dev/dri/card1", ["card0"])
        self.assertEqual(r.returncode, 0, r.stderr)
        a = b.appels()
        self.assertIn("Écran branché sur la carte intégrée", a)
        self.assertNotIn("Écran branché sur la carte NVIDIA", a)
        self.assertIn("--action=session=", a)
        self.assertNotIn("--action=toujours", a)

    def test_hybride_garde_le_comportement(self):
        b = Banc(); self.addCleanup(b.fermer)
        b.carte("card0", "0x8086", [("eDP-1", "connected")])
        b.carte("card1", "0x10de", [("HDMI-A-1", "connected")])
        r = self.lancer(b, "/dev/dri/card0", ["card1"])
        self.assertEqual(r.returncode, 0, r.stderr)
        a = b.appels()
        self.assertIn("Écran branché sur la carte NVIDIA", a)
        self.assertIn("--action=toujours=Toujours garder la NVIDIA", a)
        self.assertIn("--action=session=", a)

    def test_fin_du_flux_udev_sort_en_echec_et_systemd_relance(self):
        b = Banc(); self.addCleanup(b.fermer)
        u = b.d / "faux/udevadm"
        u.write_text("#!/bin/sh\nexit 0\n")                  # le flux se termine aussitôt (udevadm arrêté)
        u.chmod(0o755)
        env = dict(b.env, AQ_DRM_DEVICES="/dev/dri/card0")
        env.pop("NC_ECRAN_FLUX", None)
        r = subprocess.run(["bash", str(b.home / ".local/bin/nc-ecran-externe")], env=env, timeout=30,
                           capture_output=True, text=True, stdin=subprocess.DEVNULL)
        self.assertEqual(r.returncode, 1, r.stderr)
        unite = (REPO / "home/.config/systemd/user/nc-ecran-externe.service").read_text()
        self.assertIn("Restart=on-failure", unite)

    def hybride(self):
        b = Banc(); self.addCleanup(b.fermer)
        b.carte("card0", "0x8086", [("eDP-1", "connected")])
        b.carte("card1", "0x10de", [("HDMI-A-1", "connected")])
        (b.d / "faux/uwsm").write_text(f'#!/bin/sh\necho "uwsm $*" >> {b.journal}\n')
        (b.d / "faux/uwsm").chmod(0o755)
        return b

    def test_ecran_reste_branche_une_seule_notification(self):
        b = self.hybride()
        # Une minute entre deux événements : seule la garde de 20 s ne suffit plus
        (b.d / "faux/date").write_text(f'#!/bin/sh\necho x >> {b.d}/heure\necho $(($(wc -l < {b.d}/heure) * 60))\n')
        (b.d / "faux/date").chmod(0o755)
        self.lancer(b, "/dev/dri/card0", ["card1"] * 3)
        self.assertEqual(b.appels().count("Écran branché sur la carte NVIDIA"), 1)

    def test_clic_tardif_apres_debranchement(self):
        for debranche in (False, True):
            with self.subTest(debranche=debranche):
                b = self.hybride()
                prise = b.sys / "class/drm/card1-HDMI-A-1/status"
                (b.d / "faux/notify-send").write_text(
                    f'#!/bin/sh\nprintf "%s\\n" "notify-send $*" >> {b.journal}\n'
                    f'case "$*" in *--action=session*) {f"echo disconnected > {prise};" if debranche else ""} echo session ;; esac\n')
                self.lancer(b, "/dev/dri/card0", ["card1"])
                self.assertEqual("uwsm stop" in b.appels(), not debranche, b.appels())
                self.assertEqual("Écran débranché" in b.appels(), debranche)

    def test_carte_utilisee_ignoree(self):
        b = Banc(); self.addCleanup(b.fermer)
        b.carte("card1", "0x10de", [("eDP-1", "connected"), ("HDMI-A-1", "connected")])
        self.lancer(b, "/dev/dri/card1", ["card1"])
        self.assertNotIn("notify-send", b.appels())


class Ecran(unittest.TestCase):
    """nc-ecran : la garde de 5 s et le code de retour."""

    def lancer(self, b, *args):
        return subprocess.run(["sh", str(b.home / ".local/bin/nc-ecran"), *args], timeout=30, capture_output=True, text=True,
                              env=dict(b.env, HYPRLAND_INSTANCE_SIGNATURE="essai"), stdin=subprocess.DEVNULL)

    def test_horloge_qui_a_recule(self):
        import time
        for ecart, agit in ((0, False), (3600, True), (-3600, True)):
            with self.subTest(ecart=ecart):
                b = Banc(); self.addCleanup(b.fermer)
                (b.run / "nc-ecran.etat").write_text(f"on {int(time.time()) + ecart}\n")
                self.assertEqual(self.lancer(b, "on", "reveil").returncode, 0)
                self.assertEqual("hl.dsp.dpms" in b.appels(), agit)

    def test_refus_de_hyprland_remonte(self):
        for corps in ("exit 1", "echo 'error: refus'", "exit 0"):
            with self.subTest(corps=corps):
                b = Banc(); self.addCleanup(b.fermer)
                (b.d / "faux/hyprctl").write_text(f'#!/bin/sh\ncase "$1" in dispatch) {corps} ;; esac\n')
                self.assertEqual(self.lancer(b, "off").returncode == 0, corps == "exit 0")
                self.assertEqual((b.run / "nc-ecran-eteint").exists(), corps == "exit 0")


class Couvercle(unittest.TestCase):
    def ouvre(self, banc):
        return subprocess.run(["bash", str(banc.home / ".local/bin/nc-couvercle"), "ouvre"], env=banc.env,
                              timeout=30, capture_output=True, text=True)

    def lance(self, nom):
        p = subprocess.Popen(["bash", "-c", f"exec -a {nom} sleep 60"])
        self.addCleanup(lambda: (p.poll() is None) and (p.kill(), p.wait()))
        return p

    def attendre(self, p):
        try:
            p.wait(timeout=3)
            return True
        except subprocess.TimeoutExpired:
            return False

    def test_pid_d_un_autre_processus_pas_tue(self):
        b = Banc(); self.addCleanup(b.fermer)
        p = self.lance("autre-chose")
        (b.run / "nc-couvercle-inactivite.pid").write_text(f"{p.pid}\n")        # ancien format, mauvais nom
        self.ouvre(b)
        self.assertFalse(self.attendre(p))
        self.assertFalse((b.run / "nc-couvercle-inactivite.pid").exists())
        q = self.lance("systemd-inhibit")
        (b.run / "nc-couvercle-inactivite.pid").write_text(f"{q.pid} 1\n")      # bon nom, mais autre heure de début
        self.ouvre(b)
        self.assertFalse(self.attendre(q))

    def test_notre_pid_tue(self):
        b = Banc(); self.addCleanup(b.fermer)
        p = self.lance("autre-chose")
        (b.run / "nc-couvercle-inactivite.pid").write_text(f"{p.pid} {debut(p.pid)}\n")   # nouveau format
        self.ouvre(b)
        self.assertTrue(self.attendre(p))
        q = self.lance("systemd-inhibit")
        (b.run / "nc-couvercle-inactivite.pid").write_text(f"{q.pid}\n")                 # ancien format, bon nom
        self.ouvre(b)
        self.assertTrue(self.attendre(q))


@unittest.skipUnless(shutil.which("jq"), "jq requis")
class CouvercleFerme(unittest.TestCase):
    """nc-couvercle ferme : l'écran du portable est retiré dès qu'un vrai écran externe est branché, en veille aussi ;
    les écrans virtuels (HEADLESS, FALLBACK) ne comptent pas comme écran externe."""
    def ferme(self, ecrans, mode):
        b = Banc(); self.addCleanup(b.fermer)
        import json
        moniteurs = json.dumps([{"name": e} if isinstance(e, str) else e for e in ecrans])
        h = b.d / "faux/hyprctl"
        h.write_text(f'#!/bin/sh\nprintf "%s\\n" "hyprctl $*" >> {b.journal}\n'
                     f'case "$*" in *"monitors all"*) echo \'{moniteurs}\' ;; esac\nexit 0\n')
        si = b.d / "faux/systemd-inhibit"
        si.write_text("#!/bin/sh\nexit 0\n")
        si.chmod(0o755)
        (b.home / ".config/nc").mkdir(parents=True)
        (b.home / ".config/nc/reglages.conf").write_text(f"COUVERCLE={mode}\n")
        subprocess.run(["bash", str(b.home / ".local/bin/nc-couvercle"), "ferme"], env=b.env, timeout=30,
                       capture_output=True, text=True, stdin=subprocess.DEVNULL)
        return b.appels()

    def test_veille_avec_ecran_externe_l_interne_est_retire(self):
        self.assertIn("disabled = true", self.ferme(["eDP-1", "HDMI-A-1"], "veille"))

    def test_ecran_avec_ecran_externe_l_interne_est_retire(self):
        self.assertIn("disabled = true", self.ferme(["eDP-1", "DP-2"], "ecran"))

    def test_ecran_virtuel_n_est_pas_un_ecran_externe(self):
        for virtuel in ("HEADLESS-2", "FALLBACK"):
            self.assertNotIn("disabled = true", self.ferme(["eDP-1", virtuel], "veille"))
            # mode « écran » : comme sans écran externe (verrouillage), l'interne n'est pas retiré
            a = self.ferme(["eDP-1", virtuel], "ecran")
            self.assertNotIn("disabled = true", a)
            self.assertIn("loginctl lock-session", a)

    def test_un_miroir_ou_un_ecran_eteint_ne_remplace_pas_le_portable(self):
        for sortie in ({"name": "HDMI-A-1", "mirrorOf": "eDP-1"}, {"name": "HDMI-A-1", "mirrorOf": "0"},
                       {"name": "HDMI-A-1", "disabled": True}):
            with self.subTest(sortie=sortie):
                self.assertNotIn("disabled = true", self.ferme(["eDP-1", sortie], "veille"))

    @unittest.skipUnless(shutil.which("flock"), "flock requis")
    def test_retrait_de_l_ecran_attend_le_verrou_de_nc_ecran(self):
        import fcntl
        import time
        b = Banc(); self.addCleanup(b.fermer)
        h = b.d / "faux/hyprctl"
        h.write_text(f'#!/bin/sh\nprintf "%s\\n" "hyprctl $*" >> {b.journal}\n'
                     'case "$*" in *"monitors all"*) echo \'[{"name": "eDP-1"}, {"name": "DP-1"}]\' ;; esac\nexit 0\n')
        with open(b.run / "nc-ecran.verrou", "w") as f:       # un allumage DPMS en cours de nc-ecran
            fcntl.flock(f, fcntl.LOCK_EX)
            p = subprocess.Popen(["bash", str(b.home / ".local/bin/nc-couvercle"), "ferme"], env=b.env,
                                 stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, stdin=subprocess.DEVNULL)
            time.sleep(1.5)
            self.assertNotIn("disabled = true", b.appels())
            fcntl.flock(f, fcntl.LOCK_UN)
        p.wait(timeout=20)
        self.assertIn("disabled = true", b.appels())

    def test_verrou_jamais_obtenu_l_ecran_n_est_pas_retire(self):
        vrai = Banc.__init__

        def sans_verrou(banc):
            vrai(banc)
            (banc.d / "faux/flock").write_text("#!/bin/sh\nexit 1\n")
            (banc.d / "faux/flock").chmod(0o755)
        with unittest.mock.patch.object(Banc, "__init__", sans_verrou):
            self.assertNotIn("disabled = true", self.ferme(["eDP-1", "HDMI-A-1"], "veille"))

    def test_veille_sans_externe_ne_fait_rien(self):
        self.assertNotIn("disabled", self.ferme(["eDP-1"], "veille"))


if __name__ == "__main__":
    unittest.main()
