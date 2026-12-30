"""hypr/nc/energie.lua : nc.flou (nc-shell-msg, à la fermeture du carrousel des fonds) remet le flou choisi dans nc-reglages
(FENETRES_FLOU), sans suivre le halo (FENETRES_HALO). Hors Hyprland, avec un faux hl."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ENERGIE = Path(__file__).resolve().parents[1] / "home/.config/hypr/nc/energie.lua"
LUA = shutil.which("lua5.4") or shutil.which("lua")

HARNAIS = r'''
local reglages = { FENETRES_FLOU = arg[2] == "oui", FENETRES_HALO = arg[3] == "oui" }
nc = { profil = { profil = arg[4], batterie = false }, t = function(fr) return fr end,
       reglage = function(c, d) if reglages[c] ~= nil then return reglages[c] end return d end }
local flou
hl = { exec_cmd = function() end, animation = function() end,
       config = function(t) if t.decoration and t.decoration.blur then flou = t.decoration.blur.enabled end end }
dofile(arg[1])
local charge = flou
nc.flou(false)
local ouvert = flou
nc.flou(true)
print(charge, ouvert, flou, nc.flou_actif)
'''


@unittest.skipUnless(LUA, "lua requis")
class FlouApresLeCarrousel(unittest.TestCase):
    def flou(self, flou, halo, profil="balanced", jeu=False):
        """(au chargement, carrousel ouvert, carrousel fermé, halo permis)"""
        with tempfile.TemporaryDirectory(prefix="nc-flou-") as d:
            if jeu:
                (Path(d) / "nc-mode-jeu").write_text("")
            env = dict(os.environ, HOME=d, XDG_RUNTIME_DIR=d, NC_SYSFS=d)
            r = subprocess.run([LUA, "-", str(ENERGIE), flou, halo, profil], input=HARNAIS, env=env,
                               capture_output=True, text=True, timeout=10)
            self.assertEqual(r.returncode, 0, r.stderr)
            return r.stdout.split()

    def test_le_flou_revient_comme_avant(self):
        self.assertEqual(self.flou("oui", "non"), ["true", "false", "true", "false"])
        self.assertEqual(self.flou("non", "oui"), ["false", "false", "false", "true"])
        self.assertEqual(self.flou("oui", "oui"), ["true", "false", "true", "true"])

    def test_economie_et_mode_jeu_le_gardent_coupe(self):
        self.assertEqual(self.flou("oui", "oui", profil="power-saver"), ["false"] * 4)
        self.assertEqual(self.flou("oui", "oui", jeu=True), ["false"] * 4)


if __name__ == "__main__":
    unittest.main()
