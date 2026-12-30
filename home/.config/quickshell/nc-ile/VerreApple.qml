// La goutte de verre du thème Apple, pour son lanceur et sa notification : elle se forme sous la pilule, y tient encore par
// un col, s'en détache et devient une plaque de verre. Pas de flou en direct : le verre est opaque et prend la couleur du
// fond d'écran à cet endroit (notée par nc-wallpaper-colors), plus ou moins teintée pour que les textes se lisent.
// L'origine est au bas de la pilule, au milieu. Aucun texte ici : seuls des rectangles changent de taille
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io

Item {
    id: v
    required property real largeur       // la plaque en place
    required property real hauteur
    required property real ecart         // entre la pilule et elle
    property real rayon: 26
    property real t: 1                   // 0 : rien, 1 : en place
    property real ombre: 14              // rayon du flou de l'ombre
    readonly property color papier: PetalePanneaux.papier
    readonly property color encre: PetalePanneaux.encre
    readonly property bool sombre: papier.hslLightness < .5
    readonly property color doux: Qt.tint(papier, Qt.alpha(encre, .80))      // texte secondaire
    readonly property color choix: Qt.alpha(sombre ? "white" : encre, sombre ? .16 : .09)
    readonly property real arrivee: bout(t, .34, .80)                        // le contenu paraît pendant que la plaque finit de s'étirer…
    readonly property real part: plaque.width / largeur                      // … et à sa largeur, sans jamais en dépasser

    function bout(x, a, b) { return Math.max(0, Math.min(1, (x - a) / (b - a))) }
    function freine(x) { return 1 - Math.pow(1 - x, 3) }
    function va(a, b, p) { return a + (b - a) * p }

    // ── Le mouvement ──
    readonly property real etirement: { const x = bout(t, .10, 1) - 1; return 1 + 1.9 * x * x * x + .9 * x * x }      // dépasse un peu, puis revient
    readonly property real detache: bout(t, 0, .46)
    readonly property real enVerre: bout(t, .24, .80)
    Item {
        id: plaque
        width: v.va(Math.min(100, v.largeur), v.largeur, Math.max(0, v.etirement)); height: v.va(10, v.hauteur, v.freine(v.bout(v.t, .10, .72)))
        x: -width / 2; y: v.va(-11, v.ecart, v.freine(v.bout(v.t, 0, .42)))
        BorderImage {                    // ombre floue déjà calculée, étirée autour de la plaque
            readonly property real k: v.ombre / 14
            x: -28 * k; y: -18 * k; width: (parent.width + 56 * k) / k; height: (parent.height + 56 * k) / k
            scale: k; transformOrigin: Item.TopLeft
            opacity: .5 * v.bout(v.t, .05, .60)
            source: "assets/ombre.png"; border { left: 60; right: 60; top: 60; bottom: 60 }
        }
        Rectangle {                      // l'arête : claire en haut, presque éteinte au milieu
            anchors.fill: parent; radius: Math.min(v.rayon, height / 2)
            gradient: Gradient {
                GradientStop { position: 0; color: v.reflet(0, .40) }
                GradientStop { position: .35; color: v.reflet(.35, .17) }
                GradientStop { position: .70; color: v.reflet(.70, .14) }
                GradientStop { position: 1; color: v.reflet(1, .32) }
            }
        }
        Rectangle {
            anchors.fill: parent; anchors.margins: 1; radius: Math.min(v.rayon, parent.height / 2) - 1
            gradient: Gradient {
                GradientStop { position: 0; color: v.reflet(0, .11) }
                GradientStop { position: .25; color: v.reflet(.25, .065) }
                GradientStop { position: .50; color: v.reflet(.50, .03) }
                GradientStop { position: .75; color: v.reflet(.75, .035) }
                GradientStop { position: 1; color: v.reflet(1, .05) }
            }
        }
        Rectangle {                      // d'abord de la matière de la pilule
            anchors.fill: parent; radius: Math.min(v.rayon, height / 2)
            color: v.papier; border.width: 1; border.color: PetalePanneaux.filet
            opacity: 1 - v.enVerre; visible: opacity > 0
        }
    }
    Shape {                              // le col : un dessin fixe, qui s'allonge et s'amincit jusqu'à rompre
        id: col
        readonly property real vide: plaque.y + 2.5
        visible: v.detache < 1 && vide > 1
        x: -50; y: -1; width: 100; height: 20
        transform: Scale { origin.x: 50; xScale: v.va(1, .05, v.detache); yScale: Math.max(.01, col.vide / 20) }
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: v.papier; strokeWidth: -1
            PathSvg { path: "M0 0C16 0 24 5 24 10C24 15 16 20 0 20H100C84 20 76 15 76 10C76 5 84 0 100 0Z" }
        }
    }

    // ── La couleur du fond d'écran derrière la plaque, de moins en moins teintée vers le bas ──
    FileView { id: fond; path: Quickshell.env("HOME") + "/.cache/nc/verrou-fond"; blockLoading: true; printErrors: false }
    readonly property color derriere: { const c = (fond.text() || "").trim(); return /^#[0-9a-f]{6}$/i.test(c) ? c : papier }
    function lum(c) {
        const l = x => x <= .04045 ? x / 12.92 : Math.pow((x + .055) / 1.055, 2.4)
        return .2126 * l(c.r) + .7152 * l(c.g) + .0722 * l(c.b) + .05
    }
    function contraste(a, b) { const x = lum(a), y = lum(b); return Math.max(x, y) / Math.min(x, y) }
    // La teinte la plus légère qui laisse lire les textes partout sur la plaque : 60 % sur un fond sombre, plus sur un fond clair
    readonly property real teinte: {
        let a = .60
        while (a < .96 && [0, 1].some(p => {
            const matiere = Qt.tint(verre(p, a), Qt.alpha("white", .08))
            return contraste(doux, matiere) < 4.6 || contraste(encre, Qt.tint(matiere, choix)) < 4.6
        })) a += .04
        return a
    }
    function verre(part, a) { return Qt.tint(derriere, Qt.alpha(papier, a + (1 - a) * .3 * (1 - part))) }
    function reflet(part, blanc) { return Qt.tint(verre(part, teinte), Qt.alpha("white", blanc)) }
}
