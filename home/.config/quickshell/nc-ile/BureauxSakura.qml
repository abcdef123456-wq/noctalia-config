// Barre du thème Sakura, les bureaux : un pan du noren chacun. Celui qu'on regarde se déroule de la tringle, teint de rose vif, le
// numéro dans un rond blanc comme l'enseigne d'une maison ; vide, le pan reste blanc ; urgent, il est ourlé de rouge.
import QtQuick
import Quickshell
import "ImageSvg.js" as Svg

Item {
    id: tenture
    required property var bureaux
    PaletteSakura { id: c }
    readonly property var liste: bureaux.bureaux
    readonly property int pan: Math.max(26, ...liste.map(b => Math.ceil(mesure.advanceWidth(bureaux.nom(b))) + 10))
    readonly property int pas: pan + 2
    readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property color rouge: Svg.lisible(PetalePanneaux.danger, c.papier, c.encre, 4.5)
    readonly property string habite: c.image(pan, 33, c.tissu(pan, 1, 29, c.soie))
    readonly property string vide: c.image(pan, 33, c.tissu(pan, 1, 29, c.blanc))
    readonly property string urgent: c.image(pan, 33, c.tissu(pan, 1, 29, [c.papier, c.papier, c.papier], rouge))
    readonly property string choisi: c.image(pan, 33, c.tissu(pan, 1, 32, c.vif))
    implicitWidth: liste.length * pas - 2; implicitHeight: 29
    FontMetrics { id: mesure; font.family: c.police; font.weight: Font.DemiBold; font.pixelSize: 14 }

    component Pan: Image { width: tenture.pan; height: 33; sourceSize: Qt.size(Math.round(width * tenture.finesse), Math.round(33 * tenture.finesse)) }
    component Nom: Text { anchors.horizontalCenter: parent.horizontalCenter; height: 29; verticalAlignment: Text.AlignVCenter; textFormat: Text.PlainText; font: mesure.font }
    Repeater {
        model: tenture.liste
        Item {
            id: pli
            required property var modelData
            required property int index
            readonly property bool actif: tenture.bureaux.actif(modelData)
            readonly property bool occupe: tenture.bureaux.occupe(modelData)
            readonly property bool nomme: tenture.bureaux.montreNom(modelData)
            x: index * tenture.pas; width: tenture.pan; height: 29
            Pan { y: -1; source: pli.modelData.urgent ? tenture.urgent : pli.occupe ? tenture.habite : tenture.vide }
            Nom {
                id: numero
                visible: pli.nomme
                text: tenture.bureaux.nom(pli.modelData)
                color: pli.modelData.urgent ? tenture.rouge : c.encre
            }
            Rectangle {                    // survolé : un ourlet
                visible: zone.containsMouse && tenture.bureaux.options.change_color_on_hover !== false
                x: 4; y: 24; width: parent.width - 8; height: 1.5; color: c.accent
            }
            Item {
                width: parent.width; height: 33; clip: true
                visible: toile.y > -33
                Item {
                    id: toile
                    y: pli.actif ? 0 : -33; width: parent.width; height: 33
                    Behavior on y { enabled: tenture.bureaux.mouv.actif; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                    Pan { y: -1; source: tenture.choisi }
                    Rectangle { visible: pli.nomme; anchors.horizontalCenter: parent.horizontalCenter; y: 5; width: Math.max(20, tenture.pan - 6); height: 20; radius: 10; color: c.papier }
                    Nom { visible: pli.nomme; text: numero.text; color: Svg.lisible(c.accent, c.papier, c.encre, 4.5); height: 30 }
                }
            }
            BureauZone { id: zone; x: -1; width: tenture.pas; height: 29; bureaux: tenture.bureaux; bureau: pli.modelData }
        }
    }
}
