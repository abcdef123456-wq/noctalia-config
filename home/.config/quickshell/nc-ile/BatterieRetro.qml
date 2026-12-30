// Barre du thème Rétro terminal, la batterie : une jauge de caractères, dix cases allumées selon la charge.
import QtQuick

Row {
    id: jauge
    required property var widget
    spacing: 6
    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1
        Repeater {
            model: 10
            Rectangle {
                required property int index
                width: 3; height: 10
                color: jauge.widget.encre
                opacity: index < Math.max(1, Math.round(jauge.widget.pourcent / 10)) ? 1 : .25
            }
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
        text: jauge.widget.valeur(true); textFormat: Text.PlainText
        color: jauge.widget.encre; font.family: PetalePanneaux.mono; font.weight: Font.Medium; font.pixelSize: jauge.widget.barre.tailleTexte
    }
}
