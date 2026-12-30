// Barre du thème Nord, l'heure : les chiffres fins de l'écran verrouillé ; ce qui suit deux espaces (la date) plus petit.
import QtQuick

Row {
    id: heure
    required property var widget
    readonly property var parties: widget.affichage.trim().split(/\s{2,}/)
    PaletteNord { id: c }
    spacing: 8
    Text {
        id: grande
        text: heure.parties[0]; textFormat: Text.PlainText
        color: heure.widget.barre.premierPlan
        font.family: Qt.fontFamilies().includes("NC Fjord Fine") ? "NC Fjord Fine" : c.police; font.weight: Font.Light; font.pixelSize: 21
    }
    Text {
        visible: heure.parties.length > 1
        anchors.baseline: grande.baseline
        text: heure.parties.slice(1).join("  "); textFormat: Text.PlainText
        color: c.sec; font.family: c.police; font.pixelSize: 13
    }
}
