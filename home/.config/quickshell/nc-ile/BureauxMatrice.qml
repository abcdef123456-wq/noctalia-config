// Barre du thème Matrice, les bureaux : des numéros écrits en points et la planète du thème, éclairée du haut à gauche, sur le
// bureau affiché. Elle glisse (y) ; le numéro percé dedans est une deuxième colonne, vue seulement à travers elle.
import QtQuick
import Quickshell
import "PointsMatrice.js" as Points

Item {
    id: ciel
    required property var bureaux
    readonly property var barre: bureaux.barre
    readonly property var liste: bureaux.bureaux
    readonly property int affiche: liste.findIndex(b => bureaux.actif(b))
    readonly property real pas: 27.5                        // 11 points ; un point fait 2,5 px, 4 pixels entiers à 160 %
    readonly property color papier: barre.teinte("surface", Couleurs.fond)
    readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property string police: Qt.fontFamilies().includes("NC Doto") ? "NC Doto" : Qt.fontFamilies().includes("Doto") ? "Doto" : PetalePanneaux.mono
    readonly property bool points: police !== PetalePanneaux.mono
    implicitWidth: 30; implicitHeight: liste.length * pas

    component Numero: Item {
        id: numero
        property var bureau
        property alias color: chiffre.color
        width: ciel.width; height: ciel.pas
        Text {
            id: chiffre
            anchors.centerIn: parent; anchors.horizontalCenterOffset: ciel.points ? 1.25 : 0       // la police finit chaque lettre par une colonne vide
            visible: ciel.bureaux.montreNom(numero.bureau)
            text: ciel.bureaux.nom(numero.bureau); textFormat: Text.PlainText
            font.family: ciel.police; font.pixelSize: ciel.points ? 25 : 15; font.weight: ciel.police === "NC Doto" ? Font.Normal : Font.Black
        }
        Rectangle { visible: !chiffre.visible; anchors.centerIn: parent; width: 5; height: 5; radius: 2.5; color: chiffre.color }
    }

    Repeater {
        model: ciel.liste
        Numero {
            id: cel
            required property var modelData
            required property int index
            bureau: modelData
            y: index * ciel.pas
            color: modelData.urgent ? Points.lisible(ciel.barre.teinte("error", Couleurs.rouge), ciel.papier, PetalePanneaux.encre, 3)
                : ciel.bureaux.occupe(modelData) || zone.containsMouse && ciel.bureaux.options.change_color_on_hover !== false ? PetalePanneaux.encre
                : Points.lisible(Points.mel(PetalePanneaux.encre, .55, ciel.papier), ciel.papier, Points.mel(PetalePanneaux.encre, .7, ciel.papier), 4.5)
            BureauZone { id: zone; anchors.fill: parent; bureaux: ciel.bureaux; bureau: cel.modelData }
        }
    }
    Item {
        id: planete
        objectName: "nc-matrice-planete"
        visible: ciel.affiche >= 0
        y: Math.max(0, ciel.affiche) * ciel.pas - 1.25
        width: 30; height: 30
        clip: true
        Behavior on y { enabled: ciel.bureaux.mouv.actif; NumberAnimation { duration: ciel.bureaux.mouv.dureeContour; easing.type: Easing.OutCubic } }
        Image {
            anchors.fill: parent
            sourceSize: Qt.size(Math.round(width * ciel.finesse), Math.round(height * ciel.finesse))
            source: {
                const p = 2.5
                let ombre = ""                             // le côté sombre : des points de plus en plus petits, un trait par diagonale
                for (let k = 6; k <= 8; k++) {
                    const ligne = []
                    for (let i = -5; i <= 5; i++) if (Math.hypot(i, k - i) <= 5.9) ligne.push(i)
                    if (ligne.length) ombre += `<path d="M${15 + p * ligne[0]} ${15 + p * (k - ligne[0])}l${p * (ligne.length - 1) + .01} ${-p * (ligne.length - 1) - .01}" stroke="${PetalePanneaux.accent}" `
                        + `stroke-width="${(p * (1.6 - .12 * k)).toFixed(2)}" stroke-linecap="round" stroke-dasharray=".01 ${p * Math.SQRT2 - .01}"/>`
                }
                return Points.image(30, 30, `<circle cx="15" cy="15" r="15" fill="${Points.mel(PetalePanneaux.accent, .55, ciel.papier)}"/><path d="M29.94 13.8A15 15 0 1 0 13.8 29.94Z" fill="${PetalePanneaux.accent}"/>` + ombre)
            }
        }
        Column {
            y: -planete.y
            Repeater {
                model: ciel.liste
                Numero { required property var modelData; bureau: modelData; color: Points.lisible(ciel.papier, PetalePanneaux.accent, "#000000", 4.5) }
            }
        }
    }
}
