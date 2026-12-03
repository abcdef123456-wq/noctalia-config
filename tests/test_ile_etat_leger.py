"""nc-ile-etat allégé (le centre et la page Système le relancent toutes les 2 s) :
- même sortie, octet pour octet, que l'ancienne version (celle d'avant l'allègement, lue dans l'historique git) avec
  les mêmes faux programmes et le même faux /sys ;
- moins de programmes lancés : plus de awk, grep, head, cut, sed, cat, tr, tail ni readlink pour le relevé du centre
  (nc-brightness get compris), et plus de « sleep 0.4 » à chaque relecture de la page Système ;
- la charge du processeur de la page Système part de la lecture précédente quand elle a de 0,4 à 10 s, et retombe sur
  deux lectures à 0,4 s d'écart sinon.
Chaque faux programme note son nom dans un journal ; les vrais outils de texte passent par un relais qui fait de même."""
from tests import _isolation  # noqa: F401  (HOME, XDG_*, langue : avant tout le reste)
from collections import Counter
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
import unittest

REPO = Path(__file__).resolve().parents[1]
BIN = REPO / "home/.local/bin"
# Dernier commit de main avant l'allègement : la référence de la comparaison
AVANT = "f36477b9"
# Outils de texte lancés par l'ancienne version à chaque relevé du centre
OUTILS_TEXTE = ("awk", "grep", "head", "cut", "sed", "cat", "tr", "tail", "readlink")


def ancien(nom):
    if not shutil.which("git"):
        return None
    r = subprocess.run(["git", "show", f"{AVANT}:home/.local/bin/{nom}"], cwd=str(REPO), capture_output=True)
    return r.stdout if r.returncode == 0 else None


class Decor:
    """Un HOME, des faux programmes, un faux /sys. version : « avant » (git) ou « apres » (le dépôt)."""

    def __init__(self, test, version):
        self.t = Path(tempfile.mkdtemp(prefix=f"nct-etat-{version}-"))
        test.addCleanup(shutil.rmtree, str(self.t), True)
        self.bin = self.t / "bin"; self.bin.mkdir()
        self.home = self.t / "home"; (self.home / ".local/bin").mkdir(parents=True)
        self.run = self.t / "run"; self.run.mkdir()
        self.sys = self.t / "sys"
        self.journal = self.t / "journal"
        for nom in ("nc-ile-etat", "nc-brightness"):
            corps = ancien(nom) if version == "avant" else (BIN / nom).read_bytes()
            assert corps is not None, f"{nom} introuvable ({version})"
            # Le clavier et la batterie sont lus dans /sys/class écrit en dur : les deux versions lisent le faux /sys
            corps = corps.replace(b"/sys/class/leds", str(self.sys / "class/leds").encode())
            corps = corps.replace(b"/sys/class/power_supply", str(self.sys / "class/power_supply").encode())
            f = self.home / ".local/bin" / nom
            f.write_bytes(corps); f.chmod(0o755)
        # Relais des vrais outils : notés au journal, puis le vrai programme
        for nom in OUTILS_TEXTE + ("timeout", "sleep"):
            vrai = shutil.which(nom)
            if vrai:
                self.faux(nom, f'exec "{vrai}" "$@"\n')
        self.faux("sleep", "exit 0\n")              # la vraie attente ne sert à rien ici : seulement notée
        self.faux("busctl", "exit 1\n")             # jamais le vrai bus
        self.faux("playerctl", "exit 1\n")
        self.faux("hyprctl", "exit 1\n")
        self.faux("df", "exit 1\n")

    def faux(self, nom, corps):
        f = self.bin / nom
        f.write_text(f'#!/bin/sh\necho {nom} >> "$NCT_JOURNAL"\n' + corps)
        f.chmod(0o755)

    def lancer(self, *args, env=None):
        if self.journal.exists():
            self.journal.unlink()
        e = dict(os.environ, HOME=str(self.home), PATH=f"{self.bin}:{os.environ['PATH']}", NC_SYSFS=str(self.sys),
                 XDG_RUNTIME_DIR=str(self.run), NCT_JOURNAL=str(self.journal), LANG="C.UTF-8")
        e.update(env or {})
        r = subprocess.run(["bash", str(self.home / ".local/bin/nc-ile-etat"), *args], env=e, capture_output=True,
                           timeout=60)
        lances = Counter(self.journal.read_text().split()) if self.journal.exists() else Counter()
        return r.stdout, lances


def poser(racine, chemins):
    """chemins : {chemin relatif: contenu} ; un contenu Path devient un lien symbolique vers ce dossier"""
    for rel, contenu in chemins.items():
        p = racine / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        if isinstance(contenu, Path):
            contenu.mkdir(parents=True, exist_ok=True)
            p.symlink_to(contenu)
        else:
            p.write_text(contenu)


