"""nc-ile-etat allégé (le centre et la page Système le relancent toutes les 2 s) :
- même sortie, octet pour octet, que l'ancienne version (main avant l'allègement, f36477b9) avec les mêmes faux
  programmes et le même faux /sys. Ses sorties ont été relevées une fois et sont écrites ici en clair (ORDINAIRE et les
  tables *_ATTENDU : seulement ce qui change d'un cas à l'autre) ; aucun appel à git, rien de sauté sur un clone court ;
- moins de programmes lancés : plus de awk, grep, head, cut, sed, cat, tr, tail ni readlink pour le relevé du centre
  (nc-brightness get compris), et plus de « sleep 0.4 » à chaque relecture de la page Système ;
- la charge du processeur de la page Système part de la lecture précédente quand elle a de 0,4 à 10 s, et retombe sur
  deux lectures à 0,4 s d'écart sinon (fichier incohérent, bash sans EPOCHREALTIME…) ; toujours de 0 à 100 ;
- la lecture gardée est écrite par mktemp puis mv -T : un lien posé à sa place n'est jamais suivi.
Chaque faux programme note son nom dans un journal ; les vrais outils (texte, timeout, sleep, mktemp, mv, rm) passent
par un relais qui fait de même."""
from tests import _isolation  # noqa: F401  (HOME, XDG_*, langue : avant tout le reste)
from collections import Counter
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
import unittest

REPO = Path(__file__).resolve().parents[1]
BIN = REPO / "home/.local/bin"
# Outils de texte lancés par l'ancienne version à chaque relevé du centre
OUTILS_TEXTE = ("awk", "grep", "head", "cut", "sed", "cat", "tr", "tail", "readlink")


class Decor:
    """Un HOME avec les scripts du dépôt, des faux programmes, un faux /sys."""

    def __init__(self, test):
        self.t = Path(tempfile.mkdtemp(prefix="nct-etat-"))
        test.addCleanup(shutil.rmtree, str(self.t), True)
        self.bin = self.t / "bin"; self.bin.mkdir()
        self.home = self.t / "home"; (self.home / ".local/bin").mkdir(parents=True)
        self.run = self.t / "run"; self.run.mkdir()
        self.sys = self.t / "sys"
        self.journal = self.t / "journal"
        # Route par défaut (sans NetworkManager : clé filaire) : une carte filaire, pas celle de la machine des tests
        self.route = self.t / "route"
        self.route.write_text("Iface\tDestination\tGateway\nenp1s0\t00000000\t0101A8C0\n")
        for nom in ("nc-ile-etat", "nc-brightness"):
            corps = (BIN / nom).read_bytes()
            # Le clavier et la batterie sont lus dans /sys/class écrit en dur : le script lit le faux /sys
            corps = corps.replace(b"/sys/class/leds", str(self.sys / "class/leds").encode())
            corps = corps.replace(b"/sys/class/power_supply", str(self.sys / "class/power_supply").encode())
            f = self.home / ".local/bin" / nom
            f.write_bytes(corps); f.chmod(0o755)
        # Relais des vrais outils : notés au journal, puis le vrai programme
        for nom in OUTILS_TEXTE + ("timeout", "sleep", "mktemp", "mv", "rm"):
            vrai = shutil.which(nom)
            if vrai:
                self.faux(nom, f'exec "{vrai}" "$@"\n')
        # La vraie attente ne sert à rien ici : seulement notée ; NCT_STAT_APRES : /proc/stat de la seconde lecture
        self.faux("sleep", '[ -n "$NCT_STAT_APRES" ] && cp "$NCT_STAT_APRES" "$NC_PROC_STAT"\nexit 0\n')
        self.faux("busctl", "exit 1\n")             # jamais le vrai bus
        self.faux("playerctl", "exit 1\n")
        self.faux("hyprctl", "exit 1\n")
        self.faux("df", "exit 1\n")

    def faux(self, nom, corps):
        f = self.bin / nom
        f.write_text(f'#!/bin/sh\necho {nom} >> "$NCT_JOURNAL"\n' + corps)
        f.chmod(0o755)

    def lancer(self, *args, env=None, sans_horloge=False):
        if self.journal.exists():
            self.journal.unlink()
        e = dict(os.environ, HOME=str(self.home), PATH=f"{self.bin}:{os.environ['PATH']}", NC_SYSFS=str(self.sys),
                 NC_ROUTE_FILE=str(self.route), XDG_RUNTIME_DIR=str(self.run), NCT_JOURNAL=str(self.journal), LANG="C.UTF-8")
        e.update(env or {})
        script = str(self.home / ".local/bin/nc-ile-etat")
        # sans_horloge : comme un bash sans EPOCHREALTIME (avant la version 5) ; le script est lu par « . » dans un
        # bash où la variable a perdu son sens spécial
        cmd = (["bash", "-c", 'unset EPOCHREALTIME; . "$0" "$@"', script, *args] if sans_horloge
               else ["bash", script, *args])
        r = subprocess.run(cmd, env=e, capture_output=True, timeout=60)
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


