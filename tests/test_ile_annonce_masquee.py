"""Une carte persistante ne consomme pas l'annonce d'un téléchargement : vrais Etat, Ile et Compact hors écran."""
from pathlib import Path
import os
import shutil
import tempfile
import unittest

from tests import _ile_hors_ecran as H, _isolation
from tests.test_ile_demarrage import lignes_en_erreur
from tests.test_rendu_ile import charger_outil


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class AnnonceMasquee(unittest.TestCase):
    def test_session_jarvis_garde_la_fin_puis_rend_le_nom_et_le_bouton_cloud(self):
        rendu = charger_outil()
        with tempfile.TemporaryDirectory(prefix="nc-carte-tel-") as d:
            racine = Path(d)
            ile = rendu.preparer(racine, "fermee", None, None)
            # Aucun programme du poste : les vrais QML lisent uniquement les fichiers du HOME temporaire.
            for programme in (racine / "home/.local/bin").iterdir():
                if programme.is_symlink():
                    programme.unlink()
                    programme.write_text("#!/bin/sh\nexit 0\n")
                    programme.chmod(0o755)
            (racine / "bin").mkdir()
            H.faux(racine, "systemd-inhibit")
            dossier = racine / "home/Telechargements"
            dossier.mkdir()
            (dossier / "doc.pdf.part").write_text("contenu")
            H.faux(racine, "xdg-user-dir", 'echo "%s"' % dossier)
            H.faux(racine, "inotifywait", 'sleep 1; mv "{0}/doc.pdf.part" "{0}/doc.pdf"; '
                   'echo doc.pdf.part; exec sleep 25'.format(dossier))
            (racine / "home/.config/nc/reglages.conf").write_text("LANGUE=fr\nCLOUD_JARVIS=oui\nSTYLE=noctalia\n")
            appareil = racine / "state/nc-cloud"
            appareil.mkdir()
            (appareil / "appareil.json").write_text("{}")
            (ile / "shell.qml").write_text(H.ENTETE + "import QtTest\nShellRoot {\n"
                + H.OUTILS + """
    id: racine
    Variants { id: variantes; model: Quickshell.screens; Ile {} }
    TestCase { id: souris; name: "AnnonceMasquee"; when: false }
    property var fenetre: null
    property var compact: null
    property int etape: 0
    property double depuis: 0
    property bool captureCarte: false
    property bool captureAnnonce: false
    function session() {
        Noeud.lireSession(JSON.stringify({ expire: Date.now() / 1000 + 120, reste_actions: 20 }))
    }
    function lisible(item) {
        for (var courant = item; courant; courant = courant.parent) {
            if (!courant.visible || courant.opacity < 0.99) return false
        }
        return true
    }
    function texteVisible(item, texte) {
        if (item.text === texte && lisible(item)) return item
        for (var i = 0; i < item.children.length; i++) {
            var trouve = texteVisible(item.children[i], texte)
            if (trouve) return trouve
        }
        return null
    }
    function arreterSession() {
        var bouton = trouver(fenetre.ilot, "nc-session-arreter")
        verifier(bouton && lisible(bouton), "vrai bouton de la session visible")
        souris.mouseClick(bouton, bouton.width / 2, bouton.height / 2)
        verifier(Noeud.session === null, "la carte se ferme par son vrai bouton")
    }
    Timer {
        interval: 50; running: true; repeat: true
        onTriggered: {
            if (etape === 0) {
                if (!variantes.instances.length || !CloudEtat.associe || !CloudEtat.actif) return
                fenetre = variantes.instances[0]
                for (var i = 0; i < fenetre.ilot.children.length; i++) {
                    var enfant = fenetre.ilot.children[i]
                    if (enfant.largeur !== undefined && enfant.actif !== undefined) compact = enfant
                }
                if (!compact || Etat.telechargements.length !== 1) return
                session(); depuis = Date.now(); etape = 1
            } else if (etape === 1) {
                if (Date.now() - depuis < 11000) return
                verifier(fenetre.enCarte && fenetre.sessionNoeud && Etat.ecranOuvert === "", "carte persistante, île fermée")
                verifier(compact.opacity === 0 && !texteVisible(fenetre.ilot, "doc.pdf"), "Compact réellement masqué par Ile.qml")
                verifier(Etat.finsTel.length === 1 && Etat.finsTel[0] === "doc.pdf", "la tête attend plus de huit secondes sous la carte")
                verifier(Etat.activiteType !== "telechargement-fini", "aucune durée d'annonce consommée sous la carte")
                etape = -1
                fenetre.cible.grabToImage(function(image) {
                    captureCarte = image.saveToFile(Quickshell.env("NCR_CARTE"))
                    arreterSession(); depuis = Date.now(); etape = 2
                })
            } else if (etape === 2 || etape === 4) {
                var nom = texteVisible(fenetre.ilot, "doc.pdf")
                var boutonCloud = trouver(compact, "nc-cloud-envoyer-telechargement")
                if (!nom || !boutonCloud || !lisible(boutonCloud)) {
                    verifier(Date.now() - depuis < 2500,
                             "la capsule du thème doit céder la place à l’annonce après la carte (capsule : "
                             + fenetre.capsuleActive + ", tête : " + Etat.finsTel[0] + ")")
                    return
                }
                verifier(compact.mode === "telechargement-fini", "annonce réapparue dans le vrai Compact")
                var point = boutonCloud.mapToItem(fenetre.ilot, boutonCloud.width / 2, boutonCloud.height / 2)
                verifier(point.x >= 0 && point.x < fenetre.ilot.width && point.y >= 0 && point.y < fenetre.ilot.height,
                         "bouton cloud non rogné par l'île")
                if (etape === 2) {
                    souris.mouseClick(fenetre.ilot, point.x, point.y)
                    verifier(CloudEtat.recus.length === 1 && CloudEtat.recus[0] === Etat.dossierTel + "/doc.pdf", "vrai clic cloud sur le fichier attendu")
                    session(); depuis = Date.now(); etape = 3
                } else {
                    fenetre.cible.grabToImage(function(image) {
                        captureAnnonce = image.saveToFile(Quickshell.env("NCR_ANNONCE"))
                    })
                    depuis = Date.now(); etape = 5
                }
            } else if (etape === 3) {
                if (Date.now() - depuis < 300) return
                verifier(compact.opacity === 0 && Etat.activiteType !== "telechargement-fini", "une carte interrompt aussi une annonce commencée")
                verifier(Etat.finsTel.length === 1, "une interruption ne retire pas la tête")
                arreterSession(); depuis = Date.now(); etape = 4
            } else if (etape === 5) {
                if (Etat.activiteType === "telechargement-fini") return
                verifier(Date.now() - depuis >= 7700, "huit secondes rendues après interruption")
                verifier(Etat.finsTel.length === 0, "retrait seulement après affichage")
                verifier(captureCarte && captureAnnonce, "captures des deux surfaces rendues")
                console.log("SURFACE : carte persistante, nom réapparu, vrai bouton cloud cliqué, annonce complète")
                console.log("FINI"); Qt.exit(0)
            }
        }
    }
    Timer { interval: 24000; running: true; onTriggered: { console.error("ECHEC : délai de la carte persistante"); Qt.exit(3) } }
}
""")
            environnement = rendu.environnement(racine, racine / "inutilise.png")
            environnement.update(PATH=str(racine / "bin") + os.pathsep + os.environ["PATH"],
                                 NCR_CARTE=str(racine / "carte.png"), NCR_ANNONCE=str(racine / "annonce.png"))
            resultat = _isolation.executer_sans_orphelin(
                ["qs", "--no-color", "-p", str(ile / "shell.qml")], 28, env=environnement)
            sortie = resultat.stdout + resultat.stderr
            self.assertEqual(resultat.returncode, 0, sortie)
            self.assertEqual(lignes_en_erreur(sortie), [], sortie)
            self.assertNotIn("ECHEC", sortie, sortie)
            self.assertIn("FINI", sortie, sortie)
            carte = rendu.lire_png(racine / "carte.png")
            annonce = rendu.lire_png(racine / "annonce.png")
            self.assertNotEqual(carte[3], annonce[3], "la carte et l'annonce produisent deux surfaces différentes")


if __name__ == "__main__":
    unittest.main()
