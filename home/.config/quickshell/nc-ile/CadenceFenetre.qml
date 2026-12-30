// À poser dans une fenêtre de l'île : elle ne se redessine que pour une image utile. Avec l'horloge en temps réel
// (shell.qml), Qt redessine TOUTES les fenêtres visibles à chaque image de la moindre animation.
//   seule : la fenêtre dessine sa première image, puis une image par changement de « suivi »
//   sinon : à la fréquence de l'écran, ou au plafond choisi dans les réglages (Cadence.qml)
import QtQuick
import Quickshell

Item {
    id: c
    property bool seule: false
    property var suivi
    readonly property var fenetre: QsWindow.window
    readonly property var scene: Window.window
    // Quickshell ne redemande pas d'image lui-même quand updatesEnabled revient
    function image() { if (fenetre && scene) { fenetre.updatesEnabled = true; scene.update() } }
    onSuiviChanged: image()
    Connections {
        target: c.scene
        // L'image en cours part quand même : seules les suivantes attendent
        function onAfterAnimating() { if (c.fenetre && (c.seule || Cadence.bat)) c.fenetre.updatesEnabled = false }
    }
    Connections { target: Cadence; enabled: !c.seule; function onImage() { c.image() } }
}
