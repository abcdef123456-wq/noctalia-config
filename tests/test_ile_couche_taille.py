"""Taille de la couche de l'île : chaque image est dessinée à la hauteur demandée à Hyprland.

Défaut filmé (2560 x 1600, échelle 1,6, 165 Hz) : environ 0,27 s après Entrée dans le lanceur, la pilule revenue
disparaissait une image ; il restait en haut de l'écran une bande de 2 à 3 pixels, la pilule écrasée dans le rapport
56/1000. La surface repassait de 1000 points (plein écran pendant la recherche et le retour) à 56.

Mécanisme, lu dans les sources :
- Quickshell (src/wayland/wlr_layershell) : WlrLayershell::trySetHeight ne redimensionne pas la fenêtre Qt ; la taille
  part en set_size au polish de l'image suivante (onPolished -> LayerSurface::commit), et la fenêtre ne prend la
  nouvelle taille qu'à la réponse du compositeur (zwlr_layer_surface_v1_configure -> resizeFromApplyConfigure).
  L'image envoyée avec set_size a donc encore l'ancienne hauteur.
- Hyprland (CLayerSurface::onCommit -> arrangeLayerArray) : la boîte de la couche prend la taille demandée dès ce
  commit ; renderLayer dessine la surface principale dans cette boîte (CSurfacePassElement::getTexBox), quelle que
  soit la taille du tampon : 1000 points de haut dessinés sur 56.

Ile.qml redimensionne donc la fenêtre Qt dans le même tour que la demande. Hors écran, la fenêtre de Quickshell
(FloatingWindow) suit d'elle-même implicitHeight : le test met à la place une couche factice qui fait comme
WlrLayershell (une image demandée tout de suite, la fenêtre redimensionnée seulement à la réponse). Il vérifie, à chaque image rendue (frameSwapped), que la fenêtre a la
hauteur demandée à ce moment-là : lanceur ouvert depuis la pilule, saisie et vraie touche Entrée (appli lancée par un
faux nc-apps), puis une page ouverte et refermée.

Ce que le test ne prouve pas : qu'aucune image écrasée ne reste sur le vrai écran. Il n'y a ni compositeur ni
Wayland hors écran ; seul un film du vrai écran le montre.
Hors écran, dans une copie de l'île ; aucune vraie session n'est touchée."""
from tests import _isolation  # noqa: F401  (HOME, XDG_*, langue : avant tout le reste)
from concurrent.futures import ThreadPoolExecutor
import importlib.util
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

DEPOT = Path(__file__).resolve().parents[1]
QML = DEPOT / "home/.config/quickshell/nc-ile"

# Couche factice : implicitHeight est une propriété QML ordinaire, la fenêtre Qt ne la suit pas d'elle-même ; elle
# demande une image tout de suite et ne prend la taille que 25 ms plus tard (réponse du compositeur)
COUCHE = """import QtQuick
import Quickshell
FloatingWindow {
    id: couche
    // Comme WlrLayershell : implicitHeight ne redimensionne pas la fenêtre. La demande part avec l'image suivante
    // (polish, d'où update()), et la fenêtre ne prend la taille qu'à la réponse du compositeur, un peu plus tard.
    property int implicitHeight: 0
    onImplicitHeightChanged: {
        const w = contentItem.Window.window
        if (w) { w.update(); reponse.restart() }
    }
    Timer {
        id: reponse
        interval: 25
        onTriggered: { const w = couche.contentItem.Window.window; if (w) w.height = couche.implicitHeight }
    }
}
"""

