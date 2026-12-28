"""Prévisualisation, mode compatible et profils de nc-ecrans, sans serveur Hyprland ni notification réelle."""
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import tempfile
import unittest

REPO = Path(__file__).resolve().parents[1]
NC_ECRANS = REPO / "home/.local/bin/nc-ecrans"
# Noms absents de /sys/class/drm, pour que les EDID de l'hôte ne participent jamais à l'association.
PC = "eDP-integration"
PROJECTEUR = "HDMI-A-integration-1"
AUTRE = "DP-integration"
SECONDE_PRISE = "HDMI-A-integration-2"
EPSON = r"Seiko Epson Corporation EPSON PJ \x41"

FAUX = r'''
import json
import os
from pathlib import Path
import re
import signal
import sys

racine = Path(os.environ["XDG_RUNTIME_DIR"])
instance = os.environ["HYPRLAND_INSTANCE_SIGNATURE"]
overlay = racine / f"nc-ecrans-{instance}.conf"

def lire(nom):
    return json.loads((racine / nom).read_text())

def note(evenement, **details):
    with (racine / "journal").open("a") as f:
        f.write(json.dumps(dict(evenement=evenement, **details)) + "\n")

def branches(nom):
    absent = (racine / "debranche").read_text() if (racine / "debranche").exists() else ""
    return [m for m in lire(nom) if m["name"] != absent]

scenario = lire("scenario.json")
args = sys.argv[1:]
actuels = branches("actuels.json")
if Path(sys.argv[0]).name == "notify-send":
    if not any("garder=" in arg for arg in args):
        note("notification")
        sys.exit(0)
    note("confirmation", args=args, actifs=[m["name"] for m in actuels if not m["disabled"]])
    if debranche := scenario.get("debrancher_pendant_confirmation"):
        temporaire = racine / "debranche.tmp"
        temporaire.write_text(debranche)
        temporaire.replace(racine / "debranche")
        signal.pause()  # Seul nc-ecrans, en surveillant les sorties, peut interrompre cette question.
    if scenario.get("signal_pendant_confirmation"):
        os.kill(os.getppid(), signal.SIGHUP)
    if scenario.get("notification_muette"):
        signal.pause()
    if scenario.get("signal_pendant_restauration"):
        (racine / "interrompre").touch()
    if choix := scenario.get("choix"):
        print(choix)
    sys.exit(0)

if args == ["monitors", "all", "-j"]:
    a_interrompre = racine / "interrompre"
    if a_interrompre.exists():
        a_interrompre.unlink()
        os.kill(os.getppid(), getattr(signal, scenario["signal_pendant_restauration"]))
    note("moniteurs", branches=[m["name"] for m in actuels])
    print(json.dumps(actuels))
elif args == ["configerrors"]:
    pc_eteint = any(m["name"].startswith("eDP-") and m["disabled"] for m in actuels)
    erreur = scenario.get("erreurs", "")
    print(scenario.get("erreurs_pc_eteint", erreur) if pc_eteint else erreur)
elif args == ["reload"]:
    cibles = {}
    ids = {m["name"]: str(m["id"]) for m in actuels if "id" in m}
    if overlay.exists():
        for ligne in overlay.read_text().splitlines():
            if ligne.startswith("SORTIE\t"):
                _, nom, _, off, mode, pos, scale, transform, mirror, cm, depth, vrr = ligne.split("\t")
                if mirror and scenario.get("id_miroir"):
                    mirror = ids[mirror]
                maj = dict(disabled=off == "1", mirrorOf=mirror or "none")
                if mode:
                    w, h, hz = re.fullmatch(r"(\d+)x(\d+)@([\d.]+)(?:Hz)?", mode).groups()
                    maj.update(width=int(w), height=int(h), refreshRate=float(hz))
                if pos and not pos.startswith("auto"):
                    x, y = pos.split("x")
                    maj.update(x=int(x), y=int(y))
                if scale:
                    maj["scale"] = float(scale)
                if transform:
                    maj["transform"] = int(transform)
                if cm:
                    maj["colorManagementPreset"] = cm
                if depth:
                    maj["currentFormat"] = {"8": "XRGB8888", "10": "XRGB2101010"}[depth]
                auto = pos if pos.startswith("auto-") else ""
                if vrr:
                    maj["vrr"] = int(vrr) != 0
                cibles[nom] = (maj, auto)
    lid = Path(os.environ["NC_LID_DIR"]) / "LID0/state"
    if lid.exists() and "closed" in lid.read_text() and any(
        not nom.startswith("eDP-") and not s["disabled"] and s["mirrorOf"] == "none" for nom, (s, _) in cibles.items()
    ):
        for nom, (s, _) in cibles.items():
            if nom.startswith("eDP-"):
                s["disabled"] = True
    defauts = {m["name"]: m for m in branches("defauts.json")}
    fixes, automatiques = [], []
    for i, m in enumerate(actuels):
        if m["name"] not in cibles:
            actuels[i] = defauts[m["name"]]
            continue
        maj, auto = cibles[m["name"]]
        materiel = scenario.get("materiel_par_defaut", {}).get(m["name"], {})
        m.update({k: v for k, v in materiel.items() if k not in maj})
        if scenario.get("ignorer_sur") == m["name"]:
            maj.pop(scenario["ignorer"], None)
        m.update(maj)
        if not m["disabled"] and m["mirrorOf"] == "none":
            if auto:
                automatiques.append((m, auto))
            else:
                fixes.append(m)

    def taille(m):
        w, h = m["width"], m["height"]
        if m["transform"] % 2:
            w, h = h, w
        return round(w / m["scale"]), round(h / m["scale"])

    for m, auto in automatiques:
        w, h = taille(m)
        m["x"], m["y"] = {
            "auto-left": (min([0] + [e["x"] for e in fixes]) - w, 0),
            "auto-right": (max([0] + [e["x"] + taille(e)[0] for e in fixes]), 0),
            "auto-up": (0, min([0] + [e["y"] for e in fixes]) - h),
            "auto-down": (0, max([0] + [e["y"] + taille(e)[1] for e in fixes])),
        }[auto]
        fixes.append(m)
    (racine / "actuels.json").write_text(json.dumps(actuels))
    note("reload", sorties=actuels)
    print("ok")
else:
    sys.exit(f"appel hyprctl inattendu : {args!r}")
'''


