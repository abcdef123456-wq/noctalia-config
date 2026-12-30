// Notification du thème Nord, « la plaque de banquise » : la pilule lâche un bloc de glace, l'icône de l'appli est au fond du trou
// de pêche ; les boutons sont des morceaux qui se détachent à leur tour. Dessin seulement : contenu, clics, survol et durée
// viennent de Banniere.qml (banniere).
import QtQuick
import Quickshell.Widgets
import "SommetsNord.js" as Relief

Item {
    id: f
    required property var banniere

    // ── Ce que lit Ile.qml ──
    readonly property int largeurVoulue: 392
    readonly property int hauteurVoulue: ecart + corps + 11

    PaletteNord { id: c }
    readonly property int ecart: 7           // entre la pilule et la plaque
    readonly property int corps: boutons.visible ? 62 + boutons.height + 5 : 57          // le dessus ; sa tranche en plus

    // ── Mouvement : 340 ms pour se détacher, descendre et craquer ; 200 pour remonter ──
    function part(v, debut, fin) { return Math.max(0, Math.min(1, (v - debut) / (fin - debut))) }
    readonly property real temps: Math.min(1, banniere.entree * 1.27)
    readonly property real chute: 1 + 2.3 * Math.pow(part(temps, 0, .75) - 1, 3) + 1.3 * Math.pow(part(temps, 0, .75) - 1, 2)          // léger rebond
    readonly property real place: chute * (1 - Math.pow(part(banniere.sortie, 0, .55), 2))        // 0 : cachée derrière la pilule
    readonly property bool craque: boutons.visible && temps > .7
    readonly property real ouvre: part(temps, .7, 1)

    readonly property string glace: Relief.hexa(c.glace)
    readonly property string ombre: Relief.hexa(c.encreGlace)
    readonly property string accent: Relief.hexa(c.accent)
    readonly property bool longue: mesure.implicitWidth > 312           // le texte prend deux lignes : l'appli passe à côté du titre
    readonly property string quand: [longue ? banniere.appli : "", banniere.quand].filter(x => x !== "").join(" · ")
    readonly property bool large: boutons.visible && boutons.x + boutons.childrenRect.width > 350          // une longue rangée : tout le bas se détache
    // Le tour de la plaque ; « entaille » : la place des morceaux détachés
    function hauteur(entaille) { return entaille && large ? 60 : corps }
    function tour(entaille) {
        const x = boutons.x, l = boutons.childrenRect.width, h = hauteur(entaille)
        const bas = entaille && !large ? [[Math.max(370, x + l + 9), h - 6], [x + l + 7, h - 1], [x + l + 3, 60], [x + l * .62, 57], [x + l * .3, 60], [x - 3, 57], [x - 8, h], [Math.min(26, x - 10), h - 4]]
                             : [[370, h - 7], [284, h - 1], [191, h - 4], [96, h], [25, h - 4]]
        return [[16, 7], [61, 1], [168, 4], [260, 0], [353, 4], [386, 17], [391, h * .62]].concat(bas, [[0, h * .66], [4, 18]])
    }

    component Mot: Text {
        textFormat: Text.PlainText; maximumLineCount: 1
        font.family: c.police; font.pixelSize: 12
        color: c.melange(c.encreGlace, c.glace, .82); elide: Text.ElideRight
    }
    Mot { id: mesure; visible: false; text: f.banniere.texte.replace(/\s*\n\s*/g, " "); font.pixelSize: 13; elide: Text.ElideNone }

    Item {
        id: bloc
        width: 392; height: f.corps + 11
        y: f.ecart + (f.place - 1) * (f.ecart + height / 2 + 15)
        scale: .3 + .7 * f.place; rotation: -3 * (1 - f.place)
        opacity: Math.min(1, f.temps * 12) * f.part(f.place, 0, .12)

        DessinSvg {                          // le dessous, dans l'ombre
            cadre: Qt.rect(0, 0, 392, bloc.height)
            contenu: { const h = f.corps
                       return `<path d="M11 ${f.large ? 40 : h - 18}L31 ${h + 5}L94 ${h + 9.5}L185 ${h + 7}L279 ${h + 10.5}L${f.large ? 372 : 354} ${h + 5}L${f.large ? 389 : 384} ${f.large ? 40 : h - 16}Z" fill="${Relief.melange(f.accent, f.ombre, .26)}"/>` }
        }
        component Plaque: DessinSvg {
            property bool entaille: false
            readonly property string coin: "M260 0L279 17L310 23L345 26L391 " + (f.hauteur(entaille) * .62).toFixed(1)
            cadre: Qt.rect(-1, -1, 394, bloc.height + 1)
            contenu: Relief.plaque(f.tour(entaille), 8, f.glace, f.accent, f.ombre, 5)
                + `<path d="${coin}L386 17L353 4Z" fill="${Relief.melange(f.accent, f.glace, .13)}"/><path d="${coin}" fill="none" stroke="${Relief.melange(f.accent, f.glace, .42)}" stroke-opacity=".75"/>`
        }
        Plaque { entaille: true; visible: f.craque }
        Plaque { visible: opacity > 0; opacity: f.craque ? 1 - f.part(f.ouvre, 0, .4) : 1 }

        Item {                               // le trou de pêche
            x: 33; y: boutons.visible ? 32 : f.corps / 2
            DessinSvg {
                cadre: Qt.rect(-24, -22, 48, 44)
                contenu: `<g transform="scale(.62)"><path d="M-35 -6L-26 -24L-6 -32L18 -29L33 -14L36 6L25 24L4 32L-20 27L-33 12Z" fill="${Relief.melange(f.accent, f.glace, .34)}"/><path d="M-30 -5L-22 -20L-5 -27L15 -24L28 -12L31 5L21 20L3 27L-17 23L-28 10Z" fill="${Relief.melange(f.accent, f.ombre, .7)}"/><path d="M-29 2L-20 -12L-4 -18L14 -16L27 -4L30 6L21 20L3 27L-17 23L-28 10Z" fill="${f.ombre}"/></g>`
            }
            ClippingRectangle {
                x: -9.5; y: -7; width: 20; height: 20; radius: 6; color: "transparent"
                Image { id: image; anchors.fill: parent; source: f.banniere.icone; sourceSize: Qt.size(60, 60); fillMode: Image.PreserveAspectCrop }
            }
            Ico { x: -9.5; y: -7; width: 20; height: 20; nom: "notifications"; taille: 18; color: c.melange(c.accent, c.glace, c.jour ? .35 : .7); visible: image.status !== Image.Ready }
        }

        Column {
            id: ecrit
            x: 63; width: 312
            y: Math.max(4, ((boutons.visible ? 60 : f.corps) - height) / 2)
            Item {
                visible: !f.longue; width: parent.width; height: 14
                Mot { width: 288 - heure.width; text: f.banniere.appli; font.weight: Font.DemiBold; color: c.melange(c.accent, c.encreGlace, .34) }
                Mot { id: heure; x: 298 - width; text: f.quand; color: c.melange(c.accent, c.encreGlace, .34) }
            }
            Item {
                visible: f.banniere.titre !== "" || f.longue; width: parent.width; height: 18
                Mot { width: f.longue ? aCote.x - 10 : parent.width; text: f.banniere.titre; font.pixelSize: 14; font.weight: Font.DemiBold; color: c.encreGlace }
                Mot { id: aCote; visible: f.longue; x: 302 - width; y: 2; width: Math.min(implicitWidth, 160); text: f.quand; color: c.melange(c.accent, c.encreGlace, .34) }
            }
            Mot { visible: text !== ""; width: parent.width; text: mesure.text; font.pixelSize: 13; wrapMode: Text.Wrap; maximumLineCount: 2; lineHeight: .94
                  font.kerning: false }        // avec le crénage, Qt se trompe parfois d'un demi-pixel et perd le « … »
        }

        // ── Les morceaux ──
        Flow {
            id: boutons
            readonly property int marges: f.banniere.boutons.length > 5 ? 12 : f.banniere.boutons.length > 3 ? 19 : 34       // six boutons (une capture) sur une rangée
            visible: f.banniere.boutons.length > 0
            x: Math.max(14, Math.min(62, 378 - childrenRect.width)); y: 62; width: 366; spacing: marges < 19 ? 3 : 5
            Repeater {
                model: f.banniere.boutons
                Item {
                    id: bouton
                    required property var modelData
                    required property int index
                    readonly property int sens: index % 2 ? 1 : -1
                    width: Math.min(364, Math.ceil(nom.implicitWidth) + boutons.marges); height: 27
                    opacity: f.craque ? 1 : 0; enabled: f.craque
                    Item {
                        width: parent.width; height: 22
                        y: -4 + (sens + 5) * f.ouvre + (zone.pressed ? 1 : 0); rotation: bouton.sens * f.ouvre
                        readonly property int sens: bouton.sens
                        DessinSvg {
                            cadre: Qt.rect(-3, -1, bouton.width + 6, 30)
                            contenu: { const l = bouton.width, dessus = zone.containsMouse ? Relief.melange(f.accent, f.glace, .3) : f.glace
                                       return Relief.plaque(bouton.index % 2 ? [[1, 2], [l * .55, 0], [l - 1, 2], [l + 2, 20], [l * .6, 22], [2, 21]] : [[0, 1], [l * .45, 2.5], [l - 1, 0], [l, 21.5], [l * .5, 20], [-2, 22]], 5, dessus, f.accent, f.ombre, 11 + bouton.index) }
                        }
                        Mot { id: nom; anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - 10); text: bouton.modelData.text; font.pixelSize: 13; font.weight: Font.DemiBold; color: c.encreGlace }
                    }
                    MouseArea { id: zone; anchors.fill: parent; anchors.bottomMargin: -3; hoverEnabled: true; onClicked: f.banniere.agir(bouton.modelData) }      // la tranche de glace aussi
                }
            }
        }
    }
}
