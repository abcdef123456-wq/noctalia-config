// Barre du thème Clair neutre, les bureaux : leurs numéros sur la bande, et une étiquette blanche posée sous celui qui est affiché.
import QtQuick
import QtQuick.Window
import Quickshell
import "ImageSvg.js" as Svg

Item {
    id: rang
    required property var bureaux
    readonly property var liste: bureaux.bureaux
    readonly property int affiche: liste.findIndex(b => bureaux.actif(b))
    readonly property int pas: 30
    implicitWidth: liste.length * pas; implicitHeight: 28
    PaletteClairNeutre { id: c }

    Image {                                  // l'étiquette, avec son ombre : une seule image, elle ne fait que glisser
        readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
        visible: rang.affiche >= 0
        x: Math.max(0, rang.affiche) * rang.pas - 4; y: -5; width: 38; height: 38
        sourceSize: Qt.size(Math.round(38 * finesse), Math.round(38 * finesse))
        source: Svg.image(38, 38, Svg.ombre(6, 7, 26, 26, 2, 4, 1) + `<rect x="6" y="6" width="26" height="26" rx="2" fill="${c.blanc}"/>`)
        Behavior on x { enabled: rang.bureaux.mouv.actif; NumberAnimation { duration: rang.bureaux.mouv.dureeContour; easing.type: Easing.OutCubic } }
    }
    Repeater {
        model: rang.liste
        Item {
            id: place
            required property var modelData
            required property int index
            readonly property bool choisi: index === rang.affiche
            readonly property bool occupe: rang.bureaux.occupe(modelData)
            readonly property bool survole: zone.containsMouse && !choisi && rang.bureaux.options.change_color_on_hover !== false
            x: index * rang.pas; width: rang.pas; height: 28
            Rectangle {                      // ce bureau t'appelle ; sinon, l'appui de la souris sur le papier
                anchors.centerIn: parent
                width: 24; height: 24; radius: 2
                visible: place.modelData.urgent || place.survole
                color: place.modelData.urgent ? c.danger : c.ombre(.1)
            }
            Text {
                anchors.centerIn: parent
                visible: rang.bureaux.montreNom(place.modelData)
                width: 26; horizontalAlignment: Text.AlignHCenter; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 8
                text: rang.bureaux.nom(place.modelData); textFormat: Text.PlainText
                font.family: c.police; font.pixelSize: 14; font.weight: place.choisi || place.modelData.urgent ? Font.Bold : place.occupe ? Font.DemiBold : Font.Normal
                color: place.modelData.urgent ? Svg.encreSur(c.danger, c.encre, c.papier) : place.choisi ? c.accent : place.occupe ? c.encre : c.sec
            }
            BureauZone { id: zone; anchors.fill: parent; bureaux: rang.bureaux; bureau: place.modelData }
        }
    }
}
