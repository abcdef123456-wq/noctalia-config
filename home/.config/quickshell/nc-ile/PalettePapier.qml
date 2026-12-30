// Barre du thème Papier : les lettres et les papiers du lanceur, de la notification et de l'éphéméride du verrou.
import QtQuick
import "ImageSvg.js" as Svg

QtObject {
    readonly property string police: Qt.fontFamilies().includes("NC Papier") ? "NC Papier" : PetalePanneaux.titre
    readonly property bool sombre: PetalePanneaux.papier.hslLightness < .5
    readonly property color feuille: sombre ? Svg.mel(PetalePanneaux.encre, .1, PetalePanneaux.papier) : Svg.mel("#ffffff", .7, PetalePanneaux.papier)
    readonly property color reliure: sombre ? Svg.mel(PetalePanneaux.encre, .6, PetalePanneaux.papier) : PetalePanneaux.encre
    readonly property color trait: Svg.mel(PetalePanneaux.secondaire, .75, PetalePanneaux.papier)
    readonly property color rouge: Svg.lisible(PetalePanneaux.accent, feuille, PetalePanneaux.encre, 4.5)
    readonly property color urgent: PetalePanneaux.danger
    readonly property color surUrgent: Svg.encreSur(urgent, PetalePanneaux.papier, PetalePanneaux.encre)
}
