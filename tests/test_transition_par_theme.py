"""Mémoire des transitions : vraie commande, faux HOME et faux outils des tests de thèmes."""
import fcntl
import json
import shutil
import stat
import subprocess
import time

from tests.test_themes import Base, BIN

CLE = "BUREAUX_TRANSITION"
MEMOIRE = CLE + "_THEMES"


class BaseTransition(Base):
    def setUp(self):
        super().setUp()
        self.conf = self.home / ".config/nc/reglages.conf"
        for k in ("HYPRLAND_INSTANCE_SIGNATURE", "WAYLAND_DISPLAY", "DISPLAY"):
            self.env.pop(k, None)
        # Même les appels d'application ne peuvent atteindre la session réelle.
        for nom in ("nc-theme-sync", "nc-icones", "nc-firefox"):
            p = self.home / ".local/bin" / nom
            p.write_text("#!/bin/sh\nexit 0\n")
        self.commande("set", "STYLE", "nord")

    def commande(self, *args):
        r = self.nc(*args)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        return r.stdout.strip()

    def choix(self, valeur):
        self.commande("set", CLE, valeur)

    def theme(self, nom):
        self.commande("set", "STYLE", nom)

    def origine(self, nom):
        return json.loads((self.themes / (nom + ".json")).read_text())["reglages"].get(CLE, "auto")

    def lignes(self):
        return dict(l.split("=", 1) for l in self.conf.read_text().splitlines() if "=" in l and not l.startswith("#"))

    def memoire(self):
        return json.loads(self.lignes().get(MEMOIRE, "{}"))

    def verifier(self, attendu):
        self.assertEqual(self.commande("get", CLE), attendu)
        # Même valeur pour les lecteurs de fichiers (Hyprland et l'île).
        self.assertEqual(self.lignes().get(CLE, self.lignes_style().get(CLE, "auto")), attendu)


