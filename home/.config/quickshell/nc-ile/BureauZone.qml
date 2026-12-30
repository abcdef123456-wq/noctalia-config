// Un bureau de la barre, côté souris : clics, molette et infobulle, sans rien dessiner. À poser sur chaque bureau d'un BureauxX.qml.
import QtQuick

MouseArea {
    id: zone
    required property var bureaux          // WidgetBarreBureaux
    required property var bureau
    hoverEnabled: true
    enabled: bureaux.options.interactive !== false
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton | Qt.BackButton | Qt.ForwardButton
    cursorShape: Qt.PointingHandCursor
    onClicked: e => { if (e.button === Qt.LeftButton) bureau.activate(); else bureaux.barre.clic(e.button) }
    onWheel: e => { e.accepted = bureaux.barre.molette(e.angleDelta.y || e.angleDelta.x, bureaux.changer, !e.angleDelta.y) }
    WidgetBarreBulle {
        barre: zone.bureaux.barre; ancre: zone; survol: zone.containsMouse
        texte: zone.bureaux.options.show_tooltip === false || zone.bureaux.montreNom(zone.bureau) && zone.bureaux.nom(zone.bureau) === zone.bureau.name
            ? "" : zone.bureau.name
    }
}
