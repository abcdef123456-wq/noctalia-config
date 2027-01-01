"""Terminal déroulant (special:term) rangé dès qu'on va ailleurs : une autre fenêtre activée, sur cet écran ou un autre
(l'écran du terminal repris un instant, puis la fenêtre choisie), un autre bureau ; jamais quand c'est lui qui s'active.
Ce qu'on y lance s'ouvre sur le bureau du dessous. La zone de l'île qui range au clic sur le bureau vide n'existe que
tant qu'il est sorti."""
from pathlib import Path
import shutil
import subprocess
import tempfile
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

    def test_terminaux_caches_moins_transparents(self):
        # Dans les deux bureaux cachés, moitié moins transparents que les autres : à l'ouverture, à l'arrivée d'une fenêtre et
        # après un changement de thème (configuration relue) ; au retour, l'opacité de kitty. Rien pour une autre appli, une
        # fenêtre réduite ou un terminal plein.
        self.assertIn("\ndynamic_background_opacity yes\n", (REPO / "home/.config/kitty/kitty.conf").read_text())
        source = (REPO / "home/.config/hypr/nc/automatismes.lua").read_text()
        debut = source.index("-- Terminaux des bureaux cachés")
        fin = source.index("-- Terminal déroulant (Super + touche sous Échap", debut)
        harness = r'''
local h, cmds, opacite = {}, {}, 90
local cache, bureau = { name = "special:magic" }, { name = "1" }
local magic = { class = "kitty", pid = 11, workspace = cache }
hl = { on = function(e, f) h[e] = f end, exec_cmd = function(c) cmds[#cmds + 1] = c end,
       get_windows = function() return { magic, { class = "kitty", pid = 12, workspace = bureau } } end }
nc = { reglage = function(c, d) assert(c == "TERMINAL_OPACITE"); return opacite end }
''' + source[debut:fin] + r'''
local function dernier(pid, valeur, quoi)
  assert(#cmds == 1, quoi .. " : " .. #cmds .. " commande(s)")
  assert(cmds[1]:find("kitty-" .. pid .. '"', 1, true) and cmds[1]:find("set-background-opacity --all " .. valeur .. " ", 1, true), quoi .. " : " .. cmds[1])
  cmds = {}
end
h["config.reloaded"](); assert(cmds[1]:sub(1, 6) == "sleep ", "kitty relit d'abord sa configuration"); dernier(11, "0.950", "configuration relue")
h["window.open"]({ class = "dropterm", pid = 13, workspace = { name = "special:term" } }); dernier(13, "0.950", "terminal déroulant ouvert")
h["window.open"]({ class = "kitty", pid = 14, workspace = bureau }); h["window.open"]({ class = "firefox", pid = 15, workspace = cache })
h["window.move_to_workspace"]({ class = "kitty", pid = 12 }, { name = "special:reduites" })
assert(#cmds == 0, "ni un bureau ordinaire, ni une autre appli, ni une fenêtre réduite")
h["window.move_to_workspace"]({ class = "kitty", pid = 12 }, cache); dernier(12, "0.950", "envoyé dans un bureau caché")
h["window.move_to_workspace"]({ class = "kitty", pid = 12 }, bureau); dernier(12, "--toggle 0.950", "ramené")
h["window.move_to_workspace"]({ class = "kitty", pid = 12 }, { name = "2" }); assert(#cmds == 0, "ramené une seule fois")
opacite = 100; h["window.open"]({ class = "kitty", pid = 16, workspace = cache }); assert(#cmds == 0, "thème à terminal plein : rien")
'''
        r = subprocess.run(["lua", "-"], input=harness, text=True, capture_output=True, timeout=5)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)

    def test_kitty_neuf_pas_encore_a_l_ecoute(self):
        # kitty montre sa fenêtre une centaine de ms avant de répondre aux demandes : la première échoue, il faut la refaire
        source = (REPO / "home/.config/hypr/nc/automatismes.lua").read_text()
        debut = source.index("-- Terminaux des bureaux cachés")
        fin = source.index("-- Terminal déroulant (Super + touche sous Échap", debut)
        harness = r'''
local ouvre
hl = { on = function(e, f) if e == "window.open" then ouvre = f end end, exec_cmd = print }
nc = { reglage = function() return 90 end }
''' + source[debut:fin] + r'''
ouvre({ class = "dropterm", pid = 13, workspace = { name = "special:term" } })
'''
        commande = subprocess.run(["lua", "-"], input=harness, text=True, capture_output=True, timeout=5).stdout
        with tempfile.TemporaryDirectory() as d:
            faux, journal = Path(d, "kitty"), Path(d, "journal")
            faux.write_text('#!/bin/sh\necho "$*" >> "$JOURNAL"\n[ "$(wc -l < "$JOURNAL")" -ge 3 ]\n')
            faux.chmod(0o755)
            env = {"PATH": d + ":/usr/bin:/bin", "JOURNAL": str(journal), "XDG_RUNTIME_DIR": "/run/essai"}
            subprocess.run(["sh", "-c", commande], env=env, timeout=10, capture_output=True)
            self.assertEqual(journal.read_text().splitlines(),
                             ["@ --to unix:/run/essai/kitty-13 set-background-opacity --all 0.950"] * 3)

    def test_terminal_plein_sans_flou(self):
        # kitty peut devenir transparent à tout moment : sans cette règle, Hyprland calcule un flou que personne ne voit
        harness = r'''
local opacite, regles
hl = { window_rule = function(r) regles[r.name or ""] = r end, layer_rule = function() end, workspace_rule = function() end,
       on = function() end, exec_cmd = function() end }
nc = { reglage = function(c, d) return c == "TERMINAL_OPACITE" and opacite or d end }
opacite, regles = 100, {}; dofile(arg[1]); assert(regles["terminal-plein"].no_blur == true)
opacite, regles = 90, {}; dofile(arg[1]); assert(regles["terminal-plein"] == nil, "terminal transparent : le flou reste")
'''
        r = subprocess.run(["lua", "-", str(REPO / "home/.config/hypr/nc/regles.lua")],
                           input=harness, text=True, capture_output=True, timeout=5)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)

    def test_kitty_relu_avant_hyprland(self):
        # Dans l'autre sens, kitty effacerait l'opacité des bureaux cachés
        for script in ("nc-reglages", "nc-theme-sync"):
            source = (REPO / "home/.local/bin" / script).read_text()
            relu = source.index('"pkill", "-USR1", "-x", "kitty"' if script == "nc-reglages" else "signal.SIGUSR1")
            self.assertIn('["hyprctl", "reload", "config-only"]', source[relu:], script)

    def test_zone_de_l_ile_seulement_quand_il_est_sorti(self):
        qml = (REPO / "home/.config/quickshell/nc-ile/RangeTerminal.qml").read_text()
        self.assertIn('model: r.ecran === "" ? []', qml)
        self.assertIn("WlrLayer.Bottom", qml, "sous les fenêtres : un clic sur une fenêtre lui revient")
        self.assertIn("RangeTerminal {}", (REPO / "home/.config/quickshell/nc-ile/shell.qml").read_text())


if __name__ == "__main__":
    unittest.main()
