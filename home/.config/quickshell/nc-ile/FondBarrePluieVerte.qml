// Barre du thème Pluie verte, le fond : l'averse. Des filets tombent du bord de l'écran sur toute la largeur et gouttent sous la
// bande, comme sous la pilule ; ils s'arrêtent sur les mots, que chaque pastille garde au sec (BarrePluieVerte.qml).
// Un seul dessin fixe : il ne dépend que de la largeur et des couleurs.
import QtQuick
import Quickshell
import "ImageSvg.js" as Svg
import "AversePluieVerte.js" as Averse

Item {
    id: averse
    required property var bande
    readonly property bool enHaut: bande.barre.position !== "bottom"
    readonly property int bord: enHaut ? 33 : height       // le bas de la bande ; dessous, les gouttes
    readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property string eau: String(PetalePanneaux.sarcelle)

    Rectangle { width: parent.width; height: averse.bord; color: averse.bande.couleurFond }
    Image {
        anchors.fill: parent
        sourceSize: Qt.size(Math.round(width * averse.finesse), Math.round(height * averse.finesse))
        source: {
            const pas = 7.5, n = Math.floor(averse.width / pas), l = Averse.hasards(7, 2 * n), un = Math.round(averse.finesse) / averse.finesse
            const pose = v => Math.round(v * averse.finesse) / averse.finesse, traits = ["", "", ""]
            for (let i = 0; i < n; i++) {
                const a = l[2 * i], b = l[2 * i + 1]
                if (a < .1) continue                       // un filet sur dix manque
                const x = pose((i + .5) * pas), fin = averse.enHaut ? averse.bord + (a > .25 ? 2 + Math.floor(4 * b) : 0) : averse.bord
                const debut = Math.max(0, b - .6) * 26
                traits[a > .8 ? 1 : 0] += `M${x} ${debut}h${un}V${averse.bord}h${-un}Z`
                if (fin > averse.bord) traits[a > .8 ? 1 : 2] += `M${x} ${averse.bord}h${un}V${fin}h${-un}Z`
            }
            const vers = (id, c, de, a) => Svg.degrade(id, [[0, c, de], [1, c, a]], 0, 0, 0, averse.bord)
            return Svg.image(averse.width, averse.height, vers("p", averse.eau, .1, .5) + vers("c", averse.eau, .12, 1)
                + traits.map((d, i) => d ? `<path d="${d}" fill="${["url(#p)", "url(#c)", PetalePanneaux.filet][i]}"/>` : "").join(""))
        }
    }
    Rectangle { visible: averse.enHaut; y: averse.bord - 1; width: parent.width; height: 1; color: PetalePanneaux.filet }
}
