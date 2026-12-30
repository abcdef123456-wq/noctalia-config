// Barre du thème Pluie verte, les bureaux : des numéros, et le rond dans l'eau de la notification autour du bureau affiché, là où
// tombe la goutte. Le rond glisse (x) d'un numéro à l'autre ; aucun tracé ne change.
import QtQuick
import QtQuick.Shapes

Item {
    id: eau
    required property var bureaux
    readonly property var barre: bureaux.barre
    readonly property var liste: bureaux.bureaux
    readonly property int affiche: liste.findIndex(b => bureaux.actif(b))
    readonly property real pas: Math.max(27, ...liste.map(b => Math.ceil(mesure.advanceWidth(bureaux.nom(b))) + 14))
    implicitWidth: liste.length * pas; implicitHeight: 34
    FontMetrics { id: mesure; font.family: PetalePanneaux.mono; font.pixelSize: 14; font.weight: Font.DemiBold }

    Item {
        objectName: "nc-pluie-rond"
        visible: eau.affiche >= 0
        x: Math.max(0, eau.affiche) * eau.pas; width: eau.pas; height: 34
        Behavior on x { enabled: eau.bureaux.mouv.actif; NumberAnimation { duration: eau.bureaux.mouv.dureeContour; easing.type: Easing.OutCubic } }
        Rectangle {
            x: parent.width / 2 - .75; width: 1.5; height: 7
            gradient: Gradient { GradientStop { position: 0; color: Qt.alpha(PetalePanneaux.accent, .1) } GradientStop { position: 1; color: PetalePanneaux.accent } }
        }
        Repeater {
            model: 2
            Shape {
                id: rond
                required property int index
                readonly property real a: eau.pas / 2 + (index ? -1 : 3)
                readonly property real b: index ? 10 : 13
                x: eau.pas / 2 - a; y: 17 - b; width: 2 * a; height: 2 * b
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: rond.index ? PetalePanneaux.accent : Qt.alpha(PetalePanneaux.sarcelle, .55); strokeWidth: rond.index ? 1.25 : 1
                    fillColor: rond.index ? eau.barre.teinte("surface", Couleurs.fond) : "transparent"
                    PathAngleArc { centerX: rond.a; centerY: rond.b; radiusX: rond.a - .7; radiusY: rond.b - .7; startAngle: 0; sweepAngle: 360 }
                }
            }
        }
    }
    Repeater {
        model: eau.liste
        Item {
            id: cel
            required property var modelData
            required property int index
            readonly property bool actif: eau.bureaux.actif(modelData)
            readonly property bool nomme: eau.bureaux.montreNom(modelData)
            readonly property color encre: modelData.urgent ? eau.barre.teinte("error", Couleurs.rouge) : actif ? PetalePanneaux.accent
                : eau.bureaux.occupe(modelData) || zone.containsMouse && eau.bureaux.options.change_color_on_hover !== false ? PetalePanneaux.encre : PetalePanneaux.secondaire
            x: index * eau.pas; width: eau.pas; height: 34
            Text {
                anchors.centerIn: parent
                visible: cel.nomme
                text: eau.bureaux.nom(cel.modelData); textFormat: Text.PlainText
                font: mesure.font; color: cel.encre
            }
            BureauZone { id: zone; anchors.fill: parent; bureaux: eau.bureaux; bureau: cel.modelData }
        }
    }
}
