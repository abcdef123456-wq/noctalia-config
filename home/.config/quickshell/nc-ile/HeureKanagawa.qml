// Barre du thème Kanagawa, la date (ou l'heure) : le cadre à double filet où Hokusai écrivait ses titres, comme la saisie du lanceur.
import QtQuick

Rectangle {
    id: cartouche
    required property var widget
    readonly property color encre: widget.barre.premierPlan
    PaletteKanagawa { id: c }
    implicitWidth: Math.ceil(titre.implicitWidth) + 20; implicitHeight: 24
    color: PetalePanneaux.papier; border.width: 1.2; border.color: encre
    Rectangle { anchors.fill: parent; anchors.margins: 2.6; color: "transparent"; border.width: .8; border.color: cartouche.encre }
    Text {
        id: titre
        anchors.centerIn: parent
        text: cartouche.widget.affichage.trim(); textFormat: Text.PlainText
        color: cartouche.encre; font.family: c.police; font.weight: Font.DemiBold; font.pixelSize: 14
    }
}
