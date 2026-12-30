"""Rétro terminal. Lanceur « La carte perforée », notification « Le listing » et verrou « Le terminal à tube » : les mêmes contrôles
que pour Océan (taille, choix visible, six boutons sur une rangée), et ce qui lui est propre : le code des cartes, la minute d'avant."""
import json
import re
import shutil
import subprocess
import unittest

from tests import test_presentations_ocean as O
from tests import test_presentations_themes as P


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class PresentationsRetro(O.PresentationsOcean):
    THEME = "retro"
    PREMIER = 3                  # neuf résultats, le huitième choisi : la carte a glissé de trois champs


@unittest.skipUnless(P.LUA, "lua absent")
class VerrouRetro(O.VerrouOcean):
    THEME = "retro"
    POLICES = frozenset(("'0xProto', JetBrains Mono, DejaVu Sans Mono, monospace",))
    LIGNE, CORPS = 50, 18
    test_eau_monte = None

    def test_minute_d_avant(self):
        def efface(minute):      # les traits du premier dessin des chiffres : ceux qui ont changé depuis la minute d'avant
            return re.search(r'<g fill="none"[^>]*><path d="([^"]*)"', self.svg(minute=minute)).group(1).count("M")
        self.assertGreater(efface("00"), efface("53"))      # 11:59 → 12:00 : trois chiffres ; 12:52 → 12:53 : un seul
        self.assertGreater(efface("53"), 0)


@unittest.skipUnless(shutil.which("node"), "node absent")
class CartePerforee(unittest.TestCase):
    def test_code(self):
        source = (P.DEPOT / "home/.config/quickshell/nc-ile/DessinRetro.js").read_text(encoding="utf-8")
        code = source[source.index("function trous"):] + 'console.log(JSON.stringify(["A", "é", "J", "r", "S", "Z", "0", "9", "-"].map(trous)))'
        r = subprocess.run(["node", "-e", code], check=True, capture_output=True, text=True, timeout=20)
        self.assertEqual(json.loads(r.stdout), [[0, 3], [0, 7], [1, 3], [1, 11], [2, 4], [2, 11], [2], [11], []])


if __name__ == "__main__":
    unittest.main()
