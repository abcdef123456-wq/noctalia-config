// Barre du thème Clair neutre, la batterie : une bandelette pliée en cinq, encrée aussi loin que la charge.
import QtQuick
import QtQuick.Shapes
import "ImageSvg.js" as Svg

Row {
    id: ruban
    required property var widget
    PaletteClairNeutre { id: c }
    readonly property bool faible: !Qt.colorEqual(widget.encre, widget.barre.premierPlan)
    readonly property color encre: faible ? Svg.lisible(c.danger, c.ombre(.05), c.encre, 4.6) : widget.encre
    spacing: 6
    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: .8
        Repeater {
            model: 5
            Shape {
                id: volet
                required property int index
                readonly property bool plein: index === 0 || index * 20 + 10 <= ruban.widget.pourcent
                width: 4; height: 13
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: -1
                    fillColor: !volet.plein ? c.ombre(.26) : volet.index % 2 ? c.melange(ruban.encre, .78, c.papier) : ruban.encre
                    PathSvg { path: volet.index % 2 ? "M0 2.500L4 0V10.500L0 13Z" : "M0 0L4 2.500V13L0 10.500Z" }
                }
            }
        }
    }
    Ico {
        visible: ruban.widget.secteur
        anchors.verticalCenter: parent.verticalCenter
        width: 13; height: 13; taille: 13; nom: ruban.widget.enCharge ? "bolt" : "power"; color: ruban.encre
    }
    Text {
        visible: ruban.widget.montrerChiffre
        anchors.verticalCenter: parent.verticalCenter
        text: ruban.widget.valeur(false); textFormat: Text.PlainText
        color: ruban.encre; font.family: c.police; font.weight: ruban.widget.barre.graisse; font.pixelSize: ruban.widget.barre.tailleTexte
    }
}
