"""Miniatures du carrousel (nc-carousel-thumbs) : surveillance du vrai dossier des fonds (drop-in du .path), image
illisible non retraitée, restes .tmp.webp nettoyés, hyprctl en échec = rien de régénéré.
Tout se passe dans un dossier temporaire : HOME et XDG_* y pointent, faux magick, hyprctl et systemctl devant dans le PATH."""
import os
import re
import shutil
import stat
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

from tests import _isolation  # noqa: F401

REPO = Path(__file__).resolve().parents[1]
SCRIPT = REPO / "home/.local/bin/nc-carousel-thumbs"
PANEL = REPO / "home/.local/share/noctalia/plugins/nc-carousel/panel.luau"
LUA = shutil.which("lua") or shutil.which("lua5.4")
UNITE = REPO / "home/.config/systemd/user/nc-carousel-thumbs.path"

MONITEURS = '[{"width":1920,"height":1080,"scale":1.0}]'


class Miniatures(unittest.TestCase):
    def setUp(self):
        d = tempfile.TemporaryDirectory(prefix="nc-carrousel-")
        self.addCleanup(d.cleanup)
        self.r = Path(d.name)
        self.home = self.r / "home/user"
        self.bin = self.r / "bin"
        self.bin.mkdir()
        self.home.mkdir(parents=True)
        self.journal = self.r / "journal"
        self.journal.touch()
        self.fonds = self.home / "Pictures/Wallpapers"
        self.fonds.mkdir(parents=True)
        self.racine = self.home / ".cache/nc/carousel"
        self.sortie = self.cache(self.fonds)
        # faux magick : écrit la sortie (dernier argument) ; « casse » dans le nom de l'entrée = échec, avec un reste .tmp
        self.faux("magick", 'echo "magick $1" >> "$NC_JOURNAL"\n'
                  'for a; do last="$a"; done\n'
                  'case "$1" in *casse*) echo x > "$last"; exit 1 ;; esac\n'
                  'echo x > "$last"\n')
        self.faux("hyprctl", '[ -e "$NC_SANS_HYPR" ] && exit 1\necho \'' + MONITEURS + "'\n")
        self.faux("systemctl", 'echo "systemctl $*" >> "$NC_JOURNAL"\n'
                  '[ "$2" = is-active ] && exit 0\nexit 0\n')
        self.env = dict(os.environ, HOME=str(self.home), XDG_CONFIG_HOME=str(self.home / ".config"),
                        XDG_STATE_HOME=str(self.home / ".local/state"), XDG_CACHE_HOME=str(self.home / ".cache"),
                        TMPDIR=str(self.r), PATH=f"{self.bin}:{os.environ['PATH']}",
                        NC_JOURNAL=str(self.journal), NC_SANS_HYPR=str(self.r / "sans-hypr"))
        self.env.pop("NOCTALIA_CONFIG_HOME", None)
        self.env.pop("HYPRLAND_INSTANCE_SIGNATURE", None)

    def cache(self, dossier):
        # le sous-dossier du cache d'un dossier de fonds : chaque octet hors [A-Za-z0-9._-] écrit %XX
        return self.racine / "".join(chr(b) if re.match(r"[A-Za-z0-9._-]", chr(b)) else "%%%02X" % b
                                     for b in str(dossier).rstrip("/").encode())

    def faux(self, nom, corps):
        f = self.bin / nom
        f.write_text("#!/bin/sh\n" + corps)
        f.chmod(f.stat().st_mode | stat.S_IEXEC)

    def lance(self, *args):
        return subprocess.run([str(SCRIPT), *args], env=self.env, capture_output=True, text=True, timeout=60, check=False)

    def config(self, dossier, nom="zy-reglages.toml"):
        c = self.home / ".config/noctalia"
        c.mkdir(parents=True, exist_ok=True)
        (c / nom).write_text(f'[wallpaper]\ndirectory = "{dossier}"\n')

    @property
    def dropin(self):
        return self.home / ".config/systemd/user/nc-carousel-thumbs.path.d/dossier.conf"

    # surveillance du vrai dossier

    def test_unite_sans_chemin_de_noctalia_v4(self):
        texte = UNITE.read_text()
        self.assertNotIn("wallpaperCarousel", texte)
        self.assertIn("PathChanged=%h/Pictures/Wallpapers", texte)

    def test_dropin_avec_espace_et_pour_cent(self):
        dossier = self.home / "Mes fonds 100% beaux"
        dossier.mkdir()
        self.config(dossier)
        r = self.lance("--surveillance")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(self.dropin.read_text(),
                         f"[Path]\nPathChanged=\nPathChanged={self.home}/Mes fonds 100%% beaux\n"
                         f"PathChanged={self.home}/Mes fonds 100%% beaux/mes-fonds\n")
        j = self.journal.read_text()
        self.assertIn("systemctl --user daemon-reload", j)
        self.assertIn("systemctl --user restart nc-carousel-thumbs.path", j)

    def test_dropin_inchange_ne_recharge_pas(self):
        dossier = self.home / "Images"
        dossier.mkdir()
        self.config(dossier)
        self.lance("--surveillance")
        self.journal.write_text("")
        self.lance("--surveillance")
        j = self.journal.read_text()
        self.assertNotIn("daemon-reload", j)
        self.assertNotIn("restart", j)
        self.assertIn("start --no-block nc-carousel-thumbs.service", j)     # les miniatures sont quand même relancées

    def test_dropin_retire_pour_le_defaut(self):
        dossier = self.home / "Images"
        dossier.mkdir()
        self.config(dossier)
        self.lance("--surveillance")
        self.assertTrue(self.dropin.exists())
        self.config(self.home / "Pictures/Wallpapers")
        self.lance("--surveillance")
        self.assertFalse(self.dropin.exists())

    def test_defaut_sans_config_pas_de_dropin(self):
        self.lance("--surveillance")
        self.assertFalse(self.dropin.exists())
        self.assertNotIn("daemon-reload", self.journal.read_text())

    def test_zy_reglages_l_emporte_sur_config(self):
        a = self.home / "A"
        b = self.home / "B"
        a.mkdir()
        b.mkdir()
        self.config(a, "config.toml")
        self.config(b, "zy-reglages.toml")
        self.lance("--surveillance")
        self.assertIn(f"PathChanged={b}\n", self.dropin.read_text())

    def test_dossier_ecrit_comme_noctalia_le_permet(self):
        c = self.home / ".config/noctalia"
        c.mkdir(parents=True)
        for texte, attendu in (('[wallpaper]\n  directory = "/mes fonds"  # à moi\n', "/mes fonds"),
                               ("[wallpaper]\ndirectory = '/mes fonds'\n", "/mes fonds"),
                               ("  [ wallpaper ] # fonds\n\tdirectory='/l\"été'\n", '/l"été'),
                               ('[wallpaper]\ndirectory = "/a"\n[wallpaper.automation]\ndirectory = "/b"\n', "/a"),
                               ('[autre]\ndirectory = "/b"\n', str(self.fonds)),
                               ('[wallpaper]\ndirectory_x = "/b"\n', str(self.fonds))):
            with self.subTest(texte=texte):
                (c / "zy-reglages.toml").write_text(texte)
                self.assertEqual(self.lance("--dossier").stdout, attendu + "\n")

    # miniatures

    def image(self, nom, mtime=None):
        f = self.fonds / nom
        f.write_text("img")
        if mtime:
            os.utime(f, (mtime, mtime))
        return f

    def test_echec_marque_et_pas_retraite(self):
        self.image("casse.png", 1000)
        self.image("bon.png", 1000)
        self.assertEqual(self.lance().returncode, 0)
        self.assertEqual((self.sortie / "casse.png.echec").read_text().strip(), "1000")
        self.assertFalse((self.sortie / "casse.png.W.webp").exists())
        self.assertTrue((self.sortie / "bon.png.W.webp").exists())
        self.assertFalse(list(self.sortie.glob("*.tmp.webp")))       # reste de l'échec nettoyé
        self.journal.write_text("")
        self.lance()
        self.assertNotIn("casse.png", self.journal.read_text())      # pas de nouvel essai
        self.image("casse.png", 2000)                                # l'image a changé : nouvel essai
        self.lance()
        self.assertIn("casse.png", self.journal.read_text())
        self.assertEqual((self.sortie / "casse.png.echec").read_text().strip(), "2000")

    def test_echec_reessaye_apres_un_jour(self):
        self.image("casse.png", 1000)
        self.lance()
        hier = time.time() - 25 * 3600
        os.utime(self.sortie / "casse.png.echec", (hier, hier))
        self.journal.write_text("")
        for _ in range(2):                         # le nouvel échec compte de nouveau pour un jour
            self.lance()
        self.assertEqual(self.journal.read_text().count("casse.png"), 1)

    def test_sans_imagemagick_aucun_echec_note(self):
        outils = self.r / "outils"
        outils.mkdir()
        for nom in ("bash", "cat", "sed", "awk", "find", "stat", "sort", "ls", "tail", "rm", "mkdir", "mv", "touch", "basename", "jq", "env"):
            if shutil.which(nom):
                (outils / nom).symlink_to(shutil.which(nom))
        self.image("bon.png", 1000)
        complet = self.env["PATH"]
        self.env["PATH"] = str(outils)
        r = self.lance()
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("ImageMagick", r.stderr)
        self.assertEqual(list(self.racine.rglob("*.echec")), [])
        self.env["PATH"] = complet
        self.lance()
        self.assertTrue((self.sortie / "bon.png.W.webp").exists(), "installé ensuite : faite au passage suivant")

    def test_echec_efface_si_l_image_disparait(self):
        f = self.image("casse.png", 1000)
        self.lance()
        f.unlink()
        self.lance()
        self.assertFalse((self.sortie / "casse.png.echec").exists())

    def test_restes_tmp_nettoyes_au_debut(self):
        self.sortie.mkdir(parents=True)
        (self.sortie / "vieux.png.W.tmp.webp").write_text("x")
        self.lance()
        self.assertFalse(list(self.sortie.glob("*.tmp.webp")))

    def test_hyprctl_en_echec_ne_regenere_rien(self):
        self.image("bon.png")
        self.lance()
        self.assertEqual((self.racine / ".dpr").read_text().strip(), "1.080")
        signature = (self.sortie / ".size").read_text()
        avant = (self.sortie / "bon.png.W.webp").stat().st_mtime_ns
        (self.r / "sans-hypr").touch()
        self.journal.write_text("")
        self.assertEqual(self.lance().returncode, 0)
        self.assertEqual((self.sortie / ".size").read_text(), signature)
        self.assertEqual((self.sortie / "bon.png.W.webp").stat().st_mtime_ns, avant)
        self.assertEqual(self.journal.read_text(), "")

    def test_hyprctl_en_echec_sans_dpr_connu_prend_1_sans_le_garder(self):
        # Première installation hors session : des miniatures quand même (facteur 1), et le vrai facteur plus tard
        self.image("bon.png")
        (self.r / "sans-hypr").touch()
        self.assertEqual(self.lance().returncode, 0)
        self.assertTrue((self.sortie / "bon.png.W.webp").exists())
        self.assertFalse((self.racine / ".dpr").exists())

    def test_hyprctl_en_echec_garde_le_dpr_pour_les_nouvelles_images(self):
        self.image("a.png", 1000)
        self.lance()
        (self.r / "sans-hypr").touch()
        self.image("b.png", 1000)
        self.lance()
        self.assertTrue((self.sortie / "b.png.W.webp").exists())
        self.assertTrue((self.sortie / "a.png.W.webp").exists())

    # B1 : la surveillance et les miniatures suivent le dossier réel à chaque application

    def test_retour_au_defaut_retire_le_dropin_et_fait_les_miniatures(self):
        autre = self.home / "Fonds du thème"
        autre.mkdir()
        (autre / "t.png").write_text("img")
        self.config(autre)
        self.lance("--surveillance")
        self.assertTrue(self.dropin.exists())
        self.lance()
        self.assertTrue((self.cache(autre) / "t.png.W.webp").exists())
        self.image("d.png")
        self.config(self.fonds)                       # un thème sans fonds : retour au dossier par défaut
        self.lance("--surveillance")
        self.assertFalse(self.dropin.exists())
        self.assertFalse(self.dropin.parent.exists())
        self.lance()
        self.assertTrue((self.cache(self.fonds) / "d.png.W.webp").exists())

    def test_surveillance_relance_le_service_meme_sans_changement(self):
        self.lance("--surveillance")
        self.assertIn("start --no-block nc-carousel-thumbs.service", self.journal.read_text())

    def test_reglages_lance_surveillance_a_chaque_application(self):
        src = (REPO / "home/.local/bin/nc-reglages").read_text(encoding="utf-8")
        i = src.index('"--surveillance"')
        self.assertNotIn("FONDS_DOSSIER", src[src.rindex("\n", 0, src.rindex("\n", 0, i - 120)):i])

    # B2 : un cache par dossier

    def test_dossiers_distincts_meme_nom_de_fichier_sans_melange(self):
        a = self.home / "Fonds A"
        b = self.home / "Fonds é/B"
        a.mkdir()
        b.mkdir(parents=True)
        (a / "x.png").write_text("a")
        (b / "x.png").write_text("b")
        self.config(a)
        self.lance()
        self.config(b)
        self.lance()
        self.assertTrue((self.cache(a) / "x.png.W.webp").exists())       # changer de dossier n'efface pas l'autre
        self.assertTrue((self.cache(b) / "x.png.W.webp").exists())
        self.assertNotEqual(self.cache(a), self.cache(b))
        self.assertIn("%C3%A9", str(self.cache(b)))

    def test_aller_retour_sans_regeneration(self):
        a = self.home / "Fonds A"
        a.mkdir()
        (a / "x.png").write_text("a")
        self.image("d.png")
        self.config(a)
        self.lance()
        self.config(self.fonds)
        self.lance()
        self.config(a)
        self.journal.write_text("")
        self.lance()
        self.config(self.fonds)
        self.lance()
        self.assertNotIn("magick", self.journal.read_text())

    def test_ancien_cache_plat_efface_une_fois(self):
        self.racine.mkdir(parents=True)
        for n in ("vieux.png.W.webp", "vieux.png.N.webp", "vieux.png.echec", ".size"):
            (self.racine / n).write_text("x")
        self.image("a.png")
        self.lance()
        self.assertEqual(sorted(p.name for p in self.racine.iterdir() if p.is_file()), [".dpr"])

    def test_orphelins_effaces_dans_le_bon_dossier_seulement(self):
        a = self.home / "Fonds A"
        a.mkdir()
        (a / "x.png").write_text("a")
        self.config(a)
        self.lance()
        self.config(self.fonds)
        self.image("d.png")
        self.lance()
        (self.fonds / "d.png").unlink()
        self.lance()
        self.assertFalse((self.sortie / "d.png.W.webp").exists())
        self.assertTrue((self.cache(a) / "x.png.W.webp").exists())

    def test_borne_de_32_dossiers_efface_les_plus_anciens(self):
        self.racine.mkdir(parents=True)
        for i in range(40):
            d = self.racine / f"vieux{i:02d}"
            d.mkdir()
            os.utime(d, (1000 + i, 1000 + i))         # comparés entre eux, jamais à l'horloge
        self.image("a.png")
        self.lance()
        restes = sorted(p.name for p in self.racine.iterdir() if p.is_dir())
        self.assertEqual(len(restes), 32)
        self.assertEqual(self.sortie.name in restes, True)
        self.assertNotIn("vieux00", restes)
        self.assertIn("vieux39", restes)

    # clé identique en bash et en Luau

    CHEMINS = ["/home/user/Pictures/Wallpapers", "/home/user/Mes fonds 100% beaux", "/home/user/Fonds é à/ü",
               "/home/user/a.b-c_d", "/", "/home/user/a%2Fb", "/home/user/guillemet'et\"deux"]

    def cles_bash(self):
        bloc = SCRIPT.read_text(encoding="utf-8").split("# -- DEBUT cle", 1)[1].split("# -- FIN cle", 1)[0]
        prog = bloc + 'while IFS= read -r l; do cle_dossier "$l"; printf "\\n"; done\n'
        r = subprocess.run(["bash", "-c", prog], input="\n".join(self.CHEMINS) + "\n", capture_output=True,
                           text=True, check=True, env=dict(self.env, LC_ALL="C.UTF-8"))
        return r.stdout.split("\n")[:-1]

    def test_cle_bash_regle(self):
        cles = self.cles_bash()
        self.assertEqual(cles[0], "%2Fhome%2Fuser%2FPictures%2FWallpapers")
        self.assertEqual(cles[1], "%2Fhome%2Fuser%2FMes%20fonds%20100%25%20beaux")
        self.assertEqual(cles[2], "%2Fhome%2Fuser%2FFonds%20%C3%A9%20%C3%A0%2F%C3%BC")
        self.assertEqual(cles[3], "%2Fhome%2Fuser%2Fa.b-c_d")
        self.assertEqual(cles[5], "%2Fhome%2Fuser%2Fa%252Fb")
        self.assertEqual(len(set(cles)), len(cles))

    @unittest.skipUnless(LUA, "lua absent")
    def test_cle_luau_identique_a_bash(self):
        bloc = PANEL.read_text(encoding="utf-8").split("-- DEBUT cle", 1)[1].split("-- FIN cle", 1)[0].split("\n", 1)[1]
        # le Luau ne prend que le dossier tel quel ; les chemins arrivent un par ligne
        prog = bloc + 'for l in io.lines() do io.write(cleDossier(l), "\\n") end\n'
        f = self.r / "cle.lua"
        f.write_text(prog, encoding="utf-8")
        r = subprocess.run([LUA, str(f)], input="\n".join(self.CHEMINS) + "\n", capture_output=True, text=True, check=True)
        self.assertEqual(r.stdout.split("\n")[:-1], self.cles_bash())

    @unittest.skipUnless(LUA, "lua absent")
    def test_fenetre_des_tranches_sans_doublon(self):
        bloc = PANEL.read_text(encoding="utf-8").split("-- DEBUT cle", 1)[1].split("-- FIN cle", 1)[0].split("\n", 1)[1]
        prog = bloc + r"""
local function err(m) error(m, 0) end
for _, reach in ipairs({ 3, 4 }) do
  for _, n in ipairs({ 1, 2, 3, 4, 5, 8, 9, 10, 15 }) do
    for c = -20, 20 do
      for _, frac in ipairs({ 0, 1 }) do
        local fl = c - frac
        local lo, hi = fenetre(n, c, fl, reach)
        local vus = {}
        for i = lo, hi do
          local k = ((i % n) + n) % n
          if vus[k] then err("doublon n=" .. n .. " c=" .. c .. " reach=" .. reach) end
          vus[k] = true
        end
        if not (lo <= c and c <= hi) then err("centre absent n=" .. n) end
        if n >= 2 and not (lo <= fl and fl + 1 <= hi) then err("interpolation absente n=" .. n .. " c=" .. c) end
        if n >= 2 * reach + 2 and (lo ~= c - reach or hi ~= c + reach + 1) then err("fenetre pleine n=" .. n) end
      end
    end
  end
end
io.write("ok")
"""
        f = self.r / "fen.lua"
        f.write_text(prog, encoding="utf-8")
        r = subprocess.run([LUA, str(f)], capture_output=True, text=True, check=False)
        self.assertEqual(r.stdout, "ok", r.stderr)

    # F2 : dans un thème, seulement les fonds du thème, puis « Mes fonds » (son mes-fonds) ; jamais la racine ni un
    # autre thème. Contrôle du contrôle : la version de 9dc038d (le mélange) est lancée aussi, et le test la voit mélanger.

    def ancien(self, chemin):
        """Le fichier tel qu'au commit 9dc038d (le mélange), ou None hors d'un dépôt git complet."""
        r = subprocess.run(["git", "-C", str(REPO), "show", f"9dc038d:{chemin}"], capture_output=True, text=True)
        return r.stdout if r.returncode == 0 else None

    def theme(self, dossier_theme):
        # Noctalia lit le dossier du thème ; style.conf pose FONDS_DOSSIER
        self.config(dossier_theme)
        nc = self.home / ".config/nc"
        nc.mkdir(parents=True, exist_ok=True)
        (nc / "style.conf").write_text(f'FONDS_DOSSIER="{dossier_theme}"\n')

    def installe(self):
        # racine : un fond de la base, deux thèmes ; chacun ses « Mes fonds »
        self.image("base.png")
        for rel in ("mes-fonds/r.png", "nord/n.png", "nord/mes-fonds/m.png", "dracula/d.png"):
            (self.fonds / rel).parent.mkdir(parents=True, exist_ok=True)
            (self.fonds / rel).write_text("img")
        return self.fonds / "nord"

    def vignettes(self):
        return sorted(str(p.relative_to(self.racine)) for p in self.racine.rglob("*.W.webp"))

    def test_theme_ni_racine_ni_autre_theme(self):
        t = self.installe()
        self.theme(t)
        self.assertEqual(self.lance().returncode, 0)
        j = self.journal.read_text()
        self.assertIn(f"magick {t}/n.png[0]", j)
        self.assertIn(f"magick {t}/mes-fonds/m.png[0]", j)
        self.assertEqual(j.count("magick"), 6)                        # deux fonds, trois découpes chacun
        self.assertTrue((self.cache(t / "mes-fonds") / "m.png.W.webp").exists())
        self.assertFalse((self.cache(t) / "m.png.W.webp").exists())  # chaque groupe a son cache
        for x in ("base.png", "r.png", "d.png"):
            self.assertNotIn(x, j)
        ancien = self.ancien("home/.local/bin/nc-carousel-thumbs")
        if ancien is None:
            self.skipTest("9dc038d absent (clone partiel)")
        vieux = self.r / "vieux-thumbs"
        vieux.write_text(ancien)
        vieux.chmod(0o755)
        self.journal.write_text("")
        subprocess.run([str(vieux)], env=self.env, capture_output=True, text=True, timeout=60, check=False)
        self.assertIn("base.png", self.journal.read_text(), "contrôle : l'ancien code mélangeait la racine au thème")

    def test_base_racine_et_mes_fonds_sans_les_themes(self):
        self.installe()
        self.lance()
        j = self.journal.read_text()
        self.assertIn(f"magick {self.fonds}/base.png[0]", j)
        self.assertIn(f"magick {self.fonds}/mes-fonds/r.png[0]", j)
        self.assertNotIn("n.png", j)
        self.assertNotIn("d.png", j)
        self.assertNotIn("m.png", j)

    def test_surveillance_du_theme_et_de_ses_mes_fonds_meme_absents(self):
        t = self.fonds / "nord"
        t.mkdir()
        self.theme(t)
        self.lance("--surveillance")
        self.assertEqual(self.dropin.read_text(), f"[Path]\nPathChanged=\nPathChanged={t}\nPathChanged={t}/mes-fonds\n")
        self.assertNotIn(f"PathChanged={self.fonds}\n", self.dropin.read_text())

    def test_unite_surveille_mes_fonds_de_la_base(self):
        self.assertIn("PathChanged=%h/Pictures/Wallpapers/mes-fonds\n", UNITE.read_text())

    def test_retour_a_la_base_retire_le_dropin(self):
        t = self.installe()
        self.theme(t)
        self.lance("--surveillance")
        self.assertTrue(self.dropin.exists())
        (self.home / ".config/nc/style.conf").write_text("")
        self.config(self.fonds)
        self.lance("--surveillance")
        self.assertFalse(self.dropin.exists())

    def test_borne_de_32_garde_les_deux_groupes(self):
        t = self.installe()
        self.theme(t)
        self.lance()
        for i in range(40):
            d = self.racine / f"vieux{i}"
            d.mkdir()
            os.utime(d, (1000 + i, 1000 + i))
        os.utime(self.cache(t), (10, 10))             # les plus anciens, mais en cours
        os.utime(self.cache(t / "mes-fonds"), (11, 11))
        self.lance()
        self.assertTrue(self.cache(t).exists() and self.cache(t / "mes-fonds").exists())

    def test_rotation_dans_un_theme_passe_par_mes_fonds(self):
        src = (REPO / "home/.local/bin/nc-reglages").read_text(encoding="utf-8")
        self.assertIn('mettre("wallpaper.automation", "recursive", ', src)
        self.assertIn("puis par « Mes fonds »", src)
        self.assertNotIn("peut être remplacé à la rotation suivante", src)

    FAUX_FS = r"""
local fichiers = {
  ["/h/u/Pictures/Wallpapers"] = { "z.png", "nord", "dracula", "mes-fonds", "CREDITS.tsv" },
  ["/h/u/Pictures/Wallpapers/mes-fonds"] = { "r.png" },
  ["/h/u/Pictures/Wallpapers/nord"] = { "b.png", "A.jpg", "note.txt", "mes-fonds" },
  ["/h/u/Pictures/Wallpapers/nord/mes-fonds"] = { "m.png" },
  ["/h/u/Pictures/Wallpapers/dracula"] = { "d.png" },
}
local api = {
  listDir = function(d) local l = fichiers[(d:gsub("/$", ""))]; if not l then return nil end
    local c = {} for i, f in ipairs(l) do c[i] = f end return c end,
  fileInfo = function(p) return { isDir = fichiers[p] ~= nil } end,
  fileExists = function() return true end,
}
"""

    def lance_liste(self, appel, bloc=None):
        # la logique pure du panneau (bloc « cle »), avec une fausse API de Noctalia ; renvoie « chemin|vignette|perso »
        src = bloc if bloc is not None else PANEL.read_text(encoding="utf-8")
        bloc = src.split("-- DEBUT cle", 1)[1].split("-- FIN cle", 1)[0].split("\n", 1)[1]
        prog = bloc + self.FAUX_FS + f"local groupes = {appel}\n" + r"""
local out = {}
for _, w in ipairs(listerFonds(groupes, "/c/", api, { png = true, jpg = true })) do
  out[#out + 1] = w.path .. "|" .. w.thumbW .. "|" .. tostring(w.perso)
end
io.write(table.concat(out, "\n"))
"""
        f = self.r / "liste.lua"
        f.write_text(prog, encoding="utf-8")
        r = subprocess.run([LUA, str(f)], capture_output=True, text=True, check=False)
        self.assertEqual(r.returncode, 0, r.stderr)
        return r.stdout.split("\n") if r.stdout else []

    @unittest.skipUnless(LUA, "lua absent")
    def test_liste_theme_puis_mes_fonds_seulement(self):
        l = self.lance_liste('groupesDuCarrousel("/h/u/Pictures/Wallpapers/nord/")')
        self.assertEqual([x.split("|")[0] for x in l], ["/h/u/Pictures/Wallpapers/nord/A.jpg",
                                                        "/h/u/Pictures/Wallpapers/nord/b.png",
                                                        "/h/u/Pictures/Wallpapers/nord/mes-fonds/m.png"])
        self.assertEqual([x.split("|")[2] for x in l], ["false", "false", "true"])
        self.assertIn("nord%2Fmes-fonds", l[2].split("|")[1])          # la vignette du cache de SON dossier
        ancien = self.ancien("home/.local/share/noctalia/plugins/nc-carousel/panel.luau")
        if ancien is None:
            self.skipTest("9dc038d absent (clone partiel)")
        vieux = self.lance_liste('dossiersDuCarrousel("/h/u/Pictures/Wallpapers/nord", "", '
                                 '[[FONDS_DOSSIER="/h/u/Pictures/Wallpapers/nord"]], "/h/u")', ancien)
        self.assertIn("/h/u/Pictures/Wallpapers/z.png", [x.split("|")[0] for x in vieux],
                      "contrôle : l'ancien code mélangeait la racine au thème")

    @unittest.skipUnless(LUA, "lua absent")
    def test_liste_base_sans_les_dossiers_des_themes(self):
        l = self.lance_liste('groupesDuCarrousel("/h/u/Pictures/Wallpapers")')
        self.assertEqual([x.split("|")[0] for x in l], ["/h/u/Pictures/Wallpapers/z.png",
                                                        "/h/u/Pictures/Wallpapers/mes-fonds/r.png"])

    @unittest.skipUnless(LUA, "lua absent")
    def test_panneau_dimensionne_le_fond_sur_le_connecteur_d_ouverture(self):
        prog = r"""
noctalia = {
  getenv = function() return "fr" end,
  expandPath = function(p) return p end,
  outputs = function() return {
    { name = "eDP-1", width = 1600, height = 1000, focused = true },
    { name = "DP-10", width = 2560, height = 1440, focused = false },
  } end,
  focusedOutputName = function() return "eDP-1" end,
  wallpaperPath = function(output) return "/fonds/" .. output .. ".png" end,
  wallpaperDirectory = function() return nil end,
  fileExists = function() return true end,
  runAsync = function() end,
  string = { trim = function(s) return s end },
}
local function node(props, children) return { props = props, children = children } end
ui = { column = node, row = node, image = node, box = node, label = node, button = node }
panel = { render = function(tree)
  local bg = tree.children[2].children[1].props
  print(bg.path:match("/([^/]+)$"), bg.width, bg.height)
end }
dofile(arg[1])
onOpen("DP-10")  -- la sortie signalée par le focus du script est encore eDP-1
onOpen("eDP-1")
onOpen("DP-9")   -- débranché depuis le lancement
onOpen("")       -- lancement sans contexte
"""
        r = subprocess.run([LUA, "-", str(PANEL)], input=prog, capture_output=True, text=True, check=False)
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual([ligne.split() for ligne in r.stdout.splitlines()],
                         [["DP-10.png.B.webp", "2544", "1382"]] + [["eDP-1.png.B.webp", "1584", "942"]] * 3)

    # B3 : jamais l'image brute

    def test_panneau_n_affiche_jamais_l_original(self):
        src = PANEL.read_text(encoding="utf-8")
        self.assertNotIn("thumbW = tw or ", src)
        self.assertNotRegex(src, r"thumbW\s*=\s*tw\s+or\s")
        self.assertNotRegex(src, r"thumbN\s*=\s*tn\s+or\s")

    # B6 : réparation à la mise à jour et à l'ouverture de session

    def test_maj_lance_surveillance_en_fond_et_basse_priorite(self):
        src = (REPO / "home/.local/bin/nc-maj").read_text(encoding="utf-8")
        lignes = [l for l in src.splitlines() if "nc-carousel-thumbs" in l and "--surveillance" in l]
        self.assertTrue(lignes)
        for l in lignes:
            self.assertIn("nice -n 19", l)
            self.assertTrue(l.rstrip().endswith("&"), l)

    def test_session_lance_surveillance_en_fond_et_basse_priorite(self):
        src = (REPO / "home/.config/hypr/nc/session.lua").read_text(encoding="utf-8")
        lignes = [l for l in src.splitlines() if "nc-carousel-thumbs" in l]
        self.assertTrue(lignes)
        self.assertIn("exec_cmd", lignes[0])
        self.assertIn("nice -n 19", lignes[0])
        self.assertIn("--surveillance", lignes[0])


@unittest.skipUnless(shutil.which("systemd-analyze"), "systemd-analyze absent")
class Verification(unittest.TestCase):
    def test_unite_et_dropin_valides(self):
        with tempfile.TemporaryDirectory(prefix="nc-carrousel-unite-") as d:
            d = Path(d)
            shutil.copy(UNITE, d / "nc-carousel-thumbs.path")
            shutil.copy(REPO / "home/.config/systemd/user/nc-carousel-thumbs.service", d / "nc-carousel-thumbs.service")
            (d / "nc-carousel-thumbs.path.d").mkdir()
            (d / "nc-carousel-thumbs.path.d/dossier.conf").write_text("[Path]\nPathChanged=\nPathChanged=/tmp/a b/100%%\n")
            r = subprocess.run(["systemd-analyze", "--user", "verify", str(d / "nc-carousel-thumbs.path")],
                               capture_output=True, text=True, check=False,
                               env=dict(os.environ, HOME=str(d), XDG_CONFIG_HOME=str(d)))
            for mot in ("Unknown", "Invalid", "not valid", "Failed", "Bad"):
                self.assertNotIn(mot, r.stderr, r.stderr)


if __name__ == "__main__":
    unittest.main()
