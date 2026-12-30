"""Le rayon des cartes configurables suit ILE_RAYON ; le bouton de réglages reste dans le coin de la page et cliquable."""
from tests import _isolation  # noqa: F401  (HOME, XDG_*, langue : avant tout le reste)
import shutil
import tempfile
import unittest
from pathlib import Path
import subprocess
from unittest.mock import patch

from tests import _ile_hors_ecran as H
from tests.test_ile_demarrage import lignes_en_erreur
from tests.test_rendu_ile import charger_outil

@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class Rendu(unittest.TestCase):
    def test_rayon_des_cartes_et_cible_reglages_dans_le_coin(self):
        outil = charger_outil()
        pilote = H.OUTILS + """
    function mesure(item) {
        if (item.cliquable !== undefined && item.appuiLong !== undefined) return item     // Module.qml
        for (var enfant of item.children) {
            var carte = mesure(enfant)
            if (carte) return carte
        }
        return null
    }
    Timer { interval: 1500; running: true; onTriggered: {
        var nom = vs.instances[0].modelData.name || "ecran-rendu"
        Etat.basculer(nom, true); Etat.aller("notifications"); Etat.notifsCompletes = true; controle.start()
    } }
    Timer { id: controle; interval: 2000; onTriggered: {
        var fen = vs.instances[0], fond = fen.ilot
        var bouton = trouver(fond, "nc-ile-reglages")
        var page = fond.children.find(c => c.contenu !== undefined && c.modelData === "notifications")
        if (!verifier(fen.ouverte && page && page.visible && bouton && bouton.visible, "page Notifications visible")) return
        var carte = mesure(page)
        if (!verifier(carte && carte.radius > 0, "carte arrondie par défaut")) return
        Reglages.valeurs = Object.assign({}, Reglages.valeurs, { ILE_RAYON: "carre" })
        verifier(carte.radius === 0, "carte carrée avec ILE_RAYON=carre")
        Reglages.valeurs = Object.assign({}, Reglages.valeurs, { ILE_RAYON: "rond" })
        verifier(carte.radius > 0, "carte arrondie avec ILE_RAYON=rond")
        verifier(fond.radius > (PetalePanneaux.actif ? 0 : 50) && fond.radius <= 16 / (1 - Math.SQRT1_2), "rayon rond borné")
        var p = bouton.mapToItem(fond, bouton.width, bouton.height), r = fond.radius
        var dx = Math.max(0, p.x - (fond.width - r)), dy = Math.max(0, p.y - (fond.height - r))
        // Au rayon borné, ce coin est juste sur l'arc : 0,01 px pour les arrondis du calcul
        verifier(p.x <= fond.width && p.y <= fond.height && Math.hypot(dx, dy) <= r + 0.01,
                 "coin extérieur de la cible dans le fond : " + p + ", à " + (Math.hypot(dx, dy) - r) + " px de l'arc")
        verifier(bouton.vue === "notifications" && bouton.section === "Notifications", "section choisie par nom de page")
        trouver(bouton, "bouton-reglages-zone").clicked(null)
        verifier(!fen.ouverte, "clic ferme la page"); fin.start()
    } }
    Timer { id: fin; interval: 300; onTriggered: { console.log("FINI"); Qt.quit() } }
"""
        # Sans thème dessiné (un nom inconnu), le fond de l'île suit ILE_RAYON ; un thème fourni garde le sien
        for style, forme in (("sans-theme", "pilule"), ("sans-theme", "encoche"), ("noctalia", "pilule")):
            with self.subTest(style=style, forme=forme), tempfile.TemporaryDirectory(prefix="nc-coins-") as d:
                root = Path(d)
                conf = root / "reglages.conf"
                conf.write_text("STYLE=" + style + "\nILE_FORME=" + forme + "\nEFFETS=aucun\n")
                with patch.object(outil, "PILOTE", pilote):
                    ile = outil.preparer(root, "page", conf, None)
                # Remplacer le lien de la copie, jamais le script réel de nc-reglages.
                faux = root / "home/.local/bin/nc-reglages"
                faux.unlink()
                faux.write_text('#!/bin/sh\nprintf "%s\\n" "$*" >> "' + str(root / "journal") + '"\n')
                faux.chmod(0o755)
                # Même option que rendu-ile.py : sans elle, certains qs (0.3.2 du COPR Fedora) filtrent console.log.
                resultat = subprocess.run(["qs", "--no-color", "--log-rules", "qml.debug=true", "-p", str(ile / "shell.qml")],
                                          env=outil.environnement(root, root / "inutile.png"),
                                          capture_output=True, text=True, timeout=15)
                sortie = resultat.stdout + resultat.stderr
                self.assertEqual(resultat.returncode, 0, sortie)
                self.assertEqual(lignes_en_erreur(sortie), [], sortie)
                self.assertIn("FINI", sortie)
                self.assertEqual([l for l in H.journal(root).splitlines() if l.startswith("fenetre ")],
                                 ["fenetre Notifications"])


if __name__ == "__main__":
    unittest.main()
