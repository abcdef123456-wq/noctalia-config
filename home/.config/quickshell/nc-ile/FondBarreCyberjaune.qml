// Barre du thème Cyberjaune, le fond : la porte du conteneur, couchée. Un vantail par rangée de pastilles, à la largeur de son
// contenu, et les deux barres de verrouillage entre eux. Là où il n'y a rien, on voit le fond d'écran.
import QtQuick

Item {
    id: porte
    required property var bande
    readonly property color papier: bande.couleurFond
    readonly property color filet: bande.teinte("outline", Couleurs.gris4)
    readonly property color barreau: bande.teinte("on_surface_variant", Couleurs.texteSec)
    readonly property int bord: 10                         // du contenu au bord du vantail
    readonly property bool milieu: bande.centre.width > 0
    readonly property var vantaux: [                       // [début, fin] de chacun ; vide : replié sur son bord
        [0, bande.debut.width > 0 ? bande.debut.x + bande.debut.width + bord : 0],
        [bande.centre.x - bord, bande.centre.x + bande.centre.width + bord],
        [bande.fin.width > 0 ? bande.fin.x - bord : width, width]]

    Repeater {
        model: 3
        PlaqueCyberjaune {
            required property int index
            readonly property var place: porte.vantaux[index]
            visible: index === 1 ? porte.milieu : place[1] > place[0]
            x: place[0] + 1; y: 1; width: place[1] - place[0] - 2; height: porte.height - 2
            hd: 9; bg: 9; fond: porte.papier; trait: porte.filet
        }
    }
    Repeater {
        model: porte.milieu ? 2 : 1
        Item {
            id: verrou
            required property int index
            readonly property real debut: porte.vantaux[index][1]
            x: debut; width: porte.vantaux[porte.milieu ? index + 1 : 2][0] - debut; height: porte.height
            visible: width > 24
            Repeater {
                model: [-5, 5]
                Rectangle {
                    required property int modelData
                    y: verrou.height / 2 + modelData - 1; width: verrou.width; height: 2
                    color: porte.barreau
                    Rectangle { anchors.fill: parent; anchors.topMargin: -1; anchors.bottomMargin: -1; z: -1; color: porte.papier }     // lisible sur tout fond d'écran
                }
            }
            Repeater {                                     // manchons, contre les vantaux
                model: 2
                PlaqueCyberjaune {
                    required property int index
                    x: index ? verrou.width - width : 0; anchors.verticalCenter: parent.verticalCenter
                    width: 7; height: 20
                    hd: index ? 0 : 4; bd: hd; hg: index ? 4 : 0; bg: hg
                    fond: porte.barreau; trait: porte.papier; epaisseur: 1
                }
            }
        }
    }
}
