// Barre du thème Nord, la batterie : un bloc de glace aux coins cassés, plein de ce qu'il reste.
import QtQuick
import QtQuick.Shapes

Row {
    id: glacon
    required property var widget
    PaletteNord { id: c }
    // Batterie faible : le rouge de Noctalia n'a que 3:1 sur le papier de Nord, celui de l'île se lit
    readonly property color encre: Qt.colorEqual(widget.encre, widget.barre.premierPlan) ? widget.encre : c.danger
    spacing: 5
    Item {
        anchors.verticalCenter: parent.verticalCenter
        width: 27; height: 14
        component Bloc: Shape {
            property alias fond: trace.fillColor
            property alias trait: trace.strokeColor
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                id: trace
                strokeWidth: 1.3
                PathSvg { path: "M3.6 .7H23.4L26.3 3.6V10.4L23.4 13.3H3.6L.7 10.4V3.6Z" }
            }
        }
        Bloc { anchors.fill: parent; fond: "transparent"; trait: c.sec }
        Item {                                   // le plein, coupé à ce qu'il reste
            x: 3; y: 3; width: 21 * glacon.widget.pourcent / 100; height: 8
            clip: true
            Rectangle { width: 21; height: 8; radius: 1.5; color: glacon.encre }
        }
    }
    Ico {
        visible: glacon.widget.secteur
        anchors.verticalCenter: parent.verticalCenter
        width: 13; height: 13; taille: 13; nom: glacon.widget.enCharge ? "bolt" : "power"; color: glacon.encre
    }
    Text {
        visible: glacon.widget.montrerChiffre
        anchors.verticalCenter: parent.verticalCenter
        text: glacon.widget.valeur(false); textFormat: Text.PlainText
        color: glacon.encre; font.family: c.police; font.weight: glacon.widget.barre.graisse; font.pixelSize: glacon.widget.barre.tailleTexte
    }
}
