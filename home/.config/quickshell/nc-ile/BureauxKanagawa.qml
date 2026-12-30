// Barre du thème Kanagawa, les bureaux : une vue du mont Fuji chacun, le numéro dans la montagne. Habité, il a sa neige ; vide, il n'est
// que tracé ; celui qu'on regarde se couvre d'écume, comme le résultat choisi du lanceur ; urgent, c'est le Fuji rouge.
import QtQuick
import Quickshell
import "ImageSvg.js" as Svg

Item {
    id: chaine
    required property var bureaux
    PaletteKanagawa { id: c }
    readonly property var liste: bureaux.bureaux
    readonly property int pas: Math.max(30, ...liste.map(b => Math.ceil(mesure.advanceWidth(bureaux.nom(b))) + 16))
    readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
    implicitWidth: liste.length * pas + 6; implicitHeight: 30
    FontMetrics { id: mesure; font.family: c.gras; font.weight: Font.Bold; font.pixelSize: 13 }

    function mont(fond, neige, trait) {
        const l = pas + 6, m = l / 2
        return c.image(l, 30, `<path d="M0 30C5.500 28.400 ${m - 9.8} 16 ${m - 5} 3.500Q${m - 4.4} 2 ${m - 2} 2.300L${m} 1.800L${m + 2} 2.400Q${m + 4.4} 2 ${m + 5} 3.500C${m + 9.8} 16 ${l - 5.5} 28.400 ${l} 30Z" fill="${fond}" stroke="${trait || "none"}" stroke-width="1.2"/>`
            + (neige ? `<path d="M${m - 5} 3.500Q${m - 4.4} 2 ${m - 2} 2.300L${m} 1.800L${m + 2} 2.400Q${m + 4.4} 2 ${m + 5} 3.500L${m + 6.6} 7.600L${m + 4.6} 6.500L${m + 3} 8.800L${m + 1} 6.300L${m - 1.6} 9L${m - 3.6} 6.600L${m - 6.7} 7.800Z" fill="${neige}"/>` : ""))
    }
    // Le numéro est à l'encre claire dans une montagne : la roche fonce s'il le faut (4,5:1)
    function roche(couleur) { return Svg.lisible(couleur, c.bois.ecume, c.bois.nuit, 4.5) }
    readonly property string habite: mont(roche(c.bois.moyen), c.bois.clair)
    readonly property string vide: mont("none", "", Svg.mel(PetalePanneaux.secondaire, .45, PetalePanneaux.papier))
    readonly property string urgent: mont(roche(c.bois.brique), c.bois.ecume)
    readonly property string choisi: mont(c.bois.ecume, "")
    readonly property string survole: mont("none", "", c.bois.ecume)

    component Vue: Image { width: chaine.pas + 6; height: 30; sourceSize: Qt.size(Math.round(width * chaine.finesse), Math.round(30 * chaine.finesse)) }
    component Nom: Text {
        anchors.horizontalCenter: parent.horizontalCenter; anchors.baseline: parent.bottom; anchors.baselineOffset: -10
        textFormat: Text.PlainText; font: mesure.font
    }
    Repeater {
        model: chaine.liste
        Item {
            id: vue
            required property var modelData
            required property int index
            readonly property bool actif: chaine.bureaux.actif(modelData)
            readonly property bool occupe: chaine.bureaux.occupe(modelData)
            readonly property bool nomme: chaine.bureaux.montreNom(modelData)
            x: index * chaine.pas; z: actif ? 1 : 0; width: chaine.pas + 6; height: 30
            Vue { source: vue.modelData.urgent ? chaine.urgent : vue.occupe ? chaine.habite : chaine.vide }
            Nom {
                id: numero
                visible: vue.nomme
                text: chaine.bureaux.nom(vue.modelData)
                color: vue.modelData.urgent || vue.occupe ? c.bois.ecume : PetalePanneaux.encre
            }
            Vue { visible: zone.containsMouse && chaine.bureaux.options.change_color_on_hover !== false; source: chaine.survole }
            Item {                         // l'écume le couvre, depuis le pied
                anchors.fill: parent
                opacity: vue.actif ? 1 : 0; scale: vue.actif ? 1 : .8; visible: opacity > 0; transformOrigin: Item.Bottom
                Behavior on opacity { enabled: chaine.bureaux.mouv.actif; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on scale { enabled: chaine.bureaux.mouv.actif; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Vue { source: chaine.choisi }
                Nom { visible: vue.nomme; text: numero.text; color: c.bois.nuit }
            }
            BureauZone { id: zone; x: 3; width: chaine.pas; height: 30; bureaux: chaine.bureaux; bureau: vue.modelData }
        }
    }
}
