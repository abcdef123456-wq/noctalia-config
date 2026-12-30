// Barre du thème Gruvbox, la batterie : un vumètre. L'aiguille est à droite quand elle est pleine, dans le rouge quand elle est faible.
import QtQuick
import QtQuick.Shapes

Row {
    id: vumetre
    required property var widget
    // Batterie faible : le rouge de l'île, lisible dans toutes les palettes
    readonly property color encre: Qt.colorEqual(widget.encre, widget.barre.premierPlan) ? widget.encre : c.danger
    PaletteGruvbox { id: c }
    spacing: 5
    function angle(part) { return -46 + 82 * part / 100 }      // de l'aiguille, 0 debout
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 36; height: 24; radius: 3; color: "black"
        Rectangle {
            id: cadran
            x: 1; y: 1; width: 34; height: 22; radius: 2; color: c.facade; clip: true
            Shape {
                preferredRendererType: Shape.CurveRenderer
                ShapePath {                  // l'échelle
                    strokeColor: c.fonce; strokeWidth: 1.4; fillColor: "transparent"
                    PathAngleArc { centerX: 17; centerY: 24; radiusX: 17; radiusY: 17; startAngle: vumetre.angle(vumetre.widget.seuil) + 272; sweepAngle: 306 - startAngle }
                }
                ShapePath {                  // la zone rouge, jusqu'au seuil d'alerte
                    strokeColor: c.mel(c.danger, "black", .8); strokeWidth: 3.4; fillColor: "transparent"
                    PathAngleArc { centerX: 17; centerY: 24; radiusX: 16; radiusY: 16; startAngle: 224; sweepAngle: vumetre.angle(vumetre.widget.seuil) + 270 - startAngle }
                }
            }
            Rectangle {
                x: 16.2; y: 5; width: 1.6; height: 19; antialiasing: true
                color: c.fonce
                transformOrigin: Item.Bottom; rotation: vumetre.angle(vumetre.widget.pourcent)
            }
            Rectangle { x: 12.5; y: 18; width: 9; height: 9; radius: 4.5; color: c.fonce }
        }
    }
    Ico {
        visible: vumetre.widget.secteur
        anchors.verticalCenter: parent.verticalCenter
        width: 13; height: 13; taille: 13; nom: vumetre.widget.enCharge ? "bolt" : "power"; color: vumetre.encre
    }
    Text {
        visible: vumetre.widget.montrerChiffre
        anchors.verticalCenter: parent.verticalCenter
        text: vumetre.widget.valeur(false); textFormat: Text.PlainText
        color: vumetre.encre; font.family: c.police; font.weight: vumetre.widget.barre.graisse; font.pixelSize: vumetre.widget.barre.tailleTexte
    }
}
