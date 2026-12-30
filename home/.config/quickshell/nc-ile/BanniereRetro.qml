// Notification du thème Rétro terminal, « Le listing » : le papier à bandes et à trous des grosses imprimantes sort d'une fente sous
// la pilule, une ligne par bande ; les boutons sont les billets de la feuille suivante, pliée vers soi.
// Dessin seulement : contenu, clics et durée viennent de Banniere.qml (banniere).
import QtQuick
import Quickshell
import "ImageSvg.js" as Svg
import "DessinRetro.js" as Retro

Item {
    id: p
    objectName: "nc-retro-banniere"
    required property var banniere

    // ── Ce que lit Ile.qml : la feuille (64) sous sa fente et son ombre, puis la feuille des boutons ──
    readonly property int largeurVoulue: 400
    readonly property int hauteurVoulue: aBoutons ? pli + suite + 8 : 76
    readonly property bool aBoutons: banniere.boutons.length > 0
    readonly property int pli: 70                                  // bas de la première feuille
    readonly property int suite: boutons.height + 10               // hauteur de la seconde

    readonly property var t: Retro.encres(PetalePanneaux)
    readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property bool photo: banniere.icone !== "" && banniere.icone === banniere.vue?.image && image.status !== Image.Error      // une vraie image : montrée en grand
    readonly property bool deux: texte.lineCount > 1               // texte sur deux lignes : l'appli passe à droite du titre

    // ── Mouvement (ms) : la fente s'ouvre de 0 à 90, le papier en sort de 60 à 330, la feuille des boutons se plie de 230 à 410 ; il rentre en 200 ──
    readonly property real temps: banniere.entree * 430
    readonly property real retour: Math.pow(part(banniere.sortie * 360, 0, 170), 2)
    readonly property real ferme: part(banniere.sortie * 360, 130, 200)
    readonly property real sorti: 1 - Math.pow(1 - part(temps, 60, 330), 3)
    readonly property real plie: 1 - Math.pow(1 - part(temps, 230, 410), 2)
    function part(t, debut, fin) { return Math.max(0, Math.min(1, (t - debut) / (fin - debut))) }

    component Mot: Text {
        textFormat: Text.PlainText
        font.family: PetalePanneaux.mono; font.pixelSize: 12; font.weight: Font.Medium
        color: p.t.encre2; elide: Text.ElideRight
    }
    // Une planche gravée une seule fois, à la finesse de l'écran : elle ne fait que bouger
    component Planche: Image { sourceSize: Qt.size(Math.round(width * p.finesse), Math.round(height * p.finesse)) }
    function trous(places) { return places.map(([x, y]) => `<circle cx="${x}" cy="${y}" r="3.300" fill="${t.trou}"/>`).join("") }
    function pointille(d) { return `<path d="${d}" fill="none" stroke="${Svg.mel(t.nuit, .5, t.feuille)}" stroke-dasharray="2.500 2.500"/>` }

    Item {                                   // tout ce qui sort de la fente
        x: 0; y: 6; width: 400; height: p.hauteurVoulue - 6
        clip: true
        visible: p.sorti > 0 && p.retour < 1

        Item {
            id: papier
            y: -6 - (1 - p.sorti + p.retour) * (p.hauteurVoulue + 4)
            width: 400; height: p.hauteurVoulue

            Planche {                        // la première feuille : trois bandes d'une ligne
                width: 400; height: 76
                source: Svg.image(400, 76, Svg.ombre(14, 0, 372, p.pli + 1, 1, 5, 1)
                    + Svg.degrade("f", [[0, "#000000", .5], [.09, "#000000", .2], [.2, "#000000", 0]], 0, 6, 0, p.pli)
                    + `<path d="M14 0H386V${p.pli}H14Z" fill="${p.t.feuille}"/><path d="M34 9H366V28H34ZM34 47H366V66H34Z" fill="${p.t.raie}"/>`
                    + p.trous([18.5, 37.5, 56.5].reduce((l, y) => l.concat([[24, y], [376, y]]), []))
                    + p.pointille(`M34 6V${p.pli}M366 6V${p.pli}` + (p.aBoutons ? "" : `M14 ${p.pli - .5}H386`))
                    + `<path d="M14 6H386V${p.pli}H14Z" fill="url(#f)"/>`)
            }

            // ── Le message ──
            Rectangle {
                visible: !p.photo
                x: 41; y: 16.5; width: 42; height: 42
                color: p.t.encre
                Image { id: icone; anchors.centerIn: parent; width: 26; height: 26; source: p.photo ? "" : p.banniere.icone; sourceSize: Qt.size(64, 64); visible: status === Image.Ready }
                Ico { anchors.centerIn: parent; visible: !icone.visible; nom: "notifications"; taille: 24; color: p.t.phosphore }
            }
            Image {
                id: image
                readonly property real proportion: implicitHeight > 0 ? Math.max(1, Math.min(1.4, implicitWidth / implicitHeight)) : 1
                visible: p.photo
                x: 41; y: 14; width: Math.round(47 * proportion); height: 47
                source: p.banniere.icone !== "" && p.banniere.icone === p.banniere.vue?.image ? p.banniere.icone : ""
                sourceSize.height: 141; fillMode: Image.PreserveAspectCrop; clip: true
            }
            Item {                           // une ligne par bande (19 px)
                id: message
                x: p.photo ? 49 + image.width : 92; y: 9; width: 360 - x
                Mot { id: appli; x: p.deux ? parent.width - width : 0; y: 2; width: Math.min(implicitWidth, p.deux ? 87 : parent.width - quand.width - 8); text: p.banniere.appli; font.capitalization: Font.AllUppercase; font.weight: Font.Bold; color: p.t.tape }
                Mot { id: quand; anchors.right: parent.right; y: 2; text: p.banniere.quand; font.capitalization: Font.AllUppercase; visible: !p.deux }
                Mot { y: p.deux ? 0 : 19; width: p.deux ? appli.x - 8 : parent.width; text: p.banniere.titre; font.capitalization: Font.AllUppercase; font.pixelSize: 14; font.weight: Font.Bold; color: p.t.encre }
                Mot {
                    id: texte
                    y: p.deux ? 21 : 40; width: parent.width
                    text: p.banniere.texte; wrapMode: Text.Wrap; maximumLineCount: 2; lineHeightMode: Text.FixedHeight; lineHeight: 19
                }
            }

            // ── La feuille suivante, pliée vers soi : un billet à détacher par bouton ──
            Item {
                visible: p.aBoutons
                y: p.pli; width: 400; height: p.suite
                transform: Scale { yScale: .3 + .7 * p.plie }
                Planche {
                    y: -8; width: 400; height: p.suite + 16
                    source: {
                        const h = p.suite, trous = []
                        for (let y = 9; y < h - 5; y += (h - 18) / Math.max(1, Math.round((h - 18) / 19))) trous.push([24 - 8 * y / h, y], [376 + 8 * y / h, y])
                        return Svg.image(400, h + 16, Svg.ombre(12, 10, 376, h, 1, 5, 1)
                            + Svg.degrade("g", [[0, "#000000", .3], [.45, "#000000", .1], [1, "#000000", .02]], 0, 0, 0, h)
                            + `<g transform="translate(0 8)"><path d="M14 0H386L394 ${h}H6Z" fill="${Svg.mel(p.t.feuille, .92, "#ffffff")}"/>` + p.trous(trous)
                            + p.pointille(`M34 0L27 ${h}M366 0L373 ${h}M6 ${h - .5}H394`)
                            + `<path d="M14 0H386L394 ${h}H6Z" fill="url(#g)"/>` + p.pointille("M14 .500H386") + "</g>")
                    }
                }
                Flow {
                    id: boutons
                    readonly property bool serres: p.banniere.boutons.length > 5       // une capture en a six : ils tiennent sur une rangée
                    readonly property real reste: {      // sur une seule rangée, les billets se partagent la feuille
                        let l = 332 + spacing
                        for (let i = 0; i < children.length; i++) if (children[i].naturel) l -= children[i].naturel + spacing
                        return Math.max(0, l)
                    }
                    x: 34; y: 5; width: 332; spacing: serres ? 3 : 5
                    Repeater {
                        model: p.banniere.boutons
                        Rectangle {
                            id: bouton
                            required property var modelData
                            required property int index
                            readonly property bool premier: index === 0 && p.banniere.boutons.length < 4       // une capture : « Supprimer » ne passe pas avant les autres
                            readonly property real naturel: nom.implicitWidth + (boutons.serres ? 6 : 12)
                            width: Math.min(332, naturel + boutons.reste / p.banniere.boutons.length); height: 24
                            color: zone.containsMouse ? p.t.phosphore : premier ? p.t.encre : p.t.raie
                            Mot {
                                id: nom
                                anchors.fill: parent; anchors.leftMargin: 3; anchors.rightMargin: 3
                                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                text: bouton.modelData.text; font.capitalization: Font.AllUppercase; font.weight: Font.Bold; font.pixelSize: boutons.serres ? 11 : 12
                                color: bouton.premier && !zone.containsMouse ? p.t.phosphore : p.t.encre
                            }
                            MouseArea { id: zone; anchors.fill: parent; hoverEnabled: true; onClicked: p.banniere.agir(bouton.modelData) }
                        }
                    }
                }
            }
        }
    }

    // ── La fente de l'imprimante, tenue par un col à la pilule ──
    Planche {
        width: 400; height: 12
        opacity: Math.min(1, p.temps / 30) * (1 - p.ferme)
        visible: opacity > 0
        transform: Scale { origin.x: 200; xScale: .24 + .76 * p.part(p.temps, 0, 90) * (1 - p.ferme) }
        source: Svg.image(400, 12, Svg.ombre(4, 3, 392, 6, 3, 2, .8)
            + `<rect x="4.500" y=".500" width="391" height="8" rx="4" fill="${p.t.coque}" stroke="${p.t.filet}"/><path d="M10 6H390" stroke="${p.t.trou}" stroke-width="2"/><path d="M12 2.500H388" stroke="${p.t.phosphore}" stroke-opacity=".28"/>`)
    }
}