SHELL = """import QtQuick
import QtTest
import Quickshell
ShellRoot {
    id: test
    property var images: []
    property var demandes: []
    property string phase: "repos"
    property var fenetre: null
    Ile {
        id: fen
        visible: true
        modelData: ({ name: "TEST", width: 1600, height: 1000 })
    }
    TestCase { id: clavier; when: false }
    function noter() {
        images.push({ phase: phase, fenetre: fenetre.height, demande: fen.implicitHeight, recherche: fen.recherche })
    }
    function plus(ms, fn) { Qt.createQmlObject('import QtQuick; Timer { interval: ' + ms + '; running: true }', test).triggered.connect(fn) }
    Component.onCompleted: {
        plus(900, function() {
            fenetre = fen.contentItem.Window.window
            // Première réponse du compositeur : la fenêtre prend la taille de départ de la couche
            fenetre.height = fen.implicitHeight
            fenetre.frameSwapped.connect(noter)
            fen.implicitHeightChanged.connect(function() { demandes.push({ phase: phase, demande: fen.implicitHeight }) })
            fenetre.requestActivate()
            phase = "lanceur"
            Etat.chercher("TEST")
        })
        plus(1500, function() { clavier.keyClick(Qt.Key_F); clavier.keyClick(Qt.Key_I); clavier.keyClick(Qt.Key_R) })
        plus(2300, function() { phase = "entree"; clavier.keyClick(Qt.Key_Return) })
        plus(4000, function() { phase = "page"; Etat.basculer("TEST", false) })
        plus(5000, function() { phase = "fermeture"; Etat.fermer() })
        plus(6600, function() {
            console.log("COUCHE " + JSON.stringify({ images: images, demandes: demandes, fin: { recherche: fen.recherche, ouverte: fen.ouverte,
                                                                             demande: fen.implicitHeight, fenetre: fenetre.height } }))
            Qt.quit()
        })
    }
}
"""

# nom -> réglages (thème de l'utilisateur filmé ; un thème de l'atlas ; sans animation)
CAS = {
    "noctalia": "STYLE=noctalia\nILE_COULEURS=fond\nILE_ANIM_VITESSE=150\n",
    "kanagawa": "STYLE=kanagawa\nILE_ANIM=doux\nILE_ANIM_VITESSE=150\n",
    "sans-effets": "STYLE=noctalia\nEFFETS=aucun\n",
}


def charger_rendu():
    spec = importlib.util.spec_from_file_location("rendu_ile_couche_taille", DEPOT / "outils/rendu-ile.py")
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


def jouer(nom):
    m = charger_rendu()
    with tempfile.TemporaryDirectory(prefix="nct-couche-taille-") as d:
        root = Path(d)
        for sous in ("run", "home/.config/nc", "cache", "state", "data", "config", "tmp"):
            (root / sous).mkdir(mode=0o700, parents=True, exist_ok=True)
        bin_ = root / "home/.local/bin"
        bin_.mkdir(parents=True)
        faux = dict(m.FAUX)
        # nc-apps : liste de rendu-ile, et note le lancement (jamais une vraie appli) ; hyprctl : jamais le vrai
        faux["nc-apps"] = m.FAUX_APPS.replace("exit 0", 'echo "nc-apps $*" >> "%s/journal"\nexit 0' % root)
        faux["hyprctl"] = '#!/bin/sh\necho "hyprctl $*" >> "%s/journal"\nexit 1\n' % root
        for n, texte in faux.items():
            (bin_ / n).write_text(texte)
            (bin_ / n).chmod(0o755)
        ile = root / "ile"
        shutil.copytree(str(QML), str(ile))
        for f in ile.glob("*.qml"):
            t = f.read_text()
            if "PanelWindow {" in t:
                t = m.sans_couche(t)
                if f.name == "Ile.qml":
                    t = t.replace("FloatingWindow {", "CoucheFactice {", 1)
                f.write_text(t)
        (ile / "CoucheFactice.qml").write_text(COUCHE)
        (ile / "test_shell.qml").write_text(SHELL)
        (root / "home/.config/nc/reglages.conf").write_text(CAS[nom] + "ILE_RESUME_REVEIL=non\nILE_PAGE_SYSTEME=oui\n")
        env = {k: v for k, v in os.environ.items() if k in ("PATH", "LANG", "LC_ALL")}
        env.update(HOME=str(root / "home"), XDG_CONFIG_HOME=str(root / "config"), XDG_DATA_HOME=str(root / "data"),
                   XDG_CACHE_HOME=str(root / "cache"), XDG_STATE_HOME=str(root / "state"), XDG_RUNTIME_DIR=str(root / "run"),
                   TMPDIR=str(root / "tmp"), QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software", NC_LANGUE="fr",
                   DBUS_SESSION_BUS_ADDRESS="unix:path=" + str(root / "run/pas-de-bus"),
                   DBUS_SYSTEM_BUS_ADDRESS="unix:path=" + str(root / "run/pas-de-bus-systeme"))
        env["PATH"] = str(bin_) + os.pathsep + env.get("PATH", os.defpath)
        r = subprocess.run(["qs", "--no-color", "-p", str(ile / "test_shell.qml")], env=env, capture_output=True, text=True,
                           timeout=40, stdin=subprocess.DEVNULL)
        journal = r.stdout + r.stderr
        lances = (root / "journal").read_text() if (root / "journal").exists() else ""
    t = re.search(r"COUCHE (\{.*\})", journal)
    return nom, (json.loads(t.group(1)) if t else None), journal, lances


