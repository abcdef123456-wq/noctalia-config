// Couleurs et polices communes à la recherche, à la notification et à la barre du bas de Tokyo, tirées de la palette en cours.
import QtQuick

QtObject {
    readonly property color papier: PetalePanneaux.papier
    readonly property color encre: PetalePanneaux.encre
    readonly property color sec: PetalePanneaux.secondaire
    readonly property color accent: PetalePanneaux.accent
    readonly property color filet: PetalePanneaux.filet
    readonly property bool sombre: papier.hslLightness < encre.hslLightness
    readonly property color nuit: sombre ? papier : encre              // ce qui s'écrit sur un panneau allumé
    readonly property color jour: sombre ? encre : papier
    readonly property color lueur: mel("#ffffff", sombre ? .45 : .6, jour)       // un panneau allumé, et son milieu
    readonly property color lueurVive: mel("#ffffff", .86, jour)
    readonly property color fond: mel("#000000", sombre ? .18 : .05, papier)      // le tableau derrière la ligne
    readonly property color metal: mel("#000000", .35, nuit)
    readonly property color ecran: mel("#000000", .68, nuit)           // un écran à points, éteint
    readonly property string rond: Qt.fontFamilies().includes("NC Rond") ? "NC Rond" : PetalePanneaux.corps
    readonly property string points: Qt.fontFamilies().includes("NC Quai") ? "NC Quai" : PetalePanneaux.mono
    function mel(a, part, b) { return Qt.tint(b, Qt.alpha(a, part)) }

    function clarte(c) {
        const v = x => x <= .04045 ? x / 12.92 : Math.pow((x + .055) / 1.055, 2.4)
        return .2126 * v(c.r) + .7152 * v(c.g) + .0722 * v(c.b)
    }
    function surPlein(couleur) { return clarte(couleur) > .18 ? "#000000" : "#ffffff" }        // un texte sur une touche pleine
    // La couleur, mêlée de « vers » juste assez pour briller sur « sur »
    function lisible(couleur, sur, vers) {
        const b = clarte(sur) + .05
        for (let part = 0; part < 1; part += .1) {
            const c = mel(vers, part, couleur), a = clarte(c) + .05
            if (Math.max(a, b) / Math.min(a, b) >= 5.5) return c
        }
        return vers
    }
}
