"""BUREAUX_TRANSITION : un passage de bureau par thème. nc/apparence.lua en tire les styles de workspacesIn et
workspacesOut (et leur courbe) ; pour les transitions du plugin nc-gestes, ce style est le repli
quand le plugin n'est pas chargé. « auto », absent ou inconnu rendent exactement les appels d'avant (ANIM_BUREAUX).
nc.gestes_sync (nc/energie.lua) donne au plugin la transition, coupée avec les animations. Faux hl / nc
(test_caractere_animations) ; le rendu réel est vérifié à la main dans un Hyprland imbriqué (planche)."""
import json
from pathlib import Path
import re
import unittest

from tests.test_caractere_animations import LUA, REF_ANIMS, REF_COURBES, charger_reglages, lancer
from tests.test_geste_fenetres import SYNCHRO, commande_synchro

REPO = Path(__file__).resolve().parents[1]
THEMES = REPO / "home/.local/share/nc/themes"
PLUGIN_BUREAU = REPO / "plugins/nc-gestes/src/Bureau.cpp"
PLUGIN_MAIN = REPO / "plugins/nc-gestes/src/main.cpp"
# Styles de bureau qu'Hyprland 0.57 comprend (WorkspaceAnimationController.cpp) : nom, côté facultatif, pourcentage
STYLE_BUREAU = re.compile(r"^(slide|slidevert|fade|slidefade|slidefadevert)( (top|bottom|left|right))?( -?\d{1,3}%)?$")


def transitions_du_plugin():
    ligne = re.search(r"constexpr SGeste BUREAUX\[\] = \{(.*?)\};", PLUGIN_MAIN.read_text(encoding="utf-8")).group(1)
    return re.findall(r'\{"([a-z]+)", \d+, \d+\}', ligne)


def valeurs():
    return [v for v, _ in charger_reglages().PAR_CLE["BUREAUX_TRANSITION"].choix()]


def transitions_des_themes():
    return {f.stem: json.loads(f.read_text(encoding="utf-8"))["reglages"].get("BUREAUX_TRANSITION")
            for f in sorted(THEMES.glob("*.json"))}


def bureau_synchro(reg, **cas):
    c = commande_synchro(reg, **cas)
    m = SYNCHRO.fullmatch(c)
    assert m, c
    return m.group(1), m.group(4)


class Choix(unittest.TestCase):
    def test_plugin_et_reglages_d_accord(self):
        plugin = transitions_du_plugin()
        self.assertEqual(plugin, ["page", "pluie", "paravent", "noren", "rail", "vhs"])
        self.assertEqual(valeurs()[0], "auto")
        self.assertTrue(set(plugin) <= set(valeurs()))

    def test_une_transition_distincte_par_theme(self):
        par_theme = transitions_des_themes()
        self.assertEqual(len(par_theme), 23)
        # noctalia garde « auto » : son style.conf reste celui de main à l'octet (test_themes)
        self.assertIsNone(par_theme.pop("noctalia"))
        self.assertEqual(len(set(par_theme.values())), 22, par_theme)
        # paravent : au choix, aucun thème ne l'a plus
        self.assertEqual(set(par_theme.values()), set(valeurs()) - {"auto", "paravent"})
        self.assertEqual(par_theme["papier"], "page")
        self.assertEqual(par_theme["matrice"], "pluie")
        self.assertEqual(par_theme["sakura"], "noren")
        self.assertEqual(par_theme["cyberjaune"], "rail")
        self.assertEqual(par_theme["vaporwave"], "vhs")

    def test_le_plugin_accepte_bureau(self):
        src = PLUGIN_MAIN.read_text(encoding="utf-8")
        self.assertIn('KEY == "bureau" && (VAL == "natif" || bureauNomme(VAL))', src)
        self.assertIn("m_events.workspace.active.listen", src)
        self.assertIn("m_events.render.stage.listen", src)


def fonction(src, signature):
    """Corps d'une fonction de Bureau.cpp, de sa signature à l'accolade fermante de même retrait."""
    debut = src.index(signature)
    retrait = src[src.rindex("\n", 0, debut) + 1:debut]
    return src[debut:src.index("\n" + retrait + "}\n", debut)]


