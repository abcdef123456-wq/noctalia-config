// Barre du thème Pluie verte, une pastille : des mots au sec, écartés de l'averse (FondBarrePluieVerte.qml) ; trois filets la
// séparent de la suivante. Sur une barre flottante, chaque pastille est un cadre qui goutte, comme la pilule.
import QtQuick

Item {
    id: abri
    required property var pastille
    readonly property string police: PetalePanneaux.mono
    readonly property int tailleTexte: 12
    readonly property bool seule: !(pastille.barre.background_opacity > 0)
    readonly property int margeDebut: seule ? 8 : 4
    readonly property int margeFin: margeDebut
    readonly property color papier: pastille.teinte("surface", Couleurs.fond)

    Rectangle {
        // jusqu'au bord de l'écran, ou jusqu'à la pastille suivante ; la bande fait 40, la pluie 33
        readonly property real avant: abri.pastille.cote === "start" && abri.pastille.premier ? abri.pastille.barre.padding ?? 12 : 0
        readonly property real apres: !abri.pastille.dernier ? abri.pastille.barre.widget_spacing ?? 6 : abri.pastille.cote === "end" ? abri.pastille.barre.padding ?? 12 : 0
        visible: !abri.seule
        x: -avant; y: abri.height / 2 - 20; width: abri.width + avant + apres; height: abri.pastille.barre.position === "bottom" ? 40 : 32
        color: abri.papier
        Repeater {
            model: abri.pastille.dernier ? [] : [-5, 0, 5]
            Rectangle {
                required property int modelData
                x: parent.width - parent.apres / 2 + modelData - .625; y: modelData ? 8 : 0; width: 1.25; height: parent.height - y
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.alpha(PetalePanneaux.sarcelle, .1) }
                    GradientStop { position: 1; color: Qt.alpha(PetalePanneaux.sarcelle, .7) }
                }
            }
        }
    }
    Rectangle {
        visible: abri.seule
        y: abri.height / 2 - 12.5; width: abri.width; height: 25
        color: abri.papier; border.width: 1; border.color: PetalePanneaux.filet
        Repeater {
            model: abri.seule ? Math.max(2, Math.floor(abri.width / 8.5)) : 0
            Rectangle {
                required property int index
                x: Math.round((parent.width - 1) * (index + 1) / (Math.floor(parent.width / 8.5) + 1)); y: parent.height
                width: 1; height: [3, 5, 2, 4, 2, 5][index % 6]
                color: index % 3 === 1 ? PetalePanneaux.sarcelle : PetalePanneaux.filet
            }
        }
    }
}
