"""Les couleurs de l'île suivent le fond sur demande, sans remplacer le thème."""
import json
from pathlib import Path
import runpy
import shutil
import subprocess
import tempfile
import unittest

from tests import _ile_hors_ecran as H
from tests.test_refonte_ile_controle_reglages import ECHECS_QML


PALETTE_SOMBRE = {"fond": "#162915", "texte": "#f2f3f2", "accent": "#70e467",
                  "carte": "#1e321d", "sombre": True}
PALETTE_CLAIRE = {"fond": "#f5f0e2", "texte": "#24281c", "accent": "#335b27",
                  "carte": "#ede7d6", "sombre": False}
THEMES = {
    "kanagawa": ("#162f32", "#f1ebd3", "#d5ca9e"),
    "gruvbox": ("#282828", "#fbf1c7", "#b8bb26"),
    "papier": ("#f5efe0", "#1c1a17", "#8b1a1a"),
}


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class CouleursFondHorsEcran(unittest.TestCase):
    def lire_couleurs(self, theme, palette, mode=None, style="terminal"):
        outil = runpy.run_path(str(H.REPO / "outils/rendu-ile.py"))
        with tempfile.TemporaryDirectory(prefix="ncc-") as dossier:
            root = Path(dossier)
            reglages = root / "reglages.conf"
            reglages.write_text(f"STYLE={theme}\nILE_STYLE={style}\nILE_RESUME_REVEIL=non\n"
                               + (f"ILE_COULEURS={mode}\n" if mode else ""), encoding="utf-8")
            couleurs = root / "palette-ile.json"
            couleurs.write_text(json.dumps(palette), encoding="utf-8")
            qml = outil["preparer"](root, "fermee", reglages, couleurs)
            shell = qml / "test_couleurs_fond.qml"
            shell.write_text(H.ENTETE + SCENARIO, encoding="utf-8")
            r = subprocess.run(["qs", "--no-color", "-p", str(shell)],
                               env=outil["environnement"](root, root / "inutilise.png"),
                               capture_output=True, text=True, timeout=15)
            journal = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, journal)
            for erreur in ECHECS_QML:
                self.assertNotIn(erreur, journal)
            marque = "COULEURS_ILE "
            ligne = next((l.split(marque, 1)[1] for l in journal.splitlines() if marque in l), "")
            self.assertTrue(ligne, journal)
            return json.loads(ligne)

    def test_le_fond_remplace_les_couleurs_du_theme(self):
        for theme, palette, style, sur_accent in (("kanagawa", PALETTE_SOMBRE, "terminal", "#000000"),
                                                  ("gruvbox", PALETTE_SOMBRE, "terminal", "#000000"),
                                                  ("papier", PALETTE_CLAIRE, "terminal", "#ffffff"),
                                                  ("apple", PALETTE_CLAIRE, "noir", "#ffffff"),
                                                  ("oled", PALETTE_SOMBRE, "noir", "#000000")):
            with self.subTest(theme=theme):
                resultat = self.lire_couleurs(theme, palette, "fond", style)
                attendu = [palette[cle] for cle in ("fond", "texte", "accent")]
                self.assertEqual(resultat["panneaux"], attendu)
                self.assertEqual(resultat["lanceur"], attendu)
                self.assertEqual(resultat["fonds"], [palette["fond"]] * 3)
                self.assertEqual(resultat["carte"], palette["carte"])
                self.assertEqual(resultat["sombre"], palette["sombre"])
                self.assertEqual(resultat["secondaire"], palette["texte"])
                self.assertEqual(resultat["surAccent"], sur_accent)

    def test_par_defaut_les_couleurs_du_theme_restent(self):
        for theme, attendu in THEMES.items():
            for mode in (None, "theme"):
                with self.subTest(theme=theme, mode=mode):
                    resultat = self.lire_couleurs(theme, PALETTE_SOMBRE, mode)
                    self.assertEqual(resultat["panneaux"], list(attendu))
                    self.assertEqual(resultat["lanceur"], list(attendu))
                    self.assertEqual(resultat["fonds"], ["#252621", "#322a20", "#221c2c"])


SCENARIO = r'''
ShellRoot {
    Ile { visible: true; modelData: ({ name: "TEST", width: 800, height: 680 }) }
    function couleurs(p) { return [String(p.papier), String(p.encre), String(p.accent)] }
    Timer {
        interval: 50; running: true; repeat: true
        onTriggered: {
            if (!Reglages.val("STYLE", "") || !Couleurs.p.fond) return
            const p = PetalePanneaux
            console.warn("COULEURS_ILE " + JSON.stringify({
                panneaux: couleurs(p), lanceur: couleurs(p.paletteLanceur),
                fonds: [p.fondLanceurBrut, p.fondAtelier, p.fondCour].map(c => String(c)),
                carte: String(p.fondDoux), sombre: Couleurs.sombre,
                secondaire: String(p.secondaire), surAccent: String(p.surAccent)
            }))
            Qt.quit()
        }
    }
}
'''