class TransitionParTheme(BaseTransition):
    def test_regle_01_choix_limite_au_theme(self):
        self.choix("page")
        self.verifier("page")
        self.assertEqual(self.memoire(), {"nord": "page"})

    def test_regle_02_changer_de_theme(self):
        self.choix("page")
        self.theme("oled")
        self.verifier(self.origine("oled"))

    def test_regle_02_remise_du_style_et_theme_sans_transition(self):
        self.theme("noctalia")
        self.choix("page")
        self.theme("nord")
        self.choix("pluie")
        self.commande("reset", "STYLE")
        self.verifier("page")
        self.commande("reset", CLE)
        self.verifier("auto")
        self.theme("nord")
        self.verifier("pluie")
        self.theme("noctalia")
        self.verifier("auto")

    def test_regle_03_retour_au_premier_theme(self):
        self.choix("page")
        self.theme("oled")
        self.choix("fondu")
        self.theme("nord")
        self.verifier("page")

    def test_regle_04_remise_seulement_du_theme_actif(self):
        self.choix("page")
        self.theme("oled")
        self.choix("fondu")
        self.commande("reset", CLE)
        self.verifier(self.origine("oled"))
        self.assertEqual(self.memoire(), {"nord": "page"})
        self.theme("nord")
        self.verifier("page")

    def test_regle_05_choisir_l_origine_efface_la_memoire(self):
        self.choix("page")
        self.theme("oled")
        self.choix("fondu")
        self.theme("nord")
        self.choix(self.origine("nord"))
        self.assertNotIn(CLE, self.lignes())
        self.assertEqual(self.memoire(), {"oled": "fondu"})
        self.theme("oled")
        self.verifier("fondu")

    def test_regle_06_reapplication_et_mise_a_jour_du_theme(self):
        self.choix("page")
        self.theme("oled")
        self.choix("fondu")
        p = self.themes / "oled.json"
        for nouvelle in ("fondu", "paravent"):
            d = json.loads(p.read_text()); d["reglages"][CLE] = nouvelle
            p.write_text(json.dumps(d))
            self.commande("appliquer")
            self.verifier("fondu")
            self.assertEqual(self.memoire().get("oled"), "fondu")
        self.theme("nord")
        self.verifier("page")
        self.assertEqual(self.memoire(), {"nord": "page", "oled": "fondu"})

    def test_regle_07_reprise_ancien_choix_avant_changement(self):
        self.conf.write_text("STYLE=nord\nBUREAUX_TRANSITION=page\n")
        self.theme("oled")
        self.verifier(self.origine("oled"))
        self.theme("nord")
        self.verifier("page")
        self.assertEqual(self.memoire(), {"nord": "page"})

    def test_regle_07_reprise_pendant_reapplication(self):
        self.conf.write_text("STYLE=nord\nBUREAUX_TRANSITION=page\n")
        self.commande("appliquer")
        self.assertEqual(self.memoire(), {"nord": "page"})
        self.theme("oled")
        self.verifier(self.origine("oled"))

    def test_regle_08_entrees_inconnues_et_memoire_abimee(self):
        for memoire in ('{"nord":"retiree","oled":"fondu","absent":"page"}',
                        '{"nord":[],"oled":"fondu"}', '[]', 'null', 'mal ecrit'):
            with self.subTest(memoire=memoire):
                self.conf.write_text("STYLE=nord\nBUREAUX_TRANSITION=retiree\n" + MEMOIRE + "=" + memoire + "\n")
                self.assertEqual(self.commande("get", CLE), self.origine("nord"))
                self.commande("appliquer")
                self.verifier(self.origine("nord"))
                self.theme("oled")
                self.verifier("fondu" if '"oled"' in memoire else self.origine("oled"))
                attendu = json.loads(memoire) if memoire.startswith("{") else {}
                self.assertEqual(self.memoire(), attendu)  # ignoré à la lecture ne veut pas dire effacé

    def test_regle_09_remise_totale_efface_toute_la_memoire(self):
        self.choix("page")
        self.theme("oled")
        self.choix("fondu")
        self.assertEqual(self.memoire(), {"nord": "page", "oled": "fondu"})
        self.commande("reset")
        self.assertEqual(self.lignes(), {})
        self.theme("nord")
        self.verifier(self.origine("nord"))
        self.theme("oled")
        self.verifier(self.origine("oled"))

    def test_regle_10_verrou_relecture_et_ecriture_atomique(self):
        self.choix("page")
        self.conf.chmod(0o640)
        inode = self.conf.stat().st_ino
        with (self.conf.parent / "reglages.conf.lock").open("a") as verrou:
            fcntl.flock(verrou, fcntl.LOCK_EX)
            p = subprocess.Popen([str(self.home / ".local/bin/nc-reglages"), "set", CLE, "pluie"],
                                 env=self.env, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
            try:
                time.sleep(0.3)
                self.assertIsNone(p.poll(), "l'écriture doit attendre le verrou")
                with self.conf.open("a") as f:
                    f.write('AUTRE_CHOIX=garde\n' + MEMOIRE + '={"nord":"page","oled":"fondu"}\n')
            finally:
                fcntl.flock(verrou, fcntl.LOCK_UN)
                out, err = p.communicate(timeout=60)
        self.assertEqual(p.returncode, 0, out + err)
        self.assertEqual(self.lignes()["AUTRE_CHOIX"], "garde")
        self.assertEqual(self.memoire(), {"nord": "pluie", "oled": "fondu"})
        self.assertNotEqual(self.conf.stat().st_ino, inode)
        self.assertEqual(stat.S_IMODE(self.conf.stat().st_mode), 0o640)
        self.assertEqual(list(self.conf.parent.glob(".reglages-*.tmp")), [])

    def test_contexte_affiche_controle_apres_attente_du_verrou(self):
        memoire = {"nord": "pluie", "oled": "fondu"}
        for action in ("set", "reset"):
            with self.subTest(action=action):
                self.conf.write_text("STYLE=nord\n" + CLE + "=pluie\n" + MEMOIRE + "=" + json.dumps(memoire) + "\n")
                args = [action, CLE] + ([self.origine("nord")] if action == "set" else []) + ["--theme-affiche", "nord"]
                with (self.conf.parent / "reglages.conf.lock").open("a") as verrou:
                    fcntl.flock(verrou, fcntl.LOCK_EX)
                    p = subprocess.Popen([str(self.home / ".local/bin/nc-reglages"), *args], env=self.env,
                                         stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
                    try:
                        time.sleep(0.3)
                        self.assertIsNone(p.poll(), "l'écriture attend le verrou")
                        self.conf.write_text("STYLE=oled\n" + CLE + "=fondu\n" + MEMOIRE + "=" + json.dumps(memoire) + "\n")
                        avant = self.conf.read_bytes()
                    finally:
                        fcntl.flock(verrou, fcntl.LOCK_UN)
                        out, err = p.communicate(timeout=60)
                self.assertNotEqual(p.returncode, 0, out + err)
                self.assertIn("Le thème a changé", err)
                self.assertEqual(self.conf.read_bytes(), avant)
                self.assertEqual(self.memoire(), memoire)

    def test_contexte_mal_forme_ne_remet_aucun_reglage(self):
        self.choix("pluie")
        self.theme("oled")
        self.choix("fondu")
        self.theme("nord")
        avant = self.conf.read_bytes()
        formes = (
            ("reset", CLE, "--theme-affiche"),
            ("reset", "--theme-affiche", "nord"),
            ("reset", CLE, "--theme-affiche=nord"),
            ("set", CLE, "page", "--theme-affiche", ""),
            ("reset", CLE, "--theme-affiche", ""),
            ("set", CLE, "page", "--theme-affiche", "   "),
            ("reset", CLE, "--theme-affiche", "   "),
            ("reset", "DOCK", "--theme-affiche", "nord"),
            ("set", "DOCK", "non", "--theme-affiche", "nord"),
            ("reset", CLE, "--theme-affiche", "nord", "extra"),
            ("set", CLE, "page", "--theme-affiche", "nord", "extra"),
            ("set", CLE, "page", "--theme-affiche=nord"),
            ("set", CLE, "page", "--theme-affiche-inconnu", "nord"),
            ("get", CLE, "--theme-affiche", "nord"),
            ("reset", CLE, "--theme-affiche", "nord", "--theme-affiche", "nord"),
        )
        for args in formes:
            with self.subTest(args=args):
                self.conf.write_bytes(avant)
                r = self.nc(*args)
                self.assertEqual(self.conf.read_bytes(), avant, r.stdout + r.stderr)
                self.assertNotEqual(r.returncode, 0, r.stdout + r.stderr)
                self.assertIn("contexte de thème invalide", r.stderr)

    def test_reset_arguments_en_trop_ne_remet_aucun_reglage(self):
        self.choix("pluie")
        avant = self.conf.read_bytes()
        for args in (("reset", "DOCK", "extra"), ("reset", CLE, "extra"), ("reset", "DOCK", "non", "extra")):
            with self.subTest(args=args):
                self.conf.write_bytes(avant)
                r = self.nc(*args)
                self.assertEqual(self.conf.read_bytes(), avant, r.stdout + r.stderr)
                self.assertNotEqual(r.returncode, 0, r.stdout + r.stderr)
                self.assertIn("reset", r.stderr)

    def test_cli_sans_contexte_utilise_le_theme_actuel(self):
        self.choix("pluie")
        self.theme("oled")
        self.choix("page")
        self.assertEqual(self.memoire(), {"nord": "pluie", "oled": "page"})
        self.commande("reset", CLE)
        self.assertEqual(self.memoire(), {"nord": "pluie"})
        self.verifier(self.origine("oled"))

    def test_contexte_theme_par_defaut_et_message_anglais(self):
        self.theme("noctalia")
        self.commande("set", CLE, "page", "--theme-affiche", "noctalia")
        self.commande("reset", CLE, "--theme-affiche", "noctalia")
        self.assertNotIn("STYLE", self.lignes())
        self.assertNotIn(MEMOIRE, self.lignes())
        avant = self.conf.read_bytes()
        self.env["NC_LANGUE"] = "en"
        r = self.nc("set", CLE, "page", "--theme-affiche", "nord")
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("The theme changed, settings reloaded.", r.stderr)
        self.assertEqual(self.conf.read_bytes(), avant)

    def test_catalogue_origine_et_aide_dans_les_deux_langues(self):
        self.choix("page")
        for langue, aide in (("fr", "Choix gardé pour ce thème."), ("en", "Choice saved for this theme.")):
            with self.subTest(langue=langue):
                self.env["NC_LANGUE"] = langue
                catalogue = json.loads(self.commande("catalogue", "--json"))
                r = next(r for r in catalogue if r["cle"] == CLE)
                self.assertEqual(r["defaut"], self.origine("nord"), "pas de passage par auto lors de la remise")
                self.assertIn(aide, r["aide"])
                self.assertEqual(r["valeur"], "page")
                self.assertTrue(r["modifie"])

    def test_regle_02_import_sauvegarde_ancienne_et_nouvelle(self):
        import io
        import tarfile
        shutil.copy(BIN / "nc-sauvegarde", self.home / ".local/bin/nc-sauvegarde")
        for memoire in ("", '\n' + MEMOIRE + '={"oled":"fondu","nord":"page"}'):
            with self.subTest(memoire=memoire):
                self.theme("nord")
                self.choix("pluie")
                archive = self.r / "sauvegarde.tar.gz"
                contenu = ("STYLE=oled\nBUREAUX_TRANSITION=fondu" + memoire + "\n").encode()
                with tarfile.open(str(archive), "w:gz") as t:
                    m = tarfile.TarInfo(".config/nc/reglages.conf"); m.size = len(contenu)
                    t.addfile(m, io.BytesIO(contenu))
                r = self.nc("restaurer", str(archive), script="nc-sauvegarde")
                self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
                self.verifier("fondu")
                self.theme("nord")
                self.verifier("page" if memoire else self.origine("nord"))
                self.theme("oled")
                self.verifier("fondu")
