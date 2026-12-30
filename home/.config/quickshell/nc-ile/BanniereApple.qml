// Notification du thème Apple, « la goutte » : la même matière que le lanceur, en petit. Elle naît sous la pilule, s'en
// détache, et y rentre en partant. Dessin seulement : contenu, clics, survol et durée viennent de Banniere.qml (banniere).
import QtQuick
import Quickshell.Widgets
import "Rangees.js" as Rangees

Item {
    id: f
    required property var banniere

    // ── Ce que lit Ile.qml ; l'ombre dépasse de 10 px de chaque côté, de 8 en bas ──
    readonly property int largeurVoulue: largeur + 20
    readonly property int hauteurVoulue: ecart + hauteur + 8
    readonly property int largeur: 380
    readonly property int hauteur: 62 + (places.length ? (places[places.length - 1].rang + 1) * 33 + 3 : 0)
    readonly property int ecart: 6               // entre la pilule et elle

    readonly property color encre: PetalePanneaux.encre
    readonly property string police: PetalePanneaux.corps
    readonly property bool enDeux: corps.lineCount > 1       // le message prend deux lignes : l'appli passe à côté de l'heure

    // ── Les boutons ; un seul plein, le premier, quand il y en a un ou deux (parmi six, rien ne dit lequel compte) ──
    FontMetrics { id: mesure; font.family: f.police; font.pixelSize: 12; font.weight: Font.DemiBold }
    readonly property var rangement: Rangees.serrer(banniere.boutons.map(b => mesure.advanceWidth(b.text) / 12), [[12, 13, 5], [12, 10, 4], [11, 10, 4], [11, 8, 3]], largeur - 20)
    readonly property var places: rangement.places
    readonly property color plein: PetalePanneaux.couleursFond ? PetalePanneaux.accent : Qt.darker(PetalePanneaux.bleuApple, 1.22)

    component Mot: Text {
        textFormat: Text.PlainText
        font.family: f.police; font.pixelSize: 12
        color: verre.doux; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
    }

    VerreApple {
        id: verre
        x: f.width / 2
        largeur: f.largeur; hauteur: f.hauteur; ecart: f.ecart
        rayon: 22; ombre: 6
        t: Math.min(1, f.banniere.entree / .82) * Math.max(0, 1 - f.banniere.sortie / .55)      // 350 ms, puis 200 pour repartir
    }

    Item {
        x: 10; y: f.ecart
        width: f.largeur; height: f.hauteur
        opacity: verre.arrivee; scale: verre.part; transformOrigin: Item.Top

        ClippingRectangle {
            x: 13; y: 12; width: 38; height: 38; radius: 9
            color: icone.visible ? "transparent" : verre.choix
            Image {
                id: icone
                anchors.fill: parent
                source: f.banniere.icone; sourceSize: Qt.size(114, 114); fillMode: Image.PreserveAspectCrop
                visible: status === Image.Ready
            }
            Ico { anchors.centerIn: parent; visible: !icone.visible; nom: "notifications"; taille: 23; color: f.encre }
        }
        Item {
            x: 62; width: f.largeur - x - 17; height: 62
            Mot { visible: !f.enDeux; y: corps.visible ? 7 : 14; width: quand.x - 10; height: 15; text: f.banniere.appli }
            Mot {
                id: quand
                anchors.right: parent.right; y: corps.visible ? 7 : 14; height: f.enDeux ? 17 : 15
                width: Math.min(implicitWidth, 150); horizontalAlignment: Text.AlignRight
                text: (f.enDeux ? [f.banniere.appli, f.banniere.quand] : [f.banniere.quand]).filter(Boolean).join(" · ")
            }
            Mot {
                y: f.enDeux ? 7 : corps.visible ? 22 : 30; width: f.enDeux ? quand.x - 12 : parent.width; height: 17
                text: f.banniere.titre; font.pixelSize: 14; font.weight: Font.DemiBold; color: f.encre
            }
            Mot {
                id: corps
                y: f.enDeux ? 24 : 39; width: parent.width
                visible: text !== ""
                text: f.banniere.texte; font.pixelSize: 13; color: Qt.tint(PetalePanneaux.papier, Qt.alpha(f.encre, .92))
                wrapMode: Text.Wrap; maximumLineCount: 2; lineHeightMode: Text.FixedHeight; lineHeight: 15.5
            }
        }
        Repeater {
            model: f.banniere.boutons
            Rectangle {
                id: bouton
                required property var modelData
                required property int index
                readonly property bool principal: index === 0 && f.places.length < 3
                readonly property var place: f.places[index] ?? { x: 0, rang: 0, largeur: 0 }
                x: 10 + place.x; y: 60 + 33 * place.rang; width: place.largeur; height: 28; radius: 14
                color: principal ? f.plein : verre.choix
                Mot {
                    anchors.fill: parent; anchors.leftMargin: 2; anchors.rightMargin: 2; horizontalAlignment: Text.AlignHCenter
                    text: bouton.modelData.text; font.pixelSize: f.rangement.police; font.weight: Font.DemiBold
                    color: !bouton.principal ? f.encre : PetalePanneaux.couleursFond ? PetalePanneaux.surAccent : "white"
                }
                Rectangle { anchors.fill: parent; radius: 14; color: f.encre; opacity: zone.pressed ? .22 : zone.containsMouse ? .10 : 0 }
                MouseArea { id: zone; anchors.fill: parent; hoverEnabled: true; onClicked: f.banniere.agir(bouton.modelData) }
            }
        }
    }
}
