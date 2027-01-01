// L'île devant une fenêtre en plein écran : l'heure et la batterie, contre le bord de l'écran (Ile.qml). Quand l'appli s'est mise
// elle-même en plein écran (vidéo, jeu), plus rien, sauf le point de la caméra, du micro ou du partage d'écran.
import QtQuick

Rectangle {
    id: petite
    objectName: "nc-ile-petite"
    property bool effacee: false
    readonly property bool partage: Etat.enregistre || Partage.indicateur
    readonly property bool temoin: partage || Etat.cameraActive || Etat.microActif
    readonly property color encre: PetalePanneaux.actif ? PetalePanneaux.encre : Couleurs.texte
    implicitWidth: rangee.implicitWidth + (effacee ? 0 : 20); implicitHeight: 20
    radius: PetalePanneaux.angulaire ? 3 : Couleurs.rayon(10, width, height)
    color: effacee ? "transparent" : Qt.alpha(PetalePanneaux.actif ? PetalePanneaux.papier : Couleurs.fond, .92)
    border.width: effacee ? 0 : 1; border.color: Qt.alpha(encre, .14)

    component Mot: Text {
        visible: !petite.effacee
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        color: petite.encre
        font.family: PetalePanneaux.actif ? PetalePanneaux.corps : Couleurs.police; font.pixelSize: 12; font.features: ({ "tnum": 1 })
    }
    Row {
        id: rangee
        anchors.centerIn: parent
        height: parent.height; spacing: 7
        Rectangle {
            visible: petite.temoin
            anchors.verticalCenter: parent.verticalCenter
            width: 7; height: 7; radius: 3.5
            color: petite.partage ? Couleurs.rouge : Etat.cameraActive ? Couleurs.vert : Couleurs.orange
        }
        Mot { text: Etat.heure; font.weight: Font.DemiBold }
        Mot {
            visible: !petite.effacee && Etat.aBatterie
            text: Etat.pourcent + Reglages.t(" %", "%")
            color: Etat.branche || Etat.pourcent > 20 ? Qt.alpha(petite.encre, .8) : PetalePanneaux.actif ? PetalePanneaux.danger : Couleurs.rouge
        }
    }
}
