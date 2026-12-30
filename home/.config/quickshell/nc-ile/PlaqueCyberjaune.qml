// Plaque aux coins coupés du thème Cyberjaune : hg, hd, bd, bg, la coupe de chaque coin (haut gauche, haut droit…).
import QtQuick
import QtQuick.Shapes

Shape {
    id: s
    property real hg: 0
    property real hd: 0
    property real bd: 0
    property real bg: 0
    property color fond: PetalePanneaux.papier
    property color trait: PetalePanneaux.filet
    property real epaisseur: 2           // 0 : sans trait
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        fillColor: s.fond
        strokeColor: s.trait; strokeWidth: s.epaisseur > 0 ? s.epaisseur : -1
        joinStyle: ShapePath.MiterJoin
        PathSvg {
            path: `M${s.hg} 0H${s.width - s.hd}L${s.width} ${s.hd}V${s.height - s.bd}L${s.width - s.bd} ${s.height}H${s.bg}L0 ${s.height - s.bg}V${s.hg}Z`
        }
    }
}
