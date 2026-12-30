// Barre du thème Solarized clair, la batterie : un viseur de poche, aussi rempli que ce qu'il reste.
import QtQuick
import "ImageSvg.js" as Svg

Row {
    id: jauge
    required property var widget
    readonly property bool faible: !Qt.colorEqual(widget.encre, widget.barre.premierPlan)
    readonly property color encre: faible ? Svg.lisible(PetalePanneaux.danger, PetalePanneaux.papier, PetalePanneaux.encre, 4.6) : widget.encre
    spacing: 6
    ViseurSolarizedClair {
        anchors.verticalCenter: parent.verticalCenter
        width: 24; height: 14; bras: 4; couleur: jauge.encre
        Rectangle { x: 4; y: 4; width: Math.max(1.500, 16 * jauge.widget.pourcent / 100); height: 6; color: jauge.encre }
    }
    Ico {
        visible: jauge.widget.secteur
        anchors.verticalCenter: parent.verticalCenter
        width: 13; height: 13; taille: 13; nom: jauge.widget.enCharge ? "bolt" : "power"; color: jauge.encre
    }
    Text {
        visible: jauge.widget.montrerChiffre
        anchors.verticalCenter: parent.verticalCenter
        text: jauge.widget.valeur(false); textFormat: Text.PlainText
        color: jauge.encre; font.family: PetalePanneaux.mono; font.weight: jauge.widget.barre.graisse; font.pixelSize: jauge.widget.barre.tailleTexte
    }
}
