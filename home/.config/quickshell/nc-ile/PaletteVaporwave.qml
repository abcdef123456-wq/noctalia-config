// Couleurs et polices communes au lanceur et à la notification du thème Vaporwave : une cassette a une coque sombre et une
// étiquette claire, avec une palette sombre comme avec une claire.
import QtQuick

QtObject {
    readonly property color papier: PetalePanneaux.papier
    readonly property color encre: PetalePanneaux.encre
    readonly property color sec: PetalePanneaux.secondaire
    readonly property color accent: PetalePanneaux.accent
    readonly property color accent2: PetalePanneaux.sarcelle
    readonly property bool jour: papier.hslLightness > encre.hslLightness
    readonly property color clair: jour ? papier : encre
    readonly property color sombre: jour ? encre : papier
    readonly property color coque: melange(sombre, .72, "black")
    readonly property color trait: melange(clair, .26, sombre)          // reliefs de la coque
    readonly property color danger: PetalePanneaux.danger
    readonly property color fondDanger: jour ? papier : melange(danger, .14, papier)
    readonly property var raies: [accent, melange(accent, .66, accent2), melange(accent, .33, accent2), accent2]
    readonly property Gradient filet: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: PetalePanneaux.accent }
        GradientStop { position: 1; color: PetalePanneaux.sarcelle }
    }
    readonly property string titre: Qt.fontFamilies().includes("NC Inter Italique") ? "NC Inter Italique" : PetalePanneaux.titre
    readonly property string incrustation: Qt.fontFamilies().includes("NC VT323") ? "NC VT323" : PetalePanneaux.mono
    function melange(a, part, b) { return Qt.tint(b, Qt.alpha(a, part)) }
}
