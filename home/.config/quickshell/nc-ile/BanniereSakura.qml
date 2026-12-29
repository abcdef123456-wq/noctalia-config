// Notification du thème Sakura, « Ema » : une plaquette de sanctuaire à petit toit, pendue à la pilule par un cordon. Elle
// bascule, se balance une fois, se pose ; au départ elle remonte. Dessin seulement : le contenu, les clics et le survol
// viennent de Banniere.qml (banniere).
import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets

Item {
    id: p
    required property var banniere

    // ── Ce que lit Banniere.qml ; l'origine est au bas de la pilule ──
    readonly property int largeurVoulue: 452
    readonly property int hauteurVoulue: Math.ceil(planche.y + planche.height)

    readonly property color papier: PetalePanneaux.papier
    readonly property color encre: PetalePanneaux.encre
    readonly property color sec: PetalePanneaux.secondaire
    readonly property color accent: PetalePanneaux.accent
    readonly property color accentTexte: PetalePanneaux.couleursFond ? Qt.tint(accent, Qt.alpha(encre, .3)) : accent      // voir LanceurSakura.qml
    readonly property string titre: Qt.fontFamilies().includes("NC Serif JP") ? "NC Serif JP" : PetalePanneaux.titre
    readonly property string corps: Qt.fontFamilies().includes("Inter") ? "Inter" : PetalePanneaux.corps

    // ── Mouvement : 430 ms à l'arrivée, 280 ms au départ, autour du bas de la pilule ──
    function phase(v, debut, fin) { const x = Math.max(0, Math.min(1, (v - debut) / (fin - debut))); return x * x * (3 - 2 * x) }
    function arrivee(x) {
        return x < .5 ? -92 + 112 * Math.sin(x / .5 * Math.PI / 2) : x < .76 ? 20 - 28 * phase(x, .5, .76) : -8 + 8 * phase(x, .76, 1)
    }
    readonly property real depart: Math.pow(Math.min(1, banniere.sortie * 360 / 280), 2)
    readonly property real remontee: Math.max(0, (depart - .3) / .7)

    component Corps: Text {
        textFormat: Text.PlainText
        font.family: p.corps; font.pixelSize: 14
        color: p.sec; elide: Text.ElideRight
    }

    Item {
        anchors.fill: parent
        opacity: Math.min(1, p.banniere.entree / .12, (1 - p.depart) / .2)
        scale: 1 - .14 * p.remontee; transformOrigin: Item.Top
        transform: Rotation {
            origin.x: 226; axis { x: 1; y: 0; z: 0 }
            angle: p.depart > 0 ? 12 * p.phase(p.depart, 0, .3) - 100 * p.remontee : p.arrivee(p.banniere.entree)
        }

        OmbreSakura { x: 14; y: 72; width: 424; height: planche.height + 3; flou: 34; force: .3; rayon: 10 }
        Rectangle { x: 224.75; y: -4; width: 2.5; height: 50; color: p.encre; antialiasing: true }
        Item {
            id: planche
            x: 18; y: 62; width: 416
            height: Math.max(104, contenu.y + contenu.height + 21 - y)
            Shape {
                width: 416; height: parent.height
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: p.papier; strokeColor: PetalePanneaux.filet; strokeWidth: 1
                    PathSvg { path: `M208 -38L0 0V${planche.height - 10}a10 10 0 0 0 10 10H406a10 10 0 0 0 10 -10V0Z` }
                }
            }
        }
        Shape {
            width: 452; height: 73
            preferredRendererType: Shape.CurveRenderer
            ShapePath { fillColor: p.accent; strokeWidth: -1; PathSvg { path: "M226 20L0 61V73L226 33L452 73V61Z" } }
        }
        Rectangle { x: 220.5; y: 41.5; width: 11; height: 11; radius: 5.5; color: Qt.tint(p.papier, Qt.alpha(p.encre, .62)) }

        Rectangle {
            x: 36; y: contenu.y + textes.height / 2 - 26; width: 54; height: 54; radius: 27; color: PetalePanneaux.rose
            ClippingRectangle {
                anchors.centerIn: parent; width: 38; height: 38; radius: 8; color: "transparent"
                Image { id: image; anchors.fill: parent; source: p.banniere.icone; sourceSize: Qt.size(76, 76); fillMode: Image.PreserveAspectCrop }
            }
            Ico { anchors.centerIn: parent; nom: "notifications"; taille: 29; graisse: 400; color: p.accent; visible: image.status !== Image.Ready }
        }

        Column {
            id: contenu
            // Sans texte, le titre descend au milieu de l'icône
            x: 106; y: 72 + Math.max(0, (73 - textes.height) / 2); width: 304
            Column {
                id: textes
                width: parent.width; spacing: 1
                Item {
                    width: parent.width; height: 21
                    Corps { width: parent.width - quand.width - 12; height: parent.height; verticalAlignment: Text.AlignVCenter
                            text: p.banniere.appli; color: p.accentTexte; font.weight: Font.DemiBold }
                    Corps { id: quand; anchors.right: parent.right; height: parent.height; verticalAlignment: Text.AlignVCenter; text: p.banniere.quand }
                }
                Corps {
                    width: parent.width; height: 26; verticalAlignment: Text.AlignVCenter
                    text: p.banniere.titre; color: p.encre
                    font.family: p.titre; font.weight: Font.DemiBold; font.pixelSize: 20
                }
                Corps {
                    visible: text !== ""
                    width: parent.width; text: p.banniere.texte; font.pixelSize: 15
                    topPadding: 2; lineHeightMode: Text.FixedHeight; lineHeight: 22
                    wrapMode: Text.Wrap; maximumLineCount: 2
                }
            }
            Item { width: 1; height: 12; visible: boutons.visible }
            Flow {
                id: boutons
                visible: p.banniere.boutons.length > 0
                width: parent.width; spacing: 8
                Repeater {
                    model: p.banniere.boutons
                    Rectangle {
                        required property var modelData
                        width: Math.min(libelle.implicitWidth + 28, boutons.width); height: 31; radius: 15.5
                        color: zone.pressed ? PetalePanneaux.filet : PetalePanneaux.rose
                        border.width: 1; border.color: survol.hovered ? p.accent : PetalePanneaux.filet
                        Corps { id: libelle; anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - 20)
                                text: parent.modelData.text; color: p.encre; font.weight: Font.DemiBold }
                        HoverHandler { id: survol }          // pas le survol de la MouseArea : il retirerait celui qui retient la notification
                        MouseArea { id: zone; anchors.fill: parent; onClicked: p.banniere.agir(parent.modelData) }
                    }
                }
            }
        }
    }
}
