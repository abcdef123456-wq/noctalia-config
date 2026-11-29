// Une ligne de la liste VPN (VpnListe.qml) : le nom du pays avec son drapeau, ou du profil ; à droite « fournisseur · protocole » en
// gris et un bouton « Connecter » (ou « Changer » quand un tunnel du même fournisseur est déjà monté). La ligne du pays déjà actif
// montre un point vert et « Connecté » à la place du bouton. Texte brut partout (Texte.qml).
import QtQuick

Rectangle {
    id: r
    property string nom: ""
    property string drapeau: ""
    property string detail: ""                    // « Mullvad · WireGuard »
    property bool actif: false
    property bool changer: false                  // « Changer » au lieu de « Connecter »
    property bool occupe: false
    signal clic()
    height: 46; radius: PetalePanneaux.angulaire ? 2 : PetalePanneaux.actif ? 12 : Couleurs.rayon(15, width, height)
    color: PetalePanneaux.actif ? (actif ? PetalePanneaux.sauge : zone.containsMouse ? PetalePanneaux.rose : PetalePanneaux.fondDoux)
         : zone.containsMouse && !actif ? Qt.alpha(Couleurs.accent, 0.16) : Qt.alpha(Couleurs.carte, actif ? 0.8 : 0.5)
    border.width: PetalePanneaux.actif || actif ? 1 : 0
    border.color: PetalePanneaux.actif ? (actif ? PetalePanneaux.vert : PetalePanneaux.filet) : Qt.alpha(Couleurs.vert, 0.5)
    Behavior on color { enabled: !Reglages.sobre; ColorAnimation { duration: 120 } }
    opacity: occupe && !PetalePanneaux.actif ? 0.6 : 1

    Rectangle {
        id: point
        x: 16; anchors.verticalCenter: parent.verticalCenter
        width: 9; height: 9; radius: PetalePanneaux.angulaire ? 2 : Couleurs.rayon(5, width, height)
        color: PetalePanneaux.actif ? (r.actif ? PetalePanneaux.vert : PetalePanneaux.secondaire)
             : r.actif ? Couleurs.vert : Qt.alpha(Couleurs.texteSec, 0.5)
    }
    Texte {
        id: nomTexte
        anchors.left: point.right; anchors.leftMargin: 12
        anchors.right: droite.left; anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        text: (r.drapeau !== "" ? r.drapeau + "  " : "") + r.nom
        font.pixelSize: 14; font.weight: Font.DemiBold
        color: PetalePanneaux.actif ? PetalePanneaux.encre : Couleurs.texte
        font.family: PetalePanneaux.actif ? PetalePanneaux.corps : Couleurs.police
    }
    Row {
        id: droite
        anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
        spacing: 12
        Texte { anchors.verticalCenter: parent.verticalCenter; text: r.detail; secondaire: true; font.pixelSize: 12
                color: PetalePanneaux.actif ? PetalePanneaux.secondaire : Couleurs.texteSec
                font.family: PetalePanneaux.actif ? PetalePanneaux.corps : Couleurs.police
                width: Math.min(implicitWidth, 220) }
        Rectangle {
            objectName: "nc-vpn-rangee-bouton"
            anchors.verticalCenter: parent.verticalCenter
            visible: !r.actif
            width: libelle.implicitWidth + 28; height: 30; radius: PetalePanneaux.angulaire ? 2 : PetalePanneaux.actif ? height / 2 : Couleurs.rayon(15, width, height)
            color: PetalePanneaux.actif ? (zone.containsMouse ? PetalePanneaux.fondDoux : PetalePanneaux.rose)
                 : zone.containsMouse ? Qt.alpha(Couleurs.accent, 0.35) : Qt.alpha(Couleurs.gris3, 0.7)
            border.width: PetalePanneaux.actif ? 1 : 0
            border.color: PetalePanneaux.filet
            Behavior on color { enabled: !Reglages.sobre; ColorAnimation { duration: 120 } }
            Texte { id: libelle; anchors.centerIn: parent; font.pixelSize: 12
                    color: PetalePanneaux.actif ? (r.occupe ? PetalePanneaux.secondaire : PetalePanneaux.accent) : Couleurs.texte
                    font.family: PetalePanneaux.actif ? PetalePanneaux.corps : Couleurs.police
                    text: r.occupe ? Reglages.t("En cours…", "Working…") : (r.changer ? Reglages.t("Changer", "Switch") : Reglages.t("Connecter", "Connect")) }
        }
        Texte { objectName: "nc-vpn-rangee-actif"; anchors.verticalCenter: parent.verticalCenter; visible: r.actif
                text: Reglages.t("Connecté", "Connected"); font.pixelSize: 12; font.weight: Font.DemiBold
                color: PetalePanneaux.actif ? PetalePanneaux.vert : Couleurs.vert
                font.family: PetalePanneaux.actif ? PetalePanneaux.corps : Couleurs.police }
    }
    MouseArea { id: zone; anchors.fill: parent; hoverEnabled: true; enabled: !r.actif && !r.occupe; onClicked: r.clic() }
}
