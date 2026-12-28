"""Fenêtre graphique des réglages (Parametres.qml) hors écran, avec un faux nc-reglages : lecture du catalogue, recherche
sans accent, écritures de réglages, confirmation en ligne et résultats des actions."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

REPO = Path(__file__).resolve().parents[1]
QML = REPO / "home/.config/quickshell/nc-ile"
FAUX = r'''#!/usr/bin/env python3
import json,os,sys
from pathlib import Path
H=Path(os.environ['HOME']); etat=H/'etat.json'
d=json.loads(etat.read_text()) if etat.exists() else {"SOURIS_VITESSE":"0","GESTES":"oui","FENETRES_FLOU_FORCE":"normal"}
with (H/'calls').open('a') as f: f.write(json.dumps(sys.argv[1:])+'\n')
a=sys.argv[1:]
if a[0]=='catalogue':
    print(json.dumps([
      dict(cle="SOURIS_VITESSE",section="Clavier et souris",sectionNom="Clavier et souris",nom="Vitesse du pointeur",genre="entier",defaut="0",aide="",choix=[],mini=-10,maxi=10,pas=1,unite="",zero="",valeur=d["SOURIS_VITESSE"],affiche=d["SOURIS_VITESSE"],modifie=d["SOURIS_VITESSE"]!="0",groupe="hypr"),
      dict(cle="GESTES",section="Clavier et souris",sectionNom="Clavier et souris",nom="Gestes du pavé tactile",genre="ouinon",defaut="oui",aide="Trois doigts : bureaux.",choix=[["oui","Oui"],["non","Non"]],mini=0,maxi=100,pas=1,unite="",zero="",valeur=d["GESTES"],affiche="Oui" if d["GESTES"]=="oui" else "Non",modifie=d["GESTES"]!="oui",groupe="hypr"),
      dict(cle="FENETRES_FLOU_FORCE",section="Fenêtres",sectionNom="Fenêtres",nom="Force du flou",genre="choix",defaut="normal",aide="Derrière les fenêtres transparentes.",choix=[["leger","Léger"],["normal","Normal"],["fort","Fort"]],mini=0,maxi=100,pas=1,unite="",zero="",valeur=d["FENETRES_FLOU_FORCE"],affiche=d["FENETRES_FLOU_FORCE"].capitalize(),modifie=d["FENETRES_FLOU_FORCE"]!="normal",groupe="hypr"),
    ]+([dict(cle="info:mode-graphique",section="Énergie",sectionNom="Énergie",nom="Mode graphique",genre="info",defaut="",aide="Conseil : Hybride sur batterie.",choix=[],mini=0,maxi=0,pas=1,unite="",zero="",valeur="Hybride · se change dans le BIOS",affiche="Hybride · se change dans le BIOS",modifie=False,groupe=""),
        dict(cle="action:mode-graphique",section="Énergie",sectionNom="Énergie",nom="Changer de mode graphique…",genre="action",defaut="",aide="Une confirmation s'ouvre dans l'île.",choix=[],mini=0,maxi=0,pas=1,unite="",zero="",valeur="",affiche="Passer en Dédiée…",modifie=False,groupe="",commande=["nc-reglages","mode-graphique"])] if (H/'gpu').exists() else [])
     + (json.loads((H/'transition.json').read_text()) if (H/'transition.json').exists() else [])
     +([dict(cle="LONG_%d"%i,section="Clavier et souris",sectionNom="Clavier et souris",nom="Réglage long %d"%i,genre="entier",defaut="0",aide="Ligne de remplissage.",choix=[],mini=0,maxi=100,pas=1,unite=" s".strip(),zero="",valeur=d.get("LONG_%d"%i,"0"),affiche=d.get("LONG_%d"%i,"0"),modifie=d.get("LONG_%d"%i,"0")!="0",groupe="hypr") for i in range(40)] if (H/'long').exists() else [])
     +([dict(cle="raccourci:64:t",section="Raccourcis",sectionNom="Raccourcis",nom="Terminal",genre="raccourci",defaut="",aide="Applis et barre",choix=[],mini=0,maxi=0,pas=1,unite="",zero="",valeur="Super + T",affiche="Super + T",modifie=False,groupe="",ids=["64:t"],origs=["64:t"],mien="",desactive=False,change=False,modifiable=True)] if (H/'raccourcis').exists() else [])
     +([dict(cle="SNIPPET_AJOUTER",section="Snippets",sectionNom="Snippets",nom="Ajouter un snippet",genre="texte",defaut="",aide="",choix=[],mini=0,maxi=0,pas=1,unite="",zero="",valeur="",affiche="",modifie=False,groupe="")] if (H/'snippets').exists() else [])
     +([dict(cle="session:Dev",section="Fenêtres",sectionNom="Fenêtres",nom="Session « Dev »",genre="action",defaut="",aide="3 fenêtres : firefox, kitty",choix=[],mini=0,maxi=0,pas=1,unite="",zero="",valeur="",affiche="Supprimer…",modifie=False,groupe="",commande=["nc-session","supprimer","Dev"],confirmer="Supprimer la session « Dev » ?",bouton="Supprimer",relire=True)] if (H/'sessions').exists() else [])
     +([dict(cle="rapport:"+id,section="Cloud JARVIS",sectionNom="Cloud JARVIS",nom=nom,genre="action",defaut="",aide="",choix=[],mini=0,maxi=0,pas=1,unite="",zero="",valeur="",affiche="Vérifier",modifie=False,groupe="",commande=commande,relire=relire)
        for id,nom,commande,relire in (
          ("avertissement", "Tester la connexion", ["nc-reglages","action-test","avertissement"], False),
          ("echec", "Vérifier le Cloud JARVIS", ["nc-reglages","action-test","echec"], True),
          ("absent", "Vérifier un composant", ["nc-absent"], True),
        )] if (H/'resultats').exists() else []),ensure_ascii=False))
elif a[0] in ('raccourci','capture'): print("ok")
elif a[0]=='set':
    if a[2]=='refuse': print("Valeur refusée par le test.",file=sys.stderr); sys.exit(1)
    import time; time.sleep(0.3); d[a[1]]=a[2]; etat.write_text(json.dumps(d)); print(a[1]+" : "+a[2])
elif a[0]=='reset': d[a[1]]={"SOURIS_VITESSE":"0","GESTES":"oui","FENETRES_FLOU_FORCE":"normal"}[a[1]]; etat.write_text(json.dumps(d)); print("Valeur de la config remise.")
elif a[0]=='action-test':
    if a[1]=='avertissement':
        print("Avertissement conservé.",file=sys.stderr)
    elif a[1]=='echec':
        print("\nAnalyse <cloud>\n" + "\n".join("Point %02d"%i for i in range(40)))
        print("Détail 1\nDétail 2",file=sys.stderr)
        sys.exit(7)
'''
# Faux nc-session : son dossier vient de son propre chemin (<home>/.local/bin), jamais de $HOME ; « supprimer » note
# l'appel et retire la session du faux catalogue
FAUX_SESSION = r'''#!/usr/bin/env python3
import json,sys
from pathlib import Path
H=Path(__file__).resolve().parents[2]
with (H/'calls').open('a') as f: f.write(json.dumps(["nc-session"]+sys.argv[1:])+'\n')
if sys.argv[1:2]==['supprimer']: (H/'sessions').unlink(missing_ok=True); print("Session « Dev » supprimée.")
'''


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class FenetreReglages(unittest.TestCase):
    def executer(self, scenario, evenements=False, raccourcis=False, gpu=False, sessions=False, longue=False, resultats=False, snippets=False, transition=None, anglais=False, vrai=None):
        with tempfile.TemporaryDirectory(prefix="nc-reglages-qml-") as d:
            root = Path(d); shutil.copytree(QML, root / "qml"); (root / "runtime").mkdir(mode=0o700)
            (root / "qml/Reglages.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject {property bool sobre: false; function t(fr,en){return fr} function val(k,d){return d}}')
            if anglais:
                (root / "qml/Reglages.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject {property bool sobre: false; function t(fr,en){return en} function val(k,d){return d}}')
            if transition:
                (root / "transition.json").write_text(json.dumps([transition]))
            singletons = ("Reglages", "Couleurs", "Raccourcis", "Gabarit", "PetalePanneaux")
            noms = (*singletons, "Parametres", "ParametresBouton", "ParametresSidebar", "ParametresAccueil", "AssistantCommande", "Texte", "Ico")
            (root / "qml/qmldir").write_text("\n".join(("singleton " if n in singletons else "") + n + " 1.0 " + n + ".qml" for n in noms))
            b = root / ".local/bin"; b.mkdir(parents=True)
            (b / "nc-reglages").write_text(FAUX); (b / "nc-reglages").chmod(0o755)
            if raccourcis:
                (root / "raccourcis").write_text("")
            if longue:
                (root / "long").write_text("")
            if gpu:
                (root / "gpu").write_text("")
            if sessions:
                (root / "sessions").write_text("")
                (b / "nc-session").write_text(FAUX_SESSION); (b / "nc-session").chmod(0o755)
            if resultats:
                (root / "resultats").touch()
            if snippets:
                (root / "snippets").touch()
            (root / "qml/shell.qml").write_text((('import QtTest\n' if evenements else '') + '''import QtQuick
import Quickshell
ShellRoot {
 id:racine
 property int etape:0
 property bool dansEtape:false
 property var fen:null
 property real y0:0
 property var ligne0:null
 // TEST_INPUT
 function trouver(item,nom){if(item.objectName===nom)return item;for(var i=0;i<item.children.length;i++){var r=trouver(item.children[i],nom);if(r)return r}return null}
 function dansFenetre(nom){var item=fen.contentItem;while(item.parent)item=item.parent;return trouver(item,nom)}
 function verifier(ok,message){if(!ok){console.error(message);Qt.exit(2);throw new Error(message)}}
 function creer(section){var c=Qt.createComponent("Parametres.qml");verifier(c.status===Component.Ready,c.errorString());fen=c.createObject(racine);verifier(fen!==null,"création");fen.afficher(Quickshell.screens[0].name);if(section)fen.allerSection(section)}
 Timer {interval:100;running:true;repeat:true;onTriggered:{
 if(racine.dansEtape)return
 racine.dansEtape=true
 try {
''' + scenario + '''
 }finally{racine.dansEtape=false}
 }}
 Timer {interval:9000;running:true;onTriggered:Qt.exit(9)}
}''').replace('// TEST_INPUT', 'TestCase {id:clavier;name:"Reglages";when:false}' if evenements else ''))
            env = dict(vrai.env if vrai else os.environ, HOME=str(vrai.home) if vrai else d, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software", XDG_RUNTIME_DIR=str(root / "runtime"), XDG_CACHE_HOME=str(root / "cache"))
            for k in ("HYPRLAND_INSTANCE_SIGNATURE", "WAYLAND_DISPLAY", "DISPLAY"):
                env.pop(k, None)
            programme_qs = shutil.which("qs") or "qs"   # le faux HOME peut avoir son propre faux qs
            r = subprocess.run([programme_qs, "--no-color", "-p", str(root / "qml/shell.qml")], env=env, text=True, capture_output=True, timeout=12)
            sortie = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, sortie)
            for erreur in ("ReferenceError", "TypeError", "Cannot assign", "Binding loop", "is not a type"):
                self.assertNotIn(erreur, sortie)
            p = root / "calls"
            return [json.loads(l) for l in p.read_text().splitlines()] if p.exists() else []

    def test_transition_aide_infobulle_et_remise_sans_auto(self):
        from tests.test_themes import Base
        base = Base()
        base.setUp()
        try:
            for anglais, aide, bulle in ((False, "Choix gardé pour ce thème.", "Transition du thème"),
                                        (True, "Choice saved for this theme.", "Theme's transition")):
                with self.subTest(anglais=anglais):
                    base.env["NC_LANGUE"] = "en" if anglais else "fr"
                    for args in (("set", "STYLE", "nord"), ("set", "BUREAUX_TRANSITION", "page")):
                        r = base.nc(*args)
                        self.assertEqual(r.returncode, 0, r.stderr)
                    r = base.nc("catalogue", "--json")
                    self.assertEqual(r.returncode, 0, r.stderr)
                    transition = next(x for x in json.loads(r.stdout) if x["cle"] == "BUREAUX_TRANSITION")
                    self.executer('''
if(etape===0){creer("Animations");etape++;return}
if(fen.enCours)return
var r=fen.reglage("BUREAUX_TRANSITION")
function chercherRemise(item){if(item.icone==="restart_alt")return item;for(var i=0;i<item.children.length;i++){var b=chercherRemise(item.children[i]);if(b)return b}return null}
var bouton=chercherRemise(fen.contentItem)
if(!bouton)return
verifier(bouton.aide===BULLE,"infobulle : "+bouton.aide)
verifier(r.aide.includes(AIDE),"aide : "+r.aide)
// Bloquer la file : observer la valeur locale AVANT toute réponse de la commande.
fen.commandeEnCours=true
fen.remettre("BUREAUX_TRANSITION")
verifier(fen.reglage("BUREAUX_TRANSITION").valeur==="horizon","la remise passe par auto")
verifier(!fen.reglage("BUREAUX_TRANSITION").modifie,"la remise n'est plus un choix personnel")
verifier(fen.file[0].argv.slice(1,3).join(" ") === "reset BUREAUX_TRANSITION","vraie commande de remise")
verifier(fen.file[0].argv.slice(-2).join(" ") === "--theme-affiche nord","thème du catalogue transmis à la remise")
Qt.quit()
'''.replace("BULLE", json.dumps(bulle)).replace("AIDE", json.dumps(aide)), transition=transition, anglais=anglais)
        finally:
            base.doCleanups()

    def verifier_transition_theme_change(self, action):
        from tests.test_transition_par_theme import BaseTransition
        base = BaseTransition()
        base.setUp()
        try:
            base.choix("pluie")
            base.theme("oled")
            base.choix("fondu")
            base.theme("nord")
            scenario = '''
if(etape===0){creer("Animations");etape++;return}
if(fen.enCours)return
var r=fen.reglage("BUREAUX_TRANSITION")
if(etape===1){
 verifier(r.valeur==="pluie","l'écran affiche Nord")
 // Une vraie commande terminée, sans relire le catalogue de cette fenêtre.
 fen.enfiler({argv:[fen.bin+"nc-reglages","set","STYLE","oled"],relire:false})
 etape++;return}
if(etape===2){
 verifier(r.defaut===ORIGINE,"l'écran est encore sur Nord")
 ACTION
 etape++;return}
if(etape===3){
 verifier(fen.erreur&&fen.message.includes("Le thème a changé"),"écriture périmée acceptée : "+fen.message)
 verifier(r.valeur==="fondu"&&r.theme==="oled","le catalogue n'a pas été rafraîchi")
 Qt.quit()}
'''
            geste = ('fen.remettre("BUREAUX_TRANSITION")' if action == "remise" else
                     'fen.regler("BUREAUX_TRANSITION",r.defaut)' if action == "origine" else
                     'fen.regler("BUREAUX_TRANSITION","page")')
            self.executer(scenario.replace("ACTION", geste).replace("ORIGINE", json.dumps(base.origine("nord"))), vrai=base)
            self.assertEqual(base.memoire(), {"nord": "pluie", "oled": "fondu"})
        finally:
            base.doCleanups()

    def test_transition_remise_theme_change(self):
        self.verifier_transition_theme_change("remise")

    def test_transition_choix_theme_change(self):
        self.verifier_transition_theme_change("choix")

    def test_transition_origine_theme_change(self):
        self.verifier_transition_theme_change("origine")

    def test_transition_origine_changee_pendant_affichage(self):
        from tests.test_transition_par_theme import BaseTransition
        base = BaseTransition()
        base.setUp()
        try:
            base.choix("pluie")
            mise_a_jour = ("import json;from pathlib import Path;p=Path(" + repr(str(base.themes / "nord.json")) + ");"
                          "d=json.loads(p.read_text());d['reglages']['BUREAUX_TRANSITION']='page';p.write_text(json.dumps(d))")
            self.executer('''
if(etape===0){creer("Animations");etape++;return}
if(fen.enCours)return
var r=fen.reglage("BUREAUX_TRANSITION")
if(etape===1){
 verifier(r.defaut==="horizon","origine initiale")
 fen.enfiler({argv:["/usr/bin/python3","-c",MISE_A_JOUR],relire:false});etape++;return}
if(etape===2){fen.regler("BUREAUX_TRANSITION",r.defaut);etape++;return}
if(etape===3){
 verifier(!r.modifie&&r.valeur==="page","l'ancienne origine affichée devient un choix : "+r.valeur)
 Qt.quit()}
'''.replace("MISE_A_JOUR", json.dumps(mise_a_jour)), vrai=base)
            self.assertEqual(base.memoire(), {})
            base.verifier("page")
        finally:
            base.doCleanups()

    def test_catalogue_recherche_bascule_et_remise(self):
        appels = self.executer('''
if(etape===0){creer("Clavier et souris");etape++;return}
if(fen.enCours)return
if(etape===1){
 verifier(fen.catalogue.length===3,"catalogue non lu : "+fen.catalogue.length)
 verifier(fen.sections.includes("clavier-souris")&&fen.sections.includes("fenetres"),"sections : "+fen.sections.join("|"))
 verifier(fen.section==="clavier-souris"&&fen.visibles.length===2,"lien direct")
 var champ=trouver(fen.contentItem,"nc-reglages-recherche");verifier(champ!==null,"champ de recherche absent")
 champ.text="FLOU";verifier(fen.visibles.length===1&&fen.visibles[0].cle==="FENETRES_FLOU_FORCE","recherche en majuscules : "+fen.visibles.length)
 champ.text="trois doigts";verifier(fen.visibles.length===1&&fen.visibles[0].cle==="GESTES","recherche dans l'aide, hors section courante")
 champ.text="fenetres";verifier(fen.visibles.length===1,"recherche sans accent (fenêtres)")
 champ.text="";verifier(fen.visibles.length===2,"retour à la section")
 fen.regler("GESTES","non");etape++;return}
if(etape===2){verifier(fen.reglage("GESTES").valeur==="non"&&fen.reglage("GESTES").modifie,"bascule non relue");fen.regler("SOURIS_VITESSE",5);fen.remettre("GESTES");etape++;return}
if(etape===3){verifier(fen.reglage("SOURIS_VITESSE").valeur==="5","entier non écrit");verifier(fen.reglage("GESTES").valeur==="oui"&&!fen.reglage("GESTES").modifie,"remise à la config");verifier(fen.message!=="","message de confirmation");verifier(!dansFenetre("nc-reglages-resultat-titre"),"un réglage ordinaire n'ouvre pas de modale");etape++;return}
if(etape===4){fen.close();verifier(!fen.visible,"fermeture");Qt.quit()}
''')
        sets = [a for a in appels if a[0] in ("set", "reset")]
        self.assertEqual(sets, [["set", "GESTES", "non"], ["set", "SOURIS_VITESSE", "5"], ["reset", "GESTES"]])
        self.assertGreaterEqual(sum(1 for a in appels if a[0] == "catalogue"), 3, "le catalogue est relu après les écritures")

    def test_le_snippet_secret_est_masque_pendant_la_frappe(self):
        self.executer('''
if(etape===0){creer("Snippets");etape++;return}
if(fen.enCours)return
var champ=trouver(fen.contentItem,"nc-reglage-saisie-SNIPPET_AJOUTER")
if(!champ||!champ.visible)return
champ.insert(0,"sig Signature : À bientôt")
verifier(champ.displayText===champ.text,"un snippet public reste lisible")
champ.remove(0,champ.length)
champ.insert(0,"!")
champ.insert(1,"wifi Réseau : secret-de-test")
verifier(champ.text.endsWith("secret-de-test")&&!champ.displayText.includes("secret-de-test"),"le secret est visible pendant la saisie")
Qt.quit()
''', snippets=True)

    def test_second_message_garde_toute_sa_duree(self):
        """Mesuré au moment de l'effacement : un minuteur ne part jamais en avance, donc une machine chargée ne fausse pas ce test."""
        self.executer('''
if(etape===0){creer();etape++;return}
if(fen.enCours)return
if(etape===1){fen.dureeMessage=800;fen.message="un";ligne0=Date.now();etape++;return}
if(etape===2){
 if(Date.now()-ligne0<400)return
 // Machine chargée : le premier est déjà parti, on recommence
 if(fen.message!=="un"){etape=1;return}
 fen.message="deux";y0=Date.now();etape++;return}
if(etape===3){
 if(fen.message==="deux")return
 verifier(Date.now()-y0>=750,"second message effacé après "+(Date.now()-y0)+" ms au lieu de 800")
 Qt.quit()}
''')

    def test_tout_au_clavier(self):
        appels = self.executer('''
if(etape===0){creer("Keyboard and Mouse");etape++;return}
if(fen.enCours)return
var liste=trouver(fen.contentItem,"nc-reglages-liste");var champ=trouver(fen.contentItem,"nc-reglages-recherche")
if(etape===1){verifier(liste!==null&&liste.activeFocus,"la liste n'a pas le focus à l'ouverture");verifier(fen.courant.cle==="SOURIS_VITESSE","première ligne");clavier.keyClick(Qt.Key_Right);etape++;return}
if(etape===2){verifier(fen.reglage("SOURIS_VITESSE").valeur==="1","→ n'a pas augmenté : "+fen.reglage("SOURIS_VITESSE").valeur);clavier.keyClick(Qt.Key_Down);verifier(fen.courant.cle==="GESTES","↓");clavier.keyClick(Qt.Key_Return);etape++;return}
if(etape===3){verifier(fen.reglage("GESTES").valeur==="non","Entrée n'a pas basculé");clavier.keyClick(Qt.Key_Tab);verifier(fen.section==="fenetres"&&fen.courant.cle==="FENETRES_FLOU_FORCE","Tab section : "+fen.section);clavier.keyClick(Qt.Key_Left);etape++;return}
if(etape===4){verifier(fen.reglage("FENETRES_FLOU_FORCE").valeur==="leger","← choix précédent : "+fen.reglage("FENETRES_FLOU_FORCE").valeur);clavier.keyClick(Qt.Key_R);etape++;return}
if(etape===5){verifier(fen.reglage("FENETRES_FLOU_FORCE").valeur==="normal"&&!fen.reglage("FENETRES_FLOU_FORCE").modifie,"r : valeur de la config");clavier.keyClick(Qt.Key_G);verifier(champ.activeFocus&&champ.text==="g"&&fen.visibles.length===1&&fen.visibles[0].cle==="GESTES","une lettre lance la recherche : "+champ.text+" / "+fen.visibles.length);clavier.keyClick(Qt.Key_Escape);verifier(fen.recherche===""&&fen.visible,"Échap vide la recherche sans fermer");clavier.keyClick(Qt.Key_Escape);verifier(!fen.visible,"second Échap ferme");Qt.quit()}
''', evenements=True)
        self.assertEqual([a for a in appels if a[0] in ("set", "reset")], [["set", "SOURIS_VITESSE", "1"], ["set", "GESTES", "non"], ["set", "FENETRES_FLOU_FORCE", "leger"], ["reset", "FENETRES_FLOU_FORCE"]])

    def test_curseur_une_commande_au_relachement(self):
        """Glisser un curseur : l'affichage suit, une seule commande part au relâchement ; rien si la valeur n'a pas changé."""
        appels = self.executer('''
if(etape===0){creer("Clavier et souris");etape++;return}
if(fen.enCours||fen.commandeEnCours||fen.file.length)return
function chercher(it){if(it.appliquer)return it;for(var i=0;i<it.children.length;i++){var r=chercher(it.children[i]);if(r)return r}return null}
var z=chercher(trouver(fen.contentItem,"nc-reglages-liste"));if(!z)return
var r=()=>fen.reglage("SOURIS_VITESSE")
if(etape===1){
 racine.y0=Number(r().valeur)
 var x=z.width*z.parent.frac
 clavier.mousePress(z,x,10);clavier.mouseMove(z,z.width-1,10)
 verifier(Number(r().valeur)!==racine.y0,"l’affichage suit le curseur")
 clavier.mouseMove(z,x,10);clavier.mouseRelease(z,x,10)
 verifier(Number(r().valeur)===racine.y0&&!fen.commandeEnCours,"revenu au départ : aucune commande")
 clavier.mousePress(z,x,10)
 for(var i=0;i<40;i++)clavier.mouseMove(z,z.width/2+i,10+i)
 verifier(!fen.commandeEnCours&&!fen.file.length,"aucune commande pendant le geste")
 clavier.mouseMove(z,z.width-1,10);clavier.mouseRelease(z,z.width-1,10)
 verifier(Number(r().valeur)===r().maxi,"valeur du relâchement affichée")
 fen.changer(r(),-1)
 etape++;return}
Qt.quit()
''', evenements=True)
        poses = [a[2] for a in appels if a[0] == "set"]
        self.assertEqual(len(poses), 2, "un geste, puis un bouton − : " + str(poses))
        self.assertGreater(int(poses[0]), int(poses[1]))

    def test_accueil_domaine_rubrique_et_retour_au_clavier(self):
        appels = self.executer('''
if(etape===0){creer();etape++;return}
if(fen.enCours)return
var liste=trouver(fen.contentItem,"nc-reglages-liste"),rail=trouver(fen.contentItem,"nc-reglages-sections")
if(etape===1){
 var accueil=trouver(fen.contentItem,"nc-reglages-accueil")
 verifier(accueil&&accueil.visible&&accueil.activeFocus&&!liste.visible,"l'accueil remplace la liste au démarrage")
 clavier.keyClick(Qt.Key_Down);clavier.keyClick(Qt.Key_Return)
 verifier(fen.domaine==="bureau"&&fen.section==="","Entrée doit ouvrir la page du domaine Bureau")
 etape++;return}
if(etape===2){
 var domaine=trouver(fen.contentItem,"nc-reglages-menu-bureau")
 verifier(domaine&&domaine.visible&&domaine.activeFocus,"menu de domaine actif")
 clavier.keyClick(Qt.Key_Down);clavier.keyClick(Qt.Key_Return)
 verifier(fen.section==="fenetres"&&liste.activeFocus&&fen.courant.cle==="FENETRES_FLOU_FORCE","rubrique du domaine ouverte")
 clavier.keyClick(Qt.Key_Up);verifier(rail.activeFocus,"↑ depuis la première préférence passe au rail")
 clavier.keyClick(Qt.Key_Left,Qt.AltModifier);verifier(domaine.visible&&!liste.visible,"Alt+← revient au domaine")
 clavier.keyClick(Qt.Key_Left,Qt.AltModifier);verifier(!fen.domaine&&trouver(fen.contentItem,"nc-reglages-accueil").visible,"Alt+← revient à l'accueil")
 Qt.quit()}
''', evenements=True)
        self.assertEqual([a for a in appels if a[0] in ("set", "reset")], [], "naviguer n'écrit rien")

    def test_raccourcis_capture_desactivation_et_echap_avec_ile(self):
        appels = self.executer('''
if(etape===0){creer();etape++;return}
if(fen.enCours)return
var liste=trouver(fen.contentItem,"nc-reglages-liste")
if(etape===1){
 verifier(fen.sections.includes("raccourcis"),"section Raccourcis absente : "+fen.sections.join("|"))
 var champ=trouver(fen.contentItem,"nc-reglages-recherche");champ.text="super + t";verifier(fen.visibles.length===1&&fen.visibles[0].genre==="raccourci","recherche par les touches")
 champ.text="super+t";verifier(fen.visibles.length===1,"« super+t » : mots séparés par +")
 champ.text="t super";verifier(fen.visibles.length===1,"mots dans le désordre")
 champ.text="";fen.allerSection("Raccourcis");liste.currentIndex=0;liste.forceActiveFocus()
 clavier.keyClick(Qt.Key_Return);verifier(fen.capture!==null&&trouver(fen.contentItem,"nc-reglages-capture").activeFocus,"Entrée n'ouvre pas la capture")
 clavier.keyClick(Qt.Key_B);verifier(fen.capture!==null&&fen.captureMessage!=="","une touche sans modificateur est refusée")
 clavier.keyClick(Qt.Key_T,Qt.ControlModifier);verifier(fen.capture===null&&liste.activeFocus,"capture non terminée")
 etape++;return}
if(etape===2){clavier.keyClick(Qt.Key_Delete);etape++;return}
if(etape===3){
 fen.ileOuverte=true;var fermee=false;fen.fermerIle.connect(function(){fermee=true;fen.ileOuverte=false})
 clavier.keyClick(Qt.Key_Escape);verifier(fermee&&fen.visible,"Échap avec l'île ouverte : l'île d'abord, la fenêtre reste")
 clavier.keyClick(Qt.Key_Escape);verifier(!fen.visible,"Échap ensuite ferme la fenêtre");Qt.quit()}
''', evenements=True, raccourcis=True)
        actions = [json.loads(a[1]) for a in appels if a[0] == "raccourci"]
        self.assertEqual([(d["action"], d["ids"], d["touches"]) for d in actions], [("changer", ["64:t"], "Ctrl+T"), ("desactiver", ["64:t"], "")])
        captures = [a for a in appels if a[0] == "capture"]
        self.assertEqual(captures, [["capture"], ["capture", "fin"]], "Hyprland sans raccourcis le temps de la capture, puis rendu")

    def test_option_changee_garde_position_index_et_valeur_tout_de_suite(self):
        """Liste longue défilée vers le bas : changer une option affiche la valeur aussitôt (faux nc-reglages lent),
        garde la position et la ligne courante, sans reconstruire la liste ; un changement de section remet en haut."""
        appels = self.executer('''
if(etape===0){creer("Clavier et souris");etape++;return}
if(fen.enCours)return
var liste=trouver(fen.contentItem,"nc-reglages-liste")
if(etape===1){
 verifier(liste.count===42,"liste longue : "+liste.count)
 liste.contentY=Math.max(0,liste.contentHeight-liste.height);liste.currentIndex=liste.count-1
 racine.y0=liste.contentY;verifier(racine.y0>200,"liste non défilée : "+racine.y0)
 racine.ligne0=trouver(liste.contentItem,"nc-reglage-LONG_39");verifier(racine.ligne0!==null,"ligne du bas absente")
 fen.regler("LONG_39",7)
 verifier(fen.reglage("LONG_39").valeur==="7"&&fen.reglage("LONG_39").affiche==="7 s","valeur non affichée tout de suite")
 etape++;return}
if(etape===2){
 verifier(Math.abs(liste.contentY-racine.y0)<2,"position perdue : "+liste.contentY+" au lieu de "+racine.y0)
 verifier(liste.currentIndex===41,"index perdu : "+liste.currentIndex)
 verifier(trouver(liste.contentItem,"nc-reglage-LONG_39")===racine.ligne0,"le délégué a été recréé")
  verifier(fen.reglage("LONG_39").valeur==="7","valeur relue")
 fen.allerSection("Fenêtres");verifier(liste.contentY===0&&liste.currentIndex===0,"changement de section : retour en haut");Qt.quit()}
''', longue=True)
        self.assertEqual([a for a in appels if a[0] == "set"], [["set", "LONG_39", "7"]])

    def test_option_changee_pendant_une_recherche(self):
        """Une recherche active : changer un réglage garde le filtre, la liste filtrée, la position et la ligne."""
        self.executer('''
if(etape===0){creer();etape++;return}
if(fen.enCours)return
var liste=trouver(fen.contentItem,"nc-reglages-liste");var champ=trouver(fen.contentItem,"nc-reglages-recherche")
if(etape===1){
 champ.text="long";verifier(liste.count===40&&fen.visibles.length===40,"filtre : "+liste.count)
 liste.contentY=Math.max(0,liste.contentHeight-liste.height);liste.currentIndex=35
 racine.y0=liste.contentY;verifier(racine.y0>100,"non défilée")
 fen.regler("LONG_35",3);etape++;return}
if(etape===2){
 verifier(fen.recherche==="long"&&champ.text==="long"&&liste.count===40,"filtre perdu : "+liste.count)
 verifier(fen.visibles.every(function(r){return r.cle.indexOf("LONG_")===0}),"liste filtrée fausse")
 verifier(Math.abs(liste.contentY-racine.y0)<2,"position perdue : "+liste.contentY)
 verifier(liste.currentIndex===35,"index : "+liste.currentIndex)
 verifier(fen.reglage("LONG_35").valeur==="3","valeur")
 champ.text="gestes";verifier(liste.count===1&&liste.contentY===0&&liste.currentIndex===0,"nouvelle recherche : en haut");Qt.quit()}
''', longue=True)

    def test_valeur_refusee_revient_et_se_montre(self):
        """nc-reglages set échoue : la valeur affichée tout de suite revient à la vraie, et l'erreur est montrée."""
        self.executer('''
if(etape===0){creer();etape++;return}
if(fen.enCours)return
if(etape===1){fen.regler("SOURIS_VITESSE","refuse");verifier(fen.reglage("SOURIS_VITESSE").valeur==="refuse","retour immédiat");etape++;return}
if(etape===2){verifier(fen.reglage("SOURIS_VITESSE").valeur==="0","valeur non rétablie : "+fen.reglage("SOURIS_VITESSE").valeur);verifier(fen.erreur&&fen.message!=="","erreur non montrée");Qt.quit()}
''')

    def test_mode_graphique_information_et_bouton(self):
        """Énergie : le mode graphique en lecture seule (sa valeur, rien à changer), et l'action en bouton, qui lance
        « nc-reglages mode-graphique » (la confirmation dans l'île)."""
        appels = self.executer('''
if(etape===0){creer();etape++;return}
if(fen.enCours)return
if(etape===1){fen.allerSection("Énergie");etape++;return}
if(etape===2){
 verifier(fen.visibles.length===2&&fen.visibles[0].genre==="info"&&fen.visibles[1].genre==="action","lignes d'Énergie : "+fen.visibles.length)
 var info=trouver(fen.contentItem,"nc-reglage-info-info:mode-graphique");if(!info)return
 verifier(info.visible&&info.text==="Hybride · se change dans le BIOS","information : "+info.text)
 verifier(!trouver(fen.contentItem,"nc-reglage-action-info:mode-graphique").visible,"pas de bouton sur l'information")
 fen.basculer(fen.visibles[0]);fen.changer(fen.visibles[0],1);fen.remettreLigne(fen.visibles[0])
 var b=trouver(fen.contentItem,"nc-reglage-action-action:mode-graphique")
 verifier(b&&b.visible&&b.texte==="Passer en Dédiée…","bouton de l'action : "+(b?b.texte:"absent"))
 b.clic();etape++;return}
if(etape<8){etape++;return}
verifier(!dansFenetre("nc-reglages-resultat-titre"),"l'action réussie sans sortie n'ouvre pas de modale")
Qt.quit()
''', gpu=True)
        self.assertIn(["mode-graphique"], appels, "le bouton lance nc-reglages mode-graphique")
        self.assertEqual([a for a in appels if a[0] in ("set", "reset")], [], "l'information ne s'écrit jamais")

    def test_action_a_confirmer_sur_sa_ligne(self):
        """Une action avec « confirmer » (supprimer une session) : le bouton pose d'abord la question sur sa ligne ;
        Annuler, Échap ou une autre ligne n'appellent rien ; le bouton rouge lance la
        commande exacte, puis le catalogue est relu."""
        appels = self.executer('''
if(etape===0){creer();etape++;return}
if(fen.enCours)return
var liste=trouver(fen.contentItem,"nc-reglages-liste")
var b=trouver(fen.contentItem,"nc-reglage-action-session:Dev"),ok=trouver(fen.contentItem,"nc-reglage-confirmer-session:Dev")
var non=trouver(fen.contentItem,"nc-reglage-annuler-session:Dev"),q=trouver(fen.contentItem,"nc-reglage-question-session:Dev")
if(etape===1){fen.allerSection("Fenêtres");etape++;return}
if(etape===2){
 verifier(fen.visibles.length===2&&fen.visibles[1].cle==="session:Dev","lignes de Fenêtres : "+fen.visibles.length)
 if(!b)return
 fen.lancerAction(fen.visibles[1])
 verifier(b.visible&&b.texte==="Supprimer…"&&!ok.visible&&!non.visible&&!q.visible,"au repos : seulement « Supprimer… »")
 b.clic()
 verifier(fen.confirmation&&liste.currentIndex===1&&!b.visible&&ok.visible&&ok.texte==="Supprimer"&&non.visible,"le bouton ne pose pas la question")
 verifier(q.visible&&q.text==="Supprimer la session « Dev » ?","question : "+q.text)
 non.clic();verifier(!fen.confirmation&&b.visible,"Annuler")
 liste.forceActiveFocus()
 clavier.keyClick(Qt.Key_Return);verifier(fen.confirmation,"Entrée pose la question")
 clavier.keyClick(Qt.Key_Escape);verifier(!fen.confirmation&&fen.visible,"Échap annule sans fermer")
 clavier.keyClick(Qt.Key_Return);clavier.keyClick(Qt.Key_Up);verifier(!fen.confirmation&&liste.currentIndex===0,"une autre ligne annule")
 clavier.keyClick(Qt.Key_Down);verifier(!fen.confirmation,"revenir ne la repose pas")
 b.clic();ok.clic();etape++;return}
if(etape===3){
 verifier(fen.reglage("session:Dev")===null,"catalogue non relu après la suppression")
 var titre=dansFenetre("nc-reglages-resultat-titre");if(!titre||!titre.visible)return
 verifier(titre.text==="Session « Dev »"&&dansFenetre("nc-reglages-resultat-texte").text==="Session « Dev » supprimée.\\n",
          "la confirmation de suppression s'affiche dans le résultat")
 Qt.quit()}
''', evenements=True, sessions=True)
        self.assertEqual([a for a in appels if a[0] == "nc-session"], [["nc-session", "supprimer", "Dev"]],
                         "une seule suppression, après la confirmation")

    def test_resultats_actions_multilignes_et_sorties_isolees(self):
        appels = self.executer(r'''
if(etape===0){creer("Cloud JARVIS");etape++;return}
if(fen.enCours)return
var titre=dansFenetre("nc-reglages-resultat-titre"),corps=dansFenetre("nc-reglages-resultat-texte")
var statut=dansFenetre("nc-reglages-resultat-statut"),liste=trouver(fen.contentItem,"nc-reglages-liste")
if(etape===1){
 var b=trouver(fen.contentItem,"nc-reglage-action-rapport:avertissement");if(!b)return
 b.clic();etape++;return}
if(etape===2){
 if(!titre||!titre.visible||!corps.activeFocus)return
 verifier(titre.text==="Tester la connexion","titre de l'action hors file")
 verifier(statut.text==="Action réussie"&&corps.text==="Avertissement conservé.\n","stderr ne change pas le succès")
 clavier.keyClick(Qt.Key_Escape);etape++;return}
if(etape===3){
 if(titre&&titre.visible)return
 verifier(fen.visible&&liste.activeFocus,"Échap ferme le résultat et rend le focus aux réglages")
 trouver(fen.contentItem,"nc-reglage-action-rapport:echec").clic()
 trouver(fen.contentItem,"nc-reglage-action-rapport:absent").clic()
 fen.regler("GESTES","non");etape++;return}
if(etape===4){
 if(!titre||!titre.visible||!corps.activeFocus)return
 var attendu="\nAnalyse <cloud>\n"
 for(var i=0;i<40;i++)attendu+="Point "+String(i).padStart(2,"0")+"\n"
 attendu+="Détail 1\nDétail 2\n"
 verifier(titre.text==="Vérifier le Cloud JARVIS"&&statut.text==="Échec de l’action (code 7)","nom et code de l'action échouée")
 verifier(corps.text===attendu,"stdout et stderr complets : "+corps.text)
 var defilement=dansFenetre("nc-reglages-resultat-defilement")
 verifier(defilement.contentHeight>defilement.height,"le rapport long défile")
 verifier(corps.readOnly&&corps.selectByMouse,"le texte reste sélectionnable")
 clavier.keyClick(Qt.Key_A,Qt.ControlModifier)
 verifier(corps.selectionStart===0&&corps.selectionEnd===attendu.length,"sélection de tout le rapport")
 clavier.keyClick(Qt.Key_Escape);etape++;return}
if(etape===5){
 if(!titre||!titre.visible||!corps.activeFocus||titre.text==="Vérifier le Cloud JARVIS")return
 verifier(titre.text==="Vérifier un composant"&&statut.text==="Échec de l’action","une commande introuvable a son propre résultat")
 verifier(corps.text==="Impossible de démarrer la commande.","pas de résidu du résultat précédent")
 verifier(!fen.erreur&&fen.reglage("GESTES").valeur==="non","la file continue après l'échec de démarrage")
 clavier.keyClick(Qt.Key_Escape);etape++;return}
if(etape===6&&(!titre||!titre.visible)){verifier(fen.visible,"la fenêtre des réglages reste ouverte");Qt.quit()}
''', evenements=True, resultats=True)
        self.assertEqual([a for a in appels if a[0] in ("action-test", "set")],
                         [["action-test", "avertissement"], ["action-test", "echec"], ["set", "GESTES", "non"]])


