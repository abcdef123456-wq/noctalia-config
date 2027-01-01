// Barre du thème Cyberjaune, les bureaux : cases de même largeur, tôle aux coins coupés sur le bureau affiché.
// La tôle glisse seule (x) ; elle emporte le numéro du bureau affiché, qui n'est écrit que là.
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
            id: cel
            required property var modelData
            required property int index
            x: index * rail.pas; width: rail.pas; height: rail.height
            readonly property color encre: modelData.urgent ? rail.barre.teinte("on_error", "#111111") : rail.bureaux.occupe(modelData) || survole ? rail.barre.premierPlan
                                                            : rail.barre.teinte("on_surface_variant", Couleurs.texteSec)
            readonly property bool survole: zone.containsMouse && rail.bureaux.options.change_color_on_hover !== false
            PlaqueCyberjaune {
                visible: cel.modelData.urgent
                x: 1; width: parent.width - 2; height: parent.height; hd: 6; bg: 6; epaisseur: 0
                fond: rail.barre.teinte("error", Couleurs.rouge)
            }
            Text {
                anchors.centerIn: parent; anchors.verticalCenterOffset: 1       // les chiffres de cette police sont un peu hauts
                visible: cel.index !== rail.affiche && rail.bureaux.montreNom(cel.modelData)
                text: rail.bureaux.nom(cel.modelData); textFormat: Text.PlainText
                font: mesure.font; color: cel.encre
            }
            Rectangle {                    // bureau vide, sans numéro
                visible: cel.index !== rail.affiche && !rail.bureaux.montreNom(cel.modelData)
                anchors.centerIn: parent; width: 6; height: 6
                color: "transparent"; border.width: 1; border.color: cel.encre
            }
            Rectangle {
                visible: cel.survole
                anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 2; width: 12; height: 2
                color: cel.encre
            }
            BureauZone { id: zone; anchors.fill: parent; bureaux: rail.bureaux; bureau: cel.modelData }
        }
    }
    Item {
        visible: rail.affiche >= 0
        property real glisse: Math.max(0, rail.affiche) * rail.pas
        // Un bureau vide disparaît dès qu'on le quitte : le repère reste dans la rangée
        x: Math.min(glisse, Math.max(0, rail.liste.length - 1) * rail.pas); width: rail.pas; height: rail.height
        Behavior on glisse { enabled: rail.bureaux.mouv.actif; NumberAnimation { duration: rail.bureaux.mouv.dureeContour; easing.type: Easing.OutCubic } }
        PlaqueCyberjaune { anchors.fill: parent; hd: 6; bg: 6; epaisseur: 0; fond: rail.barre.teinte("primary", Couleurs.accent) }
        Text {
            y: 1; width: parent.width; height: parent.height
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            text: rail.affiche >= 0 ? rail.bureaux.nom(rail.liste[rail.affiche]) : ""; textFormat: Text.PlainText
            font: mesure.font; color: rail.barre.teinte("on_primary", Couleurs.surAccent)
        }
    }
}
