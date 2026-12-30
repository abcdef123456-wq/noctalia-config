// Une icône du thème Matrice, redessinée en points : elle est posée sous un pochoir de la couleur du module. Fixe : rien n'est
// recalculé quand le module bouge.
import QtQuick
import Quickshell
import "PointsMatrice.js" as Points

Item {
    id: icone
    property int points: 13                  // points par côté
    property real pas: 5
    property real relief: 0                  // les points rapetissent vers le bas à droite
    property string source: ""
    property string glyphe: ""               // le symbole, sans image
    property color plaque
    property color ton
    property real echelle: 1                 // celle de la présentation, sur un petit écran
    readonly property real densite: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property bool logiciel: GraphicsInfo.api === GraphicsInfo.Software
    width: points * pas; height: width

    Image {
        id: image
        anchors.fill: parent; anchors.margins: icone.pas / 5
        source: icone.source; visible: status === Image.Ready && trame.status === Image.Ready      // jamais sans son pochoir
        sourceSize: Qt.size(2 * icone.width, 2 * icone.width); fillMode: Image.PreserveAspectFit
    }
    Item {                                   // un symbole : dessiné à un pixel par point, puis agrandi sans lissage
        id: symbole
        readonly property real k: icone.width / width
        width: icone.points / icone.densite; height: width
        visible: image.status !== Image.Ready && trame.status === Image.Ready
        layer.enabled: true; layer.textureSize: Qt.size(icone.points, icone.points); layer.smooth: false
        // le rendu logiciel décale une couche dès que l'écran n'est pas à 100 % ; sauf à l'envers, puis retournée ici
        layer.textureMirroring: icone.logiciel ? ShaderEffectSource.NoMirroring : ShaderEffectSource.MirrorVertical
        transform: [ Scale { xScale: symbole.k; yScale: icone.logiciel ? -symbole.k : symbole.k }, Translate { y: icone.logiciel ? icone.height : 0 } ]
        Ico { anchors.centerIn: parent; anchors.alignWhenCentered: false; width: taille; height: taille; nom: icone.glyphe; taille: Math.round(icone.points * 1.1 / icone.densite); color: icone.ton }
    }
    Image {
        id: trame
        anchors.fill: parent
        source: Points.pochoir(icone.points, icone.pas, String(icone.plaque), icone.relief)
        sourceSize: Qt.size(Math.round(width * icone.densite * icone.echelle), Math.round(height * icone.densite * icone.echelle))
    }
}
