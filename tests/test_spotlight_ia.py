"""Le Spotlight (Recherche.qml) hors écran, sans aucune IA : « ? » (l'aide de la config), « Que se passe-t-il ? » (bilan
de nc-diag et réparations confirmées), « ! » et « @ » redevenus des caractères ordinaires, page JARVIS cachée quand l'IA
est coupée, sélection, souris et fermeture."""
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
class SpotlightDiagnostic(unittest.TestCase):
    # « Que se passe-t-il ? » : le bilan de nc-diag et les réparations (fausses commandes, rien du vrai bureau)
    BILAN = {"version": 1, "langue": "fr", "duree_ms": 900, "ko": 2, "attention": 1, "ok": 40, "resume": "2 problèmes : noctalia arrêtée.",
             "constats": [
                 {"cle": "ile", "niveau": "avert", "section": "Bureau", "texte": "L'île est bloquée", "quoi": "", "reparations": ["redemarrer:nc-ile.service"]},
                 {"cle": "noctalia", "niveau": "faux", "section": "Bureau", "texte": "Noctalia est arrêtée", "quoi": "", "reparations": ["redemarrer:noctalia.service"]},
                 {"cle": "ia_conf", "niveau": "avert", "section": "IA", "texte": "ia.conf lisible par tous", "quoi": "", "reparations": ["ia_conf_prive"]},
                 {"cle": "hypr", "niveau": "faux", "section": "Hyprland", "texte": "Erreur dans hyprland.lua", "quoi": "ligne 12", "reparations": []}],
             "reparations": {"redemarrer:nc-ile.service": {"libelle": "Redémarrer l'île", "detail": "", "danger": True, "ferme_ile": True},
                             "redemarrer:noctalia.service": {"libelle": "Relancer Noctalia", "detail": "", "danger": False, "ferme_ile": False},
                             "ia_conf_prive": {"libelle": "Protéger ia.conf", "detail": "", "danger": False, "ferme_ile": False}}}

    def _diag(self, scenario, ia_mode="oui"):
        """Lance le Spotlight hors écran avec un faux nc-diag et un faux nc-ia ; renvoie le journal de leurs appels."""
        with tempfile.TemporaryDirectory(prefix="nc-spotlight-diag-") as d:
            root = Path(d); shutil.copytree(QML, root / "qml"); (root / "runtime").mkdir(mode=0o700)
            q = root / "qml"
            (q / "Reglages.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject {property var v: ({IA_MODE: "' + ia_mode + '"}); readonly property bool iaCoupee: v.IA_MODE === "non"\n'
                                            ' function t(fr,en){return fr} function val(k,d){return v[k] !== undefined ? v[k] : d} function pageActive(n){return true}}')
            (q / "Etat.qml").write_text('pragma Singleton\nimport QtQuick\nimport Quickshell\nQtObject {property string saisie: ""; property bool recherche: true\n'
                                        ' readonly property string bin: Quickshell.env("HOME") + "/.local/bin/"; property int fermetures: 0; signal validerRecherche()\n'
                                        ' function faire(c) {} function fermer() { fermetures++ } function aller(p) {} function estPageControle(n) { return false }}')
            (q / "AssistantEtat.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject {function formater(t){return t} function sansReseau(t){return t}}')
            (q / "Etincelle.qml").write_text('import QtQuick\nItem {property real taille: 10; property bool tourne: false; property string agent: ""}')
            noms = ["Reglages", "Etat", "AssistantEtat", "Couleurs", "Connexion", "Recherche", "LanceurOnglets", "LanceurLigne", "LanceurPied", "Emoji", "Partage", "Diagnostic", "Etincelle", "Texte", "Ico"]
            (q / "Partage.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject { property bool silence: false }')
            # La recherche cite CloudEtat (entrée Cloud JARVIS) : un faux, coupé et non associé
            (q / "CloudEtat.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject { property bool actif: false; property bool associe: false }')
            (q / "Rappels.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject { property var liste: []; property bool plein: false; function analyser(p) { return {ok: false, raison: "heure"} } function quand(d) { return "" } function creer(t, d) { return false } function supprimer(i) {} }')
            (q / "qmldir").write_text("\n".join(("singleton " if n in ("Reglages", "Etat", "AssistantEtat", "Couleurs", "Connexion", "Partage") else "") + n + " 1.0 " + n + ".qml" for n in noms) + "\nsingleton CloudEtat 1.0 CloudEtat.qml\nsingleton Rappels 1.0 Rappels.qml\nsingleton PetalePanneaux 1.0 PetalePanneaux.qml")
            b = root / ".local/bin"; b.mkdir(parents=True)
            (root / "bilan.json").write_text(json.dumps(self.BILAN))
            scripts = {
                "nc-apps": '#!/bin/sh\necho "[]"\n', "hyprctl": "#!/bin/sh\necho '[]'\n", "nc-aide-config": "#!/bin/sh\nexit 0\n",
                "nc-diag": '#!/bin/sh\necho "nc-diag $*" >> "$HOME/appels"\ncase "$1" in\n reparer) sleep 0.4; printf \'{"id": "%s", "libelle": "x", "resultat": "fait", "ferme_ile": false, "texte": "ok"}\\n\' "$2" ;;\n'
                           ' *) sleep 0.3; cat "$HOME/bilan.json" ;;\nesac\n',
                "nc-ia": '#!/bin/sh\necho "nc-ia $*" >> "$HOME/appels"\n'}
            for nom, code in scripts.items():
                (b / nom).write_text(code); (b / nom).chmod(0o755)
            (q / "shell.qml").write_text("""import QtQuick
import Quickshell
ShellRoot {
 property int etape: 0
 property bool vuOccupe: false
 property bool vuVerif: false
 property int cycles: 0
 function trouver(item,nom){if(item.objectName===nom)return item;for(var i=0;i<item.children.length;i++){var r=trouver(item.children[i],nom);if(r)return r}return null}
 function verifier(ok,message){if(!ok){console.error(message);Qt.exit(2);throw new Error(message)}}
 function titres(){ return spot.resultats.map(x => x.titre) }
 FloatingWindow { visible: true; implicitWidth: 700; implicitHeight: 500
  Recherche { id: spot; width: 700; actif: true } }
 Timer { interval: 100; running: true; repeat: true; onTriggered: {
  var champ = trouver(spot, "nc-spotlight-champ")
  if (etape === 0) { champ.text = "que se passe-t-il ?"; etape++; return }
""" + scenario + """
 } }
 Timer { interval: 14000; running: true; onTriggered: { console.error("délai : étape " + etape + " " + JSON.stringify(titres())); Qt.exit(9) } }
}""")
            env = dict(os.environ, HOME=d, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software", XDG_RUNTIME_DIR=str(root / "runtime"),
                       XDG_CACHE_HOME=str(root / "cache"), PATH=str(b) + os.pathsep + os.environ["PATH"])
            env.pop("WAYLAND_DISPLAY", None)
            r = subprocess.run(["qs", "--no-color", "-p", str(q / "shell.qml")], env=env, text=True, capture_output=True, timeout=25)
            self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
            fichier = root / "appels"
            return fichier.read_text().splitlines() if fichier.exists() else []

    def test_diag_mots_cles_sans_entree_aucun_appel(self):
        # Les mots-clés montrent la ligne en tête ; sans Entrée ni clic, ni nc-diag ni nc-ia ne sont lancés
        scenario = r"""
  if (etape === 1) { verifier(spot.resultats.length > 0 && spot.resultats[0].titre === "Que se passe-t-il ?", "ligne : " + JSON.stringify(titres()))
   verifier(spot.resultats[0].glyphe === "monitor_heart", "glyphe"); champ.text = "ça marche plus"; etape++; return }
  if (etape === 2) { verifier(spot.resultats[0].titre === "Que se passe-t-il ?", "ça marche plus : " + JSON.stringify(titres())); champ.text = "?"; etape++; return }
  if (etape === 3) { verifier(spot.resultats[0].titre === "Que se passe-t-il ?", "? seul : " + JSON.stringify(titres())); champ.text = "what's wrong"; etape++; return }
  if (etape === 4) { verifier(spot.resultats[0].titre === "Que se passe-t-il ?", "what's wrong : " + JSON.stringify(titres())); cycles = 0; etape++; return }
  if (etape === 5) { if (++cycles < 15) return
   verifier(!spot.occupe, "rien en cours"); Qt.quit() }
"""
        self.assertEqual(self._diag(scenario), [])

    def test_diag_bilan_reparations_confirmees(self):
        # Entrée : nc-diag vérifie, son résumé s'affiche, jamais nc-ia ; une réparation seulement sur Entrée, « Tout réparer » fait le reste, l'île (ferme_ile) en dernier ; occupe pendant une réparation
        scenario = r"""
  if (etape === 1) { spot.valider(0, false); etape++; return }
  if (etape === 2) { if (spot.resultats[0].titre === "Vérification du bureau…") vuVerif = true
   if (spot.resultats[0].titre === "Vérification du bureau…" || titres().indexOf("Voir le bilan complet") < 0) return
   if (trouver(spot, "nc-spotlight-reponse").visible !== true) return
   cycles++; if (cycles < 8) return
   verifier(vuVerif, "la vérification a été vue")
   verifier(trouver(spot, "nc-spotlight-bilan").visible, "l'icône du bilan")
   verifier(JSON.stringify(titres()) === JSON.stringify(["Tout réparer", "Relancer Noctalia", "Protéger ia.conf", "Redémarrer l'île", "Erreur dans hyprland.lua", "Voir le bilan complet", "Copier le rapport"]), "bilan : " + JSON.stringify(titres()))
   verifier(spot.resultats[3].sous.indexOf("⚠ L'île se ferme") === 0, "l'île signalée")
   verifier(spot.resultats[1].sous === "À confirmer", "à confirmer : " + spot.resultats[1].sous)
   spot.valider(2, false); etape++; return }
  if (etape === 3) { if (spot.occupe) vuOccupe = true
   if (titres()[2] !== "✓ Protéger ia.conf" || spot.occupe) return
   verifier(spot.resultats[0].sous.indexOf("En cours") < 0, "lignes à jour : " + JSON.stringify(spot.resultats[0]))
   verifier(vuOccupe, "occupe pendant la réparation"); verifier(Etat.fermetures === 0, "le Spotlight reste ouvert")
   spot.valider(0, false); etape++; return }
  if (etape === 4) {
   if (titres()[0] !== "✓ Tout est réparé") return
   verifier(JSON.stringify(titres().slice(1, 4)) === JSON.stringify(["✓ Relancer Noctalia", "✓ Protéger ia.conf", "✓ Redémarrer l'île"]), "fin : " + JSON.stringify(titres()))
   Qt.quit() }
"""
        self.assertEqual(self._diag(scenario), [
                                  "nc-diag --json --rapide", "nc-diag reparer ia_conf_prive --json",
                                  "nc-diag reparer redemarrer:noctalia.service --json", "nc-diag reparer redemarrer:nc-ile.service --json"])

    def test_diag_ia_coupee_les_reparations_marchent(self):
        # IA_MODE=non : le bilan de nc-diag et les réparations marchent quand même
        scenario = r"""
  if (etape === 1) { verifier(spot.resultats[0].titre === "Que se passe-t-il ?", "ligne : " + JSON.stringify(titres())); spot.valider(0, false); etape++; return }
  if (etape === 2) { if (titres().indexOf("Voir le bilan complet") < 0 || spot.occupe) return
   verifier(titres()[1] === "Relancer Noctalia", "bilan : " + JSON.stringify(titres())); spot.valider(1, false); etape++; return }
  if (etape === 3) { if (titres()[1] !== "✓ Relancer Noctalia") return; Qt.quit() }
"""
        self.assertEqual(self._diag(scenario, ia_mode="non"), ["nc-diag --json --rapide", "nc-diag reparer redemarrer:noctalia.service --json"])


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class SpotlightLot(unittest.TestCase):
    def test_clic_dans_le_vide_liste_d_applis_vide_et_question_exacte(self):
        """Lot B1 : (5) un clic sur une zone sans rien dedans rend le focus au champ sans fermer ; (6) nc-apps en échec :
        Entrée n'attend pas pour toujours ; (9) « ? » : les réponses de la config, titre exact ou partiel, et rien d'autre."""
        with tempfile.TemporaryDirectory(prefix="nc-spotlight-lot-") as d:
            root = Path(d); shutil.copytree(QML, root / "qml"); (root / "runtime").mkdir(mode=0o700)
            q = root / "qml"
            (q / "Reglages.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject {property var v: ({}); readonly property bool iaCoupee: false\n'
                                            ' function t(fr,en){return fr} function val(k,d){return v[k] !== undefined ? v[k] : d} function pageActive(n){return true}}')
            (q / "Etat.qml").write_text('pragma Singleton\nimport QtQuick\nimport Quickshell\nQtObject {property string saisie: ""; property bool recherche: true\n'
                                        ' property bool nuit: false; readonly property string bin: Quickshell.env("HOME") + "/.local/bin/"; property int fermetures: 0; signal validerRecherche()\n'
                                        ' function faire(c) {} function fermer() { fermetures++ } function aller(p) {} function basculer(e, c) {} function estPageControle(n) { return false }}')
            (q / "AssistantEtat.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject {function formater(t){return t} function sansReseau(t){return t}}')
            (q / "Etincelle.qml").write_text('import QtQuick\nItem {property real taille: 10; property bool tourne: false; property string agent: ""}')
            noms = ["Reglages", "Etat", "AssistantEtat", "Couleurs", "Connexion", "Recherche", "LanceurOnglets", "LanceurLigne", "LanceurPied", "Emoji", "Partage", "Diagnostic", "Etincelle", "Texte", "Ico"]
            (q / "Partage.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject { property bool silence: false }')
            # La recherche cite CloudEtat (entrée Cloud JARVIS) : un faux, coupé et non associé
            (q / "CloudEtat.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject { property bool actif: false; property bool associe: false }')
            (q / "Rappels.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject { property var liste: []; property bool plein: false; function analyser(p) { return {ok: false, raison: "heure"} } function quand(d) { return "" } function creer(t, d) { return false } function supprimer(i) {} }')
            (q / "qmldir").write_text("\n".join(("singleton " if n in ("Reglages", "Etat", "AssistantEtat", "Couleurs", "Connexion", "Partage") else "") + n + " 1.0 " + n + ".qml" for n in noms) + "\nsingleton CloudEtat 1.0 CloudEtat.qml\nsingleton Rappels 1.0 Rappels.qml\nsingleton PetalePanneaux 1.0 PetalePanneaux.qml")
            b = root / ".local/bin"; b.mkdir(parents=True)
            scripts = {"nc-apps": "#!/bin/sh\nexit 1\n", "hyprctl": "#!/bin/sh\necho '[]'\n", "nc-aide-config": "#!/bin/sh\nexit 0\n"}
            for nom, code in scripts.items():
                (b / nom).write_text(code); (b / nom).chmod(0o755)
            (root / "cache/nc").mkdir(parents=True)
            entree = lambda titre, mt: {"type": "reglage", "titre": titre, "section": "Écran", "valeur": "", "mt": mt, "mx": []}
            (root / "cache/nc/aide-config.json").write_text(json.dumps({"entrees": [entree("Luminosité", ["luminosite"]),
                                                                                    entree("Veille de l'écran", ["veille", "ecran"])],
                                                                         "vides": [], "synonymes": []}))
            (q / "shell.qml").write_text('''import QtQuick
import Quickshell
ShellRoot {
 property int etape: 0
 function trouver(item,nom){if(item.objectName===nom)return item;for(var i=0;i<item.children.length;i++){var r=trouver(item.children[i],nom);if(r)return r}return null}
 function verifier(ok,message){if(!ok){console.error(message);Qt.exit(2);throw new Error(message)}}
 function titres(){ return spot.resultats.map(x => x.titre) }
 FloatingWindow { visible: true; implicitWidth: 700; implicitHeight: 500
  Recherche { id: spot; width: 700; actif: true } }
 Timer { interval: 100; running: true; repeat: true; onTriggered: {
  var champ = trouver(spot, "nc-spotlight-champ")
  if (etape === 0) { if (spot.reponsesAide("luminosite", 3).length === 0) return
   // (5) un clic dans le vide : focus au champ, rien de fermé
   var fond = trouver(spot, "nc-spotlight-fond")
   verifier(fond && fond.acceptedButtons === Qt.AllButtons, "zone de clic du vide")
   fond.forceActiveFocus(); verifier(!champ.activeFocus, "le focus a quitté le champ")
   fond.clicked(null)
   verifier(champ.activeFocus, "le clic rend le focus au champ"); verifier(Etat.fermetures === 0, "le clic ne ferme pas")
   // (9) titre exact, malgré la casse, les accents et les espaces
   champ.text = "?  LUMINOSITE "; etape++; return }
  if (etape === 1) {
   verifier(JSON.stringify(titres()) === JSON.stringify(["Luminosité"]), "réponse exacte : " + JSON.stringify(titres()))
   verifier(spot.resultats[0].aide.indexOf("↵") === 0, "rappel : " + spot.resultats[0].aide)
   champ.text = "? veille"; etape++; return }
  if (etape === 2) {
   verifier(JSON.stringify(titres()) === JSON.stringify(["Veille de l'écran"]), "réponse partielle : " + JSON.stringify(titres()))
   champ.text = "?"; etape++; return }
  if (etape === 3) {
   verifier(JSON.stringify(titres()) === JSON.stringify(["Que se passe-t-il ?"]), "« ? » seul : le bilan : " + JSON.stringify(titres()))
   // (6) nc-apps en échec : Entrée sur une saisie sans préfixe ne reste pas en attente
   champ.text = "zz"; spot.valider(0, false); etape++; return }
  if (etape === 4) { if (spot.occupe) return
   verifier(!spot.entreeEnAttente, "Entrée n'attend plus"); Qt.quit() }
 } }
 Timer { interval: 12000; running: true; onTriggered: Qt.exit(9) }
}''')
            env = dict(os.environ, HOME=d, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software", XDG_RUNTIME_DIR=str(root / "runtime"),
                       XDG_CACHE_HOME=str(root / "cache"), PATH=str(b) + os.pathsep + os.environ["PATH"])
            env.pop("WAYLAND_DISPLAY", None)
            r = subprocess.run(["qs", "--no-color", "-p", str(q / "shell.qml")], env=env, text=True, capture_output=True, timeout=20)
            sortie = r.stdout + r.stderr
            self.assertEqual(r.returncode, 0, sortie)
            for erreur in ("ReferenceError", "TypeError", "is not a type"):
                self.assertNotIn(erreur, sortie)


_APPS = '[{"id":"a1.desktop","name":"Alpha one","generic":"","keywords":"","icon":""},{"id":"a2.desktop","name":"Alpha two","generic":"","keywords":"","icon":""},{"id":"a3.desktop","name":"Alpha three","generic":"","keywords":"","icon":""}]'
_ATTENTE = "if (!spot.applisLues) return"
# Corps des étapes du Timer de chaque scénario de l'audit : (corps, délai de nc-apps en secondes)
_SCEN_ENTREE = ("""
 if (etape === 0) {
  champ.text = "alpha"
  verifier(!spot.applisLues, "nc-apps list est lent : applis pas encore lues")
  spot.valider(0, false); verifier(spot.entreeEnAttente, "Entrée mise en attente")
  spot.actif = false; verifier(!spot.entreeEnAttente, "fermé : l'Entrée en attente est oubliée"); etape++; return }
 if (etape === 1) { if (!spot.applisLues) return
  verifier(Etat.fermetures === 0, "l'Entrée en attente n'est pas rejouée après la fermeture"); Qt.quit() }
""", 1)
_SCEN_SELECTION = ("""
 if (etape === 0) { @ATTENTE@
  champ.text = "alpha"; etape++; return }
 if (etape === 1) { verifier(spot.resultats.length >= 3, "3 applis : " + JSON.stringify(titres()))
  spot.sel = 2; var t = spot.resultats[2].titre
  // une appli très utilisée qui arrive après coup en tête (liste relue) : la ligne choisie reste la même
  spot.usage = {"a0.desktop": {n: 30, t: Date.now() / 1000}}
  spot.applis = [{id: "a0.desktop", name: "Alpha zero", generic: "", keywords: "", icon: ""}].concat(spot.applis); spot.chercher()
  verifier(spot.resultats[0].titre === "Alpha zero", "la nouvelle appli arrive en tête : " + JSON.stringify(titres()))
  verifier(spot.resultats[spot.sel].titre === t, "la sélection suit sa ligne : " + spot.sel + " " + JSON.stringify(titres()))
  Qt.quit() }
""", 0)
_SCEN_SOURIS = ("""
 if (etape === 0) { @ATTENTE@
  champ.text = "alpha"; etape++; return }
 if (etape === 1) { var zs = zones(spot, [])
  verifier(zs.length >= 3, "zones de lignes : " + zs.length)
  // survol(ligne, position dans la fenêtre) : ce que le MouseArea de chaque ligne appelle
  spot.survol(0, {x: 50, y: 30}); verifier(spot.pointeur !== null, "la position est notée")
  spot.sel = 1; spot.survol(2, {x: 50, y: 30})
  verifier(spot.sel === 1, "même position fenêtre, autre ligne (la liste a défilé) : la sélection ne bouge pas : " + spot.sel)
  spot.survol(2, {x: 55, y: 30})
  verifier(spot.sel === 2, "un vrai déplacement fait suivre la ligne : " + spot.sel)
  spot.survol(0, {x: 55, y: 31})
  verifier(spot.sel === 0, "un autre déplacement : " + spot.sel)
  Qt.quit() }
""", 0)
_SCEN_REOUVERTURE = ("""
 if (etape === 0) {
  spot.modeDiag = true; spot.reponseAide = "a"; spot.confirmer = 2
  spot.actif = false; spot.actif = true; etape++; return }
 if (etape === 1) {
  verifier(!spot.modeDiag && spot.reponseAide === "" && spot.confirmer === -1, "bilan, réponse et confirmation remis à zéro")
  Qt.quit() }
""", 0)
# « ! » et « @ » ne sont plus des préfixes : ils restent dans les applis, comme n'importe quel texte. La page JARVIS suit IA_MODE.
_SCEN_SANS_IA = ("""
 if (etape === 0) { @ATTENTE@
  champ.text = "!alpha"; etape++; return }
 if (etape === 1 || etape === 2) {
  verifier(spot.espace === "applis", champ.text + " : espace " + spot.espace)
  verifier(!spot.resultats.some(x => x.glyphe === "auto_awesome" || /\\bIA\\b/.test(x.titre + " " + x.sous)), champ.text + " : " + JSON.stringify(titres()))
  champ.text = etape === 1 ? "@ range" : "jarvis"; if (etape === 2) spot.changerEspace("actions"); etape++; return }
 if (etape === 3) {
  verifier(titres().indexOf("JARVIS") >= 0, "page JARVIS : " + JSON.stringify(titres()))
  Reglages.v = { IA_MODE: "non" }; spot.chercher()
  verifier(titres().indexOf("JARVIS") < 0, "page JARVIS cachée, IA coupée : " + JSON.stringify(titres()))
  Qt.quit() }
""", 0)


def _lancer(corps, delai, extra=None, mutations=()):
    """Un vrai qs hors écran (HOME, XDG_* et TMPDIR dans un dossier jetable) qui joue les étapes `corps` sur le Spotlight.
    `mutations` : (ancien, nouveau) appliqués à la copie de Recherche.qml, pour prouver qu'un test voit bien son correctif."""
    with tempfile.TemporaryDirectory(prefix="nc-spotlight-audit-") as d:
        root = Path(d); shutil.copytree(QML, root / "qml"); (root / "runtime").mkdir(mode=0o700)
        q = root / "qml"
        for ancien, nouveau in mutations:
            src = (q / "Recherche.qml").read_text()
            assert ancien in src, "mutation sans effet : " + ancien
            (q / "Recherche.qml").write_text(src.replace(ancien, nouveau))
        (q / "Reglages.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject {property var v: ({}); readonly property bool iaCoupee: v.IA_MODE === "non"\n'
                                        ' function t(fr,en){return fr} function val(k,d){return v[k] !== undefined ? v[k] : d} function pageActive(n){return !(iaCoupee && n === "assistant")}}')
        (q / "Etat.qml").write_text('pragma Singleton\nimport QtQuick\nimport Quickshell\nQtObject {property string saisie: ""; property bool recherche: true\n'
                                    ' property bool nuit: false; readonly property string bin: Quickshell.env("HOME") + "/.local/bin/"; property int fermetures: 0; signal validerRecherche()\n'
                                    ' function faire(c) {} function fermer() { fermetures++ } function aller(p) {} function basculer(e, c) {} function estPageControle(n) { return false }}')
        (q / "AssistantEtat.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject {function formater(t){return t} function sansReseau(t){return t}}')
        (q / "Etincelle.qml").write_text('import QtQuick\nItem {property real taille: 10; property bool tourne: false; property string agent: ""}')
        (q / "Partage.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject { property bool silence: false }')
        noms = ["Reglages", "Etat", "AssistantEtat", "Couleurs", "Connexion", "Recherche", "LanceurOnglets", "LanceurLigne", "LanceurPied", "Emoji", "Partage", "Diagnostic", "Etincelle", "Texte", "Ico"]
        # La recherche cite CloudEtat (entrée Cloud JARVIS) : un faux, coupé et non associé
        (q / "CloudEtat.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject { property bool actif: false; property bool associe: false }')
        (q / "Rappels.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject { property var liste: []; property bool plein: false; function analyser(p) { return {ok: false, raison: "heure"} } function quand(d) { return "" } function creer(t, d) { return false } function supprimer(i) {} }')
        (q / "qmldir").write_text("\n".join(("singleton " if n in ("Reglages", "Etat", "AssistantEtat", "Couleurs", "Connexion", "Partage") else "") + n + " 1.0 " + n + ".qml" for n in noms) + "\nsingleton CloudEtat 1.0 CloudEtat.qml\nsingleton Rappels 1.0 Rappels.qml\nsingleton PetalePanneaux 1.0 PetalePanneaux.qml")
        b = root / ".local/bin"; b.mkdir(parents=True)
        scripts = {"nc-apps": "#!/bin/sh\ncase \"$1\" in list) sleep %d; echo '%s' ;; *) exit 1 ;; esac\n" % (delai, _APPS),
                   "hyprctl": "#!/bin/sh\necho '[]'\n", "nc-aide-config": "#!/bin/sh\nexit 0\n"}
        scripts.update(extra or {})
        for nom, code in scripts.items():
            (b / nom).write_text(code); (b / nom).chmod(0o755)
        (root / "cache/nc").mkdir(parents=True)
        (root / "cache/nc/aide-config.json").write_text(json.dumps({"entrees": [], "vides": [], "synonymes": []}))
        (q / "shell.qml").write_text('''import QtQuick
import Quickshell
ShellRoot {
 property int etape: 0
 property real fin: 0
 function trouver(item,nom){if(item.objectName===nom)return item;for(var i=0;i<item.children.length;i++){var r=trouver(item.children[i],nom);if(r)return r}return null}
 function zones(item,out){if(item.objectName==="nc-spotlight-zone")out.push(item);for(var i=0;i<item.children.length;i++)zones(item.children[i],out);return out}
 function verifier(ok,message){if(!ok){console.error(message);Qt.exit(2);throw new Error(message)}}
 function titres(){ return spot.resultats.map(x => x.titre) }
 FloatingWindow { visible: true; implicitWidth: 700; implicitHeight: 500
  Recherche { id: spot; width: 700; actif: true } }
 Timer { interval: 100; running: true; repeat: true; onTriggered: {
  var champ = trouver(spot, "nc-spotlight-champ")
@CORPS@
 } }
 Timer { interval: 12000; running: true; onTriggered: Qt.exit(9) }
}'''.replace("@CORPS@", corps.replace("@ATTENTE@", _ATTENTE)))
        env = dict(os.environ, HOME=d, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software", XDG_RUNTIME_DIR=str(root / "runtime"),
                   XDG_CACHE_HOME=str(root / "cache"), XDG_CONFIG_HOME=str(root / "config"), XDG_DATA_HOME=str(root / "data"),
                   XDG_STATE_HOME=str(root / "state"), TMPDIR=d, PATH=str(b) + os.pathsep + os.environ["PATH"])
        env.pop("WAYLAND_DISPLAY", None)
        r = subprocess.run(["qs", "--no-color", "-p", str(q / "shell.qml")], env=env, text=True, capture_output=True, timeout=25)
        return r.returncode, r.stdout + r.stderr


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class SpotlightAudit(unittest.TestCase):
    """Audit du Spotlight : un vrai qs hors écran par point."""
    def _jouer(self, scenario):
        code, sortie = _lancer(*scenario)
        self.assertEqual(code, 0, sortie)
        for erreur in ("ReferenceError", "TypeError", "is not a type", "Unable to assign"):
            self.assertNotIn(erreur, sortie)

    def test_entree_en_attente_pas_rejouee_apres_fermeture(self):
        self._jouer(_SCEN_ENTREE)

    def test_selection_suit_sa_ligne_quand_le_calcul_arrive(self):
        self._jouer(_SCEN_SELECTION)

    def test_souris_immobile_ne_vole_pas_la_selection(self):
        self._jouer(_SCEN_SOURIS)
        src = (QML / "Recherche.qml").read_text()
        self.assertIn("onSurvol: p => r.survol(index, p)", src)
        self.assertIn("onValider: nouveau => r.valider(index, nouveau)", src)
        self.assertIn("onClicDroit: r.actionDock(index)", src)
        self.assertIn("ligne.survol(zoneLigne.mapToItem(null,", (QML / "LanceurLigne.qml").read_text())

    def test_reouverture_sans_restes(self):
        self._jouer(_SCEN_REOUVERTURE)

    def test_point_d_exclamation_et_arobase_ordinaires(self):
        self._jouer(_SCEN_SANS_IA)


class SpotlightSource(unittest.TestCase):
    """Lecture du source (pas besoin de Quickshell) : ce que le bilan (constats, sortie de systemctl) met à l'écran n'est
    jamais interprété comme du HTML, et aucune IA n'est appelée."""
    def test_lignes_en_texte_brut(self):
        src = (QML / "LanceurLigne.qml").read_text()
        for champ in ("text: ligne.modelData.titre", "text: ligne.modelData.sous"):
            i = src.index(champ)
            bloc = src[src.rindex("Texte {", 0, i):i + len(champ)]
            self.assertIn("textFormat: Text.PlainText", bloc, champ)
        src = (QML / "Recherche.qml").read_text()
        self.assertIn("textFormat: Text.PlainText", src[src.index("id: texteReponse"):][:900])

    def test_aucune_ia_appelee(self):
        for nom in ("Recherche.qml", "Diagnostic.qml"):
            src = (QML / nom).read_text()
            for programme in ("nc-ia", "nc-assistant", "nc-claude"):
                self.assertNotIn(programme, src, nom)

    def test_bornes_et_dock_fermes(self):
        src = (QML / "Recherche.qml").read_text()
        res = src[src.index("onResultatsChanged:"):]
        self.assertIn("if (sel >= resultats.length) sel = Math.max(0, resultats.length - 1)", res[:300])
        dock = src[src.index("id: modifDock"):]
        self.assertIn("if (!r.actif) return", dock[:dock.index("onExited")+200])
        eff = src[src.index("id: effacerRetourDock"):]
        self.assertIn("r.actif && r.retourDock", eff[:400])


if __name__ == "__main__":
    unittest.main()
