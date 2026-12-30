// Notification du thème Pluie verte, « Le rond dans l'eau » : une goutte tombe de la pilule, l'eau s'ouvre autour du message
// et fait des ronds, puis tout reste immobile. Le nom de l'appli est écrit, sans icône ; une image reçue est montrée.
// Dessin seulement : contenu, clics et durée viennent de Banniere.qml (banniere).
import QtQuick
import QtQuick.Shapes

Item {
    id: p
    objectName: "nc-pluie-verte-banniere"
    required property var banniere

    // ── Ce que lit Ile.qml ──
    readonly property int largeurVoulue: 400
    readonly property int hauteurVoulue: Math.ceil(milieu + dehors)

    readonly property color papier: PetalePanneaux.papier
    readonly property color encre: PetalePanneaux.encre
    readonly property color sec: PetalePanneaux.secondaire
    readonly property color accent: PetalePanneaux.accent
    readonly property bool photo: image.status === Image.Ready

    // ── La forme : le rond d'eau le plus simple qui garde tout le message à l'intérieur, plus plein et plus large s'il le faut ──
    readonly property int bloc: 32 + (texte.visible ? texte.height : 0) + (boutons.visible ? 6 + boutons.height : 0)
    readonly property real dehors: Math.min(bloc / 2 + 14, boutons.visible ? 39.5 + boutons.height / 2 + 2 : 35.5)      // demi-hauteur du dernier rond
    readonly property real milieu: 5 + dehors
    readonly property bool deuxLignes: texte.visible && texte.height > 20
    readonly property real leve: boutons.visible ? 4 : deuxLignes ? 1 : 0
    readonly property var forme: {
        const haut = -bloc / 2 - leve, vignette = photo ? 27 : 0
        const lignes = [[entete.width / 2, haut + 3], [titre.contentWidth / 2 + vignette, haut + 18], [titre.contentWidth / 2 + vignette, haut + 28]]     // demi-largeur, hauteur
        if (texte.visible) lignes.push([texte.contentWidth / 2 + vignette, haut + 31 + texte.height])
        if (boutons.visible) lignes.push([boutons.width / 2, haut + bloc])
        if (photo) lignes.push([200 - image.x, haut + image.y], [200 - image.x, haut + image.y + image.height])
        for (let s = 0; ; s += .125) {
            const a = 166 + 20 * s, b = dehors - 6.5 + 3.5 * s, n = 2.3 + .8 * s
            if (s === 1.25 || lignes.every(l => l[0] + 9 < a * Math.pow(Math.max(0, 1 - Math.pow(Math.abs(l[1]) / b, n)), 1 / n)))
                return { a: a, b: b, dx: (200 - a) / 3, dy: (dehors - b) / 3, courbe: (8 * Math.pow(2, -1 / n) - 4) / 3 }
        }
    }
    readonly property real gauche: 200 + (photo ? 27 : 0)          // le milieu du texte

    // ── Mouvement (340 ms) : la goutte, l'eau qui s'ouvre, les ronds l'un après l'autre, le message ; départ en 180 ms ──
    function phase(v, debut, fin) { return Math.max(0, Math.min(1, (v - debut) / (fin - debut))) }
    function adouci(v) { return 1 - (1 - v) * (1 - v) * (1 - v) }
    readonly property real temps: banniere.entree * 430 / 340
    readonly property real depart: phase(banniere.sortie * 2, 0, 1)
    readonly property real dit: phase(temps, .5, .8) * (1 - phase(depart, 0, .5))

    component Mono: Text {
        textFormat: Text.PlainText
        font.family: PetalePanneaux.mono; font.pixelSize: 12; font.features: ({ "liga": 0, "calt": 0 })
        color: p.sec; elide: Text.ElideRight
    }

    Rectangle {                              // la goutte, sous la pilule
        x: 199; y: 0; width: 2; height: p.milieu - p.forme.b
        opacity: 1 - p.depart
        transform: Scale { yScale: p.adouci(p.phase(p.temps, 0, .26)) }
        gradient: Gradient { GradientStop { position: 0; color: Qt.alpha(p.accent, .1) } GradientStop { position: 1; color: p.accent } }
    }

    Repeater {                               // les ronds, du plus grand au message lui-même ; leur tracé ne change pas
        model: 4
        Shape {
            id: rond
            required property int index
            readonly property int rang: 3 - index
            readonly property real a: p.forme.a + p.forme.dx * rang - .5
            readonly property real b: p.forme.b + p.forme.dy * rang - .5
            width: 2 * a + 2; height: 2 * b + 2
            x: 200 - width / 2; y: p.milieu - height / 2
            scale: p.adouci(p.phase(p.temps, .2 + .05 * rang, .78 + .07 * rang)) * (1 + .05 * p.depart)
            visible: scale > 0
            opacity: 1 - p.phase(p.depart, .15 * rang, .55 + .15 * rang)
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: Qt.alpha(p.papier, [1, .52, .27, .12][rond.rang])
                strokeColor: rond.rang ? Qt.alpha(PetalePanneaux.sarcelle, [1, .7, .42, .24][rond.rang]) : p.accent; strokeWidth: rond.rang ? 1 : 1.25
                PathSvg {
                    path: {
                        const x = rond.a, y = rond.b, u = x * p.forme.courbe, v = y * p.forme.courbe
                        return `M1 ${y + 1}c0 ${-v} ${x - u} ${-y} ${x} ${-y}s${x} ${y - v} ${x} ${y}s${u - x} ${y} ${-x} ${y}s${-x} ${v - y} ${-x} ${-y}Z`
                    }
                }
            }
        }
    }

    Item {                                   // le message
        y: p.milieu - p.bloc / 2 - p.leve; width: 400; height: p.bloc
        opacity: p.dit; visible: opacity > 0
        Image {
            id: image
            x: Math.round(p.gauche - Math.max(entete.width, titre.contentWidth, texte.contentWidth) / 2 - 54); y: p.deuxLignes ? 12 : 5
            width: boutons.visible ? 42 : 36; height: width; visible: p.photo
            source: p.banniere.icone !== "" && p.banniere.icone === p.banniere.vue?.image ? p.banniere.icone : ""      // une image reçue, pas l'icône de l'appli
            sourceSize: Qt.size(126, 126); fillMode: Image.PreserveAspectCrop; clip: true
            Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: PetalePanneaux.sarcelle }
        }
        Row {
            id: entete
            x: Math.round(p.gauche - width / 2); spacing: 12
            Mono { text: p.banniere.appli; width: Math.min(implicitWidth, (p.deuxLignes && boutons.visible ? 176 : 224) - quand.implicitWidth); font.weight: Font.DemiBold; font.capitalization: Font.AllUppercase; font.letterSpacing: 1; color: p.accent }
            Mono { id: quand; text: p.banniere.quand; visible: text !== "" }
        }
        Mono {
            id: titre
            x: p.gauche - width / 2; y: 15; width: p.photo ? 252 : 312; horizontalAlignment: Text.AlignHCenter
            text: p.banniere.titre; color: p.encre; font.pixelSize: 14; font.weight: Font.Medium
        }
        Mono {
            id: texte
            x: p.gauche - width / 2; y: 32; width: p.photo || implicitWidth < 290 ? 252 + (p.photo ? 0 : 44) : 246; horizontalAlignment: Text.AlignHCenter
            visible: text !== ""
            text: p.banniere.texte; wrapMode: Text.Wrap; maximumLineCount: boutons.width > 240 ? 1 : 2; lineHeightMode: Text.FixedHeight; lineHeight: 14
        }
        Column {                             // une rangée ; deux si les noms sont trop longs
            id: boutons
            readonly property int noms: p.banniere.boutons.length
            readonly property bool serre: noms > 5             // une capture en a six : lettres de 11 px, moins d'espace
            readonly property int taille: serre ? 11 : 12
            readonly property int espace: serre ? 3 : 4
            readonly property real large: Math.max(...rangees.map(r => r.reduce((s, b) => s + largeur(b.text) + espace, -espace)), 0)
            readonly property var rangees: {
                const l = []
                let place = 0
                for (const b of p.banniere.boutons) {
                    if (l.length === 0 || place + espace + largeur(b.text) > 324) { l.push([]); place = -espace }
                    l[l.length - 1].push(b); place += espace + largeur(b.text)
                }
                return l
            }
            function largeur(t) { return Math.min(300, Math.ceil(t.length * lettre.advanceWidth) + (serre ? 8 : noms > 3 ? 10 : 22)) }
            TextMetrics { id: lettre; font.family: PetalePanneaux.mono; font.pixelSize: boutons.taille; font.weight: Font.Medium; text: "M" }
            x: Math.round(200 - width / 2); y: p.bloc - height; width: large; spacing: 4
            visible: rangees.length > 0
            Repeater {
                model: boutons.rangees
                Row {
                    id: rangee
                    required property var modelData
                    required property int index
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: boutons.espace
                    Repeater {
                        model: rangee.modelData
                        Rectangle {
                            id: bouton
                            required property var modelData
                            required property int index
                            readonly property bool attendu: index + rangee.index === 0 && p.banniere.boutons.length < 4
                            readonly property bool plein: attendu !== zone.containsMouse         // la souris inverse le bouton
                            width: boutons.largeur(modelData.text); height: 24
                            color: plein ? p.accent : p.papier; border.width: 1; border.color: p.accent
                            Mono {
                                anchors.fill: parent; anchors.leftMargin: 3; anchors.rightMargin: 3
                                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                text: bouton.modelData.text; font.pixelSize: boutons.taille; font.weight: Font.Medium; font.capitalization: Font.AllUppercase
                                color: bouton.plein ? PetalePanneaux.surAccent : p.encre
                            }
                            MouseArea { id: zone; anchors.fill: parent; hoverEnabled: true; onClicked: p.banniere.agir(bouton.modelData) }
                        }
                    }
                }
            }
        }
    }
}
