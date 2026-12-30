// Notification du thème Brut, « le parpaing » : un bloc de béton à trois alvéoles tombe de derrière la barre et s'arrête net ;
// ses boutons sont un rang de blocs, dessous, qui sort ensuite. Dessin seulement : contenu, clics, survol et durée viennent de
// Banniere.qml (banniere).
import QtQuick
import "Rangees.js" as Rangees

Item {
    id: f
    required property var banniere

    // ── Ce que lit Ile.qml ; 22 px à droite pour le côté du bloc, 12 pour son ombre ──
    readonly property int largeurVoulue: 396
    readonly property int hauteurVoulue: 76 + rangs
    readonly property int barre: 9               // la barre dépasse de la pilule
    readonly property int largeur: 362
    readonly property int hauteur: 53

    readonly property color encre: bloc.fonce
    readonly property string gros: Qt.fontFamilies().includes("NC Brut Etroit") ? "NC Brut Etroit" : PetalePanneaux.titre
    readonly property bool enDeux: corps.lineCount > 1       // le message prend deux lignes : l'appli passe à côté de l'heure

    // ── Les boutons ; un seul à l'accent, le premier, quand il y en a un ou deux (parmi six, rien ne dit lequel compte) ──
    FontMetrics { id: mesure; font.family: f.gros; font.pixelSize: 13; font.weight: Font.ExtraBold; font.capitalization: Font.AllUppercase }
    readonly property var rangement: Rangees.serrer(banniere.boutons.map(b => mesure.advanceWidth(b.text.toUpperCase()) / 13), [[13, 14, 4], [12, 12, 4], [12, 8, 3], [11, 8, 3]], largeur)
    readonly property var places: rangement.places
    readonly property int rangs: places.length ? (places[places.length - 1].rang + 1) * 36 : 0

    // ── La chute accélère et s'arrête net (235 ms), le rang des boutons sort (115) ; au départ, tout remonte en 200 ──
    function bout(x, a, b) { return Math.max(0, Math.min(1, (x - a) / (b - a))) }
    readonly property real chute: Math.pow(bout(banniere.entree, 0, .55), 2.2) - Math.pow(bout(banniere.sortie, 0, .55), 2)
    readonly property real sorti: 1 - Math.pow(1 - bout(banniere.entree, .55, .82), 3)

    component Mot: Text {
        textFormat: Text.PlainText
        font.family: PetalePanneaux.corps; font.pixelSize: 12
        color: f.encre; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
    }

    Item {
        y: f.barre; width: f.largeurVoulue; height: f.hauteurVoulue - y
        clip: true                               // il sort de derrière la barre
        Item {
            y: 11 - (1 - f.chute) * parent.height; width: f.largeur; height: f.hauteur

            Rectangle { x: 14; y: 3; width: 382; height: f.hauteur + f.rangs * f.sorti; color: "#57000000" }

            // ── Le rang du dessous : son côté monte derrière le bloc ──
            Item {
                y: f.hauteur - 11; width: f.largeur + 22; height: f.rangs + 11
                clip: true; visible: f.rangs > 0
                Item {
                    y: 11 - f.rangs * (1 - f.sorti); width: f.largeur; height: f.rangs
                    BlocBrut { id: joint; genre: "noir"; e: 22; anchors.fill: parent; dessus: false }
                    Repeater {
                        model: f.banniere.boutons
                        BlocBrut {
                            id: bouton
                            required property var modelData
                            required property int index
                            readonly property bool principal: index === 0 && f.places.length < 3
                            readonly property var place: f.places[index] ?? { x: 0, rang: 0, largeur: 0 }
                            genre: principal ? "choix" : "beton"; grain: principal ? -1 : index + 1
                            e: 22; dessus: false; cote: place.x + place.largeur > f.largeur - 1
                            x: place.x; y: 4 + 36 * place.rang; width: place.largeur; height: 32
                            Mot {
                                anchors.fill: parent; anchors.leftMargin: 2; anchors.rightMargin: 2; horizontalAlignment: Text.AlignHCenter
                                text: bouton.modelData.text; color: bouton.principal ? PetalePanneaux.surAccent : f.encre
                                font.family: f.gros; font.pixelSize: f.rangement.police; font.weight: Font.ExtraBold; font.capitalization: Font.AllUppercase
                            }
                            Rectangle { anchors.fill: parent; color: f.encre; opacity: zone.pressed ? .24 : zone.containsMouse ? .12 : 0 }
                            MouseArea { id: zone; anchors.fill: parent; hoverEnabled: true; onClicked: f.banniere.agir(bouton.modelData) }
                        }
                    }
                }
            }

            BlocBrut {
                id: bloc
                anchors.fill: parent; e: 22; grain: 4
                Item {                           // les alvéoles, penchées comme le dessus
                    y: -11; width: parent.width; height: 11
                    transform: Matrix4x4 { matrix: Qt.matrix4x4(1, -2, 0, 22, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                    Repeater {
                        model: 3
                        Rectangle {
                            required property int index
                            x: 9 + 118 * index; y: 2; width: 108; height: 6.5; color: Qt.tint(bloc.fonce, "#cc000000"); antialiasing: true
                            Rectangle { width: parent.width; height: 2.5; color: bloc.tons[2]; antialiasing: true }
                            Rectangle { width: 6; height: parent.height; color: bloc.tons[3]; antialiasing: true }
                        }
                    }
                }
                Rectangle { width: parent.width; height: 1; color: "#66ffffff" }
                Rectangle { visible: f.rangs > 0; y: parent.height; width: parent.width; height: 2; color: "#73000000" }

                Rectangle {
                    id: carre
                    readonly property bool photo: f.banniere.icone !== "" && f.banniere.icone === f.banniere.vue?.image
                    x: 9; y: 8; width: 37; height: 37; color: PetalePanneaux.accent
                    Image {
                        id: icone
                        anchors.centerIn: parent; width: carre.photo ? 33 : 29; height: width
                        source: f.banniere.icone; sourceSize: Qt.size(111, 111); fillMode: Image.PreserveAspectCrop; clip: true
                        visible: status === Image.Ready
                    }
                    Ico { anchors.centerIn: parent; visible: !icone.visible; nom: "notifications"; taille: 25; color: PetalePanneaux.surAccent }
                }
                Item {
                    x: 56; width: parent.width - x - 11; height: parent.height
                    Mot { visible: !f.enDeux; y: corps.visible ? 4 : 10; width: quand.x - 10; height: 14; text: f.banniere.appli; font.weight: Font.Bold; font.capitalization: Font.AllUppercase }
                    Mot {
                        id: quand
                        anchors.right: parent.right; y: corps.visible ? 4 : 10; height: f.enDeux ? 18 : 14
                        width: Math.min(implicitWidth, titre.implicitWidth > 125 && f.enDeux ? 110 : 170); horizontalAlignment: Text.AlignRight; font.capitalization: Font.AllUppercase
                        text: (f.enDeux ? [f.banniere.appli, f.banniere.quand] : [f.banniere.quand]).filter(Boolean).join(" · ")
                    }
                    Mot {
                        id: titre
                        y: f.enDeux ? 3 : corps.visible ? 17 : 24; width: f.enDeux ? quand.x - 12 : parent.width; height: 19
                        text: f.banniere.titre; font.family: f.gros; font.pixelSize: 16; font.weight: Font.ExtraBold
                    }
                    Mot {
                        id: corps
                        y: f.enDeux ? 21 : 35; width: parent.width
                        visible: text !== ""
                        text: f.banniere.texte
                        wrapMode: Text.Wrap; maximumLineCount: 2; lineHeightMode: Text.FixedHeight; lineHeight: 14.5
                    }
                }
            }
        }
    }
}
