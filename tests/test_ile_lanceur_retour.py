"""Retour du lanceur (Super + R) vers la pilule, après Entrée ou Échap : l'île garde le fond et le filet du lanceur tant
que son contenu est encore visible, comme à l'ouverture, puis redevient transparente sous la capsule.
- Thèmes de l'atlas à capsule (Kanagawa, Dracula, Gruvbox, Catppuccin) : dès la fermeture, l'île se croyait déjà « ligne
  de l'atlas » au repos (ligneAtlas) et perdait son fond et son filet. Pendant deux à quatre images, le texte du lanceur et
  l'heure de la pilule se croisaient sur le bureau, sans fond (Kanagawa : fond à 46 % ; Dracula : texte sans aucun fond).
- Même chose quand le lanceur a été ouvert depuis une page ou une bannière (spotDepuisPilule faux) : le retour vers la
  pilule est le même.
- Le fond et le filet partent dès que le contenu du lanceur a disparu (etirementRecherche à 0), pas 120 ms plus tard quand
  le minuteur « repos » constate la fin du ressort. Sinon un fond opaque et un filet restaient sous la capsule (îlots
  séparés de Dracula « velours » et Catppuccin « confettis » remplis, cadre carré sur Gruvbox), aussi avec EFFETS=aucun.
- Le survol, l'appui sur la capsule et la loupe de la pilule (tous liés à ligneAtlas) ne sont pas coupés pendant le retour.
Entrée et Échap passent tous deux par Etat.fermer() : le test l'appelle directement.
Hors écran, dans une copie de l'île (outils/rendu-ile.py) ; aucune vraie session n'est touchée."""
from tests import _isolation  # noqa: F401  (HOME, XDG_*, langue : avant tout le reste)
from concurrent.futures import ThreadPoolExecutor
import importlib.util
import json
from pathlib import Path
import re
import shutil
import tempfile
import unittest

DEPOT = Path(__file__).resolve().parents[1]

