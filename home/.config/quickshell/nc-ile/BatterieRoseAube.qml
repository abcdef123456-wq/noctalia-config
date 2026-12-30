// Barre du thème Rose aube, la batterie : une petite fenêtre en arche ; le soleil y monte avec la charge.
import QtQuick
import QtQuick.Shapes

Row {
    id: jauge
    required property var widget
    spacing: 5
    PaletteRoseAube { id: c }
    Item {
        anchors.verticalCenter: parent.verticalCenter
        width: 24; height: 20
        Shape {
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "transparent"
                fillGradient: LinearGradient {
                    y1: 0; y2: 18
                    GradientStop { position: 0; color: c.ciel }
                    GradientStop { position: 1; color: c.soleil }
                }
                PathSvg { path: "M3 17.5V9Q3 1 12 1Q21 1 21 9V17.5Z" }
            }
        }
        Item {
            x: 4; y: 1; width: 16; height: 16
            clip: true
            Rectangle {
                x: 3; y: 16 - 14.5 * jauge.widget.pourcent / 100; width: 10; height: 10; radius: 5
                color: jauge.widget.encre === jauge.widget.barre.premierPlan ? c.soleilVif : jauge.widget.encre
                border.width: 1.2; border.color: jauge.widget.encre
            }
        }
        Shape {
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: jauge.widget.encre; strokeWidth: 1.4; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                PathSvg { path: "M3 17.5V9Q3 1 12 1Q21 1 21 9V17.5M1 18H23" }
            }
        }
    }
    Ico {
        visible: jauge.widget.secteur
        anchors.verticalCenter: parent.verticalCenter
        width: 13; height: 13; taille: 13; nom: jauge.widget.enCharge ? "bolt" : "power"; color: jauge.widget.encre
    }
    Text {
        visible: jauge.widget.montrerChiffre
        anchors.verticalCenter: parent.verticalCenter
        text: jauge.widget.valeur(false); textFormat: Text.PlainText
        color: jauge.widget.barre.premierPlan; font.family: jauge.widget.barre.police; font.pixelSize: jauge.widget.barre.tailleTexte; font.weight: jauge.widget.barre.graisse
    }
}