# Faux programmes : réponses des vrais (formes vues sur Arch, Debian 13, Fedora) et cas tordus
WPCTL = {
    "normal": 'case "$2" in @DEFAULT_AUDIO_SINK@) echo "Volume: 0.45" ;; *) echo "Volume: 1.00 [MUTED]" ;; esac',
    "muet": 'case "$2" in @DEFAULT_AUDIO_SINK@) echo "Volume: 0.07 [MUTED]" ;; *) echo "Volume: 0.29" ;; esac',
    "fort": 'echo "Volume: 1.50"',
    "absent": "exit 1",
    "une_decimale": 'echo "Volume: 0.5"',
    "trois_decimales": 'echo "Volume: 0.455 [MUTED]"',
    "deux_lignes": 'printf "Volume: 0.45\\nVolume: 0.30\\n"',
    "texte": 'echo "Could not connect to PipeWire"',
}
NOCTALIA = {
    "on": 'case "$2" in notification-dnd-status) echo off ;; *) echo on ;; esac',
    "off": 'case "$2" in notification-dnd-status) echo on ;; *) echo off ;; esac',
    "arrete": 'echo "error: noctalia is not running" >&2; exit 1',
    "pas_pret": 'echo "error: network state unavailable"; exit 1',
}
NMCLI = {
    "wifi": 'printf "lo:loopback\\nMa Box:802-11-wireless\\nFilaire:802-3-ethernet\\n"',
    "pont": 'printf "virbr0:bridge\\nRéseau\\\\:5G:802-11-wireless\\n"',
    "aucune": "exit 0",
    "sans_deux_points": 'printf "lo:loopback\\nbizarre\\n"',
    "arrete": "exit 8",
}
GDBUS = {
    "equilibre": "echo \"(<'balanced'>,)\"",
    "economie": "echo \"(<'power-saver'>,)\"",
    "absent": "exit 1",
    "erreur": 'echo "Error: GDBus.Error:org.freedesktop.DBus.Error.ServiceUnknown"; exit 1',
    "deux_lignes": "printf \"(<'balanced'>,)\\n(<'performance'>,)\\n\"",
    "majuscules": "echo \"(<'Balanced'>,)\"",
}
BRIGHTNESSCTL = {
    "normal": 'echo "intel_backlight,backlight,600,57%,1200"',
    "sans_fin_de_ligne": 'printf "amdgpu_bl1,backlight,25,50%%,255"',
    "vide": "exit 1",
}


