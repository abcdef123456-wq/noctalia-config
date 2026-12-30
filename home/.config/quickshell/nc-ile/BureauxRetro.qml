// Barre du thème Rétro terminal, les bureaux : des touches du clavier. Claire : il y a quelqu'un ; celle du bureau affiché est enfoncée et
// s'éclaire.
import QtQuick
import "ImageSvg.js" as Svg
import "DessinRetro.js" as Retro

Row {
    id: rang
    required property var bureaux
    readonly property var t: Retro.encres(PetalePanneaux)
    readonly property string claire: Svg.mel(t.plastique, .78, "#ffffff")
    readonly property string lampe: Svg.mel(PetalePanneaux.accent, .16, PetalePanneaux.papier)
    readonly property string sombre: Svg.mel(t.plastique, .52, t.nuit)
    spacing: 2

    component Nom: Text {
        anchors.centerIn: parent; anchors.alignWhenCentered: false
        textFormat: Text.PlainText
        font.family: PetalePanneaux.mono; font.weight: Font.Bold; font.pixelSize: 13
    }
    Repeater {
        model: rang.bureaux.bureaux
        Item {
            id: touche
            required property var modelData
            readonly property bool actif: rang.bureaux.actif(modelData)
            readonly property bool nomme: rang.bureaux.montreNom(modelData)
            readonly property bool survole: zone.containsMouse && rang.bureaux.options.change_color_on_hover !== false
            readonly property string fond: modelData.urgent ? Svg.mel(rang.t.rouge, .85, "#ffffff") : rang.bureaux.occupe(modelData) ? rang.claire : rang.sombre
            width: Math.max(24, numero.implicitWidth + 12); height: 26
            Rectangle { y: 3; width: parent.width; height: 20; radius: 3; color: Svg.mel(rang.t.plastique, .2, "#000000") }      // le puits de la touche
            Rectangle {
                x: 1; y: touche.actif ? 5.5 : 3; width: parent.width - 2; height: 17; radius: 3
                color: touche.fond
                border.width: 1; border.color: touche.survole ? "#ffffff" : Svg.mel(touche.fond, .7, "#ffffff")
                Behavior on y { enabled: rang.bureaux.mouv.actif; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                Nom { id: numero; text: rang.bureaux.nom(touche.modelData); visible: touche.nomme; color: Svg.encreSur(touche.fond, rang.t.nuit, rang.t.jour) }
                Rectangle {                  // la lampe de la touche enfoncée
                    anchors.fill: parent; radius: 3
                    color: rang.lampe; border.width: 1; border.color: PetalePanneaux.accent
                    opacity: touche.actif ? 1 : 0; visible: opacity > 0
                    Behavior on opacity { enabled: rang.bureaux.mouv.actif; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Nom { text: numero.text; visible: touche.nomme; color: Svg.lisible(PetalePanneaux.accent, rang.lampe, PetalePanneaux.encre, 4.6) }
                }
            }
            BureauZone { id: zone; anchors.fill: parent; bureaux: rang.bureaux; bureau: touche.modelData }
        }
    }
}
