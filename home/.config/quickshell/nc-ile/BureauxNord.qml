// Barre du thème Nord, les bureaux : la chaîne de sommets de la recherche. De la neige là où il y a des fenêtres ouvertes ; le
// soleil de minuit glisse derrière la chaîne jusqu'au bureau affiché, dont le sommet s'éclaire.
import QtQuick
import "SommetsNord.js" as Relief

Item {
    id: chaine
    required property var bureaux
    readonly property var barre: bureaux.barre
    readonly property var liste: bureaux.bureaux
    readonly property int affiche: liste.findIndex(b => bureaux.actif(b))
    readonly property int pas: Math.max(30, ...liste.map(b => Math.ceil(mesure.advanceWidth(bureaux.nom(b))) + 16))
    PaletteNord { id: c }
    implicitWidth: liste.length * pas; implicitHeight: 28
    FontMetrics { id: mesure; font.family: c.police; font.weight: Font.DemiBold; font.pixelSize: 13 }

    // Palette claire : roche plus pâle que dans la recherche, le numéro s'écrit dessus en sombre
    readonly property color roche: c.jour ? c.melange(c.encre, c.papier, .24) : c.roche
    readonly property color ombre: c.jour ? c.melange(c.encre, c.papier, .38) : c.ombre
    readonly property var enneige: Relief.eteint({ neige: c.neige, ombre: ombre, roche: roche, givre: c.givre })
    readonly property color pierre: c.melange(roche, c.papier, .5)           // un bureau vide
    readonly property var nu: Relief.uni(Relief.hexa(pierre), Relief.hexa(c.melange(roche, c.papier, .95)))
    function eclaire(ton) {                      // au soleil ; les facettes ne s'éloignent que du côté où le numéro se lit mieux
        const m = Relief.melange, a = Relief.hexa(ton), n = Relief.hexa(c.neige), h = c.jour ? Relief.hexa(c.encre) : n
        return { neige: ["#ffffff", m(n, a, .74)], neige2: [m(n, a, .9), m(n, a, .6)], roche: [m(a, h, .86), a], roche2: [m(a, h, .94), m(a, Relief.hexa(c.ombre), .93)], bord: m(n, a, .7) }
    }
    function sur(fond) {                         // l'écriture la plus lisible des deux
        const lin = v => v <= .04045 ? v / 12.92 : Math.pow((v + .055) / 1.055, 2.4)
        const clarte = x => .2126 * lin(x.r) + .7152 * lin(x.g) + .0722 * lin(x.b) + .05
        const ecart = x => Math.max(clarte(x), clarte(fond)) / Math.min(clarte(x), clarte(fond))
        return ecart(c.papier) > ecart(c.encre) ? c.papier : c.encre
    }

    component Sommet: DessinSvg {
        property var teintes
        property int rang
        cadre: Qt.rect(-2, 0, chaine.pas + 4, 28); finesse: 2
        contenu: Relief.sommet(rang % 5, chaine.pas / 2, 27.5, 20, chaine.pas / 2 + 1, chaine.pas / 2 + 1, teintes, 31 + rang * 7)
    }
    component Numero: Text {
        property var bureau
        anchors.horizontalCenter: parent.horizontalCenter
        y: 25 - baselineOffset
        visible: chaine.bureaux.montreNom(bureau)
        text: chaine.bureaux.nom(bureau); textFormat: Text.PlainText
        font: mesure.font
    }

    Item {
        visible: chaine.affiche >= 0
        x: (Math.max(0, chaine.affiche) + .5) * chaine.pas + 6; y: 9
        Behavior on x { enabled: chaine.bureaux.mouv.actif; NumberAnimation { duration: chaine.bureaux.mouv.dureeContour; easing.type: Easing.OutCubic } }
        Rectangle { x: -8; y: -8; width: 16; height: 16; radius: 8; color: c.jour ? c.accent : c.encre; opacity: .16 }
        Rectangle { x: -5.5; y: -5.5; width: 11; height: 11; radius: 5.5; color: c.jour ? c.accent : c.encre }
    }
    Repeater {
        model: chaine.liste
        Item {
            id: cel
            required property var modelData
            required property int index
            readonly property bool occupe: chaine.bureaux.occupe(modelData)
            readonly property bool allume: index === chaine.affiche || modelData.urgent
            readonly property color ton: modelData.urgent ? c.danger : c.accent
            readonly property bool survole: zone.containsMouse && chaine.bureaux.options.change_color_on_hover !== false
            x: index * chaine.pas; width: chaine.pas; height: 28
            Sommet {
                readonly property var base: cel.occupe ? chaine.enneige : chaine.nu
                rang: cel.index
                teintes: cel.survole ? Object.assign({}, base, { bord: Relief.hexa(c.encre) }) : base
            }
            Numero { bureau: cel.modelData; color: chaine.sur(cel.occupe ? c.melange(chaine.roche, chaine.ombre, .7) : chaine.pierre) }
            Item {
                anchors.fill: parent
                opacity: cel.allume ? 1 : 0; visible: opacity > 0
                Behavior on opacity { enabled: chaine.bureaux.mouv.actif; NumberAnimation { duration: chaine.bureaux.mouv.dureeCourte } }
                Sommet { rang: cel.index; teintes: chaine.eclaire(cel.ton) }
                Numero { bureau: cel.modelData; color: chaine.sur(cel.ton) }
            }
            BureauZone { id: zone; anchors.fill: parent; bureaux: chaine.bureaux; bureau: cel.modelData }
        }
    }
}
