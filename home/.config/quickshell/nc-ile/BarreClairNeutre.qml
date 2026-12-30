// Barre du thème Clair neutre, une pastille : la bande de papier est pliée entre deux groupes, un côté à la lumière et l'autre
// à l'ombre, comme la feuille du lanceur. Les plis vont du même pas depuis chaque bout vers l'île.
import QtQuick
import "ImageSvg.js" as Svg

Item {
    id: volet
    required property var pastille
    readonly property string police: c.police
    readonly property int tailleTexte: 13
    readonly property bool creux: pastille.nom === "plateau"
    readonly property real debord: ((pastille.barre.thickness ?? 40) - height) / 2       // de la pastille au bord de la bande
    readonly property int sens: pastille.cote === "start" ? 1 : pastille.cote === "end" ? -1 : 0
    PaletteClairNeutre { id: c }

    Item {                                   // le pli : l'ombre meurt sur l'arête, la lumière repart de l'autre côté
        visible: volet.sens !== 0
        x: volet.sens > 0 ? volet.width + pli : -pli
        y: -volet.debord; height: volet.height + 2 * volet.debord - 1
        readonly property real pli: Math.round((volet.pastille.barre.widget_spacing ?? 12) / 2)
        Rectangle {
            x: -width; width: parent.pli; height: parent.height
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.alpha(c.ombre(.24), 0) }
                GradientStop { position: 1; color: c.ombre(.24) }
            }
        }
        Rectangle { width: 3; height: parent.height; color: c.blanc }
    }

    // La zone de notification : une fenêtre découpée dans le papier. Ses icônes viennent des applications, presque toujours
    // claires : le fond reste foncé, ou moyen quand les icônes du thème sont elles aussi foncées (palette de nuit).
    Rectangle {
        visible: volet.creux
        anchors.fill: parent; anchors.margins: 3
        radius: 2
        color: c.jour ? c.accent : Svg.mel(c.encre, .4, c.papier)
        Rectangle { width: parent.width; height: 2; radius: 1; color: Qt.alpha("black", .3) }
    }
}
