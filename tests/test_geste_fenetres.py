"""FENETRES_GESTE : un geste d'ouverture par thème. nc/apparence.lua en tire le style natif de windowsIn (et sa courbe
pour le repli de rail et feuille) ; pour les gestes du plugin nc-gestes, ce style est le repli quand le plugin n'est pas chargé.
« auto », absent ou inconnu rendent exactement les appels d'avant. nc.gestes_sync (nc/energie.lua) donne au plugin le
geste, coupé avec les animations. Faux hl / nc (test_caractere_animations)."""
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import unittest

from tests.test_caractere_animations import (APPARENCE, ENERGIE, LUA, PRELUDE, REF_ANIMS, REF_COURBES, charger_reglages,
                                             lancer)

REPO = Path(__file__).resolve().parents[1]
THEMES = REPO / "home/.local/share/nc/themes"
PLUGIN_MAIN = REPO / "plugins/nc-gestes/src/main.cpp"
# Styles de fenêtre qu'Hyprland 0.57 comprend (WindowAnimationController.cpp) : tout autre texte tombe en popin
STYLE_FENETRE = re.compile(r"^(popin \d{1,3}%|slide( (top|bottom|left|right))?|gnomed)$")


def gestes_du_plugin():
    tableau = re.search(r"constexpr SGeste GESTES\[\] = \{(.*?)\};", PLUGIN_MAIN.read_text(encoding="utf-8"), re.S).group(1)
    return re.findall(r'\{"([a-z]+)", (?:GESTE_GOUTTE|\d+), \d+\}', tableau)


def gestes_des_themes():
    return {f.stem: json.loads(f.read_text(encoding="utf-8"))["reglages"].get("FENETRES_GESTE") for f in sorted(THEMES.glob("*.json"))}


def commande_synchro(reg, profil=None, batterie=False, jeu=False):
    """La commande hyprctl que nc.gestes_sync lance au chargement de nc/energie.lua."""
    with tempfile.TemporaryDirectory() as run:
        if jeu:
            Path(run, "nc-mode-jeu").touch()
        lig = ", ".join(f"{k} = {json.dumps(v)}" for k, v in reg.items())     # json : true / false / "texte", comme Lua
        code = (f"REG = {{ {lig} }}\nPROFIL = {json.dumps(profil) if profil else 'nil'}\nBATTERIE = {json.dumps(batterie)}\n"
                + PRELUDE + f'dofile("{APPARENCE}")\ndofile("{ENERGIE}")\nio.write(cmds[#cmds])\n')
        r = subprocess.run([LUA, "-"], input=code, capture_output=True, text=True, timeout=30,
                           env=dict(os.environ, XDG_RUNTIME_DIR=run))
    assert r.returncode == 0, r.stdout + r.stderr
    return r.stdout


# Le geste d'abord, renvoyé en « natif » avec le même enabled si le plugin chargé le refuse (plugin plus ancien), puis la
# transition de bureau dans un dernier appel (un plugin d'avant les transitions refuse « bureau »)
SYNCHRO = re.compile(r'r=\$\(hyprctl nc-gestes set enabled ([01]) mode ([a-z]+) speed (\d+\.\d\d) 2>/dev/null\); '
                     r'test "\$r" = ok \|\| hyprctl nc-gestes set enabled \1 mode natif speed \3 >/dev/null 2>&1; '
                     r"hyprctl nc-gestes set bureau ([a-z]+) >/dev/null 2>&1")

