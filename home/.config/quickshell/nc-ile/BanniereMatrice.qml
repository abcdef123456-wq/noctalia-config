// Notification du thème Matrice, « La petite planète » : elle quitte la pilule en grossissant, porte l'icône en points, et le
// message sort de derrière elle. Dessin seulement : contenu, clics et durée viennent de Banniere.qml (banniere).
import QtQuick
import Quickshell
import "PointsMatrice.js" as Points

Item {
    id: p
    objectName: "nc-matrice-banniere"
    required property var banniere

    // ── Ce que lit Ile.qml : 380 de large et l'ombre ──
    readonly property int largeurVoulue: 400
    readonly property int hauteurVoulue: 76 + (banniere.boutons.length > 0 ? boutons.height + 5 : 0)

    readonly property color papier: PetalePanneaux.papier
    readonly property color encre: PetalePanneaux.encre
    readonly property color accent: PetalePanneaux.accent
    readonly property string accentLu: Points.lisible(String(accent), String(papier), String(encre), 4.5)
    readonly property string police: Qt.fontFamilies().includes("NC Doto") ? "NC Doto" : Qt.fontFamilies().includes("Doto") ? "Doto" : PetalePanneaux.mono
    readonly property var teintes: ({ papier: String(papier), filet: String(PetalePanneaux.filet), eteint: "" })
    readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property bool photo: banniere.icone !== "" && banniere.icone === banniere.vue?.image      // une vraie image : elle remplace l'icône
    readonly property bool deux: texte.lineCount > 1
    readonly property int creux: banniere.texte === "" ? 11 : 0      // sans texte, le titre au milieu

    // ── Mouvement (ms) : la planète de 0 à 240, le message de 80 à 320 ; le message rentre de 0 à 120, la planète de 60 à 200 ──
    function part(t, debut, fin) { return Math.max(0, Math.min(1, (t - debut) / (fin - debut))) }
    readonly property real arrivee: banniere.entree * 430
    readonly property real depart: banniere.sortie * 360
    readonly property real astre: (1 - Math.pow(1 - part(arrivee, 0, 240), 3)) * (1 - Math.pow(part(depart, 60, 200), 2))
    readonly property real sorti: (1 - Math.pow(1 - part(arrivee, 80, 320), 3)) * (1 - Math.pow(part(depart, 0, 120), 2))

    // Un dessin gravé une seule fois, à la finesse de l'écran : seules sa place et son opacité bougent
    component Planche: Image { sourceSize: Qt.size(Math.round(width * p.finesse), Math.round(height * p.finesse)) }
    component Mono: Text {
        textFormat: Text.PlainText
        font.family: PetalePanneaux.mono; font.weight: Font.Medium; font.pixelSize: 12
        color: PetalePanneaux.secondaire; elide: Text.ElideRight
    }

    Planche {                                // l'ombre, une fois tout en place
        width: 400; height: p.hauteurVoulue
        opacity: Math.max(0, 10 * p.sorti - 9)
        source: Points.ombre(400, height, [[10, 4, 65, 65, 32.5], [79, 4, 311, 65, 12]].concat(p.banniere.boutons.length > 0 ? [[10, 73, 380, height - 81, 14]] : []))
    }

    // ── Les boutons : une rangée de pilules de toute la largeur, deux s'ils sont trop longs ; le dernier est le principal, s'il y en a un ou deux ──
    Flow {
        id: boutons
        readonly property real mots: p.banniere.boutons.reduce((s, b) => s + b.text.length, 0) * lettre.advanceWidth + 4 * (p.banniere.boutons.length - 1)
        // les six boutons d'une capture : les marges se serrent plutôt que de passer à la ligne
        readonly property int marge: mots + 16 * p.banniere.boutons.length > 380 && mots + 12 * p.banniere.boutons.length <= 380 ? 12 : 16
        readonly property real reste: 380 - mots - marge * p.banniere.boutons.length
        function naturelle(t) { return t.length * lettre.advanceWidth + marge }
        x: 10; y: 73; width: 380.5; spacing: 4
        opacity: p.sorti; enabled: p.sorti > 0
        transform: Translate { y: -30 * (1 - p.sorti) }
        TextMetrics { id: lettre; font.family: PetalePanneaux.mono; font.weight: Font.Bold; font.pixelSize: 12; text: "M" }
        Repeater {
            model: p.banniere.boutons
            Rectangle {
                id: bouton
                required property var modelData
                required property int index
                readonly property bool principal: p.banniere.boutons.length < 3 && index === p.banniere.boutons.length - 1
                width: Math.min(380, boutons.naturelle(modelData.text) + Math.max(0, boutons.reste) / p.banniere.boutons.length); height: 28; radius: 14
                color: principal ? p.accent : p.papier; border.width: principal && !zone.containsMouse ? 0 : 1; border.color: zone.containsMouse ? p.encre : PetalePanneaux.filet
                Mono {
                    anchors.fill: parent; anchors.leftMargin: 5; anchors.rightMargin: 5
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    text: bouton.modelData.text; font.weight: Font.Bold; font.capitalization: Font.AllUppercase
                    color: bouton.principal ? Points.lisible(String(p.papier), String(p.accent), Points.clarte(p.accent) > .18 ? "#000000" : "#ffffff", 4.5) : p.encre
                }
                MouseArea { id: zone; anchors.fill: parent; hoverEnabled: true; onClicked: p.banniere.agir(bouton.modelData) }
            }
        }
    }

    Item {                                   // la planète : du milieu de la pilule à sa place
        id: planete
        x: 10 + 157.5 * (1 - p.astre); y: 4 - 50 * (1 - p.astre); width: Points.PLANETE; height: width
        scale: .1 + .9 * p.astre; visible: p.astre > 0

        Item {                                   // le message, à droite de la planète ; rien n'en dépasse à gauche du milieu de celle-ci
            x: 32.5; width: 360; height: 65
            clip: p.sorti < 1; visible: p.sorti > 0
            Rectangle {
                x: 36.5 - 350 * (1 - p.sorti); width: 311; height: 65; radius: 12
                color: p.papier; border.width: 1; border.color: PetalePanneaux.filet
                Mono {
                    id: appli
                    x: 14; y: p.deux ? 3 : 6 + p.creux; width: Math.min(implicitWidth, 283 - (quand.implicitWidth > 0 ? quand.implicitWidth + 12 : 0))
                    text: p.banniere.appli; color: p.accentLu; font.weight: Font.Bold; font.capitalization: Font.AllUppercase
                }
                Mono { id: quand; x: 297 - width; y: appli.y; text: p.banniere.quand }
                Text {
                    x: 13; y: p.deux ? 17 : 21 + p.creux; width: 285; height: p.deux ? 18 : 22
                    textFormat: Text.PlainText; text: p.banniere.titre; color: p.encre; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
                    font.family: p.police; font.weight: p.police === "NC Doto" ? Font.Normal : Font.Black; font.capitalization: Font.AllUppercase
                    font.pixelSize: p.deux ? 18 : 20; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 16
                }
                Mono {
                    id: texte
                    x: 14; y: p.deux ? 34 : 43; width: 283
                    text: p.banniere.texte; wrapMode: Text.Wrap; maximumLineCount: 2; lineHeightMode: Text.FixedHeight; lineHeight: 14
                }
            }
        }

        Planche { anchors.fill: parent; source: Points.planete(p.teintes, String(p.accent)) }
        IconeMatrice {
            visible: !p.photo || image.status === Image.Error
            x: 4 * pas; y: x; points: 13; pas: Points.PAS
            source: p.photo ? "" : p.banniere.icone; glyphe: "notifications"; plaque: p.papier; ton: p.encre
        }
        Image { id: image; visible: false; source: p.photo ? p.banniere.icone : ""; sourceSize.height: 130 }
        Canvas {                             // l'image, ronde, bordée des points de la planète : peinte une seule fois, quand elle est lue
            anchors.fill: parent; visible: image.status === Image.Ready
            onVisibleChanged: requestPaint()
            onImageLoaded: requestPaint()
            onPaint: {
                if (image.status !== Image.Ready) return
                const c = getContext("2d"), m = width / 2, r = 8.6 * Points.PAS, k = 2 * r / Math.min(image.implicitWidth, image.implicitHeight)
                c.beginPath(); c.arc(m, m, r, 0, 2 * Math.PI); c.clip()
                c.drawImage(image, m - k * image.implicitWidth / 2, m - k * image.implicitHeight / 2, k * image.implicitWidth, k * image.implicitHeight)
            }
        }
    }
}
