// Barre du thème Cyberjaune, les bureaux : cases de même largeur, tôle aux coins coupés sur le bureau affiché.
// La tôle glisse seule (x) ; elle porte sa propre copie des numéros, à l'encre sombre : ils se lisent aussi pendant le trajet.
import QtQuick

Item {
    id: rail
    required property var bureaux
    readonly property var barre: bureaux.barre
    readonly property var liste: bureaux.bureaux
    readonly property int affiche: liste.findIndex(b => bureaux.actif(b))
    readonly property real pas: Math.max(24, ...liste.map(b => Math.ceil(mesure.advanceWidth(bureaux.nom(b))) + 8))
    implicitWidth: liste.length * pas; implicitHeight: 24
    FontMetrics { id: mesure; font.family: "NC Rajdhani"; font.weight: Font.Bold; font.pixelSize: 16 }

    Repeater {
        model: rail.liste
        Item {
            id: bureau
            required property var modelData
            required property int index
            x: index * rail.pas; width: rail.pas; height: rail.height
            readonly property color encre: modelData.urgent ? rail.barre.teinte("on_error", "#111111") : rail.bureaux.occupe(modelData) || survole ? rail.barre.premierPlan
                                                            : rail.barre.teinte("on_surface_variant", Couleurs.texteSec)
            readonly property bool survole: zone.containsMouse && rail.bureaux.options.change_color_on_hover !== false
            PlaqueCyberjaune {
                visible: bureau.modelData.urgent
                x: 1; width: parent.width - 2; height: parent.height; hd: 6; bg: 6; epaisseur: 0
                fond: rail.barre.teinte("error", Couleurs.rouge)
            }
            Text {
                anchors.centerIn: parent; anchors.verticalCenterOffset: 1       // les chiffres de cette police sont un peu hauts
                visible: rail.bureaux.montreNom(bureau.modelData)
                text: rail.bureaux.nom(bureau.modelData); textFormat: Text.PlainText
                font: mesure.font; color: bureau.encre
            }
            Rectangle {                    // bureau vide, sans numéro
                visible: !rail.bureaux.montreNom(bureau.modelData)
                anchors.centerIn: parent; width: 6; height: 6
                color: "transparent"; border.width: 1; border.color: bureau.encre
            }
            Rectangle {
                visible: bureau.survole
                anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 2; width: 12; height: 2
                color: bureau.encre
            }
            BureauZone { id: zone; anchors.fill: parent; bureaux: rail.bureaux; bureau: bureau.modelData }
        }
    }
    Item {
        id: tole
        visible: rail.affiche >= 0
        x: Math.max(0, rail.affiche) * rail.pas; width: rail.pas; height: rail.height
        clip: true
        Behavior on x { enabled: rail.bureaux.mouv.actif; NumberAnimation { duration: rail.bureaux.mouv.dureeContour; easing.type: Easing.OutCubic } }
        PlaqueCyberjaune { anchors.fill: parent; hd: 6; bg: 6; epaisseur: 0; fond: rail.barre.teinte("primary", Couleurs.accent) }
        Item {
            x: -tole.x
            Repeater {
                model: rail.liste
                Text {
                    required property var modelData
                    required property int index
                    x: index * rail.pas; y: 1; width: rail.pas; height: rail.height
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    text: rail.bureaux.nom(modelData); textFormat: Text.PlainText
                    font: mesure.font; color: rail.barre.teinte("on_primary", Couleurs.surAccent)
                }
            }
        }
    }
}
