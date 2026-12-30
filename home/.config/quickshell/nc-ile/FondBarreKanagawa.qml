// Barre du thème Kanagawa, le fond : le ciel et la mer de l'paysage. De chaque côté, la Grande Vague se brise vers la pilule,
// là où le contenu s'arrête ; entre les deux, le creux de la vague : on voit le fond d'écran.
import QtQuick
import Quickshell
import "EstampeKanagawa.js" as Estampe

Item {
    id: paysage
    required property var bande
    PaletteKanagawa { id: c }
    readonly property bool milieu: bande.centre.width > 0
    // Le ciel s'arrête au contenu, par pas de 20 px : la vague ne bouge pas quand un chiffre s'élargit
    readonly property real gauche: bande.debut.width > 0 ? Math.ceil((bande.debut.x + bande.debut.width) / 20) * 20 : 0
    readonly property real droite: bande.fin.width > 0 ? width - Math.ceil((width - bande.fin.x) / 20) * 20 : width
    readonly property bool ouverte: (milieu ? Math.min(bande.centre.x - gauche, droite - bande.centre.x - bande.centre.width) : (droite - gauche) / 2) > 110
    readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property string vague: c.image(180, 40, Estampe.degrade("c", c.bois.ciel.slice(0, 3).map((x, i) => [i / 2, x]), 0, 40)
        + '<path d="M0 0H54V40H0Z" fill="url(#c)"/><g transform="translate(-8.600 -2.900) scale(.144)">' + Estampe.vague(c.bois) + "</g>"
        + `<path d="M0 23H13L9.500 30V40H0Z" fill="url(#c)"/><path d="M14 22Q8 32.500 0 35V40H24Z" fill="${c.bois.ecume}"/>`
        + `<path d="M0 35H44Q55 35 58.500 28.500Q61 37 90 38.300Q130 38.800 170 40H0Z" fill="${c.bois.moyen}"/>`
        + `<path d="M58.500 28.500Q62 36.800 90 37.600Q130 38.200 170 40Q130 39.500 90 38.900Q60 38.200 58.500 28.500Z" fill="${c.bois.ecume}"/>`)

    component Ciel: Rectangle {
        height: paysage.height
        gradient: Gradient {
            GradientStop { position: 0; color: c.bois.ciel[0] }
            GradientStop { position: .5; color: c.bois.ciel[1] }
            GradientStop { position: 1; color: c.bois.ciel[2] }
        }
    }
    component Mer: Rectangle {               // jusqu'au pied de la vague
        y: paysage.height - 5; height: 5
        color: c.bois.moyen
        Rectangle { y: -.5; width: parent.width; height: 1; color: c.bois.clair }
    }
    component Lame: Image {
        width: 180; height: paysage.height
        sourceSize: Qt.size(Math.round(180 * paysage.finesse), Math.round(height * paysage.finesse))
        source: paysage.vague; asynchronous: true
    }
    Ciel { width: paysage.ouverte ? paysage.gauche : paysage.width }
    Ciel { visible: paysage.ouverte; x: paysage.droite; width: paysage.width - x }
    Lame { visible: paysage.ouverte && paysage.gauche > 0; x: paysage.gauche }
    Lame { visible: paysage.ouverte && paysage.droite < paysage.width; x: paysage.droite - width; mirror: true }
    Mer { visible: !paysage.ouverte || paysage.gauche > 0; width: paysage.ouverte ? paysage.gauche + 46 : paysage.width }
    Mer { visible: paysage.ouverte && paysage.droite < paysage.width; x: paysage.droite - 46; width: paysage.width - x }
    CadreKanagawa { visible: paysage.ouverte && paysage.milieu; x: paysage.bande.centre.x - 12; y: 5; width: paysage.bande.centre.width + 24; height: 30; variante: "estampe" }
}
