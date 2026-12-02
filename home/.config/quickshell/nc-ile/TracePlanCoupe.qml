pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes

Shape {
    id: trace
    required property real progression
    objectName: "nc-spotlight-trace-plan-de-coupe"
    readonly property real bord: 1.5
    readonly property real l: Math.max(0, width - 2 * bord)
    readonly property real h: Math.max(0, height - 2 * bord)
    readonly property real distance: (l + h) * Math.max(0, Math.min(1, (progression - .10) / .55))
    opacity: Math.min(1, (1 - progression) / .35)

    ShapePath {
        strokeWidth: 1; strokeColor: PetalePanneaux.bleuSoleil
        fillColor: "transparent"; capStyle: ShapePath.FlatCap
        PathSvg {
            path: {
                const b = trace.bord, l = trace.l, h = trace.h, d = trace.distance
                const dx = Math.min(d, l), dy = Math.min(Math.max(0, d - l), h)
                const m = Math.min(6, l / 2, h / 2)
                return `M ${b} ${b+m} V ${b} H ${b+dx} v ${dy}
                        M ${b+l} ${b+h-m} V ${b+h} H ${b+l-dx} v ${-dy}
                        M ${b+2} ${b+m/2+2} h ${m} m ${-m/2} ${-m/2} v ${m}
                        M ${b+l-2} ${b+h-m/2-2} h ${-m} m ${m/2} ${m/2} v ${-m}`
            }
        }
    }
}
