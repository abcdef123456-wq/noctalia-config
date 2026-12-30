// Barre du thème Solarized clair : le viseur du lanceur, quatre coins de deux traits qui cadrent quelque chose.
import QtQuick
import QtQuick.Window
import Quickshell

Item {
    id: viseur
    property color couleur: PetalePanneaux.bleuSoleil
    property real bras: 5
    readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property real trait: Math.max(1, Math.round(1.6 * finesse)) / finesse
    Repeater {
        model: 4
        Item {
            required property int index
            x: index % 2 ? viseur.width - width : 0; y: index > 1 ? viseur.height - height : 0
            width: viseur.bras; height: viseur.bras
            Rectangle { width: parent.width; height: viseur.trait; y: parent.index > 1 ? parent.height - height : 0; color: viseur.couleur }
            Rectangle { height: parent.height; width: viseur.trait; x: parent.index % 2 ? parent.width - width : 0; color: viseur.couleur }
        }
    }
}