# Pilote : le lanceur s'ouvre depuis la pilule, une page ou une bannière (« +minuteur » : un minuteur tourne, la pilule
# est le décompte de Compact, pas une capsule), puis se ferme. À chaque image rendue pendant l'ouverture et le retour :
# couleur du fond, filet, étirement, opacités de la capsule, de Compact et du contenu du lanceur, et ce qui dépend de
# ligneAtlas (survol, appui sur la capsule, loupe).
SCENARIO = """
    var f = vs.instances[0], i = f.ilot, r = { depart: "%(depart)s", retour: [], ouverture: [] }, actif = false, t0 = 0
    var depart = r.depart.split("+")[0], activite = r.depart.split("+")[1] || ""
    function plus(ms, fn) { Qt.createQmlObject('import QtQuick; Timer { interval: ' + ms + '; running: true }', racine).triggered.connect(fn) }
    var survol = null, appui = null
    for (var k = 0; k < i.resources.length; k++) {
        var o = String(i.resources[k])
        if (!survol && o.indexOf("QQuickHoverHandler") === 0) survol = i.resources[k]
        else if (!appui && o.indexOf("QQuickPointHandler") === 0) appui = i.resources[k]    // appuiCapsule : le premier
    }
    var loupe = i.children.find(x => x.montre !== undefined && x.atlas !== undefined && x.largeurRepos !== undefined)
    function chercher(item, ok) { if (ok(item)) return item; for (var n = 0; n < item.children.length; n++) { var x = chercher(item.children[n], ok); if (x) return x } return null }
    var ouvrant = false
    function noter() {
        if (!(ouvrant && f.recherche) && !(actif && i.retourSpot)) return
        // pilule du thème (Loader de la capsule : son objet a une hauteur de repos) et contenu du lanceur (Recherche.qml)
        var pilule = i.children.find(x => x.sourceComponent !== undefined && x.active && x.item && x.item.hauteurRepos !== undefined)
        var contenu = chercher(i, x => x.ongletsEnLigne !== undefined)
        var compact = i.children.find(x => x.terminalAtlas !== undefined && x.volumePetale !== undefined)
        var liste = ouvrant ? r.ouverture : r.retour
        liste.push({ t: Date.now() - t0, a: +i.color.a.toFixed(3), fond: String(i.color), bord: i.border.width, etir: +i.etirementRecherche.toFixed(3),
                        w: +i.width.toFixed(1), cible: i.cibleLargeur, ligne: f.ligneAtlas, capsule: f.capsuleActive && !f.ouverte,
                        survol: survol.enabled, appui: appui.enabled, loupe: loupe.atlas,
                        pilule: pilule ? +pilule.opacity.toFixed(3) : -1,
                        contenu: contenu && contenu.visible ? +contenu.opacity.toFixed(3) : 0,
                        compact: compact.visible ? +compact.opacity.toFixed(3) : -1, mode: compact.mode })
    }
    function notif(id) {
        return { id: id, synthetique: true, appName: "Messagerie", summary: "Rappel", body: "On se retrouve à 18 h ?",
                 image: "", appIcon: "", desktopEntry: "", urgency: 1, resident: false, hasInlineReply: false, hints: {}, actions: [] }
    }
    var fenetre = Qt.createQmlObject('import QtQuick; import QtQuick.Window; Item { property var w: Window.window }', i)
    // Une ligne par image rendue (rendu logiciel hors écran : synchrone, l'état lu ici est celui de l'image). Les signaux de
    // changement montreraient aussi des états intermédiaires d'un même tour (fond déjà mis à jour, filet pas encore).
    fenetre.w.frameSwapped.connect(noter)
    r.trouve = { survol: !!survol, appui: !!appui, loupe: !!loupe }
    if (activite === "minuteur") Etat.lancerMinuteur(5)
    if (depart === "page") ouvrirPage(nom, "presse")
    if (depart === "banniere") Notifs.montrer(notif("lanceur"))
    plus(700, function() { ouvrant = true; t0 = Date.now(); Etat.saisie = "fir"; Etat.chercher(nom); noter() })
    plus(1300, function() { ouvrant = false })
    // La bannière part pendant que le lanceur est ouvert : sinon la fermeture reviendrait à la bannière, pas à la pilule
    plus(1300, function() { Notifs.banniere = null })
    plus(2200, function() {
        r.ouvert = { propre: f.lanceurPropre, bannierePropre: PetalePanneaux.bannierePropre !== "", a: i.color.a, bord: i.border.width, recherche: f.recherche, depuisPilule: f.spotDepuisPilule }
        actif = true; t0 = Date.now()
        Etat.fermer()
        noter()
    })
    plus(3900, function() {
        actif = false
        var compact = i.children.find(x => x.terminalAtlas !== undefined && x.volumePetale !== undefined)
        r.repos = { a: +i.color.a.toFixed(3), fond: String(i.color), bord: i.border.width, ligne: f.ligneAtlas, survol: survol.enabled, appui: appui.enabled,
                    capsule: f.capsuleActive, compact: compact.visible ? compact.opacity : -1, mode: compact.mode,
                    w: Math.round(i.width), h: Math.round(i.height), cible: Math.round(i.cibleLargeur) }
        console.log("RETOUR " + JSON.stringify(r))
    })
"""

