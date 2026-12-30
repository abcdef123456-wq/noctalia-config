"""Vrais composants QML et Process, isolés de la session et du serveur personnels."""
import importlib.machinery
import importlib.util
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

REPO = Path(__file__).resolve().parents[1]
QML = REPO / "home/.config/quickshell/nc-ile"


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class PageAssistant(unittest.TestCase):
    def executer(self, scenario, absent=False, lectureReglages=False, evenements=False, delai=.2, configuration=None, compact=False, dictee=None, limite=5, etat=None, garder=None):
        with tempfile.TemporaryDirectory(prefix="nc-assistant-page-") as d:
            root = Path(d)
            (root / "run").mkdir(mode=0o700)
            (root / "assets").mkdir()
            if configuration is not None:
                (root / "catalogue.json").write_text(json.dumps(configuration))
            noms = ["Assistant.qml", "AssistantEtat.qml", "Defilement.qml", "Texte.qml", "Ico.qml",
                    "Etincelle.qml", "Pas.qml", "LogoAssistant.qml", "Couleurs.qml", "AssistantReglages.qml", "JarvisBouton.qml", "JarvisChamp.qml", "AssistantCommande.qml", "AssistantOrbe.qml", "AssistantPieces.qml", "JarvisResultat.qml", "JarvisEtat.qml", "Ressort.qml"]
            mocks_compact = []
            if compact:
                noms += ["Compact.qml", "PetalePanneaux.qml"]
                mocks_compact = ["Etat.qml", "Partage.qml", "Chaleur.qml", "Appel.qml",
                                 "Terminal.qml", "Resume.qml", "VpnEtat.qml", "Modes.qml",
                                 "CloudEtat.qml", "Notifs.qml"]
            for nom in noms + ["assets/assistant-animation.png", "assets/jarvis-animation.png"]:
                shutil.copy2(QML / nom, root / nom)
            (root / "Reglages.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject {property string effets:"tous"; readonly property bool sobre: effets==="aucun"; function t(fr,en){return en} function val(k,d){return k==="EFFETS"?effets:d}}')
            (root / "Agents.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject {property var ias: ({claude:{couleur:"#d97757",nom:"Claude"},assistant:{couleur:"#10b981"}}); property bool travaille:false; property bool attendTerminal:false; property var principale:null; property var attend:null; property string dernierFini:""; property string dernierFiniAgent:"claude"; function agent(s){return "claude"} function nom(s){return "Claude"}}')
            if compact:
                champs = {k:'""' for k in ('activiteType','heure','dateCourte','iconeLecteur','pochette','titre','artiste','appliCamera','appliMicro','casqueBatterie','casqueNom','telechargeFini')}
                champs.update({k:'false' for k in ('aMusique','enregistre','telecharge','pomodoro','pomoPause','muet','joue','branche','cameraActive','meteoPilule','jeu')})
                champs.update({k:'0' for k in ('minuteurFin','minuteurReste','volume','luminosite','pourcent','profil','debutVideo')})
                champs.update(meteo='({})',bandes='[0,0,0,0,0]',telechargements='[]',maintenant='new Date()')
                (root/'Partage.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {property bool indicateur: false; property bool silence: false}')
                (root/'VpnEtat.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {property bool indicateur: false; property string libelle: ""}')
                (root/'Notifs.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {property int nonLues: 0}')
                (root/'Chaleur.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {property bool alerte: false; function titre(){return "CPU"}}')
                (root/'Appel.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {property bool enCours: false; property bool muet: false; property real niveau: 0; property string icone: ""; property string appli: ""; property string dureeTexte: "0:00"; property string derniereAppli: ""; property int derniereDuree: 0}')
                (root/'CloudEtat.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject { property bool actif: false; property bool associe: false; property bool envoie: false; signal ouvrirPanneau(); function telechargementEnvoyable(d, n) { return false } }')
                (root/'Modes.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject { property bool pagePossible: false; property bool pastille: false; property bool reglage: false; property string actifIcone: ""; property string nomVisible: "" }')
                (root/'Resume.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject { property bool actif: false; property bool ouvert: false; property bool soir: false; property string salut: ""; property string court: ""; property var contenu: ({}) }')
                (root/'Terminal.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {property bool enCours: false; property string commandeAffichee: ""; property string finiAffichee: ""; property string dureeTexte: "0:00"; property var fini: null}')
                (root/'Etat.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {\n'+ '\n'.join('property var '+k+':'+v for k,v in champs.items())+'\nfunction duree(n){return "0:00"} function nomJoli(s){return s} function octets(n){return "0"}\n}')
            singletons = {"AssistantEtat.qml", "JarvisEtat.qml", "Couleurs.qml", "Reglages.qml",
                          "Agents.qml", "PetalePanneaux.qml", *mocks_compact}
            (root / "qmldir").write_text("\n".join(
                ("singleton " if nom in singletons else "") + nom[:-4] + " 1.0 " + nom
                for nom in noms + ["Reglages.qml", "Agents.qml"] + mocks_compact))
            if not absent:
                bin = root / ".local/bin"
                bin.mkdir(parents=True)
                helper = bin / "nc-assistant"
                helper.write_text('''#!/usr/bin/env python3
import json,os,sys,time
from pathlib import Path
r=json.loads(sys.stdin.readline())
with Path(os.environ["HOME"],"recus").open("a") as f:f.write(json.dumps(dict(argv=sys.argv[1:],payload=r))+"\\n")
time.sleep(.2)
if r["question"]=="refus serveur":print(json.dumps(dict(ok=False,error="Le serveur a signalé un échec.",echec_serveur=True)),flush=True);sys.exit(0)
if r["question"] in ("erreur","Option C"):
 print(json.dumps(dict(ok=False,error="Échec simulé")),flush=True);sys.exit(1)
if r["question"]=="invalide":print("not json",flush=True);sys.exit(0)
choix=dict(choices=["Option A","Option B","Option C"]) if r["question"]=="choix" else {}
print(json.dumps(dict(ok=True,text="<b>Réponse</b>\\n"+r["question"],**choix)),flush=True)
'''.replace('time.sleep(.2)',f'time.sleep({delai})'))
                helper.chmod(0o755)
                jarvis=bin/"nc-jarvis"
                jarvis.write_text('''#!/usr/bin/env python3
import json,os,sys
from pathlib import Path
r=json.loads(sys.stdin.readline())
with Path(os.environ['HOME'],'reglages-recus').open('a') as f:f.write(json.dumps(r)+'\\n')
session=dict(engine='codex',model='requested-model',effort='high')
catalogue=Path(os.environ['HOME'],'catalogue.json')
if catalogue.exists():
 data=json.loads(catalogue.read_text())
 if r['op']=='session.update':
  data['session'].update(r['params']);catalogue.write_text(json.dumps(data))
 suite=data.pop('apres_lecture',None)
 if suite:catalogue.write_text(json.dumps(suite))
 print(json.dumps(dict(ok=True,data=data)),flush=True);sys.exit()
print(json.dumps(dict(ok=True,data=dict(session=session,engines=[dict(id='codex',name='Codex',installed=True,models=[dict(id='requested-model',name='Requested',efforts=['high','xhigh'])])]))),flush=True)
''')
                jarvis.chmod(0o755)
                if dictee is not None:
                    (root / "dictee.json").write_text(json.dumps(dictee))
                    faux = bin / "nc-dictee"
                    faux.write_text('''#!/usr/bin/env python3
import json,os,sys,time
from pathlib import Path
with Path(os.environ['HOME'],'dictee-recus').open('a') as f:f.write(json.dumps(sys.argv[1:])+'\\n')
time.sleep(.05)
print(json.dumps(json.loads(Path(os.environ['HOME'],'dictee.json').read_text())[sys.argv[1]]),flush=True)
''')
                    faux.chmod(0o755)
            shell=(('import QtTest\n' if evenements else '')+'''import QtQuick
import QtQuick.Window
import Quickshell
ShellRoot {
 id: test
 property int etape:0
 property bool dansEtape:false
 property var page:null
 property var memo:({})
 // TEST_INPUT
 function verifier(ok,message){if(!ok){console.error(message);Qt.exit(2);throw new Error(message)}}
 function trouver(item,nom){if(item.objectName===nom)return item;for(var i=0;i<item.children.length;i++){var r=trouver(item.children[i],nom);if(r)return r}return null}
 function creer(){var c=Qt.createComponent("Assistant.qml");verifier(c.status===Component.Ready,c.errorString());page=c.createObject(w.contentItem,{width:400,height:488});verifier(page!==null,"page absente")}
 Window {id:w;visible:true;width:432;height:520;color:"#151f2b"}
 Timer {interval:80;running:true;repeat:true;onTriggered:{
 if(test.dansEtape)return
 test.dansEtape=true
 try {
''' + scenario + '''
 }finally{test.dansEtape=false}
 }}
 Timer {interval:LIMITE;running:true;onTriggered:Qt.exit(9)}
}'''.replace('LIMITE', str(limite * 1000)))
            (root/'shell.qml').write_text(shell.replace('// TEST_INPUT','TestCase {id:clavier;name:"ChatInput";when:false}\nfunction ecrire(texte){for(var i=0;i<texte.length;i++)clavier.keyClick(texte.charAt(i))}' if evenements else ''))
            env = dict(os.environ, HOME=d, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software",
                       XDG_RUNTIME_DIR=str(root / "run"), XDG_CACHE_HOME=str(root / "cache"), XDG_STATE_HOME=str(root / "state"),
                       XDG_CONFIG_HOME=str(root / "config"), XDG_DATA_HOME=str(root / "data"))
            if etat is not None:
                (root / "state/nc-ile").mkdir(parents=True)
                (root / "state/nc-ile/jarvis-modeles-recents.json").write_text(json.dumps(etat))
            env.pop("WAYLAND_DISPLAY", None)
            r = subprocess.run(["qs", "--no-color", "-p", str(root / "shell.qml")], env=env,
                               capture_output=True, text=True, timeout=limite + 3)
            self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
            self.assertNotIn("ReferenceError", r.stdout + r.stderr)
            self.assertNotIn("TypeError", r.stdout + r.stderr)
            self.assertNotIn("Binding loop", r.stdout + r.stderr)
            self.assertNotIn("Cannot assign", r.stdout + r.stderr)
            if garder is not None:
                f = root / "state/nc-ile/jarvis-modeles-recents.json"
                garder["recents"] = json.loads(f.read_text()) if f.exists() else None
            recus = root / ("reglages-recus" if lectureReglages else "dictee-recus" if dictee is not None else "recus")
            return [json.loads(l) for l in recus.read_text().splitlines()] if recus.exists() else []

    def test_request_survives_page_destruction_and_blocks_double_send(self):
        recus = self.executer('''
if(etape===0){creer();AssistantEtat.brouillon="question privée";AssistantEtat.envoyer();AssistantEtat.envoyer();verifier(AssistantEtat.enCours,"pas occupé");page.destroy();page=null;etape++}
else if(etape===1&&!AssistantEtat.enCours){verifier(AssistantEtat.messages.length===2,"messages perdus");verifier(AssistantEtat.erreur==="",AssistantEtat.erreur);creer();verifier(AssistantEtat.messages[1].texte==="<b>Réponse</b>\\nquestion privée","réponse altérée");AssistantEtat.brouillon="brouillon gardé";page.destroy();etape++}
else if(etape===2){creer();verifier(AssistantEtat.brouillon==="brouillon gardé","brouillon perdu");AssistantEtat.effacer();verifier(AssistantEtat.messages.length===0,"effacement");Qt.quit()}
''')
        self.assertEqual(len(recus), 1)
        self.assertEqual(recus[0]["argv"], ["requete-ile"])
        self.assertEqual(recus[0]["payload"]["question"], "question privée")

    def test_error_invalid_output_and_second_request(self):
        recus = self.executer('''
if(etape===0){creer();AssistantEtat.brouillon="erreur";AssistantEtat.envoyer();etape++}
else if(etape===1&&!AssistantEtat.enCours){verifier(AssistantEtat.erreur==="Échec simulé","erreur perdue");verifier(AssistantEtat.brouillon==="erreur","question perdue");AssistantEtat.brouillon="invalide";AssistantEtat.envoyer();etape++}
else if(etape===2&&!AssistantEtat.enCours){verifier(AssistantEtat.erreur!=="","JSON invalide accepté");AssistantEtat.brouillon="succès";AssistantEtat.envoyer();etape++}
else if(etape===3&&!AssistantEtat.enCours){verifier(AssistantEtat.erreur==="",AssistantEtat.erreur);verifier(AssistantEtat.messages.length===4,"nombre de messages");Qt.quit()}
''')
        self.assertEqual(len(recus), 3)
        self.assertEqual(len({r["payload"]["session_id"] for r in recus}), 1)

    def test_missing_client_does_not_leave_page_busy(self):
        self.executer('''
if(etape===0){creer();AssistantEtat.brouillon="test";AssistantEtat.envoyer();etape++}
else if(etape===1&&!AssistantEtat.enCours){verifier(AssistantEtat.erreur!=="","erreur absente");Qt.quit()}
''', absent=True)

    def test_history_is_bounded_and_draft_survives_clear(self):
        self.executer('''
if(etape===0){for(var i=0;i<100;i++)AssistantEtat.ajouter("assistant","x".repeat(16000));verifier(AssistantEtat.messages.length<=3,"historique trop grand");AssistantEtat.messages=[];for(var j=0;j<100;j++)AssistantEtat.ajouter("vous","x");verifier(AssistantEtat.messages.length===24,"trop de messages");creer();verifier(page.nombre===24&&trouver(page,"nc-jarvis-message")!==null,"messages non affichés");AssistantEtat.brouillon="gardé";AssistantEtat.effacer();verifier(AssistantEtat.brouillon==="gardé","brouillon effacé");verifier(page.nombre===0,"affichage non vidé");etape=99;Qt.quit()}
''')   # etape=99 : la minuterie peut refaire un tour avant la fin du processus ; rejouer le flot redessinerait 100 fois les messages

    def test_quick_settings_preserve_draft_and_visual_stops_when_hidden(self):
        recus=self.executer('''
if(etape===0){creer();AssistantEtat.brouillon="brouillon";AssistantEtat.ouvrirReglages();etape++}
else if(etape===1&&!AssistantEtat.reglagesEnCours){verifier(AssistantEtat.reglagesDisponibles,"réglages absents");verifier(AssistantEtat.modele==="requested-model","modèle perdu");verifier(AssistantEtat.efforts.join(",")==="high,xhigh","efforts inventés");AssistantEtat.effort="xhigh";AssistantEtat.appliquerReglages();etape++}
else if(etape===2&&!AssistantEtat.reglagesEnCours){verifier(AssistantEtat.brouillon==="brouillon","brouillon perdu");AssistantEtat.ouvrirReglages();page.animationsActives=false;etape++}
else if(etape===3){page.visible=false;verifier(!page.visible,"page visible");Qt.quit()}
''',lectureReglages=True)
        writes=[r for r in recus if r['op']=='session.update']
        self.assertEqual(len(writes),1)
        self.assertTrue(writes[0]['confirmed'])
        self.assertEqual(writes[0]['params'],dict(engine='codex',model='requested-model',effort='xhigh'))
        self.assertEqual(len(recus),3)

    def test_orb_layout_lifecycle_and_complete_error_in_history(self):
        self.executer('''
if(etape===0){creer();etape++}
else if(etape===1){
 var logo=trouver(page,"nc-jarvis-hero"),orbe=trouver(page,"nc-jarvis-visual"),statut=trouver(page,"nc-jarvis-status")
 verifier(logo&&logo.running,"emblème arrêté sur page visible")
 verifier(orbe.width>140,"orbe écrasé à 400×488")
 verifier(orbe.mapToItem(page,0,orbe.height).y<=statut.mapToItem(page,0,0).y,"orbe superposé au statut")
 page.historiqueOuvert=true;verifier(!logo.running,"animation cachée par l’historique")
 page.historiqueOuvert=false;page.animationsActives=false;verifier(!logo.running,"effets désactivés ignorés")
 page.animationsActives=true;Reglages.effets="aucun";verifier(!logo.running,"préférence sans effets ignorée")
 Reglages.effets="tous";page.visible=false;verifier(!logo.running,"animation de page masquée")
 page.visible=true;page.width=434;page.height=588;AssistantEtat.erreur="Erreur très longue ".repeat(40);page.historiqueOuvert=true;etape++
} else if(etape===2){
 var longs=[];function chercher(i){if(i.text===AssistantEtat.erreur&&i.readOnly===true)longs.push(i);for(var j=0;j<i.children.length;j++)chercher(i.children[j])}chercher(page)
 verifier(longs.length===1&&longs[0].height>46,"erreur complète inaccessible dans l’historique")
 verifier(!trouver(page,"nc-jarvis-hero").running,"animation cachée encore active")
 Qt.quit()
}
''')

    def test_closing_settings_discards_unapplied_selection_without_server_write(self):
        recus=self.executer('''
if(etape===0){creer();AssistantEtat.ouvrirReglages();etape++}
else if(etape===1&&!AssistantEtat.reglagesEnCours){
 verifier(!AssistantEtat.reglagesModifies,"session confirmée marquée en attente")
 AssistantEtat.effort="xhigh";verifier(AssistantEtat.reglagesModifies,"choix non appliqué affiché comme actif")
 AssistantEtat.ouvrirReglages();verifier(AssistantEtat.effort==="high"&&!AssistantEtat.reglagesModifies,"choix annulé encore actif")
 verifier(!AssistantEtat.reglagesOuverts,"réglages restés ouverts");Qt.quit()
}
''',lectureReglages=True)
        self.assertEqual([r['op'] for r in recus],['quick-settings'])

    def test_markdown_latex_and_island_only_visual(self):
        self.executer('''
if(etape===0){
 creer()
 var f=AssistantEtat.formater("Voici **gras**, `code $x^2$` et $\\\\frac{a+b}{2} + \\\\alpha_0^2 \\\\leq \\\\sqrt{x}$\\n$$\\\\int_0^\\\\infty e^{-x} dx = 1$$")
 verifier(f.indexOf("**gras**")>=0,"markdown gras perdu")
 verifier(f.indexOf("`code $x^2$`")>=0,"code en ligne altéré")
 verifier(f.indexOf("(a+b)/2 + α₀² ≤ √x")>=0,"latex en ligne non converti: "+f)
 verifier(f.indexOf("∫₀^(∞) e⁻ˣ dx = 1")>=0||f.indexOf("∫₀")>=0,"latex bloc non converti: "+f)
 var orbe=trouver(page,"nc-jarvis-visual")
 verifier(orbe&&orbe.visible,"orbe invisible dans la Dynamic Island")
 page.dansDashboard=true
 verifier(!orbe.visible,"orbe visible dans le dashboard plein écran")
 Qt.quit()
}
''')

    def test_links_are_clickable_and_text_stays_selectable(self):
        self.executer('''
if(etape===0){
 creer();memo.liens=[]
 page.ouvrirLien=function(lien){memo.liens.push(lien)}
 AssistantEtat.ajouter("assistant","[Documentation](https://example.test/doc)\\n\\n[PDF](file:///tmp/rapport.pdf)\\n\\nhttps://example.test/guide")
 etape++
}else if(etape===1){
 var message=trouver(page,"nc-jarvis-message")
 verifier(message.readOnly&&message.selectByMouse,"sélection du texte désactivée")
 var urls=["https://example.test/doc","file:///tmp/rapport.pdf","https://example.test/guide"]
 for(var k=0;k<urls.length;k++){
  var point=null
  for(var p=0;p<message.length&&!point;p++){
   var r=message.positionToRectangle(p),s=message.positionToRectangle(p+1)
   var x=s.y===r.y?(r.x+s.x)/2:r.x+2,y=r.y+r.height/2
   if(message.linkAt(x,y)===urls[k])point={x:x,y:y}
  }
  verifier(point!==null,"lien non reconnu : "+urls[k])
  message.forceActiveFocus();clavier.mouseMove(message,point.x,point.y)
  clavier.mouseClick(message,point.x,point.y,Qt.LeftButton)
 }
 verifier(memo.liens.join("|")===urls.join("|"),"clic non transmis : "+memo.liens.join("|"))
 message.forceActiveFocus();clavier.keyClick(Qt.Key_A,Qt.ControlModifier)
 verifier(message.selectedText.indexOf("Documentation")>=0,"texte non sélectionnable")
 var cible="https://example.test/fichier_a?prix=$x$"
 verifier(AssistantEtat.formater("[Doc]("+cible+") et \\\\alpha").indexOf(cible)>=0,"URL altérée par le rendu mathématique")
 Qt.quit()
}
''',evenements=True)

    def test_choix_de_jarvis_en_pastilles_clic_et_clavier(self):
        """Issue #7 : les choix d'une réponse (champ choices) deviennent des pastilles sous la dernière réponse ; un clic
        envoie le libellé par le chemin de l'envoi tapé (le brouillon reste), puis les pastilles se grisent ; une réponse
        sans choix n'en montre aucune ; Entrée sur une pastille focalisée l'envoie aussi. NC_CAPTURE : PNG du rendu."""
        recus = self.executer('''
var tous=function tous(item,acc){if(item.objectName==="nc-jarvis-choix-pastille"&&item.visible)acc.push(item);for(var i=0;i<item.children.length;i++)tous(item.children[i],acc);return acc}
var capture=function(nom){var c=Quickshell.env("NC_CAPTURE");if(!c){memo.capture=true;return}memo.capture=false
 page.grabToImage(function(r){r.saveToFile(c+"-"+nom+".png");memo.capture=true})}
if(etape===0){creer();AssistantEtat.brouillon="choix";AssistantEtat.envoyer();etape++}
else if(etape===1&&!AssistantEtat.enCours){
 var p=tous(page,[])
 verifier(p.length===3,"3 pastilles attendues : "+p.length)
 verifier(p.map(x=>x.texte).join("|")==="Option A|Option B|Option C","libellés : "+p.map(x=>x.texte).join("|"))
 verifier(p.every(x=>x.enabled&&!x.fait&&x.height===32&&x.radius===16),"pastilles actives, arrondies")
 var bulle=p[0].parent.parent.parent
 verifier(bulle.modelData.num===AssistantEtat.messages[AssistantEtat.messages.length-1].num,"sous le dernier message")
 capture("actives");etape++}
else if(etape===2&&memo.capture){
 var p=tous(page,[]);AssistantEtat.brouillon="brouillon gardé"
 clavier.mouseMove(p[1],20,16);clavier.mouseClick(p[1],20,16,Qt.LeftButton)
 verifier(AssistantEtat.enCours,"le clic n'envoie pas")
 verifier(tous(page,[]).length===0,"pastilles pendant la demande")
 verifier(AssistantEtat.messages[1].choixFait==="Option B","choix non marqué")
 verifier(AssistantEtat.messages[2].role==="vous"&&AssistantEtat.messages[2].texte==="Option B","message envoyé : "+JSON.stringify(AssistantEtat.messages[2]))
 verifier(AssistantEtat.brouillon==="brouillon gardé","brouillon écrasé par le choix")
 AssistantEtat.choisir(AssistantEtat.messages[1].num,"Option A");etape++}
else if(etape===3&&!AssistantEtat.enCours){
 verifier(AssistantEtat.messages.length===4,"second choix envoyé sur le même message : "+AssistantEtat.messages.length)
 verifier(tous(page,[]).length===0,"pastilles sous une réponse sans choix")
 verifier(!trouver(page,"nc-jarvis-choix").visible,"rangée de choix visible")
 AssistantEtat.brouillon="";AssistantEtat.envoyer("choix");etape++}
else if(etape===4&&!AssistantEtat.enCours){
 var p=tous(page,[]);verifier(p.length===3,"nouvelles pastilles : "+p.length)
 p[2].forceActiveFocus();verifier(p[2].activeFocus,"pastille non focalisable au clavier")
 clavier.keyClick(Qt.Key_Return);verifier(AssistantEtat.enCours,"Entrée n'envoie pas le choix");etape++}
else if(etape===5&&!AssistantEtat.enCours){
 // Échec de l'envoi : la réponse aux choix reste la dernière, ses pastilles restent grisées, le choix fait marqué
 verifier(AssistantEtat.erreur==="Échec simulé","erreur : "+AssistantEtat.erreur)
 var p=tous(page,[]);verifier(p.length===3&&p.every(x=>!x.enabled),"pastilles non grisées après le choix")
 verifier(p[2].fait&&!p[0].fait,"choix fait non marqué")
 capture("choisie");etape++}
else if(etape===6&&memo.capture){Qt.quit()}
''', evenements=True)
        self.assertEqual([r["payload"]["question"] for r in recus], ["choix", "Option B", "choix", "Option C"])

    def test_thinking_dots_follow_the_real_request_and_stop_when_hidden(self):
        recus=self.executer('''
if(etape===0){creer();AssistantEtat.brouillon="réflexion";AssistantEtat.envoyer();etape++}
else if(etape===1){
 var bulle=trouver(page,"nc-jarvis-thinking"),dot=trouver(page,"nc-jarvis-thinking-dot")
 verifier(bulle.visible&&page.animeAttente,"bulle absente pendant la demande")
 memo.opacity=dot.opacity;etape++
}else if(etape===2){
 var dot=trouver(page,"nc-jarvis-thinking-dot")
 verifier(Math.abs(dot.opacity-memo.opacity)>.02,"points non animés")
 page.visible=false;memo.opacity=dot.opacity;etape++
}else if(etape===3){
 verifier(!page.animeAttente,"animation encore active sur page cachée")
 verifier(Math.abs(trouver(page,"nc-jarvis-thinking-dot").opacity-memo.opacity)<.001,"animation cachée consomme encore")
 page.visible=true;Reglages.effets="aucun";verifier(!page.animeAttente,"effets désactivés ignorés")
 Reglages.effets="tous";page.animationsActives=false;verifier(!page.animeAttente,"cockpit masqué ignoré")
 etape++
}else if(etape===4&&!AssistantEtat.enCours){
 verifier(!trouver(page,"nc-jarvis-thinking").visible,"points restés après la réponse")
 verifier(AssistantEtat.messages.length===2,"faux message conservé dans l'historique")
 Qt.quit()
}
''',delai=.8)
        self.assertEqual(len(recus),1)

    def test_reopen_resize_and_recreate_restore_the_end_after_layout(self):
        self.executer('''
// La page se place à la fin juste après sa mise en page (Qt.callLater) : mesuré 6 à 46 ms après le tic, donc on attend cet état, 2 s au plus
function enBas(){var h=trouver(page,"nc-jarvis-history");verifier(h.contentHeight>h.height*2,"historique de test trop court");if(Math.abs(h.contentY-Math.max(0,h.contentHeight-h.height))<1){memo.depuis=0;return true}if(!memo.depuis)memo.depuis=Date.now();verifier(Date.now()-memo.depuis<2000,"retour en tête : "+h.contentY+" / "+h.contentHeight+" / "+h.height);return false}
if(etape===0){for(var i=0;i<18;i++)AssistantEtat.ajouter("assistant",("Message "+i+" ligne longue\\n").repeat(12));creer();etape++}
else if(etape===1){if(!enBas())return;page.defiler(1);verifier(!page.suivreFin,"lecture des anciens messages empêchée");etape++}
else if(etape===2){page.visible=false;etape++}
else if(etape===3){page.visible=true;etape++}
else if(etape===4){if(!enBas())return;page.width=330;page.height=410;etape++}
else if(etape===5){if(!enBas())return;AssistantEtat.reglagesOuverts=true;etape++}
else if(etape===6){AssistantEtat.reglagesOuverts=false;etape++}
else if(etape===7){if(!enBas())return;page.destroy();creer();page.dansDashboard=true;etape++}
else if(etape===8){if(!enBas())return;page.defiler(1);page.animationsActives=false;etape++}
else if(etape===9){page.animationsActives=true;etape++}
else if(etape===10){if(!enBas())return;Qt.quit()}
''')

    def test_live_command_completion_by_keyboard_in_both_chat_modes(self):
        for dashboard in (False,True):
            with self.subTest(dashboard=dashboard):
                recus=self.executer('''
if(etape===0){creer();page.dansDashboard=DASHBOARD;trouver(page,"nc-assistant-input").forceActiveFocus();etape++}
else if(etape===1){
 ecrire("/e");verifier(page.propositionsVisibles,"suggestions absentes")
 verifier(page.propositions.some(p=>p.texte==="/engine")&&page.propositions.some(p=>p.texte==="/effort"),"filtrage incorrect")
 clavier.keyClick(Qt.Key_Down)
 verifier(page.indiceSuggestion===1,"flèche ignorée : "+page.indiceSuggestion+" / "+page.propositions.map(p=>p.texte).join(","))
 memo.choisi=page.propositions[page.indiceSuggestion].texte
 clavier.keyClick(Qt.Key_Return)
 verifier(AssistantEtat.brouillon==="/effort ","flèche/Entrée n'a pas complété : "+AssistantEtat.brouillon+" attendu "+memo.choisi)
 verifier(!AssistantEtat.enCours,"complétion envoyée au serveur")
 clavier.keyClick(Qt.Key_A,Qt.ControlModifier);ecrire("/rapp");clavier.keyClick(Qt.Key_Tab)
 verifier(AssistantEtat.brouillon==="/rappel ","Tab n'a pas complété")
 clavier.keyClick(Qt.Key_A,Qt.ControlModifier);ecrire("/m");clavier.keyClick(Qt.Key_Escape)
 verifier(!page.propositionsVisibles,"Échap n'a pas fermé les propositions")
 ecrire("o");verifier(page.propositionsVisibles,"liste non actualisée après Échap")
 clavier.keyClick(Qt.Key_A,Qt.ControlModifier);ecrire("/h");clavier.keyClick(Qt.Key_Return)
 verifier(AssistantEtat.brouillon==="/help"&&!AssistantEtat.enCours,"préfixe envoyé au lieu d'être complété")
 clavier.keyClick(Qt.Key_Return);etape++
}else if(etape===2&&!AssistantEtat.enCours){
 verifier(AssistantEtat.messages.length===2,"commande non envoyée une seule fois")
 verifier(!page.propositionsVisibles,"liste restée après envoi")
 Qt.quit()
}
'''.replace('DASHBOARD','true' if dashboard else 'false'),evenements=True)
                self.assertEqual(len(recus),1)
                self.assertEqual(recus[0]['payload']['question'],'/help')

    def test_completion_preserves_arguments_and_supports_aliases_without_requests(self):
        recus=self.executer('''
if(etape===0){
 creer();var entree=trouver(page,"nc-assistant-input")
 AssistantEtat.brouillon="/rapp 15m sortir le pain";entree.cursorPosition=5
 verifier(page.propositions.length===2&&page.propositions[0].texte==="/rappel","préfixe avec arguments non reconnu (/rappel puis /rappels)")
 page.completer(0);verifier(AssistantEtat.brouillon==="/rappel 15m sortir le pain","arguments écrasés")
 verifier(entree.cursorPosition===7,"curseur déplacé au mauvais endroit")
 AssistantEtat.brouillon="/sh";entree.cursorPosition=3;page.completer(0)
 verifier(AssistantEtat.brouillon==="/shopping ","alias anglais non complété")
 verifier(!AssistantEtat.proposerCommandes("question /help",14).length,"complétion dans du texte normal")
 verifier(!AssistantEtat.proposerCommandes("/rappel 15m",11).length,"complétion dans un argument")
 verifier(!AssistantEtat.proposerCommandes("/inconnu",8).length,"commande inventée")
 Qt.quit()
}
''')
        self.assertFalse(recus)

    def test_mouse_completion_inserts_without_sending(self):
        recus=self.executer('''
if(etape===0){creer();trouver(page,"nc-assistant-input").forceActiveFocus();ecrire("/br");etape++}
else if(etape===1){
 var popup=trouver(page,"nc-jarvis-completions"),list=popup.children[0]
 verifier(popup.visible&&list.count===1,"proposition /briefing absente")
 var option=list.itemAtIndex(0);verifier(option!==null,"ligne non créée")
 clavier.mouseMove(option,30,20);clavier.mouseClick(option,30,20,Qt.LeftButton)
 verifier(AssistantEtat.brouillon==="/briefing","clic non complété")
 verifier(!AssistantEtat.enCours&&!popup.visible,"clic a envoyé au lieu de compléter")
 Qt.quit()
}
''',evenements=True)
        self.assertFalse(recus)


    def test_model_families_and_reasoning_send_real_ids_only_after_apply(self):
        models = [dict(id='gemini-flash-'+e, name='Gemini Flash ('+e+')') for e in ('low','medium','high')]
        models += [dict(id='gemini-argon-'+e, name='Gemini Argon ('+e+')') for e in ('low','medium','high')]
        models += [dict(id='gemini-hydrogen-'+e, name='Gemini Hydrogen ('+e+')') for e in ('low','medium','high')]
        models += [dict(id='gemini-4-neon-'+e, name='Gemini Neon ('+e+')') for e in ('low','medium','high')]
        models += [dict(id='claude-opus-4-6-thinking',name='Claude Opus 4.6 (Thinking)'),dict(id='claude-sonnet',name='Claude Sonnet',efforts='high')]
        config=dict(session=dict(engine='agy',model='gemini-flash-low',effort='low'),engines=[dict(id='agy',name='Antigravity',installed=True,models=models,efforts=['low','medium','high'])])
        recus=self.executer('''
if(etape===0){creer();AssistantEtat.lireReglages();etape++}
else if(etape===1&&!AssistantEtat.reglagesEnCours){
 verifier(AssistantEtat.famillesModeles.map(f=>f.libelle).join(",")==="Flash,Argon,Hydrogen,Neon,Opus,Sonnet","familles : "+AssistantEtat.famillesModeles.map(f=>f.libelle))
 for(var nom of AssistantEtat.famillesModeles)verifier(trouver(page,"nc-jarvis-model-"+nom.libelle.toLowerCase()).enabled,"famille absente : "+nom.libelle)
 verifier(!trouver(page,"nc-jarvis-model-autres").visible,"Autres… alors que tout tient à 400")
 var bouton=trouver(page,"nc-jarvis-model-argon");clavier.mouseClick(bouton,bouton.width/2,bouton.height/2)
 verifier(AssistantEtat.modele==="gemini-argon-low","mauvais identifiant Argon")
 var effort=trouver(page,"nc-jarvis-effort-high");clavier.mouseClick(effort,effort.width/2,effort.height/2)
 verifier(AssistantEtat.modele==="gemini-argon-high"&&AssistantEtat.effort==="high","modèle/effort contradictoires")
 verifier(AssistantEtat.sessionReglages.model==="gemini-flash-low"&&AssistantEtat.reglagesModifies,"sélection prétendue confirmée")
 var h=trouver(page,"nc-jarvis-model-hydrogen"),th=null;for(var c of h.children)if(c.paintedWidth!==undefined)th=c
 verifier(th!==null&&th.paintedWidth<=h.width,"Hydrogen coupé à 400 : "+th.paintedWidth+" > "+h.width)
 verifier(!trouver(page,"nc-jarvis-effort-xhigh").visible,"xhigh visible sans variante")
 etape++
}else if(etape===2){
 var appliquer=trouver(page,"nc-jarvis-apply-model");verifier(appliquer.visible,"application absente")
 clavier.mouseClick(appliquer,appliquer.width/2,appliquer.height/2);verifier(AssistantEtat.reglagesEnCours,"clic Appliquer perdu");etape++
}else if(etape===3&&!AssistantEtat.reglagesEnCours){
 verifier(!AssistantEtat.reglagesModifies&&AssistantEtat.sessionReglages.model==="gemini-argon-high","confirmation serveur perdue")
 AssistantEtat.choisirFamille("Opus");verifier(AssistantEtat.modele==="claude-opus-4-6-thinking","mauvais Opus")
 // Opus : réflexion intégrée, aucun effort (agy refuse --effort) ; l'effort hérité (high) n'est pas gardé
 for(var n of ["low","medium","high"]){verifier(AssistantEtat.modelePourEffort(n)===null,"Opus accepte l'effort "+n);verifier(!trouver(page,"nc-jarvis-effort-"+n).enabled,"bouton "+n+" actif sous Opus")}
 verifier(AssistantEtat.effort==="","effort hérité gardé sous Opus : "+AssistantEtat.effort)
 AssistantEtat.choisirEffort("high");verifier(AssistantEtat.modele==="claude-opus-4-6-thinking"&&AssistantEtat.effort==="","effort imposé à Opus")
 // Sonnet : les trois niveaux du moteur (son champ efforts n'est pas un tableau : ignoré)
 AssistantEtat.choisirFamille("Sonnet");verifier(AssistantEtat.modele==="claude-sonnet","mauvais Sonnet")
 for(var n2 of ["low","medium","high"]){verifier(AssistantEtat.modelePourEffort(n2)==="claude-sonnet","Sonnet refuse "+n2);verifier(trouver(page,"nc-jarvis-effort-"+n2).enabled,"bouton "+n2+" grisé sous Sonnet")}
 AssistantEtat.choisirEffort("medium");verifier(AssistantEtat.effort==="medium","Sonnet : effort non appliqué")
 // Flash : les identifiants -low, -medium, -high
 AssistantEtat.choisirFamille("Flash");verifier(AssistantEtat.modele==="gemini-flash-medium","effort oublié au changement de famille : "+AssistantEtat.modele)
 for(var n3 of ["low","medium","high"]){AssistantEtat.choisirEffort(n3);verifier(AssistantEtat.modele==="gemini-flash-"+n3&&AssistantEtat.effort===n3,"Flash "+n3)}
 page.width=330;page.height=410;etape++
}else if(etape===4){
 var low=trouver(page,"nc-jarvis-effort-low"),high=trouver(page,"nc-jarvis-effort-high")
 verifier(low.mapToItem(page,0,0).x>=0&&high.mapToItem(page,high.width,0).x<=page.width,"réflexion hors du padding")
 var h2=trouver(page,"nc-jarvis-model-hydrogen"),th2=null;for(var c2 of h2.children)if(c2.paintedWidth!==undefined)th2=c2
 verifier(th2!==null&&th2.paintedWidth<=h2.width,"Hydrogen coupé à 330 : "+th2.paintedWidth+" > "+h2.width)
 Qt.quit()
}
''',lectureReglages=True,evenements=True,configuration=config)
        updates=[r for r in recus if r['op']=='session.update']
        self.assertEqual(len(updates),1)
        self.assertEqual(updates[0]['params'],dict(engine='agy',model='gemini-argon-high',effort='high'))
        self.assertTrue(updates[0]['confirmed'])

    def test_unadvertised_family_and_encoded_effort_are_disabled(self):
        config=dict(session=dict(engine='agy',model='gemini-flash-low',effort='low'),engines=[dict(id='agy',name='Antigravity',installed=True,models=[dict(id='gemini-flash-low',name='Flash')],efforts=['low','medium','high'])])
        self.executer('''
if(etape===0){creer();AssistantEtat.lireReglages();etape++}
else if(etape===1&&!AssistantEtat.reglagesEnCours){
 verifier(trouver(page,"nc-jarvis-model-argon")===null,"Argon inventé")
 verifier(trouver(page,"nc-jarvis-model-hydrogen")===null,"Hydrogen inventé")
 verifier(trouver(page,"nc-jarvis-model-flash").enabled,"Flash absent")
 verifier(!trouver(page,"nc-jarvis-effort-xhigh").visible,"xhigh visible sans variante -xhigh")
 verifier(!trouver(page,"nc-jarvis-effort-medium").enabled,"variante non annoncée activée")
 AssistantEtat.choisirFamille("Argon");AssistantEtat.choisirEffort("medium")
 verifier(AssistantEtat.modele==="gemini-flash-low"&&AssistantEtat.effort==="low","identifiant inventé")
 AssistantEtat.moteur="codex";verifier(AssistantEtat.modelePourFamille("Flash")===null,"catalogue d’un autre moteur")
 Qt.quit()
}
''',configuration=config)

    def test_famille_neon_niveaux_xhigh_orchestrateur_et_six_libelles(self):
        orch=dict(id='gemini-pro-orchestrator-neon',name='Orchestrator (Neon)')
        neon=[dict(id='gemini-4-neon-'+e,name='Gemini Neon ('+e+')') for e in ('low','medium','high','xhigh')]
        flash=[dict(id='gemini-flash-'+e,name='Flash ('+e+')') for e in ('low','medium','high')]
        def conf(models):
            return dict(session=dict(engine='agy',model='gemini-flash-low',effort='low'),engines=[dict(id='agy',name='Antigravity',installed=True,models=models,efforts=['low','medium','high','xhigh'])])
        self.executer('''
if(etape===0){creer();AssistantEtat.lireReglages();etape++}
else if(etape===1&&!AssistantEtat.reglagesEnCours){
 var b=trouver(page,"nc-jarvis-model-gemini neon");verifier(b!==null&&b.enabled,"Neon absent alors que le catalogue l'annonce")
 verifier(AssistantEtat.famillesModeles.map(f=>f.libelle).join(",")==="Flash,Gemini Neon,Orchestrator","familles : "+AssistantEtat.famillesModeles.map(f=>f.libelle))
 verifier(AssistantEtat.familleModele({id:"gemini-pro-orchestrator-neon",name:"Orchestrator (Neon)"})==="Orchestrator","l'orchestrateur compte comme Neon")
 verifier(trouver(page,"nc-jarvis-model-orchestrator").visible,"l'orchestrateur a son bouton")
 b.clic();verifier(AssistantEtat.modele==="gemini-4-neon-low"&&b.primaire,"Neon : "+AssistantEtat.modele)
 for(var n of ["low","medium","high","xhigh"]){AssistantEtat.choisirEffort(n);verifier(AssistantEtat.modele==="gemini-4-neon-"+n&&AssistantEtat.effort===n,"Neon "+n+" : "+AssistantEtat.modele)}
 verifier(trouver(page,"nc-jarvis-effort-xhigh").visible,"xhigh caché sous Neon")
 verifier(AssistantEtat.sessionReglages.model==="gemini-flash-low"&&AssistantEtat.reglagesModifies,"Neon/xhigh envoyé avant Appliquer")
 AssistantEtat.choisirFamille("Flash");verifier(!trouver(page,"nc-jarvis-effort-xhigh").visible,"xhigh visible sous Flash")
 page.width=330;etape++
}else if(etape===2){
 var tot=0
 for(var nom of AssistantEtat.famillesModeles){var h=trouver(page,"nc-jarvis-model-"+nom.libelle.toLowerCase()),t=null;for(var c of h.children)if(c.paintedWidth!==undefined)t=c
  verifier(t!==null&&t.paintedWidth<=h.width-8,nom.libelle+" coupé à 330 : "+t.paintedWidth+" > "+h.width);tot+=h.width}
 verifier(tot<=330-20,"boutons plus larges que la page : "+tot)
 Qt.quit()
}
''',configuration=conf(flash+neon+[orch]),evenements=True)
        for models in (flash,flash+[orch]):
            self.executer('''
if(etape===0){creer();AssistantEtat.lireReglages();etape++}
else if(etape===1&&!AssistantEtat.reglagesEnCours){
 verifier(trouver(page,"nc-jarvis-model-neon")===null&&trouver(page,"nc-jarvis-model-gemini neon")===null,"bouton Neon sans modèle Neon")
 verifier(trouver(page,"nc-jarvis-model-flash").enabled,"Flash grisé")
 Qt.quit()
}
''',configuration=conf(models))

    def test_bouton_xhigh_seulement_si_le_catalogue_a_la_variante(self):
        models=[dict(id='claude-opus-5-5-'+e,name='Opus ('+e+')') for e in ('low','medium','high','xhigh')]+[dict(id='gemini-flash-'+e,name='Flash ('+e+')') for e in ('low','medium','high')]
        config=dict(session=dict(engine='agy',model='claude-opus-5-5-high',effort='high'),engines=[
            dict(id='agy',name='Antigravity',installed=True,models=models,efforts=['low','medium','high','xhigh']),
            dict(id='claude',name='Claude',installed=True,models=[dict(id='opus',name='Opus')],efforts=['low','medium','high']),
            dict(id='codex',name='Codex',installed=True,models=models,efforts=['low','medium','high','xhigh'])])
        self.executer('''
if(etape===0){creer();AssistantEtat.lireReglages();etape++}
else if(etape===1&&!AssistantEtat.reglagesEnCours){
 var x=trouver(page,"nc-jarvis-effort-xhigh");verifier(x.visible&&x.enabled,"xhigh absent alors que le catalogue l'annonce")
 x.clic()
 verifier(AssistantEtat.modele==="claude-opus-5-5-xhigh"&&AssistantEtat.effort==="xhigh","xhigh : "+AssistantEtat.modele+"/"+AssistantEtat.effort)
 verifier(trouver(page,"nc-jarvis-effort-xhigh").visible,"xhigh caché une fois xhigh choisi")
 AssistantEtat.choisirEffort("low");verifier(AssistantEtat.modele==="claude-opus-5-5-low","retour depuis xhigh : "+AssistantEtat.modele)
 AssistantEtat.choisirEffort("xhigh");AssistantEtat.choisirFamille("Flash");verifier(!trouver(page,"nc-jarvis-effort-xhigh").visible,"xhigh visible sous Flash, sans variante")
 AssistantEtat.moteur="claude";verifier(!trouver(page,"nc-jarvis-effort-xhigh").visible,"xhigh visible sous Claude")
 // Codex garde ses trois boutons, même si son catalogue avait des variantes -xhigh
 AssistantEtat.moteur="codex";AssistantEtat.modele="claude-opus-5-5-high";verifier(!trouver(page,"nc-jarvis-effort-xhigh").visible,"xhigh visible sous Codex")
 Qt.quit()
}
''',configuration=config)

    def test_catalogue_du_compte_argon_actif_et_efforts_de_claude_5_5(self):
        """Issue #37 : les vrais identifiants d'agy. Argon s'active, les Claude 5.5 ont leurs efforts (pas « à réflexion fixe »),
        et les modèles passent dans « Choisir un modèle… » (la coupe à 12 cachait le dernier)."""
        familles=('gemini-4-argon','gemini-3.8-flash','claude-opus-5-5','claude-sonnet-5-5','gemini-hydrogen','gemini-4-neon')
        models=[dict(id=f+'-'+e,name=f+' ('+e+')') for f in familles for e in ('low','medium','high')]+[dict(id='gpt-oss-120b-medium',name='GPT-OSS 120B (Medium)')]
        self.assertEqual(len(models),19)
        config=dict(session=dict(engine='agy',model='gemini-3.8-flash-low',effort='low'),engines=[dict(id='agy',name='Antigravity',installed=True,models=models,efforts=['low','medium','high'])])
        self.executer('''
if(etape===0){creer();AssistantEtat.lireReglages();etape++}
else if(etape===1&&!AssistantEtat.reglagesEnCours){
 verifier(AssistantEtat.famillesModeles.map(f=>f.libelle).join(",")==="argon,flash,opus,sonnet,hydrogen,neon,GPT-OSS","familles : "+AssistantEtat.famillesModeles.map(f=>f.libelle))
 verifier(trouver(page,"nc-jarvis-model-flash").visible&&trouver(page,"nc-jarvis-model-flash").primaire,"le modèle courant toujours visible")
 AssistantEtat.choisirFamille("argon")
 verifier(AssistantEtat.modele==="gemini-4-argon-low"&&AssistantEtat.effort==="low","Argon : "+AssistantEtat.modele)
 AssistantEtat.choisirFamille("opus")
 verifier(!AssistantEtat.reflexionFixe(AssistantEtat.modele),"Claude 5.5 pris pour un modèle à réflexion fixe")
 verifier(AssistantEtat.efforts.length===3,"efforts : "+AssistantEtat.efforts.length)
 AssistantEtat.choisirEffort("high")
 verifier(AssistantEtat.modele==="claude-opus-5-5-high"&&AssistantEtat.effort==="high","variante : "+AssistantEtat.modele)
 Qt.quit()
}
''',configuration=config)
        src=(QML/'AssistantReglages.qml').read_text()
        self.assertIn('model:AssistantEtat.modeles.slice(0,50)',src)
        self.assertNotIn('slice(0,12)',src)
        self.assertIn('objectName:"nc-jarvis-modele-hors-catalogue"',src)
        self.assertIn('visible:AssistantEtat.modeleHorsCatalogue',src)

    def _config_modele_sorti(self,compte):
        models=[dict(id='gemini-4-argon-'+e,name='Argon '+e) for e in ('low','medium','high')]
        return dict(session=dict(engine='agy',model='claude-sonnet-4-6',effort='high'),engines=[dict(id='agy',name='Antigravity',installed=True,models=models,catalogue_compte=compte,efforts=['low','medium','high'])])

    def test_modele_sorti_du_catalogue_signale_jamais_change(self):
        self.executer('''
if(etape===0){creer();AssistantEtat.lireReglages();etape++}
else if(etape===1&&!AssistantEtat.reglagesEnCours){
 verifier(AssistantEtat.modele==="claude-sonnet-4-6","jamais changé en silence : "+AssistantEtat.modele)
 verifier(AssistantEtat.modeleHorsCatalogue,"modèle sorti non signalé")
 AssistantEtat.modele="g"
 verifier(!AssistantEtat.modeleHorsCatalogue,"signalé pendant la saisie")
 AssistantEtat.modele="gemini-4-argon-low"
 verifier(!AssistantEtat.modeleHorsCatalogue,"signalé sur un modèle du catalogue")
 Qt.quit()
}
''',configuration=self._config_modele_sorti(True))

    def test_modele_sorti_rappele_seulement_sur_un_echec_du_serveur(self):
        self.executer("""
if(etape===0){creer();AssistantEtat.lireReglages();etape++}
else if(etape===1&&!AssistantEtat.reglagesEnCours){verifier(AssistantEtat.modeleHorsCatalogue,"modèle sorti non vu");AssistantEtat.brouillon="refus serveur";AssistantEtat.envoyer();etape++}
else if(etape===2&&!AssistantEtat.enCours){
 verifier(AssistantEtat.erreur.indexOf("Le serveur a signalé un échec. ")===0&&AssistantEtat.erreur.length>40,"échec du serveur sans le rappel : "+AssistantEtat.erreur)
 AssistantEtat.brouillon="erreur";AssistantEtat.envoyer();etape++
}else if(etape===3&&!AssistantEtat.enCours){
 verifier(AssistantEtat.erreur==="Échec simulé","autre erreur avec le rappel : "+AssistantEtat.erreur)
 Qt.quit()
}
""",configuration=self._config_modele_sorti(True))

    # ── M1 : les modèles réellement disponibles (catalogue du moteur courant), plus aucune liste écrite à la main ──

    AGY_REEL = [dict(id='gemini-4-argon-'+e, name='Gemini 4 Argon ('+e.capitalize()+')') for e in ('low','medium','high')] \
        + [dict(id='gemini-3.8-flash-'+e, name='Gemini 3.8 Flash ('+e.capitalize()+')') for e in ('low','medium','high')] \
        + [dict(id='claude-opus-5-5-'+e, name='Claude Opus 5.5 ('+e.capitalize()+')') for e in ('low','medium','high')] \
        + [dict(id='claude-sonnet-5-5-'+e, name='Claude Sonnet 5.5 ('+e.capitalize()+')') for e in ('low','medium','high')] \
        + [dict(id='gemini-hydrogen-'+e, name='Gemini Hydrogen ('+e.capitalize()+')') for e in ('low','medium','high')] \
        + [dict(id='gemini-4-neon-'+e, name='Gemini Neon ('+e.capitalize()+')') for e in ('low','medium','high','xhigh')] \
        + [dict(id='gemini-pro-orchestrator-neon', name='Orchestrator (Neon)')]

    def _conf(self, models, engine='agy', model='gemini-3.8-flash-low', effort='low', **plus):
        return dict(session=dict(engine=engine, model=model, effort=effort),
                    engines=[dict(id=engine, name=engine, installed=True, models=models, efforts=['low','medium','high','xhigh'], **plus)])

    def test_catalogue_reel_d_agy_un_bouton_par_famille(self):
        self.executer('''
if(etape===0){creer();AssistantEtat.lireReglages();etape++}
else if(etape===1&&!AssistantEtat.reglagesEnCours){
 var lib=AssistantEtat.famillesModeles.map(f=>f.libelle).join(",")
 verifier(lib==="Argon,Flash,Opus,Sonnet,Hydrogen,Neon,Orchestrator","libellés : "+lib)
 page.width=330;etape++
}else if(etape===2){
 var vus=[]
 for(var f of AssistantEtat.famillesModeles){var b=trouver(page,"nc-jarvis-model-"+f.libelle.toLowerCase());if(b&&b.visible)vus.push(f.libelle)}
 verifier(vus.indexOf("Flash")>=0,"le modèle courant n'est pas visible : "+vus)
 verifier(vus.length<7&&trouver(page,"nc-jarvis-model-autres").visible,"tout tiendrait à 330 ? "+vus)
 var tot=0;for(var c of trouver(page,"nc-jarvis-model-autres").parent.children)if(c.visible&&c.texte!==undefined)tot+=c.width+6
 verifier(tot-6<=310+1,"plus large que la page : "+tot)
 AssistantEtat.choisirFamille("gemini-4-neon");verifier(AssistantEtat.modele==="gemini-4-neon-low","Neon par sa clé : "+AssistantEtat.modele)
 Qt.quit()
}
''',configuration=self._conf(self.AGY_REEL))

    def test_rendu_sur_la_sortie_reelle_d_agy(self):
        from tests.test_jarvis_catalogue_agy import LISTE
        models = [dict(id=l.split('\t')[0], name=l.split('\t')[1]) for l in LISTE.splitlines()]
        self.executer('''
if(etape===0){creer();AssistantEtat.lireReglages();etape++}
else if(etape===1&&!AssistantEtat.reglagesEnCours){
 var lib=AssistantEtat.famillesModeles.map(f=>f.libelle).join(",")
 verifier(lib==="Argon,Flash,Opus,Sonnet,GPT-OSS","libellés : "+lib)
 Qt.quit()
}
''',configuration=self._conf(models, model='gemini-3.8-flash-low'))

    def test_modele_inconnu_de_l_ancienne_liste_a_son_bouton(self):
        models = [dict(id='gemini-flash-low', name='Gemini Flash (Low)'), dict(id='gemini-5-krypton-high', name='Gemini 5 Krypton (High)')]
        self.executer('''
if(etape===0){creer();AssistantEtat.lireReglages();etape++}
else if(etape===1&&!AssistantEtat.reglagesEnCours){
 var b=trouver(page,"nc-jarvis-model-krypton");verifier(b!==null&&b.visible&&b.enabled,"Krypton sans bouton")
 verifier(trouver(page,"nc-jarvis-model-argon")===null&&trouver(page,"nc-jarvis-model-opus")===null,"bouton inventé")
 verifier(!trouver(page,"nc-jarvis-model-autres").visible,"Autres… sans rien de caché")
 b.clic();verifier(AssistantEtat.modele==="gemini-5-krypton-high"&&AssistantEtat.effort==="high","Krypton : "+AssistantEtat.modele)
 Qt.quit()
}
''',configuration=self._conf(models, model='gemini-flash-low'))

    def test_codex_ses_modeles(self):
        models = [dict(id='gpt-5.5', name='GPT-5.5', efforts=['low','medium','high']), dict(id='gpt-5.5-codex', name='GPT-5.5 Codex', efforts=['low','high'])]
        self.executer('''
if(etape===0){creer();AssistantEtat.lireReglages();etape++}
else if(etape===1&&!AssistantEtat.reglagesEnCours){
 var lib=AssistantEtat.famillesModeles.map(f=>f.libelle).join(",")
 verifier(lib==="GPT-5.5,Codex","codex : "+lib)
 verifier(trouver(page,"nc-jarvis-model-gpt-5.5").primaire,"courant non marqué")
 trouver(page,"nc-jarvis-model-codex").clic();verifier(AssistantEtat.modele==="gpt-5.5-codex","Codex : "+AssistantEtat.modele)
 Qt.quit()
}
''',configuration=self._conf(models, engine='codex', model='gpt-5.5', effort='high'))

    def test_opencode_identifiants_du_catalogue(self):
        models = [dict(id=i, name=i) for i in ('opencode/big-pickle', 'opencode/deepseek-v4.1-flash-free', 'anthropic/claude-sonnet-5-5', 'anthropic/claude-opus-5-5')]
        self.executer('''
if(etape===0){creer();AssistantEtat.lireReglages();etape++}
else if(etape===1&&!AssistantEtat.reglagesEnCours){
 var lib=AssistantEtat.famillesModeles.map(f=>f.libelle).join(",")
 verifier(lib==="big pickle,deepseek v4.1 flash free,sonnet,opus","opencode : "+lib)
 trouver(page,"nc-jarvis-model-opus").clic();verifier(AssistantEtat.modele==="anthropic/claude-opus-5-5","opus : "+AssistantEtat.modele)
 Qt.quit()
}
''',configuration=self._conf(models, engine='opencode', model='opencode/big-pickle', effort='', catalogue_compte=True))

    def test_catalogue_vide_modele_courant_et_autres(self):
        self.executer('''
if(etape===0){creer();AssistantEtat.lireReglages();etape++}
else if(etape===1&&!AssistantEtat.reglagesEnCours){
 verifier(AssistantEtat.famillesModeles.length===0,"familles inventées")
 var c=trouver(page,"nc-jarvis-model-opus");verifier(c!==null&&c.visible&&c.primaire&&!c.enabled,"le modèle courant seul")
 var x=trouver(page,"nc-jarvis-model-autres");verifier(x.visible&&x.enabled,"Autres… absent")
 x.clic();verifier(AssistantEtat.reglagesOuverts,"Autres… n'ouvre pas les réglages")
 Qt.quit()
}
''',configuration=self._conf([], engine='claude', model='opus', effort='high'))

    def test_dix_familles_courant_visible_ordre_stable_et_recents(self):
        noms = ['Alpha','Bravo','Charlie','Delta','Echo','Foxtrot','Golf','Hotel','India','Juliett']
        models = [dict(id='m-'+n.lower()+'-low', name='Gemini '+n+' (Low)') for n in noms]
        garder = {}
        self.executer('''
if(etape===0){creer();page.width=330;AssistantEtat.lireReglages();etape++}
else if(etape===1&&!AssistantEtat.reglagesEnCours){
 var vus=()=>{var v=[];for(var f of AssistantEtat.famillesModeles){var b=trouver(page,"nc-jarvis-model-"+f.libelle.toLowerCase());if(b&&b.visible)v.push(f.libelle)}return v}
 memo.vus=vus;memo.avant=vus().join(",")
 verifier(memo.avant.indexOf("Juliett")>=0,"le courant (Juliett) doit être visible : "+memo.avant)
 verifier(memo.avant.indexOf("Hotel")>=0,"le récent (Hotel) passe avant l'ordre du catalogue : "+memo.avant)
 verifier(trouver(page,"nc-jarvis-model-autres").visible,"Autres… absent")
 var autre=memo.avant.split(",").find(n=>n!=="Juliett")
 AssistantEtat.choisirFamille("m-"+autre.toLowerCase());etape++
}else if(etape===2){
 verifier(memo.vus().join(",")===memo.avant,"ordre changé après un choix visible : "+memo.vus()+" / "+memo.avant)
 var cache=AssistantEtat.famillesModeles.map(f=>f.libelle).find(n=>memo.avant.split(",").indexOf(n)<0)
 AssistantEtat.choisirFamille("m-"+cache.toLowerCase());etape++
}else if(etape===3){
 verifier(memo.vus().indexOf(AssistantEtat.famillesModeles.find(f=>f.cle===AssistantEtat.cleFamille(AssistantEtat.modele)).libelle)>=0,"le modèle choisi (via Autres…) reste caché : "+memo.vus())
 Qt.quit()
}
''',configuration=self._conf(models, model='m-juliett-low'), etat={'agy': ['m-hotel']}, garder=garder)
        self.assertEqual(garder['recents']['agy'][:2], ['m-juliett', 'm-hotel'])

    def test_ile_fermee_aucune_relecture(self):
        """Page cachée (île fermée) : la relecture annoncée (catalogue_en_cours) attend l'ouverture ; aucun processus."""
        recus = self.executer('''
if(etape===0){AssistantEtat.delaiCatalogue=150;creer();AssistantEtat.lireReglages();etape++}
else if(etape===1&&!AssistantEtat.reglagesEnCours&&AssistantEtat.moteurs.length){page.animationsActives=false;memo.t=Date.now();etape++}
else if(etape===2&&Date.now()-memo.t>900){
 verifier(AssistantEtat.pagesVisibles===0,"fenêtre cachée comptée : "+AssistantEtat.pagesVisibles)
 page.animationsActives=true;page.visible=false;verifier(AssistantEtat.pagesVisibles===0,"page cachée comptée")
 verifier(AssistantEtat.catalogueARelire,"relecture oubliée")
 Qt.quit()
}
''',configuration=self._config_relecture(True), lectureReglages=True)
        self.assertEqual(len(recus), 1, recus)

    def test_processus_page_voisine_cachee_puis_ouverte(self):
        """Île ouverte sur une autre page : JARVIS peut être préchargée (page voisine) mais cachée, et rien ne part ; à son
        ouverture, une seule lecture des réglages rapides ; rouverte tout de suite, aucune autre."""
        recus = self.executer('''
if(etape===0){var c=Qt.createComponent("Assistant.qml");page=c.createObject(w.contentItem,{width:400,height:488,visible:false});memo.t=Date.now();etape++}
else if(etape===1&&Date.now()-memo.t>800){verifier(!AssistantEtat.reglagesDemandes,"lecture avec la page cachée");page.visible=true;etape++}
else if(etape===2&&AssistantEtat.reglagesDemandes&&!AssistantEtat.reglagesEnCours){page.visible=false;etape++}
else if(etape===3){page.visible=true;memo.t=Date.now();etape++}
else if(etape===4&&Date.now()-memo.t>600){Qt.quit()}
''',configuration=self._conf(self.AGY_REEL), lectureReglages=True)
        self.assertEqual(len(recus), 1, recus)

    def _config_relecture(self,en_cours):
        session=dict(engine='agy',model='gemini-3.8-flash-low',effort='low')
        moteur=lambda models,**plus:dict(id='agy',name='Antigravity',installed=True,models=models,efforts=['low','medium','high'],**plus)
        flash=[dict(id='gemini-3.8-flash-low',name='Flash')]
        argon=flash+[dict(id='gemini-4-argon-low',name='Argon')]
        return dict(session=session,engines=[moteur(flash,catalogue_en_cours=en_cours)],
                    apres_lecture=dict(session=session,engines=[moteur(argon,catalogue_en_cours=False)]))

    def test_relecture_du_catalogue_argon_s_active_sur_l_accueil(self):
        """Le symptôme de l'issue #37 : la première lecture répond avec l'ancienne liste pendant que le runner relit le compte."""
        self.executer('''
if(etape===0){AssistantEtat.delaiCatalogue=150;creer();AssistantEtat.lireReglages();etape++}
else if(etape===1&&!AssistantEtat.reglagesEnCours&&AssistantEtat.moteurs.length){
 verifier(trouver(page,"nc-jarvis-model-argon")===null,"Argon avant la relecture");etape++
}else if(etape===2&&AssistantEtat.modelePourFamille("Argon")){
 verifier(trouver(page,"nc-jarvis-model-argon")!==null&&trouver(page,"nc-jarvis-model-argon").enabled,"Argon absent après la relecture")
 Qt.quit()
}
''',configuration=self._config_relecture(True))

    def test_relecture_attend_la_fermeture_des_reglages(self):
        self.executer('''
if(etape===0){AssistantEtat.delaiCatalogue=150;creer();AssistantEtat.lireReglages();etape++}
else if(etape===1&&!AssistantEtat.reglagesEnCours&&AssistantEtat.moteurs.length){AssistantEtat.reglagesOuverts=true;AssistantEtat.modele="saisie";memo.t=Date.now();etape++}
else if(etape===2&&Date.now()-memo.t>600){
 verifier(AssistantEtat.modele==="saisie","saisie écrasée par la relecture : "+AssistantEtat.modele)
 verifier(!AssistantEtat.modelePourFamille("Argon"),"relu par-dessus des réglages ouverts")
 verifier(AssistantEtat.catalogueARelire,"relecture oubliée")
 AssistantEtat.ouvrirReglages();etape++
}else if(etape===3&&AssistantEtat.modelePourFamille("Argon")){
 verifier(!AssistantEtat.catalogueARelire,"relecture encore attendue")
 Qt.quit()
}
''',configuration=self._config_relecture(True))

    def test_relecture_garde_un_choix_non_applique_sur_l_accueil(self):
        self.executer('''
if(etape===0){AssistantEtat.delaiCatalogue=150;creer();AssistantEtat.lireReglages();etape++}
else if(etape===1&&!AssistantEtat.reglagesEnCours&&AssistantEtat.moteurs.length){AssistantEtat.modele="choisi";memo.t=Date.now();etape++}
else if(etape===2&&Date.now()-memo.t>600){
 verifier(AssistantEtat.modele==="choisi","choix non appliqué écrasé : "+AssistantEtat.modele)
 verifier(AssistantEtat.catalogueARelire,"relecture oubliée")
 verifier(!AssistantEtat.relectureAttendue(),"l'accueil relirait par-dessus le choix")
 AssistantEtat.modele=AssistantEtat.sessionReglages.model
 verifier(AssistantEtat.relectureAttendue(),"plus rien n'empêche la relecture à l'ouverture")
 page.chargerReglagesRapides();etape++
}else if(etape===3&&AssistantEtat.modelePourFamille("Argon")){Qt.quit()}
''',configuration=self._config_relecture(True))

    def test_sans_relecture_en_cours_aucune_lecture_de_plus(self):
        self.executer('''
if(etape===0){AssistantEtat.delaiCatalogue=100;creer();AssistantEtat.lireReglages();etape++}
else if(etape===1&&!AssistantEtat.reglagesEnCours&&AssistantEtat.moteurs.length){memo.t=Date.now();etape++}
else if(etape===2&&Date.now()-memo.t>500){
 verifier(!AssistantEtat.modelePourFamille("Argon"),"une lecture de plus sans raison")
 verifier(!AssistantEtat.relectureAttendue(),"l'accueil relirait une lecture toute récente")
 Qt.quit()
}
''',configuration=self._config_relecture(False))

    def test_accueil_relit_une_lecture_de_plus_de_six_heures(self):
        self.executer('''
if(etape===0){creer();AssistantEtat.lireReglages();etape++}
else if(etape===1&&!AssistantEtat.reglagesEnCours&&AssistantEtat.moteurs.length){
 page.chargerReglagesRapides()
 verifier(!AssistantEtat.reglagesEnCours,"relu sans raison")
 AssistantEtat.derniereLectureReglages=Date.now()-7*3600*1000
 AssistantEtat.reglagesOuverts=true
 verifier(!AssistantEtat.relectureAttendue(),"relirait par-dessus les réglages ouverts")
 AssistantEtat.reglagesOuverts=false
 verifier(AssistantEtat.relectureAttendue(),"lecture trop vieille non vue")
 page.chargerReglagesRapides();etape++
}else if(etape===2&&AssistantEtat.modelePourFamille("Argon")){Qt.quit()}
''',configuration=self._config_relecture(False))

    def test_l_age_de_la_lecture_se_calcule_a_l_ouverture_sans_rien_d_autre_qui_change(self):
        """Date.now() ne réveille aucune liaison QML : le temps qui passe seul doit suffire."""
        self.executer('''
if(etape===0){AssistantEtat.ageMaxReglages=400;creer();AssistantEtat.lireReglages();etape++}
else if(etape===1&&!AssistantEtat.reglagesEnCours&&AssistantEtat.moteurs.length){
 verifier(!AssistantEtat.relectureAttendue(),"lecture toute récente");memo.t=Date.now();etape++
}else if(etape===2&&Date.now()-memo.t>600){page.chargerReglagesRapides();etape++}
else if(etape===3&&AssistantEtat.modelePourFamille("Argon")){Qt.quit()}
''',configuration=self._config_relecture(False))

    def test_moodle_dans_le_vrai_rendu_de_l_ile(self):
        """Le vrai formater puis le vrai TextEdit en Markdown : un seul lien, le nôtre ; aucun venu d'un nom, sous aucune forme."""
        l = importlib.machinery.SourceFileLoader("nc_assistant_rendu", str(REPO / "home/.local/bin/nc-assistant"))
        m = importlib.util.module_from_spec(importlib.util.spec_from_loader("nc_assistant_rendu", l))
        l.exec_module(m)
        cible = "https://m.exemple.invalid/course/view.php?id=12"
        pieges = ["[x](https://evil.invalid/a) fin", "voir https://evil.invalid/a", "www.evil.invalid", "a@evil.invalid", '<a href="https://evil.invalid">y</a>',
                  "<b>gras</b>", "*a* _b_ `c` ~~d~~", "$x$ et \\[y\\]", "[algo] Graphs & co", "![i](https://evil.invalid/i.png)",
                  "Algo\n1. [r]: https:evil.invalid/a\n\n[r]", "Algo\n\n[r\nx]: https:evil.invalid/a\n\n[r x]", "x&#xd;&#xd;[r]: y&#xd;&#xd;[r]"]
        # Une ligne construite : le nom plus le lien ; et le repli, sans lien, avec les jonctions
        construit = [m.sortie_moodle(dict(courses=[dict(fullname=n, viewurl=cible)]), "cours") for n in pieges]
        ok = "https://m.exemple.invalid/course/view.php?id=1"
        repli = [m.texte_moodle(t) for t in pieges + [f'[x]<a href="{ok}"> </a>(https:evil.invalid/a)', f'https:<a href="{ok}"></a>//evil.invalid/a',
                                                      f'Algo\n1. [r]<a href="{ok}"></a>: https:evil.invalid/a\n\n[r]']]
        lisibles = [(m.sortie_moodle(dict(courses=[dict(fullname=n)]), "cours"), "• " + v) for n, v in
                    (("*a* _b_ `c` ~~d~~", "*a* _b_ `c` ~~d~~"), ("<b>gras</b>", "<b>gras</b>"), ("[x](https://evil.invalid/a)", "[x](https://evil.invalid/a)"),
                     ("$x$ et \\[y\\]", "$x$ et \\[y\\]"), ("[algo] Graphs &amp; co", "[algo] Graphs & co"))]
        self.executer("""
if(etape===0){
 creer()
 function liens(e){var vus={};for(var y=2;y<e.contentHeight;y+=3)for(var x=2;x<e.contentWidth;x+=3){var l=e.linkAt(x,y);if(l!=="")vus[l]=1};return Object.keys(vus)}
 var creerTexte=function(t){var e=Qt.createQmlObject('import QtQuick; TextEdit{textFormat:TextEdit.MarkdownText;width:400}',page);e.text=AssistantEtat.formater(t);return e}
 var temoin=creerTexte("[x](https://evil.invalid/a)")
 verifier(liens(temoin).join()==="https://evil.invalid/a","témoin : la recherche de lien ne voit rien")
 temoin.destroy()
 for(var t of """ + json.dumps(construit) + """){
  var e=creerTexte(t)
  verifier(liens(e).join()===""" + json.dumps(cible) + ""","autre lien : "+t+" => "+liens(e).join())
  e.destroy()
 }
 for(var r of """ + json.dumps(repli) + """){
  var e2=creerTexte(r)
  verifier(liens(e2).length===0,"lien dans le repli : "+r+" => "+liens(e2).join())
  e2.destroy()
 }
 for(var c of """ + json.dumps(lisibles) + """){
  var e3=creerTexte(c[0]);var vu=e3.getText(0,e3.length)
  verifier(vu===c[1],"affiché : ["+vu+"] attendu : ["+c[1]+"]")
  e3.destroy()
 }
 // Une image par définition de référence n'est jamais chargée (y compris sans ce filtre, depuis une réponse d'IA)
 for(var im of ["x\\n\\n[i]: http://127.0.0.1:1/r.png\\n\\n![i]","![i](http://127.0.0.1:1/r.png)","!![a](http://127.0.0.1:1/a.png)","x\\n\\n[i]: http://127.0.0.1:1/c.png\\n\\n!![i]","!\\\\( \\\\)[a](http://127.0.0.1:1/d.png)","[l](https://x.invalid)![a](http://127.0.0.1:1/g.png)","https://x.invalid/![a](http://127.0.0.1:1/f.png)","mailto:a![a](http://127.0.0.1:1/h.png)","file:///x![a](http://127.0.0.1:1/i.png)","HTTP://x![a](http://127.0.0.1:1/j.png)"])
  verifier(AssistantEtat.formater(im).indexOf("![")<0,"image : "+im)
 // Le point d'exclamation reste, une adresse et le code ne changent pas
 var bravo=creerTexte("Bravo![1]");verifier(AssistantEtat.sansInvisible(bravo.getText(0,bravo.length))==="Bravo![1]","Bravo : "+bravo.getText(0,bravo.length));bravo.destroy()
 verifier(AssistantEtat.formater("https://x.invalid/a_b$c")==="https://x.invalid/a_b$c","adresse changée")
 verifier(AssistantEtat.sansInvisible(AssistantEtat.formater("`![i]`"))==="`![i]`","code changé")
 // /cours tapé en entier passe devant /courses
 verifier(AssistantEtat.proposerCommandes("/cours",6)[0].texte==="/cours","autocomplétion : "+AssistantEtat.proposerCommandes("/cours",6)[0].texte)
 Qt.quit()
}
""")

    def test_cours_dans_l_autocompletion(self):
        src = (QML / "AssistantEtat.qml").read_text()
        self.assertIn('alias:["/cours","/moodle-cours"], arguments:false', src)

    def test_liste_de_repli_ne_pretend_pas_etre_celle_du_compte(self):
        self.executer('''
if(etape===0){creer();AssistantEtat.lireReglages();etape++}
else if(etape===1&&!AssistantEtat.reglagesEnCours){
 verifier(!AssistantEtat.modeleHorsCatalogue,"liste de repli présentée comme celle du compte")
 Qt.quit()
}
''',configuration=self._config_modele_sorti(False))

    def test_home_shows_short_status_while_history_keeps_complete_output(self):
        self.executer('''
if(etape===0){
 creer();AssistantEtat.reglagesDemandes=true
 AssistantEtat.ajouter("assistant","Sortie privée très longue avec https://example.test/rapport")
 page.historiqueOuvert=false;etape++
}else if(etape===1){
 var statut=trouver(page,"nc-jarvis-status")
 verifier(statut.libelleStatut==="Reply received — open conversation","sortie brute dans l’accueil : "+statut.libelleStatut)
 verifier(AssistantEtat.messages[0].texte.indexOf("Sortie privée")===0,"sortie complète supprimée")
 AssistantEtat.erreur="Détail technique privé";verifier(statut.libelleStatut.indexOf("Détail")<0,"erreur brute dans l’accueil")
 AssistantEtat.enCours=true;verifier(statut.libelleStatut==="Thinking…","attente masquée par l’erreur")
 AssistantEtat.enCours=false;page.historiqueOuvert=true;etape++
}else if(etape===2){
 var message=trouver(page,"nc-jarvis-message");verifier(message.text.indexOf("https://example.test/rapport")>=0,"conversation altérée")
 Qt.quit()
}
''')

    def test_reading_model_catalog_does_not_delay_chat_but_writes_still_block_send(self):
        calls=self.executer('''
if(etape===0){
 creer();AssistantEtat.lireReglages();AssistantEtat.brouillon="pendant lecture"
 verifier(AssistantEtat.reglagesEnCours,"catalogue non démarré")
 AssistantEtat.envoyer();verifier(AssistantEtat.enCours,"lecture du catalogue bloque le chat");etape++
}else if(etape===1&&!AssistantEtat.enCours&&!AssistantEtat.reglagesEnCours){
 AssistantEtat.effort="xhigh";AssistantEtat.appliquerReglages();AssistantEtat.brouillon="après application"
 AssistantEtat.envoyer();verifier(!AssistantEtat.enCours,"écriture concurrente à une demande");etape++
}else if(etape===2&&!AssistantEtat.reglagesEnCours){AssistantEtat.envoyer();verifier(AssistantEtat.enCours,"chat bloqué après application");etape++}
else if(etape===3&&!AssistantEtat.enCours){verifier(AssistantEtat.messages.length===4,"demande perdue ou doublée");Qt.quit()}
''')
        self.assertEqual([r['payload']['question'] for r in calls],['pendant lecture','après application'])

    def test_active_pill_and_send_spinner_survive_hidden_chat_then_fade_after_reply(self):
        self.executer('''
if(etape===0){
 creer();AssistantEtat.reglagesDemandes=true
 var c=Qt.createComponent("Compact.qml");verifier(c.status===Component.Ready,c.errorString())
 memo.pilule=c.createObject(w.contentItem,{width:300,height:30});memo.debut=Date.now()
 AssistantEtat.brouillon="test";AssistantEtat.envoyer();page.visible=false;etape++
}else if(etape===1){
 if(Date.now()-memo.debut<300)return
 verifier(memo.pilule.mode==="jarvis","inférence absente de la pilule")
 var pill=trouver(memo.pilule,"nc-jarvis-pill"),logo=trouver(pill,"nc-assistant-logo")
 verifier(logo.running,"logo de pilule arrêté : anime="+logo.anime+" visible="+logo.visible+" pill="+pill.visible+" op="+pill.opacity+" c="+memo.pilule.visible+" enCours="+AssistantEtat.enCours)
 page.visible=true
 var bouton=trouver(page,"nc-jarvis-send"),spinner=trouver(bouton,"nc-assistant-button-spinner")
 verifier(bouton.occupe&&bouton.icone!=="stop"&&spinner.visible&&spinner.anime,"faux bouton stop ou spinner absent")
 page.animationsActives=false;verifier(!spinner.anime,"animation désactivée ignorée")
 page.animationsActives=true;page.visible=false;verifier(!spinner.anime,"spinner sur page masquée")
 etape++
}else if(etape===2&&!AssistantEtat.enCours){
 verifier(AssistantEtat.reponseRecente&&memo.pilule.mode==="jarvis-fini","confirmation absente")
 verifier(!trouver(trouver(memo.pilule,"nc-jarvis-pill"),"nc-assistant-logo").running,"logo continue après la réponse")
 memo.fin=Date.now();etape++
}else if(etape===3&&Date.now()-memo.fin>3200){
 verifier(!AssistantEtat.reponseRecente&&memo.pilule.mode==="repos","confirmation ne disparaît pas")
 Qt.quit()
}
''',delai=.7,compact=True)

    def test_error_does_not_claim_reply_and_new_request_resets_completion(self):
        self.executer('''
if(etape===0){creer();AssistantEtat.brouillon="erreur";AssistantEtat.envoyer();etape++}
else if(etape===1&&!AssistantEtat.enCours){verifier(!AssistantEtat.reponseRecente&&AssistantEtat.activitePilule==="","erreur présentée comme réponse");AssistantEtat.brouillon="succès";AssistantEtat.envoyer();etape++}
else if(etape===2&&!AssistantEtat.enCours){verifier(AssistantEtat.reponseRecente,"réponse non signalée");AssistantEtat.brouillon="encore";AssistantEtat.envoyer();verifier(!AssistantEtat.reponseRecente&&AssistantEtat.activitePilule==="jarvis","ancienne confirmation conservée");etape++}
else if(etape===3&&!AssistantEtat.enCours){Qt.quit()}
''')

    # Dictée vocale (bouton micro → nc-dictee start / stop) : le texte transcrit va dans le brouillon, sans envoi
    def test_dictation_fills_draft_without_sending(self):
        appels = self.executer('''
if(etape===0){creer();AssistantEtat.brouillon="Note :";memo.micro=trouver(page,"nc-jarvis-mic");verifier(memo.micro!==null,"micro absent");memo.micro.clic();verifier(page.ecouteVocale,"écoute non démarrée");verifier(page.information==="Listening…","badge écoute : "+page.information);etape++}
else if(etape===1&&page.ecouteVocale&&Date.now()-memo.t0>300){memo.micro.clic();verifier(!page.ecouteVocale,"écoute non arrêtée");verifier(page.information==="Transcribing…","badge transcription : "+page.information);etape++}
else if(etape===1){memo.t0=memo.t0||Date.now()}
else if(etape===2&&page.information===""){verifier(AssistantEtat.brouillon==="Note : bonjour jarvis","brouillon : "+AssistantEtat.brouillon);verifier(trouver(page,"nc-assistant-input").activeFocus,"saisie sans focus");verifier(AssistantEtat.messages.length===0&&!AssistantEtat.enCours,"envoi automatique");Qt.quit()}
''', dictee={"start": {"ok": True, "recording": True}, "stop": {"ok": True, "text": " bonjour jarvis ", "engine": "test"}})
        self.assertEqual(appels, [["start"], ["stop"]])

    def test_dictation_errors_are_shown_without_crash(self):
        appels = self.executer('''
if(etape===0){creer();memo.micro=trouver(page,"nc-jarvis-mic");memo.micro.clic();memo.micro.clic();verifier(page.ecouteVocale,"second clic pris pour un arrêt");etape++}
else if(etape===1&&page.ecouteVocale&&Date.now()-memo.t0>300){memo.micro.clic();etape++}
else if(etape===1){memo.t0=memo.t0||Date.now()}
else if(etape===2&&page.information!=="Transcribing…"){verifier(page.information==="Transcription impossible : serveur arrêté","erreur : "+page.information);verifier(!page.ecouteVocale&&AssistantEtat.brouillon==="","brouillon modifié");trouver(page,"nc-jarvis-voice-output").clic();verifier(page.information==="Voice output is not configured on this client.","haut-parleur : "+page.information);verifier(!page.ecouteVocale,"haut-parleur lance une écoute");Qt.quit()}
''', dictee={"start": {"ok": True, "recording": True}, "stop": {"ok": False, "error": "Transcription impossible : serveur arrêté"}})
        self.assertEqual(appels, [["start"], ["stop"]], "double clic : un seul démarrage ; haut-parleur : aucun appel")

    # Quitter l'écoute sans transcrire (réglages, haut-parleur, message envoyé, page cachée ou détruite) : le micro est coupé
    def test_quitter_l_ecoute_coupe_vraiment_le_micro(self):
        dictee = {"start": {"ok": True, "recording": True}, "cancel": {"ok": True, "recording": False}}
        for nom, geste in (("réglages", "page.reglages()"), ("haut-parleur", 'trouver(page,"nc-jarvis-voice-output").clic()'),
                           ("message envoyé", 'AssistantEtat.brouillon="salut";page.validerSaisie()'),
                           ("page cachée", "page.visible=false"), ("fenêtre cachée", "page.animationsActives=false"),
                           ("page détruite", "page.destroy()")):
            for delai in (0, 400):          # tout de suite (« start » encore en route), ou en pleine écoute
                with self.subTest(geste=nom, delai=delai):
                    appels = self.executer('''
if(etape===0){creer();trouver(page,"nc-jarvis-mic").clic();verifier(page.ecouteVocale,"écoute non démarrée");memo.t0=Date.now();etape++}
if(etape===1&&Date.now()-memo.t0>=%d){memo.detruite=%s;%s;verifier(memo.detruite||!page.ecouteVocale,"écoute encore affichée");memo.t1=Date.now();etape++}
else if(etape===2&&Date.now()-memo.t1>700){Qt.quit()}
''' % (delai, str("destroy" in geste).lower(), geste), dictee=dictee)
                    self.assertEqual(appels[-1:], [["cancel"]], appels)
                    self.assertEqual(appels.count(["cancel"]), 1, appels)

    def test_dictation_start_failure_resets_listening(self):
        self.executer('''
if(etape===0){creer();trouver(page,"nc-jarvis-mic").clic();verifier(page.ecouteVocale,"écoute non démarrée");etape++}
else if(etape===1&&!page.ecouteVocale){verifier(page.information==="Micro coupé","erreur : "+page.information);Qt.quit()}
''', dictee={"start": {"ok": False, "error": "Micro coupé"}})

