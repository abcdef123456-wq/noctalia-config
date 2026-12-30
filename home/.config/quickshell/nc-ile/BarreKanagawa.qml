// Barre du thème Kanagawa, une pastille : rien que ses lettres, le ciel et la mer sont dans FondBarreKanagawa.qml. Sur une barre
// flottante, chaque pastille a le cadre en vaguelette de la pilule.
import QtQuick

Item {
    id: feuillet
    required property var pastille
    PaletteKanagawa { id: c }
    readonly property string police: c.police
    readonly property int tailleTexte: 14
    readonly property bool seule: !(pastille.barre.background_opacity > 0)
    readonly property real margeDebut: seule ? 10 : 0
    readonly property real margeFin: margeDebut
    CadreKanagawa { visible: feuillet.seule; anchors.fill: parent; variante: "estampe" }
}
