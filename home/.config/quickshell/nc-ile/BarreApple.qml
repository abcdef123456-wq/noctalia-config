// Barre du thème Apple, une pastille : rien que l'écriture de la barre des menus. La capsule n'est là que si la personne en remet.
import QtQuick

Rectangle {
    required property var pastille
    readonly property string police: PetalePanneaux.corps
    readonly property int tailleTexte: 13
    color: pastille.capsule ? pastille.fondCapsule : "transparent"
    radius: pastille.groupe?.radius ?? pastille.widget.capsule_radius ?? pastille.barre.capsule_radius ?? 6
    border.width: pastille.capsule ? pastille.epaisseurBordure : 0; border.color: pastille.bordure
}
