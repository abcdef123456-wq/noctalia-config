import QtQuick

Item {
    id: pastille
    required property var modele
    required property var barre
    required property var definitions
    required property var ecran
    required property string police
    required property var teinte
    property point origine: Qt.point(0, 0)
    property real limiteLargeur: 0
    property real largeurClip: 0
    property color fondClip: "transparent"
    property bool compact: false
    // Place dans la barre, pour le dessin du thème : son côté (start, center, end) et son rang dans le Repeater de ce côté
    property string cote: "start"
    property int rang: 0
    property var rangee: null
    readonly property string nom: groupe?.id ?? modele.membres[0]
    readonly property bool premier: !voisine(-1)
    readonly property bool dernier: !voisine(1)
    readonly property bool vertical: barre.position === "left" || barre.position === "right"
    readonly property var groupe: modele.groupe
    readonly property var widget: groupe ? ({}) : (definitions[modele.membres[0]] || {})
    readonly property bool capsule: !!groupe || (widget.capsule ?? barre.capsule ?? false)
    readonly property color fondCapsule: Qt.alpha(teinte(groupe ? (groupe.fill ?? barre.capsule_fill ?? "surface_container")
                          : (widget.capsule_fill ?? barre.capsule_fill ?? "surface_container"), Couleurs.carte),
                        groupe?.opacity ?? widget.capsule_opacity ?? barre.capsule_opacity ?? 1)
    readonly property color encre: teinte(groupe?.foreground ?? widget.capsule_foreground ?? barre.capsule_foreground ?? barre.color ?? "on_surface", Couleurs.texte)
    readonly property var cleBordure: groupe?.border ?? widget.capsule_border ?? barre.capsule_border
    readonly property color bordure: teinte(cleBordure, "transparent")
    readonly property real epaisseurBordure: cleBordure ? (groupe?.border_width ?? widget.capsule_border_width ?? barre.capsule_border_width ?? 1) : 0
    readonly property real espacement: groupe ? (groupe.spacing ?? Math.min(barre.widget_spacing ?? 6, 7))
                                              : (barre.widget_spacing ?? 6)
    readonly property real padding: capsule ? (groupe?.padding ?? widget.capsule_padding ?? barre.capsule_padding ?? 8) : 0
    // Ce que le dessin du thème ajoute au début et à la fin (un biseau, une couture…)
    readonly property real margeDebut: dessin.item?.margeDebut ?? 0
    readonly property real margeFin: dessin.item?.margeFin ?? 0
    readonly property real marges: padding * 2 + margeDebut + margeFin
    readonly property int remplis: {       // widgets qui montrent quelque chose
        repeater.revision
        let n = 0
        for (let i = 0; i < repeater.count; ++i) if (repeater.itemAt(i)?.affiche) ++n
        return n
    }
    readonly property real epaisseur: Math.round((barre.thickness ?? 34) * (capsule ? (barre.capsule_thickness ?? 0.76) : 1))
    readonly property var mesure: {
        repeater.revision
        let longueur = 0
        let travers = 0
        let n = 0
        for (let i = 0; i < repeater.count; ++i) {
            const w = repeater.itemAt(i)
            if (!w || w.implicitWidth <= 0 || w.implicitHeight <= 0) continue
            longueur += vertical ? w.implicitHeight : w.implicitWidth
            travers = Math.max(travers, vertical ? w.implicitWidth : w.implicitHeight)
            ++n
        }
        return n ? Qt.size(longueur + espacement * (n - 1) + marges, Math.max(travers, epaisseur)) : Qt.size(0, 0)
    }
    implicitWidth: vertical ? mesure.height : mesure.width
    implicitHeight: vertical ? mesure.width : mesure.height
    width: implicitWidth
    height: implicitHeight
    visible: implicitWidth > 0

    function voisine(pas) {                // une pastille qui montre quelque chose, plus loin du même côté
        rangee?.revision
        for (let i = rang + pas; i >= 0 && i < (rangee?.count ?? 0); i += pas) if (rangee.itemAt(i)?.remplis > 0) return true
        return false
    }

    DessinBarre {
        id: dessin
        genre: pastille.vertical !== PetalePanneaux.matrice ? "" : "Barre"
        donnees: ({ pastille: pastille })
        width: fondCommun.width; height: pastille.height
    }
    Rectangle {
        id: fondCommun
        x: 0; y: 0
        width: pastille.largeurClip > 0 && !pastille.vertical ? Math.min(pastille.width, pastille.largeurClip) : pastille.width
        height: pastille.height
        visible: pastille.capsule && !dessin.fichier
        radius: pastille.groupe?.radius ?? pastille.widget.capsule_radius ?? pastille.barre.capsule_radius
                ?? Math.min(width, height) / 2
        color: pastille.fondCapsule
        border.color: pastille.bordure
        border.width: pastille.epaisseurBordure
    }
    Grid {
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: (pastille.margeDebut - pastille.margeFin) / 2
        columns: pastille.vertical ? 1 : Math.max(1, dessin.fichier ? pastille.remplis : repeater.count)    // un Grid compte aussi l'espace des colonnes vides
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
        spacing: pastille.espacement
        Repeater {
            id: repeater
            property int revision: 0
            onItemAdded: revision++
            onItemRemoved: revision++
            model: pastille.modele.membres
            delegate: WidgetBarre {
                required property string modelData
                nom: modelData
                definition: pastille.definitions[nom] || ({})
                ecran: pastille.ecran
                vertical: pastille.vertical
                position: pastille.barre.position ?? "top"
                origine: pastille.origine
                resoudreTeinte: pastille.teinte
                premierPlan: pastille.teinte(definition.color ?? pastille.groupe?.foreground ?? definition.capsule_foreground
                                             ?? pastille.barre.capsule_foreground ?? pastille.barre.color ?? "on_surface", Couleurs.texte)
                tailleTexte: Math.round((dessin.item?.tailleTexte ?? 12) * (definition.font_scale ?? pastille.barre.font_scale ?? 1))
                graisse: definition.font_weight ?? pastille.barre.font_weight ?? 400
                police: definition.font_family ?? pastille.barre.font_family ?? dessin.item?.police ?? pastille.police
                limiteLargeur: pastille.limiteLargeur > 0 ? Math.max(48, pastille.limiteLargeur - pastille.marges) : 0
                largeurClip: pastille.largeurClip > 0 && !pastille.vertical ? Math.max(0, pastille.largeurClip - pastille.marges) : 0
                fondClip: pastille.capsule ? pastille.fondCapsule : pastille.fondClip
                compact: pastille.compact
                width: implicitWidth
                height: implicitHeight
            }
        }
    }
}
