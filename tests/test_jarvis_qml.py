"""Cockpit QML réel hors écran ; aucun serveur/bot/session utilisateur utilisé."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

from tests.test_ile_demarrage import sans_couche

REPO=Path(__file__).resolve().parents[1]
QML=REPO/'home/.config/quickshell/nc-ile'


@unittest.skipUnless(shutil.which('qs'),'Quickshell requis')
class CockpitJarvis(unittest.TestCase):
    def executer(self,scenario,absent=False,evenements=False,avant=None):
        with tempfile.TemporaryDirectory(prefix='nc-jarvis-qml-') as d:
            root=Path(d);shutil.copytree(QML,root/'qml');(root/'runtime').mkdir(mode=0o700)
            # Hors Wayland : remplacer le PanelWindow de JarvisChat par un FloatingWindow dimensionné
            jc=(root/'qml/JarvisChat.qml').read_text()
            jc=sans_couche(jc).replace('FloatingWindow {\n','FloatingWindow {\n    implicitWidth: 1600; implicitHeight: 1000\n',1)
            (root/'qml/JarvisChat.qml').write_text(jc)
            (root/'qml/Etat.qml').write_text('''pragma Singleton
import QtQuick
QtObject {
    readonly property bool ecranVu: true
    property var pilules: ({})
    property string lanceurFondu: ""
    property var lanceurProprio: null
    property var emprisesExternes: ({})
    function definirEmpriseExterne(nom, rect) {
        if (!nom) return
        var t = Object.assign({}, emprisesExternes)
        if (!rect || rect.width <= 0 || rect.height <= 0) delete t[nom]
        else t[nom] = { x: rect.x, y: rect.y, width: rect.width, height: rect.height }
        emprisesExternes = t
    }
    function effacerEmpriseExterne(nom) {
        if (!nom || emprisesExternes[nom] === undefined) return
        var t = Object.assign({}, emprisesExternes)
        delete t[nom]
        emprisesExternes = t
    }
    function empriseExterne(nom) { return emprisesExternes[nom] || Qt.rect(0, 0, 0, 0) }
}
''')
            (root/'qml/Reglages.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {readonly property bool sobre: false; readonly property bool iaCoupee: false; function t(fr,en){return en} function val(k,d){return d}}')
            (root/'qml/Partage.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {property bool silence: false; property bool indicateur: false; property int sessions: 0}')
            (root/'qml/Agents.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {property var ias: ({claude:{couleur:"#d97757"},assistant:{couleur:"#10b981"}})}')
            singletons={'Cadence','Etat','Reglages','Agents','Partage','Mouvement','Couleurs','PetalePanneaux','AssistantEtat','JarvisEtat'}
            noms=['Cadence','CadenceFenetre','Ressort','Etat','Reglages','Agents','Partage','Mouvement','Couleurs','PetalePanneaux','AssistantEtat','JarvisEtat','LanceurFondu','Jarvis','JarvisChat','JarvisBouton','JarvisChamp','JarvisResultat','Assistant','AssistantReglages','AssistantCommande','AssistantOrbe','AssistantPieces','Texte','Ico','BoutonReglages','Etincelle','Pas','LogoAssistant','Defilement','Ligne','Rond']
            (root/'qml/qmldir').write_text('\n'.join(('singleton ' if n in singletons else '')+n+' 1.0 '+n+'.qml' for n in noms))
            if not absent:
                b=root/'.local/bin';b.mkdir(parents=True)
                script='''#!/usr/bin/env python3
import json,os,sys,time
from pathlib import Path
r=json.loads(sys.stdin.readline())
with Path(os.environ['HOME'],'calls').open('a') as f:f.write(json.dumps(dict(argv=sys.argv[1:],data=r))+'\\n')
time.sleep(.04)
if Path(sys.argv[0]).name=='nc-assistant':print(json.dumps(dict(ok=True,text='Réponse native',**(dict(choices=['Oui','Non','Plus tard']) if r.get('question')=='choix' else {}))),flush=True);sys.exit()
op=r['op']
if op=='overview':
 data=dict(online=True,deploy_mode='server',gateway=dict(telegram_configured=True,discord_configured=True),management=dict(protocol=1,modules=[dict(id='shopping',name='Courses',enabled=True,description='Tes courses')],fields=[dict(key='DISCORD_TOKEN',label='Discord',secret=True,configured=True,value='',group='bots'),dict(key='ENABLE_TOOL_SHOPPING',label='Activer',kind='bool',value='1',group='shopping')]),catalogue=dict(shopping=[dict(id='add',label='Ajouter',fields=[dict(key='text',label='Articles')])]))
elif op=='models':data=dict(models=['model-a'])
elif op=='memory':data=dict(facts=[dict(id='one',text='Une mémoire')],profile=dict(city='Paris'))
elif op=='conversations':data=dict(conversations=[dict(id='conv-one',title='Conversation')])
elif op=='reminders':data=dict(reminders=[dict(id=1,message='Test',platform='telegram')])
elif op=='services':data=dict(services=[])
elif op=='conversation.resume':data=dict(success=True,message='Conversation reprise',history=[dict(prompt='Première question',response='Première réponse'),dict(prompt='Deuxième question',response='Deuxième réponse')])
else:data=dict(success=True,message='Action terminée')
print(json.dumps(dict(ok=True,data=data)),flush=True)
'''
                for n in ('nc-assistant','nc-jarvis'):
                    p=b/n;p.write_text(script);p.chmod(0o755)
            shell=(('import QtTest\n' if evenements else '')+'''import QtQuick
import Quickshell
ShellRoot {
 id:racine
 property int etape:0
 property bool dansEtape:false
 property var dashboard:null
 // TEST_INPUT
 function trouver(item,nom){if(item.objectName===nom)return item;for(var i=0;i<item.children.length;i++){var r=trouver(item.children[i],nom);if(r)return r}return null}
 function verifier(ok,message){if(!ok){console.error(message);Qt.exit(2);throw new Error(message)}}
 function creer(){var c=Qt.createComponent("Jarvis.qml");verifier(c.status===Component.Ready,c.errorString());dashboard=c.createObject(racine);verifier(dashboard!==null,"création du cockpit");dashboard.afficher(Quickshell.screens[0].name);}
 Timer {interval:100;running:true;repeat:true;onTriggered:{
 if(racine.dansEtape)return
 racine.dansEtape=true
 try {
'''+scenario+'''
 }finally{racine.dansEtape=false}
 }}
 Timer {interval:9000;running:true;onTriggered:Qt.exit(9)}
}''')
            (root/'qml/shell.qml').write_text(shell.replace('// TEST_INPUT','TestCase {id:clavier;name:"DashboardInput";when:false}' if evenements else ''))
            if avant:avant(root)
            env=dict(os.environ,HOME=d,QT_QPA_PLATFORM='offscreen',QT_QUICK_BACKEND='software',XDG_RUNTIME_DIR=str(root/'runtime'),XDG_CACHE_HOME=str(root/'cache'))
            env.pop('WAYLAND_DISPLAY',None)
            r=subprocess.run(['qs','--no-color','-p',str(root/'qml/shell.qml')],env=env,text=True,capture_output=True,timeout=12)
            output=r.stdout+r.stderr
            self.assertEqual(r.returncode,0,output)
            for error in ('ReferenceError','TypeError','Cannot assign','Binding loop','is not a type'):
                self.assertNotIn(error,output)
            p=root/'calls'
            return [json.loads(line) for line in p.read_text().splitlines()] if p.exists() else []

    def test_reponse_de_l_ia_versee_dans_le_chat_puis_suite(self):
        """Une réponse de l'IA du bureau (nc-ia, zone de l'écran) arrive dans la conversation, la fenêtre de chat s'ouvre
        dessus avec le nom de l'IA, et la suite lui est envoyée (ia_du_bureau) ; une réponse de JARVIS rend la main."""
        def avant(root):
            c=root/'runtime/nc-ia/chat';c.mkdir(parents=True)
            (c/'1-2.json').write_text(json.dumps(dict(question='📷 Zone de l\'écran : que montre-t-elle ?',reponse='Un message d\'erreur.',ia='Claude Code',agent='claude')))
        calls=self.executer('''
if(etape===0){AssistantEtat.recevoirReponse(Quickshell.env("XDG_RUNTIME_DIR")+"/nc-ia/chat/1-2.json");etape++}
else if(etape===1){if(AssistantEtat.idEchange===0)return
 verifier(AssistantEtat.messages.length===2&&AssistantEtat.messages[0].texte.indexOf("Zone")>=0&&AssistantEtat.messages[1].texte.indexOf("— Claude Code")>=0,"échange : "+JSON.stringify(AssistantEtat.messages))
 verifier(AssistantEtat.suiteParIA&&AssistantEtat.nomChat==="Claude Code","IA de la suite : "+AssistantEtat.nomChat)
 var c=Qt.createComponent("JarvisChat.qml");verifier(c.status===Component.Ready,c.errorString());dashboard=c.createObject(racine);dashboard.montrerEchange(Quickshell.screens[0].name)
 verifier(dashboard.visible&&dashboard.page.depuis===AssistantEtat.idEchange-1,"fenêtre sur l'échange : "+dashboard.page.depuis)
 AssistantEtat.brouillon="et ensuite ?";AssistantEtat.envoyer();etape++}
else if(etape===2&&!AssistantEtat.enCours){verifier(!AssistantEtat.suiteParIA&&AssistantEtat.nomChat==="JARVIS","réponse de JARVIS : la suite repart vers lui");Qt.quit()}
''',avant=avant)
        demandes=[c for c in calls if c['argv']==['requete-ile']]
        self.assertEqual(len(demandes),1)
        self.assertIs(demandes[0]['data']['ia_du_bureau'],True)
        self.assertEqual(demandes[0]['data']['historique'][-1]['texte'].split('\n')[0],"Un message d'erreur.")

    def test_all_pages_load_and_share_the_island_chat_without_duplicate_request(self):
        calls=self.executer('''
if(etape===0){creer();etape++;return}
if(JarvisEtat.enCours||AssistantEtat.enCours)return
if(etape===1){verifier(JarvisEtat.administration,"adaptateur absent");dashboard.ouvrir("chat");AssistantEtat.brouillon="message partagé";AssistantEtat.envoyer();etape++}
else if(etape===2){verifier(AssistantEtat.messages.length===2,"chat perdu");dashboard.visible=false;verifier(AssistantEtat.messages[1].texte==="Réponse native","réponse");dashboard.visible=true;dashboard.ouvrir("modules");dashboard.moduleId="shopping";dashboard.configurerGroupe("shopping");etape++}
else if(etape===3){dashboard.formulaire("action","Ajouter",[{key:"text",label:"Articles"}]);dashboard.selection=Object.assign({},dashboard.selection,{action:"add"});dashboard.valeurs={text:"café"};dashboard.soumettre();verifier(!JarvisEtat.enCours,"action sans confirmation");verifier(dashboard.attente.params.params.text==="café","paramètres perdus");dashboard.attente=null;dashboard.ouvrir("session");etape++}
else if(etape===4){dashboard.ouvrir("memoire");etape++}
else if(etape===5){dashboard.ouvrir("conversations");etape++}
else if(etape===6){dashboard.ouvrir("rappels");etape++}
else if(etape===7){dashboard.ouvrir("configuration");dashboard.configurerGroupe("bots");etape++}
else if(etape===8){verifier(dashboard.selection.champs[0].secret,"champ secret non masqué");dashboard.valeurs={DISCORD_TOKEN:"private-ui-token"};dashboard.soumettre();verifier(dashboard.resumeConfirmation().indexOf("private-ui-token")<0,"secret dans la confirmation");dashboard.attente=null;dashboard.ouvrir("services");etape++}
else if(etape===9){dashboard.ouvrir("deploiement");etape++}
else if(etape===10){dashboard.ouvrir("accueil");etape++}
else{dashboard.destroy();Qt.quit()}
''')
        questions=[c for c in calls if 'question' in c['data']]
        self.assertEqual(len(questions),1)
        self.assertEqual(questions[0]['argv'],['requete-ile'])
        self.assertFalse(any(c['data'].get('confirmed') for c in calls))

    def test_dashboard_missing_helper_finishes_without_blocking_chat(self):
        self.executer('''
if(etape===0){creer();etape++;return}
if(!JarvisEtat.enCours){verifier(JarvisEtat.erreur!=="","erreur absente");dashboard.ouvrir("chat");dashboard.destroy();Qt.quit()}
''',absent=True)

    def test_close_reopen_and_screen_selection_keep_shell_and_chat_alive(self):
        calls=self.executer('''
if(etape===0){creer();AssistantEtat.brouillon="ne pas perdre";etape++;return}
if(JarvisEtat.enCours)return
if(etape===1||etape===3||etape===5){dashboard.close();verifier(!dashboard.visible,"fermeture incomplète");etape++;return}
if(etape===2||etape===4||etape===6){dashboard.afficher(Quickshell.screens[0].name);verifier(dashboard.visible&&!dashboard.fullscreen,"réouverture impossible");verifier(AssistantEtat.brouillon==="ne pas perdre","chat perdu");etape++;return}
if(etape===7){JarvisEtat.executer("session",{},false);etape++;return}
if(etape===8){dashboard.close();Qt.quit()}
''')
        self.assertTrue(any(c['data'].get('op')=='session' for c in calls),"Quickshell a quitté avant la réouverture")

    def test_escape_closes_completions_before_closing_dashboard(self):
        self.executer('''
if(etape===0){creer();dashboard.ouvrir("chat");etape++;return}
if(JarvisEtat.enCours)return
if(etape===1){
 var entree=trouver(dashboard.contentItem,"nc-assistant-input");verifier(entree!==null,"saisie absente")
 entree.forceActiveFocus();clavier.keyClick("/");clavier.keyClick("e");etape++
}else if(etape===2){
 verifier(trouver(dashboard.contentItem,"nc-jarvis-completions").visible,"complétion absente dans le vrai cockpit")
 clavier.keyClick(Qt.Key_Escape);etape++
}else if(etape===3){
 verifier(dashboard.visible,"Échap a fermé le dashboard au lieu des suggestions")
 verifier(!trouver(dashboard.contentItem,"nc-jarvis-completions").visible,"suggestions encore ouvertes")
 clavier.keyClick(Qt.Key_Escape);etape++
}else if(etape===4){verifier(!dashboard.visible,"second Échap n'a pas fermé le cockpit");Qt.quit()}
''',evenements=True)

    # Issue #7 : les choix de JARVIS en pastilles, dans la fenêtre de chat puis dans le cockpit (même conversation)
    def test_choix_en_pastilles_dans_la_fenetre_de_chat_et_le_cockpit(self):
        calls=self.executer('''
var tous=function tous(item,acc){if(item.objectName==="nc-jarvis-choix-pastille"&&item.visible)acc.push(item);for(var i=0;i<item.children.length;i++)tous(item.children[i],acc);return acc}
if(etape===0){
 var c=Qt.createComponent("JarvisChat.qml");verifier(c.status===Component.Ready,c.errorString());dashboard=c.createObject(racine)
 dashboard.afficher(Quickshell.screens[0].name);AssistantEtat.brouillon="choix";AssistantEtat.envoyer();etape++;return}
if(AssistantEtat.enCours||JarvisEtat.enCours)return
if(etape===1){
 var p=tous(dashboard.contentItem,[])
 if(p.length===3&&p[0].parent&&p[0].parent.height<p[0].height)return
 verifier(p.length===3&&p.map(x=>x.texte).join("|")==="Oui|Non|Plus tard","pastilles de la fenêtre : "+p.map(x=>x.texte).join("|"))
 clavier.mouseMove(p[0],20,16);clavier.mouseClick(p[0],20,16,Qt.LeftButton);verifier(AssistantEtat.enCours,"le clic n'envoie pas");etape++
}else if(etape===2){
 verifier(tous(dashboard.contentItem,[]).length===0,"pastilles sous une réponse sans choix")
 dashboard.destroy();creer();dashboard.ouvrir("chat");AssistantEtat.envoyer("choix");etape++
}else if(etape===3){
 var p=tous(dashboard.contentItem,[]);verifier(p.length===3,"pastilles du cockpit : "+p.length)
 p[2].forceActiveFocus();clavier.keyClick(Qt.Key_Return);verifier(AssistantEtat.enCours,"Entrée n'envoie pas");etape++
}else if(etape===4){dashboard.close();Qt.quit()}
''',evenements=True)
        self.assertEqual([c['data']['question'] for c in calls if c['argv']==['requete-ile']],['choix','Oui','choix','Plus tard'])

    # Petite fenêtre de chat (Super + Maj + A) : vierge à l'ouverture, envoi par AssistantEtat, nouvelle conversation, Échap
    def test_compact_chat_window_is_blank_shares_the_session_and_closes_on_escape(self):
        calls=self.executer('''
if(etape===0){
 AssistantEtat.ajouter("vous","ancienne question");AssistantEtat.ajouter("assistant","ancienne réponse")
 var c=Qt.createComponent("JarvisChat.qml");verifier(c.status===Component.Ready,c.errorString());dashboard=c.createObject(racine);verifier(dashboard!==null,"création de la fenêtre")
 dashboard.afficher(Quickshell.screens[0].name);etape++;return}
if(AssistantEtat.enCours)return
if(etape===1){
 verifier(dashboard.visible&&dashboard.title==="JARVIS Chat","fenêtre absente ou mal nommée")
 verifier(dashboard.page.nombre===0,"conversation non vierge : "+dashboard.page.nombre)
 verifier(AssistantEtat.messages.length===2,"l'historique de l'île a été perdu")
 var entree=trouver(dashboard.contentItem,"nc-assistant-input");verifier(entree!==null&&entree.activeFocus,"saisie sans focus à l'ouverture")
 entree.forceActiveFocus();clavier.keyClick("s");clavier.keyClick("a");clavier.keyClick("l");clavier.keyClick("u");clavier.keyClick("t");clavier.keyClick(Qt.Key_Return);verifier(AssistantEtat.enCours,"Entrée n'envoie pas");etape++
}else if(etape===2){
 var conv=dashboard.page.conversation()
 verifier(conv.length===2&&conv[0].texte==="salut"&&conv[1].texte==="Réponse native","conversation de la fenêtre : "+JSON.stringify(conv))
 verifier(AssistantEtat.messages.length===4,"historique partagé : "+AssistantEtat.messages.length)
 trouver(dashboard.contentItem,"nc-jarvis-chat-new").clic();verifier(AssistantEtat.enCours,"nouvelle conversation sans reset");etape++
}else if(etape===3){
 verifier(dashboard.page.nombre===0,"fenêtre non vide après la nouvelle conversation")
 verifier(AssistantEtat.messages.length===1,"session non remise à zéro : "+AssistantEtat.messages.length)
 clavier.keyClick(Qt.Key_Escape);etape++
}else if(etape===4){verifier(!dashboard.visible,"Échap n'a pas fermé la fenêtre");dashboard.afficher(Quickshell.screens[0].name);verifier(dashboard.visible&&dashboard.page.nombre===0,"réouverture non vierge");Qt.quit()}
''',evenements=True)
        self.assertEqual([c['data']['question'] for c in calls if c['argv']==['requete-ile']],['salut','/reset'])


    # Issue #9 : reprendre une conversation affiche l'échange repris dans le chat (et ouvre le chat) au lieu de le vider
    def test_reprise_charge_l_historique_et_ouvre_le_chat_puis_reset_vide(self):
        uuid='1b4e28ba-2fa1-11d2-883f-0016d3cca427'
        calls=self.executer('''
var bouton=function bouton(item,texte){if(item.texte===texte&&item.visible&&item.clic)return item;for(var i=0;i<item.children.length;i++){var r=bouton(item.children[i],texte);if(r)return r}return null}
if(etape===0){creer();etape++;return}
if(JarvisEtat.enCours||AssistantEtat.enCours)return
if(etape===1){AssistantEtat.ajouter("vous","ancienne");AssistantEtat.ajouter("assistant","ancienne réponse");dashboard.ouvrir("conversations");etape++}
else if(etape===2){
 var b=bouton(dashboard.contentItem,"Resume");verifier(b!==null,"bouton Reprendre absent");b.clic()
 verifier(dashboard.selection.op==="conversation.resume","formulaire absent")
 dashboard.valeurs={id:" '''+uuid+''' "};dashboard.soumettre()
 verifier(dashboard.attente!==null&&dashboard.attente.params.id==="'''+uuid+'''","confirmation : "+JSON.stringify(dashboard.attente))
 var demande=dashboard.attente;dashboard.attente=null;JarvisEtat.executer(demande.op,demande.params,true);etape++}
else if(etape===3){
 var m=AssistantEtat.messages
 verifier(m.length===4,"messages repris : "+JSON.stringify(m))
 verifier(m.map(x=>x.role).join(",")==="vous,assistant,vous,assistant","rôles : "+m.map(x=>x.role).join(","))
 verifier(m[0].texte==="Première question"&&m[3].texte==="Deuxième réponse","textes : "+JSON.stringify(m))
 verifier(m.every(x=>Array.isArray(x.choix)&&x.choix.length===0&&x.choixFait===""&&x.num>0),"champs des messages : "+JSON.stringify(m))
 verifier(dashboard.page==="chat","onglet : "+dashboard.page)
 JarvisEtat.executer("session.reset",{},true);etape++}
else if(etape===4){verifier(AssistantEtat.messages.length===0,"session.reset ne vide plus : "+AssistantEtat.messages.length);dashboard.close();Qt.quit()}
''')
        reprises=[c['data'] for c in calls if c['data'].get('op')=='conversation.resume']
        self.assertEqual(reprises,[dict(op='conversation.resume',params=dict(id=uuid),confirmed=True)])

    def test_reprise_sans_identifiant_valide_n_envoie_rien(self):
        calls=self.executer('''
var tous=function tous(item,acc){if(item.objectName==="nc-jarvis-champ-erreur"&&item.visible)acc.push(item);for(var i=0;i<item.children.length;i++)tous(item.children[i],acc);return acc}
var bouton=function bouton(item,texte){if(item.texte===texte&&item.visible&&item.clic)return item;for(var i=0;i<item.children.length;i++){var r=bouton(item.children[i],texte);if(r)return r}return null}
if(etape===0){creer();etape++;return}
if(JarvisEtat.enCours)return
if(etape===1){dashboard.ouvrir("conversations");etape++}
else if(etape===2){
 bouton(dashboard.contentItem,"Resume").clic()
 verifier(tous(dashboard.contentItem,[]).length===0,"message avant toute saisie")
 bouton(dashboard.contentItem,"Continue").clic()
 verifier(dashboard.attente===null&&!JarvisEtat.enCours,"identifiant vide accepté");etape++}
else if(etape===3){
 var e=tous(dashboard.contentItem,[]);verifier(e.length===1&&e[0].text.indexOf("conversation ID")>=0,"message sous le champ vide : "+e.length)
 dashboard.valeurs={id:"1b4e28ba-2fa1-11d2"};dashboard.soumettre()
 verifier(dashboard.attente===null&&!JarvisEtat.enCours,"identifiant incomplet accepté");etape++}
else if(etape===4){verifier(tous(dashboard.contentItem,[]).length===1,"message sous le champ incomplet");dashboard.close();Qt.quit()}
''')
        self.assertFalse([c for c in calls if c['data'].get('op')=='conversation.resume'])
