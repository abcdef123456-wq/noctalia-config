// Barre du thème Catppuccin, les bureaux : un macaron chacun, à la couleur de sa place comme dans la vitrine du lanceur ; éteint
// s'il n'y a personne. Celui du bureau affiché est plus gros, sur un plat qui glisse de l'un à l'autre.
import QtQuick
import QtQuick.Shapes
import "ImageSvg.js" as Svg

Item {
    id: vitrine
    required property var bureaux
    readonly property var liste: bureaux.bureaux
    readonly property int affiche: liste.findIndex(b => bureaux.actif(b))
    readonly property int pas: 28
    implicitWidth: liste.length * pas; implicitHeight: 28
    PaletteCatppuccin { id: c }
    component Trace: Shape { preferredRendererType: Shape.CurveRenderer }
    component Bulles: ShapePath {            // une collerette, à cette hauteur
        id: bulles
        property real y: 0
        strokeWidth: -1
        PathSvg { path: `M1.200 ${bulles.y}` + "a1.350 1.350 0 0 1 2.622 0".repeat(9) + "v1" + "a1.350 1.350 0 0 1 -2.622 0".repeat(9) + "Z" }
    }

    Trace {                                  // le plat
        visible: vitrine.affiche >= 0
        x: Math.max(0, vitrine.affiche) * vitrine.pas; y: 24
        Behavior on x { enabled: vitrine.bureaux.mouv.actif; NumberAnimation { duration: vitrine.bureaux.mouv.dureeContour; easing.type: Easing.OutCubic } }
        ShapePath { strokeWidth: -1; fillColor: c.jour ? c.trait : c.melange(c.accent, .6, "white"); PathSvg { path: "M0 0H28C27.200 2.200 23.500 3 19 3H9C4.500 3 .8 2.200 0 0Z" } }
    }
    Repeater {
        model: vitrine.liste
        Item {
            id: place
            required property var modelData
            required property int index
            readonly property bool choisi: index === vitrine.affiche
            readonly property bool occupe: vitrine.bureaux.occupe(modelData)
            readonly property bool survole: zone.containsMouse && vitrine.bureaux.options.change_color_on_hover !== false
            readonly property color plein: modelData.urgent ? c.danger : c.macarons[(modelData.id - 1) % 5]
            readonly property color couleur: occupe || choisi || modelData.urgent ? plein : c.melange(plein, .34, c.papier)
            readonly property color clair: c.melange(couleur, .72, "white")
            readonly property color fonce: c.melange(couleur, .70, c.noir)
            x: index * vitrine.pas; width: vitrine.pas; height: 28
            Item {                           // dessiné à la taille de celui qui est servi, 26 × 22
                x: 1; y: 2; width: 26; height: 22
                transformOrigin: Item.Bottom; scale: place.choisi ? 1 : place.survole ? .92 : .84
                Behavior on scale { enabled: vitrine.bureaux.mouv.actif; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                Trace {
                    ShapePath { strokeWidth: -1; fillColor: c.melange(place.couleur, .72, place.fonce); PathSvg { path: "M.6 15.500C.4 19.800 4 22 8.500 22H17.500C22 22 25.600 19.800 25.400 15.500Z" } }
                    Bulles { y: 16; fillColor: c.melange(place.couleur, .62, place.fonce) }
                    ShapePath { strokeWidth: -1; fillColor: c.melange(place.couleur, .45, c.noir); PathSvg { path: "M1.800 13H24.200V15.200H1.800Z" } }
                    Bulles { y: 12.6; fillColor: c.melange(place.couleur, .62, place.fonce) }
                    ShapePath { strokeWidth: -1; fillColor: place.couleur; PathSvg { path: "M.5 12.300C0 5 4.500 0 11 0H15C21.500 0 26 5 25.500 12.300Z" } }
                    ShapePath { fillColor: "transparent"; strokeColor: Qt.alpha(place.clair, .9); strokeWidth: 1.2; capStyle: ShapePath.RoundCap; PathSvg { path: "M2.800 7.600C3.400 4.900 5.200 3 7.600 2.200" } }
                }
                Text {
                    x: 3; width: 20; height: 13; topPadding: 1
                    visible: vitrine.bureaux.montreNom(place.modelData)
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 7
                    text: vitrine.bureaux.nom(place.modelData); textFormat: Text.PlainText
                    font.family: c.police; font.pixelSize: 14; font.weight: Font.ExtraBold
                    color: Svg.encreSur(place.couleur, c.noir, c.jour ? "#ffffff" : c.encre)
                }
                Item {                       // la cerise : ce bureau t'appelle
                    visible: place.modelData.urgent
                    x: 19; y: -3; width: 8; height: 8
                    Rectangle { x: 4; y: -2; width: 1.2; height: 4; rotation: 20; radius: .6; color: c.encre }
                    Rectangle { width: 8; height: 8; radius: 4; color: c.danger; border.width: 1; border.color: c.papier }
                }
            }
            BureauZone { id: zone; anchors.fill: parent; bureaux: vitrine.bureaux; bureau: place.modelData }
        }
    }
}
