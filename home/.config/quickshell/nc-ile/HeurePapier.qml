// Barre du thème Papier, la date (ou l'heure) : un feuillet dont la reliure rouge, percée de deux trous, est sur le côté.
import QtQuick

Rectangle {
    id: feuillet
    required property var widget
    PalettePapier { id: c }
    implicitWidth: Math.ceil(date.implicitWidth) + 24; implicitHeight: 24
    color: c.feuille; border.width: 1; border.color: c.trait
    Rectangle {
        width: 9; height: parent.height; color: c.rouge
        Repeater {
            model: 2
            Rectangle { required property int index; x: 3; y: 5 + 11 * index; width: 3; height: 3; radius: 1.5; color: c.feuille }
        }
    }
    Text {
        id: date
        anchors.verticalCenter: parent.verticalCenter; x: 16
        text: feuillet.widget.affichage.trim(); textFormat: Text.PlainText
        color: PetalePanneaux.encre; font.family: c.police; font.weight: Font.DemiBold; font.pixelSize: 13
    }
}
