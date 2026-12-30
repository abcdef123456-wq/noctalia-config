// Dessin de la barre propre au thème (PetalePanneaux.barrePropre) : chargé seulement s'il existe, relâché au thème suivant.
// genre : Barre, FondBarre, Bureaux, Heure ou Batterie ; "" : aucun. donnees : la propriété requise du dessin.
import QtQuick

Loader {
    id: chargeur
    required property string genre
    required property var donnees
    readonly property string fichier: PetalePanneaux.barrePropre[genre] ?? ""
    function charger() { setSource(fichier, donnees) }
    onFichierChanged: charger()
    Component.onCompleted: if (fichier && status === Loader.Null) charger()
    onStatusChanged: if (status === Loader.Error) Qt.callLater(() => PetalePanneaux.enPanne = Couleurs.themeActif)    // pas en plein chargement
}