# Faux hyprctl : le « set » de plugins/nc-gestes/src/main.cpp (paires cumulables, une valeur refusée rejette toute la
# commande), avec les gestes et transitions connus du plugin simulé ; état et appels dans NC_FAUX_ETAT.
FAUX_HYPRCTL = r'''#!/usr/bin/env python3
import json, os, sys
chemin = os.environ["NC_FAUX_ETAT"]
with open(chemin) as f:
    etat = json.load(f)
args = sys.argv[1:]
etat["appels"].append(" ".join(args))
gestes = set(os.environ["NC_FAUX_GESTES"].split()) | {"natif"}
bureaux = set(os.environ["NC_FAUX_BUREAUX"].split()) | {"natif"}
rep = "ok"
if args[:2] != ["nc-gestes", "set"] or len(args) < 4 or len(args) % 2:
    rep = "nc-gestes : usage"
else:
    suivant = dict(etat["config"])
    for k, v in zip(args[2::2], args[3::2]):
        if k == "enabled" and v in ("0", "1"):
            suivant["enabled"] = v == "1"
        elif (k == "mode" and v in gestes) or (k == "bureau" and v in bureaux):
            suivant[k] = v
        elif k == "speed" and 0.1 <= float(v) <= 10:
            suivant["speed"] = float(v)
        else:
            rep = f"nc-gestes : valeur refusée {k} {v}"
            break
    else:
        etat["config"] = suivant
print(rep)
with open(chemin, "w") as f:
    json.dump(etat, f)
'''


def plugin_simule(reg, gestes, bureaux=(), **cas):
    """Lance la commande de nc.gestes_sync contre un faux plugin chargé (goutte actif, comme sous Rose Aube) qui ne
    connaît que ces gestes et transitions : (config finale, appels « set » reçus)."""
    commande = commande_synchro(reg, **cas)
    with tempfile.TemporaryDirectory() as d:
        Path(d, "hyprctl").write_text(FAUX_HYPRCTL, encoding="utf-8")
        Path(d, "hyprctl").chmod(0o755)
        etat = Path(d, "etat.json")
        etat.write_text(json.dumps({"config": {"enabled": True, "mode": "goutte", "bureau": "natif", "speed": 1.0},
                                    "appels": []}), encoding="utf-8")
        env = dict(os.environ, PATH=f"{d}:{os.environ['PATH']}", NC_FAUX_ETAT=str(etat),
                   NC_FAUX_GESTES=" ".join(gestes), NC_FAUX_BUREAUX=" ".join(bureaux))
        subprocess.run(["sh", "-c", commande], env=env, check=True, timeout=30)
        fin = json.loads(etat.read_text(encoding="utf-8"))
    return fin["config"], fin["appels"]


def synchro(reg, profil=None, batterie=False, jeu=False):
    """(enabled, mode, speed) de la commande de nc.gestes_sync."""
    c = commande_synchro(reg, profil, batterie, jeu)
    m = SYNCHRO.fullmatch(c)
    assert m, c
    return m.groups()[:3]


class Choix(unittest.TestCase):
    def test_plugin_et_reglages_d_accord(self):
        valeurs = [v for v, _ in charger_reglages().PAR_CLE["FENETRES_GESTE"].choix()]
        plugin = gestes_du_plugin()
        self.assertEqual(len(plugin), 16)
        self.assertEqual(valeurs[0], "auto")
        for g in plugin:
            self.assertIn(g, valeurs)          # chaque geste du plugin se choisit dans nc-reglages

    def test_un_geste_distinct_par_theme(self):
        par_theme = gestes_des_themes()
        self.assertEqual(len(par_theme), 23)
        # noctalia garde « auto » : son style.conf reste celui de main à l'octet (test_themes)
        self.assertIsNone(par_theme.pop("noctalia"))
        self.assertEqual(len(set(par_theme.values())), 22, par_theme)
        self.assertTrue(set(gestes_du_plugin()) <= set(par_theme.values()))


