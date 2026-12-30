// Notification du thème Synthwave, « les phares escamotables » : une voiture des années 80 arrive par la route, la pilule est son
// pare-brise. L'icône est dans le phare de gauche, le message dans la calandre, l'appli sur la plaque, les boutons sont ses clignotants.
// Dessin seulement : contenu, clics, survol et durée viennent de Banniere.qml (banniere).
import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets

Item {
    id: v
    required property var banniere

    // ── Ce que lit Ile.qml ──
    readonly property int largeurVoulue: 400
    readonly property int hauteurVoulue: bas + (boutons.visible ? 5 : 4)

    PaletteSynthwave { id: c }
    readonly property int bas: boutons.visible ? 78 + boutons.height : 72       // le dessous de la carrosserie
    readonly property color calandre: c.melange(c.papier, c.jour ? .96 : .84, c.ombre)
    readonly property color nuit: c.melange(c.papier, .3, "black")

    // ── Mouvement : 340 ms à l'arrivée, 200 au départ ──
    function part(x, debut, fin) { return Math.max(0, Math.min(1, (x - debut) / (fin - debut))) }
    function doux(x) { return 1 - Math.pow(1 - x, 3) }
    readonly property real arrivee: part(banniere.entree, 0, .79)
    readonly property real depart: part(banniere.sortie, 0, .55)
    readonly property real roule: doux(part(arrivee, 0, .8)) - Math.pow(part(depart, .15, 1), 2)
    readonly property real leve: doux(part(arrivee, .42, .9)) - part(depart, 0, .45)       // les phares sortent du capot…
    readonly property real allume: part(arrivee, .74, 1) - part(depart, 0, .25)            // … puis s'allument

    component Mot: Text {
        textFormat: Text.PlainText
        font.family: PetalePanneaux.corps; font.pixelSize: 12
        color: c.lire(PetalePanneaux.secondaire, v.calandre); elide: Text.ElideRight
    }
    component Trace: Shape { preferredRendererType: Shape.CurveRenderer }
    component Phare: Item {
        id: phare
        property bool ouvert: false          // celui qui porte l'icône
        y: -24; width: 64; height: 39
        transform: Scale { origin.y: 39; yScale: .02 + .98 * v.leve }
        Trace {                              // son halo
            opacity: v.allume
            ShapePath {
                strokeWidth: -1
                fillGradient: RadialGradient {
                    centerX: 32; centerY: 21; centerRadius: 44; focalX: 32; focalY: 21
                    GradientStop { position: .4; color: Qt.alpha(c.phare, .5) }
                    GradientStop { position: .7; color: Qt.alpha(c.phare, .14) }
                    GradientStop { position: 1; color: Qt.alpha(c.phare, 0) }
                }
                PathSvg { path: "M-12 21A44 44 0 0 1 76 21A44 44 0 0 1 -12 21Z" }
            }
        }
        Trace {
            ShapePath { strokeWidth: -1; fillColor: c.melange(c.accent, .66, c.papier); PathSvg { path: "M1.5 8L6 1Q6.6 0 8 0H56Q57.4 0 58 1L62.5 8Z" } }
            ShapePath { strokeWidth: 1.2; strokeColor: c.melange("white", .7, c.accent); PathSvg { path: "M7 .7H57" } }
        }
        Rectangle { y: 7; width: 64; height: 32; radius: 3; color: v.nuit }
        Item {
            opacity: v.allume
            Trace {
                ShapePath {
                    strokeColor: c.melange("white", .6, c.phare); strokeWidth: 1
                    fillGradient: RadialGradient {
                        centerX: 32; centerY: 23; centerRadius: 30; focalX: 32; focalY: 23
                        GradientStop { position: 0; color: "white" }
                        GradientStop { position: .5; color: c.melange(c.phare, .45, "white") }
                        GradientStop { position: 1; color: c.phare }
                    }
                    PathSvg { path: "M7.5 11.5H56.5Q59.5 11.5 59.5 14.5V31.5Q59.5 34.5 56.5 34.5H7.5Q4.5 34.5 4.5 31.5V14.5Q4.5 11.5 7.5 11.5Z" }
                }
                ShapePath {
                    strokeWidth: 1; strokeColor: Qt.alpha(v.nuit, .16)
                    PathSvg { path: [9, 14.5, 20, 25.5, 32, 38.5, 44, 49.5, 55].map(x => `M${x} 12V34`).join("") }
                }
            }
            ClippingRectangle {
                visible: phare.ouvert && image.status === Image.Ready
                x: 22; y: 13; width: 20; height: 20; radius: 4; color: "transparent"
                Image { id: image; anchors.fill: parent; source: phare.ouvert ? v.banniere.icone : ""; sourceSize: Qt.size(60, 60); fillMode: Image.PreserveAspectCrop }
            }
            Ico { x: 22; y: 13; width: 20; height: 20; nom: "notifications"; taille: 20; color: "#1b1420"; visible: phare.ouvert && image.status !== Image.Ready }
        }
    }

    Item {
        width: 400; height: v.bas + 4
        opacity: Math.min(1, v.arrivee * 10, (1 - v.depart) * 4)

        // ── La route d'où elle arrive : un néon de chaque côté, de la pilule jusque sous les roues ──
        Item {
            x: 200
            transform: Scale { xScale: .2 + .8 * v.roule; yScale: v.roule }
            Repeater {
                model: [[-1, c.gauche], [1, c.accent]]
                Trace {
                    id: neon
                    required property var modelData
                    transform: Scale { xScale: neon.modelData[0] }
                    ShapePath {
                        strokeWidth: -1
                        fillGradient: LinearGradient {
                            y1: 0; y2: v.bas
                            GradientStop { position: 0; color: neon.modelData[1] }
                            GradientStop { position: .72; color: neon.modelData[1] }
                            GradientStop { position: 1; color: Qt.alpha(neon.modelData[1], 0) }
                        }
                        PathSvg { path: `M80 -4L195 ${v.bas}h5L82 -4Z` }
                    }
                }
            }
        }

        Item {
            width: 400; height: parent.height
            transform: Scale { origin.x: 200; origin.y: -15; xScale: .16 + .84 * v.roule; yScale: xScale }

            Trace {                          // sa lueur au sol, puis les roues
                ShapePath {
                    strokeWidth: -1
                    fillGradient: LinearGradient {
                        x1: 40; x2: 360
                        GradientStop { position: 0; color: Qt.alpha(c.accent, 0) }
                        GradientStop { position: .25; color: Qt.alpha(c.accent, .5) }
                        GradientStop { position: .75; color: Qt.alpha(c.accent, .5) }
                        GradientStop { position: 1; color: Qt.alpha(c.accent, 0) }
                    }
                    PathSvg { path: `M40 ${v.bas - 2}H360V${v.bas + 2.5}H40Z` }
                }
            }
            Rectangle { x: 32; y: v.bas - 6; width: 38; height: 10; radius: 3; color: v.nuit }
            Rectangle { x: 330; y: v.bas - 6; width: 38; height: 10; radius: 3; color: v.nuit }

            // ── Le toit et ses montants autour du pare-brise, les rétroviseurs, le capot ──
            Trace {
                ShapePath { strokeWidth: -1; fillColor: c.melange(c.accent, .5, c.papier); PathSvg { path: "M84 10L117 -28Q121 -33 128 -33H272Q279 -33 283 -28L316 10Z" } }
                ShapePath { strokeWidth: 1.2; strokeColor: c.melange("white", .6, c.accent); PathSvg { path: "M122 -31Q124.600 -32.400 128 -32.400H272Q275.400 -32.400 278 -31" } }
                ShapePath { strokeWidth: -1; fillColor: v.nuit; PathSvg { path: "M96 6L122 -25H278L304 6Z" } }
                ShapePath {
                    strokeWidth: -1
                    fillGradient: LinearGradient {
                        y1: 3; y2: 15
                        GradientStop { position: 0; color: c.melange(c.accent, .58, c.papier) }
                        GradientStop { position: 1; color: c.melange(c.accent, .9, "white") }
                    }
                    PathSvg { path: "M86 3H314Q350 6 374 16H26Q50 6 86 3Z" }
                }
                ShapePath { strokeWidth: 1; strokeColor: Qt.alpha(v.nuit, .4); PathSvg { path: "M102 3.500Q94 8 90 15M298 3.500Q306 8 310 15" } }
            }
            Phare { x: 20; ouvert: true }
            Phare { x: 316 }

            // ── La carrosserie, la calandre où s'écrit le message ──
            Trace {
                ShapePath {
                    strokeWidth: -1
                    fillGradient: LinearGradient {
                        y1: 14; y2: v.bas
                        GradientStop { position: 0; color: c.melange(c.accent, .78, c.papier) }
                        GradientStop { position: .5; color: c.melange(c.accent, .56, c.papier) }
                        GradientStop { position: 1; color: c.melange(c.accent, c.jour ? .7 : .34, "black") }
                    }
                    PathSvg { path: `M34 14H366Q374.500 14 376 22L382 ${v.bas - 16}Q383.500 ${v.bas} 371 ${v.bas}H29Q16.500 ${v.bas} 18 ${v.bas - 16}L24 22Q25.500 14 34 14Z` }
                }
                ShapePath { strokeWidth: 1.2; strokeColor: c.melange("white", .7, c.accent); PathSvg { path: "M29 15.500Q31 14.700 34 14.700H366Q369 14.700 371 15.500" } }
                ShapePath {
                    strokeWidth: 1; strokeColor: c.melange(c.accent, .3, "black"); fillColor: v.calandre
                    PathSvg { path: "M34 19H366Q370 19 370.500 23L373.600 63Q374 68 369 68H31Q26 68 26.400 63L29.500 23Q30 19 34 19Z" }
                }
            }

            Item {
                id: message
                x: 40; width: 320; height: texte.visible ? 17 + texte.height : 17
                y: 43.5 - height / 2
                Mot { id: titre; width: plaque.x - 10; height: 17; text: v.banniere.titre; font.family: PetalePanneaux.titre; font.pixelSize: 14; font.weight: Font.Bold; color: c.encre }
                Trace {
                    id: plaque
                    x: 320 - width; y: -1; width: nomAppli.width + 22; height: 18
                    ShapePath { strokeColor: c.filet; fillColor: c.papier; PathSvg { path: c.trapeze(plaque.width, 18, 7, 4) } }
                    Mot { id: nomAppli; anchors.centerIn: parent; width: Math.min(implicitWidth, 104); text: v.banniere.appli; font.weight: Font.DemiBold; color: c.encre }
                }
                Mot { id: texte; y: 17; width: texte.long ? 320 : 320 - (quand.visible ? quand.width + 10 : 0); visible: text !== ""; text: v.banniere.texte
                      readonly property bool long: mesure.advanceWidth > 320 - quand.implicitWidth - 12
                      wrapMode: Text.Wrap; maximumLineCount: 2; lineHeightMode: Text.FixedHeight; lineHeight: 15 }
                TextMetrics { id: mesure; font: texte.font; text: v.banniere.texte }
                Mot { id: quand; anchors.right: parent.right; y: 19; text: v.banniere.quand; visible: texte.visible && !texte.long }
            }

            Flow {                           // les clignotants
                id: boutons
                readonly property bool serres: v.banniere.boutons.length > 3
                readonly property bool six: v.banniere.boutons.length > 5       // une capture : tous sur une rangée
                visible: v.banniere.boutons.length > 0
                x: 30; y: 72; width: 340; spacing: six ? 4 : serres ? 5 : 6
                Repeater {
                    model: v.banniere.boutons
                    Rectangle {
                        id: bouton
                        required property var modelData
                        width: Math.min(340, Math.max(v.banniere.boutons.length < 3 ? 167 : 0, Math.round(nom.implicitWidth) + (boutons.six ? 12 : boutons.serres ? 16 : 34))); height: 27; radius: 4
                        color: zone.containsMouse ? c.melange("white", .3, c.phare) : c.phare
                        Rectangle { width: parent.width; height: 12; radius: 4; bottomLeftRadius: 0; bottomRightRadius: 0; color: "white"; opacity: c.surPhare.r > .5 ? .06 : .2 }
                        Mot { id: nom; anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - 10); text: bouton.modelData.text; font.pixelSize: boutons.six ? 12 : 13; font.weight: Font.DemiBold; color: c.surPhare }
                        MouseArea { id: zone; anchors.fill: parent; hoverEnabled: true; onClicked: v.banniere.agir(bouton.modelData) }
                    }
                }
            }
        }
    }
}
