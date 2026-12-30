// Barre du thème Vaporwave, les bureaux : l'étiquette de la cassette, avec ses bandes de couleur et ses numéros penchés. Un bureau où
// il y a des fenêtres est teinté ; la couleur vive glisse seule (x) et porte sa propre copie des numéros, qui se lisent en route.
import QtQuick

Rectangle {
    id: etiquette
    required property var bureaux
    readonly property var barre: bureaux.barre
    readonly property var liste: bureaux.bureaux
    readonly property int affiche: liste.findIndex(b => bureaux.actif(b))
    readonly property int pas: Math.max(20, ...liste.map(b => Math.ceil(mesure.advanceWidth(bureaux.nom(b))) + 4))
    readonly property bool rayee: !(barre.compact && liste.length > 7)      // à l'étroit, la place est aux numéros
    readonly property int debut: rayee ? 28 : 4
    PaletteVaporwave { id: c }
    implicitWidth: debut + liste.length * pas + 4; implicitHeight: 25
    radius: 2; color: c.clair
    FontMetrics { id: mesure; font.family: c.titre; font.italic: true; font.weight: 850; font.pixelSize: 14 }

    component Biais: Rectangle {             // penché autour de son milieu
        height: 22; antialiasing: true
        transform: Matrix4x4 { matrix: Qt.matrix4x4(1, -.3, 0, 3.3, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
    }
    component Numero: Text {
        width: etiquette.pas; height: 22
        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText; font: mesure.font
    }
    Repeater {
        model: etiquette.rayee ? 4 : 0
        Biais { required property int index; x: 5 + index * 6; width: 4; color: c.raies[index] }
    }
    Repeater {
        model: etiquette.liste
        Item {
            id: titre
            required property var modelData
            required property int index
            readonly property bool survole: zone.containsMouse && etiquette.bureaux.options.change_color_on_hover !== false
            x: etiquette.debut + index * etiquette.pas; width: etiquette.pas; height: 22
            Biais {
                x: 1; width: parent.width - 2
                color: titre.modelData.urgent ? c.danger
                    : Qt.alpha(c.sombre, (etiquette.bureaux.occupe(titre.modelData) ? .17 : 0) + (titre.survole ? .14 : 0))
            }
            Numero {
                visible: etiquette.bureaux.montreNom(titre.modelData)
                text: etiquette.bureaux.nom(titre.modelData)
                color: titre.modelData.urgent ? c.papier : c.sombre
            }
            BureauZone { id: zone; anchors.fill: parent; bureaux: etiquette.bureaux; bureau: titre.modelData }
        }
    }
    Item {
        id: vive
        visible: etiquette.affiche >= 0
        x: etiquette.debut + Math.max(0, etiquette.affiche) * etiquette.pas; width: etiquette.pas; height: 22
        Behavior on x { enabled: etiquette.bureaux.mouv.actif; NumberAnimation { duration: etiquette.bureaux.mouv.dureeContour; easing.type: Easing.OutCubic } }
        Biais { x: 1; width: parent.width - 2; color: c.accent }
        Item {
            width: etiquette.pas; height: 22; clip: true
            Repeater {
                model: etiquette.liste
                Numero {
                    required property var modelData
                    required property int index
                    x: etiquette.debut + index * etiquette.pas - vive.x
                    text: etiquette.bureaux.nom(modelData); color: PetalePanneaux.surAccent
                }
            }
        }
    }
    Rectangle { y: 22; width: parent.width; height: 3; bottomLeftRadius: 2; bottomRightRadius: 2; gradient: c.filet }
}
