"""Terminal déroulant (special:term) rangé dès qu'on va ailleurs : une autre fenêtre activée, sur cet écran ou un autre
(l'écran du terminal repris un instant, puis la fenêtre choisie), un autre bureau ; jamais quand c'est lui qui s'active.
Ce qu'on y lance s'ouvre sur le bureau du dessous. La zone de l'île qui range au clic sur le bureau vide n'existe que
tant qu'il est sorti."""
from pathlib import Path
import shutil
import subprocess
import unittest

REPO = Path(__file__).resolve().parents[1]


@unittest.skipUnless(shutil.which("lua"), "Lua requis")
class TerminalDeroulant(unittest.TestCase):
    def test_lance_kitty_uniquement_a_la_creation_du_bureau_vide(self):
        harness = r'''
local creation, lancements
lancements = {}
hl = {
    window_rule = function() end,
    layer_rule = function() end,
    workspace_rule = function() end,
    on = function(e, f) if e == "workspace.created" then creation = f end end,
    exec_cmd = function(cmd, regles) lancements[#lancements + 1] = {cmd, regles.workspace} end,
}
nc = { reglage = function(_, defaut) return defaut end }
dofile(arg[1])
assert(creation, "pas de lancement sur workspace.created")
creation({ name = "1", is_empty = true })
creation({ name = "special:term", is_empty = false })
assert(#lancements == 0, "lancement hors du bureau terminal vide")
creation({ name = "special:term", is_empty = true })
assert(#lancements == 1 and lancements[1][1] == "kitty --class dropterm"
    and lancements[1][2] == "special:term silent", "kitty doit rester sur le bureau terminal")
'''
        r = subprocess.run(["lua", "-", str(REPO / "home/.config/hypr/nc/regles.lua")],
                           input=harness, text=True, capture_output=True, timeout=5)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)

    def test_la_regle_de_classe_garde_le_terminal_sur_son_bureau(self):
        # Sans elle, un kitty lancé par un intermédiaire (autre numéro de processus) s'ouvre sur le bureau courant :
        # special:term reste vide, donc chaque appui en lance un nouveau.
        harness = r'''
local regles = {}
hl = {
    window_rule = function(r) regles[r.name or ""] = r end,
    layer_rule = function() end,
    workspace_rule = function() end,
    on = function() end,
    exec_cmd = function() end,
}
nc = { reglage = function(_, defaut) return defaut end }
dofile(arg[1])
local r = assert(regles["terminal-deroulant"], "règle absente")
assert(r.match.class == "^(dropterm)$", "classe")
assert(r.workspace == "special:term silent", "bureau du terminal absent de la règle de classe")
'''
        r = subprocess.run(["lua", "-", str(REPO / "home/.config/hypr/nc/regles.lua")],
                           input=harness, text=True, capture_output=True, timeout=5)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)

    def test_range_quand_on_va_ailleurs(self):
        source = (REPO / "home/.config/hypr/nc/automatismes.lua").read_text()
        debut = source.index("-- Terminal déroulant (Super + touche sous Échap")
        fin = source.index("-- Fenêtre réduite (nc-fenetre", debut)
        harness = r'''
local handlers, actions, monitors, actif = {}, {}, {}, nil
hl = {
 on = function(e, f) handlers[e] = f end,
 get_monitors = function() return monitors end,
 get_active_monitor = function() return actif end,
 dispatch = function(a) actions[#actions + 1] = a end,
 dsp = { focus = function(t) return t.monitor and ("focus monitor " .. t.monitor) or ("focus " .. t.window) end,
         workspace = { toggle_special = function(n) return "toggle " .. n end },
         window = { move = function(t) return "move " .. t.window.address .. " " .. tostring(t.workspace) .. (t.follow == false and " sans suivre" or "") end } },
}
''' + source[debut:fin] + r'''
local function etat(term_sur)
 monitors = { { name = "A", active_special_workspace = term_sur == "A" and { name = "special:term" } or nil },
              { name = "B", active_special_workspace = term_sur == "B" and { name = "special:term" } or nil } }
 actions = {}
end
-- Une autre fenêtre sur l'écran du terminal : rangé
etat("A"); actif = monitors[1]
handlers["window.active"]({ address = "0x1", workspace = { name = "1" } })
assert(#actions == 1 and actions[1] == "toggle term", "fenêtre du même écran : " .. table.concat(actions, ", "))
-- Le terminal lui-même qui s'active : rien
etat("A"); handlers["window.active"]({ address = "0x2", workspace = { name = "special:term" } })
assert(#actions == 0, "le terminal lui-même")
-- Terminal rangé : rien
etat(nil); handlers["window.active"]({ address = "0x1", workspace = { name = "1" } })
assert(#actions == 0, "déjà rangé")
-- Une fenêtre d'un autre écran : l'écran du terminal un instant, rangé, puis retour à la fenêtre cliquée
etat("A"); actif = monitors[2]
handlers["window.active"]({ address = "0x9", workspace = { name = "2" } })
assert(table.concat(actions, ", ") == "focus monitor A, toggle term, focus address:0x9", table.concat(actions, ", "))
-- Un autre bureau sur l'écran du terminal : rangé ; sur un autre écran : rien ; un bureau caché : rien
etat("A"); actif = monitors[1]
handlers["workspace.active"]({ name = "3", monitor = { name = "A" } })
assert(#actions == 1 and actions[1] == "toggle term", "autre bureau")
etat("A"); handlers["workspace.active"]({ name = "3", monitor = { name = "B" } })
assert(#actions == 0, "bureau d'un autre écran")
etat("A"); handlers["workspace.active"]({ name = "special:term", monitor = { name = "A" } })
assert(#actions == 0, "le bureau caché lui-même")
-- Une appli lancée depuis le terminal : sur le bureau du dessous, avec la main ; le terminal lui-même reste
etat("A"); actif = monitors[1]
local ecranA = { name = "A", active_workspace = { id = 4 } }
handlers["window.open"]({ address = "0x5", class = "firefox", workspace = { name = "special:term" }, monitor = ecranA })
assert(table.concat(actions, ", ") == "move 0x5 4 sans suivre, focus address:0x5", table.concat(actions, ", "))
etat("A"); handlers["window.open"]({ address = "0x6", class = "dropterm", workspace = { name = "special:term" }, monitor = ecranA })
assert(#actions == 0, "le terminal déroulant reste dans son bureau caché")
etat("A"); handlers["window.open"]({ address = "0x7", class = "firefox", workspace = { name = "2" }, monitor = ecranA })
assert(#actions == 0, "une fenêtre ouverte ailleurs ne bouge pas")
print("TERMINAL_OK")
'''
        r = subprocess.run(["lua", "-"], input=harness, text=True, capture_output=True, timeout=5)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("TERMINAL_OK", r.stdout)

    def test_ouverture_fluide(self):
        # Bureaux cachés : ce qu'il y a derrière se voit tel quel, sans flou à refaire à chaque image ni flou du fond d'écran
        # (xray) à la place des vraies fenêtres. La zone invisible de l'île ne s'anime pas (Hyprland referait tout le flou) et
        # n'arrive qu'une fois le terminal descendu.
        harness = r'''
local fenetres, calques = {}, {}
hl = {
    window_rule = function(r) fenetres[r.name or ""] = r end,
    layer_rule = function(r) calques[r.name or ""] = r end,
    workspace_rule = function() end,
    on = function() end,
    exec_cmd = function() end,
}
nc = { reglage = function(_, defaut) return defaut end }
dofile(arg[1])
local f = assert(fenetres["bureaux-caches"], "règle des bureaux cachés absente")
assert(f.match.workspace == "s[true]" and f.no_blur == true and not f.xray, "vraie transparence, sans flou")
local c = assert(calques["nc-range-terminal-sans-anim"], "règle de la zone invisible absente")
assert(c.match.namespace == "^nc-range-terminal$" and c.no_anim == true, "sans animation")
'''
        r = subprocess.run(["lua", "-", str(REPO / "home/.config/hypr/nc/regles.lua")],
                           input=harness, text=True, capture_output=True, timeout=5)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        qml = (REPO / "home/.config/quickshell/nc-ile/RangeTerminal.qml").read_text()
        self.assertIn('onSortiChanged: { ecran = ""; if (sorti !== "") pose.restart(); else pose.stop() }', qml)

    def test_zone_de_l_ile_seulement_quand_il_est_sorti(self):
        qml = (REPO / "home/.config/quickshell/nc-ile/RangeTerminal.qml").read_text()
        self.assertIn('model: r.ecran === "" ? []', qml)
        self.assertIn("WlrLayer.Bottom", qml, "sous les fenêtres : un clic sur une fenêtre lui revient")
        self.assertIn("RangeTerminal {}", (REPO / "home/.config/quickshell/nc-ile/shell.qml").read_text())


if __name__ == "__main__":
    unittest.main()
