// Barre du thème Océan, la batterie : une bouteille couchée, remplie d'eau à hauteur de la charge.
import QtQuick
import Quickshell
import "ImageSvg.js" as Svg

Row {
    id: jauge
    required property var widget
    readonly property bool basse: !Qt.colorEqual(widget.encre, widget.barre.premierPlan)
    readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
    spacing: 5
    Item {
        anchors.verticalCenter: parent.verticalCenter
        width: 35; height: 15
        Rectangle { x: 3; y: 3; width: 18 * jauge.widget.pourcent / 100; height: 9; radius: 1; color: jauge.basse ? jauge.widget.encre : PetalePanneaux.sarcelle }
        Image {
            anchors.fill: parent
            sourceSize: Qt.size(Math.round(35 * jauge.finesse), Math.round(15 * jauge.finesse))
            source: Svg.image(35, 15, `<path d="M3.500 .8H21C24 .8 24 4.500 26.500 4.500H30V10.500H26.500C24 10.500 24 14.200 21 14.200H3.500Q.8 14.200 .8 11.500V3.500Q.8 .8 3.500 .8Z" fill="none" stroke="${jauge.widget.encre}" stroke-width="1.5"/>`
                + `<rect x="30.700" y="5" width="3.800" height="5" rx="1" fill="${Svg.mel(PetalePanneaux.ambre, .76, PetalePanneaux.danger)}"/>`)
        }
    }
    Ico {
        visible: jauge.widget.secteur
        anchors.verticalCenter: parent.verticalCenter
        width: 13; height: 13; taille: 13; nom: jauge.widget.enCharge ? "bolt" : "power"; color: jauge.widget.encre
    }
    Text {
        visible: jauge.widget.montrerChiffre
        anchors.verticalCenter: parent.verticalCenter
        text: jauge.widget.valeur(false); textFormat: Text.PlainText
        color: jauge.widget.encre; font.family: "NC Jost"; font.weight: Font.DemiBold; font.pixelSize: jauge.widget.barre.tailleTexte
    }
}
