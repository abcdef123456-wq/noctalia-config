// Barre du thème Solarized clair, la date : les nombres ressortent, comme dans du code coloré.
import QtQuick

Row {
    id: date
    required property var widget
    Repeater {
        model: date.widget.affichage.split(/(\d+)/)       // les nombres tombent aux rangs impairs
        Text {
            required property string modelData
            required property int index
            text: modelData; textFormat: Text.PlainText
            color: index % 2 ? PetalePanneaux.accent : date.widget.barre.premierPlan
            font.family: PetalePanneaux.mono; font.pixelSize: date.widget.barre.tailleTexte; font.weight: index % 2 ? Font.Bold : Font.DemiBold; font.features: ({ "liga": 0, "calt": 0 })
        }
    }
}
