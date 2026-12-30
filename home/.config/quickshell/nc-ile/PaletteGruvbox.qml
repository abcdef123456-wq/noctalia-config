// Couleurs et police communes à la barre du thème Gruvbox : façade claire, cadran foncé, bois entre l'ambre et le rouge.
// Les mêmes rôles que le tuner (LanceurGruvbox.qml), dans une palette sombre comme dans une claire.
import QtQuick
import "ThemeAgents.js" as ThemeAgents

QtObject {
    readonly property bool nuit: PetalePanneaux.papier.hslLightness < .5
    readonly property color clair: nuit ? PetalePanneaux.encre : PetalePanneaux.papier
    readonly property color fonce: nuit ? PetalePanneaux.papier : PetalePanneaux.encre
    readonly property color accent: PetalePanneaux.accent
    readonly property color ambre: nuit ? PetalePanneaux.ambre : mel(PetalePanneaux.ambre, clair, .45)      // il se lit sur le cadran
    readonly property color facade: mel(clair, bois(.8), .9)
    readonly property color verre: mel(fonce, "black", nuit ? .78 : .92)
    readonly property color cadran: nuit ? verre : mel(clair, "white", .6)      // celui de la barre : les widgets communs y écrivent à l'encre du thème
    readonly property color danger: PetalePanneaux.danger
    readonly property string police: Qt.fontFamilies().includes("NC Barlow") ? "NC Barlow" : PetalePanneaux.titre
    function mel(a, b, part) { return Qt.tint(b, Qt.alpha(a, part)) }        // part de a dans b
    function sur(c) { return ThemeAgents.contraste(clair, c) > ThemeAgents.contraste(fonce, c) ? clair : fonce }      // l'écriture sur une touche
    function bois(part) { return mel(mel(PetalePanneaux.ambre, PetalePanneaux.danger, .62), "black", part) }
}
