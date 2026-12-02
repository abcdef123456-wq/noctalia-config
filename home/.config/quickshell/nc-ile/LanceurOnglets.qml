// Onglets du lanceur (Recherche.qml) : Applis, Fichiers, Actions ; l'actif est souligné.
import QtQuick

Item {
    id: o
    property string espace: "applis"
    property var espaces: ["applis", "fichiers", "actions"]      // ceux qui existent (Fichiers coupé : pas d'onglet)
    property bool atlas: false
    property int marge: 18
    signal choisir(string nom)
    height: atlas ? 25 : 31
    readonly property QtObject paletteAtlas: PetalePanneaux.paletteLanceur
    readonly property var noms: [["applis", Reglages.t("Applis", "Apps")], ["fichiers", Reglages.t("Fichiers", "Files")],
                                 ["actions", Reglages.t("Actions", "Actions")]].filter(n => espaces.indexOf(n[0]) >= 0)

    Row {
        id: rangee
        x: o.marge + 2; y: o.atlas ? 3 : 5; spacing: o.atlas ? 17 : 19
        Repeater {
            model: o.noms
            Texte {
                required property var modelData
                readonly property bool actif: modelData[0] === o.espace
                objectName: "nc-lanceur-onglet-" + modelData[0]
                text: modelData[1]; font.pixelSize: o.atlas ? 11 : 13
                font.family: o.atlas ? PetalePanneaux.corps : Couleurs.police
                font.weight: actif ? Font.Bold : Font.Normal
                secondaire: !actif
                color: o.atlas ? (actif ? o.paletteAtlas.encre : o.paletteAtlas.secondaire)
                               : actif ? Couleurs.texte : Couleurs.texteSec
                MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: o.choisir(parent.modelData[0]) }
            }
        }
    }
    Rectangle { x: o.marge; y: o.height - 1; width: o.width - 2 * x; height: 1
                color: o.atlas ? o.paletteAtlas.filet : Qt.alpha(Couleurs.voile, 0.16) }
    Rectangle {
        id: trait
        readonly property Item cible: {
            for (let i = 0; i < rangee.children.length; i++)
                if (rangee.children[i].objectName === "nc-lanceur-onglet-" + o.espace) return rangee.children[i]
            return null
        }
        x: rangee.x + (cible ? cible.x : 0); y: o.height - height
        width: cible ? cible.width : 0; height: o.atlas ? 1 : 2
        radius: o.atlas ? 0 : Couleurs.rayon(1, width, height)
        color: o.atlas ? o.paletteAtlas.accent : Couleurs.texte
        Behavior on x { enabled: !Reglages.sobre; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Behavior on width { enabled: !Reglages.sobre; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
    }
}
