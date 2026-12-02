import QtQuick
import QtQuick.Shapes

Item {
    id: cadre
    required property string variante
    property color fond: PetalePanneaux.papier
    readonly property bool cartouche: variante === "cartouche"
    readonly property bool estampe: variante === "estampe"

    Rectangle {
        anchors.fill: parent
        visible: !cadre.estampe
        radius: cadre.cartouche ? 2 : 14
        color: cadre.fond
        border.color: PetalePanneaux.filet
    }
    Loader {
        anchors.fill: parent
        active: cadre.estampe
        sourceComponent: Shape {
            preferredRendererType: Shape.CurveRenderer
            id: vague
            readonly property real coin: Math.min(12, width / 3, height / 2)
            ShapePath {
                strokeWidth: 1; strokeColor: PetalePanneaux.filet
                fillColor: cadre.fond
                startX: .5; startY: vague.coin + .5
                PathQuad { x: vague.coin; y: 5; controlX: .5; controlY: 5 }
                PathCubic {
                    x: vague.width - vague.coin; y: 2.5
                    control1X: vague.width * .37; control1Y: 5
                    control2X: vague.width * .57; control2Y: .5
                }
                PathQuad { x: vague.width - .5; y: vague.coin; controlX: vague.width - .5; controlY: 3 }
                PathLine { x: vague.width - .5; y: vague.height - vague.coin }
                PathQuad { x: vague.width - vague.coin; y: vague.height - .5; controlX: vague.width - .5; controlY: vague.height - .5 }
                PathLine { x: vague.coin; y: vague.height - .5 }
                PathQuad { x: .5; y: vague.height - vague.coin; controlX: .5; controlY: vague.height - .5 }
                PathLine { x: .5; y: vague.coin + .5 }
            }
        }
    }
    Loader {
        anchors.fill: parent
        active: cadre.cartouche && cadre.width >= 22
        sourceComponent: Item {
            Rectangle {
                anchors.fill: parent; anchors.margins: 3
                color: "transparent"; border.color: PetalePanneaux.fondDoux
            }
            Repeater {
                model: 4
                Item {
                    id: coin
                    required property int index
                    x: index % 2 ? parent.width - width - 2 : 2
                    y: index >= 2 ? parent.height - height - 2 : 2
                    width: 8; height: 8
                    Rectangle {
                        y: coin.index >= 2 ? 7 : 0
                        width: 8; height: 1; color: PetalePanneaux.accent
                    }
                    Rectangle {
                        x: coin.index % 2 ? 7 : 0
                        width: 1; height: 8; color: PetalePanneaux.accent
                    }
                }
            }
        }
    }
}
