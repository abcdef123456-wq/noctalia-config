// Barre du thème Vaporwave, la batterie : la fenêtre d'une cassette. Pleine, toute la bande est sur la bobine de gauche ; elle passe
// à droite à mesure que la batterie se vide.
import QtQuick

Row {
    id: lecture
    required property var widget
    PaletteVaporwave { id: c }
    readonly property bool basse: !Qt.colorEqual(widget.encre, widget.barre.premierPlan)
    readonly property color encre: basse ? c.danger : widget.encre
    spacing: 4
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 34; height: 18; radius: 3; color: "transparent"; border.width: 1.5; border.color: lecture.encre
        Repeater {
            model: [lecture.widget.pourcent / 100, 1 - lecture.widget.pourcent / 100]
            Item {
                required property real modelData
                required property int index
                x: index ? 25 : 9; y: 9
                Rectangle {                  // la bande : sa surface suit la charge
                    readonly property real rayon: Math.sqrt(9 + 24 * parent.modelData)
                    x: -rayon; y: -rayon; width: 2 * rayon; height: width; radius: rayon
                    color: lecture.basse ? c.danger : c.accent2
                }
                Rectangle { x: -1.5; y: -1.5; width: 3; height: 3; radius: 1.5; color: c.papier }
            }
        }
    }
    Ico {
        visible: lecture.widget.secteur
        anchors.verticalCenter: parent.verticalCenter
        width: 13; height: 13; taille: 13; nom: lecture.widget.enCharge ? "bolt" : "power"; color: lecture.encre
    }
    Text {
        visible: lecture.widget.montrerChiffre
        anchors.verticalCenter: parent.verticalCenter
        text: lecture.widget.valeur(false); textFormat: Text.PlainText
        color: lecture.encre; font.family: c.titre; font.italic: true; font.weight: 850; font.pixelSize: 12
    }
}
