// Barre du thème Nord, une pastille : une dalle qui flotte, bordée en dessous d'une tranche de glace comme la notification. La
// pilule du centre porte la petite crête de l'île ; tous les bouts sont cassés, aucun n'est droit.
import QtQuick
import QtQuick.Shapes
import "SommetsNord.js" as Relief

Item {
    id: dalle
    required property var pastille
    PaletteNord { id: c }
    readonly property string police: c.police
    readonly property int tailleTexte: 13
    readonly property real margeDebut: 4
    readonly property real margeFin: 4
    readonly property bool crete: pastille.cote === "center" && width > 150
    readonly property real biseau: Math.min(10, width / 5)
    readonly property real bas: height - 3.5          // le bas du dessus ; la tranche finit la hauteur

    component Tranche: ShapePath {
        property real de
        property real a
        property real yde: dalle.bas
        property real ya: dalle.bas
        strokeWidth: 0; strokeColor: "transparent"
        startX: de; startY: yde
        PathLine { x: a; y: ya }
        PathLine { x: a; y: ya + 3.5 }
        PathLine { x: de; y: yde + 3.5 }
    }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        Tranche { de: 0; a: dalle.biseau + .5; yde: dalle.bas - dalle.biseau * .65; fillColor: c.melange(c.accent, c.ombre, .62) }
        Tranche { de: dalle.biseau; a: dalle.width - dalle.biseau; fillColor: c.melange(c.accent, c.ombre, .74) }
        Tranche { de: dalle.width - dalle.biseau - .5; a: dalle.width; ya: dalle.bas - dalle.biseau * .65; fillColor: c.melange(c.accent, c.ombre, .95) }
        ShapePath {
            fillColor: c.papier; strokeColor: c.melange(c.accent, c.papier, .6); strokeWidth: 1
            PathSvg {
                path: dalle.crete ? Relief.cadre(dalle.width, dalle.bas + .5, dalle.biseau)
                    : Relief.dalle(dalle.width, dalle.bas + .5, dalle.biseau)
            }
        }
    }
}
