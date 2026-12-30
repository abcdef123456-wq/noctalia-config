// Barre du thème Vaporwave, la date (ou l'heure) : l'incrustation du magnétoscope, comme la saisie du lanceur.
import QtQuick

Text {
    id: incrustation
    required property var widget
    PaletteVaporwave { id: c }
    text: widget.affichage; textFormat: Text.PlainText
    color: widget.barre.premierPlan; font.family: c.incrustation; font.pixelSize: c.incrustation === "NC VT323" ? 20 : 14
}
