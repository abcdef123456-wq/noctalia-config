// Barre du thème Kanagawa : les encres et les lettres de l'estampe, celles du lanceur et des notifications.
import QtQuick
import "EstampeKanagawa.js" as Estampe
import "ImageSvg.js" as Svg

QtObject {
    readonly property string police: Qt.fontFamilies().includes("NC Mincho") ? "NC Mincho" : PetalePanneaux.titre
    readonly property string gras: Qt.fontFamilies().includes("NC Mincho Gras") ? "NC Mincho Gras" : police
    readonly property var bois: Estampe.encres({ papier: PetalePanneaux.papier, encre: PetalePanneaux.encre, eau: PetalePanneaux.sarcelle, rouge: PetalePanneaux.danger,
                                                 bois: PetalePanneaux.ambre, accent: PetalePanneaux.accent, filet: PetalePanneaux.filet })
    // Le SVG se dit quatre fois plus grand qu'il n'est montré : Qt 6.12 réduit une image « data: » à sourceSize, mais ne l'agrandit pas
    function image(l, h, dedans) { return Svg.image(4 * l, 4 * h, dedans, `0 0 ${l} ${h}`) }
}
