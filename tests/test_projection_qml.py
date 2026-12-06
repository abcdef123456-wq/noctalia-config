"""Le panneau de projection réel dans Quickshell hors écran, avec un nc-ecrans de test."""
import json
import re
import shutil
import tempfile
import unittest

from tests import _ile_hors_ecran as H


SHELL = """
ShellRoot {
    Projection { id: panneau }
    property int etape: 0

    function trouverVisible(item, predicate) {
        if (!item.visible) return null
        if (predicate(item)) return item
        for (const enfant of item.children) {
            const trouve = trouverVisible(enfant, predicate)
            if (trouve) return trouve
        }
        return null
    }
    function bouton(nom) {
        return trouverVisible(panneau.contentItem, item => item.Accessible.name === nom && item.clic)
    }
    function affiche(texte) {
        return trouverVisible(panneau.contentItem, item => item.text === texte) !== null
    }
    function fini() { console.log("FINI"); Qt.exit(0) }

    Timer { interval: 5000; running: true; onTriggered: { console.error("ECHEC délai à l’étape " + etape); Qt.exit(3) } }
    Timer { interval: 25; running: true; repeat: true; onTriggered: {
        @SCENARIO@
    } }
}
"""


def etat(profil):
    donnees = {"externes": [], "mode": "pc", "profils": [{"nom": profil, "disponible": False, "ambigu": False}]}
    return "printf '%s\\n' '" + json.dumps(donnees) + "'"


@unittest.skipUnless(shutil.which("qs"), "Quickshell requis")
class ProjectionHorsEcran(unittest.TestCase):
    def lancer(self, scenario, commande=None):
        with tempfile.TemporaryDirectory(prefix="nc-projection-qml-") as d:
            root = H.preparer(d, ("Projection", "Couleurs", "Texte"), etat="property bool projection: true")
            # Hors Wayland, seule la surface change : tout le contenu et les Process sont ceux du panneau.
            fichier = root / "Projection.qml"
            source = fichier.read_text().replace("PanelWindow {", "FloatingWindow {\n    implicitWidth: 800\n    implicitHeight: 700", 1)
            fichier.write_text(re.sub(r"^    (anchors \{|exclusionMode:|WlrLayershell\.).*\n", "", source, flags=re.M))
            if commande is not None:
                H.faux(root, "nc-ecrans", commande)
            (root / "shell.qml").write_text(H.ENTETE + SHELL.replace("@SCENARIO@", scenario))
            _, sortie = H.lancer(root, delai=10)
            for erreur in H.ERREURS:
                self.assertNotIn(erreur, sortie, sortie)
            self.assertIn("FINI", sortie, sortie)
            return H.journal(root).splitlines()

    def test_code_de_sortie_du_profil_et_relecture_en_attente(self):
        appels = self.lancer("""
            if (etape === 0) {
                // La première lecture est bloquée jusqu’à la demande de relecture.
                panneau.actualiser()
                Quickshell.execDetached(["touch", Etat.bin + "debloque"])
                etape++
            } else if (etape === 1) {
                const action = bouton("Supprimer : Bureau")
                if (!action || !action.enabled) return
                action.Accessible.pressAction()
                etape++
            } else if (etape === 2) {
                const action = bouton("Supprimer : Salon")
                if (!affiche("Refus du profil de test") || !action?.enabled) return
                action.Accessible.pressAction()
                etape++
            } else if (affiche("Échec de la relecture après suppression") && bouton("Actualiser")?.enabled) {
                fini()
            }
        """, f"""
case "$1" in
    etat)
        if [ ! -e "$0.premiere" ]; then
            touch "$0.premiere"
            i=0
            while [ ! -e "${{0%/*}}/debloque" ]; do
                [ "$i" -lt 200 ] || exit 98
                i=$((i + 1))
                sleep .01
            done
            echo 'Lecture de test interrompue' >&2
            exit 8
        elif [ -e "$0.supprime" ]; then
            echo 'Échec de la relecture après suppression' >&2
            exit 9
        elif [ -e "$0.profil" ]; then
            {etat('Salon')}
        else
            {etat('Bureau')}
        fi ;;
    profil-supprimer)
        if [ "$2" = Salon ]; then
            touch "$0.supprime"
            exit 0
        fi
        touch "$0.profil"
        echo 'Refus du profil de test' >&2
        exit 17 ;;
    *) exit 99 ;;
esac
""")
        self.assertEqual(appels, [
            "nc-ecrans etat", "nc-ecrans etat", "nc-ecrans profil-supprimer Bureau", "nc-ecrans etat",
            "nc-ecrans profil-supprimer Salon", "nc-ecrans etat",
        ])

    def test_actualiser_remplace_une_erreur_de_profil_puis_efface_le_bandeau(self):
        self.lancer("""
            if (etape === 0) {
                const action = bouton("Supprimer : Bureau")
                if (!action?.enabled) return
                action.Accessible.pressAction()
                etape++
            } else if (etape === 1) {
                const refresh = bouton("Actualiser")
                if (!refresh?.enabled || !affiche("Refus de supprimer")) return
                refresh.Accessible.pressAction()
                etape++
            } else if (etape === 2) {
                const refresh = bouton("Actualiser")
                if (!refresh?.enabled || !affiche("Lecture impossible") || affiche("Refus de supprimer")) return
                refresh.Accessible.pressAction()
                etape++
            } else if (bouton("Supprimer : Bureau")?.enabled && !affiche("Lecture impossible") && !affiche("Refus de supprimer")) {
                fini()
            }
        """, f"""
case "$1" in
    etat)
        if [ -e "$0.refus" ] && [ ! -e "$0.manuel" ]; then
            if [ -e "$0.lu" ]; then touch "$0.manuel"; else touch "$0.lu"; fi
            echo 'Lecture impossible' >&2
            exit 8
        fi
        {etat('Bureau')} ;;
    profil-supprimer)
        touch "$0.refus"
        echo 'Refus de supprimer' >&2
        exit 17 ;;
    *) exit 99 ;;
esac
""")

    def test_echec_de_demarrage_du_profil_reste_affiche_apres_la_relecture(self):
        appels = self.lancer("""
            if (etape === 0) {
                const action = bouton("Supprimer : Bureau")
                if (!action || !action.enabled) return
                action.Accessible.pressAction()
                etape++
            } else if (!bouton("Supprimer : Bureau") && bouton("Actualiser")?.enabled
                       && affiche("Impossible de démarrer nc-ecrans.")) {
                fini()
            }
        """, "rm -- \"$0\"\n" + etat("Bureau"))
        self.assertEqual(appels, ["nc-ecrans etat"])

    def test_echec_de_demarrage_de_la_lecture(self):
        self.lancer("""
            if (bouton("Actualiser")?.enabled && affiche("Impossible de lire l’état des écrans.")) fini()
        """)
