// Barre du thème Sakura, la date (ou l'heure) : l'étiquette blanche cousue sur la tenture.
import QtQuick

Rectangle {
    id: etiquette
    required property var widget
    PaletteSakura { id: c }
    implicitWidth: Math.ceil(date.implicitWidth) + 16; implicitHeight: 20
    radius: 3; color: c.papier
    Text {
        id: date
        anchors.centerIn: parent
        text: etiquette.widget.affichage.trim(); textFormat: Text.PlainText
        color: c.encre; font.family: c.police; font.weight: Font.DemiBold; font.pixelSize: 13
    }
}