# Ce que l'ancienne version écrit (ordre des lignes compris) sur le portable ordinaire : réponses « normal » de chaque
# faux programme, systemctl qui dit nc-pouls arrêté. None : ligne absente.
ORDRE = ("volume", "muet", "micro_muet", "luminosite", "wifi", "reseau", "filaire", "bluetooth", "dnd", "profil", "jeu",
         "halo", "clavier", "batterie", "batterie_etat")
ORDINAIRE = {"volume": "45", "muet": "0", "micro_muet": "1", "luminosite": "57", "wifi": "on", "reseau": "Ma Box",
             "filaire": None, "bluetooth": "on", "dnd": "off", "profil": "balanced", "jeu": "0", "halo": "0",
             "clavier": "1/2", "batterie": "80", "batterie_etat": "Not charging"}
NORMAL = {"wpctl": "normal", "noctalia": "on", "nmcli": "wifi", "gdbus": "equilibre", "brightnessctl": "normal"}
# Pour chaque réponse d'un programme (les autres restant « normal ») : les lignes qui changent
WPCTL_ATTENDU = {
    "normal": {},
    "muet": {"volume": "7", "muet": "1", "micro_muet": "0"},
    "fort": {"volume": "150", "micro_muet": "0"},
    "absent": {"volume": "0", "micro_muet": "0"},              # awk sur une ligne vide : 0
    "une_decimale": {"volume": "50", "micro_muet": "0"},
    "trois_decimales": {"volume": "46", "muet": "1"},          # 0.455 × 100 + 0.5, partie entière
    "deux_lignes": {"volume": "4530", "micro_muet": "0"},      # awk écrit 45 puis 30, sans retour à la ligne
    "texte": {"volume": "0", "micro_muet": "0"},
}
ERREUR = "error: network state unavailable"
NOCTALIA_ATTENDU = {
    "on": {},
    "off": {"wifi": "off", "bluetooth": "off", "dnd": "on"},
    "arrete": {"wifi": "", "bluetooth": "", "dnd": ""},
    "pas_pret": {"wifi": ERREUR, "bluetooth": ERREUR, "dnd": ERREUR},
}
NMCLI_ATTENDU = {
    "wifi": {},
    "pont": {"reseau": "Réseau\\"},                             # cut -d: s'arrête au « \: » de nmcli
    "aucune": {"reseau": ""},
    "sans_deux_points": {"reseau": "bizarre"},
    "arrete": {"reseau": "", "filaire": "1"},                  # NetworkManager arrêté : route par défaut filaire
}
GDBUS_ATTENDU = {
    "equilibre": {},
    "economie": {"profil": "power-saver"},
    "absent": {"profil": ""},
    "erreur": {"profil": ""},
    "deux_lignes": {"profil": "balanced\nperformance"},        # sed garde les deux lignes
    "majuscules": {"profil": ""},
}
BRIGHTNESSCTL_ATTENDU = {
    "normal": {},
    "sans_fin_de_ligne": {"luminosite": "50"},
    "vide": {"luminosite": ""},
}


def sortie(lignes):
    return "".join(f"{k}={lignes[k]}\n" for k in ORDRE if lignes[k] is not None).encode()


