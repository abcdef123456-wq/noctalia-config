// Barre du thème Rétro terminal, le fond : la façade en plastique du terminal, avec une fenêtre de tube pour ce qui est au milieu et
// pour ce qui est à droite. À gauche, chaque pastille a la sienne (BarreRetro.qml) : les bureaux sont des touches.
import QtQuick
import Quickshell
import "ImageSvg.js" as Svg
import "DessinRetro.js" as Retro

Item {
    id: facade
    required property var bande
    readonly property var t: Retro.encres(PetalePanneaux)
    readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio

    Rectangle {
        anchors.fill: parent
        opacity: facade.bande.couleurFond.a
        gradient: Gradient {
            GradientStop { position: 0; color: Svg.mel(facade.t.plastique, .74, "#ffffff") }
            GradientStop { position: .12; color: facade.t.plastique }
            GradientStop { position: 1; color: Svg.mel(facade.t.plastique, .72, facade.t.nuit) }
        }
    }
    Image {                                  // les ouïes, comme sous le tube de l'écran verrouillé, si la place est libre
        width: 80; height: 10
        x: Math.round((facade.bande.fin.x - 32 - width) * facade.finesse) / facade.finesse; y: Math.round((parent.height - height) / 2)
        visible: facade.bande.fin.width > 0 && facade.bande.centre.width === 0 && x > facade.bande.debut.x + facade.bande.debut.width + 60
        sourceSize: Qt.size(Math.round(80 * facade.finesse), Math.round(10 * facade.finesse))
        source: {
            let d = ""
            for (let i = 0; i < 12; i++) d += `M${2 + i * 6.9} 1.500v7`
            return Svg.image(80, 10, `<path d="${d}" stroke="${Svg.mel(facade.t.plastique, .42, "#000000")}" stroke-width="3" stroke-linecap="round"/>`)
        }
    }
    Repeater {
        model: [facade.bande.centre, facade.bande.fin]
        TubeRetro {
            required property var modelData
            visible: modelData.width > 0
            x: modelData.x - 9; y: Math.round((facade.height - height) / 2); width: modelData.width + 18
        }
    }
}
