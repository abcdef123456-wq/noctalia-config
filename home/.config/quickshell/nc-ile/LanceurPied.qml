// Pied du lanceur (Recherche.qml) : filet, aide clavier à gauche, nombre de résultats à droite
import QtQuick

Item {
    id: p
    property int total: 0
    property bool atlas: false
    property int marge: 18
    readonly property color encre: atlas ? PetalePanneaux.paletteLanceur.secondaire : Couleurs.texteSec
    readonly property string corps: atlas ? PetalePanneaux.corps : Couleurs.police
    height: atlas ? 28 : 41
    Rectangle { x: p.marge; width: p.width - 2 * x; height: 1
                color: p.atlas ? PetalePanneaux.paletteLanceur.filet : Qt.alpha(Couleurs.voile, 0.16) }
    Row {
        x: p.marge + 2; y: p.atlas ? 7 : 13; spacing: 6
        Ico { anchors.verticalCenter: parent.verticalCenter; nom: "unfold_more"; taille: p.atlas ? 12 : 14; color: p.encre }
        Texte { anchors.verticalCenter: parent.verticalCenter
                text: p.atlas ? Reglages.t("Naviguer  ·  Tab : onglets", "Navigate  ·  Tab to switch")
                              : Reglages.t("Naviguer  ·  Tab Espace", "Navigate  ·  Tab Space")
                font.family: p.corps; font.pixelSize: p.atlas ? 10 : 11; color: p.encre }
    }
    Texte {
        objectName: "nc-lanceur-compteur"
        anchors.right: parent.right; anchors.rightMargin: p.marge + 2; y: p.atlas ? 7 : 13
        text: p.total + " " + (p.total > 1 ? Reglages.t("résultats", "results") : Reglages.t("résultat", "result"))
        font.family: p.corps; font.pixelSize: p.atlas ? 10 : 11; font.features: ({ "tnum": 1 }); color: p.encre
    }
}