class Comparaison(unittest.TestCase):
    def setUp(self):
        if ancien("nc-ile-etat") is None:
            self.skipTest(f"ancienne version introuvable (git ou commit {AVANT} absent)")

    def deux(self):
        return Decor(self, "avant"), Decor(self, "apres")

    def comparer(self, avant, apres, *args):
        a, _ = avant.lancer(*args)
        b, _ = apres.lancer(*args)
        self.assertEqual(a, b)
        return b

    def materiel(self, decors, sysfs):
        for d in decors:
            # « @chemin » : lien vers un dossier du décor (le device d'une carte graphique)
            poser(d.sys, {k: (d.t / v[1:] if v.startswith("@") else v) for k, v in sysfs.items()})

    def test_meme_sortie_sur_toutes_les_reponses(self):
        portable = {
            "class/backlight/intel_backlight/type": "raw\n",
            "class/leds/platform::kbd_backlight/brightness": "1\n",
            "class/leds/platform::kbd_backlight/max_brightness": "2\n",
            "class/power_supply/BAT0/capacity": "80\n",
            "class/power_supply/BAT0/status": "Not charging\n",
        }
        cas = [("normal", "on", "wifi", "equilibre", "normal")]
        cas += [(w, "on", "wifi", "equilibre", "normal") for w in WPCTL]
        cas += [("normal", n, "wifi", "equilibre", "normal") for n in NOCTALIA]
        cas += [("normal", "on", m, "equilibre", "normal") for m in NMCLI]
        cas += [("normal", "on", "wifi", g, "normal") for g in GDBUS]
        cas += [("normal", "on", "wifi", "equilibre", b) for b in BRIGHTNESSCTL]
        avant, apres = self.deux()
        self.materiel((avant, apres), portable)
        for w, n, m, g, b in cas:
            for d in (avant, apres):
                d.faux("wpctl", WPCTL[w] + "\n")
                d.faux("noctalia", NOCTALIA[n] + "\n")
                d.faux("nmcli", NMCLI[m] + "\n")
                d.faux("gdbus", GDBUS[g] + "\n")
                d.faux("brightnessctl", BRIGHTNESSCTL[b] + "\n")
                d.faux("systemctl", "exit 3\n")
            with self.subTest(wpctl=w, noctalia=n, nmcli=m, gdbus=g, brightnessctl=b):
                sortie = self.comparer(avant, apres, "sans-media")
                self.assertIn(b"wifi=", sortie)
            with self.subTest(wpctl=w, noctalia=n, nmcli=m, gdbus=g, brightnessctl=b, mode="tout"):
                self.comparer(avant, apres)

    def test_meme_sortie_sur_chaque_materiel(self):
        bl = "class/backlight/"
        materiels = {
            # PC fixe : ni rétroéclairage, ni batterie, ni clavier éclairé
            "tour": {"class/net/.garde": ""},
            # firmware avant raw, quel que soit l'ordre des noms
            "firmware": {bl + "a_raw/type": "raw\n", bl + "z_fw/type": "firmware\n",
                         "class/power_supply/BAT1/capacity": "5\n", "class/power_supply/BAT1/status": "Discharging\n"},
            # Seule la NVIDIA, écran interne sur cette carte (mode carte dédiée) : nvidia_0
            "nvidia_dediee": {bl + "nvidia_0/device": "@cartes/nv", "class/drm/card1/device": "@cartes/nv",
                              "class/drm/card1-eDP-1/status": "connected\n"},
            # Hybride : l'écran interne est sur la carte intégrée, nvidia_0 ne le pilote pas
            "nvidia_hybride": {bl + "nvidia_0/device": "@cartes/nv", "class/drm/card0/device": "@cartes/igpu",
                               "class/drm/card0-eDP-1/status": "connected\n", "class/drm/card1/device": "@cartes/nv2"},
            # Écran interne débranché (couvercle d'un portable branché à un écran externe en mode dédié)
            "nvidia_debranche": {bl + "nvidia_0/device": "@cartes/nv", "class/drm/card1/device": "@cartes/nv",
                                 "class/drm/card1-eDP-1/status": "disconnected\n"},
            # Batterie sans « status » lisible, clavier sans maximum
            "abime": {bl + "acpi_video0/type": "firmware\n", "class/power_supply/BAT0/capacity": "42\n",
                      "class/leds/x::kbd_backlight/brightness": "3\n"},
        }
        for nom, sysfs in materiels.items():
            avant, apres = self.deux()
            self.materiel((avant, apres), sysfs)
            for d in (avant, apres):
                for f, corps in (("wpctl", WPCTL["normal"]), ("noctalia", NOCTALIA["on"]), ("nmcli", NMCLI["wifi"]),
                                 ("gdbus", GDBUS["equilibre"]), ("systemctl", "exit 0")):
                    d.faux(f, corps + "\n")
                d.faux("brightnessctl", 'echo "$2,backlight,25,50%,100"\n')   # -d APPAREIL : le nom choisi
            with self.subTest(materiel=nom):
                self.comparer(avant, apres, "sans-media")
                for args in (("get",), ("appareil",)):
                    a = subprocess.run([str(avant.home / ".local/bin/nc-brightness"), *args], capture_output=True,
                                       env=dict(os.environ, PATH=f"{avant.bin}:{os.environ['PATH']}",
                                                NC_SYSFS=str(avant.sys), NCT_JOURNAL=str(avant.journal)))
                    b = subprocess.run([str(apres.home / ".local/bin/nc-brightness"), *args], capture_output=True,
                                       env=dict(os.environ, PATH=f"{apres.bin}:{os.environ['PATH']}",
                                                NC_SYSFS=str(apres.sys), NCT_JOURNAL=str(apres.journal)))
                    self.assertEqual((a.stdout, a.returncode), (b.stdout, b.returncode), (nom, args))
        # Les chemins NVIDIA sont bien empruntés (sinon la comparaison ne prouverait rien)
        d = Decor(self, "apres")
        self.materiel((d,), materiels["nvidia_dediee"])
        r = subprocess.run([str(d.home / ".local/bin/nc-brightness"), "appareil"], capture_output=True, text=True,
                           env=dict(os.environ, NC_SYSFS=str(d.sys)))
        self.assertEqual(r.stdout, "nvidia_0\n")


def decor_portable(test, version):
    """Un portable ordinaire : rétroéclairage, clavier éclairé, batterie ; réponses habituelles des programmes"""
    if version == "avant" and ancien("nc-ile-etat") is None:
        test.skipTest("ancienne version introuvable")
    d = Decor(test, version)
    poser(d.sys, {"class/backlight/intel_backlight/type": "raw\n",
                  "class/backlight/nvidia_0/device": d.t / "cartes/nv",
                  "class/leds/platform::kbd_backlight/brightness": "1\n",
                  "class/leds/platform::kbd_backlight/max_brightness": "2\n",
                  "class/power_supply/BAT0/capacity": "80\n", "class/power_supply/BAT0/status": "Charging\n"})
    for f, corps in (("wpctl", WPCTL["normal"]), ("noctalia", NOCTALIA["on"]), ("nmcli", NMCLI["wifi"]),
                     ("gdbus", GDBUS["equilibre"]), ("systemctl", "exit 0"), ("brightnessctl", BRIGHTNESSCTL["normal"])):
        d.faux(f, corps + "\n")
    return d


