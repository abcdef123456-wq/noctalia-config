// Papier du thème Clair neutre, commun au lanceur et à la notification : la même feuille, à la lumière ou à l'ombre d'un pli.
import QtQuick

QtObject {
    readonly property color papier: PetalePanneaux.papier
    readonly property color encre: PetalePanneaux.encre
    readonly property color sec: PetalePanneaux.secondaire
    readonly property color accent: PetalePanneaux.accent
    readonly property color danger: PetalePanneaux.danger
    readonly property bool jour: papier.hslLightness > encre.hslLightness
    readonly property color teinte: jour ? melange(encre, .5, accent) : "black"      // celle des ombres
    readonly property color blanc: lumiere(.95)
    readonly property string police: PetalePanneaux.corps

    function melange(a, part, b) { return Qt.tint(b, Qt.alpha(a, part)) }
    function lumiere(force) { return melange("white", jour ? force : force * .1, papier) }
    function ombre(force) { return melange(teinte, jour ? force : Math.min(.6, force * 2), papier) }
}
