// Barre du thème Dracula, le fond : le mur d'enceinte du château. Des créneaux vers l'écran, un cordon dessous, un socle au pied.
// En haut de l'écran, le mur est retourné : les créneaux restent du côté des fenêtres.
import QtQuick

Item {
    id: mur
    required property var bande
    readonly property int creneau: 5
    readonly property int nombre: Math.max(2, Math.round((width + 9) / 23))      // un merlon entier à chaque bout
    readonly property real pas: (width + 9) / nombre
    readonly property color filet: bande.teinte("outline", Couleurs.gris4)
    transform: Scale { origin.y: mur.height / 2; yScale: mur.bande.barre.position === "top" ? -1 : 1 }

    Repeater {
        model: mur.nombre
        Rectangle {
            required property int index
            x: Math.round(index * mur.pas); width: Math.round(index * mur.pas + mur.pas - 9) - x; height: mur.creneau + 2
            color: mur.filet
            Rectangle { x: 1; y: 1; width: parent.width - 2; height: parent.height; color: mur.bande.couleurFond }
        }
    }
    Rectangle { y: mur.creneau; width: mur.width; height: mur.height - y; color: mur.bande.couleurFond }
    Repeater {
        model: mur.nombre - 1
        Rectangle {
            required property int index
            x: Math.round(index * mur.pas + mur.pas - 9) - 1; y: mur.creneau; width: Math.round((index + 1) * mur.pas) - x + 1; height: 1
            color: mur.filet
        }
    }
    Image {                                // l'appareil de pierre, là où rien n'est écrit
        readonly property real debut: (mur.bande.centre.width > 0 ? Math.max(mur.bande.centre.x + mur.bande.centre.width, mur.bande.debut.x + mur.bande.debut.width) : mur.bande.debut.x + mur.bande.debut.width) + 24
        readonly property real finesse: Screen.devicePixelRatio
        x: debut; y: 8; width: Math.max(0, (mur.bande.fin.width > 0 ? mur.bande.fin.x : mur.width) - 24 - debut) * finesse; height: 21 * finesse
        scale: 1 / finesse; transformOrigin: Item.TopLeft
        fillMode: Image.TileHorizontally; horizontalAlignment: Image.AlignLeft
        sourceSize: Qt.size(Math.round(184 * finesse), Math.round(21 * finesse))
        source: "data:image/svg+xml," + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="736" height="84" viewBox="0 0 184 21"><path d="M6 1.5H34V8M62 10.5H88V4M104 17.5H140V11M150 3.5H172M20 14.5H40V20" fill="none" stroke="' + mur.filet + '" stroke-opacity=".55"/></svg>')
    }
    Rectangle { y: mur.height - 3; width: mur.width; height: 3; color: Qt.darker(mur.bande.couleurFond, 1.35) }
}
