// Barre du thème Catppuccin, la batterie : une tasse, aussi remplie que ce qu'il reste.
import QtQuick

Row {
    id: service
    required property var widget
    PaletteCatppuccin { id: c }
    readonly property bool faible: !Qt.colorEqual(widget.encre, widget.barre.premierPlan)
    readonly property color encre: faible ? c.danger : widget.encre
    spacing: 4
    Item {
        anchors.verticalCenter: parent.verticalCenter
        width: 21; height: 15
        Rectangle { x: 12; y: 2.5; width: 8.5; height: 8; radius: 4; color: "transparent"; border.width: 1.6; border.color: service.encre }      // l'anse
        Rectangle { width: 16; height: 15; bottomLeftRadius: 6; bottomRightRadius: 6; topLeftRadius: 1.5; topRightRadius: 1.5; color: c.papier; border.width: 1.6; border.color: service.encre }
        Rectangle {
            readonly property real reste: Math.max(1.2, 10.6 * service.widget.pourcent / 100)
            x: 2.8; y: 12.4 - reste; width: 10.4; height: reste
            bottomLeftRadius: Math.min(3.6, reste); bottomRightRadius: bottomLeftRadius
            color: service.faible ? c.danger : c.melange(c.cuit, .75, c.creme)
        }
    }
    Ico {
        visible: service.widget.secteur
        anchors.verticalCenter: parent.verticalCenter
        width: 13; height: 13; taille: 13; nom: service.widget.enCharge ? "bolt" : "power"; color: service.encre
    }
    Text {
        visible: service.widget.montrerChiffre
        anchors.verticalCenter: parent.verticalCenter
        text: service.widget.valeur(false); textFormat: Text.PlainText
        color: service.encre; font.family: c.police; font.weight: service.widget.barre.graisse; font.pixelSize: service.widget.barre.tailleTexte
    }
}
