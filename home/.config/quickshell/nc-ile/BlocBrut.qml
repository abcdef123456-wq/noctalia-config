// Un bloc du thème Brut (lanceur et notification) : une face, son dessus et son côté droit, vus d'en bas à gauche. Rien que des
// rectangles, penchés par une transformation : le bloc se déplace sans être redessiné. C'est aussi la palette du thème : le
// béton et le noir restent des gris neutres, et l'accent garde la teinte de la palette en cours, à pleine couleur.
import QtQuick
import "ThemeAgents.js" as ThemeAgents

Item {
    id: b
    property string genre: "beton"       // beton, parpaing (plus sombre), mortier, noir, choix (accent) ou danger
    property real e: 14                  // profondeur, vers le haut à droite
    property bool dessus: true
    property bool cote: true
    property int grain: -1               // un numéro : du grain de béton, différent d'un bloc à l'autre
    readonly property color clair: "#f5f5f5"
    readonly property color fonce: "#111111"
    readonly property color accent: {
        const a = PetalePanneaux.accent, teinte = a.hsvSaturation * a.hsvValue < .12 ? .15 : a.hslHue      // presque gris : le jaune du thème
        let c = Qt.hsla(teinte, 1, .5, 1)
        for (let l = .51; l < .7 && ThemeAgents.contraste(c, sur(c)) < 4.5; l += .01) c = Qt.hsla(teinte, 1, l, 1)
        return c
    }
    readonly property color surAccent: sur(accent)
    readonly property color trait: ThemeAgents.contraste(accent, fonce) < 3 ? clair : accent      // l'accent posé sur le noir ; un bleu pur s'y perd
    readonly property color danger: "#ff8a80"      // fixe : celui de la palette tire vers la teinte du fond (rose sur un bleu)
    readonly property color plein: genre === "danger" ? danger : accent
    // Dessus, face, côté, creux
    readonly property var tons: genre === "beton" ? [beton(.95), beton(.80), beton(.46), beton(.30)]
        : genre === "parpaing" ? [beton(.86), beton(.72), beton(.42), beton(.30)]
        : genre === "mortier" ? [beton(.30), beton(.30), beton(.22), beton(.22)]
        : genre === "noir" ? [beton(.22), fonce, Qt.tint(fonce, Qt.alpha("black", .45)), "black"]
        : [Qt.tint(plein, Qt.alpha("white", .28)), plein, Qt.tint(fonce, Qt.alpha(plein, .62)), Qt.tint(fonce, Qt.alpha(plein, .45))]
    function beton(part) { return Qt.tint(fonce, Qt.alpha(clair, part)) }
    function sur(c) { return ThemeAgents.contraste(c, fonce) >= ThemeAgents.contraste(c, "#ffffff") ? fonce : "#ffffff" }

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
