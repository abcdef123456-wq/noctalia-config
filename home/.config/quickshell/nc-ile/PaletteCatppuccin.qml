// Couleurs et police communes au lanceur et à la notification du thème Catppuccin : pastels de la vitrine, biscuit doré et
// confiture, tirés de la palette en cours.
import QtQuick

QtObject {
    readonly property color papier: PetalePanneaux.papier
    readonly property color encre: PetalePanneaux.encre
    readonly property color sec: PetalePanneaux.secondaire
    readonly property color doux: PetalePanneaux.fondDoux
    readonly property color danger: PetalePanneaux.danger
    readonly property bool jour: papier.hslLightness > encre.hslLightness
    readonly property color noir: melange(jour ? encre : papier, .55, "black")      // écrit sur un pastel ou sur le biscuit
    // Un macaron par place : les couleurs du thème sont déjà des pastels, celles d'un fond d'écran sont adoucies
    readonly property color accent: pastel(PetalePanneaux.accent)
    readonly property color trait: jour ? PetalePanneaux.accent : accent                // loupe, curseur : un pastel se perdrait sur un papier clair
    readonly property color bleu: Couleurs.v("bleu", "#89b4fa")
    readonly property var macarons: [accent, pastel(Couleurs.couleursFond ? Couleurs.rose : PetalePanneaux.boisRose), pastel(PetalePanneaux.ambre),
        pastel(ecart(PetalePanneaux.vert, PetalePanneaux.accent) < .11 ? Couleurs.jaune : PetalePanneaux.vert), pastel(bleu)]
    readonly property color creme: teinte(PetalePanneaux.ambre, .55, .93)
    readonly property color pate: teinte(PetalePanneaux.ambre, .72, .86)
    readonly property color pateBas: melange(pate, .5, teinte(PetalePanneaux.ambre, .62, .78))
    readonly property color cuit: teinte(PetalePanneaux.ambre, .46, .60)
    readonly property color confiture: foncer(PetalePanneaux.accent, .42, .40)
    readonly property color confitureFond: teinte(PetalePanneaux.accent, .46, .26)
    readonly property color confitureClair: teinte(PetalePanneaux.accent, .52, .52)
    readonly property string police: Qt.fontFamilies().includes("NC Nunito") ? "NC Nunito" : PetalePanneaux.corps

    function melange(a, part, b) { return Qt.tint(b, Qt.alpha(a, part)) }
    function ecart(a, b) { const d = Math.abs(a.hslHue - b.hslHue); return Math.min(d, 1 - d) }
    // Un gris n'a pas de teinte (-1) : il reste gris
    function teinte(c, saturation, clarte) { return Qt.hsla(Math.max(0, c.hslHue), c.hslHue < 0 ? 0 : saturation, clarte, 1) }
    function pastel(c) { return c.hslLightness >= .74 ? c : teinte(c, Math.min(c.hslSaturation, .64), .77) }
    // Assez foncé pour écrire en blanc dessus (4,7:1), quelle que soit la teinte
    function foncer(c, saturation, clarte) {
        const lin = v => v <= .04045 ? v / 12.92 : Math.pow((v + .055) / 1.055, 2.4)
        let r = teinte(c, saturation, clarte)
        while (.2126 * lin(r.r) + .7152 * lin(r.g) + .0722 * lin(r.b) > 1.05 / 4.7 - .05) r = teinte(c, saturation, clarte -= .01)
        return r
    }
}
