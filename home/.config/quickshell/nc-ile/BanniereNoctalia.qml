// Notification du thème Noctalia : le petit disque de la pilule en descend, grandit et porte l'icône de l'appli ; la carte
// n'est éclairée que de son côté. Dessin seulement : contenu, clics, survol et durée viennent de Banniere.qml (banniere).
import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets
import "ThemeAgents.js" as Teintes

Item {
    id: f
    required property var banniere

    // ── Ce que lit Ile.qml ; l'ombre dépasse de 10 px de chaque côté, de 6 en bas ──
    readonly property int largeurVoulue: largeur + 20
    readonly property int hauteurVoulue: ecart + hauteur + 6
    readonly property int largeur: 380
    readonly property int hauteur: rangees.visible ? rangees.y + rangees.height + 12 : 64
    readonly property int ecart: 6                           // entre la pilule et la carte

    readonly property color papier: PetalePanneaux.papier
    readonly property color encre: PetalePanneaux.encre
    readonly property color accent: PetalePanneaux.accent
    readonly property bool jour: papier.hslLightness > .5
    readonly property color sec: Teintes.lisible(PetalePanneaux.secondaire, Teintes.melanger(accent, .14, papier), encre)
    readonly property color surAccent: Teintes.lisible(PetalePanneaux.surAccent, accent, PetalePanneaux.surAccent.hslLightness < .5 ? "#000000" : "#ffffff")
    readonly property bool enDeux: corps.lineCount > 1       // le message prend deux lignes : l'appli passe à côté de l'heure

    // ── Mouvement : 340 ms pour arriver, 190 pour rentrer dans la pilule ──
    function bout(v, debut, fin) { return Math.max(0, Math.min(1, (v - debut) / (fin - debut))) }
    readonly property real t: Math.min(1, banniere.entree * 430 / 340)
    readonly property real depart: Math.min(1, banniere.sortie * 360 / 190)
    readonly property real ouvert: (1 - Math.pow(1 - bout(t, 0, .75), 3)) * (1 - depart * depart)
    readonly property real ecrit: bout(t, .34, .75) * (1 - bout(depart, 0, .3))

    component Mot: Text {
        textFormat: Text.PlainText
        font.family: PetalePanneaux.corps; font.pixelSize: 12
        color: f.sec; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
    }

    // ── La carte, de la taille de la pilule à la sienne ──
    Item {
        x: 10; y: f.ecart - 36 * (1 - f.ouvert); width: f.largeur
        opacity: Math.min(1, f.ouvert * 6)
        transform: Scale {
            origin.x: f.largeur / 2
            xScale: 1 - (1 - f.banniere.largeurPilule / f.largeur) * (1 - f.ouvert)
            yScale: 1 - (1 - 30 / f.hauteur) * (1 - f.ouvert)
        }
        OmbreSakura { x: 1; y: 3; width: f.largeur - 2; height: f.hauteur - 6; flou: 6; force: .5; rayon: 22; voiles: 14 }
        Rectangle { width: f.largeur; height: f.hauteur; radius: 22; color: f.papier }
        Shape {
            preferredRendererType: Shape.CurveRenderer
            ShapePath {                                      // la lueur du disque
                strokeWidth: -1
                fillGradient: RadialGradient {
                    centerX: 33; centerY: 32; centerRadius: 165; focalX: 33; focalY: 32
                    GradientStop { position: 0; color: Qt.alpha(f.accent, .34) }
                    GradientStop { position: .25; color: Qt.alpha(f.accent, .17) }
                    GradientStop { position: .5; color: Qt.alpha(f.accent, .07) }
                    GradientStop { position: .75; color: Qt.alpha(f.accent, .02) }
                    GradientStop { position: 1; color: Qt.alpha(f.accent, 0) }
                }
                PathSvg { path: `M0 22A22 22 0 0 1 22 0H200V${f.hauteur}H22A22 22 0 0 1 0 ${f.hauteur - 22}Z` }
            }
            ShapePath {                                      // le bord, éclairé du même côté
                id: bord
                readonly property color loin: Qt.tint(PetalePanneaux.filet, Qt.alpha(f.accent, .20))
                strokeWidth: -1; fillRule: ShapePath.OddEvenFill
                fillGradient: RadialGradient {
                    centerX: 33; centerY: 32; centerRadius: 210; focalX: 33; focalY: 32
                    GradientStop { position: 0; color: Qt.tint(f.accent, Qt.alpha(f.jour ? "white" : f.encre, .35)) }
                    GradientStop { position: .35; color: Qt.tint(bord.loin, Qt.alpha(f.accent, .75)) }
                    GradientStop { position: 1; color: bord.loin }
                }
                PathSvg {
                    readonly property int l: f.largeur
                    readonly property int h: f.hauteur
                    path: `M0 22A22 22 0 0 1 22 0H${l - 22}A22 22 0 0 1 ${l} 22V${h - 22}A22 22 0 0 1 ${l - 22} ${h}H22A22 22 0 0 1 0 ${h - 22}Z`
                        + `M1 22A21 21 0 0 1 22 1H${l - 22}A21 21 0 0 1 ${l - 1} 22V${h - 22}A21 21 0 0 1 ${l - 22} ${h - 1}H22A21 21 0 0 1 1 ${h - 22}Z`
                }
            }
        }
    }

    // ── Le disque : celui de la pilule, qui grandit ──
    Item {
        readonly property real departX: f.width / 2 - f.banniere.largeurPilule / 2 + 19.5
        x: departX + (43 - departX) * f.ouvert; y: -15 + (f.ecart + 47) * f.ouvert
        scale: .25 + .75 * f.ouvert
        opacity: Math.min(1, f.ouvert * 6)
        Shape {
            x: -20; y: -20
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                fillGradient: RadialGradient {
                    centerX: 14.4; centerY: 12; centerRadius: 31; focalX: 14.4; focalY: 12
                    GradientStop { position: 0; color: Qt.tint(f.accent, Qt.alpha(f.jour ? "white" : f.encre, f.jour ? .2 : .42)) }
                    GradientStop { position: 1; color: f.accent }
                }
                PathSvg { path: "M0 20A20 20 0 0 1 40 20A20 20 0 0 1 0 20Z" }
            }
        }
        ClippingRectangle {                                  // une photo remplit le disque, l'icône d'une appli se pose dessus
            readonly property bool photo: f.banniere.icone !== "" && f.banniere.icone === f.banniere.vue?.image
            x: -width / 2; y: x; width: photo ? 37 : 26; height: width; radius: photo ? width / 2 : 0
            color: "transparent"; opacity: f.ecrit
            Image { id: image; anchors.fill: parent; source: f.banniere.icone; sourceSize: Qt.size(111, 111); fillMode: Image.PreserveAspectCrop }
        }
        Ico { x: -12; y: -12; width: 24; height: 24; nom: "notifications"; taille: 22; color: f.surAccent; visible: image.status !== Image.Ready; opacity: f.ecrit }
    }

    // ── Les textes et les boutons, à leur place dès le départ ──
    Item {
        x: 10; y: f.ecart; width: f.largeur; height: f.hauteur
        opacity: f.ecrit; visible: opacity > 0
        Item {
            x: 64; width: f.largeur - x - 18
            Mot {
                id: appli
                x: f.enDeux ? quand.x - width : 0; y: quand.y; height: quand.height
                width: f.enDeux ? Math.min(Math.ceil(mesure.advanceWidth(text)), 100) : quand.x - 10
                horizontalAlignment: f.enDeux ? Text.AlignRight : Text.AlignLeft
                text: f.banniere.appli
            }
            Mot {
                id: quand
                anchors.right: parent.right; y: corps.visible ? 7 : 14; height: f.enDeux ? 17 : 15
                text: (f.enDeux && f.banniere.quand ? " · " : "") + f.banniere.quand
            }
            Mot {
                y: f.enDeux ? 7 : corps.visible ? 22 : 30; width: f.enDeux ? appli.x - 12 : parent.width; height: 17
                text: f.banniere.titre; font.pixelSize: 14; font.weight: Font.DemiBold; color: f.encre
            }
            Mot {
                id: corps
                y: f.enDeux ? 24 : 39; width: parent.width
                visible: text !== ""
                text: f.banniere.texte; font.pixelSize: 13; color: Qt.tint(f.sec, Qt.alpha(f.encre, .4))
                wrapMode: Text.Wrap; maximumLineCount: 2; lineHeightMode: Text.FixedHeight; lineHeight: 15.5
            }
        }
        FontMetrics { id: mesure; font.family: PetalePanneaux.corps; font.pixelSize: 12; font.weight: Font.DemiBold }
        Flow {
            id: rangees
            objectName: "nc-banniere-boutons"
            readonly property bool serre: f.banniere.boutons.length > 5     // les six d'une capture tiennent sur une rangée
            readonly property int marges: serre ? 14 : 20
            readonly property real longueur: f.banniere.boutons.reduce((l, b) => l + Math.ceil(mesure.advanceWidth(b.text)) + marges + spacing, -spacing)
            x: longueur <= f.largeur - 78 ? 64 : 14          // sous le texte, ou sur toute la largeur s'ils sont nombreux
            y: 62; width: f.largeur - x - 14; spacing: serre ? 4 : 6
            visible: f.banniere.boutons.length > 0
            Repeater {
                model: f.banniere.boutons
                Rectangle {
                    id: bouton
                    required property var modelData
                    required property int index
                    // Un seul allumé, le premier, tant qu'ils sont peu nombreux (parmi six, rien ne dit lequel compte)
                    readonly property bool allume: index === 0 && f.banniere.boutons.length < 4
                    width: Math.min(rangees.width, Math.ceil(mesure.advanceWidth(modelData.text)) + rangees.marges); height: 26; radius: 13
                    color: allume ? f.accent : "transparent"
                    border.width: allume ? 0 : 1; border.color: Qt.tint(f.papier, Qt.alpha(f.sec, .45))
                    Mot { anchors.fill: parent; anchors.leftMargin: rangees.marges / 2 - 1; anchors.rightMargin: anchors.leftMargin; horizontalAlignment: Text.AlignHCenter
                          text: bouton.modelData.text; font.weight: Font.DemiBold; color: bouton.allume ? f.surAccent : f.encre }
                    Rectangle { anchors.fill: parent; radius: 13; color: f.encre; opacity: zone.pressed ? .22 : zone.containsMouse ? .10 : 0 }
                    MouseArea { id: zone; anchors.fill: parent; hoverEnabled: true; onClicked: f.banniere.agir(bouton.modelData) }
                }
            }
        }
    }
}
