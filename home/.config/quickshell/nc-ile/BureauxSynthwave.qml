// Barre du thème Synthwave, les bureaux : les feux arrière, un verre par bureau. Éteint : vide ; en veilleuse : des fenêtres ;
// ambre comme un clignotant : il t'appelle. Le feu allumé du bureau affiché glisse d'un verre à l'autre.
import QtQuick

Item {
    id: feux
    required property var bureaux
    readonly property var liste: bureaux.bureaux
    readonly property int affiche: liste.findIndex(b => bureaux.actif(b))
    readonly property int pas: 27
    implicitWidth: liste.length * pas - 2; implicitHeight: 19

    PaletteSynthwave { id: c }
    readonly property color plein: c.accent
    readonly property color veille: c.melange(c.accent, .34, c.vitre)
    readonly property color eteint: c.melange(c.accent, .12, c.vitre)

    component Verre: Item {                  // un feu : le verre, ses stries, le numéro
        id: verre
        property var bureau
        property color teinte
        width: feux.pas - 2; height: feux.height
        Rectangle { anchors.fill: parent; radius: 3; color: verre.teinte }
        Row {
            x: 4; spacing: 3; opacity: .16
            Repeater { model: 5; Rectangle { width: 1; height: verre.height; color: c.ombre } }
        }
        Text {
            visible: !!verre.bureau && feux.bureaux.montreNom(verre.bureau)
            anchors.fill: parent; anchors.margins: 2
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            text: verre.bureau ? feux.bureaux.nom(verre.bureau) : ""; textFormat: Text.PlainText
            fontSizeMode: Text.HorizontalFit; minimumPixelSize: 8
            font.family: feux.bureaux.barre.police; font.pixelSize: 13; font.weight: Font.Bold
            color: c.dessus(verre.teinte)
        }
    }

    Repeater {
        model: feux.liste
        Verre {
            id: verreFixe
            required property var modelData
            required property int index
            x: index * feux.pas
            bureau: index === feux.affiche ? null : modelData      // son numéro est sur le feu allumé, et part avec lui
            teinte: modelData.urgent ? c.phare : feux.bureaux.occupe(modelData) ? feux.veille : feux.eteint
            Rectangle {
                anchors.fill: parent; radius: 3; color: "white"; opacity: .16
                visible: zoneFeu.containsMouse && feux.bureaux.options.change_color_on_hover !== false
            }
            BureauZone { id: zoneFeu; anchors.fill: parent; bureaux: feux.bureaux; bureau: verreFixe.modelData }
        }
    }
    Verre {
        visible: feux.affiche >= 0
        property real glisse: Math.max(0, feux.affiche) * feux.pas
        // Un bureau vide disparaît dès qu'on le quitte : le repère reste dans la rangée
        x: Math.min(glisse, Math.max(0, feux.liste.length - 1) * feux.pas)
        bureau: feux.liste[feux.affiche] ?? null
        teinte: feux.plein
        Behavior on glisse { enabled: feux.bureaux.mouv.actif; NumberAnimation { duration: feux.bureaux.mouv.dureeContour; easing.type: Easing.OutCubic } }
        Rectangle { z: -1; x: -1.5; y: -1.5; width: parent.width + 3; height: parent.height + 3; radius: 4.5; color: Qt.alpha(c.accent, .45) }
    }
}
