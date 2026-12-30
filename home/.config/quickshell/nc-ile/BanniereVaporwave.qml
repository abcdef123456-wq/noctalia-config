// Notification du thème Vaporwave, « Cassette éjectée » : une cassette sort de la fente, sous la pilule ; son étiquette porte le
// message, sa bobine de gauche l'icône. Au départ, elle est ravalée par la fente.
// Dessin seulement : le contenu, les clics et le survol viennent de Banniere.qml (banniere).
import QtQuick
import Quickshell.Widgets

Item {
    id: p
    required property var banniere

    // ── Ce que lit Ile.qml, la fente comprise : au plus 76 px de haut sans bouton, 112 avec une rangée ──
    readonly property int largeurVoulue: 400
    readonly property int hauteurVoulue: fente + etiquette.y + etiquette.height + (rangee.visible ? rangee.height + 10 : 5)
    readonly property int fente: 3           // entre la pilule et la cassette
    readonly property int lignes: banniere.texte === "" ? 0 : corps.lineCount

    PaletteVaporwave { id: teinte }

    // ── Mouvement (ms de la maquette) : 400 à l'arrivée, avec un petit dépassement ; 300 au départ ──
    readonly property real arrivee: 1 - Math.pow(1 - Math.min(1, banniere.entree * 430 / 400), 2.5)
    readonly property real depart: Math.pow(Math.min(1, banniere.sortie * 360 / 300), 2.5)
    readonly property real rentree: height + 6
    function suite(v, seuil, a, b, c, frein) { return v < seuil ? a + (b - a) * v / seuil : b + (c - b) * (1 - Math.pow(1 - (v - seuil) / (1 - seuil), frein)) }
    readonly property real glisse: depart > 0 ? suite(depart, .25, 0, 7, -rentree, 1) : suite(arrivee, .7, -rentree, 8, 0, 2)
    readonly property real bascule: depart > 0 ? suite(depart, .25, 0, 5, -34, 1) : suite(arrivee, .7, -38, 7, 0, 2)

    component Mot: Text {
        textFormat: Text.PlainText
        font.family: PetalePanneaux.corps; font.pixelSize: 12
        color: teinte.melange(teinte.sombre, .8, teinte.clair); elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
    }
    component Bobine: Rectangle {
        id: bobine
        property int bande: 19
        width: 48; height: 48; y: etiquette.y + (etiquette.height - height) / 2; radius: 5
        color: teinte.melange(teinte.sombre, .46, "black"); border.width: 1; border.color: teinte.trait
        Rectangle { anchors.centerIn: parent; width: 2 * bobine.bande; height: width; radius: bobine.bande; color: teinte.melange(teinte.sombre, .92, teinte.accent) }
        Rectangle { anchors.centerIn: parent; width: 30; height: 30; radius: 15; color: teinte.clair }
        Repeater {
            model: 3
            Rectangle { required property int index; anchors.centerIn: parent; width: 3; height: 28; rotation: index * 60; color: bobine.color; antialiasing: true }
        }
        Rectangle { anchors.centerIn: parent; width: 22; height: 22; radius: 11; color: teinte.clair }
    }

    // ── La fente : rien ne dépasse au-dessus du bas de la pilule ──
    Item {
        x: -20; width: p.largeurVoulue + 40; height: p.height + 20
        clip: p.glisse !== 0

        Rectangle {
            x: 20; y: p.fente; width: p.largeurVoulue; height: p.hauteurVoulue - p.fente; radius: 6; color: teinte.coque
            antialiasing: true
            transform: ReliefVaporwave { cx: 200; rx: p.bascule; ty: p.glisse; fx: 200; fy: 60; recul: 660 }

            Rectangle { x: 5; y: 1; width: 390; height: 1; color: teinte.trait }

            Bobine {
                x: 7
                Rectangle {
                    anchors.centerIn: parent; width: 26; height: 26; radius: 13; color: teinte.accent
                    ClippingRectangle {
                        readonly property bool photo: p.banniere.icone !== "" && p.banniere.icone === p.banniere.vue?.image
                        anchors.centerIn: parent; width: photo ? 26 : 18; height: width; radius: photo ? 13 : 4; color: "transparent"
                        Image { id: image; anchors.fill: parent; source: p.banniere.icone; sourceSize: Qt.size(52, 52); fillMode: Image.PreserveAspectCrop }
                    }
                    Ico { anchors.centerIn: parent; nom: "notifications"; taille: 17; color: PetalePanneaux.surAccent; visible: image.status !== Image.Ready }
                }
            }
            Bobine { x: 345; bande: 22 }

            // ── L'étiquette ──
            Rectangle {
                id: etiquette
                x: 60; y: 4; width: 280; height: Math.max(48, 31 + 14 * p.lignes + (p.lignes > 1 ? 5 : 7)); radius: 3; color: teinte.clair
                Rectangle { y: parent.height - 3; width: parent.width; height: 3; bottomLeftRadius: 3; bottomRightRadius: 3; gradient: teinte.filet }
                Item {
                    x: 10; y: p.lignes === 0 ? 7 : p.lignes > 1 ? 0 : 2; width: 260      // sans texte, le titre descend au milieu
                    Mot { width: parent.width - quand.width - 12; height: 15; text: p.banniere.appli; color: teinte.sombre; font.weight: Font.DemiBold }
                    Mot { id: quand; anchors.right: parent.right; height: 15; text: p.banniere.quand }
                    Mot {
                        y: 14; width: parent.width; height: 17; text: p.banniere.titre; color: teinte.sombre
                        font.family: teinte.titre; font.italic: true; font.weight: 850; font.pixelSize: 14; font.letterSpacing: -.3
                    }
                    Mot {
                        id: corps
                        y: 31; width: parent.width; text: p.banniere.texte
                        wrapMode: Text.Wrap; maximumLineCount: 2; lineHeightMode: Text.FixedHeight; lineHeight: 14
                    }
                }
            }

            // ── Les boutons : de petites étiquettes ; la place qui reste sur la rangée est partagée entre elles ──
            FontMetrics { id: mesure; font.family: PetalePanneaux.corps; font.pixelSize: 12; font.weight: Font.DemiBold }
            Flow {
                id: rangee
                visible: p.banniere.boutons.length > 0
                x: 7; y: etiquette.y + etiquette.height + 5; width: 386; spacing: rang.ecart
                readonly property var rang: p.banniere.ranger(mesure, width)
                readonly property int reste: Math.max(0, width - rang.largeurs.reduce((somme, l) => somme + l + spacing, -spacing))
                Repeater {
                    model: p.banniere.boutons
                    Rectangle {
                        required property var modelData
                        required property int index
                        readonly property bool vif: survol.hovered || zone.pressed
                        width: rangee.rang.largeurs[index] + Math.floor((rangee.reste + index) / rangee.rang.largeurs.length); height: 22; radius: 3
                        color: vif ? teinte.accent : teinte.clair
                        Mot {
                            anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - 6)
                            text: parent.modelData.text; font.pixelSize: rangee.rang.taille; font.weight: Font.DemiBold; color: parent.vif ? PetalePanneaux.surAccent : teinte.sombre
                        }
                        HoverHandler { id: survol }
                        MouseArea { id: zone; anchors.fill: parent; onClicked: p.banniere.agir(parent.modelData) }
                    }
                }
            }
        }
    }
}
