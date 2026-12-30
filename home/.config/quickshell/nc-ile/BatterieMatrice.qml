// Barre du thème Matrice, la batterie : une pile de dix points ; un point vide est petit
import QtQuick
import Quickshell
import "PointsMatrice.js" as Points

Column {
    id: pile
    required property var widget
    spacing: 3
    Image {
        readonly property int pleins: Math.ceil(pile.widget.pourcent / 10)
        anchors.horizontalCenter: parent.horizontalCenter
        width: 30; height: 10; smooth: false                // posée entre deux pixels, elle deviendrait floue
        sourceSize: Qt.size(Math.round(width * finesse), Math.round(height * finesse))
        readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
        source: Points.image(30, 10, `<path fill="${pile.widget.encre}" d="${Array.from({ length: 10 }, (_, i) => Points.point(5 * (i >> 1) + 3.75, 5 * (i % 2) + 2.5, i < pleins ? 2.1 : .9)).join("")}${Points.point(27.5, 5, .9)}"/>`)
    }
    Row {
        visible: pile.widget.montrerChiffre || pile.widget.secteur
        anchors.horizontalCenter: parent.horizontalCenter
        Ico {
            visible: pile.widget.secteur
            anchors.verticalCenter: parent.verticalCenter
            width: 12; height: 12; taille: 12; nom: pile.widget.enCharge ? "bolt" : "power"; color: pile.widget.encre
        }
        Text {
            visible: pile.widget.montrerChiffre
            text: pile.widget.valeur(true); textFormat: Text.PlainText; color: pile.widget.encre
            font.family: PetalePanneaux.mono; font.pixelSize: pile.widget.barre.tailleTexte; font.weight: Font.DemiBold
        }
    }
}