class Plugin(unittest.TestCase):
    """Revue de la PR 76 contre les sources d'Hyprland 0.57.2 ; rendu et repro vérifiés dans un Hyprland imbriqué."""

    @classmethod
    def setUpClass(cls):
        cls.src = PLUGIN_BUREAU.read_text(encoding="utf-8")

    def test_liaisons_gl_par_le_cache_d_hyprland(self):
        # CFramebufferBindingGuard ne restaure que m_boundDrawFB / m_boundReadFB : aucune liaison GL directe
        self.assertNotIn("glBindFramebuffer", self.src)
        self.assertIn("bindFramebuffer(GL_READ_FRAMEBUFFER", fonction(self.src, "bool copier("))

    def test_veille_dpms_comme_ecran_eteint(self):
        # setDPMS(false) ne touche que m_dpmsStatus : vérifié à chaque tick et au lancement
        self.assertIn("m_dpmsStatus", fonction(self.src, "bool valide("))
        self.assertIn("m_dpmsStatus", fonction(self.src, "bool dessinable("))
        self.assertIn("!dessinable(MON)", fonction(self.src, "void NcGestes::bureauChange("))

    def test_bureau_permute_retrouve_son_opacite(self):
        # swapActiveWorkspaces ne relance pas l'animation : le nouveau bureau, actif sur l'autre écran, est rendu
        # visible tant qu'aucune animation native n'a pris la main
        corps = fonction(self.src, "void basculer(")
        self.assertIn("m_activeWorkspace == N", corps)
        self.assertIn("isBeingAnimated()", corps)
        self.assertIn("goal() == 0.F", corps)


@unittest.skipUnless(LUA, "lua absent")
class Apparence(unittest.TestCase):
    def test_auto_absent_inconnu_identiques_a_main(self):
        for reg in ({}, {"BUREAUX_TRANSITION": "auto"}, {"BUREAUX_TRANSITION": "inconnu"}, {"BUREAUX_TRANSITION": ""}):
            c, a, _ = lancer(reg)
            self.assertEqual(c, REF_COURBES, reg)
            self.assertEqual(a, REF_ANIMS, reg)

    def test_chaque_transition_valide_et_distincte(self):
        vues = {}
        for v in valeurs()[1:]:
            with self.subTest(transition=v):
                c, a, _ = lancer({"BUREAUX_TRANSITION": v, "ANIM_BUREAUX": "fade"})
                par_leaf = {x[0]: x for x in a}
                self.assertNotIn("workspaces", par_leaf)            # remplacée par l'entrée et la sortie
                entree, sortie = par_leaf["workspacesIn"], par_leaf["workspacesOut"]
                for x in (entree, sortie):
                    self.assertRegex(x[4], STYLE_BUREAU)
                    self.assertTrue(x[1])
                    self.assertGreater(x[2], 0)
                    self.assertEqual(x[3], "bureaux" if "bureaux" in c else "emphasized")
                # le bureau caché garde son animation
                self.assertEqual(par_leaf["specialWorkspace"], ["specialWorkspace", True, 3.5, "emphasized", "slidevert -100%"])
                vues[v] = json.dumps([entree[2:], sortie[2:], c.get("bureaux")])
        self.assertEqual(len(set(vues.values())), len(vues), vues)

    def test_vitesse_et_caractere_s_appliquent(self):
        _, a, _ = lancer({"BUREAUX_TRANSITION": "extinction", "FENETRES_ANIMATIONS_VITESSE": "lente"})
        par_leaf = {x[0]: x for x in a}
        self.assertAlmostEqual(par_leaf["workspacesIn"][2], 3.5 * 1.5)
        self.assertAlmostEqual(par_leaf["workspacesOut"][2], 3.5 * 1.5 * 0.45)


@unittest.skipUnless(LUA, "lua absent")
class Synchro(unittest.TestCase):
    def test_transition_du_plugin_sinon_natif(self):
        plugin = set(transitions_du_plugin())
        for v in valeurs():
            with self.subTest(transition=v):
                self.assertEqual(bureau_synchro({"BUREAUX_TRANSITION": v}), ("1", v if v in plugin else "natif"))
        self.assertEqual(bureau_synchro({}), ("1", "natif"))

    def test_coupee_avec_les_animations(self):
        for reg, cas in (({"FENETRES_ANIMATIONS": False}, {}), ({"FENETRES_CARACTERE": "aucun"}, {}),
                         ({"EFFETS": "aucun"}, {}), ({}, {"profil": "power-saver"}), ({}, {"jeu": True}),
                         ({"ILE_ANIM_BATTERIE": "aucune"}, {"batterie": True})):
            with self.subTest(reg=reg, cas=cas):
                self.assertEqual(bureau_synchro({"BUREAUX_TRANSITION": "page", **reg}, **cas), ("0", "page"))


if __name__ == "__main__":
    unittest.main()
