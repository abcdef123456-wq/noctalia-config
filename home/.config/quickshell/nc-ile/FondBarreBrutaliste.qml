// Barre du thème Brut, le fond : un mur de béton banché, et une poutre à chaque bout, à la largeur de ce qu'elle porte. Les deux
// poutres avancent du mur ; on voit le côté qu'elles tournent vers l'île, qui garde le milieu pour elle.
import QtQuick

Item {
    id: mur
    required property var bande
    readonly property int bout: 12               // du contenu au bout de la poutre
    readonly property int saillie: 8
    PaletteBrut { id: c }

    Rectangle { anchors.fill: parent; color: c.mur }
    Image { anchors.fill: parent; source: "assets/beton.png"; fillMode: Image.Tile }
    Repeater {                                   // un joint de coffrage tous les 160 px, comptés depuis le milieu, et ses trous
        model: 2 * Math.ceil(mur.width / 320) + 1
        Item {
            required property int index
            x: Math.round(mur.width / 2 + (index - Math.ceil(mur.width / 320) + .5) * 160); height: mur.height
            visible: [mur.bande.debut, mur.bande.centre, mur.bande.fin].every(r => !(r.width > 0) || x < r.x - 44 || x > r.x + r.width + 44)      // jamais à moitié caché
            Rectangle { width: 1; height: parent.height; color: "#33000000" }
            Rectangle { x: 1; width: 1; height: parent.height; color: "#40ffffff" }
            Repeater { model: [-14, 11]; Rectangle { required property int modelData; x: modelData; y: 18; width: 5; height: 5; radius: 2.5; color: "#8c111111" } }
        }
    }
    Rectangle { width: parent.width; height: 1; color: "#4dffffff" }

    Repeater {
        model: [mur.bande.debut, mur.bande.centre, mur.bande.fin]
        Item {
            id: poutre
            required property var modelData
            required property int index
            readonly property real gauche: index === 0 ? 0 : modelData.x - mur.bout
            visible: modelData.width > 0
            x: gauche; width: (index === 2 ? mur.width : modelData.x + modelData.width + mur.bout) - gauche; height: 37
            Rectangle {                          // son ombre sur le mur
                readonly property int large: mur.saillie + 5
                x: poutre.index > 0 ? -large : 0; width: parent.width + large * (poutre.index === 1 ? 2 : 1); y: 0; height: 40; color: "#47000000"
            }
            Repeater {                           // les côtés, vers le milieu de l'écran
                model: 2
                Rectangle {
                    required property int index
                    visible: index ? poutre.index < 2 : poutre.index > 0
                    x: index ? poutre.width : -mur.saillie; width: mur.saillie; height: 37; antialiasing: true
                    color: c.nuit ? c.beton(.30) : c.beton(.40)
                    transform: Matrix4x4 { matrix: Qt.matrix4x4(1, 0, 0, 0, index ? -.5 : .5, 1, 0, index ? 0 : -mur.saillie / 2, 0, 0, 1, 0, 0, 0, 0, 1) }
                }
            }
            Rectangle { anchors.fill: parent; color: c.poutre }
        }
    }
}
