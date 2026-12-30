// Souris sur un résultat du lanceur dessiné par un thème : survol, clic (Ctrl : l'autre action), clic droit (dock).
import QtQuick

MouseArea {
    id: zone
    required property var lanceur        // Recherche.qml
    required property int rang           // place dans lanceur.resultats
    objectName: "nc-spotlight-zone"
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    // pas onEntered : la souris immobile sous une liste qui bouge ne vole pas la sélection
    onPositionChanged: e => lanceur.survol(rang, zone.mapToItem(null, e.x, e.y))
    onClicked: e => {
        if (e.button === Qt.RightButton) lanceur.actionDock(rang)
        else lanceur.valider(rang, (e.modifiers & Qt.ControlModifier) !== 0)
    }
}
