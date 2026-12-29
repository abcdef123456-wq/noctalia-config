// Le bouton ⚙ de l'île ouverte (en bas à droite, sous les points de page) : ouvre la fenêtre des réglages sur la section de la
// page affichée (`vue`), et ferme l'île. Les pages sans section à elles (santé, presse-papiers, résumé, concentration…)
// ouvrent « Île », où se trouvent leurs réglages.
import QtQuick

BoutonReglages {
    id: bouton
    property string vue: ""
    readonly property var sections: ({
        sante: "Île", claude: "Agents IA (coucou)", assistant: "Agents IA (coucou)", notifications: "Notifications", terminal: "Terminal"
    })
    objectName: "nc-ile-reglages"
    taille: 26
    opacity: zoneSurvol.hovered ? 1 : 0.7
    section: sections[vue] || "Île"
    aide: Reglages.t("Réglages de cette page", "Settings for this page")
    HoverHandler { id: zoneSurvol }
}
