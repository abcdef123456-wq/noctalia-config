// Barre du thème Pluie verte, la batterie : un cadre où tombe la pluie, un filet pour dix pour cent.
import QtQuick

Row {
    id: jauge
    required property var widget
    spacing: 6
    Item {
        anchors.verticalCenter: parent.verticalCenter
        width: 32.5; height: 13.75
        Rectangle { width: 30; height: parent.height; color: "transparent"; border.width: 1; border.color: Qt.alpha(jauge.widget.encre, .6) }
        Rectangle { x: 30; anchors.verticalCenter: parent.verticalCenter; width: 1.875; height: 5; color: Qt.alpha(jauge.widget.encre, .6) }
        Repeater {
            model: Math.ceil(jauge.widget.pourcent / 10)
            Rectangle { required property int index; x: 3.125 + 2.5 * index; y: 2.5; width: 1.25; height: 8.75; color: jauge.widget.encre }
        }
    }
    Ico {
        visible: jauge.widget.secteur
        anchors.verticalCenter: parent.verticalCenter
        width: 13; height: 13; taille: 13; nom: jauge.widget.enCharge ? "bolt" : "power"; color: jauge.widget.encre
    }
    Text {
        visible: jauge.widget.montrerChiffre
        anchors.verticalCenter: parent.verticalCenter
        text: jauge.widget.valeur(false); textFormat: Text.PlainText
        color: jauge.widget.encre; font.family: PetalePanneaux.mono; font.pixelSize: jauge.widget.barre.tailleTexte
    }
}
