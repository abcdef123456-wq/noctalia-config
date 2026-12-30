// Barre du thème Sakura, une pastille : un noren, la tenture des maisons de thé, pendu à sa tringle. Celui des bureaux n'a ici que sa
// tringle : ses pans sont dans BureauxSakura.qml.
import QtQuick
import Quickshell

Item {
    id: noren
    required property var pastille
    PaletteSakura { id: c }
    readonly property string police: c.police
    readonly property int tailleTexte: 13
    readonly property real margeDebut: 5      // la tringle dépasse du tissu
    readonly property real margeFin: 5
    readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property int toile: Math.round(width) - 10
    Image {
        visible: !noren.pastille.modele.membres.includes("workspaces")
        x: 5; y: -1; width: noren.toile; height: 31
        sourceSize: Qt.size(Math.round(width * noren.finesse), Math.round(31 * noren.finesse))
        source: visible && width > 0 ? c.image(width, 31, c.tissu(width, Math.max(1, Math.round(width / 46)), 29,
            noren.pastille.nom === "droite" ? c.vif : noren.pastille.nom === "logo" ? c.soie : c.blanc)) : ""
    }
    Rectangle { y: -2.5; width: parent.width; height: 2.5; color: c.bois }
    Repeater {                             // ses deux embouts
        model: 2
        Rectangle { required property int index; x: index * (noren.width - 5); y: -3.75; width: 5; height: 5; radius: 2.5; color: c.bois }
    }
}
