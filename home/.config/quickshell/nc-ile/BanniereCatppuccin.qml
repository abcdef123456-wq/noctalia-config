// Notification du thème Catppuccin, « le sablé à la confiture » : un biscuit à bord festonné sort de la mousse, un peu de travers,
// et se remet droit ; l'icône est dans un creux de confiture. Dessin seulement : contenu, clics, survol et durée viennent de
// Banniere.qml (banniere).
import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets

Item {
    id: s
    required property var banniere

    // ── Ce que lit Ile.qml ──
    readonly property int largeurVoulue: 384
    readonly property int hauteurVoulue: biscuit.y + biscuit.height + 4

    PaletteCatppuccin { id: c }
    readonly property color encre: c.melange(c.noir, .94, c.confiture)
    readonly property color sec: c.melange(encre, .80, c.pate)
    readonly property bool long: texte.lineCount > 1        // deux lignes de texte : l'appli prend la place de l'heure, la taille ne change pas

    // ── Mouvement : 330 ms pour sortir, 200 pour rentrer ──
    function part(v, debut, fin) { return Math.max(0, Math.min(1, (v - debut) / (fin - debut))) }
    readonly property real arrivee: part(banniere.entree, 0, .77)
    readonly property real depart: Math.pow(part(banniere.sortie, 0, .55), 2)
    readonly property real sorti: 1 - Math.pow(1 - arrivee, 3)

    // Points à la même distance les uns des autres sur le tour d'un rectangle arrondi, à partir du milieu du haut
    function tour(x, y, l, h, r, n) {
        const q = Math.PI * r / 2, a = l - 2 * r, b = h - 2 * r, points = []
        const cotes = [[a, u => [x + r + u, y]], [q, u => [x + l - r + r * Math.sin(u / r), y + r - r * Math.cos(u / r)]],
            [b, u => [x + l, y + r + u]], [q, u => [x + l - r + r * Math.cos(u / r), y + h - r + r * Math.sin(u / r)]],
            [a, u => [x + l - r - u, y + h]], [q, u => [x + r - r * Math.sin(u / r), y + h - r + r * Math.cos(u / r)]],
            [b, u => [x, y + h - r - u]], [q, u => [x + r - r * Math.cos(u / r), y + r - r * Math.sin(u / r)]]]
        const total = 2 * (a + b) + 4 * q
        for (let i = 0; i < n; i++) {
            let d = (a / 2 + i * total / n) % total
            for (const [long, place] of cotes) {
                if (d <= long) { points.push(place(d)); break }
                d -= long
            }
        }
        return points
    }
    function nombre(l, h, r, pas) { return Math.round((2 * (l + h - 4 * r) + 2 * Math.PI * r) / pas) }
    // Le bord du biscuit, rentré de « creux » : autant de festons, l'un dans l'autre
    function festons(creux) {
        const l = 378 - 2 * creux, h = biscuit.height - 6 - 2 * creux, r = 17 - creux
        const n = nombre(378, biscuit.height - 6, 17, 14.6), rayon = (2 * (l + h - 4 * r) + 2 * Math.PI * r) / n * .56
        const points = tour(3 + creux, 3 + creux, l, h, r, n)
        return `M${points[0]}` + points.concat([points[0]]).slice(1).map(q => `A${rayon} ${rayon} 0 0 1 ${q}`).join("") + "Z"
    }
    function trous() {
        const l = 366, h = biscuit.height - 18
        return tour(9, 9, l, h, 11, nombre(l, h, 11, 13)).map(q => `M${q[0] - 1.1} ${q[1]}a1.1 1.1 0 1 1 2.2 0a1.1 1.1 0 1 1 -2.2 0Z`).join("")
    }

    component Mot: Text {
        textFormat: Text.PlainText
        font.family: c.police; font.pixelSize: 12; font.weight: Font.DemiBold
        color: s.sec; elide: Text.ElideRight
    }
    component Trace: Shape { preferredRendererType: Shape.CurveRenderer }
    component Couche: ShapePath {
        id: couche
        property real creux: 0
        strokeWidth: -1
        PathSvg { path: s.festons(couche.creux) }
    }

    Item {
        id: biscuit
        y: 5 - 24 * (1 - s.sorti) - 20 * s.depart
        width: 384; height: textes.y + textes.height + (boutons.visible ? 5 + boutons.height + 12 : 9)
        opacity: Math.min(1, s.arrivee * 10, (1 - s.depart) / .3)
        transformOrigin: Item.Top
        scale: .24 + .76 * (1 + 2.3 * Math.pow(s.arrivee - 1, 3) + 1.3 * Math.pow(s.arrivee - 1, 2)) - .7 * s.depart
        rotation: -5 * (1 - s.sorti) + 4 * s.depart

        Item {                               // une seule image, ombre comprise, le temps du mouvement
            x: -16; y: -10; width: 416; height: biscuit.height + 30
            layer.enabled: s.arrivee < 1 || s.depart > 0; layer.smooth: true

            Item {
                x: 16; y: 10; width: 384; height: biscuit.height
                OmbreSakura { x: 8; y: 10; width: 368; height: parent.height - 8; flou: 7; force: .34; rayon: 16 }
                Trace {                      // l'épaisseur
                    y: 4
                    Couche { fillColor: c.melange(c.cuit, .80, c.noir) }
                }
                Trace {
                    y: 2.2
                    Couche { fillColor: c.cuit }
                }
                Trace {                      // le dessus, plus doré sur les bords
                    Couche { fillColor: c.melange("white", .38, c.pate) }
                    Couche { creux: .9; fillColor: c.melange(c.cuit, .50, c.pate) }
                    Couche { creux: 2; fillColor: c.melange(c.cuit, .38, c.pate) }
                    Couche { creux: 3.2; fillColor: c.melange(c.cuit, .27, c.pate) }
                    Couche { creux: 4.4; fillColor: c.melange(c.cuit, .17, c.pate) }
                    Couche { creux: 5.6; fillColor: c.melange(c.cuit, .08, c.pate) }
                    Couche {
                        creux: 6.8
                        fillGradient: LinearGradient {
                            y1: 0; y2: biscuit.height
                            GradientStop { position: 0; color: c.pate }
                            GradientStop { position: 1; color: c.pateBas }
                        }
                    }
                    ShapePath { strokeWidth: -1; fillColor: c.melange(c.cuit, .8, c.pate); PathSvg { path: s.trous() } }
                }

                // ── Le creux de confiture, avec l'image ou l'icône de l'appli ──
                Rectangle {
                    x: 15; y: 10; width: 46; height: 46; radius: 23; color: c.melange(c.cuit, .55, c.pate)
                    Rectangle { x: 2; y: 2; width: 42; height: 42; radius: 21; color: c.confitureFond }
                    Rectangle {
                        x: 3; y: 4; width: 40; height: 40; radius: 20
                        gradient: Gradient {
                            GradientStop { position: 0; color: c.melange(c.confitureClair, .45, c.confiture) }
                            GradientStop { position: .6; color: c.confiture }
                            GradientStop { position: 1; color: c.melange(c.confiture, .6, c.confitureFond) }
                        }
                    }
                    Trace {
                        ShapePath {
                            fillColor: "transparent"; strokeColor: "#bfffffff"; strokeWidth: 2.4; capStyle: ShapePath.RoundCap
                            PathSvg { path: "M8 16.5A16.6 16.6 0 0 1 17.6 7.6" }
                        }
                    }
                    ClippingRectangle {
                        anchors.centerIn: parent; width: 27; height: 27; radius: 7; color: "transparent"
                        Image { id: image; anchors.fill: parent; source: s.banniere.icone; sourceSize: Qt.size(54, 54); fillMode: Image.PreserveAspectCrop }
                    }
                    Ico { anchors.centerIn: parent; nom: "notifications"; taille: 23; color: "white"; visible: image.status !== Image.Ready }
                }

                // ── Qui, quoi ──
                Item {
                    id: textes
                    x: 72; y: 9; width: 290
                    height: 48
                    Mot {
                        id: appli
                        x: s.long ? parent.width - width : 0; y: s.long ? 1.5 : 0
                        width: Math.min(implicitWidth, s.long ? 96 : quand.x - 10); height: 15
                        text: s.banniere.appli
                        font.weight: Font.ExtraBold; color: c.melange(c.confitureFond, .7, s.encre)
                    }
                    Mot { id: quand; anchors.right: parent.right; y: appli.y; height: 15; text: s.banniere.quand; visible: !s.long }
                    Mot {
                        id: titre
                        y: s.long ? 0 : texte.visible ? 14 : 18; width: s.long ? appli.x - 10 : parent.width; height: 17
                        text: s.banniere.titre; font.pixelSize: 14; font.weight: Font.ExtraBold; color: s.encre
                    }
                    Mot {
                        id: texte
                        y: titre.y + 17; width: parent.width; visible: text !== ""; lineHeightMode: Text.FixedHeight; lineHeight: s.long ? 15.5 : 17
                        text: s.banniere.texte; font.pixelSize: s.long ? 12 : 13; wrapMode: Text.Wrap; maximumLineCount: 2
                    }
                }

                // ── Les boutons : le premier est un creux de confiture ; au-delà de trois, aucun ne passe avant les autres ──
                Flow {
                    id: boutons
                    readonly property bool serres: s.banniere.boutons.length > 3
                    readonly property bool six: s.banniere.boutons.length > 5       // une capture : tous sur une rangée
                    visible: s.banniere.boutons.length > 0
                    x: six ? 14 : serres ? 15 : 72; y: textes.y + textes.height + 5; width: 372 - x; spacing: six ? 4 : 6
                    Repeater {
                        model: s.banniere.boutons
                        Item {
                            id: bouton
                            required property var modelData
                            required property int index
                            readonly property bool premier: index === 0 && !boutons.serres
                            width: Math.min(boutons.width, nom.implicitWidth + (boutons.six ? 15 : boutons.serres ? 20 : 30)); height: 26
                            Rectangle { visible: bouton.premier; x: -2; y: -2; width: parent.width + 4; height: 30; radius: 15; color: c.melange(c.cuit, .55, c.pate) }
                            Rectangle { anchors.fill: parent; radius: 13; color: bouton.premier ? c.confitureFond : c.melange(c.pateBas, .6, c.cuit) }
                            Rectangle {
                                x: 1.2; y: bouton.premier ? 1.8 : 1.2; width: parent.width - 2.4; height: parent.height - 1.2 - y; radius: height / 2
                                gradient: Gradient {
                                    GradientStop { position: 0; color: !bouton.premier ? c.melange(c.pate, zone.containsMouse ? .9 : .5, "white") : c.melange(c.confitureClair, zone.containsMouse ? .8 : .45, c.confiture) }
                                    GradientStop { position: .6; color: !bouton.premier ? c.melange(c.pate, zone.containsMouse ? .9 : .5, "white") : c.confiture }
                                    GradientStop { position: 1; color: !bouton.premier ? c.melange(c.pate, zone.containsMouse ? 1 : .65, "white") : c.melange(c.confiture, .6, c.confitureFond) }
                                }
                            }
                            Trace {
                                visible: bouton.premier
                                ShapePath {
                                    fillColor: "transparent"; strokeColor: "#b3ffffff"; strokeWidth: 2; capStyle: ShapePath.RoundCap
                                    PathSvg { path: "M5.5 10A9 9 0 0 1 12.5 4.2" }
                                }
                            }
                            Mot { id: nom; anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - 14); text: bouton.modelData.text
                                  font.pixelSize: boutons.six ? 12 : 13; font.weight: Font.ExtraBold; color: bouton.premier ? "white" : s.encre }
                            MouseArea { id: zone; anchors.fill: parent; hoverEnabled: true; onClicked: s.banniere.agir(bouton.modelData) }
                        }
                    }
                }
            }
        }
    }
}
