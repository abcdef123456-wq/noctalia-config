// Barre du thème Brut, la batterie : une pile de cinq blocs, un par cinquième ; le dernier est entamé.
import QtQuick

Row {
    id: pile
    required property var widget
    PaletteBrut { id: c }
    readonly property color encre: Qt.colorEqual(widget.encre, widget.barre.premierPlan) ? c.encre : c.alerte
    spacing: 6
    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        Repeater {
            model: 5
            Rectangle {
                required property int index
                width: 5; height: 16; color: c.beton(c.nuit ? .30 : .62)
                Rectangle { y: parent.height - height; width: 5; height: Math.round(16 * Math.max(0, Math.min(1, pile.widget.pourcent / 20 - parent.index))); color: pile.encre }
            }
        }
    }
    Ico {
        visible: pile.widget.secteur
        anchors.verticalCenter: parent.verticalCenter
        width: 13; height: 13; taille: 13; nom: pile.widget.enCharge ? "bolt" : "power"; color: pile.encre
    }
    Text {
        visible: pile.widget.montrerChiffre
        height: 16; verticalAlignment: Text.AlignVCenter
        text: pile.widget.valeur(false); textFormat: Text.PlainText
        color: pile.encre; font.family: c.gros; font.weight: Font.Black; font.pixelSize: 13
    }
}
