// Barre du thème Matrice, l'heure : les heures sur les minutes, en points (un point fait 2,5 px, comme les bureaux)
import QtQuick

Column {
    id: heure
    required property var widget
    readonly property string doto: Qt.fontFamilies().includes("NC Doto") ? "NC Doto" : Qt.fontFamilies().includes("Doto") ? "Doto" : ""
    readonly property bool points: doto !== "" && /^\d\d(\n\d\d)*$/.test(widget.affichage)       // un autre format reste en lettres
    Repeater {
        model: heure.widget.affichage.split("\n")
        Item {
            required property string modelData
            width: 34; height: heure.points ? 22.5 : lettres.implicitHeight
            Text {
                id: lettres
                anchors.centerIn: parent; anchors.horizontalCenterOffset: heure.points ? 1.25 : 0
                width: heure.points ? implicitWidth : 34
                horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
                text: parent.modelData; textFormat: Text.PlainText; color: heure.widget.barre.premierPlan
                font.family: heure.points ? heure.doto : heure.widget.barre.police; font.pixelSize: heure.points ? 25 : heure.widget.barre.tailleTexte
                font.weight: !heure.points ? Font.DemiBold : heure.doto === "NC Doto" ? Font.Normal : Font.Black
            }
        }
    }
}
