// Barre du thème Cyberjaune, l'heure : ce qui suit deux espaces dans le format (la date) passe dans un cadre, comme le compteur du lanceur.
import QtQuick

Row {
    id: heure
    required property var widget
    readonly property var parties: widget.affichage.trim().split(/\s{2,}/)
    readonly property color encre: widget.barre.premierPlan
    spacing: 7
    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: heure.parties[0]; textFormat: Text.PlainText
        color: heure.encre; font.family: "NC Rajdhani"; font.weight: Font.Bold; font.pixelSize: 20
    }
    Rectangle {
        visible: heure.parties.length > 1
        anchors.verticalCenter: parent.verticalCenter
        width: reste.implicitWidth + 10; height: 18
        color: "transparent"; border.width: 1.5; border.color: heure.encre
        Text {
            id: reste
            anchors.centerIn: parent
            text: heure.parties.slice(1).join("  "); textFormat: Text.PlainText
            color: heure.encre; font.family: "NC Rajdhani"; font.weight: Font.Bold; font.pixelSize: 14
        }
    }
}
