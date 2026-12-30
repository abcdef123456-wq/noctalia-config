// Notification du thème Papier : le feuillet d'un bloc de messages téléphoniques. Il se déplie sous la pilule, puis
// s'arrache et tombe. Dessin seulement : contenu, clics, survol et durée viennent de Banniere.qml (banniere).
import QtQuick
import QtQuick.Shapes

Item {
    id: f
    required property var banniere

    // ── Ce que lit Ile.qml, ombre comprise : au plus 76 px de haut sans bouton, 112 avec une rangée ──
    readonly property int largeurVoulue: 400
    readonly property int hauteurVoulue: ecart + hauteurFeuille + ombre

    readonly property int ecart: 5           // entre la pilule et le feuillet
    readonly property int ombre: 5           // ce dont elle dépasse du feuillet, sur les côtés et en bas
    readonly property int largeur: largeurVoulue - 2 * ombre
    readonly property int lignes: banniere.texte === "" ? 0 : corps.lineCount
    readonly property int basTexte: textes.y + (banniere.titre === "" ? 0 : 17) + 14 * lignes + (lignes > 1 ? 3 : 5)
    readonly property int hauteurFeuille: basTexte + (cases.visible ? cases.height + 5 : 0)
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
        font.family: f.police; font.pixelSize: 12
        color: f.encre; elide: Text.ElideRight
    }

    Item {
        id: feuille
        x: f.ombre + 24 * f.chute; y: f.ecart - 6 * (1 - f.pose) + 170 * f.chute
        width: f.largeur; height: f.hauteurFeuille
        opacity: Math.min(1, f.pose * 8, (1 - f.chute) / .3)
        transform: [
            Rotation { origin.x: f.largeur / 2; axis { x: 1; y: 0; z: 0 }
                       angle: (f.pose < .62 ? 100 * f.pose / .62 - 88 : 12 * (1 - f.retour * f.retour * (3 - 2 * f.retour)))
                              + (f.chute < .3 ? 26 * f.chute / .3 : 26 + 32 * (f.chute - .3) / .7) },
            Rotation { origin.x: f.largeur / 2; angle: f.chute < .3 ? 1.5 * f.chute / .3 : 1.5 + 7.5 * (f.chute - .3) / .7 }
        ]

        Repeater {                           // ombre douce : des feuilles presque transparentes, sans nuanceur
            model: f.ombre
            Rectangle {
                required property int index
                x: -index - 1; y: 1 - index; width: f.largeur + 2 * index + 2; height: feuille.height + 2 * index
                radius: index + 2
                color: Qt.alpha(PetalePanneaux.papier.hslLightness < .5 ? "black" : f.encre, .05)
            }
        }
        Rectangle { objectName: "nc-papier-banniere-feuillet"; anchors.fill: parent; color: PetalePanneaux.papier; border.width: 1; border.color: PetalePanneaux.filet }

        // ── La reliure porte l'appli et l'heure ──
        Rectangle {
            width: parent.width; height: 16; color: f.accent
            Mot { x: 14; width: heure.x - x - 12; height: parent.height; verticalAlignment: Text.AlignVCenter; text: f.banniere.appli; font.italic: true; color: PetalePanneaux.surAccent }
            Mot { id: heure; anchors.right: parent.right; anchors.rightMargin: 14; height: parent.height; verticalAlignment: Text.AlignVCenter; text: f.banniere.quand; font.italic: true; color: PetalePanneaux.surAccent }
        }

        Column {
            id: textes
            x: 14; y: f.lignes > 1 ? 18 : 21; width: (vignette.visible ? vignette.x - 12 : f.largeur - 14) - x
            Mot { width: parent.width; height: 17; verticalAlignment: Text.AlignVCenter; text: f.banniere.titre; visible: text !== ""; font.pixelSize: 14; font.weight: Font.DemiBold }
            Mot { id: corps; width: parent.width; text: f.banniere.texte; visible: text !== ""
                  wrapMode: Text.Wrap; maximumLineCount: 2; lineHeightMode: Text.FixedHeight; lineHeight: 14 }
        }
        Rectangle {                          // l'image, ou l'icône de l'appli, collée à droite
            id: vignette
            anchors.right: parent.right; anchors.rightMargin: 14
            y: Math.round((16 + f.basTexte - height) / 2); width: 36; height: 36
            visible: image.status === Image.Ready
            color: PetalePanneaux.fondDoux; border.width: 1; border.color: PetalePanneaux.filet
            Image {
                id: image
                anchors.fill: parent; anchors.margins: 3
                source: f.banniere.icone; sourceSize: Qt.size(60, 60); fillMode: Image.PreserveAspectCrop; clip: true
            }
        }

        // ── Les boutons de la notification : une case à cocher chacun, cochée au clic ──
        Rectangle { x: 14; y: f.basTexte; width: f.largeur - 28; height: 1; color: PetalePanneaux.filet; visible: cases.visible }
        FontMetrics { id: mesure; font.family: f.police; font.pixelSize: 12; font.weight: Font.DemiBold }
        Flow {
            id: cases
            // Marge : la case et son blanc, 16 px. L'écart, 14 px au plus, est porté par chaque case
            readonly property var rang: f.banniere.ranger(mesure, width - 14, [[8, 14, 12], [8, 10, 12], [8, 9, 11]])
            x: 14; y: f.basTexte + 3; width: f.largeur - 14
            visible: f.banniere.boutons.length > 0
            Repeater {
                model: f.banniere.boutons
                Item {
                    id: bouton
                    required property var modelData
                    required property int index
                    property bool coche: false
                    width: cases.rang.largeurs[index] + cases.rang.ecart; height: 22
                    Rectangle {
                        y: 5; width: 11; height: 11
                        color: zone.containsMouse ? PetalePanneaux.rose : "transparent"
                        border.width: 1; border.color: zone.containsMouse || bouton.coche ? f.accent : f.sec
                    }
                    Shape {
                        y: 4; width: 12; height: 12; visible: bouton.coche || zone.pressed
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath { fillColor: "transparent"; strokeColor: f.accent; strokeWidth: 2; PathSvg { path: "M2.5 6l2.6 3L10.5 1.5" } }
                    }
                    Mot { x: 16; width: zone.width - x + 4; height: 21; verticalAlignment: Text.AlignVCenter
                          text: bouton.modelData.text; font.pixelSize: cases.rang.taille; font.weight: Font.DemiBold; color: zone.containsMouse ? f.accent : f.encre }
                    MouseArea { id: zone; width: parent.width - cases.rang.ecart; height: 22; hoverEnabled: true; onClicked: { bouton.coche = true; f.banniere.agir(bouton.modelData) } }
                }
            }
        }
    }
}
