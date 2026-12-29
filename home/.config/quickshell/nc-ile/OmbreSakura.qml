// Ombre portée des papiers du thème Sakura : voiles empilés (RectangularShadow demande Qt 6.9, Debian 13 a Qt 6.8), gardés
// en une image : elle bouge avec son papier sans être recalculée.
import QtQuick

Item {
    id: o
    property real flou: 24
    property real force: .2
    property real rayon: 3
    property int voiles: 28
    readonly property color teinte: PetalePanneaux.encre.hslLightness < .5 ? PetalePanneaux.encre : "black"
    Item {
        id: image
        readonly property real marge: Math.ceil(o.flou * 1.35)
        anchors.fill: parent; anchors.margins: -marge
        layer.enabled: true; layer.smooth: true
        Repeater {
            model: o.voiles
            Rectangle {
                required property int index
                readonly property real part: (index + .5) / o.voiles
                readonly property real bord: o.flou * 1.35 * (1 - 2 * part)
                anchors.fill: parent; anchors.margins: image.marge - bord
                radius: Math.max(o.rayon, bord + o.flou / 2)
                color: Qt.alpha(o.teinte, o.force * (1 - Math.cos(2 * Math.PI * part)) / o.voiles)     // presque un flou gaussien
            }
        }
    }
}
