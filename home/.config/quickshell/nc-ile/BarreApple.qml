// Barre du thème Apple, une pastille : une goutte de verre de la même famille que l'île, comme les boutons du centre de contrôle.
// Le verre est plus clair en haut, et la lumière accroche ses deux tranches. Une bordure choisie par la personne reste telle quelle.
import QtQuick

Item {
    id: goutte
    required property var pastille
    readonly property string police: PetalePanneaux.corps
    readonly property int tailleTexte: 13
    readonly property bool bordee: pastille.epaisseurBordure > 0

    component Tranche: Rectangle {
        required property real force
        x: verre.radius * .7; width: parent.width - 2 * x; height: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Qt.alpha("white", 0) }
            GradientStop { position: .5; color: Qt.alpha("white", force) }
            GradientStop { position: 1; color: Qt.alpha("white", 0) }
        }
    }
    Rectangle {
        id: verre
        anchors.fill: parent
        visible: goutte.pastille.capsule
        radius: goutte.pastille.groupe?.radius ?? goutte.pastille.widget.capsule_radius ?? goutte.pastille.barre.capsule_radius ?? Math.min(width, height) / 2
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.tint(goutte.pastille.fondCapsule, Qt.alpha("white", .13)) }
            GradientStop { position: .55; color: goutte.pastille.fondCapsule }
        }
        border.width: goutte.bordee ? goutte.pastille.epaisseurBordure : 1
        border.color: goutte.bordee ? goutte.pastille.bordure : Qt.alpha(PetalePanneaux.encre, .15)
        Tranche { visible: !goutte.bordee; y: 0; force: .5 }
        Tranche { visible: !goutte.bordee; y: parent.height - 1; force: .2 }
    }
}