@unittest.skipUnless(LUA, "lua absent")
class Apparence(unittest.TestCase):
    def test_auto_absent_inconnu_identiques_a_main(self):
        for reg in ({"FENETRES_GESTE": "auto"}, {"FENETRES_GESTE": "inconnu"}, {"FENETRES_GESTE": ""}):
            c, a, _ = lancer(reg)
            self.assertEqual(c, REF_COURBES, reg)
            self.assertEqual(a, REF_ANIMS, reg)

    def test_chaque_geste_un_style_valide(self):
        for v, _ in charger_reglages().PAR_CLE["FENETRES_GESTE"].choix():
            if v == "auto":
                continue
            with self.subTest(geste=v):
                c, a, _ = lancer({"FENETRES_GESTE": v, "FENETRES_OUVERTURE": "gnomed"})
                entree, sortie = a[2], a[3]
                self.assertEqual(entree[0], "windowsIn")
                self.assertRegex(entree[4], STYLE_FENETRE)
                self.assertEqual(sortie[4], entree[4])          # la fermeture suit le même geste
                courbe = "geste" in c
                self.assertEqual(courbe, v in ("rail", "feuille"))
                self.assertEqual(entree[3], "geste" if courbe else "emphasized")

    def test_le_geste_passe_avant_l_ouverture(self):
        _, a, _ = lancer({"FENETRES_GESTE": "horizon", "FENETRES_OUVERTURE": "gnomed"})
        self.assertEqual(a[2][4], "slide bottom")

    def test_scrolling_la_colonne_qui_glisse_entre_opaque(self):
        """Disposition scrolling et geste qui glisse (Kanagawa : « slide right ») : la nouvelle colonne entre dans le même
        mouvement que la colonne qui lui fait de la place (windowsIn et windowsMove : même vitesse, même courbe) et son
        fondu d'entrée est court, rapide au départ : le fond d'écran ne se voit plus à travers elle pendant qu'elle glisse."""
        for caractere in ("auto", "doux", "vif", "sec", "rebond"):
            for geste in ("courant", "debouche", "bloc", "volet", "horizon"):
                with self.subTest(caractere=caractere, geste=geste):
                    _, a, _ = lancer({"FENETRES_DISPOSITION": "scrolling", "FENETRES_GESTE": geste,
                                      "FENETRES_CARACTERE": caractere})
                    f = {x[0]: x for x in a}
                    self.assertTrue(f["windowsIn"][4].startswith("slide"))
                    self.assertEqual(f["fadeIn"][3], "emphasized")
                    self.assertLessEqual(f["fadeIn"][2], f["windowsIn"][2] / 3)
        _, a, _ = lancer({"FENETRES_DISPOSITION": "scrolling", "FENETRES_GESTE": "courant", "FENETRES_CARACTERE": "doux"})
        f = {x[0]: x for x in a}
        self.assertEqual(f["windowsIn"][4], "slide right")
        self.assertEqual(f["windowsIn"][2:4], f["windowsMove"][2:4])

    def test_fondu_d_entree_inchange_ailleurs(self):
        """Hors scrolling, ou en scrolling avec un geste qui ne glisse pas (le fondu fait alors le geste) : fondu d'avant."""
        for reg in ({"FENETRES_GESTE": "courant"}, {"FENETRES_DISPOSITION": "dwindle", "FENETRES_GESTE": "courant"},
                    {"FENETRES_DISPOSITION": "master", "FENETRES_GESTE": "bloc"},
                    {"FENETRES_DISPOSITION": "scrolling", "FENETRES_GESTE": "fondu"},
                    {"FENETRES_DISPOSITION": "scrolling", "FENETRES_GESTE": "apparition"},
                    {"FENETRES_DISPOSITION": "scrolling", "FENETRES_GESTE": "centre"},
                    {"FENETRES_DISPOSITION": "scrolling"}):
            with self.subTest(reg=reg):
                _, a, _ = lancer(reg)
                self.assertEqual({x[0]: x for x in a}["fadeIn"], ["fadeIn", True, 3, "standard", ""])

    def test_gestes_natifs_tous_differents(self):
        """Deux thèmes à geste natif n'ouvrent pas leurs fenêtres de la même façon (même style windowsIn) ; le repli sans
        plugin de rail et feuille non plus."""
        plugin = set(gestes_du_plugin())
        styles = {}
        for v, _ in charger_reglages().PAR_CLE["FENETRES_GESTE"].choix():
            if v != "auto" and (v not in plugin or v in ("rail", "feuille")):
                styles[v] = lancer({"FENETRES_GESTE": v})[1][2][4]
        self.assertEqual(len(styles), 9, styles)
        self.assertEqual(len(set(styles.values())), len(styles), styles)
        self.assertEqual(styles["apparition"], "gnomed")


