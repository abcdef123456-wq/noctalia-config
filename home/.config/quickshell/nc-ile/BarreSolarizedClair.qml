// Barre du thème Solarized clair, une pastille : une page d'éditeur, comme l'île. Une page de couleur la porte en ombre nette ;
// le logo est dans la marge des numéros de ligne.
import QtQuick

Item {
    id: page
    required property var pastille
    readonly property string police: PetalePanneaux.mono
    readonly property int tailleTexte: 12
    readonly property bool marge: pastille.nom === "gauche"
    readonly property real logo: tailleTexte + 3            // tailleIcone de WidgetBarre.qml
    readonly property real margeDebut: marge ? 5.5 - pastille.padding : 0
    readonly property real margeFin: marge ? 4 - pastille.padding : 0
    readonly property bool couleur: pastille.epaisseurBordure > 0

    Rectangle { y: 2; width: parent.width; height: parent.height; radius: 3; color: page.couleur ? page.pastille.bordure : Qt.tint(PetalePanneaux.filet, Qt.alpha(PetalePanneaux.encre, .3)) }
    Rectangle { width: parent.width; height: parent.height; radius: 3; color: PetalePanneaux.papier; border.width: 1; border.color: PetalePanneaux.filet }
    Rectangle {
        visible: page.marge
        x: 1; y: 1; height: parent.height - 2; width: page.logo + 10; topLeftRadius: 2; bottomLeftRadius: 2
        color: PetalePanneaux.fondDoux
        Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: PetalePanneaux.filet; opacity: .6 }
    }
}
