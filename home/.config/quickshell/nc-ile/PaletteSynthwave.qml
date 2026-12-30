// Tons de la nuit au volant, communs aux dessins du thème Synthwave (lanceur, notification, barre). Tout vient de la palette
// en cours : le néon de gauche est la seconde couleur, celui de droite l'accent, les phares l'ambre.
import QtQuick

QtObject {
    readonly property color papier: PetalePanneaux.papier
    readonly property color encre: PetalePanneaux.encre
    readonly property color filet: PetalePanneaux.filet
    readonly property color accent: PetalePanneaux.accent
    readonly property color gauche: PetalePanneaux.sarcelle
    readonly property color phare: PetalePanneaux.ambre
    readonly property color danger: PetalePanneaux.danger
    readonly property bool jour: papier.hslLightness > encre.hslLightness
    readonly property color ombre: jour ? encre : "black"
    readonly property color nuit: melange(papier, .3, "black")
    readonly property color vitre: melange(papier, jour ? .96 : .84, ombre)
    readonly property color sec: lire(PetalePanneaux.secondaire, papier)
    readonly property color surPhare: dessus(phare)
    readonly property string soleil: "M1 8A6.5 6.5 0 0 1 14 8ZM1.5 9.5H13.5L12.5 11H2.5ZM3.5 12.5H11.5L10 14H5Z"      // celui de la pilule, 15 × 15

    function melange(a, part, b) { return Qt.tint(b, Qt.alpha(a, part)) }
    // La silhouette de la pilule : p, le biais du haut ; b, celui du bas
    function trapeze(l, h, p, b) { return `M${p} .5H${l - p}L${l - .5} ${h - b}L${l - b} ${h - .5}H${b}L.5 ${h - b}Z` }
    function clarte(c) {
        const lin = v => v <= .04045 ? v / 12.92 : Math.pow((v + .055) / 1.055, 2.4)
        return .2126 * lin(c.r) + .7152 * lin(c.g) + .0722 * lin(c.b)
    }
    // Ce qui s'écrit le mieux sur cette teinte, du noir ou du blanc
    function dessus(fond) { return clarte(fond) > .18 ? "#1b1420" : "#ffffff" }
    // La couleur, mêlée d'encre jusqu'à se lire sur ce fond (4,5:1)
    function lire(couleur, fond, vers) {
        const f = clarte(fond)
        for (let dose = 0; dose < 1; dose += .1) {
            const c = melange(vers ?? encre, dose, couleur), l = clarte(c)
            if ((Math.max(l, f) + .05) / (Math.min(l, f) + .05) >= 4.5) return c
        }
        return vers ?? encre
    }
}
