// Barre du thème Sakura : les lettres du lanceur et le tissu du noren, taillé au bas de fentes courtes et tenu par ses pattes.
import QtQuick
import "ImageSvg.js" as Svg

QtObject {
    readonly property string police: Qt.fontFamilies().includes("NC Serif JP") ? "NC Serif JP" : PetalePanneaux.titre
    readonly property color papier: PetalePanneaux.papier
    readonly property color encre: PetalePanneaux.encre
    readonly property color accent: PetalePanneaux.accent
    readonly property color bois: Svg.mel(encre, .72, papier)
    readonly property var blanc: [Svg.mel(accent, .17, papier), papier, PetalePanneaux.rose]       // haut, milieu et bas : le papier des tanzaku du lanceur
    readonly property var soie: [Svg.mel(accent, .4, papier), Svg.mel(accent, .27, papier), Svg.mel(accent, .22, papier)]
    readonly property var vif: [Svg.mel(encre, .22, accent), accent, accent]

    // Un tissu de l px, de n pans ; l'image commence 1 px au-dessus de la pastille, derrière la tringle, et descend jusqu'à bas
    function tissu(l, n, bas, teintes, trait) {
        let d = `M0 2.800H${l}V${bas - 2}q0 2 -2 2`
        for (let i = n - 1; i > 0; i--) d += `H${l * i / n + 2}q-1.500 0 -1.500 -1.500v-3h-1v3q0 1.500 -1.500 1.500`
        d += `H2q-2 0 -2 -2Z`
        let pattes = ""
        for (let i = 0; i < 2 * n; i++) pattes += `<rect x="${(i + .5) * l / 2 / n - 2}" y="1" width="4" height="3" fill="${teintes[0]}"/>`
        return Svg.degrade("t", [[0, teintes[0]], [.4, teintes[1]], [1, teintes[2]]], 0, 2, 0, bas) + pattes
            + `<path d="${d}" transform="translate(0 1)" fill="${encre}" fill-opacity=".14"/><path d="${d}" fill="url(#t)"${trait ? ` stroke="${trait}"` : ""}/>`
    }
    // Le SVG se dit quatre fois plus grand qu'il n'est montré : Qt 6.12 réduit une image « data: » à sourceSize, mais ne l'agrandit pas
    function image(l, h, dedans) { return Svg.image(4 * l, 4 * h, dedans, `0 0 ${l} ${h}`) }
}