class Processus(unittest.TestCase):
    """Le nombre de programmes lancés : échoue sur l'ancienne version (NCT_VERSION=avant pour le voir)."""
    version = os.environ.get("NCT_VERSION", "apres")

    def decor(self):
        return decor_portable(self, self.version)

    def test_releve_du_centre_sans_outil_de_texte(self):
        d = self.decor()
        _, lances = d.lancer("sans-media")
        texte = {k: v for k, v in lances.items() if k in OUTILS_TEXTE}
        self.assertEqual(texte, {}, f"outils de texte lancés à chaque relevé : {dict(lances)}")
        # Ce qui reste : PipeWire ×2, nc-brightness → brightnessctl, Noctalia ×3, nmcli, gdbus, systemctl, et un
        # timeout autour de chaque wpctl et de nmcli
        self.assertEqual(lances, Counter({"timeout": 3, "wpctl": 2, "brightnessctl": 1, "noctalia": 3, "nmcli": 1,
                                          "gdbus": 1, "systemctl": 1}))

    def test_page_systeme_sans_attente_quand_la_lecture_precedente_est_fraiche(self):
        d = self.decor()
        stat = d.t / "stat"
        stat.write_text("cpu  300 0 100 800 200 0 0 0 0 0\ncpu0 1 1 1 1\n")
        # Lecture précédente il y a 2 s : total 1000, repos 800 → maintenant total 1400, repos 1000 : 50 %
        il_y_a_2s = int(time.time() * 1_000_000) - 2_000_000
        (d.run / "nc-ile-etat-cpu").write_text(f"{il_y_a_2s} 1000 800\n")
        sortie, lances = d.lancer("systeme", env={"NC_PROC_STAT": str(stat)})
        self.assertEqual(lances["sleep"], 0, dict(lances))
        self.assertIn(b"cpu=50\n", sortie)
        q, t, i = (d.run / "nc-ile-etat-cpu").read_text().split()
        self.assertEqual((t, i), ("1400", "1000"))
        self.assertLess(abs(int(q) - time.time() * 1_000_000), 5_000_000)


class ChargeProcesseur(unittest.TestCase):
    """Les replis de la page Système : deux lectures à 0,4 s d'écart, comme avant."""
    version = Processus.version

    def setUp(self):
        self.d = decor_portable(self, self.version)
        self.stat = self.d.t / "stat"
        self.stat.write_text("cpu  300 0 100 800 200 0 0 0 0 0\n")
        self.prec = self.d.run / "nc-ile-etat-cpu"

    def lire(self, **env):
        return self.d.lancer("systeme", env=dict(NC_PROC_STAT=str(self.stat), **env))

    def maintenant_moins(self, s):
        return int(time.time() * 1_000_000) - int(s * 1_000_000)

    def test_replis(self):
        cas = {
            "aucune": None,
            "trop_vieille": f"{self.maintenant_moins(30)} 1000 800\n",
            "trop_proche": f"{self.maintenant_moins(0.1)} 1000 800\n",
            "abimee": f"{self.maintenant_moins(2)} 10",
            "texte": "abc def ghi\n",
            "compteurs_repartis_de_zero": f"{self.maintenant_moins(2)} 99999 800\n",
        }
        for nom, contenu in cas.items():
            with self.subTest(cas=nom):
                if contenu is None:
                    self.prec.unlink(missing_ok=True)
                else:
                    self.prec.write_text(contenu)
                sortie, lances = self.lire()
                self.assertEqual(lances["sleep"], 1, dict(lances))
                self.assertEqual(self.prec.read_text().split()[1:], ["1400", "1000"])
                self.assertEqual(sortie.count(b"cpu_nom="), 1)
        # « octal » : 09 est lu en base 10 (pas d'erreur), puis l'écart d'au moins 0,4 s permet le calcul direct
        self.prec.write_text(f"{self.maintenant_moins(2)} 0900 0800\n")
        sortie, lances = self.lire()
        self.assertEqual(lances["sleep"], 0)
        self.assertIn(b"cpu=60\n", sortie)        # (500 - 200) / 500

    def test_sans_dossier_de_session(self):
        sortie, lances = self.lire(XDG_RUNTIME_DIR="")
        self.assertEqual(lances["sleep"], 1)
        self.assertFalse(self.prec.exists())


if __name__ == "__main__":
    unittest.main()
