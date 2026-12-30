// Barre du thème Solarized clair, les bureaux : des numéros de ligne, et le viseur du lanceur sur celui qui est affiché.
import QtQuick
import "ImageSvg.js" as Svg

Item {
    id: lignes
    required property var bureaux
    readonly property var liste: bureaux.bureaux
    readonly property int affiche: liste.findIndex(b => bureaux.actif(b))
    readonly property int pas: 28
    readonly property color papier: PetalePanneaux.papier
    readonly property color encre: PetalePanneaux.encre
    readonly property color fort: encre.hslLightness < .5 ? Qt.hsla(Math.max(0, encre.hslHue), Math.min(1, 3.2 * encre.hslSaturation), .45 * encre.hslLightness, 1) : encre
    implicitWidth: liste.length * pas; implicitHeight: 24

    Repeater {
        model: lignes.liste
        Item {
            id: ligne
            required property var modelData
            required property int index
            readonly property bool choisi: index === lignes.affiche
            readonly property bool occupe: lignes.bureaux.occupe(modelData)
            readonly property bool survole: zone.containsMouse && !choisi && lignes.bureaux.options.change_color_on_hover !== false
            x: index * lignes.pas; width: lignes.pas; height: 24
            Rectangle {                      // une erreur surlignée : ce bureau t'appelle ; sinon, la ligne survolée
                anchors.centerIn: parent
                width: 20; height: 18; radius: 2
                visible: ligne.modelData.urgent || ligne.survole
                color: ligne.modelData.urgent ? PetalePanneaux.danger : PetalePanneaux.fondDoux
            }
            Rectangle {                      // numéro caché : le point qui marque une espace dans un éditeur
                anchors.centerIn: parent
                visible: !numero.visible && !ligne.modelData.urgent
                width: 4; height: 4; radius: 2; color: PetalePanneaux.secondaire
            }
            Text {
                id: numero
                anchors.centerIn: parent
                visible: lignes.bureaux.montreNom(ligne.modelData)
                width: 22; horizontalAlignment: Text.AlignHCenter; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 8
                text: lignes.bureaux.nom(ligne.modelData); textFormat: Text.PlainText
                font.family: PetalePanneaux.mono; font.pixelSize: 14; font.features: ({ "liga": 0, "calt": 0 })
                font.weight: ligne.choisi || ligne.occupe || ligne.modelData.urgent ? Font.Bold : Font.Normal
                color: ligne.modelData.urgent ? Svg.encreSur(PetalePanneaux.danger, lignes.fort, lignes.papier) : ligne.choisi ? PetalePanneaux.accent : ligne.occupe ? lignes.fort : PetalePanneaux.secondaire
            }
            BureauZone { id: zone; anchors.fill: parent; bureaux: lignes.bureaux; bureau: ligne.modelData }
        }
    }
    ViseurSolarizedClair {
        visible: lignes.affiche >= 0
        x: Math.max(0, lignes.affiche) * lignes.pas + 2; width: 24; height: 24
        Behavior on x { enabled: lignes.bureaux.mouv.actif; NumberAnimation { duration: lignes.bureaux.mouv.dureeContour; easing.type: Easing.OutCubic } }
    }
}
