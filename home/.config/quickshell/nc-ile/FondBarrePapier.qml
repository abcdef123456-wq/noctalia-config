// Barre du thème Papier, le fond : une feuille de l'éphéméride du verrou, tenue par sa reliure en haut et détachée en bas suivant
// ses trous. Le bord compte un nombre entier de trous : il finit pareil des deux côtés.
import QtQuick
import Quickshell
import "ImageSvg.js" as Svg

Item {
    id: page
    required property var bande
    PalettePapier { id: c }
    readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property int dents: Math.max(1, Math.round(width / 8))
    readonly property string bord: {
        const cote = (width / dents - 5) / 2
        return `M0 0H${width}V${height - 4.5}` + `h${-cote}a2.5 2.5 0 0 1 -5 0h${-cote}`.repeat(dents) + "Z"
    }
    Image {
        width: page.width; height: page.height
        mirrorVertically: page.bande.position === "bottom"
        sourceSize: Qt.size(Math.round(width * page.finesse), Math.round(height * page.finesse))
        source: width > 0 ? Svg.image(4 * width, 4 * height, `<path d="${page.bord}" transform="translate(0 1.500)" fill="#000" fill-opacity=".16"/><path d="${page.bord}" fill="${PetalePanneaux.papier}"/>`
                                      + `<path d="M0 0H${width}V3H0Z" fill="${c.reliure}"/>`, `0 0 ${width} ${height}`) : ""
    }
}
