// Barre du thème Brut, les bureaux : un rang de blocs. En béton, il y a des fenêtres ; foncé, le bureau est vide. Le bloc de couleur
// avance du rang et glisse seul (x) ; il porte sa propre copie des numéros, qui se lisent aussi pendant le trajet.
import QtQuick

Item {
    id: rang
    required property var bureaux
    readonly property var barre: bureaux.barre
    readonly property var liste: bureaux.bureaux
    readonly property int affiche: liste.findIndex(b => bureaux.actif(b))
    readonly property int pas: Math.max(26, ...liste.map(b => Math.ceil(mesure.advanceWidth(bureaux.nom(b))) + 10))
    readonly property int e: 6
    PaletteBrut { id: c }
    implicitWidth: liste.length * pas - 2 + e; implicitHeight: 24
    FontMetrics { id: mesure; font.family: c.gros; font.weight: Font.Black; font.pixelSize: 16 }

    component Numero: Text {
        width: rang.pas - 2; height: 24
        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText; font: mesure.font
    }
    Repeater {
        model: rang.liste
        BlocBrut {
            id: bloc
            required property var modelData
            required property int index
            readonly property bool plein: modelData.urgent || rang.bureaux.occupe(modelData)
            readonly property bool survole: zone.containsMouse && rang.bureaux.options.change_color_on_hover !== false
            x: index * rang.pas; width: rang.pas - 2; height: 24; e: rang.e
            genre: modelData.urgent ? "danger" : plein ? "beton" : "mortier"
            Rectangle { anchors.fill: parent; visible: bloc.survole; color: bloc.plein ? bloc.fonce : bloc.clair; opacity: .16 }
            Numero {
                visible: rang.bureaux.montreNom(bloc.modelData)
                text: rang.bureaux.nom(bloc.modelData); color: bloc.plein ? bloc.fonce : bloc.clair
            }
            BureauZone { id: zone; anchors.fill: parent; bureaux: rang.bureaux; bureau: bloc.modelData }
        }
    }
    BlocBrut {
        id: vif
        visible: rang.affiche >= 0
        genre: "choix"; e: rang.e
        x: Math.max(0, rang.affiche) * rang.pas; width: rang.pas - 2; height: 24
        Behavior on x { enabled: rang.bureaux.mouv.actif; NumberAnimation { duration: rang.bureaux.mouv.dureeContour; easing.type: Easing.OutCubic } }
        Item {
            anchors.fill: parent; clip: true
            Repeater {
                model: rang.liste
                Numero {
                    required property var modelData
                    required property int index
                    x: index * rang.pas - vif.x
                    text: rang.bureaux.nom(modelData); color: vif.surAccent
                }
            }
        }
    }
}
