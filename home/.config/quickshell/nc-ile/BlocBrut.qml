// Un bloc du thème Brut (lanceur et notification) : une face, son dessus et son côté droit, vus d'en bas à gauche. Rien que des
// rectangles, penchés par une transformation : le bloc se déplace sans être redessiné. Couleurs mêlées depuis la palette ;
// le béton est toujours du côté clair, même quand un fond d'écran inverse la palette.
import QtQuick

Item {
    id: b
    property string genre: "beton"       // beton, noir, choix (accent) ou danger
    property real e: 14                  // profondeur, vers le haut à droite
    property bool dessus: true
    property bool cote: true
    property int grain: -1               // un numéro : du grain de béton, différent d'un bloc à l'autre
    readonly property bool droit: PetalePanneaux.encre.hslLightness > PetalePanneaux.papier.hslLightness
    readonly property color clair: droit ? PetalePanneaux.encre : PetalePanneaux.papier
    readonly property color fonce: droit ? PetalePanneaux.papier : PetalePanneaux.encre
    readonly property color plein: genre === "danger" ? PetalePanneaux.danger : PetalePanneaux.accent
    // Dessus, face, côté, creux
    readonly property var tons: genre === "beton" ? [beton(.95), beton(.80), beton(.46), beton(.30)]
        : genre === "noir" ? [beton(.22), fonce, Qt.tint(fonce, Qt.alpha("black", .45)), "black"]
        : [Qt.tint(plein, Qt.alpha("white", .28)), plein, Qt.tint(fonce, Qt.alpha(plein, .62)), Qt.tint(fonce, Qt.alpha(plein, .45))]
    function beton(part) { return Qt.tint(fonce, Qt.alpha(clair, part)) }

    Rectangle {
        visible: b.dessus
        y: -height; width: parent.width; height: b.e / 2; color: b.tons[0]; antialiasing: true
        transform: Matrix4x4 { matrix: Qt.matrix4x4(1, -2, 0, b.e, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
    }
    Rectangle {
        visible: b.cote
        x: parent.width; width: b.e; height: parent.height; color: b.tons[2]; antialiasing: true
        transform: Matrix4x4 { matrix: Qt.matrix4x4(1, 0, 0, 0, -.5, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
    }
    Rectangle { anchors.fill: parent; color: b.tons[1] }
    Image {
        visible: b.grain >= 0
        anchors.fill: parent; source: "assets/beton.png"; fillMode: Image.Tile
        horizontalAlignment: b.grain % 2 ? Image.AlignRight : Image.AlignLeft
        verticalAlignment: [Image.AlignTop, Image.AlignVCenter, Image.AlignBottom][Math.max(0, b.grain >> 1) % 3]
    }
}
