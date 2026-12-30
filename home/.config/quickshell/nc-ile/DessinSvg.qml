// Dessin complexe et fixe, gardé en une seule image : il se déplace, tourne ou s'efface sans être recalculé. « contenu » : les
// balises SVG, en unités de « cadre », le morceau du plan qu'il montre.
import QtQuick

Image {
    required property string contenu
    property rect cadre: Qt.rect(0, 0, width, height)
    property real finesse: 1                 // échelle des parents
    x: cadre.x; y: cadre.y; width: cadre.width; height: cadre.height
    sourceSize: Qt.size(Math.ceil(cadre.width * finesse * Screen.devicePixelRatio), Math.ceil(cadre.height * finesse * Screen.devicePixelRatio))
    source: contenu === "" ? "" : "data:image/svg+xml," + encodeURIComponent(
        `<svg xmlns="http://www.w3.org/2000/svg" width="${4 * cadre.width}" height="${4 * cadre.height}" viewBox="${cadre.x} ${cadre.y} ${cadre.width} ${cadre.height}">${contenu}</svg>`)
}
