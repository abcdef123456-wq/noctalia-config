// Barre du thème Rétro terminal, l'heure : au phosphore vif, la date qui la suit dans le format en plus discret.
import QtQuick
import "ImageSvg.js" as Svg

Row {
    id: heure
    required property var widget
    readonly property var parties: /^([\d:h.]+(?: [AP]M)?)(?:\s*·\s*|\s{2,}|\s+)?(.*)$/i.exec(widget.affichage.trim()) ?? ["", widget.affichage.trim(), ""]
    spacing: 9
    Text {
        id: grande
        text: heure.parties[1]; textFormat: Text.PlainText
        color: Svg.lisible(PetalePanneaux.accent, PetalePanneaux.papier, PetalePanneaux.encre, 4.6); font.family: PetalePanneaux.mono; font.weight: Font.Bold; font.pixelSize: 15
    }
    Text {
        visible: text !== ""
        y: grande.baselineOffset - baselineOffset
        text: heure.parties[2]; textFormat: Text.PlainText
        color: heure.widget.barre.premierPlan; font.family: PetalePanneaux.mono; font.weight: Font.Medium; font.pixelSize: 13
    }
}
