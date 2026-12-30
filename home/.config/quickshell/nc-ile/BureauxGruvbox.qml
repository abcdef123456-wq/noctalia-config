// Barre du thème Gruvbox, les bureaux : les touches de présélection du poste. Claire, il y a des fenêtres ; foncée, le bureau est vide.
// La touche allumée glisse seule (x) ; elle porte sa propre copie des numéros, qui se lisent aussi pendant le trajet.
import QtQuick

Item {
    id: clavier
    required property var bureaux
    readonly property var barre: bureaux.barre
    readonly property var liste: bureaux.bureaux
    readonly property int affiche: liste.findIndex(b => bureaux.actif(b))
    readonly property int pas: Math.max(25, ...liste.map(b => Math.ceil(mesure.advanceWidth(bureaux.nom(b))) + 12))
    PaletteGruvbox { id: c }
    implicitWidth: liste.length * pas - 2; implicitHeight: 24
    FontMetrics { id: mesure; font.family: c.police; font.weight: Font.Bold; font.pixelSize: 16 }

    component Touche: Rectangle {            // le chant de la touche, puis son dessus
        property color ton
        property bool enfoncee: false
        property bool plate: false
        width: clavier.pas - 2; height: 24; radius: 3; color: plate ? ton : c.mel(ton, "black", .55)
        Rectangle { y: parent.enfoncee ? 1 : 0; width: parent.width; height: 22; radius: 3; color: parent.ton }
    }
    component Numero: Text {
        height: 22; width: clavier.pas - 2
        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText; font: mesure.font
    }
    Repeater {
        model: clavier.liste
        Touche {
            id: preselection
            required property var modelData
            required property int index
            readonly property bool pleine: modelData.urgent || clavier.bureaux.occupe(modelData)
            readonly property bool survole: zone.containsMouse && clavier.bureaux.options.change_color_on_hover !== false
            readonly property color encre: pleine ? c.sur(ton) : PetalePanneaux.encre
            x: index * clavier.pas
            plate: !pleine
            ton: modelData.urgent ? c.danger : pleine ? c.facade : c.mel(PetalePanneaux.encre, c.cadran, (survole ? .12 : 0) + (c.nuit ? .16 : .06))
            Numero {
                visible: clavier.bureaux.montreNom(preselection.modelData)
                text: clavier.bureaux.nom(preselection.modelData)
                color: preselection.encre
            }
            Rectangle {                      // survol : un filet sur la touche
                visible: preselection.survole
                x: 4; y: 18; width: parent.width - 8; height: 2; radius: 1; color: preselection.encre
            }
            BureauZone { id: zone; anchors.fill: parent; bureaux: clavier.bureaux; bureau: preselection.modelData }
        }
    }
    Item {
        id: lampe
        visible: clavier.affiche >= 0
        x: Math.max(0, clavier.affiche) * clavier.pas; width: clavier.pas - 2; height: 24
        clip: true
        Behavior on x { enabled: clavier.bureaux.mouv.actif; NumberAnimation { duration: clavier.bureaux.mouv.dureeContour; easing.type: Easing.OutCubic } }
        Touche { ton: c.accent; enfoncee: true }
        Item {
            x: -lampe.x
            Repeater {
                model: clavier.liste
                Numero {
                    required property var modelData
                    required property int index
                    x: index * clavier.pas; y: 1
                    text: clavier.bureaux.nom(modelData); color: PetalePanneaux.surAccent
                }
            }
        }
    }
}
