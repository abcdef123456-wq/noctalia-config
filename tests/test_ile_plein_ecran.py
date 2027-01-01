"""Fenêtre en plein écran : l'île devient une petite pilule (heure, batterie), revient sous la souris et le temps d'une annonce,
et s'efface quand l'appli s'est mise elle-même en plein écran (vidéo, jeu). Vraie Ile.qml hors écran ; seuls les bureaux
d'Hyprland sont faux."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

from tests import _ile_hors_ecran as H, _isolation  # noqa: F401
from tests.test_rendu_ile import charger_outil

BUREAUX = """pragma Singleton
import QtQuick
QtObject {
    property var etat: [0, 0]          // plein écran vu par Hyprland, puis demandé par l'appli
    property var vrai: null            // changement qu'Hyprland n'annonce pas : connu seulement en relisant les fenêtres
    function refreshToplevels() { if (vrai) etat = vrai }
    readonly property var bureau: ({ hasFullscreen: etat[0] > 0, toplevels: { values: [{ lastIpcObject: {} }, { lastIpcObject: { fullscreen: etat[0], fullscreenClient: etat[1] } }] } })
    readonly property var monitors: ({ values: [{ name: "ecran-rendu", activeWorkspace: bureau }] })
}
"""

SCENARIO = H.ENTETE + "import QtTest\nShellRoot {\n" + H.OUTILS + r"""
    id: test
    readonly property bool enBas: BAS
    property var fen: variantes.instances[0] ?? null
    property var petite: null
    property var zone: null
    property var ile: null
    property bool suivie: false
    property int etape: 0
    property double depuis: Date.now()
    Variants { id: variantes; model: Quickshell.screens; Ile {} }
    TestEvent { id: souris }
    function suite() { etape++; depuis = Date.now() }
    function pointer(x, y) { souris.mouseMove(fen.cible, x, enBas ? fen.cible.height - 1 - y : y, 0, Qt.NoButton, Qt.NoModifier) }
    function pilule() { return ile.opacity === 1 && petite.opacity === 0 && !fen.petite }
    function reduite() { return ile.opacity === 0 && petite.opacity === 1 && fen.petite }
    readonly property var notif: ({ id: "essai", synthetique: true, appName: "Messagerie", summary: "Camille", body: "À 18 h ?", image: "", appIcon: "",
                                    desktopEntry: "", urgency: 1, actions: [], resident: false, hasInlineReply: false, hints: {} })
    // Chaque étape : ce qu'on attend (2,5 s au plus), puis ce qu'on fait
    readonly property var etapes: [
        [() => Etat.pret && pilule() && ile.auRepos && !zone.visible, "pilule ordinaire sans plein écran", () => Bureaux.etat = [1, 0]],
        [() => Date.now() - depuis > 400 && pilule(), "une fenêtre agrandie ne cache rien : rien ne change", () => Bureaux.etat = [2, 0]],
        [() => reduite(), "Super + F : la petite île", () => {
            const t = textes(petite)
            verifier(t.indexOf(Etat.heure) >= 0, "l'heure : " + t)
            verifier(petite.width < 150 && petite.width < ile.width && petite.height === 24, "petite : " + petite.width + " × " + petite.height)
            verifier(Math.abs(zone.width - petite.width) < 1 && zone.height <= 28 && (enBas ? zone.y + zone.height === fen.cible.height : zone.y === 0),
                     "les clics autour vont à la fenêtre : " + [zone.x, zone.y, zone.width, zone.height])
            verifier(!ile.auRepos, "un lanceur ne part pas d'une pilule cachée")
            Etat.activite("volume", 700)
        }],
        [() => pilule(), "une réaction rend la pilule", () => {}],
        [() => reduite(), "puis elle redevient petite", () => { Etat.finsTel = ["doc.pdf"]; Etat.annoncerFinTel() }],
        [() => Etat.activiteType === "telechargement-fini" && pilule(), "la fin d'un téléchargement s'annonce", () => {}],
        [() => Date.now() - depuis > 600 && Etat.activiteType === "telechargement-fini" && pilule(), "et reste affichée", () => { Etat.finsTel = []; Etat.activiteType = "" }],
        [() => reduite(), "petite après l'annonce", () => Notifs.montrer(notif)],
        [() => Date.now() - depuis > 500 && !fen.petite && petite.opacity === 0, "une notification s'affiche en entier", () => Notifs.banniere = null],
        [() => reduite(), "petite après la notification", () => pointer(fen.cible.width / 2, 10)],
        [() => pilule(), "la souris dessus rend la pilule", () => pointer(fen.cible.width / 2, 0)],
        [() => Date.now() - depuis > 900 && pilule(), "souris tout au bord : elle reste", () => pointer((fen.cible.width + ile.width) / 2 + 40, 20)],
        [() => Date.now() - depuis > 900 && pilule(), "souris sur la bulle d'à côté (musique, minuteur) : elle reste", () => pointer(20, 300)],
        [() => reduite(), "la souris partie, elle redevient petite", () => Bureaux.vrai = [2, 2]],
        [() => petite.visible === false && ile.opacity === 0 && zone.height <= 2, "vidéo lancée sous Super + F, sans annonce d'Hyprland : plus rien à l'écran", () => pointer(fen.cible.width / 2, 0)],
        [() => pilule(), "vidéo : la souris en haut rend la pilule", () => {}],
        [() => Date.now() - depuis > 900 && pilule(), "sans clignoter", () => pointer(20, 300)],
        [() => ile.opacity === 0 && !petite.visible, "vidéo : elle repart", () => Partage.indicateur = true],
        [() => petite.visible && petite.temoin && textes(petite) === "", "écran partagé pendant une vidéo : le point reste, seul", () => { Partage.indicateur = false; Bureaux.vrai = null; Bureaux.etat = [2, 0] }],
        [() => reduite(), "fin de la vidéo : petite", () => pointer(fen.cible.width / 2, 10)],
        [() => pilule(), "souris dessus", () => Bureaux.etat = [0, 0]],
        [() => pilule() && !zone.visible, "plein écran quitté sous la souris", () => pointer(20, 300)],
        [() => Date.now() - depuis > 900, "souris partie", () => Bureaux.etat = [2, 0]],
        [() => reduite(), "le plein écran suivant la réduit de nouveau", () => Bureaux.etat = [0, 0]],
        [() => pilule() && !zone.visible, "fin du plein écran", () => { console.log("FINI"); Qt.exit(0) }]
    ]
    function textes(item) { var l = []; (function f(x) { if (!x.visible) return; if (typeof x.text === "string") l.push(x.text); for (var i = 0; i < x.children.length; i++) f(x.children[i]) })(item); return l.join(" | ") }
    Timer { interval: 40; running: true; repeat: true; onTriggered: {
        if (!fen) return
        petite = petite || trouver(fen.cible, "nc-ile-petite"); zone = zone || trouver(fen.cible, "nc-ile-petite-zone"); ile = ile || trouver(fen.cible, "nc-ile-fond-compact")
        if (!verifier(petite && zone && ile, "petite île absente")) return
        if (!suivie) {
            suivie = true
            // La zone des clics d'Hyprland ne suit pas l'échelle : elle est relue quand cette zone part, l'île doit être à sa taille
            zone.visibleChanged.connect(() => Qt.callLater(() => verifier(zone.visible || ile.scale === 1, "zone des clics relue trop tôt : " + ile.scale)))
        }
        if (!verifier(ile.opacity === 0 || petite.opacity === 0, "deux heures l'une sur l'autre")) return
        const e = etapes[etape]
        if (e[0]()) { suite(); e[2]() }
        else if (Date.now() - depuis > (etape ? 3500 : 6000)) verifier(false, "étape " + etape + " (" + e[1] + ") : " + JSON.stringify([ile.opacity, petite.opacity, petite.visible, fen.petite, zone.height, Etat.activiteType]))
    } }
}
"""


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class PleinEcran(unittest.TestCase):
    def jouer(self, style):
        rendu = charger_outil()
        with tempfile.TemporaryDirectory(prefix="nc-plein-") as d:
            racine = Path(d)
            ile = rendu.preparer(racine, "fermee", None, None)
            (racine / "home/.config/nc/reglages.conf").write_text("LANGUE=fr\nSTYLE=%s\n" % style)
            f = ile / "Ile.qml"
            t = f.read_text()
            self.assertTrue("Hyprland.monitors." in t, "l'île ne regarde pas le bureau de son écran")
            f.write_text(t.replace("Hyprland.monitors.", "Bureaux.monitors.")
                         .replace("Hyprland.refreshToplevels()", "Bureaux.refreshToplevels()"))
            (ile / "Bureaux.qml").write_text(BUREAUX)
            (ile / "shell.qml").write_text(SCENARIO.replace("BAS", "true" if style in ("nord", "synthwave") else "false", 1))
            r = _isolation.executer_sans_orphelin(["qs", "--no-color", "-p", str(ile / "shell.qml")], 40,
                                                  env=rendu.environnement(racine, racine / "inutile.png"))
            sortie = r.stdout + r.stderr
            self.assertIn("FINI", sortie, sortie[-3000:])
            for erreur in ("ReferenceError", "TypeError", "Binding loop"):
                self.assertNotIn(erreur, sortie)

    def test_pilule_d_une_piece(self):
        self.jouer("apple")

    def test_survol_sans_loupe(self):
        self.jouer("sakura")

    def test_ile_en_bas(self):
        self.jouer("nord")

    def test_theme_de_base(self):
        self.jouer("noctalia")


if __name__ == "__main__":
    unittest.main()
