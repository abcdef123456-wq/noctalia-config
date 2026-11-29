import QtQuick

Rectangle {
    default property alias contenuCarte: colonne.data
    property int marge: 18
    property alias spacing: colonne.spacing
    implicitHeight: colonne.implicitHeight + marge * 2
    height: implicitHeight
    radius: PetalePanneaux.angulaire ? 2 : Couleurs.rayon(24, width, height)
    color: PetalePanneaux.actif ? PetalePanneaux.fondDoux : Qt.alpha(Couleurs.carte, Reglages.sobre ? 1 : 0.86)
    border.width: 1; border.color: PetalePanneaux.actif ? PetalePanneaux.filet : Qt.alpha(Couleurs.texte, 0.09)

    Column {
        id: colonne
        anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
        anchors.margins: parent.marge
        spacing: 12
    }
}
