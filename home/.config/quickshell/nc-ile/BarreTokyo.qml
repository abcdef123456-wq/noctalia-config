// Barre du bas du thème Tokyo, « Le train » : les applis ouvertes derrière la longue vitre d'une rame, posée sur son rail.
// Les pastilles de la barre du haut gardent le fond commun.
import QtQuick
import QtQuick.Shapes

Item {
    id: rame
    required property var pastille
    readonly property bool enGare: pastille.nom === "t-taches" && pastille.barre.position === "bottom"
    readonly property int margeDebut: enGare ? 10 : 0      // une cabine à chaque bout
    readonly property int margeFin: margeDebut

    Rectangle {                              // comme fondCommun de PastilleBarre.qml
        anchors.fill: parent
        visible: rame.pastille.capsule && !rame.enGare
        radius: rame.pastille.groupe?.radius ?? rame.pastille.widget.capsule_radius ?? rame.pastille.barre.capsule_radius ?? Math.min(width, height) / 2
        color: rame.pastille.fondCapsule
        border.color: rame.pastille.bordure; border.width: rame.pastille.epaisseurBordure
    }

    Loader {
        anchors.fill: parent
        active: rame.enGare
        sourceComponent: Item {
            id: train
            readonly property int l: Math.round(width)
            readonly property int h: Math.round(height)
            readonly property color caisse: Qt.alpha(rame.pastille.fondCapsule, 1)
            readonly property color ligne: rame.pastille.teinte("primary", Couleurs.accent)
            readonly property color trait: Qt.tint(caisse, Qt.alpha(rame.pastille.encre, .3))
            readonly property bool nuit: caisse.hslLightness < rame.pastille.encre.hslLightness
            readonly property color vitre: Qt.tint(caisse, nuit ? "#8c000000" : "#a6ffffff")
            readonly property color dessous: Qt.tint(caisse, nuit ? "#b3000000" : Qt.alpha(rame.pastille.encre, .75))

            Rectangle { x: -14; y: train.h + 3; width: train.l + 28; height: 2; radius: 1; color: train.trait }       // le rail
            Repeater {                       // les bogies
                model: train.l > 320 ? [24, Math.round(train.l / 2), train.l - 24] : [24, train.l - 24]
                Item {
                    required property int modelData
                    x: modelData; y: train.h
                    Rectangle { x: -13; y: -2; width: 26; height: 4; radius: 1; color: train.dessous }
                    Repeater { model: [-7, 7]; Rectangle { required property int modelData; x: modelData - 4; y: -4.5; width: 8; height: 8; radius: 4; color: train.dessous; border.width: 1; border.color: train.trait } }
                }
            }
            Repeater {                       // sur le toit
                model: train.l > 150 ? [.3, .7] : [.5]
                Rectangle { required property real modelData; x: Math.round(train.l * modelData) - 13; y: -4; width: 26; height: 4; radius: 1; color: train.caisse; border.width: 1; border.color: train.trait }
            }
            Shape {
                width: train.l; height: train.h
                preferredRendererType: Shape.CurveRenderer
                ShapePath {                  // la caisse et ses deux nez
                    fillColor: train.caisse; strokeColor: train.trait; strokeWidth: 1
                    PathSvg { path: `M10 -1.5H${train.l - 10}C${train.l - 4} -1.5 ${train.l - 3} 3 ${train.l - 1.5} 14L${train.l - .5} ${train.h - 7}Q${train.l - .5} ${train.h + .5} ${train.l - 7} ${train.h + .5}H7Q.5 ${train.h + .5} .5 ${train.h - 7}L1.5 14C3 3 4 -1.5 10 -1.5Z` }
                }
                ShapePath {                  // la bande de la ligne
                    fillColor: train.ligne; strokeWidth: -1
                    PathSvg { path: `M1.1 ${train.h - 3.5}H${train.l - 1.1}Q${train.l - 2.2} ${train.h - .8} ${train.l - 4.5} ${train.h - .7}H4.5Q2.2 ${train.h - .8} 1.1 ${train.h - 3.5}Z` }
                }
                ShapePath {                  // les pare-brise
                    fillColor: train.vitre; strokeWidth: -1
                    PathSvg { path: `M14 2.5V15.5H4.2Q5.6 2.5 9.6 2.5ZM${train.l - 14} 2.5V15.5H${train.l - 4.2}Q${train.l - 5.6} 2.5 ${train.l - 9.6} 2.5Z` }
                }
            }
            Rectangle { x: 17; y: 2.5; width: train.l - 34; height: train.h - 7; radius: 5; color: train.vitre }
        }
    }
}
