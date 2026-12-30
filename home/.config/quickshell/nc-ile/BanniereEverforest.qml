// Notification du thème Forêt : une lettre d’écorce de bouleau. Elle descend roulée de derrière la pilule, se déroule des deux
// côtés, et se roule de nouveau pour partir. Dessin seulement : le contenu, les clics et le survol viennent de Banniere.qml.
import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets
import "DessinEverforest.js" as Dessin

Item {
    id: p
    objectName: "nc-foret-banniere"
    required property var banniere

    // ── Ce que lit Banniere.qml ; l’origine est au bas de la pilule ──
    readonly property int largeurVoulue: 400
    readonly property int hauteurVoulue: hauteurFeuille + 10

    // ── Couleurs : l’écorce est toujours claire, l’encre toujours foncée ──
    readonly property bool nuit: PetalePanneaux.papier.hslLightness < .5
    readonly property color fonce: nuit ? PetalePanneaux.papier : PetalePanneaux.encre
    readonly property color clair: nuit ? PetalePanneaux.encre : PetalePanneaux.papier
    readonly property color rose: PetalePanneaux.couleursFond ? PetalePanneaux.ambre : PetalePanneaux.boisRose
    function mel(a, b, part) { return Qt.tint(b, Qt.alpha(a, part)) }        // part de a dans b
    readonly property color blanc: mel(clair, "white", .9)
    readonly property color marque: mel(mel(rose, fonce, .16), "black", .9)
    readonly property color dessous: mel(mel(rose, PetalePanneaux.ambre, .5), blanc, .76)       // la face brune, vue sur les rouleaux
    readonly property color dessousFonce: mel(dessous, fonce, .52)
    readonly property color vert: mel(PetalePanneaux.accent, fonce, .3)

    // ── Mouvement : descendue à 110 ms, déroulée à 340 ; au départ, roulée puis remontée en 190. Seules des positions bougent :
    // deux cadres de taille fixe se croisent, et leur partie commune s’élargit ──
    function doux(x) { return x * x * (3 - 2 * x) }
    function part(v, debut, fin) { return Math.max(0, Math.min(1, (v - debut) / (fin - debut))) }
    readonly property real depart: Math.min(1, banniere.sortie * 360 / 190)
    readonly property real descente: Math.min(1 - Math.pow(1 - part(banniere.entree, 0, .3), 2), 1 - Math.pow(part(depart, .5, 1), 2))
    readonly property real deroule: Math.min(1 - Math.pow(1 - part(banniere.entree, .14, .8), 3), 1 - doux(part(depart, 0, .72)))
    readonly property real demi: 11 + 180 * deroule
    // Le rendu logiciel de Qt ne coupe pas une forme entièrement hors du cadre : éteinte tant qu’un rouleau la cache
    function vu(x, l) { return x < 181 + demi && x + l > 219 - demi ? 1 : 0 }

    readonly property int hauteurFeuille: boutons.visible ? contenu.height + 11 : 66
    // Là où l’on écrit : pas de lenticelle dessous
    readonly property var zones: {
        const y = contenu.y, z = [[23, y + textes.height / 2 - 24, 56, 48], [73, y, Math.ceil(appli.contentWidth / 10) * 10, 15],
                                  [347 - Math.ceil(quand.contentWidth / 10) * 10, y, 70, 15], [73, y + 15, Math.ceil(titre.contentWidth / 10) * 10, 18]]
        if (corps.text !== "") z.push([73, y + 32, Math.ceil(corps.contentWidth / 10) * 10, corps.lineCount * 14 + 2])
        if (boutons.visible) z.push([73 + boutons.x, y + boutons.y - 2, Math.min(boutons.besoin, boutons.width), boutons.height + 3])
        return z
    }
    readonly property var dessin: Dessin.ecorce(366, hauteurFeuille, zones)

    component Mot: Text {
        textFormat: Text.PlainText
        font.family: PetalePanneaux.titre; font.pixelSize: 12
        color: p.fonce; elide: Text.ElideRight
    }
    component Trace: ShapePath {
        property alias d: chemin.path
        strokeWidth: -1; fillRule: ShapePath.WindingFill
        PathSvg { id: chemin }
    }
    // Un bord enroulé vers toi, face brune dehors ; cote : -1 à gauche, 1 à droite
    component Rouleau: Item {
        id: r
        required property int cote
        x: 189 + cote * (p.demi - 8); y: 4
        Rectangle {                          // l’ombre qu’il fait sur la feuille
            x: r.cote < 0 ? 21 : -13; y: 2; width: 14; height: p.hauteurFeuille - 4; opacity: p.part(p.demi, 16, 34)
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: r.cote < 0 ? 0 : 1; color: Qt.alpha(p.fonce, .34) }
                GradientStop { position: r.cote < 0 ? 1 : 0; color: Qt.alpha(p.fonce, 0) }
            }
        }
        Shape {
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                fillGradient: LinearGradient {
                    x1: 0; y1: 0; x2: 22; y2: 0
                    GradientStop { position: 0; color: p.dessousFonce }
                    GradientStop { position: .3; color: p.dessous }
                    GradientStop { position: .5; color: p.mel(p.dessous, p.blanc, .45) }
                    GradientStop { position: .75; color: p.dessous }
                    GradientStop { position: 1; color: p.mel(p.dessousFonce, p.fonce, .7) }
                }
                PathSvg { path: `M0 -.5C3 4 19 4 22 -.5V${p.hauteurFeuille - .5}C19 ${p.hauteurFeuille + 4} 3 ${p.hauteurFeuille + 4} 0 ${p.hauteurFeuille - .5}Z` }
            }
            Trace { fillColor: p.dessousFonce; d: Dessin.rouleau(r.cote + 9, 22, p.hauteurFeuille) }
            ShapePath { fillColor: p.dessous; strokeColor: p.dessousFonce; strokeWidth: 1; PathSvg { path: "M.5 -.5a10.5 3.6 0 0 1 21 0a10.5 3.6 0 0 1 -21 0Z" } }
            ShapePath { fillColor: p.blanc; strokeColor: p.dessousFonce; strokeWidth: .9; PathSvg { path: "M4 -.5a7 2.3 0 0 1 14 0a7 2.3 0 0 1 -14 0Z" } }
            Trace { fillColor: p.marque; d: r.cote < 0 ? "M6.4 -.5a3.5 1.2 0 0 1 7 0a3.5 1.2 0 0 1 -7 0Z" : "M8.6 -.5a3.5 1.2 0 0 1 7 0a3.5 1.2 0 0 1 -7 0Z" }
        }
    }

    // Rien ne dépasse au-dessus de la pilule : la lettre sort de derrière elle
    Item {
        y: -14; width: 400; height: p.hauteurVoulue + 14
        clip: p.descente < 1
        Item {
            y: 14 - (1 - p.descente) * (p.hauteurFeuille + 24); width: 400; height: p.hauteurVoulue
            OmbreSakura { x: 10; y: 12; width: 380; height: p.hauteurFeuille - 7; flou: 5; force: .5; rayon: 5; voiles: 12
                          opacity: p.part(p.deroule, .9, 1) }
            Item {
                x: 200 - p.demi; y: 0; width: 382; height: p.hauteurVoulue
                clip: true
                opacity: p.demi > 19 ? 1 : 0         // roulée, les deux rouleaux la cachent en entier
                Item {
                    x: 2 * p.demi - 382; width: 382; height: parent.height
                    clip: true
                    Item {
                        x: 191 - p.demi; width: 382; height: parent.height       // la feuille elle-même ne bouge pas
                        layer.enabled: p.deroule < 1; layer.smooth: true         // en image le temps du mouvement
                        Shape {
                            x: 8; y: 4
                            preferredRendererType: Shape.CurveRenderer
                            Trace { fillColor: p.blanc; d: p.dessin.feuille }
                            Trace { fillColor: Qt.alpha(p.mel(p.fonce, p.blanc, .1), .5); d: p.dessin.voiles }
                            Trace { fillColor: Qt.alpha(p.marque, .74); d: p.dessin.petites }
                            Trace { fillColor: Qt.alpha(p.marque, .92); d: p.dessin.grandes }
                            Trace { fillColor: p.dessous; d: p.dessin.dechirures }
                            ShapePath { fillColor: "transparent"; strokeColor: p.marque; strokeWidth: 1.1; PathSvg { path: p.dessin.levres } }
                        }
                        Shape {
                            opacity: p.vu(20, 64)
                            x: 53; y: 4 + contenu.y + textes.height / 2
                            preferredRendererType: Shape.CurveRenderer
                            Trace { fillColor: p.marque; d: Dessin.oeil().cotes }
                            Trace { fillColor: p.marque; d: Dessin.oeil().tache }
                            ShapePath { fillColor: "transparent"; strokeColor: Qt.alpha(p.dessous, .55); strokeWidth: 1; PathSvg { path: Dessin.oeil().anneau } }
                            ClippingRectangle {
                                x: -12; y: -12; width: 24; height: 24; radius: 7; color: "transparent"
                                Image { id: image; anchors.fill: parent; source: p.banniere.icone; sourceSize: Qt.size(48, 48); fillMode: Image.PreserveAspectCrop }
                            }
                            Ico { x: -12; y: -12; width: 24; height: 24; nom: "notifications"; taille: 19; color: p.clair; visible: image.status !== Image.Ready }
                        }
                        Column {
                            id: contenu
                            x: 90; y: (p.hauteurFeuille - height) / 2 - 1; width: 266
                            transform: Translate { y: 4 }
                            Column {
                                id: textes
                                width: parent.width
                                Item {
                                    width: parent.width; height: 15
                                    Mot { id: appli; width: parent.width - quand.width - 10; text: p.banniere.appli; color: p.vert; font.weight: Font.Bold }
                                    Mot { id: quand; anchors.right: parent.right; text: p.banniere.quand; color: p.vert }
                                }
                                Mot { id: titre; width: parent.width; height: 18; verticalAlignment: Text.AlignVCenter
                                      text: p.banniere.titre; font.pixelSize: 14; font.weight: Font.Bold }
                                Item {                       // Qt compte 3 px de plus sous la dernière ligne
                                    width: parent.width; height: corps.lineCount * 14; visible: p.banniere.texte !== ""
                                    Mot { id: corps; width: parent.width; text: p.banniere.texte
                                          lineHeightMode: Text.FixedHeight; lineHeight: 14; wrapMode: Text.Wrap; maximumLineCount: 2 }
                                }
                            }
                            Item { width: 1; height: 6; visible: boutons.visible }
                            Flow {
                                id: boutons
                                // Une rangée trop longue pour la colonne du texte commence au bord de la feuille ; plus longue encore (les six
                                // boutons d’une capture), elle se serre
                                readonly property real besoin: {
                                    let s = -4
                                    for (let i = 0; i < p.banniere.boutons.length; i++) s += Math.ceil(jauge.advanceWidth(p.banniere.boutons[i].text)) + 21
                                    return s
                                }
                                readonly property bool serree: besoin > 323
                                FontMetrics { id: jauge; font.family: PetalePanneaux.titre; font.weight: Font.Medium; font.pixelSize: 12 }
                                visible: p.banniere.boutons.length > 0
                                x: besoin <= 266 ? 0 : serree ? -65 : -57; width: (serree ? 273 : 266) - x; spacing: serree ? 3 : 4
                                Repeater {
                                    model: p.banniere.boutons
                                    Item {
                                        id: bouton
                                        required property var modelData
                                        required property int index
                                        // Un ou deux choix : le premier est mis en avant
                                        readonly property bool plein: index === 0 && p.banniere.boutons.length < 3
                                        width: Math.max(28, Math.min(Math.ceil(libelle.implicitWidth) + (boutons.serree ? 12 : 17), 323)); height: 24
                                        opacity: p.vu(90 + boutons.x + x, width)
                                        Shape {
                                            preferredRendererType: Shape.CurveRenderer
                                            ShapePath {
                                                strokeColor: p.vert; strokeWidth: 1.3
                                                fillColor: bouton.plein ? (zone.pressed ? p.mel(p.vert, p.blanc, .8) : survol.hovered ? p.mel(p.vert, "black", .85) : p.vert)
                                                         : zone.pressed ? p.mel(p.vert, p.blanc, .36) : survol.hovered ? p.mel(p.vert, p.blanc, .18) : p.blanc
                                                PathSvg { path: { const l = bouton.width; return `M.6 12C3.8 3.6 7.5 .7 13.5 .7H${l - 13.5}C${l - 7.5} .7 ${l - 3.8} 3.6 ${l - .6} 12C${l - 3.8} 20.4 ${l - 7.5} 23.3 ${l - 13.5} 23.3H13.5C7.5 23.3 3.8 20.4 .6 12Z` } }
                                            }
                                        }
                                        Mot { id: libelle; anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - 11); text: bouton.modelData.text; font.pixelSize: boutons.serree ? 11 : 12
                                              color: bouton.plein ? p.blanc : p.fonce; font.weight: bouton.plein ? Font.Bold : Font.Medium }
                                        HoverHandler { id: survol }
                                        MouseArea { id: zone; anchors.fill: parent; onClicked: p.banniere.agir(bouton.modelData) }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            Rouleau { cote: -1 }
            Rouleau { cote: 1 }
        }
    }
}
