// Barre du thème Dracula, les bureaux : une rangée de fenêtres en lancette. Un vitrail là où il y a des fenêtres ouvertes, la nuit
// ailleurs ; la lumière passe d'une fenêtre à l'autre et emporte le numéro du bureau affiché, qui n'est écrit que là.
import QtQuick

Item {
    id: mur
    required property var bureaux
    readonly property var barre: bureaux.barre
    readonly property var liste: bureaux.bureaux
    readonly property int affiche: liste.findIndex(b => bureaux.actif(b))
    readonly property int pas: Math.max(25, ...liste.map(b => Math.ceil(mesure.advanceWidth(bureaux.nom(b))) + 14))
    readonly property int pied: barre.position === "top" ? 1 : 3       // entre les créneaux et le socle du mur
    PaletteDracula { id: c }
    implicitWidth: liste.length * pas - 5; implicitHeight: 24
    FontMetrics { id: mesure; font.family: c.texte; font.weight: Font.DemiBold; font.pixelSize: 15 }

    // L'écriture sur un verre : la plus lisible des deux
    function sur(verre) {
        const lin = v => v <= .04045 ? v / 12.92 : Math.pow((v + .055) / 1.055, 2.4)
        const clarte = x => .2126 * lin(x.r) + .7152 * lin(x.g) + .0722 * lin(x.b) + .05
        const ecart = x => Math.max(clarte(x), clarte(verre)) / Math.min(clarte(x), clarte(verre))
        return ecart(c.papier) > ecart(c.encre) ? c.papier : c.encre
    }

    Repeater {
        model: mur.liste
        Item {
            id: cel
            required property var modelData
            required property int index
            readonly property bool survole: zone.containsMouse && mur.bureaux.options.change_color_on_hover !== false
            readonly property color verre: modelData.urgent ? c.danger : mur.bureaux.occupe(modelData) ? c.melange(c.accent, c.velours, .34) : c.velours
            x: index * mur.pas; y: mur.pied; width: mur.pas - 5; height: 22
            OgiveDracula {
                x: .75; y: .75; width: parent.width - 1.5; height: parent.height - 1.5
                lancette: true
                fond: cel.verre; trait: cel.survole ? c.encre : c.filet; epaisseur: 1.5
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter; anchors.baseline: parent.bottom; anchors.baselineOffset: -5
                visible: cel.index !== mur.affiche && mur.bureaux.montreNom(cel.modelData)
                text: mur.bureaux.nom(cel.modelData); textFormat: Text.PlainText
                font: mesure.font; color: mur.sur(cel.verre)
            }
            BureauZone { id: zone; anchors.fill: parent; bureaux: mur.bureaux; bureau: cel.modelData }
        }
    }
    Item {
        visible: mur.affiche >= 0
        property real glisse: Math.max(0, mur.affiche) * mur.pas
        // Un bureau vide disparaît dès qu'on le quitte : le repère reste dans la rangée
        x: Math.min(glisse, Math.max(0, mur.liste.length - 1) * mur.pas); y: mur.pied; width: mur.pas - 5; height: 22
        Behavior on glisse { enabled: mur.bureaux.mouv.actif; NumberAnimation { duration: mur.bureaux.mouv.dureeContour; easing.type: Easing.OutCubic } }
        OgiveDracula {
            x: .75; y: .75; width: parent.width - 1.5; height: parent.height - 1.5
            lancette: true
            fond: c.lueur; trait: c.lueur; epaisseur: 1.5
        }
        Text {
            y: 17 - baselineOffset; width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: mur.affiche >= 0 ? mur.bureaux.nom(mur.liste[mur.affiche]) : ""; textFormat: Text.PlainText
            font: mesure.font; color: mur.sur(c.lueur)
        }
    }
}
