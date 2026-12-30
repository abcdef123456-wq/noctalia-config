// Barre du thème Rétro terminal : une fenêtre de tube creusée dans la façade, le même double cadre que la pilule de l'île.
import QtQuick

Rectangle {
    height: 21; radius: 5
    color: PetalePanneaux.papier
    border.width: 1; border.color: Qt.rgba(0, 0, 0, .6)
    Rectangle { anchors.fill: parent; anchors.margins: 2; radius: 3; color: "transparent"; border.width: 1; border.color: PetalePanneaux.filet }
}