# Matériels : réponses « normal », systemctl qui dit nc-pouls actif, brightnessctl qui répond 50 % pour l'appareil
# demandé. sans-media : les lignes qui changent par rapport à ORDINAIRE ; get, appareil : sortie de nc-brightness.
SANS_CLAVIER_NI_BATTERIE = {"halo": "1", "clavier": None, "batterie": None, "batterie_etat": None}
BL = "class/backlight/"
MATERIELS = {
    # PC fixe : ni rétroéclairage, ni batterie, ni clavier éclairé
    "tour": ({"class/net/.garde": ""},
             {"luminosite": ""}, "", ""),
    # firmware avant raw, quel que soit l'ordre des noms
    "firmware": ({BL + "a_raw/type": "raw\n", BL + "z_fw/type": "firmware\n",
                  "class/power_supply/BAT1/capacity": "5\n", "class/power_supply/BAT1/status": "Discharging\n"},
                 {"luminosite": "50", "batterie": "5", "batterie_etat": "Discharging"}, "50\n", "z_fw\n"),
    # Seule la NVIDIA, écran interne sur cette carte (mode carte dédiée) : nvidia_0
    "nvidia_dediee": ({BL + "nvidia_0/device": "@cartes/nv", "class/drm/card1/device": "@cartes/nv",
                       "class/drm/card1-eDP-1/status": "connected\n"},
                      {"luminosite": "50"}, "50\n", "nvidia_0\n"),
    # Hybride : l'écran interne est sur la carte intégrée, nvidia_0 ne le pilote pas
    "nvidia_hybride": ({BL + "nvidia_0/device": "@cartes/nv", "class/drm/card0/device": "@cartes/igpu",
                        "class/drm/card0-eDP-1/status": "connected\n", "class/drm/card1/device": "@cartes/nv2"},
                       {"luminosite": ""}, "", ""),
    # Écran interne débranché (couvercle d'un portable branché à un écran externe en mode dédié)
    "nvidia_debranche": ({BL + "nvidia_0/device": "@cartes/nv", "class/drm/card1/device": "@cartes/nv",
                          "class/drm/card1-eDP-1/status": "disconnected\n"},
                         {"luminosite": ""}, "", ""),
    # Batterie sans « status » lisible, clavier sans maximum
    "abime": ({BL + "acpi_video0/type": "firmware\n", "class/power_supply/BAT0/capacity": "42\n",
               "class/leds/x::kbd_backlight/brightness": "3\n"},
              {"luminosite": "50", "clavier": "3/", "batterie": "42", "batterie_etat": ""}, "50\n", "acpi_video0\n"),
}


class MemeSortie(unittest.TestCase):
    """Les sorties de l'ancienne version, écrites ci-dessus : le script du dépôt doit les redonner à l'octet près."""

    def test_meme_sortie_sur_toutes_les_reponses(self):
        d = Decor(self)
        poser(d.sys, {
            "class/backlight/intel_backlight/type": "raw\n",
            "class/leds/platform::kbd_backlight/brightness": "1\n",
            "class/leds/platform::kbd_backlight/max_brightness": "2\n",
            "class/power_supply/BAT0/capacity": "80\n",
            "class/power_supply/BAT0/status": "Not charging\n",
        })
        d.faux("systemctl", "exit 3\n")
        tables = (("wpctl", WPCTL, WPCTL_ATTENDU), ("noctalia", NOCTALIA, NOCTALIA_ATTENDU),
                  ("nmcli", NMCLI, NMCLI_ATTENDU), ("gdbus", GDBUS, GDBUS_ATTENDU),
                  ("brightnessctl", BRIGHTNESSCTL, BRIGHTNESSCTL_ATTENDU))
        for programme, reponses, attendus in tables:
            self.assertEqual(set(reponses), set(attendus), programme)
            for nom, changements in attendus.items():
                for p, r, _ in tables:                  # tous « normal », sauf celui qu'on fait varier
                    d.faux(p, (reponses[nom] if p == programme else r[NORMAL[p]]) + "\n")
                attendu = sortie({**ORDINAIRE, **changements})
                with self.subTest(programme=programme, reponse=nom):
                    self.assertEqual(d.lancer("sans-media")[0], attendu)
                with self.subTest(programme=programme, reponse=nom, mode="tout"):
                    self.assertEqual(d.lancer()[0], attendu + b"media=0\n")      # ni playerctld ni lecteur

    def test_meme_sortie_sur_chaque_materiel(self):
        for nom, (sysfs, changements, get, appareil) in MATERIELS.items():
            d = Decor(self)
            # « @chemin » : lien vers un dossier du décor (le device d'une carte graphique)
            poser(d.sys, {k: (d.t / v[1:] if v.startswith("@") else v) for k, v in sysfs.items()})
            for f, corps in (("wpctl", WPCTL["normal"]), ("noctalia", NOCTALIA["on"]), ("nmcli", NMCLI["wifi"]),
                             ("gdbus", GDBUS["equilibre"]), ("systemctl", "exit 0")):
                d.faux(f, corps + "\n")
            d.faux("brightnessctl", 'echo "$2,backlight,25,50%,100"\n')   # -d APPAREIL : le nom choisi
            with self.subTest(materiel=nom):
                self.assertEqual(d.lancer("sans-media")[0],
                                 sortie({**ORDINAIRE, **SANS_CLAVIER_NI_BATTERIE, **changements}))
                for args, voulu in ((("get",), get), (("appareil",), appareil)):
                    r = subprocess.run([str(d.home / ".local/bin/nc-brightness"), *args], capture_output=True, text=True,
                                       env=dict(os.environ, PATH=f"{d.bin}:{os.environ['PATH']}", NC_SYSFS=str(d.sys),
                                                NCT_JOURNAL=str(d.journal)))
                    self.assertEqual((r.stdout, r.returncode), (voulu, 0), (nom, args))


