// Barre du thème Gruvbox, une pastille : rien sur le cadran, qui porte déjà tout (FondBarreGruvbox.qml). Sur une barre flottante,
// chaque pastille est un petit cadran à elle.
import QtQuick

Item {
    id: poste
    required property var pastille
    PaletteGruvbox { id: c }
    readonly property string police: c.police
    readonly property int tailleTexte: 14
    readonly property bool seule: !(pastille.barre.background_opacity > 0)
    readonly property real margeDebut: seule && !pastille.capsule ? 10 : 0
    readonly property real margeFin: margeDebut
    Rectangle {
        visible: poste.seule
        anchors.fill: parent; radius: 4; color: c.cadran; border.width: 2; border.color: c.bois(.58)
    }
}