# nom -> (réglages, départ). ILE_SURVOL=ouvrir : l'appui sur la capsule n'est observé qu'avec ce réglage (sans souris, rien
# ne s'ouvre hors écran). Réglages d'animation de l'utilisateur (ILE_ANIM=doux, 150 %).
ANIM = "ILE_ANIM=doux\nILE_ANIM_VITESSE=150\n"
CAS = {
    "kanagawa": ("STYLE=kanagawa\n" + ANIM, "pilule"),
    "dracula": ("STYLE=dracula\n" + ANIM, "pilule"),
    "gruvbox": ("STYLE=gruvbox\n" + ANIM, "pilule"),
    "catppuccin": ("STYLE=catppuccin\n" + ANIM, "pilule"),
    "kanagawa-page": ("STYLE=kanagawa\nILE_PAGE_PRESSE=oui\n" + ANIM, "page"),
    "gruvbox-page": ("STYLE=gruvbox\nILE_PAGE_PRESSE=oui\n" + ANIM, "page"),
    "dracula-banniere": ("STYLE=dracula\n" + ANIM, "banniere"),
    "dracula-velours": ("STYLE=dracula\nILE_DRACULA_VARIANTE=velours\n" + ANIM, "pilule"),
    "catppuccin-confettis": ("STYLE=catppuccin\nILE_CATPPUCCIN_VARIANTE=confettis\n" + ANIM, "pilule"),
    "gruvbox-sans-effets": ("STYLE=gruvbox\nEFFETS=aucun\n", "pilule"),
    "dracula-velours-sans-effets": ("STYLE=dracula\nILE_DRACULA_VARIANTE=velours\nEFFETS=aucun\n", "pilule"),
    # Un minuteur tourne : la pilule est le décompte (Compact), pas la capsule de repos du thème
    "gruvbox-page-minuteur": ("STYLE=gruvbox\nILE_PAGE_PRESSE=oui\n" + ANIM, "page+minuteur"),
    "kanagawa-page-minuteur": ("STYLE=kanagawa\nILE_PAGE_PRESSE=oui\n" + ANIM, "page+minuteur"),
    "gruvbox-minuteur": ("STYLE=gruvbox\n" + ANIM, "pilule+minuteur"),
    "dracula-minuteur": ("STYLE=dracula\n" + ANIM, "pilule+minuteur"),
}
ACTIVITE = {nom for nom, (_, depart) in CAS.items() if "+" in depart}
SANS_EFFETS = {nom for nom, (conf, _) in CAS.items() if "EFFETS=aucun" in conf}


def charger_rendu():
    spec = importlib.util.spec_from_file_location("rendu_ile_lanceur_retour", DEPOT / "outils/rendu-ile.py")
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