def cas_transition_memoire(etat):
    def test(self):
        from tests.test_transition_par_theme import BaseTransition, CLE
        from tests.test_transition_relecture import preparer_modifie
        base = BaseTransition()
        base.setUp()
        try:
            modifie, valeur, origine = preparer_modifie(base, etat)
            catalogue = json.loads(base.commande("catalogue", "--json"))
            transition = next(r for r in catalogue if r["cle"] == CLE)
            self.executer('''
if(etape===0){creer("Animations");etape++;return}
if(fen.enCours || !fen.reglage("BUREAUX_TRANSITION"))return
function chercherRemise(item){if(item.icone==="restart_alt")return item;for(var i=0;i<item.children.length;i++){var b=chercherRemise(item.children[i]);if(b)return b}return null}
var bouton=chercherRemise(fen.contentItem)
if(!bouton)return
verifier(fen.reglage("BUREAUX_TRANSITION").modifie===MODIFIE,"modifie du catalogue")
verifier(fen.reglage("BUREAUX_TRANSITION").valeur===VALEUR,"transition affichée")
verifier(bouton.visible===MODIFIE,"présence du bouton de remise")
verifier(fen.nbModifies===(MODIFIE ? 1 : 0),"compteur des préférences")
fen.filtreModifies=true
verifier(fen.visibles.some(r=>r.cle==="BUREAUX_TRANSITION")===MODIFIE,"filtre des préférences")
fen.commandeEnCours=true
fen.remettre("BUREAUX_TRANSITION")
verifier(!fen.reglage("BUREAUX_TRANSITION").modifie,"remise locale de la préférence")
verifier(fen.reglage("BUREAUX_TRANSITION").valeur===ORIGINE,"origine après remise")
verifier(fen.nbModifies===0,"compteur après remise")
Qt.quit()
'''.replace("MODIFIE", "true" if modifie else "false").replace("ORIGINE", json.dumps(origine)).replace("VALEUR", json.dumps(valeur)), transition=transition)
            base.commande("reset", CLE)
            base.verifier(origine)
        finally:
            base.doCleanups()
    return test


