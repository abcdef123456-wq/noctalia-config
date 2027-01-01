// Barre du thème Gruvbox, les bureaux : les touches de présélection du poste. Claire, il y a des fenêtres ; foncée, le bureau est vide.
// La touche allumée glisse seule (x) ; elle emporte le numéro du bureau affiché, qui n'est écrit que là.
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
                visible: preselection.index !== clavier.affiche && clavier.bureaux.montreNom(preselection.modelData)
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
        visible: clavier.affiche >= 0
        property real glisse: Math.max(0, clavier.affiche) * clavier.pas
        // Un bureau vide disparaît dès qu'on le quitte : le repère reste dans la rangée
        x: Math.min(glisse, Math.max(0, clavier.liste.length - 1) * clavier.pas); width: clavier.pas - 2; height: 24
        Behavior on glisse { enabled: clavier.bureaux.mouv.actif; NumberAnimation { duration: clavier.bureaux.mouv.dureeContour; easing.type: Easing.OutCubic } }
        Touche { ton: c.accent; enfoncee: true }
        Numero { y: 1; text: clavier.affiche >= 0 ? clavier.bureaux.nom(clavier.liste[clavier.affiche]) : ""; color: PetalePanneaux.surAccent }
    }
}
