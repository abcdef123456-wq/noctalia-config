// Barre du thème Brut, une pastille : rien de plus que la poutre qui la porte (FondBarreBrutaliste.qml). Sur une barre flottante,
// chaque pastille est un bloc à elle.
import QtQuick

Item {
    id: porte
    required property var pastille
    PaletteBrut { id: c }
    readonly property string police: c.gros
    readonly property int tailleTexte: 13
    readonly property bool seule: !(pastille.barre.background_opacity > 0)
    readonly property real margeDebut: seule && !pastille.capsule ? 10 : 0
    readonly property real margeFin: margeDebut
    Rectangle { visible: porte.seule; anchors.fill: parent; color: c.poutre; border.width: 2; border.color: c.beton(.46) }
}
