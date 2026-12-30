"""Raccourcis ajoutés à Neovim (lua/config/keymaps.lua) : Ctrl + C copie la sélection dans le presse-papiers du système en
mode visuel, et reste une interruption en mode normal."""
from pathlib import Path
import os
import re
import shutil
import subprocess
import tempfile
import unittest

REPO = Path(__file__).resolve().parents[1]
KEYMAPS = REPO / "home/.config/nvim/lua/config/keymaps.lua"


class Keymaps(unittest.TestCase):
    def test_ctrl_c_copie_en_visuel(self):
        src = KEYMAPS.read_text()
        self.assertIn('''map("x", "<C-c>", '"+y', { desc = "Copier (presse-papiers)" })''', src)
        # en mode normal, Ctrl + C n'est pas remplacé (interruption)
        for m in re.finditer(r'map\((\{[^}]*\}|"[a-z]+"),\s*"<C-c>"', src):
            self.assertNotRegex(m.group(1), r'"n"', "Ctrl + C ne doit pas être remplacé en mode normal")

    @unittest.skipUnless(shutil.which("nvim"), "nvim absent")
    def test_coller_sur_une_selection(self):
        """Le mot remplacé est au milieu ou à la fin de la ligne : même place ; et ce qu'on a copié n'est pas perdu."""
        for touches, attendu in (("0wviwp", "foo X"), ("0viwp", "X bar"), ("0viwpwviwp", "X X")):
            with self.subTest(touches), tempfile.TemporaryDirectory(prefix="nc-nvim-coller-") as d:
                env = dict(os.environ, HOME=d, **{f"XDG_{n}_HOME": d for n in ("CONFIG", "DATA", "STATE", "CACHE")},
                           XDG_RUNTIME_DIR=d)
                r = subprocess.run(
                    ["nvim", "--headless", "-i", "NONE", "-u", "NONE", "--cmd", f"set rtp^={KEYMAPS.parents[2]}",
                     "-c", "lua require('config.keymaps')", "-c", "call setline(1, 'foo bar') | call setreg('\"', 'X')",
                     "-c", f"normal {touches}", "-c", "call writefile([getline(1)], $HOME . '/ligne')", "-c", "qa!"],
                    env=env, cwd=d, capture_output=True, text=True, timeout=30)
                self.assertEqual((Path(d) / "ligne").read_text().strip("\n"), attendu, r.stderr)

    def test_documente(self):
        self.assertRegex((REPO / "RACCOURCIS.md").read_text(), r"`Ctrl` \+ `C` en mode visuel \(Neovim\)")


if __name__ == "__main__":
    unittest.main()
