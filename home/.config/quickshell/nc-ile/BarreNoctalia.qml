// Barre du thème Noctalia, une pastille : la capsule de la personne (couleur, arrondi, bordure de ses réglages), à peine éclairée
// du côté de l'île, où est le petit disque. Rien d'autre : elle tient avec n'importe quels groupes, en haut comme en bas.
import QtQuick
import Quickshell
import "ImageSvg.js" as Svg

Item {
    id: reflet
    required property var pastille
    readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property bool bordee: pastille.epaisseurBordure > 0                // une bordure choisie reste telle quelle
    readonly property bool proche: pastille.cote === "end" ? pastille.premier : pastille.dernier
    readonly property color lumiere: Qt.tint(PetalePanneaux.accent, Qt.alpha(PetalePanneaux.encre, .3))

    Rectangle {
        id: capsule
        anchors.fill: parent
        visible: reflet.pastille.capsule
        radius: reflet.pastille.groupe?.radius ?? reflet.pastille.widget.capsule_radius ?? reflet.pastille.barre.capsule_radius ?? Math.min(width, height) / 2
        color: reflet.pastille.fondCapsule
        border.width: reflet.bordee ? reflet.pastille.epaisseurBordure : 1
        border.color: reflet.bordee ? reflet.pastille.bordure : Qt.alpha(reflet.lumiere, .13)
    }
    Image {                                  // le bord éclairé : un bout seulement, gravé une fois
        readonly property int l: Math.round(Math.min(64, reflet.width))
        readonly property int h: Math.round(reflet.height)
        readonly property real r: Math.max(.5, Math.min(capsule.radius, h / 2, l / 2) - .5)
        visible: capsule.visible && !reflet.bordee && reflet.pastille.cote !== "center" && l > 0
        x: reflet.pastille.cote === "end" ? 0 : reflet.width - width; width: l; height: h
        mirror: reflet.pastille.cote === "end"
        opacity: reflet.proche ? 1 : .5
        sourceSize: Qt.size(Math.round(l * reflet.finesse), Math.round(h * reflet.finesse))
        source: !visible ? "" : Svg.image(l, h, Svg.degrade("l", [[0, String(reflet.lumiere), 0], [.6, String(reflet.lumiere), .3], [1, String(reflet.lumiere), .8]], 0, 0, l, 0)
            + `<path d="M${Math.min(r + 1, l - r - 1)} .5H${l - r - .5}A${r} ${r} 0 0 1 ${l - .5} ${r + .5}V${h - r - .5}A${r} ${r} 0 0 1 ${l - r - .5} ${h - .5}H${Math.min(r + 1, l - r - 1)}" fill="none" stroke="url(#l)"/>`)
    }
}
