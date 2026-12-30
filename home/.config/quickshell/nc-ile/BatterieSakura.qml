// Barre du thème Sakura, la batterie : une fleur de cerisier, un pétale plein par tranche de 20 %.
import QtQuick
import Quickshell
import "ImageSvg.js" as Svg

Row {
    id: jauge
    required property var widget
    PaletteSakura { id: c }
    readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property color encre: Qt.colorEqual(widget.encre, widget.barre.premierPlan) ? c.encre : Svg.lisible(PetalePanneaux.danger, c.papier, c.encre, 4.5)
    readonly property int pleins: Math.max(1, Math.round(widget.pourcent / 20))
    spacing: 4
    Image {
        anchors.verticalCenter: parent.verticalCenter
        width: 18; height: 18
        sourceSize: Qt.size(Math.round(18 * jauge.finesse), Math.round(18 * jauge.finesse))
        source: {
            let petales = ""
            for (let i = 0; i < 5; i++)
                petales += `<path transform="rotate(${72 * i})" d="M0 -1.200C-4.600 -3 -4.700 -7.200 -1.800 -9L0 -7.600L1.800 -9C4.700 -7.200 4.600 -3 0 -1.200Z" fill="${i < jauge.pleins ? jauge.encre : "none"}" stroke="${i < jauge.pleins ? c.papier : jauge.encre}" stroke-width=".9"/>`
            return c.image(20, 20, `<g transform="translate(10 10.500)">${petales}</g>`)
        }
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
        color: jauge.encre; font.family: c.police; font.weight: jauge.widget.barre.graisse; font.pixelSize: jauge.widget.barre.tailleTexte
    }
}