@unittest.skipUnless(LUA, "lua absent")
class Synchro(unittest.TestCase):
    def test_geste_du_plugin_sinon_natif(self):
        plugin = set(gestes_du_plugin())
        for v, _ in charger_reglages().PAR_CLE["FENETRES_GESTE"].choix():
            with self.subTest(geste=v):
                self.assertEqual(synchro({"FENETRES_GESTE": v}), ("1", v if v in plugin else "natif", "1.00"))
        self.assertEqual(synchro({}), ("1", "natif", "1.00"))

    def test_coupe_avec_les_animations(self):
        for reg, cas in (({"FENETRES_ANIMATIONS": False}, {}), ({"FENETRES_CARACTERE": "aucun"}, {}),
                         ({"EFFETS": "aucun"}, {}), ({}, {"profil": "power-saver"}), ({}, {"jeu": True}),
                         ({"ILE_ANIM_BATTERIE": "aucune"}, {"batterie": True})):
            with self.subTest(reg=reg, cas=cas):
                self.assertEqual(synchro({"FENETRES_GESTE": "goutte", **reg}, **cas)[:2], ("0", "goutte"))
        # Économie avec les effets gardés (ECO_EFFETS) : le geste reste
        self.assertEqual(synchro({"FENETRES_GESTE": "goutte", "ECO_EFFETS": False}, profil="power-saver")[0], "1")

    def test_vitesse(self):
        for reg, batterie, vitesse in (({}, True, "1.25"), ({"ILE_ANIM_BATTERIE": "continues"}, True, "1.00"),
                                       ({"FENETRES_ANIMATIONS_VITESSE": "lente"}, False, "0.67"),
                                       ({"FENETRES_ANIMATIONS_VITESSE": "rapide"}, False, "1.54"),
                                       ({"FENETRES_CARACTERE": "vif"}, False, "1.33")):
            with self.subTest(reg=reg, batterie=batterie):
                self.assertEqual(synchro({"FENETRES_GESTE": "maree", **reg}, batterie=batterie), ("1", "maree", vitesse))

    def test_plugin_ancien_refuse_le_geste_repli_natif(self):
        # nc-gestes 0.2 resté chargé (en-têtes d'un autre Hyprland, compilation ratée) : il ne connaît ni feuille ni
        # rail et rejette toute la commande. Sans renvoi, il garderait goutte (et son finishAnimation() qui court-
        # circuite le repli natif) et perdrait même « enabled 0 ».
        ancien = [g for g in gestes_du_plugin() if g not in ("feuille", "rail")]
        for geste in ("rail", "feuille"):
            for reg, enabled in (({}, True), ({"FENETRES_ANIMATIONS": False}, False), ({"FENETRES_CARACTERE": "aucun"}, False)):
                with self.subTest(geste=geste, reg=reg):
                    config, _ = plugin_simule({"FENETRES_GESTE": geste, **reg}, ancien)
                    self.assertEqual((config["mode"], config["enabled"]), ("natif", enabled))

    def test_plugin_a_jour_un_seul_appel(self):
        for geste in ("rail", "feuille", "goutte"):
            with self.subTest(geste=geste):
                config, appels = plugin_simule({"FENETRES_GESTE": geste}, gestes_du_plugin())
                self.assertEqual((config["mode"], config["enabled"]), (geste, True))
                self.assertEqual([a for a in appels if " mode " in a], [f"nc-gestes set enabled 1 mode {geste} speed 1.00"])


if __name__ == "__main__":
    unittest.main()
