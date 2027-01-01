// Barre du thème Apple, les bureaux : des numéros, et une pilule pleine sur celui qu'on voit. Elle glisse seule (x) et emporte son
// numéro : il n'est écrit que dedans, sinon il se verrait à côté d'elle le temps qu'elle arrive. La largeur suit du même mouvement :
// un bureau vide disparaît dès qu'on le quitte, et la pilule sortirait du verre.
import QtQuick

Item {
    id: rangee
    required property var bureaux
    readonly property var barre: bureaux.barre
    readonly property var liste: bureaux.bureaux
    readonly property int affiche: liste.findIndex(b => bureaux.actif(b))
    readonly property color encre: barre.premierPlan
    readonly property int large: Math.max(24, ...liste.map(b => Math.ceil(mesure.advanceWidth(bureaux.nom(b))) + 12))
    readonly property int pas: large + 2
    property real longueur: Math.max(0, liste.length * pas - 2)
    implicitWidth: Math.round(longueur); implicitHeight: 18
    Behavior on longueur { enabled: rangee.bureaux.mouv.actif; Glisse {} }
    FontMetrics { id: mesure; font.family: rangee.barre.police; font.weight: Font.DemiBold; font.pixelSize: rangee.barre.tailleTexte - 1 }

    component Glisse: NumberAnimation { duration: rangee.bureaux.mouv.dureeContour; easing.type: Easing.OutCubic }
    component Pilule: Rectangle { width: rangee.large; height: 18; radius: 9 }
    component Numero: Text {
        required property var bureau
        width: rangee.large; height: 18
        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
        text: bureau && rangee.bureaux.montreNom(bureau) ? rangee.bureaux.nom(bureau) : ""; textFormat: Text.PlainText
        font: mesure.font
    }
    Repeater {
        model: rangee.liste
        Item {
            id: place
            required property var modelData
            required property int index
            readonly property color alerte: rangee.barre.teinte(rangee.bureaux.options.urgent_color || "error", Couleurs.rouge)
            x: index * rangee.pas; width: rangee.large; height: 18
            Pilule { visible: place.modelData.urgent; color: place.alerte }
            Numero {
                id: numero
                bureau: place.modelData
                visible: place.index !== rangee.affiche
                color: place.modelData.urgent ? Couleurs.texteSur(place.alerte) : Qt.alpha(rangee.encre, rangee.bureaux.occupe(place.modelData) || zone.containsMouse ? 1 : .72)
            }
            Rectangle {                    // numéros masqués : un point
                visible: numero.visible && numero.text === ""
                anchors.centerIn: parent; width: 5; height: 5; radius: 2.5; color: numero.color
            }
            BureauZone { id: zone; x: -1; width: rangee.pas; height: parent.height; bureaux: rangee.bureaux; bureau: place.modelData }
        }
    }
    Pilule {
        objectName: "nc-apple-pilule"
        visible: rangee.affiche >= 0
        x: Math.max(0, rangee.affiche) * rangee.pas
        color: rangee.encre
        Behavior on x { enabled: rangee.bureaux.mouv.actif; Glisse {} }
        Numero { bureau: rangee.liste[rangee.affiche] ?? null; color: Couleurs.texteSur(rangee.encre) }
    }
}
