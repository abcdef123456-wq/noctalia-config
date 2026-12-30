// Barre du thème Rose aube, une pastille : la jardinière de la notification, couchée au bas de l'écran. Un bac de bois peint,
// un poteau à boule de chaque côté ; celle des applications a un rosier à chaque bout.
import QtQuick
import QtQuick.Window
import Quickshell
import "FleursRoseAube.js" as Fleurs

Item {
    id: dessin
    required property var pastille
    readonly property string police: c.police
    readonly property int tailleTexte: 14
    readonly property bool fleurie: pastille.cote === "center"
    readonly property real margeDebut: fleurie ? 34 : 2
    readonly property real margeFin: margeDebut
    readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio

    PaletteRoseAube { id: c }
    component Poteau: Item {
        width: 9; height: dessin.height
        Rectangle { x: 1; y: parent.height - 3; width: 7; height: 3; radius: 1; color: c.melange(c.accent, .5, c.papier); border.width: 1; border.color: c.arete }
        Rectangle { y: 1; width: 9; height: parent.height - 3; radius: 2; color: c.papier; border.width: 1; border.color: c.arete }
        Rectangle { x: 3; y: 7; width: 3; height: parent.height - 14; radius: 1; color: "transparent"; border.width: 1; border.color: c.moulure }
        Rectangle {
            x: 1; y: -5; width: 7; height: 7; radius: 3.5; border.width: 1; border.color: c.arete
            gradient: Gradient {
                GradientStop { position: 0; color: c.melange(c.accent, .24, c.papier) }
                GradientStop { position: 1; color: c.melange(c.accent, .72, c.papier) }
            }
        }
    }
    component Rosier: Image {
        width: 46; height: 26; y: -5
        asynchronous: true
        sourceSize: Qt.size(Math.round(92 * dessin.finesse), Math.round(52 * dessin.finesse))        // deux fois plus fine : nette même entre deux pixels
        source: Fleurs.touffe(46, 26, [["f", 13, 12, 14, -30, "sombre"], ["f", 24, 10, 14, -12, "sombre"], ["f", 10, 12, 14, 104, "feuille"], ["f", 18, 13, 13, 58, "sombre"], ["f", 27, 10, 15, 22, "feuille", 1],
            ["r", 11, 9.5, 7.6, 10, "rose"], ["r", 24.5, 9.5, 6, 70, "rosePale"], ["r", 17, 17, 4.6, 20, "coeur"], ["r", 34, 7.5, 3.8, 30, "rose"]], c.teintes)
    }

    OmbreSakura { x: 4; y: 8; width: dessin.width - 8; height: dessin.height - 6; flou: 5; force: .3; rayon: 4 }
    Rectangle {
        x: 5; y: 1; width: dessin.width - 10; height: dessin.height - 3
        color: c.papier; border.width: 1; border.color: c.arete
    }
    Rectangle { x: 2; y: -1; width: dessin.width - 4; height: 5; radius: 1.5; color: c.melange(c.accent, .24, c.papier); border.width: 1; border.color: c.arete }
    Poteau {}
    Poteau { x: dessin.width - 9 }
    Rosier { visible: dessin.fleurie; x: 5 }
    Rosier { visible: dessin.fleurie; x: dessin.width - 57; mirror: true }
}
