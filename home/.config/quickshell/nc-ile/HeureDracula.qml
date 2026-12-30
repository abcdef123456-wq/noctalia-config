// Barre du thème Dracula, l'heure : l'heure en gothique, comme dans la rosace ; ce qui suit deux espaces (la date) plus petit.
import QtQuick

Row {
    id: heure
    required property var widget
    readonly property var parties: widget.affichage.trim().split(/\s{2,}/)
    PaletteDracula { id: c }
    spacing: 8
    topPadding: widget.barre.position === "top" ? 0 : 3             // au milieu de la porte
    Text {
        id: grande
        text: heure.parties[0]; textFormat: Text.PlainText
        color: heure.widget.barre.premierPlan; font.family: c.gothique; font.weight: Font.DemiBold; font.pixelSize: 20
    }
    Text {
        visible: heure.parties.length > 1
        anchors.baseline: grande.baseline
        text: heure.parties.slice(1).join("  "); textFormat: Text.PlainText
        color: c.sec; font.family: c.texte; font.pixelSize: 14
    }
}
