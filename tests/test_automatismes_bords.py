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

    def test_memoire_illisible_ignoree_sans_perdre_les_autres_fenetres(self):
        """Une coordonnée abîmée ne doit bloquer ni la réouverture ni la sauvegarde suivante."""
        for indice in range(4):
            for mauvais in (".", "0..1"):
                with self.subTest(indice=indice, mauvais=mauvais), tempfile.TemporaryDirectory() as d:
                    dossier = Path(d) / "etat/noctalia-config"
                    dossier.mkdir(parents=True)
                    valeurs = ["0.1", "0.1", "0.4", "0.3"]
                    valeurs[indice] = mauvais
                    note = dossier / "fenetres-flottantes"
                    note.write_text("app|abime=" + ",".join(valeurs) + "\ntemoin|t=0.1,0.1,0.4,0.3\n")
                    sortie = self.lancer('''
local appels = 0
hl.dispatch = function() appels = appels + 1 end
emettre("window.open", { class = "app", initial_title = "abime", floating = true, address = "0x1" })
print("abime", appels)
emettre("window.open", { class = "temoin", initial_title = "t", floating = true, address = "0x2" })
print("temoin", appels)
emettre("window.close", { class = "nouvelle", initial_title = "t", floating = true, address = "0x3",
    at = { x = 100, y = 100 }, size = { x = 400, y = 300 } })
''', d)
                    self.assertEqual(sortie.splitlines(), ["abime\t0", "temoin\t2"])
                    self.assertEqual(note.read_text().splitlines(), [
                        "temoin|t=0.1000,0.1000,0.4000,0.3000",
                        "nouvelle|t=0.0500,0.1000,0.2000,0.3000",
                    ])


if __name__ == "__main__":
    unittest.main()
