"""Cas limites d'automatismes.lua : faux hl, aucun accès à la session graphique."""
import tempfile
import unittest
from pathlib import Path

from tests import test_automatismes as support


@unittest.skipUnless(support.shutil.which("lua"), "Lua requis")
class BordsAutomatismes(unittest.TestCase):
    lancer = support.Automatismes.lancer

    def test_cockpit_sur_ecran_tourne(self):
        """Le cockpit doit remplir la zone utile en portrait, pas celle d'avant la rotation."""
        for rotation in range(8):
            with self.subTest(rotation=rotation), tempfile.TemporaryDirectory() as d:
                sortie = self.lancer('''
local m = { x = 200, y = 100, width = 2500, height = 1250, scale = 1.25, transform = %d }
nc.reserve = function() return { left = 5, top = 40, right = 15, bottom = 10 } end
hl.dsp = { window = {
    resize = function(p) return { "taille", p.x, p.y } end,
    move = function(p) return { "position", p.x, p.y } end,
} }
hl.dispatch = function(p) print(table.concat(p, "\\t")) end
emettre("window.open", { class = "org.quickshell", title = "JARVIS", initial_title = "JARVIS",
    floating = true, address = "0x1", monitor = m })
''' % rotation, d)
                largeur, hauteur = (1000, 2000) if rotation % 2 else (2000, 1000)
                self.assertEqual(sortie.splitlines(), [
                    f"taille\t{largeur - 40}\t{hauteur - 70}", "position\t215\t150",
                ])

    def test_memoire_en_proportions_de_l_ecran_tourne(self):
        """La mémoire doit rester proportionnelle à la surface visible de l'écran."""
        with tempfile.TemporaryDirectory() as d:
            self.lancer('''
emettre("window.close", { class = "app", initial_title = "portrait", floating = true, address = "0x1",
    at = { x = 100, y = 200 }, size = { x = 400, y = 600 },
    monitor = { x = 0, y = 0, width = 2000, height = 1000, scale = 1, transform = 1 } })
''', d)
            note = (Path(d) / "etat/noctalia-config/fenetres-flottantes").read_text()
            self.assertEqual(note, "app|portrait=0.1000,0.1000,0.4000,0.3000")


if __name__ == "__main__":
    unittest.main()
