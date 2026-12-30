"""Une seule règle de couleurs pour tout le bureau, et des textes lisibles : les 23 thèmes, avec leur palette et avec
celles des fonds d'écran livrés. Seuils : 4,5 pour un texte, 3 pour l'heure du verrou, le logo et les pilules de bureaux.
Palettes des fonds : calculées par le vrai « noctalia theme » s'il est installé (tous les fonds, les deux modes) ; sinon
les plus difficiles, figées dans donnees/palettes-noctalia.json. HOME neuf, rien n'est lancé dans la session."""
from concurrent.futures import ThreadPoolExecutor
import contextlib
import io
import json
import os
from pathlib import Path
import runpy
import shutil
import subprocess
import sys
import tempfile
import tomllib
import unittest
from unittest.mock import patch

from tests import _isolation  # noqa: F401
from tests.test_barre_composition import THEMES, barre, config_installee, nc_isole
from tests.test_pastilles_theme import vrai_noctalia
from tests.test_themes import Base

REPO = Path(__file__).resolve().parents[1]
BIN = REPO / "home/.local/bin"
FONDS = REPO / "home/Pictures/Wallpapers"
HEURE = REPO / "home/.local/share/noctalia/plugins/nc-verrou/heure.luau"
LUA = shutil.which("lua") or shutil.which("lua5.4")
DONNEES = json.loads((REPO / "tests/donnees/palettes-noctalia.json").read_text(encoding="utf-8"))
NOMS = sorted(p.stem for p in THEMES.glob("*.json"))
TEXTE, ICONE = 4.5, 3.0


def lire_theme(nom):
    return json.loads((THEMES / f"{nom}.json").read_text(encoding="utf-8"))


def mode_de(theme):
    return theme["reglages"].get("THEME_MODE", "dark")


def palette_du_theme(theme):
    """La palette fixe d'un thème, ou None s'il suit le fond."""
    p = theme["palette"]
    if p["source"] == "fond":
        return None
    d = DONNEES["builtin"][p["nom"]] if p["source"] == "builtin" else json.loads(
        (REPO / f"home/.config/noctalia/palettes/{p['nom']}.json").read_text(encoding="utf-8"))
    return d[mode_de(theme)]


def palettes_des_fonds():
    """[(nom, {dark, light})] : tous les fonds livrés avec le vrai Noctalia, sinon l'échantillon figé."""
    global _PALETTES
    noctalia = vrai_noctalia()
    if _PALETTES is None and noctalia:
        def calcul(image):
            r = subprocess.run([noctalia, "theme", str(image), "--scheme", "vibrant", "--both"], capture_output=True, text=True,
                               timeout=60)
            d = json.loads(r.stdout)
            return image.name, {m: {"m" + "".join(x.capitalize() for x in k.split("_")): v for k, v in d[m].items()} for m in d}
        with ThreadPoolExecutor(4) as pool:
            _PALETTES = list(pool.map(calcul, sorted(FONDS.rglob("*.jpg"))))
    return _PALETTES or [(f"échantillon {i}", p) for i, p in enumerate(DONNEES["fonds"])]


_PALETTES = None