@unittest.skipUnless(shutil.which("qs"), "Quickshell (qs) absent")
class TailleDeLaCouche(unittest.TestCase):
    resultats = {}

    @classmethod
    def setUpClass(cls):
        with ThreadPoolExecutor(max_workers=3) as ex:
            for nom, r, journal, lances in ex.map(jouer, CAS):
                cls.resultats[nom] = (r, journal, lances)

    def lire(self, nom):
        r, journal, lances = self.resultats[nom]
        self.assertIsNotNone(r, journal[-3000:])
        for erreur in ("ReferenceError", "TypeError", "Binding loop", "Cannot assign"):
            self.assertNotIn(erreur, journal)
        return r, lances

    def test_parcours_complet(self):
        """Le pilote fait bien le geste filmé : lanceur ouvert, appli lancée par Entrée, retour, page, fermeture."""
        for nom in CAS:
            with self.subTest(cas=nom):
                r, lances = self.lire(nom)
                self.assertIn("nc-apps launch firefox.desktop", lances, "Entrée n'a pas lancé l'appli : %s" % lances)
                demandes = {p: [d["demande"] for d in r["demandes"] if d["phase"] == p] for p in ("lanceur", "entree", "page", "fermeture")}
                self.assertIn(1000, demandes["lanceur"], "le lanceur n'a pas passé la couche en plein écran : %s" % demandes)
                self.assertIn(700, demandes["page"], "la page n'a pas agrandi la couche : %s" % demandes)
                self.assertEqual(r["fin"], {"recherche": False, "ouverte": False, "demande": 56, "fenetre": 56}, r["fin"])
                self.assertEqual(demandes["entree"][-1:], [56], "la couche n'est pas revenue à 56 après Entrée : %s" % demandes)
                self.assertEqual(demandes["fermeture"][-1:], [56], "la couche n'est pas revenue à 56 après la page : %s" % demandes)

    def test_chaque_image_a_la_hauteur_demandee(self):
        """À chaque image, la fenêtre a la hauteur demandée à Hyprland dans cette image : sinon Hyprland dessine l'image
        de l'ancienne hauteur dans la nouvelle boîte (pilule écrasée à 56/1000 après le lanceur)."""
        for nom in CAS:
            with self.subTest(cas=nom):
                r, _ = self.lire(nom)
                self.assertTrue(any(i["phase"] == "entree" and i["demande"] == 56 for i in r["images"]),
                                "aucune image notée après le retour de la couche à 56 : %s" % r["images"][-6:])
                fausses = [i for i in r["images"] if i["fenetre"] != i["demande"]]
                self.assertFalse(fausses, "%d image(s) dessinée(s) à une autre hauteur que celle demandée : %s"
                                 % (len(fausses), fausses[:4]))


if __name__ == "__main__":
    unittest.main()
