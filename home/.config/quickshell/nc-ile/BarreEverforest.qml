// Barre du thème Forêt, une pastille : une bûche couchée. Sa coupe regarde l'île, son dos porte de la mousse près des bureaux ;
// la date est une bûche sans écorce. Trois morceaux gravés une fois : deux bouts et une longueur d'écorce qui se répète.
import QtQuick
import Quickshell
import "ImageSvg.js" as Svg
import "DessinBarreEverforest.js" as Dessin

Item {
    id: buche
    required property var pastille
    PaletteEverforest { id: c }
    readonly property string police: c.police
    readonly property int tailleTexte: 13
    readonly property bool coupeAGauche: pastille.cote === "end"
    readonly property real margeDebut: coupeAGauche ? 12 : 2
    readonly property real margeFin: coupeAGauche ? 2 : 12
    readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property int bout: 30
    readonly property real haut: Math.round((pastille.y + (height - 36) / 2) * finesse) / finesse - pastille.y        // des bords nets, sur les pixels
    readonly property var teintes: {
        const nue = pastille.nom === "jour", voulue = nue ? c.bois : c.ecorce
        const corps = Svg.contraste(voulue, pastille.encre) < 4.5 ? Svg.mel(pastille.fondCapsule, 1, voulue) : voulue        // l'écriture d'abord
        return c.buche(corps, nue ? Svg.mel(corps, .5, c.brun) : c.creux)
    }

    component Morceau: Image {
        required property string dessin
        property int large: buche.bout
        width: large; height: 36
        sourceSize: Qt.size(Math.round(large * buche.finesse), Math.round(36 * buche.finesse))
        source: Svg.image(large, 36, dessin)
    }
    Item {                                   // tournée dans l'autre sens à droite de l'écran
        y: buche.haut; width: buche.width; height: 36
        transform: Scale { origin.x: buche.width / 2; xScale: buche.coupeAGauche ? -1 : 1 }
        Item {
            x: buche.bout; width: Math.max(0, buche.width - 8 - x); height: 36
            clip: true
            Repeater {
                model: Math.ceil(parent.width / 160)
                Morceau { required property int index; x: index * 160; large: 160; dessin: Dessin.troncon(buche.teintes) }
            }
        }
        Morceau { dessin: Dessin.fond(buche.bout, buche.teintes) }
        Morceau { x: buche.width - 16; large: 16; dessin: Dessin.coupe(buche.teintes) }
        Morceau { visible: buche.pastille.cote === "start" && buche.pastille.premier; x: 8; large: Math.max(40, Math.min(72, Math.round(buche.width) - 32)); dessin: Dessin.mousse(large, c) }
    }
}
