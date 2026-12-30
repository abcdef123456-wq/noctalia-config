// Barre du thème Brut, la date (ou l'heure), en très gros. Hauteur fixe : une autre police ne doit pas grossir la barre.
import QtQuick

Item {
    id: date
    required property var widget
    implicitWidth: mot.implicitWidth; implicitHeight: 24
    PaletteBrut { id: c }
    Text {
        id: mot
        anchors.centerIn: parent
        text: date.widget.affichage; textFormat: Text.PlainText
        color: c.encre; font.family: c.gros; font.weight: Font.Black; font.pixelSize: 20
    }
}