def decor_portable(test):
    """Un portable ordinaire : rétroéclairage, clavier éclairé, batterie ; réponses habituelles des programmes"""
    d = Decor(test)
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
    """Le nombre de programmes lancés (l'ancienne version lançait aussi awk, cat ×7, cut ×2, grep, head, sed ×2, tail et
    tr ×2 pour le centre, et sleep à chaque relecture de la page Système)."""

    def decor(self):
        return decor_portable(self)

    def test_releve_du_centre_sans_outil_de_texte(self):
        d = self.decor()
        _, lances = d.lancer("sans-media")
        texte = {k: v for k, v in lances.items() if k in OUTILS_TEXTE}
        self.assertEqual(texte, {}, f"outils de texte lancés à chaque relevé : {dict(lances)}")
        # Ce qui reste : PipeWire ×2, nc-brightness → brightnessctl, Noctalia ×3, nmcli, gdbus, systemctl, et un
        # timeout autour de chacun sauf brightnessctl (qui n'attend personne)
        self.assertEqual(lances, Counter({"timeout": 8, "wpctl": 2, "brightnessctl": 1, "noctalia": 3, "nmcli": 1,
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
        # Écriture sûre de la lecture : un temporaire privé (mktemp) puis un renommage (mv) ; rien à nettoyer
        self.assertEqual((lances["mktemp"], lances["mv"], lances["rm"]), (1, 1, 0), dict(lances))
        self.assertIn(b"cpu=50\n", sortie)
        q, t, i = (d.run / "nc-ile-etat-cpu").read_text().split()
        self.assertEqual((t, i), ("1400", "1000"))
        self.assertLess(abs(int(q) - time.time() * 1_000_000), 5_000_000)


class Attentes(unittest.TestCase):
    """Un service lent ou muet : relevé borné, et rien de faux écrit."""

    def test_noctalia_et_dbus_muets_bornes(self):
        d = decor_portable(self)
        for f in ("noctalia", "gdbus", "systemctl"):
            d.faux(f, f'exec "{shutil.which("sleep")}" 30\n')
        debut = time.monotonic()
        sortie = d.lancer("sans-media")[0].decode()
        self.assertLess(time.monotonic() - debut, 15)
        self.assertIn("volume=45\n", sortie)
        self.assertIn("batterie=80\n", sortie)

    @unittest.skipUnless(shutil.which("jq"), "jq requis")
    def test_bluetooth_un_seul_appel(self):
        d = decor_portable(self)
        d.faux("bluetoothctl", "exit 1\n")
        v = lambda t, x: {"type": t, "data": x}
        def appareil(adresse, nom, connecte, associe, **plus):
            return {"org.bluez.Device1": {"Address": v("s", adresse), "Alias": v("s", nom), "Connected": v("b", connecte),
                                          "Paired": v("b", associe), **plus}, "org.freedesktop.DBus.Properties": {}}
        objets = {"/org/bluez": {"org.bluez.AgentManager1": {}}, "/org/bluez/hci0": {"org.bluez.Adapter1": {}},
                  "/org/bluez/hci0/dev_1": appareil("00:11:22:33:44:01", "Casque\tde test", True, True, Icon=v("s", "audio-headphones")),
                  "/org/bluez/hci0/dev_2": appareil("00:11:22:33:44:02", "Souris", False, False),
                  "/org/bluez/hci1/dev_1": appareil("00:11:22:33:44:01", "Casque\tde test", False, False)}
        reponse = d.t / "bluez.json"
        reponse.write_text(json.dumps({"type": "a{oa{sa{sv}}}", "data": [objets]}))
        d.faux("busctl", f'case "$*" in *GetManagedObjects*) cat "{reponse}" ;; *) exit 1 ;; esac\n')
        sortie, lances = d.lancer("bt")
        self.assertEqual(sortie.decode(), "bt=00:11:22:33:44:01\tCasque de test\t1\taudio-headphones\t1\n"
                                          "bt=00:11:22:33:44:02\tSouris\t0\t\t0\n")
        self.assertEqual((lances["busctl"], lances["bluetoothctl"]), (1, 0), dict(lances))
        d.faux("busctl", "exit 1\n")
        self.assertEqual(d.lancer("bt")[0], b"")          # BlueZ arrêté ou muet : aucune ligne fausse

    def test_plusieurs_batteries(self):
        d = decor_portable(self)
        poser(d.sys, {"class/power_supply/BAT1/capacity": "10\n", "class/power_supply/BAT1/status": "Discharging\n",
                      "class/power_supply/BAT0/energy_full": "20000000\n", "class/power_supply/BAT1/energy_full": "60000000\n"})
        for etat0, attendu in (("Not charging", "Discharging"), ("Charging", "Charging")):
            (d.sys / "class/power_supply/BAT0/status").write_text(etat0 + "\n")
            # (80 × 20 + 10 × 60) / 80 = 27,5
            self.assertIn(f"batterie=28\nbatterie_etat={attendu}\n", d.lancer("sans-media")[0].decode())


class ChargeProcesseur(unittest.TestCase):
    """Les replis de la page Système : deux lectures à 0,4 s d'écart, comme avant."""

    def setUp(self):
        self.d = decor_portable(self)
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

    def stat_apres(self, ligne):
        f = self.d.t / "stat-apres"
        f.write_text(ligne)
        return str(f)

    def test_repos_plus_grand_que_le_total(self):
        # Fichier incohérent (ou iowait qui recule) : repos +900 pour un total +400 → pas de cpu=-125, mais le repli
        self.prec.write_text(f"{self.maintenant_moins(2)} 1000 100\n")
        sortie, lances = self.lire()
        self.assertEqual(lances["sleep"], 1, dict(lances))
        self.assertNotIn(b"cpu=-", sortie)

    def test_charge_bornee_de_0_a_100(self):
        # Même après les deux lectures du repli, des compteurs qui reculent ne donnent jamais moins de 0 ni plus de 100
        for apres, attendu in (("cpu  100 0 100 1000 300 0 0 0 0 0\n", b"cpu=0\n"),      # repos +300, total +100
                               ("cpu  500 0 100 800 100 0 0 0 0 0\n", b"cpu=100\n")):    # repos -100, total +100
            with self.subTest(apres=apres):
                self.stat.write_text("cpu  300 0 100 800 200 0 0 0 0 0\n")
                self.prec.unlink(missing_ok=True)
                sortie, lances = self.lire(NCT_STAT_APRES=self.stat_apres(apres))
                self.assertEqual(lances["sleep"], 1, dict(lances))
                self.assertIn(attendu, sortie)

    def test_sans_horloge_ni_lecture_ni_ecriture(self):
        # bash sans EPOCHREALTIME : l'instant est inconnu, le fichier n'est ni lu (repli) ni réécrit
        garde = f"{self.maintenant_moins(2)} 1000 800\n"
        self.prec.write_text(garde)
        sortie, lances = self.d.lancer("systeme", env={"NC_PROC_STAT": str(self.stat)}, sans_horloge=True)
        self.assertIn(b"cpu_nom=", sortie)
        self.assertEqual(lances["sleep"], 1, dict(lances))
        self.assertEqual(self.prec.read_text(), garde)
        self.prec.unlink()
        self.d.lancer("systeme", env={"NC_PROC_STAT": str(self.stat)}, sans_horloge=True)
        self.assertFalse(self.prec.exists())
        self.assertEqual([f.name for f in self.d.run.iterdir()], [])

    def test_lien_symbolique_pas_suivi(self):
        # Un lien posé à la place du fichier : remplacé par le renommage, sa cible n'est jamais écrite
        cible = self.d.t / "cible"
        cible.write_text("garde\n")
        self.prec.symlink_to(cible)
        self.lire()
        self.assertEqual(cible.read_text(), "garde\n")
        self.assertFalse(self.prec.is_symlink())
        self.assertEqual(self.prec.read_text().split()[1:], ["1400", "1000"])
        # Aucun temporaire laissé derrière
        self.assertEqual(sorted(f.name for f in self.d.run.iterdir()), ["nc-ile-etat-cpu"])

    def test_temporaire_retire_si_le_renommage_echoue(self):
        # mv qui échoue (disque plein, droits) : le temporaire est supprimé, rien d'autre ne change
        self.d.faux("mv", "exit 1\n")
        sortie, lances = self.lire()
        self.assertIn(b"cpu_nom=", sortie)
        self.assertEqual(lances["rm"], 1, dict(lances))
        self.assertEqual(list(self.d.run.iterdir()), [])

    def test_sans_dossier_de_session(self):
        sortie, lances = self.lire(XDG_RUNTIME_DIR="")
        self.assertEqual(lances["sleep"], 1)
        self.assertFalse(self.prec.exists())


if __name__ == "__main__":
    unittest.main()
