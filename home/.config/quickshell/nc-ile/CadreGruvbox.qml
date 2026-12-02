import QtQuick
import QtQuick.Shapes

Item {
    id: cadre
    required property string variante
    readonly property real coin: Math.min(16, width / 4, height / 2)
    readonly property real cran: Math.min(24, width / 4)

    // Deux pièces de boîtier emboîtées ; le même profil encadre les cartes ouvertes.
    Shape {
        anchors.fill: parent
        visible: cadre.variante === "cassette"
        ShapePath {
            fillColor: PetalePanneaux.fondDoux
            strokeColor: PetalePanneaux.filet
            startX: cadre.cran / 2; startY: 1
            PathLine { x: cadre.width - .5; y: 6 }
            PathLine { x: cadre.width - .5; y: cadre.height - 8 }
            PathLine { x: cadre.width - cadre.cran / 2; y: cadre.height - 8 }
            PathLine { x: cadre.width - cadre.cran / 2; y: cadre.height - .5 }
            PathLine { x: cadre.cran / 2; y: cadre.height - .5 }
            PathLine { x: cadre.cran / 2; y: 1 }
        }
        ShapePath {
            fillColor: PetalePanneaux.papier
            strokeColor: PetalePanneaux.filet
            startX: .5; startY: .5
            PathLine { x: cadre.width - cadre.cran; y: .5 }
            PathLine { x: cadre.width - cadre.cran; y: 6 }
            PathLine { x: cadre.width - .5; y: 6 }
            PathLine { x: cadre.width - .5; y: cadre.height - 9 }
            PathLine { x: cadre.width - cadre.cran / 2; y: cadre.height - 9 }
            PathLine { x: cadre.width - cadre.cran / 2; y: cadre.height - 5 }
            PathLine { x: .5; y: cadre.height - 5 }
            PathLine { x: .5; y: .5 }
        }
    }
    Rectangle {
        visible: cadre.variante === "cassette"
        x: 8; y: 2; width: Math.max(0, parent.width - cadre.cran - 12); height: 2
        color: PetalePanneaux.accent
    }

    Rectangle {
        anchors.fill: parent
        visible: cadre.variante === "cadran"
        radius: 3; color: PetalePanneaux.papier; border.color: PetalePanneaux.filet
        Rectangle {
            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
            anchors.margins: 2; height: 2; color: PetalePanneaux.accent
            Rectangle { anchors.left: parent.left; anchors.bottom: parent.bottom; width: 2; height: 6; color: parent.color }
            Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 2; height: 6; color: parent.color }
        }
    }

    Shape {
        anchors.fill: parent
        visible: cadre.variante === "kraft"
        ShapePath {
            fillColor: PetalePanneaux.papier
            strokeColor: PetalePanneaux.filet
            joinStyle: ShapePath.BevelJoin
            startX: .5; startY: .5
            PathLine { x: cadre.width - cadre.coin; y: .5 }
            PathLine { x: cadre.width - .5; y: cadre.coin }
            PathLine { x: cadre.width - .5; y: cadre.height - .5 }
            PathLine { x: .5; y: cadre.height - .5 }
            PathLine { x: .5; y: .5 }
        }
        ShapePath {
            fillColor: PetalePanneaux.rose
            strokeColor: PetalePanneaux.filet
            startX: cadre.width - cadre.coin; startY: .5
            PathLine { x: cadre.width - cadre.coin; y: cadre.coin }
            PathLine { x: cadre.width - .5; y: cadre.coin }
            PathLine { x: cadre.width - cadre.coin; y: .5 }
        }
    }
    Rectangle {
        visible: cadre.variante === "kraft"
        x: 1; y: parent.height - 2; width: Math.max(0, parent.width - 2); height: 1
        color: Qt.alpha(PetalePanneaux.ambre, .45)
    }
}
