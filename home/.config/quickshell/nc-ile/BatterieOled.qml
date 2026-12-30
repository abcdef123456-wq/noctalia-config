// Barre du thème Noir pur, la batterie : son chiffre, et dessous un filet de lumière aussi long que la charge.
import QtQuick

Row {
    id: jauge
    required property var widget
    spacing: 3
    Ico {
        visible: jauge.widget.secteur
        anchors.verticalCenter: parent.verticalCenter
        width: 13; height: 13; taille: 13; nom: jauge.widget.enCharge ? "bolt" : "power"; color: jauge.widget.encre
    }
    Item {
        width: Math.max(30, chiffre.visible ? chiffre.implicitWidth : 0); height: 24
        Text {
            id: chiffre
            anchors.centerIn: parent
            visible: jauge.widget.montrerChiffre
            text: jauge.widget.valeur(false); textFormat: Text.PlainText
            color: jauge.widget.encre; font.family: PetalePanneaux.corps; font.pixelSize: 13; font.weight: Font.DemiBold; font.features: ({ "tnum": 1 })
        }
        Rectangle {
            y: chiffre.visible ? 21 : 11; width: parent.width; height: 1.875
            color: Qt.alpha(jauge.widget.encre, .28)
            Rectangle { width: parent.width * jauge.widget.pourcent / 100; height: parent.height; color: jauge.widget.encre }
        }
    }
}
