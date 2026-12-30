// Notification du thème Gruvbox : un petit transistor pendu par sa poignée sous la barre. L’icône est au milieu du haut-parleur,
// le texte sur la plaque, et les boutons sont des touches qui dépassent sous le coffret.
// Dessin seulement : le contenu, les clics et le survol viennent de Banniere.qml.
import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets
import "DessinGruvbox.js" as Dessin

Item {
    id: p
    required property var banniere

    // ── Ce que lit Banniere.qml ; l’origine est au bas de la pilule ──
    readonly property int largeurVoulue: 400
    readonly property int hauteurVoulue: haut + coffre + (touches.visible ? touches.height : 0) + 5

    // ── Couleurs : bois entre l’ambre et le rouge, plaque claire, texte foncé ; les mêmes rôles en mode clair ──
    function mel(a, b, part) { return Qt.tint(b, Qt.alpha(a, part)) }        // part de a dans b
    readonly property bool nuit: PetalePanneaux.papier.hslLightness < .5
    readonly property color clair: nuit ? PetalePanneaux.encre : PetalePanneaux.papier
    readonly property color fonce: nuit ? PetalePanneaux.papier : PetalePanneaux.encre
    readonly property color accent: PetalePanneaux.accent
    readonly property color ambre: nuit ? PetalePanneaux.ambre : mel(PetalePanneaux.ambre, clair, .45)
    function bois(part) { return mel(mel(PetalePanneaux.ambre, PetalePanneaux.danger, .62), "black", part) }
    readonly property color facade: mel(clair, bois(.8), .9)
    readonly property color second: mel(fonce, clair, .78)
    readonly property string police: Qt.fontFamilies().includes("NC Barlow") ? "NC Barlow" : PetalePanneaux.titre

    // ── Mouvement : il descend de sous la barre en 300 ms, puis les touches sortent ; il remonte en 190. Seules des positions bougent ──
    function part(v, debut, fin) { return Math.max(0, Math.min(1, (v - debut) / (fin - debut))) }
    readonly property real descente: Math.min(1 - Math.pow(1 - part(banniere.entree, 0, .7), 3), 1 - Math.pow(Math.min(1, banniere.sortie * 360 / 190), 2))
    readonly property real sorties: 1 - Math.pow(1 - part(banniere.entree, .35, .8), 3)
    readonly property real monte: (1 - descente) * -hauteurVoulue

    // Deux lignes de texte : la poignée rentre sous la barre, la place est au texte
    readonly property int coffre: Math.max(50, contenu.height + (corps.lineCount > 1 ? 12 : 17))
    readonly property int haut: touches.visible ? 12 : Math.min(12, 71 - coffre)

    component Mot: Text {
        textFormat: Text.PlainText
        font.family: PetalePanneaux.mono; font.weight: Font.Medium; font.pixelSize: 12
        color: p.fonce; elide: Text.ElideRight
    }
    component Trace: ShapePath {
        property alias d: chemin.path
        fillColor: "transparent"; strokeColor: "transparent"; strokeWidth: -1
        PathSvg { id: chemin }
    }
    component Dessine: Shape { preferredRendererType: Shape.CurveRenderer }

    Item {
        width: 400; height: p.hauteurVoulue
        clip: true                           // il sort de sous la barre, et sa poignée n’y dépasse jamais
        Item {
            y: p.monte; width: 400; height: p.hauteurVoulue

            Dessine {                        // la poignée
                y: p.haut - 12; visible: p.monte + p.haut > 0
                Trace { strokeColor: p.bois(.36); strokeWidth: 8; d: "M27 24V9Q27 4 32 4H368Q373 4 373 9V24" }
                Trace { strokeColor: p.bois(.58); strokeWidth: 5; d: "M27 24V9Q27 4 32 4H368Q373 4 373 9V24" }
            }

            OmbreSakura { x: 9; y: p.haut + 8; width: 382; height: p.coffre - 9; flou: 5; force: .55; rayon: 5; voiles: 12 }

            Flow {
                id: touches
                // Une rangée trop longue pour la largeur de la plaque se centre sous le coffret ; plus longue encore (autre police),
                // elle se serre
                readonly property bool serree: besoin > 380
                readonly property int marge: p.banniere.boutons.length > 4 ? 14 : 22
                readonly property real besoin: {
                    let s = -4
                    for (let i = 0; i < p.banniere.boutons.length; i++) s += Math.ceil(jauge.advanceWidth(p.banniere.boutons[i].text)) + marge + 4
                    return s
                }
                FontMetrics { id: jauge; font.family: p.police; font.weight: Font.DemiBold; font.pixelSize: 14 }
                visible: p.banniere.boutons.length > 0
                x: besoin <= 288 ? 102 : Math.max(12, Math.round(200 - besoin / 2)); width: 398 - x; spacing: serree ? 3 : 4
                y: p.haut + p.coffre - (1 - p.sorties) * height
                Repeater {
                    model: p.banniere.boutons
                    Item {
                        id: touche
                        required property var modelData
                        required property int index
                        // Un ou deux choix : le premier est mis en avant
                        readonly property bool pleine: index === 0 && p.banniere.boutons.length < 3
                        readonly property color ton: pleine ? p.accent : p.facade
                        width: Math.min(Math.ceil(libelle.implicitWidth) + (touches.serree ? 10 : touches.marge), 378); height: 25
                        Rectangle { y: -8; width: parent.width; height: zone.pressed ? 31 : 33; radius: 4; color: p.mel(touche.ton, p.fonce, .58) }
                        Rectangle { y: -8; width: parent.width; height: zone.pressed ? 29 : 30; radius: 4; color: survol.hovered ? p.mel(touche.ton, "white", .82) : touche.ton }
                        Rectangle {          // l’ombre du coffret
                            width: parent.width; height: 6
                            gradient: Gradient { GradientStop { position: 0; color: Qt.alpha(p.fonce, .38) } GradientStop { position: 1; color: Qt.alpha(p.fonce, 0) } }
                        }
                        Mot { id: libelle; y: zone.pressed ? 0 : 1; height: 22; anchors.horizontalCenter: parent.horizontalCenter; verticalAlignment: Text.AlignVCenter
                              width: Math.min(implicitWidth, parent.width - 8); text: touche.modelData.text; font.family: p.police; font.pixelSize: touches.serree ? 12 : 14; font.weight: Font.DemiBold
                              color: touche.pleine ? PetalePanneaux.surAccent : p.fonce }
                        HoverHandler { id: survol }
                        MouseArea { id: zone; anchors.fill: parent; onClicked: p.banniere.agir(touche.modelData) }
                    }
                }
            }

            Rectangle {                      // le coffret
                x: 2; y: p.haut; width: 396; height: p.coffre; radius: 5; color: p.bois(.36)
                Rectangle {
                    x: 2; y: 2; width: 392; height: parent.height - 4; radius: 3
                    gradient: Gradient {
                        GradientStop { position: 0; color: p.mel(p.bois(1), "white", .86) }
                        GradientStop { position: .1; color: p.bois(.92) }
                        GradientStop { position: 1; color: p.bois(.78) }
                    }
                }
                Item {
                    x: 6; y: 3; width: 90; height: p.coffre - 6
                    layer.enabled: p.descente < 1; layer.smooth: true          // en image le temps du mouvement, comme la plaque
                    visible: p.monte + p.haut + p.coffre / 2 + 20 > 0          // le rendu logiciel de Qt ne coupe pas une forme entièrement hors du cadre
                    Dessine { Trace { fillColor: p.mel(p.bois(.36), "black", .55); d: Dessin.trous(90, p.coffre - 6, 8.6, 2.2, 23) } }
                    Rectangle {
                        anchors.centerIn: parent; width: 40; height: 40; radius: 20
                        color: p.mel(p.fonce, "black", p.nuit ? .78 : .92); border.width: 1.5; border.color: p.bois(.36)
                        ClippingRectangle {
                            anchors.centerIn: parent; width: 24; height: 24; radius: 6; color: "transparent"
                            Image { id: image; anchors.fill: parent; source: p.banniere.icone; sourceSize: Qt.size(48, 48); fillMode: Image.PreserveAspectCrop }
                        }
                        Ico { anchors.centerIn: parent; width: 24; height: 24; nom: "notifications"; taille: 22; color: p.ambre; visible: image.status !== Image.Ready }
                    }
                }
                Rectangle {                  // la plaque
                    x: 100; y: corps.lineCount > 1 ? 3 : 4; width: 291; height: parent.height - 2 * y; color: p.bois(.36)
                    layer.enabled: p.descente < 1; layer.smooth: true
                    Rectangle { x: 1; y: 1; width: 289; height: parent.height - 2; radius: 1; color: p.clair }
                    Rectangle { x: 1; y: parent.height - 3.5; width: 289; height: 2.5; color: PetalePanneaux.ambre }
                    Column {
                        id: contenu
                        x: 9; y: (parent.height - 2.5 - height) / 2; width: 273
                        Item {
                            width: parent.width; height: 13
                            Mot { id: appli; width: parent.width - quand.width - 10; height: 13; verticalAlignment: Text.AlignVCenter; text: p.banniere.appli; color: p.second; font.weight: Font.Bold }
                            Mot { id: quand; anchors.right: parent.right; height: 13; verticalAlignment: Text.AlignVCenter; text: p.banniere.quand; color: p.second }
                        }
                        Mot { width: parent.width; height: 17; verticalAlignment: Text.AlignVCenter
                              text: p.banniere.titre; font.family: p.police; font.pixelSize: 16; font.weight: Font.Bold }
                        Item {               // Qt compte 3 px de plus sous la dernière ligne
                            width: parent.width; height: corps.lineCount * 14; visible: p.banniere.texte !== ""
                            Mot { id: corps; width: parent.width; text: p.banniere.texte; color: p.second
                                  lineHeightMode: Text.FixedHeight; lineHeight: 14; wrapMode: Text.Wrap; maximumLineCount: 2 }
                        }
                    }
                }
            }
        }
    }
}
