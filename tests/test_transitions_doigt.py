"""Noren (sakura), rail (cyberjaune) et roulement (« vhs », vaporwave) du plugin nc-gestes : le vrai FRAG_BUREAU, rendu
hors écran par le processeur (tests/helpers/bureau_gl.cpp, aucun lien avec Hyprland), et ce que Bureau.cpp fait du
glissé au pavé tactile. Sauté sans g++ ni EGL/GLES. Le glissé réel se vérifie à la main dans un Hyprland à part."""
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

RACINE = Path(__file__).resolve().parents[1]
SRC = RACINE / "plugins/nc-gestes/src"
MODES = {"noren": 14, "rail": 15, "vhs": 16}


def uni(w, h, *rvb):
    return bytes([*rvb, 255]) * (w * h)


def degrade(w, h, bleu):
    return bytes(v for y in range(h) for x in range(w) for v in (40 + 3 * x % 200, 40 + 5 * y % 200, bleu, 255))


class HorsEcran(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        if not all(shutil.which(x) for x in ("g++", "pkg-config")):
            raise unittest.SkipTest("g++ ou pkg-config absent")
        libs = subprocess.run(["pkg-config", "--cflags", "--libs", "egl", "glesv2"], capture_output=True, text=True)
        if libs.returncode:
            raise unittest.SkipTest("en-têtes EGL/GLES absents")
        tmp = tempfile.TemporaryDirectory()
        cls.addClassCleanup(tmp.cleanup)
        cls.d = Path(tmp.name)
        subprocess.run(["g++", "-std=c++17", str(RACINE / "tests/helpers/bureau_gl.cpp"), "-o", str(cls.d / "sonde"),
                        *libs.stdout.split()], check=True, timeout=120)
        src = (SRC / "Shaders.cpp").read_text(encoding="utf-8")
        for nom, ext in (("VERT", "vert"), ("FRAG_BUREAU", "frag")):
            code = re.search(r"const std::string " + nom + r' = R"GLSL\((.*?)\)GLSL";', src, re.S).group(1)
            (cls.d / ext).write_text(code, encoding="utf-8")

    def rendu(self, mode, w, h, c, haut, bas, sens=-1, echelle=1.0):
        """Pixels RVBA, ligne du haut de l'écran en premier. Palette de la sonde : papier rouge, encre verte."""
        (self.d / "haut").write_bytes(haut)
        (self.d / "bas").write_bytes(bas)
        r = subprocess.run([str(self.d / x) for x in ("sonde", "vert", "frag")] + [str(v) for v in (w, h, echelle, c, sens, mode)] +
                           [str(self.d / x) for x in ("haut", "bas", "rendu")], capture_output=True, text=True, timeout=60,
                           env=dict(os.environ, LIBGL_ALWAYS_SOFTWARE="1", EGL_PLATFORM="surfaceless"))
        if r.returncode == 77:
            self.skipTest("EGL sans écran ou GLES3 indisponible")
        self.assertEqual(r.returncode, 0, r.stderr)
        return (self.d / "rendu").read_bytes()

    def test_depart_et_arrivee_exacts(self):
        for w, h, echelle in ((1, 1, 1), (17, 31, 1.6), (160, 100, 2)):
            a, b = degrade(w, h, 80), degrade(w, h, 180)
            for nom, mode in MODES.items():
                for sens in (-1, 1):
                    for c, image in ((-0.1, a), (0, a), (1, b), (1.1, b)):
                        with self.subTest(transition=nom, sens=sens, c=c, taille=(w, h)):
                            self.assertEqual(self.rendu(mode, w, h, c, a, b, sens, echelle), image)

    def test_part_dans_les_28_premieres_millisecondes(self):
        durees = {n: int(d) for n, d in re.findall(r'\{"([a-z]+)", \d+, (\d+)\}', (SRC / "main.cpp").read_text(encoding="utf-8"))}
        self.assertIn("? P * (1.F - P + DOUX) : DOUX;", (SRC / "Bureau.cpp").read_text(encoding="utf-8"))
        # Facteur du caractère du thème : nc/apparence.lua
        for nom, caractere in (("noren", 1.15), ("rail", 0.75), ("vhs", 1.1)):
            p = 28 / (durees[nom] * caractere)
            c = p * (1 - p + p * p * (3 - 2 * p))
            w, h = 320, 200
            a, b = degrade(w, h, 80), degrade(w, h, 180)
            # en arrière, le noren rejoue la même forme à l'envers, images échangées
            for sens, haut, bas, cc in ((-1, a, b, c), (1, b, a, 1 - c) if nom == "noren" else (1, a, b, c)):
                with self.subTest(transition=nom, sens=sens):
                    pixels = self.rendu(MODES[nom], w, h, cc, haut, bas, sens)
                    bouges = sum(pixels[i:i + 3] != a[i:i + 3] for i in range(0, len(a), 4))
                    self.assertGreater(bouges, 0.01 * w * h)

    def test_opaque_et_seulement_les_couleurs_de_la_palette(self):
        w, h = 160, 100
        noir = uni(w, h, 0, 0, 0)
        for nom, mode in MODES.items():
            for sens in (-1, 1):
                for c in (.02, .2, .5, .8, .98):
                    with self.subTest(transition=nom, sens=sens, c=c):
                        pixels = self.rendu(mode, w, h, c, noir, noir, sens)
                        self.assertEqual(set(pixels[3::4]), {255})
                        # papier et encre de la sonde n'ont pas de bleu : une couleur en dur en laisserait
                        self.assertEqual(set(pixels[2::4]), {0})

    def test_noren_pans_a_plat_sans_trait_ni_jour(self):
        # Au début, seul le pan de gauche se lève : les quatre autres sont encore l'ancien bureau, au pixel près.
        w, h = 400, 120
        a, b = degrade(w, h, 80), uni(w, h, 255, 255, 255)
        pixels = self.rendu(MODES["noren"], w, h, .08, a, b, echelle=.1)
        for y in range(h):
            debut, fin = 4 * (y * w + w // 5 + 12), 4 * (y + 1) * w
            self.assertEqual(pixels[debut:fin], a[debut:fin], y)


class Doigt(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.bureau = (SRC / "Bureau.cpp").read_text(encoding="utf-8")
        cls.main = (SRC / "main.cpp").read_text(encoding="utf-8")

    def test_ces_trois_la_suivent_le_doigt_les_autres_restent_a_hyprland(self):
        seuil = int(re.search(r"constexpr int SUIT_LE_DOIGT = (\d+);", self.bureau).group(1))
        table = re.search(r"BUREAUX\[\] = \{(.*?)\};", self.main).group(1)
        modes = {n: int(m) for n, m in re.findall(r'\{"([a-z]+)", (\d+), \d+\}', table)}
        self.assertEqual({n: m for n, m in modes.items() if m >= seuil}, MODES)

    def test_decalages_d_hyprland_remis_des_que_les_fenetres_sont_ajoutees(self):
        # Le glissé lit ses propres décalages d'une image à l'autre : ceux du plugin ne durent que le temps du rendu.
        rendu = self.bureau[self.bureau.index("void NcGestes::bureauRendu("):]
        rendu = rendu[:rendu.index("\n}\n")]
        pose = rendu.index("poser(")
        self.assertLess(rendu.index("m_renderingSnapshot"), pose)      # jamais dans une capture
        self.assertLess(pose, rendu.index("deposer();"))
        self.assertLess(rendu.index("deposer();"), rendu.index("addPassElement"))

    def test_le_bureau_amene_par_le_doigt_ne_coupe_pas_la_transition(self):
        change = self.bureau[self.bureau.index("void NcGestes::bureauChange("):]
        self.assertIn("(t->doigt && glisse())", change[:change.index("\n}\n")])

    def corps(self, debut):
        code = self.bureau[self.bureau.index(debut):]
        return code[:code.index("\n}\n" if "NcGestes::" in debut else "\n    }\n")]

    def test_glisse_parti_avant_la_bascule_annule_avant_de_rendre_l_ancien_bureau(self):
        # Hyprland a mémorisé les valeurs provisoires : annulé après, il les remettrait par-dessus les bonnes.
        bascule = self.corps("void basculer(")
        self.assertLess(bascule.index("annulerGlisse(t);"), bascule.index("m_forceRendering = t.forceAvant"))
        annule = self.corps("bool annulerGlisse(")
        self.assertIn("t.mode < SUIT_LE_DOIGT", annule)  # page, pluie et paravent : comme avant
        self.assertIn("!N->m_forceRendering", annule)    # un glissé sur un autre écran continue
        # avant de copier l'ancien bureau, même si le doigt n'a pas encore de place
        self.assertIn("(annulerGlisse(*t) || PLACE <= 0.F", self.corps("void NcGestes::bureauDoigt("))

    def test_glisse_enchaine_garde_son_decalage(self):
        # workspace_swipe_forever : finir la transition d'avant remettrait à zéro le décalage du nouveau glissé.
        doigt = self.corps("void NcGestes::bureauDoigt(")
        self.assertLess(doigt.index("(PLACE > 0.F && t->ancien != ACTIF)"), doigt.index("ACTIF->m_renderOffset->setValueAndWarp"))

    def test_image_attendue_sous_le_doigt_jamais_sans_fin(self):
        # Session verrouillée : Hyprland ne dessine plus les bureaux, l'image attendue ne vient pas.
        self.assertIn("ATTENTE_CAPTURE", self.corps("bool attendImage("))
        tick = self.corps("bool NcGestes::bureauTick(")
        self.assertIn("if (attendImage(*t)) {", tick)
        self.assertIn("return !t->doigt || attendImage(*t);", tick)
        self.assertNotIn("t->vif", tick)


if __name__ == "__main__":
    unittest.main()
