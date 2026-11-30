"""ILE_EMAIL : finition de l'Émail de l'île fermée, par thème (docs/superpowers/specs/2026-11-30-iles-par-theme.md).

- Les finitions de Couleurs.qml sont exactement les choix de nc-reglages ; « email » (l'allure d'origine) est le défaut.
- La finition « email » ne pose ni voile, ni assise, ni coin, et garde le reflet d'origine (0 → 0,46 → 0).
- Les deux lots portent leur finition ; Noctalia utilise relief, Apple conserve son encoche."""
from tests import _isolation  # noqa: F401  (HOME, XDG_*, langue : avant tout le reste)
import json
from pathlib import Path
import re
import runpy
import unittest
import warnings

DEPOT = Path(__file__).resolve().parents[1]
COULEURS = DEPOT / "home/.config/quickshell/nc-ile/Couleurs.qml"
THEMES = DEPOT / "home/.local/share/nc/themes"
LOT1 = {"sakura": "petale", "dracula": "velours", "kanagawa": "estampe", "papier": "feuillet", "matrice": "trace"}
LOT2 = {
    "apple": "email", "noctalia": "relief", "brutaliste": "strate", "catppuccin": "velours", "clair-neutre": "relief",
    "cyberjaune": "trace", "everforest": "relief", "gruvbox": "strate", "nord": "strate",
    "ocean": "petale", "oled": "relief", "pluie-verte": "trace", "retro": "trace",
    "solarized-clair": "estampe", "synthwave": "trace", "tokyo": "velours", "vaporwave": "trace",
}


def finitions():
    bloc = re.search(r"readonly property var finitions: \(\{\n(.*?)\n    \}\)", COULEURS.read_text(), re.S).group(1)
    return {m[0]: m[1] for m in re.findall(r"^\s*(\w+):\s*\{(.*)\},?$", bloc, re.M)}


class Finitions(unittest.TestCase):
    def test_memes_choix_que_nc_reglages(self):
        with warnings.catch_warnings():
            warnings.simplefilter("ignore", ResourceWarning)
            r = runpy.run_path(str(DEPOT / "home/.local/bin/nc-reglages"))["PAR_CLE"]["ILE_EMAIL"]
        self.assertEqual(r.defaut, "email")
        self.assertEqual([c[0] for c in r.choix()], list(finitions()))

    def test_email_garde_l_allure_d_origine(self):
        e = finitions()["email"]
        for attendu in ("voile: 0,", "debut: 0,", "pic: 0.46,", "fin: 0,", 'assise: ""', "coin: false"):
            self.assertIn(attendu, e)

    def test_themes(self):
        for f in sorted(THEMES.glob("*.json")):
            with self.subTest(theme=f.stem):
                reg = json.loads(f.read_text(encoding="utf-8"))["reglages"]
                self.assertEqual(reg.get("ILE_EMAIL"), {**LOT1, **LOT2}.get(f.stem))
                self.assertNotEqual(reg.get("ILE_FORME"), "point", "au repos, l'île tient sur une ligne")


if __name__ == "__main__":
    unittest.main()
