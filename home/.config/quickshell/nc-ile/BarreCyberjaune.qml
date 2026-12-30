// Barre du thème Cyberjaune, une pastille : tôle hachurée pour les groupes « accueil » et « heure », couture oblique entre les autres.
// Le vantail lui-même (fond et filet) est dans FondBarreCyberjaune.qml ; sur une barre flottante, chaque pastille a le sien.
import QtQuick

Item {
    id: dessin
    required property var pastille
    readonly property string police: "NC Rajdhani"
    readonly property int tailleTexte: 14
    readonly property bool debut: pastille.cote !== "end"
    readonly property bool tole: pastille.nom === "accueil" || pastille.nom === "heure"
    readonly property bool seule: !(pastille.barre.background_opacity > 0)
    readonly property bool hachuree: tole && !seule
    // Hachures contre une tôle ; sinon un peu d'air contre le bord du vantail
    readonly property real margeDebut: hachuree && !debut ? 13 : !tole && (seule || debut && pastille.premier) ? 4 : 0
    readonly property real margeFin: hachuree && debut ? 13 : !tole && (seule || pastille.cote !== "start" && pastille.dernier) ? 4 : 0

    PlaqueCyberjaune {
        visible: dessin.tole || dessin.seule
        readonly property int trait2: dessin.tole ? 0 : 2
        x: (dessin.hachuree ? dessin.margeDebut : 0) + trait2 / 2; y: trait2 / 2
        width: dessin.width - (dessin.hachuree ? 13 : 0) - trait2; height: dessin.height - trait2
        bg: dessin.debut || dessin.seule ? 9 : 0; hd: dessin.debut && !dessin.seule ? 0 : 9
        fond: dessin.pastille.fondCapsule; trait: dessin.pastille.teinte("outline", Couleurs.gris4); epaisseur: trait2
    }
    Item {                                 // hachures à 45° contre la tôle, entre les deux filets du vantail
        visible: dessin.hachuree
        x: dessin.debut ? dessin.width - width : 0; y: 2
        width: 10; height: dessin.height - 4
        clip: true
        Repeater {
            model: 5
            Rectangle {
                required property int index
                anchors.centerIn: parent; anchors.verticalCenterOffset: (index - 2) * 10
                width: 24; height: 3.6; rotation: -45; antialiasing: true
                color: dessin.pastille.fondCapsule
            }
        }
    }
    Rectangle {
        visible: !dessin.tole && !dessin.seule && (dessin.debut ? !dessin.pastille.dernier : !dessin.pastille.premier)
        x: (dessin.debut ? dessin.width + espace / 2 : -espace / 2) - 1; anchors.verticalCenter: parent.verticalCenter
        readonly property real espace: dessin.pastille.barre.widget_spacing ?? 6
        width: 2; height: 16; rotation: 30; antialiasing: true
        color: dessin.pastille.teinte("outline", Couleurs.gris4)
    }
}