def lum(h):
    v = [int(h.lstrip("#")[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    v = [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in v]
    return 0.2126 * v[0] + 0.7152 * v[1] + 0.0722 * v[2]


def contraste(a, b):
    a, b = sorted((lum(a), lum(b)))
    return (b + 0.05) / (a + 0.05)


def mesures_barre(ecrit, palette, pilules=True):
    """(ce qu'on lit, contraste, seuil) pour chaque texte de la barre finale : config.toml, puis ce que nc-reglages écrit."""
    base = tomllib.loads(config_installee("quickshell"))
    bureaux = {**base["widget"]["workspaces"], **ecrit.get("widget", {}).get("workspaces", {})}
    logo = {**base["widget"]["logo"], **ecrit.get("widget", {}).get("logo", {})}["color"]
    c = lambda v: v if v.startswith("#") else palette["m" + "".join(m.capitalize() for m in v.split("_"))]
    for nom, b in {"default": base["bar"]["default"], **ecrit.get("bar", {})}.items():
        b = {**(base["bar"]["default"] if nom == "default" else {}), **b}
        directs = [w for cote in ("start", "center", "end") for w in b.get(cote, [])]
        seuls = {"id": "barre", "members": directs, "fill": b.get("capsule_fill", "surface") if b.get("capsule") else "surface"}
        for g in [seuls] + b.get("capsule_group", []):
            fond = g.get("fill", "surface_variant")            # surface_container dans Noctalia, la même couleur ici
            f, ici = c(fond), f"{nom}/{g['id']} sur {fond}"
            yield f"texte {ici}", contraste(c(g.get("foreground", "on_surface")), f), TEXTE
            if "logo" in g["members"]:
                yield f"logo {ici}", contraste(c(logo), f), ICONE
            for k in ("focused_color", "occupied_color") if "workspaces" in g["members"] else ():
                v = bureaux[k]
                if bureaux["style"] == "minimal":
                    yield f"numéro {k} {ici}", contraste(c(v), f), TEXTE
                    continue
                if not v.startswith("#"):                      # sur une couleur fixe, Noctalia choisit noir ou blanc
                    yield f"numéro {k}", contraste(c("on_" + v), c(v)), TEXTE
                if pilules:
                    yield f"pilule {k} {ici}", contraste(c(v), f), ICONE


class Mesures(unittest.TestCase):
    def verifier(self, mesures, quoi):
        faibles = [f"{quoi} : {nom} {r:.2f} < {s}" for nom, r, s in mesures if r < s]
        self.assertFalse(faibles, "\n".join(faibles))


class Barre(Mesures):
    def test_palette_du_theme(self):
        for nom in NOMS:
            t = lire_theme(nom)
            p = palette_du_theme(t)
            if p:
                with self.subTest(theme=nom), nc_isole(style=nom, install="quickshell") as (nc, f):
                    self.verifier(mesures_barre(barre(nc, f, t["reglages"]), p), nom)

    def test_couleurs_du_fond(self):
        for nom in NOMS:
            t = lire_theme(nom)
            with self.subTest(theme=nom), nc_isole(style=nom, install="quickshell") as (nc, f):
                ecrit = barre(nc, f, {**t["reglages"], "ILE_COULEURS": "fond"})
                self.assertNotRegex(json.dumps({k: ecrit.get(k) for k in ("bar", "widget")}), r'"#[0-9a-fA-F]{3,8}"',
                                    "aucune couleur figée quand tout suit le fond")
                for image, fond in palettes_des_fonds():
                    self.verifier(mesures_barre(ecrit, fond[mode_de(t)], pilules=False), f"{nom}, {image}")


@contextlib.contextmanager
def theme_sync(style="noctalia", reglages=""):
    """nc-theme-sync chargé dans un HOME neuf ; rend une fonction palette -> (thème kitty, couleurs de l'île) écrits."""
    with tempfile.TemporaryDirectory(prefix="nc-lisibilite-") as d:
        home = Path(d)
        for x in (".config/nc", ".config/hypr", "tmp"):
            (home / x).mkdir(parents=True)
        shutil.copytree(REPO / "home/.config/noctalia/palettes", home / ".config/noctalia/palettes")
        (home / ".config/nc/style.conf").write_text(f"STYLE={style}\n", encoding="utf-8")
        (home / ".config/nc/reglages.conf").write_text(reglages, encoding="utf-8")
        env = {k: v for k, v in os.environ.items() if not k.startswith(("NOCTALIA_", "XDG_"))}
        env.update(HOME=d, TMPDIR=str(home / "tmp"), NC_THEMES_DIR=str(THEMES), NC_LANGUE="fr")
        with patch.dict(os.environ, env, clear=True):
            m = runpy.run_path(str(BIN / "nc-theme-sync"))
            faux = type("S", (), {k: getattr(subprocess, k) for k in dir(subprocess) if not k.startswith("__")})
            faux.run = staticmethod(lambda *a, **k: subprocess.CompletedProcess(a, 0, "", ""))
            m["main"].__globals__["subprocess"] = faux

            def ecrire(palette):
                (home / ".config/noctalia/colors.json").write_text(json.dumps(palette), encoding="utf-8")
                with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
                    m["main"]()
                t = (home / ".config/kitty/themes/noctalia-dynamic.conf").read_text(encoding="utf-8")
                return (dict(x.split(" ", 1) for x in t.splitlines() if not x.startswith("#")),
                        json.loads((home / ".config/nc/palette-ile.json").read_text(encoding="utf-8")))
            yield ecrire


def mesures_terminal(k):
    yield "texte", contraste(k["foreground"], k["background"]), TEXTE
    yield "sélection", contraste(k["selection_foreground"], k["selection_background"]), TEXTE
    yield "gris (commentaires)", contraste(k["color8"], k["background"]), ICONE
    for i in (*range(1, 8), *range(9, 16)):
        yield f"couleur {i}", contraste(k[f"color{i}"], k["background"]), TEXTE


class Terminal(Mesures):
    def test_palette_du_theme(self):
        for nom in NOMS:
            p = palette_du_theme(lire_theme(nom))
            if p:
                with self.subTest(theme=nom), theme_sync(nom) as ecrire:
                    k, _ = ecrire(p)
                    self.verifier(mesures_terminal(k), nom)
                    for i, c in enumerate(("red", "green", "yellow", "blue", "magenta", "cyan"), 1):
                        exact = p["terminal"]["normal"][c].lower()
                        if contraste(exact, p["mSurface"]) >= TEXTE:
                            self.assertEqual(k[f"color{i}"], exact, "couleur lisible du thème : gardée exacte")

    def test_palette_des_fonds(self):
        # Le bloc « terminal » que Noctalia calcule pour un fond n'est pas repris : nos couleurs sont calculées, plus lisibles
        bloc = DONNEES["builtin"]["Nord"]["dark"]["terminal"]
        with theme_sync("dracula", "ILE_COULEURS=fond\n") as ecrire:
            for image, p in palettes_des_fonds():
                for mode in ("dark", "light"):
                    k, _ = ecrire({**p[mode], "terminal": bloc})
                    self.verifier(mesures_terminal(k), f"{image} {mode}")
                    self.assertNotEqual(k["color1"], bloc["normal"]["red"])


class Verrou(unittest.TestCase):
    @unittest.skipUnless(LUA, "lua absent")
    def test_heure_lisible_sur_tous_les_fonds(self):
        src = HEURE.read_text(encoding="utf-8")
        bloc = 'local BLANC = "#ffffff"\n' + src.split("-- DEBUT encre", 1)[1].split("\n", 1)[1].split("-- FIN encre", 1)[0]
        pas = ("00", "33", "66", "99", "cc", "ff")
        fonds = ["#" + r + v + b for r in pas for v in pas for b in pas]
        palettes = [p for p in map(palette_du_theme, map(lire_theme, NOMS)) if p] + [f[m] for f in DONNEES["fonds"] for m in f]
        cas = [(c, f, p["mSurface"]) for p in palettes for c in ("#ffffff", p["mPrimary"]) for f in fonds]
        lua = bloc + "for l in io.lines() do local c, f, s = l:match('(%S+) (%S+) (%S+)') " \
                     "print(lisibleSur(c, f .. '\\n', '{\"mSurface\": \"' .. s .. '\"}')) end\n" \
                     "assert(lisibleSur('#ff00aa', nil, nil) == '#ff00aa' and lisibleSur('#ff00aa', 'x', '{}') == '#ff00aa')"
        r = subprocess.run([LUA, "-e", lua], input="\n".join(" ".join(c) for c in cas), capture_output=True, text=True, timeout=60)
        self.assertEqual(r.returncode, 0, r.stderr)
        sorties = r.stdout.split()
        self.assertEqual(len(sorties), len(cas))
        for (voulue, fond, surface), rendue in zip(cas, sorties):
            voile = "#" + "".join(f"{round(int(fond[i:i + 2], 16) * 0.7 + int(surface[i:i + 2], 16) * 0.3):02x}" for i in (1, 3, 5))
            self.assertGreater(contraste(rendue, voile), 2.98, (voulue, fond, surface, rendue))     # 3, à l'arrondi du voile près
            if contraste(voulue, voile) > 3.02:
                self.assertEqual(rendue, voulue, "couleur réglée lisible : gardée")

    def test_cadenas_et_message_suivent(self):
        src = HEURE.read_text(encoding="utf-8").split("function rendre()", 1)[1]
        self.assertNotIn("#ffffff", src)

    @unittest.skipUnless(shutil.which("magick") or shutil.which("convert"), "ImageMagick absent")
    def test_couleur_mesuree_derriere_l_heure(self):
        with tempfile.TemporaryDirectory(prefix="nc-verrou-") as d, patch.object(sys, "argv", ["nc-wallpaper-colors"]):
            m = runpy.run_path(str(BIN / "nc-wallpaper-colors"))
            image = Path(d) / "fond.png"                        # rouge partout, bleu seulement derrière l'heure
            subprocess.run([m["MAGICK"], "-size", "1000x600", "xc:#ff0000", "-fill", "#0000ff", "-draw",
                            "rectangle 280,90 720,270", str(image)], check=True, timeout=60)
            self.assertEqual(m["fond_du_verrou"](image, 600), "#0000ff")


NOCTALIA_A_ETAT = """#!/bin/sh
# palette et fond gardés dans deux fichiers, comme Noctalia garde les siens
case "$2" in
  color-scheme-get) cat "$NC_TEST_JOURNAL.palette" ;;
  color-scheme-set) shift 2; echo "$*" > "$NC_TEST_JOURNAL.palette" ;;
  wallpaper-get) cat "$NC_TEST_JOURNAL.fond" ;;
  wallpaper-set) echo "$3" > "$NC_TEST_JOURNAL.fond" ;;
esac
exit 0
"""


class UneSeuleRegle(Base):
    """ILE_COULEURS=fond : tout suit le fond, dans tous les thèmes. Autre valeur : tout garde la palette du thème."""

    def setUp(self):
        super().setUp()
        shutil.copy(BIN / "nc-wallpaper-colors", self.home / ".local/bin")
        faux = self.r / "faux"
        (faux / "noctalia").write_text(NOCTALIA_A_ETAT)
        # Faux ImageMagick : une image grise, donc la méthode « muted »
        (faux / "magick").write_text('#!/bin/sh\ncase "$*" in *rgb:-*) head -c 12288 /dev/zero | tr "\\0" "\\200" ;; esac\nexit 0\n')
        (faux / "magick").chmod(0o755)
        self.images = self.home / "Pictures/Wallpapers"
        (self.images / "sakura").mkdir(parents=True)
        for n in ("b.jpg", "a.jpg", "lisez-moi.txt", "sakura/fleur.jpg"):
            (self.images / n).write_text("image")
        self.palette, self.fond = (Path(f"{self.journal}.{n}") for n in ("palette", "fond"))
        self.palette.write_text("wallpaper vibrant\n")
        self.fond.write_text(f"{self.images}/b.jpg\n")

    def lancer(self, *args, **k):
        r = self.nc(*args, **k)
        self.assertEqual(r.returncode, 0, r.stderr)
        return self.palette.read_text().strip()

    def nouveau_fond(self):
        """Le crochet « fond changé » de Noctalia."""
        return self.lancer(str(self.images / "a.jpg"), script="nc-wallpaper-colors")

    def test_le_theme_garde_sa_palette(self):
        for style, palette in (("synthwave", "custom Synthwave"), ("dracula", "builtin Dracula")):
            self.assertEqual(self.lancer("set", "STYLE", style), palette)
            self.assertEqual(self.nouveau_fond(), palette, "après un changement de fond")
            self.assertEqual(self.lancer("appliquer"), palette, "après une mise à jour")

    def test_tout_suit_le_fond(self):
        self.lancer("set", "STYLE", "synthwave")
        self.fond.write_text(f"{self.images}/b.jpg\n")
        self.assertEqual(self.lancer("set", "ILE_COULEURS", "fond"), "wallpaper muted", "tout de suite, avec la bonne méthode")
        self.assertEqual(self.lancer("appliquer"), "wallpaper muted", "après une mise à jour")
        self.assertEqual(self.lancer("set", "STYLE", "dracula"), "wallpaper muted", "dans un autre thème")
        self.palette.write_text("wallpaper vibrant\n")
        self.assertEqual(self.nouveau_fond(), "wallpaper muted", "après un changement de fond")
        self.assertEqual(self.lancer("set", "ILE_COULEURS", "theme"), "builtin Dracula", "et retour au thème")

    def test_theme_sans_palette_suit_toujours_le_fond(self):
        for style in ("noctalia", "oled"):
            self.lancer("set", "STYLE", style)
            self.assertEqual(self.nouveau_fond(), "wallpaper muted")

    def test_theme_illisible_suit_le_fond(self):
        (self.home / ".config/nc/style.conf").write_text("STYLE=disparu\n")
        self.assertEqual(self.nouveau_fond(), "wallpaper muted")

    def test_quitter_un_theme_quitte_aussi_son_fond(self):
        self.lancer("set", "STYLE", "sakura")
        self.fond.write_text(f"{self.images}/sakura/fleur.jpg\n")
        self.lancer("set", "STYLE", "noctalia")
        self.assertEqual(self.fond.read_text().strip(), f"{self.images}/a.jpg")

    def test_un_fond_a_soi_reste(self):
        for apres in ("set STYLE noctalia", "appliquer"):
            self.lancer("set", "STYLE", "sakura")
            self.fond.write_text("/images/a-moi.jpg\n")
            self.lancer(*apres.split())
            self.assertEqual(self.fond.read_text().strip(), "/images/a-moi.jpg")


if __name__ == "__main__":
    unittest.main()
