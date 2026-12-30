// Barre du thème Vaporwave, une pastille : une cassette vue par la tranche, comme celles du lanceur. Une coque striée aux deux bouts ;
// l'étiquette, à gauche, est celle des bureaux (BureauxVaporwave.qml).
import QtQuick

Rectangle {
    id: tranche
    required property var pastille
    PaletteVaporwave { id: c }
    readonly property string police: c.titre
    readonly property int tailleTexte: 12
    readonly property bool nuit: pastille.fondCapsule.hslLightness < .5
    readonly property color relief: c.melange(pastille.encre, .3, color)
    readonly property real margeDebut: pastille.capsule ? 0 : 13
    readonly property real margeFin: pastille.capsule ? 2 : 13
    radius: 5
    color: nuit ? c.melange(pastille.fondCapsule, .62, "black") : Qt.rgba(pastille.fondCapsule.r, pastille.fondCapsule.g, pastille.fondCapsule.b, 1)
    border.width: 1; border.color: relief

    Repeater {
        model: [4, 7, tranche.width - 8.5, tranche.width - 5.5]
        Rectangle { required property real modelData; x: modelData; y: 8; width: 1.5; height: tranche.height - 16; color: tranche.relief }
    }
}
