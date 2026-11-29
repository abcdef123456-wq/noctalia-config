// Une ligne du panneau VPN (Vpn.qml) : le nom de la connexion en texte brut, son type et son interface, et un bouton.
// Tunnel monté : un point vert et « Déconnecter ». Tunnel coupé : un clic sur la ligne connecte.
import QtQuick

Rectangle {
    id: ligne
    property string nom: ""
    property string detail: ""
    property bool monte: false
    property bool occupe: false                   // une action est en cours sur cette ligne
    signal clic()                                 // ligne cliquée (connecter) ou bouton (déconnecter)
    height: 44; radius: PetalePanneaux.angulaire ? 2 : PetalePanneaux.actif ? 12 : Couleurs.rayon(14, width, height)
    color: PetalePanneaux.actif ? (zone.containsMouse ? PetalePanneaux.rose : PetalePanneaux.papier)
         : zone.containsMouse ? Qt.alpha(Couleurs.accent, 0.2) : Qt.alpha(Couleurs.carte, 0.55)
    border.width: PetalePanneaux.actif ? 1 : 0
    border.color: PetalePanneaux.filet
    Behavior on color { enabled: !Reglages.sobre; ColorAnimation { duration: 120 } }
    opacity: occupe && !PetalePanneaux.actif ? 0.6 : 1

    Rectangle {
        id: point
        x: 14; anchors.verticalCenter: parent.verticalCenter
        width: 9; height: 9; radius: PetalePanneaux.angulaire ? 2 : Couleurs.rayon(5, width, height)
        color: PetalePanneaux.actif ? (ligne.monte ? PetalePanneaux.vert : PetalePanneaux.secondaire)
             : ligne.monte ? Couleurs.vert : Couleurs.gris4
    }
    Column {
        anchors.left: point.right; anchors.leftMargin: 12
        anchors.right: bouton.visible ? bouton.left : parent.right; anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1
        Texte { width: parent.width; text: ligne.nom; font.pixelSize: 13; font.weight: Font.DemiBold
                color: PetalePanneaux.actif ? PetalePanneaux.encre : Couleurs.texte
                font.family: PetalePanneaux.actif ? PetalePanneaux.corps : Couleurs.police }
        Texte { width: parent.width; text: ligne.occupe ? Reglages.t("En cours…", "Working…") : ligne.detail; secondaire: true; font.pixelSize: 11
                color: PetalePanneaux.actif ? PetalePanneaux.secondaire : Couleurs.texteSec
                font.family: PetalePanneaux.actif ? PetalePanneaux.corps : Couleurs.police
                visible: text !== "" }
    }
    MouseArea { id: zone; anchors.fill: parent; hoverEnabled: true; enabled: !ligne.monte && !ligne.occupe; onClicked: ligne.clic() }
    Rectangle {
        id: bouton
        objectName: "nc-vpn-bouton"
        visible: ligne.monte
        anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
        width: libelle.implicitWidth + 24; height: 28; radius: PetalePanneaux.angulaire ? 2 : PetalePanneaux.actif ? height / 2 : Couleurs.rayon(14, width, height)
        color: PetalePanneaux.actif ? (zoneBouton.containsMouse ? PetalePanneaux.rose : PetalePanneaux.fondDoux)
             : zoneBouton.containsMouse ? Qt.alpha(Couleurs.rouge, 0.3) : Qt.alpha(Couleurs.gris3, 0.7)
        border.width: PetalePanneaux.actif ? 1 : 0
        border.color: PetalePanneaux.filet
        Behavior on color { enabled: !Reglages.sobre; ColorAnimation { duration: 120 } }
        Texte { id: libelle; anchors.centerIn: parent; text: Reglages.t("Déconnecter", "Disconnect"); font.pixelSize: 12
                color: PetalePanneaux.actif ? (ligne.occupe ? PetalePanneaux.secondaire : PetalePanneaux.danger) : Couleurs.texte
                font.family: PetalePanneaux.actif ? PetalePanneaux.corps : Couleurs.police }
        MouseArea { id: zoneBouton; anchors.fill: parent; hoverEnabled: true; enabled: !ligne.occupe; onClicked: ligne.clic() }
    }
}
