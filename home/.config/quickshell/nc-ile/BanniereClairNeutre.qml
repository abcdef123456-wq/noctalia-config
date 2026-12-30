// Notification du thème Clair neutre, « la feuille pliée » : l'icône d'un côté du pli, à la lumière, le texte de l'autre, à
// l'ombre ; les boutons sont sur un rabat qui se déplie après. Dessin seulement : contenu, clics, survol et durée viennent de
// Banniere.qml (banniere).
import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets

Item {
    id: s
    objectName: "nc-neutre-banniere"
    required property var banniere

    // ── Ce que lit Ile.qml ──
    readonly property int largeurVoulue: 384
    readonly property int hauteurVoulue: 5 + 62 + rabat + 4

    PaletteClairNeutre { id: c }
    readonly property color papier: c.papier
    readonly property int rabat: banniere.boutons.length > 0 ? boutons.height + 10 : 0
    readonly property bool long: texte.lineCount > 1        // deux lignes de texte : l'appli prend la place de l'heure, la taille ne change pas

    // ── Mouvement : 330 ms pour sortir (la feuille, puis son rabat), 200 pour rentrer ──
    function part(v, debut, fin) { return Math.max(0, Math.min(1, (v - debut) / (fin - debut))) }
    function doux(x) { return 1 - Math.pow(1 - x, 3) }
    readonly property real depart: Math.pow(part(banniere.sortie, .08, .55), 2)
    readonly property real sorti: Math.min(doux(part(banniere.entree, 0, .5)), 1 - depart)
    readonly property real deplie: Math.min(doux(part(banniere.entree, .28, .77)), 1 - part(banniere.sortie, 0, .25))

    component Mot: Text {
        textFormat: Text.PlainText
        font.family: c.police; font.pixelSize: 12
        color: c.sec; elide: Text.ElideRight
    }
    component Trace: Shape { preferredRendererType: Shape.CurveRenderer }

    Item {
        y: 5 - 22 * (1 - s.sorti)
        width: 384; height: 62 + s.rabat
        opacity: Math.min(1, s.banniere.entree * 12, s.sorti * 4)
        transform: Scale {
            origin.x: 192
            xScale: s.banniere.largeurPilule / 384 * (1 - s.sorti) + s.sorti
            yScale: .45 + .55 * s.sorti
        }

        Item {                               // ses ombres, faites une fois : elles s'étirent quand le rabat s'ouvre
            opacity: s.part(s.sorti, .15, .5)             // pas à travers la feuille quand elle apparaît
            transform: Scale { yScale: (62 + s.rabat * s.deplie) / (62 + s.rabat) }
            OmbreSakura { x: 1; y: 1.5; width: 382; height: 62 + s.rabat; rayon: 12; flou: 4; force: .30 }
            OmbreSakura { x: 4; y: 4; width: 376; height: 62 + s.rabat; rayon: 12; flou: 9; force: .24 }
        }

        // ── Le rabat et ses boutons ──
        Item {
            visible: s.rabat > 0 && s.deplie > 0
            y: 61; width: 384; height: s.rabat + 1
            transform: Scale { yScale: s.deplie }
            Trace {
                ShapePath {
                    strokeWidth: -1
                    fillGradient: LinearGradient {
                        y1: 0; y2: s.rabat
                        GradientStop { position: 0; color: c.ombre(.17) }
                        GradientStop { position: .30; color: c.ombre(.07) }
                        GradientStop { position: 1; color: c.ombre(.03) }
                    }
                    PathSvg { path: `M1.2 0H382.8L384 ${s.rabat - 12}Q384.2 ${s.rabat + 1} 372 ${s.rabat + 1}H12Q-.2 ${s.rabat + 1} 0 ${s.rabat - 12}Z` }
                }
            }
            Flow {
                id: boutons
                readonly property bool serres: s.banniere.boutons.length > 3
                readonly property bool six: s.banniere.boutons.length > 5       // une capture : tous sur une rangée
                x: serres ? 14 : 74; y: 5; width: 370 - x; spacing: six ? 4 : 6
                Repeater {
                    model: s.banniere.boutons
                    Item {
                        id: bouton
                        required property var modelData
                        required property int index
                        readonly property bool premier: index === 0 && !boutons.serres      // au-delà de trois, aucun ne passe avant les autres
                        width: Math.min(boutons.width, nom.implicitWidth + (boutons.six ? 13 : boutons.serres ? 19 : 26)); height: 26
                        Rectangle { x: -.5; y: 1; width: parent.width + 2; height: 27; radius: 8; color: Qt.alpha(c.teinte, .08) }
                        Rectangle { x: .5; y: 1.5; width: parent.width; height: 26; radius: 7; color: Qt.alpha(c.teinte, .18) }
                        Rectangle {
                            anchors.fill: parent; radius: 7
                            color: bouton.premier ? zone.containsMouse ? c.melange(c.accent, .88, c.papier) : c.accent : zone.containsMouse ? c.ombre(.05) : c.blanc
                        }
                        Mot { id: nom; anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - 12); text: bouton.modelData.text
                              font.pixelSize: boutons.six ? 12 : 13; font.weight: Font.DemiBold; color: bouton.premier ? PetalePanneaux.surAccent : c.encre }
                        MouseArea { id: zone; anchors.fill: parent; hoverEnabled: true; onClicked: s.banniere.agir(bouton.modelData) }
                    }
                }
            }
            Rectangle { width: 384; height: parent.height; color: c.teinte; opacity: .22 * (1 - s.deplie); visible: opacity > 0 }
        }

        // ── La feuille, pliée entre l'icône et le texte ; sans rabat, ses quatre coins sont ronds ──
        Trace {
            ShapePath {
                strokeWidth: -1
                fillGradient: LinearGradient { x1: 0; x2: 58; GradientStop { position: 0; color: c.lumiere(.1) } GradientStop { position: 1; color: c.lumiere(1) } }
                PathSvg { path: s.rabat ? "M58 0L12 1.6Q0 2 .1 14L1.2 62H58Z" : "M58 0L12 1.6Q0 2 0 14V48Q0 60 12 60.4L58 62Z" }
            }
            ShapePath {
                strokeWidth: -1
                fillGradient: LinearGradient {
                    x1: 58; x2: 384
                    GradientStop { position: 0; color: c.ombre(.13) }
                    GradientStop { position: .10; color: c.ombre(.055) }
                    GradientStop { position: .34; color: c.papier }
                    GradientStop { position: 1; color: c.lumiere(.3) }
                }
                PathSvg { path: s.rabat ? "M58 0L372 1.6Q384 2 383.9 14L382.8 62H58Z" : "M58 0L372 1.6Q384 2 384 14V48Q384 60 372 60.4L58 62Z" }
            }
        }

        Item {
            width: 384; height: 62
            opacity: s.part(s.sorti, .5, .95)
            ClippingRectangle {
                x: 14; y: 16; width: 30; height: 30; radius: 7; color: "transparent"
                Image { id: image; anchors.fill: parent; source: s.banniere.icone; sourceSize: Qt.size(60, 60); fillMode: Image.PreserveAspectCrop }
            }
            Ico { x: 14; y: 16; width: 30; height: 30; nom: "notifications"; taille: 26; color: c.accent; visible: image.status !== Image.Ready }
            Item {
                x: 74; y: 7; width: 294; height: 48
                Mot {
                    id: appli
                    x: s.long ? parent.width - width : 0; y: s.long ? 1.5 : 0
                    width: Math.min(implicitWidth, s.long ? 96 : quand.x - 10); height: 15
                    text: s.banniere.appli; font.weight: Font.Medium
                }
                Mot { id: quand; anchors.right: parent.right; height: 15; text: s.banniere.quand; visible: !s.long }
                Mot {
                    id: titre
                    y: s.long ? 0 : texte.visible ? 14 : 18; width: s.long ? appli.x - 10 : parent.width; height: 17
                    text: s.banniere.titre; font.pixelSize: 14; font.weight: Font.DemiBold; color: c.encre
                }
                Mot {
                    id: texte
                    y: titre.y + 17; width: parent.width; visible: text !== ""; lineHeightMode: Text.FixedHeight; lineHeight: s.long ? 15.5 : 17
                    text: s.banniere.texte; font.pixelSize: s.long ? 12 : 13; wrapMode: Text.Wrap; maximumLineCount: 2; color: c.melange(c.encre, .4, c.sec)
                }
            }
        }
    }
}
