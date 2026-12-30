// Barre du thème Kanagawa, la batterie : la mer dans un cadre, son front avance avec la charge.
import QtQuick
import Quickshell
import "ImageSvg.js" as Svg

Row {
    id: jauge
    required property var widget
    PaletteKanagawa { id: c }
    readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property bool basse: !Qt.colorEqual(widget.encre, widget.barre.premierPlan)
    readonly property color encre: basse ? Svg.lisible(PetalePanneaux.danger, c.bois.ciel[1], PetalePanneaux.encre, 4.5) : widget.encre
    spacing: 5
    Item {
        anchors.verticalCenter: parent.verticalCenter
        width: 31; height: 15
        Item {
            x: 2.5; y: 2.5; width: 23; height: 10
            clip: true
            Image {                        // la lame, dessinée une fois : elle avance, sans changer
                x: 23 * (jauge.widget.pourcent / 100 - 1); width: 25; height: 10
                sourceSize: Qt.size(Math.round(25 * jauge.finesse), Math.round(10 * jauge.finesse))
                source: c.image(25, 10, `<path d="M0 0H21.500Q25.500 1 24.500 4Q22 3.800 22.200 6Q22.500 9 25 10H0Z" fill="${jauge.basse ? jauge.encre : c.bois.clair}"/>`)
            }
        }
        Rectangle { width: 28; height: 15; color: "transparent"; border.width: 1.2; border.color: jauge.encre }
        Rectangle { x: 28.600; y: 4.500; width: 2; height: 6; color: jauge.encre }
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
