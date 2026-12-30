// Barre du thème Papier, une pastille : écrite à même la feuille (FondBarrePapier.qml), un filet entre elles ; après les bureaux, le
// double filet rouge des fiches du lanceur. Sur une barre flottante, chaque pastille est une fiche.
import QtQuick
import "ImageSvg.js" as Svg

Item {
    id: fiche
    required property var pastille
    PalettePapier { id: c }
    readonly property string police: c.police
    readonly property int tailleTexte: 13
    readonly property bool seule: !(pastille.barre.background_opacity > 0)
    readonly property real ecart: pastille.barre.widget_spacing ?? 8
    Rectangle { visible: fiche.seule; anchors.fill: parent; color: PetalePanneaux.papier; border.width: 1; border.color: c.trait }
    // La zone de notification : une étiquette imprimée à l'encre. Ses icônes viennent des applications, presque toujours claires.
    Rectangle { visible: fiche.pastille.nom === "plateau"; anchors.fill: parent; anchors.margins: 5; color: c.sombre ? Svg.mel(PetalePanneaux.encre, .22, PetalePanneaux.papier) : PetalePanneaux.encre }
    component Filet: Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 1; height: 22 }
    Filet { visible: !fiche.seule && fiche.pastille.cote === "end" && !fiche.pastille.premier && fiche.pastille.nom !== "jour"; x: -fiche.ecart / 2; color: PetalePanneaux.filet }
    Filet { visible: !fiche.seule && fiche.pastille.cote === "start" && !fiche.pastille.premier; x: -fiche.ecart / 2 - 2; color: c.rouge }
    Filet { visible: !fiche.seule && fiche.pastille.cote === "start" && !fiche.pastille.premier; x: -fiche.ecart / 2 + 1; color: c.rouge }
}
