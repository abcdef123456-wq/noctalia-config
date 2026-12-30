// Barre du thème Papier, la batterie : un ticket à souche, encré jusqu'à la charge ; le chiffre change d'encre en passant dessus.
import QtQuick
import Quickshell
import "ImageSvg.js" as Svg

Row {
    id: jauge
    required property var widget
    PalettePapier { id: c }
    readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property color encre: Qt.colorEqual(widget.encre, widget.barre.premierPlan) ? PetalePanneaux.encre
        : Svg.lisible(PetalePanneaux.danger, PetalePanneaux.papier, PetalePanneaux.encre, 4.5)
    readonly property string ticket: "M.6 .6H39.400V5.500a2.500 2.500 0 0 0 0 5V15.400H.6V10.500a2.500 2.500 0 0 0 0 -5Z"
    spacing: 4
    component Ticket: Image {
        width: 40; height: 16
        sourceSize: Qt.size(Math.round(40 * jauge.finesse), Math.round(16 * jauge.finesse))
    }
    component Chiffre: Text {
        visible: jauge.widget.montrerChiffre
        width: 40; height: 16; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
        text: jauge.widget.valeur(false); textFormat: Text.PlainText
        font.family: c.police; font.weight: Font.DemiBold; font.pixelSize: 12
    }
    Ico {
        visible: jauge.widget.secteur
        anchors.verticalCenter: parent.verticalCenter
        width: 13; height: 13; taille: 13; nom: jauge.widget.enCharge ? "bolt" : "power"; color: jauge.encre
    }
    Item {
        anchors.verticalCenter: parent.verticalCenter
        width: 40; height: 16
        Ticket { source: Svg.image(160, 64, `<path d="${jauge.ticket}" fill="${c.feuille}" stroke="${jauge.encre}" stroke-width="1.2"/>`, "0 0 40 16") }
        Chiffre { color: jauge.encre }
        Item {
            width: 40 * jauge.widget.pourcent / 100; height: 16; clip: true
            Ticket { source: Svg.image(160, 64, `<path d="${jauge.ticket}" fill="${jauge.encre}" stroke="${jauge.encre}" stroke-width="1.2"/>`, "0 0 40 16") }
            Chiffre { color: PetalePanneaux.papier }
        }
    }
}
