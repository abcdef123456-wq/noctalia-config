// Notification du thème Papier : le feuillet d'un bloc de messages téléphoniques. Il se déplie sous la pilule, puis
// s'arrache et tombe. Dessin seulement : contenu, clics, survol et durée viennent de Banniere.qml (banniere).
import QtQuick
import QtQuick.Shapes

Item {
    id: f
    required property var banniere

    // ── Ce que lit Ile.qml ──
    readonly property int largeurVoulue: 448
    readonly property int hauteurVoulue: ecart + hauteurFeuille

    readonly property int ecart: 13          // entre la pilule et le feuillet
    readonly property real basTexte: Math.max(textes.y + textes.height, vignette.visible ? vignette.y + vignette.height : 0)
    readonly property int hauteurFeuille: Math.ceil(basTexte + (cases.visible ? 16 + cases.height + 11 : 19))
    readonly property color encre: PetalePanneaux.encre
    readonly property color sec: PetalePanneaux.secondaire
    readonly property color accent: PetalePanneaux.accent
    readonly property string police: Qt.fontFamilies().includes("NC Papier") ? "NC Papier" : PetalePanneaux.titre

    // ── Mouvement : déplié en 400 ms, avec un léger retour ; puis il bascule et tombe ──
    readonly property real pose: 1 - Math.pow(1 - Math.min(1, banniere.entree * 1.075), 2)
    readonly property real retour: Math.max(0, (pose - .62) / .38)
    readonly property real chute: banniere.sortie * banniere.sortie

    component Mot: Text {
        textFormat: Text.PlainText
        font.family: f.police; font.pixelSize: 16
        color: f.encre; elide: Text.ElideRight
    }

    Item {
        id: feuille
        x: 34 * f.chute; y: f.ecart - 8 * (1 - f.pose) + 250 * f.chute
        width: 448; height: f.hauteurFeuille
        opacity: Math.min(1, f.pose * 8, (1 - f.chute) / .3)
        transform: [
            Rotation { origin.x: 224; axis { x: 1; y: 0; z: 0 }
                       angle: (f.pose < .62 ? 100 * f.pose / .62 - 88 : 12 * (1 - f.retour * f.retour * (3 - 2 * f.retour)))
                              + (f.chute < .3 ? 26 * f.chute / .3 : 26 + 32 * (f.chute - .3) / .7) },
            Rotation { origin.x: 224; angle: f.chute < .3 ? 1.5 * f.chute / .3 : 1.5 + 7.5 * (f.chute - .3) / .7 }
        ]

        Repeater {                           // ombre floue de 15 px, décalée de 12 : des feuilles presque transparentes, sans nuanceur
            model: 25
            Rectangle {
                required property int index
                readonly property int bord: 2 * index - 12
                x: -bord; y: 12 - bord; width: 448 + 2 * bord; height: feuille.height + 2 * bord
                radius: bord + 14
                color: Qt.alpha(PetalePanneaux.papier.hslLightness < .5 ? "black" : f.encre, .018 * Math.exp(-bord * bord / 450))
            }
        }
        Rectangle { objectName: "nc-papier-banniere-feuillet"; anchors.fill: parent; color: PetalePanneaux.papier; border.width: 1; border.color: PetalePanneaux.filet }
        Rectangle { width: 448; height: 10; color: f.accent }

        // ── En-tête ──
        Mot { x: 26; y: 19; width: heure.x - x - 12; text: "Message"; font.pixelSize: 19; font.weight: Font.DemiBold; color: f.accent }
        Mot { id: heure; anchors.right: parent.right; anchors.rightMargin: 26; y: 22; text: f.banniere.quand; font.italic: true; color: f.sec }
        Rectangle { x: 26; y: 49; width: 396; height: 1.5; color: f.accent }

        // ── Qui, quoi ──
        Column {
            id: textes
            x: 26; y: 57; width: vignette.visible ? vignette.x - x - 16 : 396
            Mot { width: parent.width; height: 22; text: f.banniere.appli; font.italic: true; color: f.sec }
            Mot { width: parent.width; height: 27; text: f.banniere.titre; visible: text !== ""; font.pixelSize: 21; font.weight: Font.DemiBold }
            Mot { width: parent.width; text: f.banniere.texte; visible: text !== ""; font.pixelSize: 17; wrapMode: Text.Wrap; maximumLineCount: 2 }
        }
        Rectangle {                          // l'image, ou l'icône de l'appli, collée à droite
            id: vignette
            anchors.right: parent.right; anchors.rightMargin: 26
            y: 63; width: 64; height: 64
            visible: image.status === Image.Ready
            color: PetalePanneaux.fondDoux; border.width: 1; border.color: PetalePanneaux.filet
            Image {
                id: image
                anchors.fill: parent; anchors.margins: 6
                source: f.banniere.icone; sourceSize: Qt.size(104, 104); fillMode: Image.PreserveAspectCrop; clip: true
            }
        }

        // ── Les boutons de la notification : une case à cocher chacun, cochée au clic ──
        Rectangle { x: 26; y: f.basTexte + 12; width: 396; height: 1.5; color: PetalePanneaux.filet; visible: cases.visible }
        Flow {
            id: cases
            x: 26; y: f.basTexte + 16; width: 416        // chaque case porte son écart de 20 px
            visible: f.banniere.boutons.length > 0
            Repeater {
                model: f.banniere.boutons
                Item {
                    id: bouton
                    required property var modelData
                    property bool coche: false
                    width: Math.min(416, 43 + nom.implicitWidth); height: 28
                    Rectangle {
                        y: 7; width: 15; height: 15
                        color: zone.containsMouse ? PetalePanneaux.rose : "transparent"
                        border.width: 1.5; border.color: zone.containsMouse || bouton.coche ? f.accent : f.sec
                    }
                    Shape {
                        y: 6; width: 16; height: 16; visible: bouton.coche || zone.pressed
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath { fillColor: "transparent"; strokeColor: f.accent; strokeWidth: 2.6; PathSvg { path: "M3.5 8l3.2 4L14 1.5" } }
                    }
                    Mot { id: nom; x: 23; width: parent.width - x - 20; height: 28; verticalAlignment: Text.AlignVCenter
                          text: bouton.modelData.text; font.pixelSize: 15; font.weight: Font.DemiBold; color: zone.containsMouse ? f.accent : f.encre }
                    MouseArea { id: zone; width: parent.width - 20; height: 28; hoverEnabled: true; onClicked: { bouton.coche = true; f.banniere.agir(bouton.modelData) } }
                }
            }
        }
    }
}
