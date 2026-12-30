// Barre du thème Noir pur, une pastille : une lame de vrai noir, à la hauteur et aux coins de la pilule. Les voisines du même côté
// se touchent et n'en font qu'une. Les bureaux ont la leur, qui s'ouvre (BureauxOled.qml).
import QtQuick
import "ThemeAgents.js" as Teintes

Item {
    id: lame
    required property var pastille
    readonly property string police: PetalePanneaux.corps
    readonly property int tailleTexte: 13
    readonly property bool vide: pastille.nom === "workspaces"
    readonly property bool debut: vide || pastille.cote !== "end" || pastille.premier
    readonly property bool fin: vide || pastille.cote !== "end" || pastille.dernier
    readonly property int margeDebut: !vide && debut ? 11 : 0
    readonly property int margeFin: !vide && fin ? 11 : 0

    Rectangle {
        visible: !lame.vide
        y: Math.floor((lame.height - height) / 2)
        width: lame.width + (lame.fin ? 0 : lame.pastille.barre.widget_spacing ?? 6)
        height: Math.min(29, lame.height)
        topLeftRadius: lame.debut ? 5 : 0; bottomLeftRadius: topLeftRadius
        topRightRadius: lame.fin ? 5 : 0; bottomRightRadius: topRightRadius
        // éteint, sauf si la palette écrit en sombre (mode clair)
        color: Teintes.contraste(lame.pastille.encre, "#000000") >= 4.5 ? "#000000" : lame.pastille.teinte("surface", Couleurs.fond)
    }
}