def definition(mode):
    w_h, hz = mode.removesuffix("Hz").split("@")
    w, h = map(int, w_h.split("x"))
    return dict(width=w, height=h, refreshRate=float(hz))


def moniteur(nom, description, serial, mode, position=(0, 0), **options):
    return dict(name=nom, description=description, serial=serial,
                x=position[0], y=position[1], disabled=False, focused=nom == PC,
                scale=1, transform=0, mirrorOf="none", colorManagementPreset="srgb",
                currentFormat="XRGB8888", vrr=False, availableModes=[mode]) | definition(mode) | options


class Projection(unittest.TestCase):
    def setUp(self):
        self.d = Path(self.enterContext(tempfile.TemporaryDirectory(prefix="nc-ecrans-proj-")))
        self.home = self.d / "home"
        self.conf = self.home / ".config/nc/ecrans.conf"
        self.conf.parent.mkdir(parents=True)
        self.conf_avant = f"# réglages personnels\nPRINCIPAL={PC}\nECRAN\tetendre\tdroite\tÉcran débranché\n"
        self.conf.write_text(self.conf_avant)
        self.journal = self.d / "journal"
        self.overlay = self.d / "nc-ecrans-integration.conf"
        faux = self.d / "bin"
        faux.mkdir()
        for nom in ("hyprctl", "notify-send"):
            outil = faux / nom
            outil.write_text(f"#!{sys.executable}\n{FAUX}")
            outil.chmod(0o755)
        self.env = dict(os.environ, HOME=str(self.home), XDG_CONFIG_HOME=str(self.home / ".config"),
                        XDG_CACHE_HOME=str(self.home / ".cache"), XDG_RUNTIME_DIR=str(self.d), TMPDIR=str(self.d),
                        HYPRLAND_INSTANCE_SIGNATURE="integration", NC_LANGUE="fr",
                        NC_LID_DIR=str(self.d / "lid"),
                        DBUS_SESSION_BUS_ADDRESS=f"unix:path={self.d / 'bus-absent'}", PATH=f"{faux}:{os.defpath}")
        self.pc = moniteur(PC, "Écran du PC", "LAPTOP-1", "2560x1600@165.00Hz", (80, -40), scale=1.6)
        self.projecteur = moniteur(
            PROJECTEUR, EPSON, "00000000", "4096x2160@23.98Hz", (-3072, 160), scale=1.25, transform=2,
            make="Seiko Epson Corporation", model="EPSON PJ", colorManagementPreset="hdr", currentFormat="XRGB2101010",
            vrr=True, availableModes=["1280x720@60.00Hz", "4096x2160@23.98Hz", "1920x1080@50.00Hz", "1920x1080@59.94Hz"],
        )
        self.brancher(self.pc, self.projecteur)
        self.scenario()

    def fermer_le_couvercle(self):
        lid = Path(self.env["NC_LID_DIR"]) / "LID0/state"
        lid.parent.mkdir(parents=True, exist_ok=True)
        lid.write_text("state:      closed\n")

    def ecrire(self, nom, contenu):
        (self.d / nom).write_text(json.dumps(contenu))

    def scenario(self, **options):
        self.ecrire("scenario.json", options)

    def brancher(self, *moniteurs):
        self.ecrire("actuels.json", moniteurs)
        # Sans overlay, le rechargement applique la disposition générique, pas la disposition vécue avant l'essai.
        defauts = []
        for i, m in enumerate(moniteurs):
            modes = m["availableModes"]
            signal = definition(modes[0]) if modes else {}
            defauts.append(m | signal | dict(x=i * 2560, y=0, scale=1, transform=0, disabled=False, mirrorOf="none"))
        self.ecrire("defauts.json", defauts)

    def lancer(self, *args, delai=8):
        cmd = [str(NC_ECRANS), *args]
        with subprocess.Popen(cmd, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                              text=True, env=self.env, start_new_session=True) as p:
            try:
                stdout, stderr = p.communicate(timeout=delai)
            except subprocess.TimeoutExpired:
                os.killpg(p.pid, signal.SIGKILL)
                stdout, stderr = p.communicate()
                self.fail(f"{' '.join(cmd)} ne se termine pas : {stdout}{stderr}\n{self.evenements()}")
        self.assertEqual(self.conf.read_text(), self.conf_avant, "la configuration personnelle ne doit pas être modifiée")
        self.resultat = subprocess.CompletedProcess(cmd, p.returncode, stdout, stderr)
        return self.resultat

    def reussit(self, *args):
        resultat = self.lancer(*args)
        self.assertEqual(resultat.returncode, 0, resultat.stdout + resultat.stderr)
        return resultat.stdout

    def etat(self, commande="etat"):
        return json.loads(self.reussit(commande))

    def actuels(self):
        return {m["name"]: m for m in json.loads((self.d / "actuels.json").read_text())}

    def evenements(self, evenement=None):
        lignes = self.journal.read_text().splitlines() if self.journal.exists() else []
        notes = [json.loads(ligne) for ligne in lignes]
        return notes if evenement is None else [e for e in notes if e["evenement"] == evenement]

    def confirmation(self):
        confirmations = self.evenements("confirmation")
        self.assertEqual(len(confirmations), 1, f"{self.resultat!r}\n{self.evenements()}")
        confirmation = confirmations[0]
        args = confirmation["args"]
        self.assertTrue(any(a.startswith(("garder=", "--action=garder=")) for a in args), args)
        self.assertTrue(any(a.startswith(("annuler=", "--action=annuler=")) for a in args), args)
        self.assertTrue("--expire-time=15000" in args or any(
            a in ("-t", "--expire-time") and b == "15000" for a, b in zip(args, args[1:])
        ), args)
        return confirmation

    def test_externe_sans_confirmation_retablit_la_disposition_exacte(self):
        for choix in ("", "annuler"):
            with self.subTest(choix=choix):
                self.journal.unlink(missing_ok=True)
                self.scenario(choix=choix)
                avant = self.actuels()
                self.lancer("external")
                self.assertEqual(self.confirmation()["actifs"], [PROJECTEUR])
                self.assertEqual(self.actuels(), avant)
                self.assertFalse(self.overlay.exists(), "une annulation ne doit pas figer la session")
                self.assertIn(PC, self.evenements("moniteurs")[-1]["branches"], "monitors all doit garder les sorties désactivées")

    def test_miroir_est_aussi_un_essai_annulable(self):
        avant = self.actuels()
        self.lancer("mirror")
        self.confirmation()
        essais = [m for e in self.evenements("reload") for m in e["sorties"] if m["name"] == PROJECTEUR]
        self.assertTrue(any(m["mirrorOf"] == PC for m in essais), essais)
        self.assertEqual(self.actuels(), avant)

    def test_expiration_sans_reponse_ni_signal_ne_fige_pas_la_session(self):
        self.scenario(notification_muette=True)
        avant = self.actuels()
        resultat = self.lancer("externe", delai=22)
        self.assertEqual(resultat.returncode, 0, resultat.stderr)
        self.assertEqual([e["actifs"] for e in self.evenements("confirmation")], [[PROJECTEUR]])
        self.assertEqual(self.actuels(), avant)
        self.assertFalse(self.overlay.exists())

    def test_sighup_retablit_l_affichage(self):
        self.scenario(signal_pendant_confirmation=True)
        avant = self.actuels()
        resultat = self.lancer("externe")
        self.assertNotEqual(resultat.returncode, 0)
        self.assertIn("Essai d’affichage interrompu", resultat.stderr)
        self.assertEqual(self.confirmation()["actifs"], [PROJECTEUR])
        self.assertEqual(self.actuels(), avant)
        self.assertFalse(self.overlay.exists())

    def test_signal_pendant_la_restauration_remet_la_regle_precedente(self):
        for signal_, sauvegarde in (("SIGTERM", False), ("SIGHUP", True)):
            with self.subTest(signal=signal_, sauvegarde=sauvegarde):
                self.brancher(self.pc, self.projecteur)
                self.scenario(choix="garder")
                if sauvegarde:
                    self.reussit("mirror")
                precedent = self.overlay.read_bytes() if sauvegarde else None
                self.scenario(choix="annuler", signal_pendant_restauration=signal_)
                resultat = self.lancer("externe")
                self.assertNotEqual(resultat.returncode, 0)
                self.assertIn("Essai d’affichage interrompu", resultat.stderr)
                self.assertEqual(self.overlay.read_bytes() if self.overlay.exists() else None, precedent)
                self.assertFalse(self.actuels()[PC]["disabled"])

    def test_extension_reveille_et_place_selon_le_mode_et_l_echelle_reels(self):
        pj_reel = definition("1920x1080@60") | {"scale": 1.5, "transform": 0}
        pc_reel = definition("2560x1600@60") | {"scale": 1.6}
        sans_signal = {"width": 0, "height": 0, "refreshRate": 0, "scale": 1, "disabled": True}
        pj = self.projecteur | sans_signal
        for cote, position in (("gauche", (-1280, 0)), ("haut", (0, -720))):
            with self.subTest(cote=cote):
                self.overlay.unlink(missing_ok=True)
                self.brancher(self.pc, pj | {"availableModes": ["4096x2160@24.00Hz", "1920x1080@60Hz"]})
                self.scenario(choix="garder", materiel_par_defaut={PROJECTEUR: pj_reel})
                self.reussit("etendre", cote)
                apres = self.actuels()
                self.assertEqual((apres[PROJECTEUR]["x"], apres[PROJECTEUR]["y"]), position)
                self.assertEqual((apres[PC]["x"], apres[PC]["y"]), (0, 0))
        self.overlay.unlink()
        self.brancher(self.pc | sans_signal, self.projecteur)
        self.scenario(choix="garder", materiel_par_defaut={PC: pc_reel})
        self.reussit("etendre", "droite")
        self.assertEqual(self.actuels()[PROJECTEUR]["x"], 1600)

    def test_extension_change_de_cote_sans_rejouer_la_meme_disposition(self):
        self.scenario(choix="garder")
        for cote in ("gauche", "haut", "haut"):
            self.reussit("etendre", cote)
        self.assertEqual(len(self.evenements("confirmation")), 2)
        self.assertLess(self.actuels()[PROJECTEUR]["y"], self.actuels()[PC]["y"])

    def test_notify_send_absent_ne_change_pas_l_affichage(self):
        faux = self.d / "bin"
        (faux / "notify-send").unlink()
        (faux / "python3").symlink_to(sys.executable)
        self.env["PATH"] = str(faux)
        avant = self.actuels()
        resultat = self.lancer("externe")
        self.assertNotEqual(resultat.returncode, 0)
        self.assertIn("Installe notify-send", resultat.stderr)
        self.assertEqual(self.actuels(), avant)
        self.assertEqual(self.evenements("reload"), [])

    def test_couvercle_ferme_etendre_ne_rallume_pas_le_portable(self):
        self.fermer_le_couvercle()
        for args in (("etendre", "gauche"), ("compatible", "etendre", PROJECTEUR, "gauche")):
            with self.subTest(args=args):
                autre = moniteur(AUTRE, "ASUS", "ASUS-2", "2560x1440@60Hz", (0, 0))
                self.brancher(self.pc | dict(disabled=True), autre, self.projecteur)
                self.scenario(choix="garder")
                self.reussit(*args)
                apres = self.actuels()
                self.assertTrue(apres[PC]["disabled"])
                self.assertFalse(apres[PROJECTEUR]["disabled"])
                self.assertLess(apres[PROJECTEUR]["x"], apres[AUTRE]["x"])

    def test_couvercle_ferme_miroir_utilise_un_bureau_externe_ou_refuse(self):
        self.fermer_le_couvercle()
        self.brancher(self.pc | dict(disabled=True), self.projecteur)
        for args in (("miroir",), ("compatible", "miroir", PROJECTEUR)):
            with self.subTest(args=args):
                resultat = self.lancer(*args)
                self.assertNotEqual(resultat.returncode, 0)
                self.assertIn("Ouvre le couvercle", resultat.stderr)
        self.assertEqual(self.evenements("reload"), [])
        autre = moniteur(AUTRE, "ASUS", "ASUS-2", "2560x1440@60Hz", (0, 0))
        self.brancher(self.pc | dict(disabled=True), self.projecteur, autre)
        self.scenario(choix="garder")
        self.reussit("compatible", "miroir", PROJECTEUR)
        self.assertEqual(self.actuels()[PROJECTEUR]["mirrorOf"], AUTRE)
        self.assertTrue(self.actuels()[PC]["disabled"])

    def test_miroir_par_id_hyprland_peut_etre_garde_puis_retabli(self):
        self.brancher(self.pc | {"id": 0}, self.projecteur | {"id": 1})
        self.scenario(choix="garder", id_miroir=True)
        self.reussit("mirror")
        avant = self.actuels()
        self.assertEqual(avant[PROJECTEUR]["mirrorOf"], "0")
        self.assertEqual(self.etat()["mode"], "miroir")
        sauvegarde = self.overlay.read_bytes()
        self.scenario(choix="annuler", id_miroir=True)
        self.reussit("extend", "left")
        self.assertEqual(self.actuels(), avant)
        self.assertEqual(self.overlay.read_bytes(), sauvegarde)

    def test_externe_garde_puis_verifier_rallume_le_pc_au_debranchement(self):
        self.scenario(choix="garder")
        self.reussit("second")
        self.assertEqual(self.confirmation()["actifs"], [PROJECTEUR])
        self.assertTrue(self.actuels()[PC]["disabled"])
        self.assertTrue(self.overlay.exists())
        etat = self.etat("status")
        self.assertEqual(etat["mode"], "externe")
        self.assertFalse(etat["principal"]["actif"])
        self.assertEqual([(e["nom"], e["description"], e["actif"]) for e in etat["externes"]], [(PROJECTEUR, EPSON, True)])
        self.assertTrue({"position", "logo", "distribution", "sansfil"}.issubset(etat))
        (self.d / "debranche").write_text(PROJECTEUR)
        self.reussit("verifier")
        self.assertFalse(self.actuels()[PC]["disabled"])
        self.assertEqual(len(self.evenements("confirmation")), 1, "le secours ne doit pas demander confirmation")

    def test_debranchement_pendant_la_question_retablit_le_pc(self):
        self.scenario(debrancher_pendant_confirmation=PROJECTEUR)
        self.lancer("externe")
        self.assertEqual(self.confirmation()["actifs"], [PROJECTEUR])
        self.assertTrue(any(e["branches"] == [PC] for e in self.evenements("moniteurs")))
        self.assertEqual(self.actuels(), {PC: self.pc})

    def test_nouvelle_erreur_hyprland_annule_mais_pas_une_erreur_ancienne(self):
        avant = self.actuels()
        self.scenario(choix="garder", erreurs="perso.lua: erreur existante", erreurs_pc_eteint="overlay: nouvelle erreur")
        self.assertNotEqual(self.lancer("externe").returncode, 0)
        self.assertEqual(self.actuels(), avant)
        self.assertEqual(self.evenements("confirmation"), [])
        self.scenario(choix="garder", erreurs="perso.lua: erreur existante")
        self.reussit("externe")
        self.confirmation()
        self.assertTrue(self.actuels()[PC]["disabled"])

    def test_compatible_1080p_preserve_les_options_des_autres_sorties(self):
        autre = moniteur(AUTRE, "ASUS", "ASUS-2", "2560x1440@143.97Hz", (2400, 0),
                         colorManagementPreset="hdr", currentFormat="XRGB2101010", vrr=True)
        self.brancher(self.pc, self.projecteur, autre)
        compatibles = {e["nom"]: e for e in self.etat()["compatibles"]}
        self.assertEqual(compatibles[PROJECTEUR]["description"], EPSON)
        self.assertEqual(compatibles[PROJECTEUR]["mode"].removesuffix("Hz"), "1920x1080@59.94")
        self.scenario(choix="garder")
        self.reussit("compatible", "etendre", PROJECTEUR, "gauche")
        self.confirmation()
        apres = self.actuels()
        pj = apres[PROJECTEUR]
        self.assertEqual((pj["width"], pj["height"], pj["refreshRate"]), (1920, 1080, 59.94))
        self.assertLess(pj["x"], apres[PC]["x"])
        self.assertFalse(pj["vrr"])
        self.assertEqual(pj["currentFormat"], "XRGB8888")
        self.assertEqual(pj["colorManagementPreset"], "srgb")
        for champ in ("colorManagementPreset", "currentFormat", "vrr"):
            self.assertEqual(apres[AUTRE][champ], autre[champ], champ)
            self.assertEqual(apres[PC][champ], self.pc[champ], champ)

    def test_extension_compatible_libere_le_bord_sans_deplacer_les_autres_ecrans(self):
        autre = moniteur(AUTRE, "ASUS", "ASUS-2", "2560x1440@143.97Hz", (1680, -40))
        self.brancher(self.pc, self.projecteur, autre)
        self.scenario(choix="garder")
        self.reussit("compatible", "etendre", PROJECTEUR, "droite")
        apres = self.actuels()
        self.assertEqual(apres[PROJECTEUR]["x"], 4240)
        self.assertEqual(apres[AUTRE], autre)
        self.assertEqual(apres[PC], self.pc)

    def test_un_mode_compatible_deja_garde_ne_coupe_pas_a_nouveau_la_sortie(self):
        self.scenario(choix="garder")
        for _ in range(2):
            self.reussit("compatible", "miroir", PROJECTEUR)
        self.assertEqual(len(self.evenements("reload")), 1)
        self.confirmation()

    def test_compatible_prefere_720p_pres_de_60_hz_a_1080p30(self):
        modes = ["4096x2160@23.98Hz", "1920x1080@30.00Hz", "1280x720@59.94Hz"]
        self.brancher(self.pc, self.projecteur | {"availableModes": modes})
        compatible, = self.etat()["compatibles"]
        self.assertEqual(compatible["mode"].removesuffix("Hz"), "1280x720@59.94")
        self.scenario(choix="garder")
        self.reussit("compatible", "miroir", PROJECTEUR)
        self.confirmation()
        pj = self.actuels()[PROJECTEUR]
        self.assertEqual((pj["width"], pj["height"], pj["refreshRate"], pj["mirrorOf"]), (1280, 720, 59.94, PC))

    def test_compatible_ne_fabrique_pas_un_mode_non_annonce(self):
        for modes in ([], ["4096x2160@23.98Hz", "1920x1080@30.00Hz"]):
            with self.subTest(modes=modes):
                self.brancher(self.pc, self.projecteur | {"availableModes": modes})
                self.assertEqual(self.etat()["compatibles"], [])
                avant = self.actuels()
                self.assertNotEqual(self.lancer("compatible", "miroir", PROJECTEUR).returncode, 0)
                self.assertEqual(self.actuels(), avant)
                self.assertEqual(self.evenements("confirmation"), [])

    def test_option_ignoree_par_hyprland_annule_le_mode_compatible(self):
        self.scenario(choix="garder", ignorer_sur=PROJECTEUR, ignorer="vrr")
        avant = self.actuels()
        self.assertNotEqual(self.lancer("compatible", "etendre", PROJECTEUR).returncode, 0)
        essais = [m for e in self.evenements("reload") for m in e["sorties"] if m["name"] == PROJECTEUR]
        self.assertTrue(any(m["width"] == 1920 and m["vrr"] for m in essais), essais)
        self.assertEqual(self.actuels(), avant)
        self.assertEqual(self.evenements("confirmation"), [])

    def test_profil_persistant_retrouve_le_projecteur_sur_une_autre_prise(self):
        nom = "Salle des fêtes"
        projecteur = self.projecteur | {"serial": "Epson-Salle-23"}
        self.brancher(self.pc, projecteur)
        self.assertTrue(self.etat()["peutEnregistrer"])
        self.reussit("profil-enregistrer", nom)
        self.assertEqual(self.etat()["profils"], [{"nom": nom, "disponible": True, "ambigu": False}])
        self.brancher(self.pc)
        profil, = self.etat()["profils"]
        self.assertFalse(profil["disponible"])
        self.brancher(self.pc, projecteur | dict(name=SECONDE_PRISE, x=2560, y=0, transform=0,
                                                width=1920, height=1080, refreshRate=59.94))
        self.scenario(choix="garder")
        self.reussit("profil-appliquer", nom)
        self.confirmation()
        self.assertEqual(self.actuels(), {PC: self.pc, SECONDE_PRISE: projecteur | {"name": SECONDE_PRISE}})
        self.reussit("profil-supprimer", nom)
        self.assertEqual(self.etat()["profils"], [])

    def test_un_profil_ne_devine_pas_entre_deux_epson_identiques(self):
        nom = "Salle Epson"
        # Le nombre de sorties et leurs noms sont inchangés : seul le modèle (commun aux deux) est identifiable.
        autre = self.projecteur | dict(name=SECONDE_PRISE, x=3000)
        self.brancher(self.pc, self.projecteur, autre)
        self.reussit("profil-enregistrer", nom)
        self.brancher(self.pc, self.projecteur | {"x": 3000}, autre | {"x": -3072})
        self.assertEqual(self.etat()["profils"], [{"nom": nom, "disponible": False, "ambigu": True}])
        avant = self.actuels()
        self.scenario(choix="garder")
        self.assertNotEqual(self.lancer("profil-appliquer", nom).returncode, 0)
        self.assertEqual(self.actuels(), avant)
        self.assertEqual(self.evenements("confirmation"), [])

    def edid_drm(self, nom, interface):
        drm = self.d / "drm"
        self.env["NC_DRM_DIR"] = str(drm)
        chemin = drm / f"card0-{nom}/edid"
        chemin.parent.mkdir(parents=True, exist_ok=True)
        edid = bytearray.fromhex(
            "00 ff ff ff ff ff ff 00 4c 2d 01 00 78 56 34 12 01 22 01 04 80 34 1d 78 "
            "0a ee 91 a3 54 4c 99 26 0f 50 54 00 00 00"
        )
        edid.extend(b"\x01\x01" * 8)  # pas de timings standard supplémentaires
        edid.extend(bytes.fromhex("02 3a 80 18 71 38 2d 40 58 2c 45 00 fd 1e 11 00 00 1e"))
        edid.extend(b"\x00\x00\x00\xfc\x00EPSON PJ\n    ")
        edid.extend(b"\x00\x00\x00\xff\x00PROJ-1234\n   ")
        edid.extend(b"\x00\x00\x00\x10" + b"\x00" * 15)  # bloc inutilisé, puis compteur d'extensions
        edid[20] = interface
        edid.append(-sum(edid) % 256)
        chemin.write_bytes(edid)

    def test_profil_reconnait_le_meme_numero_de_serie_avec_un_edid_hdmi_ou_dp(self):
        projecteur = self.projecteur | {"serial": "PROJ-1234"}
        self.edid_drm(PROJECTEUR, 0x82)  # HDMI-a
        self.edid_drm(AUTRE, 0x85)  # DisplayPort
        self.brancher(self.pc, projecteur)
        self.reussit("profil-enregistrer", "Salle")
        # Le changement de prise et de disposition courante ne doit pas empêcher le rappel.
        self.brancher(self.pc, projecteur | dict(name=AUTRE, x=2560, y=0))
        self.assertEqual(self.etat()["profils"], [{"nom": "Salle", "disponible": True, "ambigu": False}])
        self.scenario(choix="garder")
        self.reussit("profil-appliquer", "Salle")
        self.assertEqual(self.actuels()[AUTRE], projecteur | {"name": AUTRE})

    def test_profil_prefere_l_edid_exact_aux_concurrents_avec_la_meme_serie(self):
        premier = self.projecteur | {"serial": "PROJ-1234"}
        second = premier | dict(name=SECONDE_PRISE, x=3000)
        self.edid_drm(PROJECTEUR, 0x82)
        self.edid_drm(SECONDE_PRISE, 0x85)
        self.brancher(self.pc, premier, second)
        self.reussit("profil-enregistrer", "Deux projecteurs")
        self.edid_drm(PROJECTEUR, 0x85)
        self.edid_drm(SECONDE_PRISE, 0x82)
        self.assertEqual(self.etat()["profils"], [{"nom": "Deux projecteurs", "disponible": True, "ambigu": False}])
        self.scenario(choix="garder")
        self.reussit("profil-appliquer", "Deux projecteurs")
        self.assertEqual(self.actuels()[PROJECTEUR]["x"], second["x"])
        self.assertEqual(self.actuels()[SECONDE_PRISE]["x"], premier["x"])
        # Deux empreintes nouvelles laissent deux candidats de même rang pour chaque sortie.
        self.edid_drm(PROJECTEUR, 0x81)
        self.edid_drm(SECONDE_PRISE, 0x83)
        self.assertEqual(self.etat()["profils"], [{"nom": "Deux projecteurs", "disponible": False, "ambigu": True}])
        avant = self.actuels()
        self.assertNotEqual(self.lancer("profil-appliquer", "Deux projecteurs").returncode, 0)
        self.assertEqual(self.actuels(), avant)

    def test_profil_ne_remplace_pas_une_identite_par_le_modele_seul(self):
        for ancienne, nouvelle, edid in (("PROJ-1234", "00000000", None),
                                          ("00000000", "PROJ-1234", None),
                                          ("00000000", "00000000", 0x85)):
            with self.subTest(ancienne=ancienne, nouvelle=nouvelle, edid=edid):
                self.edid_drm(PROJECTEUR, 0x82)
                if edid is not None:
                    self.edid_drm(AUTRE, edid)
                self.brancher(self.pc, self.projecteur | {"serial": ancienne})
                self.reussit("profil-enregistrer", "Salle")
                self.brancher(self.pc, self.projecteur | dict(name=AUTRE, serial=nouvelle))
                self.assertEqual(self.etat()["profils"], [{"nom": "Salle", "disponible": False, "ambigu": True}])

    def test_compatible_choisit_les_frequences_proches_sans_reformater_le_mode(self):
        for annonces, attendu in (
            (["1920x1080@50Hz", "1920x1080@59.940Hz", "1920x1080@60.000Hz"], "1920x1080@60.000"),
            (["1920x1080@59.980Hz", "1920x1080@59.950Hz"], "1920x1080@59.950"),
            (["1280x720@60Hz", "1920x1080@49.980Hz"], "1920x1080@49.980"),
            (["1280x720@60Hz", "1920x1080@60.100Hz"], "1920x1080@60.100"),
            (["1920x1080@60.101Hz", "1280x720@59.840Hz"], "1280x720@59.840"),
        ):
            with self.subTest(annonces=annonces):
                self.brancher(self.pc, self.projecteur | {"availableModes": annonces})
                compatible, = self.etat()["compatibles"]
                self.assertEqual(compatible["mode"], attendu)
        self.scenario(choix="garder")
        self.reussit("compatible", "miroir", PROJECTEUR)
        self.assertEqual(self.actuels()[PROJECTEUR]["refreshRate"], 59.84)
        self.assertIn("\t1280x720@59.840\t", self.overlay.read_text())

    def test_etat_ignore_un_fichier_de_profils_de_schema_invalide(self):
        chemin = self.conf.with_name("profils-ecrans.json")
        self.reussit("profil-enregistrer", "Salle")
        valide = chemin.read_text()
        sans_serie = json.loads(valide)
        del sans_serie["Salle"]["identites"][PC]["serie"]
        mauvaise_echelle = json.loads(valide)
        mauvaise_echelle["Salle"]["ecrans"][PC]["scale"] = []
        mauvais_mode = json.loads(valide)
        mauvais_mode["Salle"]["ecrans"][PC]["mode"] = 60
        ecran_manquant = json.loads(valide)
        del ecran_manquant["Salle"]["ecrans"][PC]
        for contenu in (b"", b"\xff", b'{"Salle":', b"[]", b'{"Salle":{}}',
                        *(json.dumps(profils).encode() for profils in
                          (sans_serie, mauvaise_echelle, mauvais_mode, ecran_manquant))):
            with self.subTest(contenu=contenu):
                chemin.write_bytes(contenu)
                etat = self.etat()
                self.assertEqual(etat["profils"], [])
                self.assertEqual(etat["principal"]["nom"], PC)
                self.assertEqual(etat["compatibles"][0]["nom"], PROJECTEUR)

    def test_fichier_de_profils_corrompu_preserve_par_les_ecritures_et_n_empeche_pas_le_mode_pc(self):
        chemin = self.conf.with_name("profils-ecrans.json")
        corrompu = b'{"Salle":[]}\n'
        chemin.write_bytes(corrompu)
        resultat = self.lancer("profil-enregistrer", "Nouveau")
        self.assertNotEqual(resultat.returncode, 0)
        self.assertIn("profils-ecrans.json illisible ou invalide", resultat.stderr)
        self.assertEqual(chemin.read_bytes(), corrompu)
        self.env["NC_LANGUE"] = "en"
        resultat = self.lancer("profil-supprimer", "Salle")
        self.assertNotEqual(resultat.returncode, 0)
        self.assertIn("unreadable or invalid", resultat.stderr)
        self.assertEqual(chemin.read_bytes(), corrompu)
        self.scenario(choix="garder")
        self.reussit("pc")
        self.assertEqual(self.etat()["mode"], "pc")
        self.assertEqual(chemin.read_bytes(), corrompu)

    def test_confirmation_ecran_urgente_avec_delai_complet(self):
        self.scenario(choix="garder")
        self.reussit("etendre", "gauche")
        conf = [e for e in map(json.loads, self.journal.read_text().splitlines()) if e["evenement"] == "confirmation"]
        self.assertEqual(len(conf), 1)
        args = conf[0]["args"]
        self.assertEqual(args[args.index("-u") + 1], "critical")
        self.assertEqual(args[args.index("-t") + 1], "15000")

    def test_etat_expose_geometrie_et_modes_pour_agencement_visuel(self):
        etat = self.etat()
        p = etat["principal"]
        self.assertEqual(p["nom"], PC)
        self.assertTrue(p["principal"])
        self.assertEqual((p["x"], p["y"]), (80, -40))
        self.assertAlmostEqual(p["echelle"], 1.6)
        self.assertEqual(p["rotation"], 0)
        self.assertIn("2560x1600@165.00", p["modes"])
        ext = etat["externes"][0]
        self.assertEqual(ext["nom"], PROJECTEUR)
        self.assertEqual(ext["modele"], "EPSON PJ")
        self.assertEqual((ext["x"], ext["y"]), (-3072, 160))
        self.assertAlmostEqual(ext["echelle"], 1.25)
        self.assertEqual(ext["rotation"], 2)
        self.assertIn("1920x1080@59.94", ext["modes"])

    def test_disposition_personnalisee_position_echelle_rotation_et_annulation(self):
        payload = json.dumps({
            PC: {"x": 0, "y": 0, "scale": 1.25, "transform": 0, "disabled": False, "mirror": ""},
            PROJECTEUR: {"x": -1920, "y": 120, "scale": 1.0, "transform": 1, "mode": "1920x1080@59.94",
                         "disabled": False, "mirror": ""},
        })
        self.scenario(choix="garder")
        self.reussit("disposition", payload)
        act = self.actuels()
        self.assertEqual((act[PC]["x"], act[PC]["y"]), (0, 0))
        self.assertAlmostEqual(act[PC]["scale"], 1.25)
        self.assertEqual((act[PROJECTEUR]["x"], act[PROJECTEUR]["y"]), (-1920, 120))
        self.assertAlmostEqual(act[PROJECTEUR]["scale"], 1.0)
        self.assertEqual(act[PROJECTEUR]["transform"], 1)
        self.assertEqual((act[PROJECTEUR]["width"], act[PROJECTEUR]["height"]), (1920, 1080))

        # Annulation : revient à l'état précédent
        annule = json.dumps({
            PC: {"x": 0, "y": 0, "scale": 1.5, "transform": 0, "disabled": False, "mirror": ""},
            PROJECTEUR: {"x": 1920, "y": 0, "scale": 1.0, "transform": 0, "disabled": False, "mirror": ""},
        })
        self.scenario(choix="annuler")
        self.reussit("disposition", annule)
        act_apres = self.actuels()
        self.assertAlmostEqual(act_apres[PC]["scale"], 1.25)
        self.assertEqual((act_apres[PROJECTEUR]["x"], act_apres[PROJECTEUR]["y"]), (-1920, 120))

    def test_disposition_rejette_entrees_invalides(self):
        invalides = (
            "{",
            "{}",
            json.dumps({"INCONNU-1": {"x": 0, "y": 0}}),
            json.dumps({PC: {"disabled": True}, PROJECTEUR: {"disabled": True}}),
            json.dumps({PC: {"scale": 0.1}}),
            json.dumps({PC: {"transform": 9}}),
            json.dumps({PC: {"mirror": PROJECTEUR}, PROJECTEUR: {"mirror": PC}}),
        )
        for brut in invalides:
            with self.subTest(brut=brut):
                res = self.lancer("disposition", brut)
                self.assertNotEqual(res.returncode, 0)

    def test_confirmation_par_stdin_garder_et_annuler(self):
        payload = json.dumps({
            PC: {"x": 0, "y": 0, "scale": 1.25, "transform": 0, "disabled": False, "mirror": ""},
            PROJECTEUR: {"x": -1920, "y": 0, "scale": 1.0, "transform": 0, "mode": "1920x1080@59.94",
                         "disabled": False, "mirror": ""},
        })
        p = subprocess.Popen([str(NC_ECRANS), "--confirmer-stdin", "disposition", payload],
                             stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                             text=True, env=self.env)
        ligne = p.stdout.readline().strip()
        self.assertEqual(ligne, "ATTENTE_CONFIRMATION")
        p.stdin.write("garder\n")
        p.stdin.flush()
        _, err = p.communicate(timeout=5)
        self.assertEqual(p.returncode, 0, err)
        self.assertEqual(self.actuels()[PROJECTEUR]["x"], -1920)
        self.assertEqual(self.evenements("confirmation"), [])

        # Annulation par stdin : revient à l'état précédent
        annule = json.dumps({
            PC: {"x": 0, "y": 0, "scale": 1.5, "transform": 0, "disabled": False, "mirror": ""},
            PROJECTEUR: {"x": 2000, "y": 0, "scale": 1.0, "transform": 0, "disabled": False, "mirror": ""},
        })
        p2 = subprocess.Popen([str(NC_ECRANS), "--confirmer-stdin", "disposition", annule],
                              stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                              text=True, env=self.env)
        self.assertEqual(p2.stdout.readline().strip(), "ATTENTE_CONFIRMATION")
        p2.stdin.write("annuler\n")
        p2.stdin.flush()
        _, err2 = p2.communicate(timeout=5)
        self.assertEqual(p2.returncode, 0, err2)
        self.assertEqual(self.actuels()[PROJECTEUR]["x"], -1920)


if __name__ == "__main__":
    unittest.main()
