// Barre du thème Océan, les bureaux : une rangée de hublots. Éclairé : il y a quelqu'un ; la lampe s'allume dans le bureau affiché.
import QtQuick
import "ImageSvg.js" as Svg

Row {
    id: pont
    required property var bureaux
    readonly property var barre: bureaux.barre
    readonly property string laiton: Svg.mel(PetalePanneaux.ambre, .76, PetalePanneaux.danger)
    readonly property color nuit: PetalePanneaux.papier
    readonly property color veille: Svg.mel(PetalePanneaux.accent, .3, PetalePanneaux.papier)
    spacing: 5

    component Nom: Text {
        anchors.centerIn: parent; anchors.alignWhenCentered: false
        textFormat: Text.PlainText
        font.family: "NC Jost"; font.weight: Font.DemiBold; font.pixelSize: 13
    }
    Repeater {
        model: pont.bureaux.bureaux
        Item {
            id: hublot
            required property var modelData
            readonly property bool actif: pont.bureaux.actif(modelData)
            readonly property bool occupe: pont.bureaux.occupe(modelData)
            readonly property bool nomme: pont.bureaux.montreNom(modelData)
            readonly property bool survole: zone.containsMouse && pont.bureaux.options.change_color_on_hover !== false
            width: Math.max(21, numero.implicitWidth + 11); height: 21
            Rectangle {
                anchors.fill: parent; radius: 10.5
                color: hublot.modelData.urgent ? pont.barre.teinte("error", Couleurs.rouge) : hublot.occupe ? pont.veille : pont.nuit
                border.width: 1.8; border.color: hublot.survole ? PetalePanneaux.encre : pont.laiton
            }
            Nom {
                id: numero
                text: pont.bureaux.nom(hublot.modelData); visible: hublot.nomme
                color: hublot.modelData.urgent ? pont.barre.teinte("on_error", "#111111") : hublot.occupe ? PetalePanneaux.encre : PetalePanneaux.secondaire
            }
            Rectangle {                      // la lampe, et le numéro à l'encre qui se lit dessus
                anchors.fill: parent; radius: 10.5
                color: PetalePanneaux.accent; border.width: 1.8; border.color: PetalePanneaux.encre
                opacity: hublot.actif ? 1 : 0; scale: hublot.actif ? 1 : .6; visible: opacity > 0
                Behavior on opacity { enabled: pont.bureaux.mouv.actif; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on scale { enabled: pont.bureaux.mouv.actif; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Nom { text: numero.text; visible: hublot.nomme; color: PetalePanneaux.surAccent }
            }
            BureauZone { id: zone; anchors.fill: parent; bureaux: pont.bureaux; bureau: hublot.modelData }
        }
    }
}
