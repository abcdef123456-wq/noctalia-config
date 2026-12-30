// Barre du thème Gruvbox, le fond : la façade d'un ampli. Deux joues de bois aux bouts, la tôle brossée, et un cadran foncé derrière
// chaque rangée de pastilles, à sa largeur. L'île, une cassette, garde le milieu pour elle.
import QtQuick
import QtQuick.Shapes
import "DessinGruvbox.js" as Dessin

Item {
    id: ampli
    required property var bande
    PaletteGruvbox { id: c }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: c.mel(c.facade, "white", .88) }
            GradientStop { position: .15; color: c.facade }
            GradientStop { position: 1; color: c.mel(c.facade, c.fonce, .84) }
        }
    }
    Repeater {                               // métal brossé
        model: 12
        Rectangle { required property int index; y: 2 + index * 3; width: ampli.width; height: 1; color: index % 2 ? Qt.rgba(1, 1, 1, .1) : Qt.alpha(c.fonce, .06) }
    }
    Rectangle { y: ampli.height - 2; width: ampli.width; height: 2; color: c.mel(c.facade, c.fonce, .5) }
    Repeater {
        model: 2
        Rectangle {                          // joues
            id: joue
            required property int index
            x: index ? ampli.width - width : 0; width: 9; height: ampli.height; color: c.bois(.47)
            Shape {
                preferredRendererType: Shape.CurveRenderer
                ShapePath { strokeColor: Qt.alpha(c.bois(.3), .8); strokeWidth: 1.2; fillColor: "transparent"; PathSvg { path: Dessin.fil(9, 40, 1 + joue.index) } }
            }
            Rectangle { x: joue.index ? 0 : 8; width: 1; height: parent.height; color: c.bois(.26) }
        }
    }
    Repeater {
        model: [ampli.bande.debut, ampli.bande.centre, ampli.bande.fin]
        Rectangle {
            required property var modelData
            visible: modelData.width > 0
            x: modelData.x - 8; y: 3; width: modelData.width + 16; height: 34; radius: 5; color: c.mel(c.fonce, c.facade, .7)
            Rectangle {
                x: 2; y: 2; width: parent.width - 4; height: parent.height - 4; radius: 3
                gradient: Gradient {
                    GradientStop { position: 0; color: c.mel(c.cadran, "black", c.nuit ? .7 : .88) }
                    GradientStop { position: .2; color: c.cadran }
                    GradientStop { position: 1; color: c.mel(c.cadran, c.accent, .94) }
                }
            }
        }
    }
}
