// Barre du thème Catppuccin, la date : écrite sur le sablé, qui est clair dans toutes les palettes.
import QtQuick

Text {
    required property var widget
    PaletteCatppuccin { id: c }
    text: widget.affichage; textFormat: Text.PlainText
    color: widget.barre.nom === "t-date" ? c.noir : widget.barre.premierPlan
    font.family: c.police; font.pixelSize: 14; font.weight: Font.ExtraBold
}
