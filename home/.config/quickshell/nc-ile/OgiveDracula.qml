// Une ouverture du château (barre du thème Dracula) : en lancette, ou à l'arc surbaissé de la pilule. Posée sur son bas.
import QtQuick
import QtQuick.Shapes

Shape {
    id: ouverture
    property bool lancette: false
    property real epaule: lancette ? 10 : 9                // là où l'arc quitte les montants
    property color fond: "transparent"
    property color trait: "transparent"
    property real epaisseur: 1
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        fillColor: ouverture.fond
        strokeColor: ouverture.trait; strokeWidth: ouverture.epaisseur > 0 ? ouverture.epaisseur : -1
        joinStyle: ShapePath.RoundJoin
        PathSvg {
            readonly property real l: ouverture.width
            readonly property real e: ouverture.epaule
            path: ouverture.lancette ? `M0 ${ouverture.height}V${e}C0 ${e * .5} ${l * .3} ${e * .2} ${l / 2} 0C${l * .7} ${e * .2} ${l} ${e * .5} ${l} ${e}V${ouverture.height}Z`
                                     : `M0 ${ouverture.height}V${e}C0 1 ${l * .18} 0 ${l / 2} 0S${l} 1 ${l} ${e}V${ouverture.height}Z`
        }
    }
}
