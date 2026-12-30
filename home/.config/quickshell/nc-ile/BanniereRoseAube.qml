// Notification du thème Rose aube, « la jardinière » : un bac de bois peint sort de la pilule, puis ses rosiers poussent.
// Dessin seulement : contenu, clics, survol et durée viennent de Banniere.qml (banniere).
import QtQuick
import QtQuick.Shapes
import QtQuick.Window
import Quickshell
import Quickshell.Widgets
import "FleursRoseAube.js" as Fleurs

Item {
    id: j
    required property var banniere

    // ── Ce que lit Ile.qml ──
    readonly property int largeurVoulue: 400
    readonly property int hauteurVoulue: bac.y + bac.height + 3

    PaletteRoseAube { id: c }
    readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio

    // ── Mouvement : 340 ms à l'arrivée, 200 au départ ──
    function part(v, debut, fin) { return Math.max(0, Math.min(1, (v - debut) / (fin - debut))) }
    function doux(x) { return 1 - Math.pow(1 - x, 3) }
    function rebond(x) { return 1 + 2.2 * Math.pow(x - 1, 3) + 1.2 * Math.pow(x - 1, 2) }
    readonly property real arrivee: part(banniere.entree, 0, .79)
    readonly property real depart: part(banniere.sortie, 0, .55)
    readonly property real sorti: doux(part(arrivee, 0, .66)) - Math.pow(part(depart, .15, 1), 2)

    // Moitié gauche des rosiers, en trois touffes qui poussent l'une après l'autre ; l'autre moitié est son reflet
    readonly property var plantes: [
        [["f", 24, 22, 24, -128, "sombre"], ["f", 62, 22, 25, -72, "sombre"], ["f", 106, 22, 25, -84, "sombre"], ["f", 150, 22, 24, -124, "sombre"], ["f", 196, 22, 20, -62, "sombre"], ["f", 172, 22, 23, -58, "sombre"], ["f", 14, 22, 20, -62, "feuille"], ["f", 126, 22, 24, -118, "sombre"]],
        [["f", 40, 22, 25, -104, "feuille", 1], ["f", 88, 22, 26, -118, "feuille"], ["f", 132, 22, 25, -58, "feuille", 1], ["f", 180, 22, 23, -98, "feuille", 1], ["f", 66, 22, 24, -96, "feuille"], ["r", 158, 13.5, 8.5, 60, "rosePale"], ["r", 48, 13, 8.5, 30, "rosePale"], ["r", 100, 15.5, 6.5, 40, "rosePale"]],
        [["r", 118, 12, 9.5, 70, "rosePale"], ["r", 80, 11.5, 11, 10, "rose"], ["r", 188, 14.5, 7, 20, "rose"], ["r", 30, 15.5, 6.5, 80, "coeur"], ["r", 140, 16, 6.5, 0, "rose"]]]
    function reflet(touffe) { return touffe.concat(touffe.map(q => { const r = q.slice(); r[1] = 400 - q[1]; if (q[0] === "f") r[4] = -180 - q[4]; return r })) }

    component Mot: Text {
        textFormat: Text.PlainText
        font.family: c.police; font.pixelSize: 12
        color: c.sec; elide: Text.ElideRight
    }
    component Arche: Shape {                 // le dessus bombé de la pilule
        id: arche
        property color fond
        property color trait: c.arete
        property real bombe: 6
        property real coin: 6
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: arche.fond; strokeColor: arche.trait
            PathSvg { path: {
                const l = arche.width - .5, h = arche.height - .5, r = arche.coin, m = arche.width / 2
                return `M.5 ${arche.bombe}Q.5 .5 ${m} .5Q${l} .5 ${l} ${arche.bombe}V${h - r}Q${l} ${h} ${l - r} ${h}H${r + .5}Q.5 ${h} .5 ${h - r}Z`
            } }
        }
    }

    Item {
        anchors.fill: parent
        opacity: Math.min(1, j.arrivee * 10, (1 - j.depart) * 4)
        transformOrigin: Item.Top
        scale: .22 + .78 * j.sorti

        OmbreSakura { x: 12; y: 28; width: 376; height: bac.height - 9; flou: 6; force: .34; rayon: 5; visible: j.sorti > .5 }

        Repeater {
            model: j.plantes
            Image {
                required property var modelData
                required property int index
                readonly property real pousse: j.rebond(j.part(j.arrivee, .3 + .12 * index, .76 + .12 * index)) - j.part(j.depart, 0, .4)
                y: -6 + 26 * (1 - pousse); width: 400; height: 30
                visible: pousse > .02
                asynchronous: true
                sourceSize: Qt.size(Math.round(800 * j.finesse), Math.round(60 * j.finesse))         // deux fois plus fine : nette même entre deux pixels
                source: Fleurs.touffe(400, 30, j.reflet(modelData).map(q => { const r = q.slice(); r[2] += 3; return r }), c.teintes)
            }
        }

        // ── Le bac : la face, la lèvre, un poteau à boule de chaque côté ──
        Item {
            id: bac
            y: 17; width: 400; height: contenu.y + contenu.height + (boutons.visible ? 7 : 3)
            Rectangle {
                objectName: "nc-rose-aube-banniere"
                x: 12; y: 4; width: 376; height: parent.height - 4; color: c.papier; border.width: 1; border.color: c.arete
                gradient: Gradient {
                    GradientStop { position: 0; color: c.melange(c.papier, .4, c.doux) }
                    GradientStop { position: .2; color: c.papier }
                }
            }
            Rectangle { x: 6; width: 388; height: 7; radius: 2; color: c.melange(c.accent, .24, c.papier); border.width: 1; border.color: c.arete }
            Repeater {
                model: [4, 383]
                Item {
                    required property int modelData
                    x: modelData; width: 13; height: bac.height
                    Rectangle { x: 2; y: parent.height - 1; width: 9; height: 4; radius: 1; color: c.melange(c.accent, .5, c.papier); border.width: 1; border.color: c.arete }
                    Rectangle { y: -4; width: 13; height: parent.height + 4; radius: 2; color: c.papier; border.width: 1; border.color: c.arete }
                    Rectangle { x: 4; y: 13; width: 5; height: parent.height - 19; radius: 1; color: "transparent"; border.width: 1; border.color: c.moulure }
                    Rectangle {
                        x: 1; y: -14; width: 11; height: 11; radius: 5.5; border.width: 1; border.color: c.arete
                        gradient: Gradient {
                            GradientStop { position: 0; color: c.melange(c.accent, .24, c.papier) }
                            GradientStop { position: 1; color: c.melange(c.accent, .72, c.papier) }
                        }
                    }
                }
            }

            Item {
                id: contenu
                x: 26; y: 8; width: 348; height: boutons.visible ? 51 + boutons.height : 45
                Arche {
                    y: 5; width: 38; height: 36; bombe: 12
                    fond: c.melange(c.rose, .62, c.papier)
                    ClippingRectangle {
                        x: 7; y: 7; width: 24; height: 24; radius: 6; color: "transparent"
                        Image { id: image; anchors.fill: parent; source: j.banniere.icone; sourceSize: Qt.size(72, 72); fillMode: Image.PreserveAspectCrop }
                    }
                    Ico { x: 7; y: 7; width: 24; height: 24; nom: "notifications"; taille: 21; color: c.accentTexte; visible: image.status !== Image.Ready }
                }
                Item {
                    x: 50; width: 298; height: texte.visible ? texte.y + texte.height : titre.y + 17
                    y: (45 - height) / 2
                    readonly property bool long: texte.lineCount > 1        // l'appli passe à droite du titre, à la place de l'heure
                    id: mots
                    Mot { id: appli; x: mots.long ? 298 - width : 0; y: mots.long ? 2 : 0; width: Math.min(implicitWidth, mots.long ? 92 : quand.x - 10); height: 15
                          text: j.banniere.appli; font.weight: Font.DemiBold; color: c.accentTexte }
                    Mot { id: quand; anchors.right: parent.right; height: 15; text: j.banniere.quand; visible: !mots.long }
                    Mot { id: titre; y: mots.long ? 0 : 13; width: mots.long ? appli.x - 10 : 298; height: 17; text: j.banniere.titre; font.pixelSize: 14; font.weight: Font.DemiBold; color: c.encre }
                    Mot { id: texte; y: titre.y + 17; width: 298; visible: text !== ""; text: j.banniere.texte
                          wrapMode: Text.Wrap; maximumLineCount: 2; lineHeightMode: Text.FixedHeight; lineHeight: 14.5 }
                }
                Flow {                       // au-delà de trois boutons, aucun ne passe avant les autres
                    id: boutons
                    readonly property bool serres: j.banniere.boutons.length > 3
                    readonly property bool six: j.banniere.boutons.length > 5       // une capture : tous sur une rangée
                    visible: j.banniere.boutons.length > 0
                    x: serres ? 0 : 50; y: 51; width: 348 - x; spacing: six ? 4 : 6
                    Repeater {
                        model: j.banniere.boutons
                        Arche {
                            id: bouton
                            required property var modelData
                            required property int index
                            readonly property bool premier: index === 0 && !boutons.serres
                            width: Math.min(boutons.width, Math.round(nom.implicitWidth) + (boutons.six ? 13 : boutons.serres ? 19 : 30)); height: 26
                            fond: premier ? c.accent : zone.containsMouse ? c.melange(c.rose, .5, c.papier) : c.papier; trait: c.accent
                            Mot { id: nom; anchors.horizontalCenter: parent.horizontalCenter; y: boutons.six ? 6 : 5; width: Math.min(implicitWidth, parent.width - 11); text: bouton.modelData.text
                                  font.pixelSize: boutons.six ? 12 : 13; font.weight: Font.DemiBold; color: bouton.premier ? PetalePanneaux.surAccent : c.encre }
                            MouseArea { id: zone; anchors.fill: parent; hoverEnabled: true; onClicked: j.banniere.agir(bouton.modelData) }
                        }
                    }
                }
            }
        }
    }
}
