// Notification du thème Sakura, « Ema » : une plaquette de sanctuaire à petit toit, pendue à la pilule par un cordon. Elle
// bascule, se balance une fois, se pose ; au départ elle remonte. Dessin seulement : le contenu, les clics et le survol
// viennent de Banniere.qml (banniere).
import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets

Item {
    id: p
    required property var banniere

    // ── Ce que lit Ile.qml, toit et cordon compris : au plus 76 px de haut sans bouton, 112 avec une rangée ──
    readonly property int largeurVoulue: 400
    readonly property int hauteurVoulue: Math.ceil(rangee.visible ? rangee.y + rangee.height + 8 : textes.y + hauteurTextes + (lignes > 1 ? 7 : 8))
    readonly property int lignes: banniere.texte === "" ? 0 : ligneTexte.lineCount
    readonly property int hauteurTextes: ligneTitre.y + 16 + 14 * lignes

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
        font.family: p.corps; font.pixelSize: 12
        color: p.sec; elide: Text.ElideRight
    }

    Item {
        anchors.fill: parent
        opacity: Math.min(1, p.banniere.entree / .12, (1 - p.depart) / .2)
        scale: 1 - .14 * p.remontee; transformOrigin: Item.Top
        transform: Rotation {
            origin.x: 200; axis { x: 1; y: 0; z: 0 }
            angle: p.depart > 0 ? 12 * p.phase(p.depart, 0, .3) - 100 * p.remontee : p.arrivee(p.banniere.entree)
        }

        Rectangle { x: 199; y: -4; width: 2; height: 12; color: p.encre; antialiasing: true }
        Shape {                              // la planche, sous le toit
            id: planche
            x: 11; width: 378; height: p.hauteurVoulue
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: p.papier; strokeColor: PetalePanneaux.filet; strokeWidth: 1
                PathSvg { path: `M189 8L.5 20V${planche.height - 8.5}a8 8 0 0 0 8 8H369.5a8 8 0 0 0 8 -8V20Z` }
            }
        }
        Shape {
            width: 400; height: 25
            preferredRendererType: Shape.CurveRenderer
            ShapePath { fillColor: p.accent; strokeWidth: -1; PathSvg { path: "M200 4L0 18V24L200 10L400 24V18Z" } }
        }
        Rectangle { x: 197.5; y: 13.5; width: 5; height: 5; radius: 2.5; color: Qt.tint(p.papier, Qt.alpha(p.encre, .62)) }

        Rectangle {
            x: 24; y: Math.round(textes.y + (p.hauteurTextes - height) / 2); width: 32; height: 32; radius: 16; color: PetalePanneaux.rose
            ClippingRectangle {
                anchors.centerIn: parent; width: 22; height: 22; radius: 5; color: "transparent"
                Image { id: image; anchors.fill: parent; source: p.banniere.icone; sourceSize: Qt.size(44, 44); fillMode: Image.PreserveAspectCrop }
            }
            Ico { anchors.centerIn: parent; nom: "notifications"; taille: 19; graisse: 400; color: p.accent; visible: image.status !== Image.Ready }
        }

        Item {
            id: textes
            // Deux lignes de texte : le nom de l'appli passe à droite du titre, pour rester sous le toit sans rien agrandir
            readonly property bool serre: p.lignes > 1
            x: 68; y: p.lignes === 0 ? 25 : 24; width: 308
            Corps {
                id: appli
                x: textes.serre ? parent.width - width : 0; y: textes.serre ? 1 : 0
                width: Math.min(implicitWidth, textes.serre ? Math.max(90, parent.width - ligneTitre.implicitWidth - 12) : quand.x - 12)
                height: textes.serre ? 16 : 13; verticalAlignment: Text.AlignVCenter; horizontalAlignment: textes.serre ? Text.AlignRight : Text.AlignLeft
                text: p.banniere.appli; color: p.accentTexte; font.weight: Font.DemiBold
            }
            Corps { id: quand; visible: !textes.serre; anchors.right: parent.right; height: 13; verticalAlignment: Text.AlignVCenter; text: p.banniere.quand }
            Corps {
                id: ligneTitre
                y: textes.serre ? 0 : 13; width: textes.serre ? appli.x - 12 : parent.width; height: 16; verticalAlignment: Text.AlignVCenter
                text: p.banniere.titre; color: p.encre
                font.family: p.titre; font.weight: Font.DemiBold; font.pixelSize: 14
            }
            Corps {
                id: ligneTexte
                y: ligneTitre.y + 16; width: parent.width; text: p.banniere.texte
                wrapMode: Text.Wrap; maximumLineCount: 2; lineHeightMode: Text.FixedHeight; lineHeight: 14
            }
        }
        FontMetrics { id: mesure; font.family: p.corps; font.pixelSize: 12; font.weight: Font.DemiBold }
        Flow {
            id: rangee
            readonly property var rang: p.banniere.ranger(mesure, width)
            visible: p.banniere.boutons.length > 0
            x: 24; y: textes.y + p.hauteurTextes + 6; width: 352; spacing: rang.ecart
            Repeater {
                model: p.banniere.boutons
                Rectangle {
                    required property var modelData
                    required property int index
                    width: rangee.rang.largeurs[index]; height: 24; radius: 12
                    color: zone.pressed ? PetalePanneaux.filet : PetalePanneaux.rose
                    border.width: 1; border.color: survol.hovered ? p.accent : PetalePanneaux.filet
                    Corps { anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - 6)
                            text: parent.modelData.text; font.pixelSize: rangee.rang.taille; color: p.encre; font.weight: Font.DemiBold }
                    HoverHandler { id: survol }
                    MouseArea { id: zone; anchors.fill: parent; onClicked: p.banniere.agir(parent.modelData) }
                }
            }
        }
    }
}
