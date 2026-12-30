// Notification du thème Tokyo, « L'afficheur du quai » : deux tiges sous la pilule, un boîtier de métal, deux écrans à points.
// Il descend de derrière la pilule, puis le message défile depuis la droite. Dessin seulement : contenu, clics et durée
// viennent de Banniere.qml (banniere).
import QtQuick
import Quickshell

Item {
    id: p
    objectName: "nc-tokyo-banniere"
    required property var banniere

    // ── Ce que lit Ile.qml : 392 de large et l'ombre ; 28 px de plus par rangée de boutons ──
    readonly property int largeurVoulue: 400
    readonly property int hauteurVoulue: 76 + 32 * rangees.length
    PaletteTokyo { id: c }

    readonly property color ambre: c.lisible(PetalePanneaux.ambre, c.ecran, c.jour)
    readonly property color vert: c.lisible(PetalePanneaux.vert, c.ecran, c.jour)
    readonly property color accent: c.lisible(c.accent, c.ecran, c.jour)
    readonly property bool photo: banniere.icone !== "" && banniere.icone === banniere.vue?.image      // une vraie image : elle remplit son écran
    readonly property bool deux: texte.lineCount > 1
    readonly property int creux: banniere.texte === "" ? 9 : 0         // sans texte, le titre au milieu

    // ── Mouvement (ms) : le boîtier de 0 à 260, le message de 110 à 350 ; tout remonte de 0 à 190 ──
    function part(t, debut, fin) { return Math.max(0, Math.min(1, (t - debut) / (fin - debut))) }
    readonly property real arrivee: banniere.entree * 430
    readonly property real descente: (1 - Math.pow(1 - part(arrivee, 0, 260), 3)) * (1 - Math.pow(part(banniere.sortie * 360, 0, 190), 2))
    readonly property real defile: 1 - Math.pow(1 - part(arrivee, 110, 350), 3)

    // ── Les boutons, rangés sur la largeur du boîtier : chacun prend sa part de ce qui reste ; un peu plus petits s'il le faut
    //    pour tenir sur une rangée (les six d'une capture) ──
    FontMetrics { id: lettres; font.family: c.points; font.pixelSize: 14 }
    // lettres.font lu exprès : QML ne suit pas advanceWidth(), et mesurait avant que la police soit posée
    function naturelle(texte, taille) { return Math.min(384, Math.ceil(lettres.advanceWidth(texte) * taille / lettres.font.pixelSize) + 14) }
    readonly property int tailleBouton: [14, 13, 12, 11].find(t => banniere.boutons.reduce((s, b) => s + naturelle(b.text, t) + 4, 0) <= 388) ?? 14
    readonly property var rangees: {
        const r = []
        let reste = 0
        for (const b of banniere.boutons) {
            const l = naturelle(b.text, tailleBouton)
            if (r.length === 0 || l + 4 > reste) { r.push([]); reste = 388 }
            r[r.length - 1].push({ bouton: b, l: l })
            reste -= l + 4
        }
        return r.map(rang => {
            const part = (388 - rang.reduce((s, x) => s + x.l + 4, 0)) / rang.length
            let x = 0
            return rang.map(e => { const place = { bouton: e.bouton, x: x, l: e.l + part }; x += e.l + part + 4; return place })
        })
    }

    component Points: Text {                 // un texte de l'afficheur, avec un peu de sa lueur
        textFormat: Text.PlainText
        font.family: c.points; font.pixelSize: 13
        elide: Text.ElideRight
        style: Text.Outline; styleColor: Qt.alpha(color, .14)
    }
    component Ecran: Rectangle {             // un écran et ses points éteints, gravés une fois
        id: ecran
        height: 60; radius: 4; color: c.ecran
        Image {
            readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
            anchors.fill: parent
            sourceSize: Qt.size(Math.round(width * finesse), Math.round(height * finesse))
            source: {
                let d = ""
                for (let y = 2.5; y < 60; y += 3) d += `M2 ${y}H${ecran.width - 2}`
                return `data:image/svg+xml;utf8,<svg xmlns="http://www.w3.org/2000/svg" width="${4 * ecran.width}" height="240" viewBox="0 0 ${ecran.width} 60"><path d="${d}" stroke="%23${String(c.jour).slice(-6)}" stroke-opacity=".08" stroke-dasharray="1 2"/></svg>`
            }
        }
    }

    Item {
        width: 400; height: p.hauteurVoulue
        transform: Translate { y: -(p.hauteurVoulue + 44) * (1 - p.descente) }

        Repeater {                           // l'ombre
            model: 4
            Rectangle { required property int index; x: 4 - index; y: 6 - index; width: 392 + 2 * index; height: p.hauteurVoulue - 9 + 2 * index; radius: 7 + index; color: Qt.alpha("#000000", .1) }
        }
        Repeater {                           // les deux tiges, accrochées derrière la pilule
            model: [-1, 1]
            Rectangle {
                required property int modelData
                x: 197.5 + modelData * (p.banniere.largeurPilule / 2 - 5); y: -20; width: 5; height: 26; color: c.metal
                Rectangle { x: 1.5; width: 2; height: 26; color: c.filet }
            }
        }
        Rectangle {
            x: 4; y: 4; width: 392; height: p.hauteurVoulue - 8; radius: 7
            border.width: 1; border.color: c.filet
            gradient: Gradient {
                GradientStop { position: 0; color: c.mel(c.filet, .6, c.nuit) }
                GradientStop { position: 7 / (p.hauteurVoulue - 8); color: c.metal }
                GradientStop { position: 1; color: c.metal }
            }
        }

        Ecran {
            x: 8; y: 8; width: 60
            Image {
                id: image
                anchors.centerIn: parent; width: p.photo ? 56 : 38; height: width
                source: p.banniere.icone; sourceSize: Qt.size(112, 112); fillMode: p.photo ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                asynchronous: true
            }
            Ico { anchors.centerIn: parent; visible: image.status === Image.Null || image.status === Image.Error; nom: "notifications"; taille: 38; color: p.accent }
        }
        Ecran {
            x: 72; y: 8; width: 320
            clip: p.defile < 1
            Item {
                x: 320 * (1 - p.defile); width: 320; height: 60
                Rectangle {
                    x: 8; y: (p.deux ? 2 : 6) + p.creux; width: Math.min(nom.implicitWidth + 7, 296 - quand.width); height: 14; color: p.vert
                    Points { id: nom; x: 4; y: -1; width: parent.width - 7; height: 14; verticalAlignment: Text.AlignVCenter; text: p.banniere.appli; color: c.ecran; style: Text.Normal }
                }
                Points { id: quand; x: 312 - width; y: (p.deux ? 2 : 6) + p.creux; height: 14; verticalAlignment: Text.AlignVCenter; text: p.banniere.quand; color: p.vert }
                Points { x: 8; y: (p.deux ? 15 : 20) + p.creux; width: 304; height: p.deux ? 18 : 20; verticalAlignment: Text.AlignVCenter
                         text: p.banniere.titre; color: p.ambre; font.pixelSize: p.deux ? 16 : 18; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 15 }
                Points { id: texte; x: 8; y: p.deux ? 31 : 40; width: 304; text: p.banniere.texte; color: c.jour
                         wrapMode: Text.Wrap; maximumLineCount: 2; lineHeightMode: Text.FixedHeight; lineHeight: 13 }
            }
        }

        Repeater {
            model: p.rangees
            Item {
                id: rangee
                required property var modelData
                required property int index
                x: 8; y: 72 + 32 * index
                Repeater {
                    model: rangee.modelData
                    Rectangle {
                        id: touche
                        required property var modelData
                        required property int index
                        readonly property bool pleine: zone.containsMouse || (p.banniere.boutons.length < 3 && index === 0 && rangee.index === 0)
                        x: modelData.x; width: modelData.l; height: 28; radius: 4
                        color: pleine ? p.accent : c.ecran; border.width: 1.5; border.color: p.accent
                        Points { anchors.fill: parent; anchors.leftMargin: 5; anchors.rightMargin: 5; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                 text: touche.modelData.bouton.text; font.pixelSize: p.tailleBouton; color: touche.pleine ? c.ecran : p.accent; style: touche.pleine ? Text.Normal : Text.Outline }
                        MouseArea { id: zone; anchors.fill: parent; hoverEnabled: true; onClicked: p.banniere.agir(touche.modelData.bouton) }
                    }
                }
            }
        }
    }
}
