// Barre du thème Apple, le fond : une lame de verre d'un bord à l'autre, plus claire vers le haut, avec un filet de lumière sur sa
// tranche, du côté des fenêtres.
import QtQuick

Rectangle {
    id: verre
    required property var bande
    readonly property bool enBas: bande.barre.position === "bottom"
    readonly property color teinte: bande.couleurFond
    radius: bande.barre.radius ?? 12
    gradient: Gradient {
        GradientStop { position: 0; color: Qt.tint(verre.teinte, Qt.alpha("white", .07)) }
        GradientStop { position: 1; color: verre.teinte }
    }
    Rectangle {
        x: verre.radius; width: parent.width - 2 * x; height: 1
        y: verre.enBas ? 0 : parent.height - 1
        color: Qt.alpha(PetalePanneaux.encre, .13)
    }
}
