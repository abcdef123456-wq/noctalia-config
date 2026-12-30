// Barre du thème Synthwave, une pastille : l'arrière de la voiture des notifications. Le contenu est derrière une vitre noire, la
// date sur la plaque d'immatriculation, avec le soleil de la pilule ; les bureaux sont les feux (BureauxSynthwave.qml).
import QtQuick
import QtQuick.Shapes

Item {
    id: dessin
    required property var pastille
    readonly property string police: PetalePanneaux.titre
    readonly property int tailleTexte: 13
    readonly property bool plaque: pastille.nom === "jour"
    readonly property real margeDebut: plaque ? 32 : 0
    readonly property real margeFin: plaque ? 12 : 0

    PaletteSynthwave { id: c }

    Rectangle { x: 12; y: dessin.height - 6; width: 20; height: 7; radius: 2.5; color: c.nuit }          // les roues
    Rectangle { x: dessin.width - 32; y: dessin.height - 6; width: 20; height: 7; radius: 2.5; color: c.nuit }
    Shape {
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            fillGradient: LinearGradient {
                y1: 0; y2: dessin.height - 2
                GradientStop { position: 0; color: c.melange(c.accent, .86, c.papier) }
                GradientStop { position: .5; color: c.melange(c.accent, .56, c.papier) }
                GradientStop { position: 1; color: c.melange(c.accent, c.jour ? .7 : .34, "black") }
            }
            PathSvg { path: `M12 0H${dessin.width - 12}Q${dessin.width - 5} 0 ${dessin.width - 4} 6L${dessin.width} ${dessin.height - 11}Q${dessin.width + .5} ${dessin.height - 2} ${dessin.width - 9} ${dessin.height - 2}H9Q-.5 ${dessin.height - 2} 0 ${dessin.height - 11}L4 6Q5 0 12 0Z` }
        }
        ShapePath { strokeWidth: 1.2; strokeColor: c.melange("white", .7, c.accent); PathSvg { path: `M8 1.400Q9.500 .7 12 .7H${dessin.width - 12}Q${dessin.width - 9.5} .7 ${dessin.width - 8} 1.400` } }
        ShapePath {                          // la vitre
            strokeWidth: 1; strokeColor: c.melange(c.accent, .3, "black"); fillColor: c.vitre
            PathSvg { path: `M12 4.500H${dessin.width - 12}Q${dessin.width - 9} 4.500 ${dessin.width - 8.4} 7.500L${dessin.width - 5.5} ${dessin.height - 10}Q${dessin.width - 5} ${dessin.height - 6} ${dessin.width - 9} ${dessin.height - 6}H9Q5 ${dessin.height - 6} 5.500 ${dessin.height - 10}L8.400 7.500Q9 4.500 12 4.500Z` }
        }
    }
    Item {
        visible: dessin.plaque
        x: 14; y: 5; width: dessin.width - 28; height: dessin.height - 11.5
        Rectangle { anchors.fill: parent; radius: 3; color: c.encre }
        Rectangle { anchors.fill: parent; anchors.margins: 1.5; radius: 2; color: "transparent"; border.width: 1; border.color: Qt.alpha(c.papier, .35) }
        Shape {
            x: 13; y: (parent.height - 15) / 2
            preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeWidth: -1; fillColor: c.lire(c.accent, c.encre, c.papier); PathSvg { path: c.soleil } }
        }
    }
}
