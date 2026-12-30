// Barre du thème Forêt, la batterie : une bûchette. Le bois nu dit ce qu'il reste ; ce qui est parti est dans l'ombre.
import QtQuick
import Quickshell
import "ImageSvg.js" as Svg

Row {
    id: jauge
    required property var widget
    PaletteEverforest { id: c }
    readonly property bool basse: !Qt.colorEqual(widget.encre, widget.barre.premierPlan)
    readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
    spacing: 5
    Image {
        id: bois
        anchors.verticalCenter: parent.verticalCenter
        width: 29; height: 14
        sourceSize: Qt.size(Math.round(58 * jauge.finesse), Math.round(28 * jauge.finesse))        // deux fois plus fine : nette même entre deux pixels
        readonly property string plein: jauge.basse ? c.alerte : c.bois
        readonly property string trait: jauge.basse ? c.alerte : String(jauge.widget.encre)
        readonly property real reste: 3 + 20 * jauge.widget.pourcent / 100
        source: Svg.image(29, 14, `<path d="M24 1.300H5A3.500 5.700 0 0 0 5 12.700H24Z" fill="${Svg.mel(c.ecorce, .5, c.creux)}"/>`
            + `<path d="M${Math.max(5, reste)} 1.300H5A3.500 5.700 0 0 0 5 12.700H${Math.max(5, reste)}Z" fill="${plein}"/>`
            + `<path d="M24 1.300H5A3.500 5.700 0 0 0 5 12.700H24" fill="none" stroke="${trait}" stroke-width="1.200"/>`
            + `<ellipse cx="24.300" cy="7" rx="3.400" ry="5.700" fill="${Svg.mel(c.bois, .5, c.brun)}" stroke="${trait}" stroke-width="1.200"/><ellipse cx="24.500" cy="7" rx="1.200" ry="2.500" fill="none" stroke="${c.creux}" stroke-width=".8"/>`)
    }
    Ico {
        visible: jauge.widget.secteur
        anchors.verticalCenter: parent.verticalCenter
        width: 13; height: 13; taille: 13; nom: jauge.widget.enCharge ? "bolt" : "power"; color: jauge.widget.encre
    }
    Text {
        visible: jauge.widget.montrerChiffre
        anchors.verticalCenter: parent.verticalCenter
        text: jauge.widget.valeur(false); textFormat: Text.PlainText
        color: bois.trait; font.family: c.police; font.pixelSize: jauge.widget.barre.tailleTexte; font.weight: jauge.widget.barre.graisse
    }
}
