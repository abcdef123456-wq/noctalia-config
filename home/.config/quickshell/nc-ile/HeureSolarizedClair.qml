// Barre du thème Solarized clair, la date : les nombres ressortent, comme dans du code coloré.
import QtQuick

Text {
    required property var widget
    text: widget.affichage.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/\d+/g, `<b><font color="${PetalePanneaux.accent}">$&</font></b>`)
    textFormat: Text.StyledText
    color: widget.barre.premierPlan
    font.family: PetalePanneaux.mono; font.pixelSize: widget.barre.tailleTexte; font.weight: Font.DemiBold; font.features: ({ "liga": 0, "calt": 0 })
}
