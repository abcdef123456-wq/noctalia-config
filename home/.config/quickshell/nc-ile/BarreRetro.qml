// Barre du thème Rétro terminal, une pastille posée sur la façade : le premier texte est une touche, les bureaux ont les leurs
// (BureauxRetro.qml), le reste est dans une fenêtre de tube. Sans façade (barre flottante), la pastille porte son morceau de plastique.
import QtQuick
import "ImageSvg.js" as Svg
import "DessinRetro.js" as Retro

Item {
    id: piece
    required property var pastille
    readonly property string police: PetalePanneaux.mono
    readonly property int tailleTexte: 13
    readonly property var t: Retro.encres(PetalePanneaux)
    readonly property var seul: pastille.modele.membres.length === 1 ? pastille.definitions[pastille.modele.membres[0]] : null
    readonly property bool bureaux: pastille.modele.membres.length === 1 && (seul?.type ?? pastille.modele.membres[0]) === "workspaces"
    readonly property bool touche: seul?.type === "text" && pastille.cote === "start" && pastille.premier
    readonly property bool facade: (pastille.barre.background_opacity ?? 1) > 0
    readonly property bool tube: !bureaux && !touche && (!facade || pastille.cote === "start")
    readonly property real margeDebut: !facade ? 14 : touche ? 8 : tube ? 10 : 0
    readonly property real margeFin: margeDebut

    Rectangle {                              // le morceau de façade d'une barre flottante
        visible: !piece.facade
        anchors.fill: parent; radius: 7
        border.width: 1; border.color: Svg.mel(piece.t.plastique, .5, "#000000")
        gradient: Gradient {
            GradientStop { position: 0; color: Svg.mel(piece.t.plastique, .74, "#ffffff") }
            GradientStop { position: .12; color: piece.t.plastique }
            GradientStop { position: 1; color: Svg.mel(piece.t.plastique, .72, piece.t.nuit) }
        }
    }
    TubeRetro {
        visible: piece.tube
        x: piece.facade ? 0 : 4; width: parent.width - 2 * x; y: Math.round((parent.height - height) / 2)
    }
    Rectangle {                              // la touche : son flanc, puis son dessus
        visible: piece.touche
        x: piece.facade ? 0 : 5; width: parent.width - 2 * x; height: 20; y: Math.round((parent.height - height) / 2)
        radius: 3; color: Svg.mel(piece.t.plastique, .2, "#000000")
        Rectangle { x: 1; width: parent.width - 2; height: 17; radius: 3; color: Svg.mel(piece.t.plastique, .3, PetalePanneaux.papier); border.width: 1; border.color: Svg.mel(piece.t.plastique, .7, PetalePanneaux.papier) }
    }
}