def jouer(nom):
    conf_texte, depart = CAS[nom]
    m = charger_rendu()
    m.ACTIONS["fermee"] = SCENARIO % {"depart": depart}
    m.ATTENTE = 4200
    with tempfile.TemporaryDirectory(prefix="nct-lanceur-retour-") as d:
        conf = Path(d) / "reglages.conf"
        conf.write_text(conf_texte + "ILE_SURVOL=ouvrir\nILE_RESUME_REVEIL=non\n")
        png, journal = m.rendre("fermee", d, str(conf), None)
    t = re.search(r"RETOUR (\{.*\})", journal)
    return nom, (json.loads(t.group(1)) if png and t else None), journal


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class RetourDuLanceur(unittest.TestCase):
    resultats = {}
    journaux = {}

    @classmethod
    def setUpClass(cls):
        with ThreadPoolExecutor(max_workers=4) as ex:
            for nom, r, journal in ex.map(jouer, CAS):
                cls.resultats[nom], cls.journaux[nom] = r, journal

    def lire(self, nom):
        r = self.resultats[nom]
        self.assertIsNotNone(r, self.journaux[nom][-2000:])
        for erreur in ("ReferenceError", "TypeError", "Binding loop"):
            self.assertNotIn(erreur, self.journaux[nom])
        self.assertEqual(r["trouve"], {"survol": True, "appui": True, "loupe": True}, "pilote : poignées introuvables")
        self.assertTrue(r["ouvert"]["recherche"], "le lanceur ne s'est pas ouvert")
        if nom not in SANS_EFFETS:    # sans animation, l'île est déjà au format du lanceur quand spotDepuisPilule est lu
            # Notification du thème : dans sa propre couche, l'île garde la taille de la pilule et le lanceur en part
            pilule = r["depart"].startswith("pilule") or r["depart"] == "banniere" and r["ouvert"]["bannierePropre"]
            self.assertEqual(r["ouvert"]["depuisPilule"], pilule, r["ouvert"])
        self.assertTrue(r["retour"], "aucune image du retour notée")
        return r

    def test_fond_opaque_tant_que_le_lanceur_se_voit(self):
        for nom in CAS:
            if nom in SANS_EFFETS:
                continue
            with self.subTest(cas=nom):
                r = self.lire(nom)
                if r["ouvert"]["propre"]:    # lanceur du thème dans sa propre couche : il ne se pose pas sur le fond de l'île
                    continue
                self.assertEqual(r["ouvert"]["a"], 1, "fond du lanceur ouvert pas opaque : %s" % r["ouvert"])
                visibles = [e for e in r["retour"] if e["contenu"] > 0.01]
                self.assertTrue(visibles, "le contenu du lanceur ne s'est jamais vu pendant le retour : %s" % r["retour"])
                sans_fond = [e for e in visibles if e["a"] < 1 or e["bord"] < r["ouvert"]["bord"]]
                self.assertFalse(sans_fond, "l'île perd son fond ou son filet pendant que le lanceur s'efface : %s" % sans_fond[:4])

    def test_pilule_et_lanceur_se_croisent(self):
        """Depuis la pilule, une page ou une bannière, le retour est le même : la pilule (capsule du thème ou, pendant une
        activité, Compact) revient à mesure que le lanceur s'efface ; son heure ne se pose pas, pleine, sur le lanceur."""
        for nom in CAS:
            with self.subTest(cas=nom):
                r = self.lire(nom)
                ecarts = [e for e in r["retour"] if e["pilule"] >= 0 and abs(e["pilule"] - (1 - e["etir"])) > 0.01]
                ecarts += [e for e in r["retour"] if e["compact"] >= 0 and abs(e["compact"] - (1 - e["etir"])) > 0.01]
                self.assertFalse(ecarts, "pilule et lanceur ne se croisent pas : %s" % ecarts[:3])

    def test_activite_pas_remplacee_par_la_capsule_de_repos(self):
        """Minuteur en cours : la pilule est son décompte (Compact), pas une capsule. Ni à l'ouverture ni au retour du
        lanceur, la capsule de repos du thème (l'heure) ne prend sa place ; c'est le décompte qui revient."""
        for nom in sorted(ACTIVITE):
            with self.subTest(cas=nom):
                r = self.lire(nom)
                self.assertEqual((r["repos"]["mode"], r["repos"]["capsule"], r["repos"]["compact"]), ("minuteur", False, 1),
                                 "le décompte n'est pas la pilule au repos : %s" % r["repos"])
                self.assertTrue(r["ouverture"], "aucune image de l'ouverture notée")
                capsule = [("ouverture", e) for e in r["ouverture"] if e["pilule"] >= 0]
                capsule += [("retour", e) for e in r["retour"] if e["pilule"] >= 0]
                self.assertFalse(capsule, "capsule de repos à la place du décompte (%d images) : %s" % (len(capsule), capsule[:2]))
                cache = [e for e in r["retour"] if e["compact"] < 0]
                self.assertFalse(cache, "décompte caché pendant le retour (%d images) : %s" % (len(cache), cache[:2]))
                if r["depart"].startswith("pilule"):
                    cache = [e for e in r["ouverture"] if e["compact"] < 0 or abs(e["compact"] - (1 - e["etir"])) > 0.01]
                    self.assertFalse(cache, "le décompte ne s'efface pas avec l'ouverture du lanceur : %s" % cache[:2])

    def test_lanceur_efface_a_l_arrivee(self):
        """Pilule plus large que 65 % du lanceur (Gruvbox, Dracula) : le contenu du lanceur restait à 12-26 % sur la pilule
        revenue jusqu'au repos, puis s'effaçait sur le bureau. Il doit être parti quand l'île arrive à la taille de la pilule."""
        for nom in CAS:
            with self.subTest(cas=nom):
                r = self.lire(nom)
                arrives = [e for e in r["retour"] if abs(e["w"] - e["cible"]) < 0.5]
                self.assertTrue(arrives, "l'île n'est jamais arrivée à la taille de la pilule : %s" % r["retour"][-3:])
                reste = [e for e in arrives if e["contenu"] > 0.01]
                self.assertFalse(reste, "lanceur encore visible sur la pilule revenue : %s" % reste[:3])

    def test_ni_fond_ni_filet_sous_la_pilule_revenue(self):
        """Dès que le contenu du lanceur n'est plus dessiné (etirementRecherche à 0 ou presque), plus rien sous la capsule :
        ni fond ni filet, sans attendre que le minuteur « repos » constate la fin du ressort (120 ms de plus). Vers le
        décompte d'une activité : déjà le fond et le filet de la pilule au repos."""
        for nom in CAS:
            with self.subTest(cas=nom):
                r = self.lire(nom)
                revenus = [e for e in r["retour"] if e["contenu"] <= 0.01]
                self.assertTrue(revenus, "le contenu du lanceur ne disparaît jamais : %s" % r["retour"][-3:])
                if nom in ACTIVITE:
                    reste = [e for e in revenus if (e["fond"], e["bord"]) != (r["repos"]["fond"], r["repos"]["bord"])]
                else:
                    reste = [e for e in revenus if e["a"] > 0 or e["bord"] > 0]
                self.assertFalse(reste, "fond ou filet encore sous la pilule revenue (%d relevés, jusqu'à %d ms) : %s"
                                 % (len(reste), max((e["t"] for e in reste), default=0), reste[:3]))

    def test_survol_et_appui_pas_coupes_pendant_le_retour(self):
        """Comme sur main : ligneAtlas suit « fermée et capsule active » ; le survol reste actif pendant tout le retour ;
        l'appui sur la capsule et la loupe de l'atlas suivent ligneAtlas (vers le décompte d'une activité : ni l'un ni l'autre)."""
        for nom in CAS:
            with self.subTest(cas=nom):
                r = self.lire(nom)
                coupes = [e for e in r["retour"] if not e["survol"]
                          or not (e["ligne"] == e["capsule"] == e["appui"] == e["loupe"])]
                self.assertFalse(coupes, "survol, appui ou loupe coupés pendant le retour (jusqu'à %d ms) : %s"
                                 % (max((e["t"] for e in coupes), default=0), coupes[:3]))

    def test_pilule_transparente_une_fois_revenue(self):
        for nom in CAS:
            with self.subTest(cas=nom):
                r = self.lire(nom)
                if nom in ACTIVITE:    # décompte de Compact : ni capsule ni ligne de l'atlas, survol seul (comme sur main)
                    self.assertEqual((r["repos"]["ligne"], r["repos"]["survol"], r["repos"]["appui"]), (False, True, False), r["repos"])
                    self.assertEqual(r["repos"]["w"], r["repos"]["cible"], r["repos"])
                    continue
                self.assertTrue(r["repos"]["ligne"], "la pilule n'est pas redevenue la ligne de l'atlas : %s" % r["repos"])
                self.assertEqual(r["repos"]["a"], 0, "fond de l'île resté sous la capsule au repos : %s" % r["repos"])
                self.assertEqual(r["repos"]["bord"], 0, "filet resté sous la capsule au repos : %s" % r["repos"])
                self.assertTrue(r["repos"]["survol"] and r["repos"]["appui"], r["repos"])
                self.assertEqual(r["repos"]["w"], r["repos"]["cible"], r["repos"])


if __name__ == "__main__":
    unittest.main()
