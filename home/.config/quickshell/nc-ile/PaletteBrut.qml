// Couleurs et lettres communes à la barre du thème Brut : le béton et le noir restent des gris neutres, l'accent garde sa pleine
// couleur (les règles de BlocBrut.qml). La poutre suit l'encre des widgets : noire dans une palette sombre, claire dans une claire.
import QtQuick
import "ThemeAgents.js" as ThemeAgents

BlocBrut {
    visible: false; genre: "noir"
    readonly property bool nuit: PetalePanneaux.papier.hslLightness < PetalePanneaux.encre.hslLightness
    readonly property color poutre: nuit ? fonce : beton(.93)
    readonly property color encre: nuit ? clair : fonce
    readonly property color mur: beton(nuit ? .80 : .62)
    readonly property color alerte: nuit ? danger : "#a3150c"          // lisible sur la poutre
    readonly property string gros: Qt.fontFamilies().includes("NC Brut") ? "NC Brut" : PetalePanneaux.titre
}
