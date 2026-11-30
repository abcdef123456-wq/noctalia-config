"""Fermer un cockpit ne doit pas arrêter le shell qui porte aussi l'île."""
from pathlib import Path
import shutil
import io
import shlex
import subprocess
import unittest
from unittest.mock import patch

REPO=Path(__file__).resolve().parents[1]


@unittest.skipUnless(shutil.which('lua'),'Lua requis')
class FermetureQuickshell(unittest.TestCase):
    def test_shortcut_closes_shell_window_without_scheduling_process_kill(self):
        source=(REPO/'home/.config/hypr/nc/raccourcis.lua').read_text()
        marker='touche(SUPER .. " + SHIFT + code:24", function()'
        start=source.index(marker)+len(marker)
        end=source.index('\nend, trad("Fenêtres|Fermer',start)
        harness=r'''
local active, windows, commands, closes, comm, stat_vide = nil, {}, {}, 0, nil, false
hl = {
 get_active_window=function() return active end,
 get_windows=function() return windows end,
 exec_cmd=function(command) commands[#commands+1]=command end,
 dispatch=function(_) closes=closes+1 end,
 dsp={window={close=function() return {} end}},
}
io.open=function(path, mode)
 if not comm then return nil end
 if path:match("/stat$") then
  -- stat_vide : le processus est parti entre l'ouverture et la lecture (procfs répond ESRCH, read rend nil)
  return {read=function() if stat_vide then return nil end return "123 (Discord (test)) " .. string.rep("0 ", 19) .. "456 0" end,close=function() end}
 end
 return {read=function() return comm end,close=function() end}
end
local function fermer()
'''+source[start:end]+r'''
end
local function essayer(classe, programme, nombre)
 active={class=classe,title='JARVIS',pid=123,address='0x123'}
 windows={active}
 if nombre==2 then windows[2]={pid=123,address='0x124'} end
 commands={};closes=0;comm=programme
 fermer()
end
essayer('org.quickshell',nil,1)
assert(closes==1,'La fenêtre JARVIS doit être fermée')
assert(#commands==0,'Le raccourci tue aussi l’île cinq secondes après JARVIS')
essayer('custom.shell','quickshell',1)
assert(closes==1 and #commands==0,'Un identifiant personnalisé ne doit pas faire tuer Quickshell')
essayer('custom.shell','qs',1)
assert(closes==1 and #commands==0,'Le nom court qs doit aussi être reconnu')
essayer('noctalia','noctalia',1)
assert(closes==1 and #commands==0,'Fermer une fenêtre de Noctalia ne doit pas arrêter la barre')
essayer('discord','Discord',1)
assert(closes==1 and #commands==1,'Conserver la fermeture des applications ordinaires')
print("COMMANDE_DEBUT\n" .. commands[1] .. "\nCOMMANDE_FIN")
essayer('discord','Discord',2)
assert(closes==1 and #commands==0,'Ne pas arrêter une application avec une autre fenêtre')
stat_vide=true
essayer('discord','Discord',1)
assert(closes==1 and #commands==0,'/proc illisible : la fenêtre se ferme, sans arrêt différé')
stat_vide=false
essayer('kitty','kitty',1)
assert(closes==0 and #commands==1,'La confirmation kitty doit être conservée')
assert(commands[1]:find('nc-fermer 123 0x123',1,true),'Confirmation kitty perdue')
active=nil;commands={};closes=0;fermer()
assert(closes==0 and #commands==0,'Aucune action sans fenêtre active')
print('QUICKSHELL_CLOSE_OK')
'''
        result=subprocess.run(['lua','-'],input=harness,text=True,capture_output=True,timeout=5)
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)
        self.assertIn('QUICKSHELL_CLOSE_OK',result.stdout)
        commande = result.stdout.split("COMMANDE_DEBUT\n")[1].split("\nCOMMANDE_FIN")[0]
        programme, option, script = shlex.split(commande)
        self.assertEqual((programme, option), ("python3", "-c"))
        for debut, attendus in (("456", [15, 9]), ("789", []), (None, [])):
            with self.subTest(debut=debut):
                # comm tronqué au milieu d'un caractère (« É » coupé) : pas de l'UTF-8, l'arrêt différé doit tenir
                contenu = b"123 (abcdefghijklmn\xc3) " + b"0 " * 19 + str(debut).encode()
                with patch("os.pidfd_open", return_value=42) as ouvrir, \
                     patch("builtins.open", side_effect=FileNotFoundError if debut is None else None,
                           return_value=io.BytesIO(contenu)), \
                     patch("time.sleep"), patch("signal.pidfd_send_signal") as envoyer:
                    exec(script, {})
                ouvrir.assert_called_once_with(123)
                self.assertEqual([c.args for c in envoyer.call_args_list],
                                 [(42, signal) for signal in attendus])
