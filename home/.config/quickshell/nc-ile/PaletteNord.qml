// Couleurs et polices communes aux dessins du thème Nord (recherche, notification, barre), tirées de la palette en cours.
import QtQuick

QtObject {
    readonly property color papier: PetalePanneaux.papier
    readonly property color encre: PetalePanneaux.encre
    readonly property color sec: PetalePanneaux.secondaire
    readonly property color filet: PetalePanneaux.filet
    readonly property color accent: PetalePanneaux.accent
    readonly property color danger: PetalePanneaux.danger
    readonly property bool jour: papier.hslLightness > encre.hslLightness
    readonly property string police: Qt.fontFamilies().includes("NC Fjord") ? "NC Fjord" : PetalePanneaux.titre
    readonly property string etroite: Qt.fontFamilies().includes("NC Fjord Etroit") ? "NC Fjord Etroit" : PetalePanneaux.titre
    function melange(a, b, part) { return Qt.tint(b, Qt.alpha(a, part)) }      // part : celle de a

    // La roche et la glace : du clair (la neige) au sombre (l'ombre), dans les deux sens de palette
    readonly property color neige: jour ? "white" : encre
    readonly property color ombre: jour ? melange(encre, papier, .62) : papier
    readonly property color roche: jour ? melange(encre, papier, .42) : filet
    readonly property color givre: Couleurs.couleursFond ? melange(jour ? papier : sec, accent, .85) : melange(sec, "#88c0d0", .55)
    // La glace d'une plaque et d'un morceau : claire quelle que soit la palette ; ce qu'on y écrit est sombre
    readonly property color glace: jour ? papier : encre
    readonly property color encreGlace: jour ? encre : papier
}
