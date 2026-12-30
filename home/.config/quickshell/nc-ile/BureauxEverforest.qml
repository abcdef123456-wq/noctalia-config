// Barre du thème Forêt, les bureaux : des numéros gravés dans l'écorce. Celui qu'on affiche est dans une entaille, le bois nu ;
// elle glisse seule (x) et porte sa propre copie des numéros, qui se lisent aussi pendant le trajet.
import QtQuick
import Quickshell
import "ImageSvg.js" as Svg

Item {
    id: rang
    required property var bureaux
    PaletteEverforest { id: c }
    readonly property var barre: bureaux.barre
    readonly property var liste: bureaux.bureaux
    readonly property int affiche: liste.findIndex(b => bureaux.actif(b))
    readonly property int pas: Math.max(26, ...liste.map(b => Math.ceil(mesure.advanceWidth(bureaux.nom(b))) + 14))
    readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
    implicitWidth: liste.length * pas; implicitHeight: 24
    FontMetrics { id: mesure; font.family: c.police; font.weight: Font.Bold; font.pixelSize: 14 }

    component Entaille: Image {
        required property string bois
        required property string lisere
        readonly property int l: rang.pas
        width: l; height: 24
        sourceSize: Qt.size(Math.round(2 * l * rang.finesse), Math.round(48 * rang.finesse))      // deux fois plus fine : nette même entre deux pixels
        function amande(k) { const g = 1 + k, d = l - 1 - k, m = 7.5; return `M${g} 12C${g + m * .45} ${4 + k} ${g + m} ${2 + k} ${g + m * 1.4} ${2 + k}H${d - m * 1.4}C${d - m} ${2 + k} ${d - m * .45} ${4 + k} ${d} 12C${d - m * .45} ${20 - k} ${d - m} ${22 - k} ${d - m * 1.4} ${22 - k}H${g + m * 1.4}C${g + m} ${22 - k} ${g + m * .45} ${20 - k} ${g} 12Z` }
        source: Svg.image(l, 24, Svg.degrade("n", [[0, Svg.mel(bois, .86, c.brun)], [.3, bois], [1, Svg.mel(bois, .8, "#ffffff")]], 0, 2, 0, 22)
            + `<path d="${amande(0)}" fill="${c.creux}"/><path d="${amande(.9)}" fill="${lisere}"/><path d="${amande(1.9)}" fill="url(#n)"/>`
            + `<path d="M6 8.500Q${l / 2} 5.500 ${l - 6} 8.500M5 15.800Q${l / 2} 18.800 ${l - 5} 15.800" fill="none" stroke="${Svg.mel(bois, .72, c.brun)}" stroke-width=".7" stroke-opacity=".7"/>`)
    }
    Repeater {
        model: rang.liste
        Item {
            id: cel
            required property var modelData
            required property int index
            readonly property bool occupe: rang.bureaux.occupe(modelData)
            readonly property bool survole: zone.containsMouse && rang.bureaux.options.change_color_on_hover !== false
            readonly property color encre: modelData.urgent ? Svg.encreSur(c.danger, c.fonce, c.clair) : occupe || survole ? rang.barre.premierPlan : c.sec
            x: index * rang.pas; width: rang.pas; height: 24
            Entaille { visible: cel.modelData.urgent; bois: c.danger; lisere: Svg.mel(c.danger, .6, c.fonce) }
            Text {
                visible: rang.bureaux.montreNom(cel.modelData)
                anchors.horizontalCenter: parent.horizontalCenter; y: 17 - baselineOffset
                text: rang.bureaux.nom(cel.modelData); textFormat: Text.PlainText
                font.family: c.police; font.pixelSize: 14; font.weight: cel.occupe || cel.modelData.urgent ? Font.Bold : Font.Normal; color: cel.encre
            }
            BureauZone { id: zone; anchors.fill: parent; bureaux: rang.bureaux; bureau: cel.modelData }
        }
    }
    Item {
        id: entaille
        visible: rang.affiche >= 0
        x: Math.max(0, rang.affiche) * rang.pas; width: rang.pas; height: 24
        clip: true
        Behavior on x { enabled: rang.bureaux.mouv.actif; NumberAnimation { duration: rang.bureaux.mouv.dureeContour; easing.type: Easing.OutCubic } }
        Entaille { bois: c.bois; lisere: Svg.mel(c.ecorce, .7, c.bois) }
        Item {
            x: -entaille.x
            Repeater {
                model: rang.liste
                Text {
                    required property var modelData
                    required property int index
                    x: index * rang.pas; y: 17 - baselineOffset; width: rang.pas
                    horizontalAlignment: Text.AlignHCenter
                    text: rang.bureaux.nom(modelData); textFormat: Text.PlainText
                    font: mesure.font; color: c.fonce
                }
            }
        }
    }
}
