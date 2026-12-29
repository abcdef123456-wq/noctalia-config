// Perspective du thème Vaporwave (lanceur et notification) : tourne un dessin plat autour de son pivot, vu depuis un point de
// fuite, comme une vraie boîte posée devant toi. rx (bascule) ou ry (pivote), jamais les deux ensemble.
import QtQuick

Matrix4x4 {
    property real cx: 0                  // pivot, dans le dessin
    property real cy: 0
    property real fx: 0                  // point de fuite, dans le dessin
    property real fy: 0
    property real rx: 0
    property real ry: 0
    property real tx: 0                  // déplacement ; tz : vers toi
    property real ty: 0
    property real tz: 0
    property real recul: 1300            // distance de l'œil
    matrix: {
        const a = rx * Math.PI / 180, b = ry * Math.PI / 180, ca = Math.cos(a), cb = Math.cos(b)
        const wx = Math.sin(b) / recul, wy = -Math.sin(a) / recul, w = 1 - tz / recul - wx * cx - wy * cy
        return Qt.matrix4x4(cb + fx * wx, fx * wy, 0, tx + cx - cb * cx + fx * (w - 1),
                            fy * wx, ca + fy * wy, 0, ty + cy - ca * cy + fy * (w - 1),
                            0, 0, 1, 0,
                            wx, wy, 0, w)
    }
}
