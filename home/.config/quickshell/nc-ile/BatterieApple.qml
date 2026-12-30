// Barre du thème Apple, la batterie : le pourcentage, puis un contour fin et ce qu'il reste dedans.
import QtQuick
import "ImageSvg.js" as Svg

Row {
    id: jauge
    required property var widget
    // Le rouge d'une batterie faible, foncé ou éclairci juste assez pour se lire sur le verre
    readonly property color encre: Qt.colorEqual(widget.encre, widget.barre.premierPlan) ? widget.encre : Svg.lisible(widget.encre, widget.barre.fondClip, widget.barre.premierPlan, 4.5)
    spacing: 5
    Text {
        visible: jauge.widget.montrerChiffre
        anchors.verticalCenter: parent.verticalCenter
        text: jauge.widget.valeur(false); textFormat: Text.PlainText
        color: jauge.encre; font.family: jauge.widget.barre.police; font.pixelSize: jauge.widget.barre.tailleTexte - 1; font.weight: jauge.widget.barre.graisse
    }
    Item {
        anchors.verticalCenter: parent.verticalCenter
        width: 27; height: 13
        Rectangle {
            width: 24; height: 13; radius: 4; color: "transparent"
            border.width: 1; border.color: Qt.alpha(jauge.encre, .55)
            Rectangle { x: 2; y: 2; width: Math.max(2, 20 * jauge.widget.pourcent / 100); height: 9; radius: Math.min(2.5, width / 2); color: jauge.encre }
        }
        Rectangle { x: 25; y: 4.5; width: 1.5; height: 4; radius: .75; color: Qt.alpha(jauge.encre, .55) }
    }
    Ico {
        visible: jauge.widget.secteur
        anchors.verticalCenter: parent.verticalCenter
        width: 13; height: 13; taille: 13; nom: jauge.widget.enCharge ? "bolt" : "power"; color: jauge.encre
    }
}
