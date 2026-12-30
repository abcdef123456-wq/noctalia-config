// Tons de l'aube, communs aux dessins du thème Rose aube (lanceur, notification, barre) : la teinte vient de la palette en
// cours, la clarté du papier (clair : le petit matin ; sombre : juste avant).
import QtQuick

QtObject {
    readonly property color papier: PetalePanneaux.papier
    readonly property color doux: PetalePanneaux.fondDoux
    readonly property color encre: PetalePanneaux.encre
    readonly property color accent: PetalePanneaux.accent
    readonly property color danger: PetalePanneaux.danger
    readonly property bool jour: papier.hslLightness > encre.hslLightness
    readonly property color soleil: teinte(PetalePanneaux.ambre, jour ? .92 : .48, jour ? .80 : .27)
    readonly property color soleilVif: teinte(PetalePanneaux.ambre, jour ? .90 : .56, jour ? .70 : .33)
    readonly property color rose: teinte(PetalePanneaux.accent, jour ? .62 : .30, jour ? .82 : .28)
    readonly property color ciel: teinte(PetalePanneaux.sarcelle, jour ? .34 : .30, jour ? .84 : .26)
    readonly property color fleur: teinte(PetalePanneaux.accent, .48, .62)
    readonly property color fleurPale: teinte(PetalePanneaux.accent, .62, .82)
    readonly property color feuille: teinte(PetalePanneaux.vert, .30, .42)
    readonly property color feuilleSombre: teinte(PetalePanneaux.vert, .34, .27)
    readonly property color noir: melange(jour ? encre : papier, .4, "black")
    readonly property var teintes: ({ rose: fleur, rosePale: fleurPale, coeur: teinte(PetalePanneaux.ambre, .8, .74), feuille: feuille, sombre: feuilleSombre, noir: noir,
                                      eau: teinte(PetalePanneaux.sarcelle, .34, .84) })       // pour FleursRoseAube.js
    // Le bois peint : son arête, et sa moulure plus légère
    readonly property color arete: melange(accent, .42, papier)
    readonly property color moulure: melange(accent, .22, papier)
    readonly property color sec: lire(PetalePanneaux.secondaire, melange(soleil, .62, papier))
    readonly property color accentTexte: lire(PetalePanneaux.accentTexte, papier)
    readonly property string police: Qt.fontFamilies().includes("NC Papier") ? "NC Papier" : PetalePanneaux.titre

    function melange(a, part, b) { return Qt.tint(b, Qt.alpha(a, part)) }
    // Un gris n'a pas de teinte (-1) : il reste gris
    function teinte(c, saturation, clarte) { return Qt.hsla(Math.max(0, c.hslHue), c.hslHue < 0 ? 0 : saturation, clarte, 1) }
    function clarte(c) {
        const lin = v => v <= .04045 ? v / 12.92 : Math.pow((v + .055) / 1.055, 2.4)
        return .2126 * lin(c.r) + .7152 * lin(c.g) + .0722 * lin(c.b)
    }
    // La couleur, mêlée d'encre jusqu'à se lire sur ce fond (4,5:1)
    function lire(couleur, fond) {
        const f = clarte(fond)
        for (let dose = 0; dose < 1; dose += .1) {
            const c = melange(encre, dose, couleur), l = clarte(c)
            if ((Math.max(l, f) + .05) / (Math.min(l, f) + .05) >= 4.5) return c
        }
        return encre
    }
}
