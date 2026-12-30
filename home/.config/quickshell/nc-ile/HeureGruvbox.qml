// Barre du thème Gruvbox, la date (ou l'heure) : les rouleaux d'un compteur de magnétophone, un par mot.
import QtQuick

Rectangle {
    id: compteur
    required property var widget
    PaletteGruvbox { id: c }
    implicitWidth: rouleaux.width + 4; implicitHeight: 24
    radius: 3; color: "black"
    Row {
        id: rouleaux
        x: 2; y: 2; spacing: 1
        Repeater {
            model: compteur.widget.affichage.trim().split(/\s+/)
            Rectangle {
                required property string modelData
                width: Math.ceil(mot.implicitWidth) + 8; height: 20; radius: 1
                gradient: Gradient {
                    GradientStop { position: 0; color: c.mel(c.facade, "black", .52) }
                    GradientStop { position: .28; color: c.facade }
                    GradientStop { position: .72; color: c.facade }
                    GradientStop { position: 1; color: c.mel(c.facade, "black", .52) }
                }
                Text {
                    id: mot
                    anchors.centerIn: parent
                    text: parent.modelData; textFormat: Text.PlainText
                    color: c.fonce; font.family: c.police; font.weight: Font.Bold; font.pixelSize: 14
                }
            }
        }
    }
}
