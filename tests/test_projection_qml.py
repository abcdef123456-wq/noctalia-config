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

    def test_agencement_visuel_deplacement_echelle_et_application(self):
        donnees = {
            "mode": "etendre",
            "position": "droite",
            "profils": [],
            "principal": {
                "nom": "DP-1", "description": "MSI MAG", "modele": "MAG 274", "actif": True,
                "miroir": False, "miroirDe": "", "interne": False, "principal": True,
                "x": 0, "y": 0, "largeur": 2560, "hauteur": 1440, "echelle": 1.0,
                "rotation": 0, "hz": 300, "modeActuel": "2560x1440@300.00",
                "modes": ["2560x1440@300.00", "1920x1080@120.00"],
            },
            "externes": [{
                "nom": "HDMI-A-2", "description": "ASUS VG32", "modele": "ASUS VG32VQR", "actif": True,
                "miroir": False, "miroirDe": "", "interne": False, "principal": False,
                "x": 2560, "y": 0, "largeur": 2560, "hauteur": 1440, "echelle": 1.0,
                "rotation": 0, "hz": 144, "modeActuel": "2560x1440@143.97",
                "modes": ["2560x1440@143.97", "1920x1080@120.00"],
            }],
        }
        appels = self.lancer("""
            if (etape === 0) {
                if (!panneau.trouverEcran("HDMI-A-2")) return
                // Tester l'inversion quand HDMI-A-2 (à droite) passe par-dessus DP-1 (à gauche)
                const idxAsus = panneau.indexDe("HDMI-A-2")
                const inv = panneau.verifierInversion(idxAsus, 200, 0, 2560, 0)
                if (!inv || inv.slotX !== 0) return
                panneau.majEcran("HDMI-A-2", { x: inv.slotX, y: inv.slotY, echelle: 1.25 })
                panneau.alignerCoteACote()
                if (!panneau.aModifications) return
                const appliquer = bouton("Appliquer l’agencement")
                if (!appliquer || !appliquer.enabled) return
                appliquer.Accessible.pressAction()
                etape++
            } else if (etape === 1) {
                const garder = bouton("Garder")
                if (!garder || !garder.enabled) return
                garder.Accessible.pressAction()
                etape++
            } else if (affiche("Disposition enregistrée.")) {
                fini()
            }
        """, f"""
case "$1" in
    etat) printf '%s\\n' '{json.dumps(donnees)}' ;;
    --confirmer-stdin)
        printf 'ATTENTE_CONFIRMATION\\n'
        read -r rep
        [ "$rep" = "garder" ] || exit 1
        exit 0 ;;
    *) exit 99 ;;
esac
""")
        self.assertEqual(appels[0], "nc-ecrans etat")
        disp = [a for a in appels if a.startswith("nc-ecrans --confirmer-stdin disposition ")]
        self.assertEqual(len(disp), 1, appels)
        payload = json.loads(disp[0].removeprefix("nc-ecrans --confirmer-stdin disposition "))
        self.assertEqual(payload["DP-1"]["x"], 0)
        self.assertEqual(payload["HDMI-A-2"]["x"], -2048)
        self.assertAlmostEqual(payload["HDMI-A-2"]["scale"], 1.25)
