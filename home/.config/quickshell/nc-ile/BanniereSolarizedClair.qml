// Notification du thème Solarized clair, « La pilule en grand » : la même page, le même viseur aux quatre coins, posée juste
// sous la pilule et agrandie autour du message.
// Dessin seulement : contenu, clics et durée viennent de Banniere.qml (banniere).
import QtQuick
import Quickshell

Item {
    id: p
    objectName: "nc-solarized-clair-banniere"
    required property var banniere

    // ── Ce que lit Ile.qml ──
    readonly property int largeurVoulue: 400
    readonly property int hauteurVoulue: ecart + carte + 2

    readonly property int ecart: 4               // entre la pilule et la page
    readonly property int carte: boutons.visible ? 78 + boutons.height : 70
    readonly property color encre: PetalePanneaux.encre
    readonly property color fort: encre.hslLightness < .5 ? Qt.hsla(Math.max(0, encre.hslHue), Math.min(1, 3.2 * encre.hslSaturation), .45 * encre.hslLightness, 1) : encre
    readonly property color sec: PetalePanneaux.secondaire
    readonly property color accent: PetalePanneaux.accent
    readonly property bool deuxLignes: texte.visible && texte.lineCount > 1
    readonly property int leve: !texte.visible ? -9 : deuxLignes ? 3 : 0          // le bloc de texte reste au milieu
    readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio

    // ── Mouvement (300 ms) : la page descend de la pilule et s'ouvre, le message paraît ; départ en 180 ms ──
    function phase(v, debut, fin) { return Math.max(0, Math.min(1, (v - debut) / (fin - debut))) }
    function adouci(v) { return 1 - (1 - v) * (1 - v) * (1 - v) }
    readonly property real temps: banniere.entree * 430 / 300
    readonly property real depart: phase(banniere.sortie * 2, 0, 1)
    readonly property real ouvre: adouci(phase(temps, 0, .7)) * (1 - Math.pow(phase(depart, .2, 1), 2))
    readonly property real dit: phase(temps, .4, .8) * (1 - phase(depart, 0, .35))
    readonly property real large: banniere.largeurPilule * (1 - ouvre) + largeurVoulue * ouvre
    readonly property real haut: 26 * (1 - ouvre) + carte * ouvre
    readonly property real y0: -28 * (1 - ouvre) + ecart * ouvre          // repliée, elle est cachée derrière la pilule

    component Texte12: Text {
        textFormat: Text.PlainText
        font.family: PetalePanneaux.corps; font.pixelSize: 12
        color: p.sec; elide: Text.ElideRight
    }

    Rectangle { x: (400 - p.large) / 2; y: p.y0 + 2; width: p.large; height: p.haut; radius: 3; color: Qt.tint(PetalePanneaux.filet, Qt.alpha(p.encre, .3)) }
    Rectangle { x: (400 - p.large) / 2; y: p.y0; width: p.large; height: p.haut; radius: 3; color: PetalePanneaux.papier; border.width: 1; border.color: PetalePanneaux.filet }
    Rectangle { x: (400 - p.large) / 2 + 3; y: p.y0 + 3; width: p.large - 6; height: p.haut - 6; radius: 2; color: "transparent"; border.width: 1; border.color: Qt.tint(PetalePanneaux.papier, Qt.alpha(PetalePanneaux.filet, .45)) }
    Repeater {                               // le viseur
        model: 4
        Item {
            id: coin
            required property int index
            readonly property bool droite: index % 2 === 1
            readonly property bool bas: index > 1
            readonly property real trait: Math.max(1, Math.round(2 * p.finesse)) / p.finesse
            readonly property real bras: 7.5 * (1 - p.ouvre) + 13 * p.ouvre
            x: droite ? (400 + p.large) / 2 - 3 - bras : (400 - p.large) / 2 + 3
            y: bas ? p.y0 + p.haut - 3 - bras : p.y0 + 3
            Rectangle { width: coin.bras; height: coin.trait; y: coin.bas ? coin.bras - height : 0; color: PetalePanneaux.bleuSoleil }
            Rectangle { width: coin.trait; height: coin.bras; x: coin.droite ? coin.bras - width : 0; color: PetalePanneaux.bleuSoleil }
        }
    }

    Item {                                   // le message
        y: p.ecart; width: 400; height: p.carte
        opacity: p.dit; visible: opacity > 0
        Rectangle {
            x: 14; y: 14; width: 42; height: 42; radius: 3; color: PetalePanneaux.fondDoux
            Image {
                id: image
                readonly property bool photo: p.banniere.icone !== "" && p.banniere.icone === p.banniere.vue?.image      // image reçue : toute la case
                anchors.centerIn: parent; width: photo ? 42 : 28; height: width; visible: status === Image.Ready
                source: p.banniere.icone; sourceSize: Qt.size(126, 126); fillMode: photo ? Image.PreserveAspectCrop : Image.PreserveAspectFit; clip: photo
            }
            Ico { anchors.centerIn: parent; visible: !image.visible; nom: "notifications"; taille: 24; color: p.accent }
        }
        Texte12 { id: appli; x: 68; y: 8 - p.leve; width: 384 - x - quand.width - 10; text: p.banniere.appli }
        Texte12 { id: quand; anchors.right: parent.right; anchors.rightMargin: 16; y: 8 - p.leve; text: p.banniere.quand }
        Text {
            id: titre
            textFormat: Text.PlainText
            x: 68; y: (p.deuxLignes ? 22 : 24) - p.leve; width: 316
            text: p.banniere.titre; elide: Text.ElideRight
            font.family: PetalePanneaux.mono; font.pixelSize: 14; font.weight: Font.Bold; font.features: ({ "liga": 0, "calt": 0 }); color: p.fort
        }
        Texte12 {
            id: texte
            x: 68; y: p.deuxLignes ? 36 : 42; width: 316; visible: text !== ""
            text: p.banniere.texte; color: p.encre; wrapMode: Text.Wrap; maximumLineCount: 2; lineHeightMode: Text.FixedHeight; lineHeight: 14
        }
        Column {                             // une rangée ; deux si les noms sont trop longs
            id: boutons
            readonly property int noms: p.banniere.boutons.length
            readonly property bool serre: noms > 5             // une capture en a six
            readonly property int espace: serre ? 5 : 6
            readonly property int bord: rangees.length > 0 && total(rangees[0]) > 316 ? 14 : 68          // trop larges : dès la vignette
            readonly property var rangees: {
                const l = []
                for (const b of p.banniere.boutons) {
                    if (l.length === 0 || total(l[l.length - 1].concat([b])) > 372) l.push([])
                    l[l.length - 1].push(b)
                }
                return l
            }
            function largeur(t) { return Math.min(372, Math.ceil(mesure.advanceWidth(t)) + (serre ? 14 : noms > 3 ? 16 : 24)) }
            function total(r) { return r.reduce((s, b) => s + largeur(b.text) + espace, -espace) }
            x: bord; y: 70; spacing: 6; visible: noms > 0
            Repeater {
                model: boutons.rangees
                Row {
                    id: rangee
                    required property var modelData
                    required property int index
                    spacing: boutons.espace
                    Repeater {
                        model: rangee.modelData
                        Rectangle {
                            id: bouton
                            required property var modelData
                            required property int index
                            readonly property bool attendu: index + rangee.index === 0 && boutons.noms < 4
                            width: boutons.largeur(modelData.text); height: 26; radius: 3
                            color: attendu ? (zone.containsMouse ? p.fort : p.accent) : zone.containsMouse ? PetalePanneaux.rose : PetalePanneaux.papier
                            border.width: attendu ? 0 : 1; border.color: Qt.tint(PetalePanneaux.filet, Qt.alpha(p.encre, .3))
                            Texte12 {
                                anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6
                                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                text: bouton.modelData.text; font.weight: bouton.attendu ? Font.Bold : Font.Medium
                                color: bouton.attendu ? PetalePanneaux.surAccent : p.fort
                            }
                            MouseArea { id: zone; anchors.fill: parent; hoverEnabled: true; onClicked: p.banniere.agir(bouton.modelData) }
                        }
                    }
                }
            }
        }
    }
    FontMetrics { id: mesure; font.family: PetalePanneaux.corps; font.pixelSize: 12; font.weight: boutons.noms > 3 ? Font.Medium : Font.Bold }
}
