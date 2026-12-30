// Barre du thème Dracula, la batterie : un cierge, aussi haut que ce qu'il reste.
import QtQuick

Row {
    id: cierge
    required property var widget
    PaletteDracula { id: c }
    // Batterie faible : le rouge de l'île, lisible dans toutes les palettes
    readonly property color encre: Qt.colorEqual(widget.encre, widget.barre.premierPlan) ? widget.encre : c.danger
    spacing: 5
    Item {
        anchors.verticalCenter: parent.verticalCenter
        width: 14; height: 22
        Item {
            y: 6 + 12 * (1 - cierge.widget.pourcent / 100); anchors.horizontalCenter: parent.horizontalCenter
            OgiveDracula { x: -2.5; y: -7; width: 5; height: 6.5; epaule: 5; lancette: true; epaisseur: 0; fond: c.lueur }
            Rectangle { x: -3.5; width: 7; height: 18 - parent.y; radius: 1; color: cierge.encre }
        }
        Rectangle { y: 18; width: 14; height: 2; radius: 1; color: c.sec }
        Rectangle { x: 4; y: 20; width: 6; height: 2; color: c.sec }
    }
    Ico {
        visible: cierge.widget.secteur
        anchors.verticalCenter: parent.verticalCenter
        width: 13; height: 13; taille: 13; nom: cierge.widget.enCharge ? "bolt" : "power"; color: cierge.encre
    }
    Text {
        visible: cierge.widget.montrerChiffre
        anchors.verticalCenter: parent.verticalCenter
        text: cierge.widget.valeur(false); textFormat: Text.PlainText
        color: cierge.encre; font.family: c.texte; font.weight: cierge.widget.barre.graisse; font.pixelSize: cierge.widget.barre.tailleTexte
    }
}