from tests.test_transition_relecture import ETATS_MODIFIE
for _etat in ETATS_MODIFIE:
    setattr(FenetreReglages, "test_transition_memoire_" + _etat, cas_transition_memoire(_etat))


def cas_transition_commande_reelle(action, egale):
    def test(self):
        from tests.test_transition_par_theme import BaseTransition, CLE, MEMOIRE
        base = BaseTransition()
        base.setUp()
        try:
            origine = base.origine("nord")
            v = origine if egale else "page"
            base.conf.write_text("STYLE=nord\n" + MEMOIRE + "=" + json.dumps({"nord": v, "oled": "fondu"}) + "\n")
            catalogue = json.loads(base.commande("catalogue", "--fenetre"))
            transition = next(r for r in catalogue if r["cle"] == CLE)
            self.executer('''
if(etape===0){creer("Animations");etape++;return}
if(fen.enCours || fen.commandeEnCours || fen.file.length)return
var r=fen.reglage("BUREAUX_TRANSITION")
if(!r)return
if(etape===1){
 verifier(r.modifie,"préférence présente avant la commande")
 ACTION
 etape++;return
}
verifier(!fen.erreur,"commande exécutée sans erreur")
verifier(!r.modifie,"préférence absente après la vraie commande et relecture")
verifier(r.valeur===ORIGINE,"origine relue après la commande")
function chercherRemise(item){if(item.icone==="restart_alt")return item;for(var i=0;i<item.children.length;i++){var b=chercherRemise(item.children[i]);if(b)return b}return null}
var bouton=chercherRemise(fen.contentItem)
if(!bouton)return
verifier(!bouton.visible,"bouton absent après relecture")
Qt.quit()
'''.replace("ACTION", 'fen.remettre("BUREAUX_TRANSITION")' if action == "reset" else 'fen.regler("BUREAUX_TRANSITION",r.defaut)').replace("ORIGINE", json.dumps(origine)), transition=transition, vrai=base)
            base.verifier(origine)
            base_catalogue = json.loads(base.commande("catalogue", "--fenetre"))
            self.assertFalse(next(r for r in base_catalogue if r["cle"] == CLE)["modifie"])
            self.assertEqual(base.memoire(), {"oled": "fondu"})
        finally:
            base.doCleanups()
    return test


for _action, _egale in (("reset", False), ("reset", True), ("set", True)):
    setattr(FenetreReglages, "test_transition_reelle_%s_%s" % (_action, "origine" if _egale else "choix"),
            cas_transition_commande_reelle(_action, _egale))


if __name__ == "__main__":
    unittest.main()
