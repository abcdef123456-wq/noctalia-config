// Barre du thème Apple, les bureaux : des petits écrans, comme la rangée des bureaux en haut de Mission Control. Celui qu'on voit est
// plein et glisse seul (x), avec sa propre copie des numéros ; un écran occupé a son cadre ; un vide, seulement son numéro.
import QtQuick

Item {
    id: rangee
    required property var bureaux
    readonly property var barre: bureaux.barre
    readonly property var liste: bureaux.bureaux
    readonly property int affiche: liste.findIndex(b => bureaux.actif(b))
    readonly property color encre: barre.premierPlan
    readonly property int large: Math.max(20, ...liste.map(b => Math.ceil(mesure.advanceWidth(bureaux.nom(b))) + 6))
    readonly property int pas: large + 4
    implicitWidth: Math.max(0, liste.length * pas - 4); implicitHeight: 17
    FontMetrics { id: mesure; font.family: rangee.barre.police; font.weight: Font.DemiBold; font.pixelSize: rangee.barre.tailleTexte - 1 }

    component Ecran: Rectangle { width: rangee.large; height: 17; radius: 5; antialiasing: true }
    component Numero: Text {
        required property var modelData
        required property int index
        x: index * rangee.pas; width: rangee.large; height: 17
        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
        text: rangee.bureaux.montreNom(modelData) ? rangee.bureaux.nom(modelData) : ""; textFormat: Text.PlainText
        font: mesure.font
    }
    Repeater {
        model: rangee.liste
        Numero {
            id: ecran
            readonly property bool occupe: rangee.bureaux.occupe(modelData)
            readonly property color alerte: rangee.barre.teinte(rangee.bureaux.options.urgent_color || "error", Couleurs.rouge)
            color: modelData.urgent ? Couleurs.texteSur(alerte) : Qt.alpha(rangee.encre, occupe || zone.containsMouse ? 1 : .74)
            Ecran {
                z: -1
                visible: ecran.occupe || ecran.modelData.urgent
                color: ecran.modelData.urgent ? ecran.alerte : Qt.alpha(rangee.encre, .08)
                border.width: ecran.modelData.urgent ? 0 : 1; border.color: Qt.alpha(rangee.encre, .42)
            }
            BureauZone { id: zone; x: -2; width: rangee.pas; height: parent.height; bureaux: rangee.bureaux; bureau: ecran.modelData }
        }
    }
    Ecran {
        id: plein
        visible: rangee.affiche >= 0
        x: Math.max(0, rangee.affiche) * rangee.pas; clip: true
        color: rangee.encre
        Behavior on x { enabled: rangee.bureaux.mouv.actif; NumberAnimation { duration: rangee.bureaux.mouv.dureeContour; easing.type: Easing.OutCubic } }
        Item {
            x: -plein.x
            Repeater { model: rangee.liste; Numero { color: Couleurs.texteSur(rangee.encre) } }
        }
    }
}
