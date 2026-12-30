// Témoins à côté de l'heure, pour les pilules sans rangée d'outils : Cloud JARVIS associé et mode Concentration actif
import QtQuick

Row {
    id: temoins
    readonly property bool cloud: CloudEtat.actif && CloudEtat.associe
    readonly property bool presents: cloud || Modes.pastille
    objectName: "nc-ile-temoins"
    spacing: 4
    Ico {
        anchors.verticalCenter: parent.verticalCenter
        visible: temoins.cloud; taille: 13; width: taille; color: PetalePanneaux.accent
        nom: CloudEtat.envoie ? "cloud_upload" : "cloud"
        Accessible.name: CloudEtat.envoie ? Reglages.t("Cloud JARVIS : envoi en cours", "JARVIS Cloud: uploading") : "Cloud JARVIS"
    }
    Ico {
        anchors.verticalCenter: parent.verticalCenter
        visible: Modes.pastille; taille: 13; width: taille; color: PetalePanneaux.accent
        nom: Modes.actifIcone
        Accessible.name: Reglages.t("Mode Concentration actif", "Focus mode on")
    }
}
