// Module du centre de contrôle : gris foncé d'Apple, très arrondi ; léger enfoncement au clic
import QtQuick

Rectangle {
    id: m
    property bool cliquable: false
    signal clic()
    signal appuiLong()
    color: Couleurs.carte
    radius: Couleurs.rayon(24, width, height)
    scale: ressort.valeur
    Ressort { id: ressort; cible: zone.pressed && cliquable ? 0.97 : 1; raideur: 6; amorti: 0.45 }
    MouseArea {
        id: zone
        anchors.fill: parent
        enabled: m.cliquable
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: e => e.button === Qt.RightButton ? m.appuiLong() : m.clic()
        onPressAndHold: m.appuiLong()
    }
}
