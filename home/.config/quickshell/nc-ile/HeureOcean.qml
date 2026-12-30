// Barre du thème Océan, l'heure en grand ; ce qui suit dans le format (la date) en plus petit, sur la même ligne.
import QtQuick

Row {
    id: heure
    required property var widget
    readonly property var parties: /^([\d:h.]+(?: [AP]M)?)(?:\s*·\s*|\s{2,}|\s+)?(.*)$/i.exec(widget.affichage.trim()) ?? ["", widget.affichage.trim(), ""]
    spacing: 8
    Text {
        id: grande
        text: heure.parties[1]; textFormat: Text.PlainText
        color: heure.widget.barre.premierPlan; font.family: "NC Jost"; font.weight: Font.DemiBold; font.pixelSize: 19
    }
    Text {
        visible: text !== ""
        y: grande.baselineOffset - baselineOffset
        text: heure.parties[2]; textFormat: Text.PlainText
        color: heure.widget.barre.premierPlan; font.family: "NC Jost"; font.weight: Font.DemiBold; font.pixelSize: 14
    }
}
