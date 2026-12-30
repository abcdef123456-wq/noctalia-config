// Notification du thème Océan, « La bouteille à la mer » : elle sort de derrière la pilule, plonge, revient à plat sur la houle ;
// le message est roulé dedans, les boutons flottent dessous. Dessin seulement : contenu, clics et durée viennent de Banniere.qml (banniere).
import QtQuick
import Quickshell
import "ImageSvg.js" as Svg
import "DessinOcean.js" as Mer

Item {
    id: p
    objectName: "nc-ocean-banniere"
    required property var banniere

    // ── Ce que lit Ile.qml : la bouteille (388 × 66) et son ombre, puis les boutons ──
    readonly property int largeurVoulue: 400
    readonly property int hauteurVoulue: banniere.boutons.length > 0 ? 74 + boutons.height + 8 : 76

    readonly property bool sombre: Svg.clarte(PetalePanneaux.papier) < Svg.clarte(PetalePanneaux.encre)
    readonly property string clair: String(sombre ? PetalePanneaux.encre : PetalePanneaux.papier)         // le papier du message : toujours clair
    readonly property string fonce: String(sombre ? PetalePanneaux.papier : PetalePanneaux.encre)
    readonly property string gris: Svg.mel(fonce, .74, clair)
    readonly property string reflet: Svg.mel(PetalePanneaux.accent, .6, PetalePanneaux.encre)
    readonly property string laiton: Svg.mel(PetalePanneaux.ambre, .76, PetalePanneaux.danger)
    readonly property string titreur: Qt.fontFamilies().includes("NC Jost") ? "NC Jost" : PetalePanneaux.titre
    readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property bool photo: banniere.icone !== "" && banniere.icone === banniere.vue?.image && image.status !== Image.Error      // une vraie image : montrée en grand
    readonly property bool deux: texte.lineCount > 1      // texte sur deux lignes : l'appli passe à droite du titre

    // ── Mouvement (ms) : elle jaillit et plonge de 0 à 236, puis se balance deux fois et s'arrête ; elle rentre en 200 ──
    readonly property real temps: banniere.entree * 430
    readonly property real retour: Math.pow(part(banniere.sortie * 360, 0, 200), 2)
    readonly property real monte: 1 - Math.pow(1 - part(temps, 0, 236), 2)
    function part(t, debut, fin) { return Math.max(0, Math.min(1, (t - debut) / (fin - debut))) }
    // D'un temps fort à l'autre, départ et arrivée en douceur : [ms, valeur]
    function suit(t, etapes) {
        for (let i = 1; i < etapes.length; i++) if (t < etapes[i][0]) {
            const x = part(t, etapes[i - 1][0], etapes[i][0]), a = etapes[i - 1][1]
            return a + (etapes[i][1] - a) * (i === 1 ? 1 - (1 - x) * (1 - x) : x * x * (3 - 2 * x))
        }
        return etapes[etapes.length - 1][1]
    }

    component Mot: Text {
        textFormat: Text.PlainText
        font.family: PetalePanneaux.corps; font.pixelSize: 12
        color: p.gris; elide: Text.ElideRight
    }
    // Une planche gravée une seule fois, à la finesse de l'écran : elle ne fait que bouger
    component Planche: Image { sourceSize: Qt.size(Math.round(width * p.finesse), Math.round(height * p.finesse)) }
    component Houle: Planche {               // une ligne d'eau, fondue aux deux bouts
        width: 400; height: 12
        source: Svg.image(400, 12, Svg.degrade("h", [[0, PetalePanneaux.sarcelle, 0], [.13, PetalePanneaux.sarcelle], [.87, PetalePanneaux.sarcelle], [1, PetalePanneaux.sarcelle, 0]], 0, 0, 400, 0)
            + `<path d="${Mer.vague(-28, 428, 6, 2, 28)}" fill="none" stroke="url(#h)" stroke-width="1.8" stroke-linecap="round"/>`)
    }

    Houle {                                  // derrière les boutons
        visible: p.banniere.boutons.length > 0
        y: boutons.y + boutons.height - 11; opacity: .75 * p.part(p.temps, 120, 300) * (1 - p.retour)
        transform: Translate { x: 28 * (1 - p.monte) }
    }

    Item {                                   // la bouteille, d'un seul bloc : une rotation, une échelle, une hauteur
        id: bouteille
        width: 400; height: 66
        y: p.suit(p.temps, [[0, -38], [236, 4], [344, -1.5], [430, 0]]) - 34 * p.retour + 3
        rotation: p.suit(p.temps, [[0, -14], [236, 2.4], [344, -.9], [430, 0]]) - 10 * p.retour
        scale: (.16 + .84 * p.monte) * (1 - .8 * p.retour)
        opacity: Math.min(1, p.temps / 40) * Math.min(1, (1 - p.retour) * 3)
        visible: opacity > 0

        Planche {
            x: 0; y: -4; width: 400; height: 80
            source: Svg.image(400, 80, Svg.ombre(10, 12, 328, 58, 14, 6, 1) + Svg.ombre(338, 28, 50, 24, 8, 5, .7)
                + Svg.degrade("v", [[0, Svg.mel(PetalePanneaux.accent, .24, PetalePanneaux.papier)], [1, Svg.mel(PetalePanneaux.accent, .08, PetalePanneaux.papier)]], 0, 5, 0, 69)
                + Svg.degrade("l", [[0, Svg.mel(p.laiton, .94, "#ffffff")], [1, Svg.mel(p.laiton, .56, "#000000")]], 0, 26, 0, 48)
                + Svg.degrade("r", [[0, Svg.mel(p.clair, .72, p.fonce)], [.5, p.clair], [1, Svg.mel(p.clair, .8, p.fonce)]], 0, 0, 8, 0)
                + `<g transform="translate(0 4)"><rect x="370" y="22" width="22" height="22" rx="3" fill="url(#l)"/>`
                + `<path d="M19 1H318C340 1 342 19 358 19H370V47H358C342 47 340 65 318 65H19C10 65 5 60 5 52C5 45 8 41 8 33S5 21 5 14C5 6 10 1 19 1Z" fill="url(#v)" fill-opacity=".86" stroke="${p.reflet}" stroke-width="1.6"/>`
                + `<rect x="363" y="15.500" width="10" height="35" rx="4" fill="${Svg.mel(PetalePanneaux.accent, .24, PetalePanneaux.papier)}" stroke="${p.reflet}" stroke-width="1.6"/>`
                + `<path d="M323 8.500C335 13 337 25 350 25H357" fill="none" stroke="${p.reflet}" stroke-opacity=".85" stroke-width="2" stroke-linecap="round"/>`
                + `<path d="M6 60H336C330 63.500 325 65 318 65H19C12 65 7 63 6 60Z" fill="${PetalePanneaux.sarcelle}" opacity=".3"/>`
                + `<rect x="20" y="5.500" width="294" height="52" fill="${p.clair}"/>`
                + [16, 310].map(x => `<rect transform="translate(${x} 0)" y="3.500" width="8" height="56" rx="4" fill="url(#r)"/>`).join("") + "</g>")
        }

        // ── Le message ──
        Rectangle {
            id: medaillon
            visible: !p.photo
            x: 31; y: 13; width: 38; height: 38; radius: 19
            color: p.sombre ? Svg.mel(PetalePanneaux.accent, .42, p.fonce) : Svg.mel(PetalePanneaux.accent, .34, p.clair)
            Image { id: icone; anchors.centerIn: parent; width: 24; height: 24; source: p.photo ? "" : p.banniere.icone; sourceSize: Qt.size(64, 64); visible: status === Image.Ready }
            Ico { anchors.centerIn: parent; visible: !icone.visible; nom: "notifications"; taille: 21; color: p.sombre ? p.clair : p.fonce }
        }
        Image {
            id: image
            readonly property real proportion: implicitHeight > 0 ? Math.max(1, Math.min(1.4, implicitWidth / implicitHeight)) : 1
            visible: p.photo
            x: 28; y: 9.5; width: Math.round(44 * proportion); height: 44
            source: p.banniere.icone !== "" && p.banniere.icone === p.banniere.vue?.image ? p.banniere.icone : ""
            sourceSize.height: 132; fillMode: Image.PreserveAspectCrop; clip: true
        }
        Item {
            id: message
            x: p.photo ? 36 + image.width : 79; width: 304 - x
            y: 5 + (p.deux ? 3 : p.banniere.texte === "" ? 9 : 2)
            Mot { id: appli; x: p.deux ? parent.width - width : 0; y: p.deux ? 2 : 0; width: Math.min(implicitWidth, p.deux ? 84 : parent.width - quand.width - 8); text: p.banniere.appli; font.weight: Font.DemiBold }
            Mot { id: quand; anchors.right: parent.right; text: p.banniere.quand; font.weight: Font.Medium; visible: !p.deux }
            Mot { id: titre; y: p.deux ? -2 : 13; width: p.deux ? appli.x - 6 : parent.width; text: p.banniere.titre; font.family: p.titreur; font.weight: Font.DemiBold; font.pixelSize: 15; color: p.fonce }
            Mot {
                id: texte
                y: p.deux ? 18 : 33; width: parent.width
                text: p.banniere.texte; wrapMode: Text.Wrap; maximumLineCount: 2; lineHeightMode: Text.FixedHeight; lineHeight: 15
            }
        }
    }
    Houle {                                  // la surface, devant la bouteille
        y: 58; opacity: p.part(p.temps, 60, 240) * (1 - p.retour)
        transform: Translate { x: -28 * (1 - p.monte) }
    }

    // ── Les boutons de la notification : des bouées, qui remontent l'une après l'autre ──
    Flow {
        id: boutons
        readonly property bool serres: p.banniere.boutons.length > 5       // une capture en a six : ils tiennent sur une rangée
        x: Math.round((400 - implicitWidth) / 2); y: 74; width: 388; spacing: serres ? 4 : 5      // implicitWidth : la rangée la plus longue
        Repeater {
            model: p.banniere.boutons
            Rectangle {
                id: bouton
                required property var modelData
                required property int index
                readonly property bool premier: index === 0 && p.banniere.boutons.length < 4       // une capture : « Supprimer » ne passe pas avant les autres
                readonly property real leve: p.part(p.temps, 150 + 25 * Math.min(index, 4), 330 + 25 * Math.min(index, 4))
                width: Math.min(388, nom.implicitWidth + (boutons.serres ? 14 : 20)); height: 26; radius: 13
                color: premier || zone.containsMouse ? PetalePanneaux.accent : PetalePanneaux.papier
                border.width: premier ? 0 : 1; border.color: PetalePanneaux.filet
                opacity: leve * (1 - p.retour)
                transform: Translate { y: 14 * (1 - bouton.leve) * (1 - bouton.leve) }
                Mot {
                    id: nom
                    anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    text: bouton.modelData.text; font.weight: Font.DemiBold; font.pixelSize: boutons.serres ? 12 : 13
                    color: bouton.premier || zone.containsMouse ? PetalePanneaux.surAccent : PetalePanneaux.encre
                }
                MouseArea { id: zone; anchors.fill: parent; hoverEnabled: true; onClicked: p.banniere.agir(bouton.modelData) }
            }
        }
    }
}
