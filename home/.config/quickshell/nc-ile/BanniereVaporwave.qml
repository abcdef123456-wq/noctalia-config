// Notification du thème Vaporwave, « Cassette éjectée » : une cassette sort de la fente, sous la pilule ; son étiquette porte le
// message, sa bobine de gauche l'icône. Au départ, elle est ravalée par la fente.
// Dessin seulement : le contenu, les clics et le survol viennent de Banniere.qml (banniere).
import QtQuick
import Quickshell.Widgets

Item {
    id: p
    required property var banniere

    // ── Ce que lit Banniere.qml ; l'origine est au bas de la pilule ──
    readonly property int largeurVoulue: 540
    readonly property int hauteurVoulue: 10 + 136 + deuxLignes + rangBoutons
    readonly property int deuxLignes: corps.lineCount > 1 ? 18 : 0
    readonly property int rangBoutons: banniere.boutons.length > 0 ? 38 : 0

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
        font.family: PetalePanneaux.corps; font.pixelSize: 14
        color: teinte.melange(teinte.sombre, .8, teinte.clair); elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
    }
    component Bobine: Rectangle {
        id: bobine
        property int bande: 34
        width: 94; height: 98; y: 15 + p.deuxLignes / 2; radius: 7
        color: teinte.melange(teinte.sombre, .46, "black"); border.width: 1.5; border.color: teinte.trait
        Rectangle { anchors.centerIn: parent; width: 2 * bobine.bande; height: width; radius: bobine.bande; color: teinte.melange(teinte.sombre, .92, teinte.accent) }
        Rectangle { anchors.centerIn: parent; width: 54; height: 54; radius: 27; color: teinte.clair }
        Repeater {
            model: 3
            Rectangle { required property int index; anchors.centerIn: parent; width: 6; height: 50; rotation: index * 60; color: bobine.color; antialiasing: true }
        }
        Rectangle { anchors.centerIn: parent; width: 40; height: 40; radius: 20; color: teinte.clair }
    }

    // ── La fente : rien ne dépasse au-dessus du bas de la pilule ──
    Item {
        x: -20; width: 580; height: p.height + 20
        clip: p.glisse !== 0

        Rectangle {
            x: 20; y: 10; width: 540; height: p.hauteurVoulue - 10; radius: 8; color: teinte.coque
            antialiasing: true
            transform: ReliefVaporwave { cx: 270; rx: p.bascule; ty: p.glisse; fx: 270; fy: 110; recul: 900 }

            Rectangle { x: 6; y: 1; width: 528; height: 1; color: teinte.trait }
            Repeater {                   // reliefs du bas de la coque
                model: [[30, 60], [230, 80], [450, 60]]
                Rectangle { required property var modelData; x: modelData[0]; y: parent.height - 13; width: modelData[1]; height: 5; radius: 2; color: teinte.trait }
            }

            Bobine {
                x: 15
                Rectangle {
                    anchors.centerIn: parent; width: 40; height: 40; radius: 20; color: teinte.accent
                    ClippingRectangle {
                        readonly property bool photo: p.banniere.icone !== "" && p.banniere.icone === p.banniere.vue?.image
                        anchors.centerIn: parent; width: photo ? 40 : 26; height: width; radius: photo ? 20 : 6; color: "transparent"
                        Image { id: image; anchors.fill: parent; source: p.banniere.icone; sourceSize: Qt.size(80, 80); fillMode: Image.PreserveAspectCrop }
                    }
                    Ico { anchors.centerIn: parent; nom: "notifications"; taille: 25; color: PetalePanneaux.surAccent; visible: image.status !== Image.Ready }
                }
            }
            Bobine { x: 431; bande: 41 }

            // ── L'étiquette ──
            Rectangle {
                x: 118; y: 12; width: 304; height: 104 + p.deuxLignes; radius: 3; color: teinte.clair
                Rectangle { y: parent.height - 8; width: parent.width; height: 8; bottomLeftRadius: 3; bottomRightRadius: 3; gradient: teinte.filet }
                Item {
                    x: 16; y: p.banniere.texte === "" ? 20 : 8; width: 272      // sans texte, le titre descend au milieu
                    Mot { width: parent.width - quand.width - 12; height: 20; text: p.banniere.appli; color: teinte.sombre; font.weight: Font.DemiBold }
                    Mot { id: quand; anchors.right: parent.right; height: 20; text: p.banniere.quand }
                    Mot {
                        y: 22; width: parent.width; height: 29; text: p.banniere.titre; color: teinte.sombre
                        font.family: teinte.titre; font.italic: true; font.weight: 850; font.pixelSize: 22; font.letterSpacing: -.55
                    }
                    Mot {
                        id: corps
                        y: 54; width: parent.width; text: p.banniere.texte; font.pixelSize: 15
                        wrapMode: Text.Wrap; maximumLineCount: 2; lineHeightMode: Text.FixedHeight; lineHeight: 19
                    }
                }
            }

            // ── Les boutons : de petites étiquettes, sous la grande ──
            Row {
                x: 16; y: 124 + p.deuxLignes; spacing: 8
                Repeater {
                    model: p.banniere.boutons
                    Rectangle {
                        required property var modelData
                        readonly property bool vif: survol.hovered || zone.pressed
                        width: (508 - 8 * (p.banniere.boutons.length - 1)) / p.banniere.boutons.length; height: 30; radius: 3
                        color: vif ? teinte.accent : teinte.clair
                        Mot {
                            anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - 16); height: 28
                            text: parent.modelData.text; font.weight: Font.DemiBold; color: parent.vif ? PetalePanneaux.surAccent : teinte.sombre
                        }
                        HoverHandler { id: survol }          // pas le survol de la MouseArea : il retirerait celui qui retient la notification
                        MouseArea { id: zone; anchors.fill: parent; onClicked: p.banniere.agir(parent.modelData) }
                    }
                }
            }
        }
    }
}
