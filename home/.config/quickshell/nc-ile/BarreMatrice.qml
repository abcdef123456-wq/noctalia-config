// Barre du thème Matrice, une pastille debout : un tableau de points étroit, sur la trame éteinte du lanceur.
// Seulement pour une barre de côté ; en haut ou en bas, la pastille commune sert.
import QtQuick
import Quickshell
import "PointsMatrice.js" as Points

Item {
    id: tableau
    required property var pastille
    readonly property string police: PetalePanneaux.mono
    readonly property int tailleTexte: 11
    readonly property int margeDebut: 2
    readonly property int margeFin: 2
    readonly property color papier: pastille.teinte("surface", Couleurs.fond)
    readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio

    Image {
        anchors.fill: parent
        sourceSize: Qt.size(Math.round(width * tableau.finesse), Math.round(height * tableau.finesse))
        source: {
            const l = tableau.width, h = tableau.height, p = 5, lignes = Math.floor((h - 26) / p)
            if (!(l > 0 && h > 0)) return ""
            return Points.image(l, h, `<rect x=".5" y=".5" width="${l - 1}" height="${h - 1}" rx="${(l - 1) / 2}" fill="${Points.mel(tableau.papier, 1, tableau.papier)}" stroke="${Points.mel(PetalePanneaux.filet, 1, tableau.papier)}"/>`
                + Points.points(7, lignes, (l - 7 * p) / 2, (h - lignes * p) / 2, p, .85, Points.mel(PetalePanneaux.encre, .13, tableau.papier)))
        }
    }
}
