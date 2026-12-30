// Couleurs et polices communes aux dessins du thème Dracula (recherche, notification, barre), tirées de la palette en cours.
import QtQuick

QtObject {
    readonly property color papier: PetalePanneaux.papier
    readonly property color encre: PetalePanneaux.encre
    readonly property color sec: PetalePanneaux.secondaire
    readonly property color filet: PetalePanneaux.filet
    readonly property color accent: PetalePanneaux.accent
    readonly property color danger: PetalePanneaux.danger
    readonly property color lueur: Couleurs.couleursFond ? PetalePanneaux.ambre : "#f1fa8c"        // la lumière derrière une serrure
    readonly property bool jour: papier.hslLightness > encre.hslLightness
    readonly property color velours: noir(papier, .72)
    readonly property string gothique: Qt.fontFamilies().includes("NC Gotique") ? "NC Gotique" : PetalePanneaux.titre
    readonly property string texte: Qt.fontFamilies().includes("NC Grenze") ? "NC Grenze" : PetalePanneaux.titre

    // Des capitales gothiques à la suite (« VLC ») ne se lisent pas
    function titre(mots) { return /[A-ZÀ-Þ]{2}/.test(mots) ? texte : gothique }

    function melange(a, b, part) { return Qt.tint(b, Qt.alpha(a, part)) }                           // part : celle de a
    function noir(couleur, part) { return jour ? melange(couleur, encre, 1.22 * part - .02) : melange(couleur, "black", part) }

    // Le métal d'une clé et de sa serrure : clair, corps, creux, contour, vide
    readonly property var terne: ({ clair: melange(sec, papier, .80), corps: melange(filet, sec, jour ? .45 : .80), creux: melange(filet, papier, .80), bord: noir(papier, .42), vide: velours })
    readonly property var vif: metal(accent)
    readonly property var alerte: metal(danger)
    function metal(c) { return { clair: melange(encre, c, .62), corps: c, creux: melange(c, papier, .66), bord: noir(papier, .36), vide: noir(papier, .5) } }
    readonly property var serrure: ({ fond: terne.creux, bord: terne.bord, filet: melange(terne.corps, papier, .7), trou: noir(papier, .3), clou: terne.clair })
    readonly property var allumee: ({ fond: melange(lueur, papier, .34), bord: melange(lueur, papier, .8), filet: melange(lueur, papier, .62), trou: lueur, clou: lueur })

    // La lettre : papier clair, bordé et écrit en sombre, quelle que soit la palette ; cire assez foncée pour l'icône (3,4:1)
    readonly property color creme: jour ? papier : encre
    readonly property color ombre: jour ? encre : papier
    readonly property color plume: melange(accent, ombre, .40)
    readonly property real cuisson: {
        const lin = v => v <= .04045 ? v / 12.92 : Math.pow((v + .055) / 1.055, 2.4)
        const clarte = c => .2126 * lin(c.r) + .7152 * lin(c.g) + .0722 * lin(c.b) + .05
        let part = 1
        while (part > .4 && clarte(melange(creme, accent, .88)) / clarte(melange(accent, ombre, .68 * part)) < 3.4) part -= .05
        return part
    }
    function cire(part) { return melange(accent, ombre, part * cuisson) }
}
