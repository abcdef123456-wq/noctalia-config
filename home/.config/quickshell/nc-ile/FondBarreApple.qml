// Barre du thème Apple, le fond : rien entre les gouttes de verre du thème. Si la personne redonne un fond à sa barre, une lame de
// verre plus claire vers le haut, avec un filet de lumière sur sa tranche, du côté des fenêtres.
import QtQuick

Rectangle {
    id: verre
    required property var bande
    readonly property bool enBas: bande.barre.position === "bottom"
    readonly property color teinte: bande.couleurFond
    visible: teinte.a > 0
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
