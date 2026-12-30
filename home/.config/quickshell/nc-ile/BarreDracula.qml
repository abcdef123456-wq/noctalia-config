// Barre du thème Dracula, une pastille. Sur le mur, seule l'heure a un dessin à elle : la porte du château. Sur une barre
// flottante, chaque pastille est une pierre à l'arc de la pilule.
import QtQuick

Item {
    id: pierre
    required property var pastille
    PaletteDracula { id: c }
    readonly property string police: c.texte
    readonly property int tailleTexte: 15
    readonly property bool seule: !(pastille.barre.background_opacity > 0)
    readonly property bool porte: pastille.nom === "t-heure" || pastille.nom === "clock"
    readonly property real margeDebut: seule ? 12 : porte ? 14 : 0
    readonly property real margeFin: margeDebut

    OgiveDracula {
        visible: pierre.seule
        x: .5; y: .5; width: parent.width - 1; height: parent.height - 1
        fond: c.papier; trait: c.filet
    }
    OgiveDracula {
        visible: pierre.porte && !pierre.seule
        y: pierre.pastille.barre.position === "top" ? 5 : 8
        width: parent.width; height: parent.height - 11.5; epaule: 8
        fond: c.velours; trait: c.filet
    }
}
