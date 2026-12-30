// Barre du thème Noctalia, les bureaux : le petit disque de l'île est la lune. Pleine sur le bureau affiché, éteinte là où il y a des
// fenêtres, nouvelle (un simple cercle) sur un bureau vide. Elle glisse seule (x), avec son halo et sa propre copie des numéros.
// Les réglages du widget restent suivis : couleurs, style, numéros, taille.
import QtQuick
import Quickshell
import "ImageSvg.js" as Svg
import "WidgetBarreFenetres.js" as Fenetres

Item {
    id: ciel
    required property var bureaux
    readonly property var barre: bureaux.barre
    readonly property var reglages: bureaux.options
    readonly property var liste: bureaux.bureaux
    readonly property int affiche: liste.findIndex(b => bureaux.actif(b))
    readonly property bool nue: bureaux.style === "minimal"          // des numéros seuls
    readonly property bool repere: bureaux.style === "focus_hint"    // des points, et l'appli du bureau affiché
    readonly property int disque: Math.round(bureaux.epaisseur * 1.34)
    readonly property int ecart: 5 + (reglages.separator ? Math.ceil(mesure.advanceWidth(reglages.separator)) + 4 : 0)        // entre deux lunes
    readonly property int pas: repere ? 8 + ecart : ecart - 5 + Math.max(disque + 5, ...liste.map(b => Math.ceil(mesure.advanceWidth(bureaux.nom(b))) + 10))
    readonly property int large: repere ? (appli ? disque + 4 : 0) + (reglages.show_labels === false ? appli ? 2 : disque : Math.max(disque, Math.ceil(mesure.advanceWidth("0")) + 8)) : pas - ecart
    readonly property int plus: repere ? large + 1 - 8 : 0         // la place prise en plus par le bureau affiché
    readonly property string appli: repere && reglages.show_icons !== false && affiche >= 0 && liste[affiche].toplevels.values.length
        ? Fenetres.classe(liste[affiche].toplevels.values.find(t => t.activated) ?? liste[affiche].toplevels.values[0]) : ""
    readonly property real finesse: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property color lune: barre.teinte(reglages.focused_color || "primary", Couleurs.accent)
    readonly property color surLune: Couleurs.texteSur(lune)
    implicitWidth: Math.max(0, liste.length * pas + plus - ecart + 4); implicitHeight: disque
    FontMetrics { id: mesure; font.family: ciel.barre.police; font.weight: Font.DemiBold; font.pixelSize: ciel.barre.tailleTexte }

    function teinteDe(b) {
        return b.urgent ? barre.teinte(reglages.urgent_color || "error", Couleurs.rouge)
            : bureaux.occupe(b) ? barre.teinte(reglages.occupied_color || "secondary", barre.premierPlan) : barre.teinte(reglages.empty_color || "outline", Couleurs.texteSec)
    }
    function ecrit(ton) {                    // sa couleur, foncée ou éclaircie juste assez pour se lire sur la capsule
        const fond = barre.fondClip
        return fond.a < .5 ? ton : Svg.lisible(ton, nue ? fond : Svg.mel(ton, .16, fond), barre.premierPlan, 4.5)
    }
    component Disque: Image {                // un peu plus clair en haut à gauche, comme celui de la notification ; un pixel libre autour
        required property color teinte
        readonly property string ton: Svg.mel(teinte, 1, "#000000")
        anchors.centerIn: parent
        width: ciel.large + 2; height: ciel.disque + 2
        sourceSize: Qt.size(Math.round(2 * width * ciel.finesse), Math.round(2 * height * ciel.finesse))        // deux fois plus fine : nette même entre deux pixels
        source: Svg.image(width, height, `<radialGradient id="d" cx=".32" cy=".24" r=".9"><stop stop-color="${Svg.mel(ton, .74, "#ffffff")}"/><stop offset=".55" stop-color="${ton}"/><stop offset="1" stop-color="${Svg.mel(ton, .9, "#000000")}"/></radialGradient>`
            + `<rect x="1" y="1" width="${width - 2}" height="${height - 2}" rx="${height / 2 - 1}" fill="url(#d)"/>`)
    }

    Repeater {
        model: ciel.liste
        Item {
            id: phase
            required property var modelData
            required property int index
            readonly property bool choisi: index === ciel.affiche
            readonly property bool nomme: ciel.bureaux.montreNom(modelData)
            readonly property bool survole: zone.containsMouse && ciel.reglages.change_color_on_hover !== false
            readonly property color ton: ciel.nue && choisi && !modelData.urgent ? ciel.lune : survole ? Couleurs.accentClair : ciel.teinteDe(modelData)
            x: index * ciel.pas + (index > ciel.affiche && ciel.affiche >= 0 ? ciel.plus : 0); width: ciel.pas - ciel.ecart + 5 + (choisi ? ciel.plus : 0); height: ciel.disque
            Rectangle {                      // la lune éteinte, ou nouvelle
                readonly property int d: phase.nomme && !ciel.repere ? ciel.disque : 7
                visible: !ciel.nue && !phase.choisi && !phase.modelData.urgent || !phase.nomme && !phase.choisi
                anchors.centerIn: parent; anchors.horizontalCenterOffset: -.5
                width: phase.nomme && !ciel.repere ? ciel.large : d; height: d; radius: d / 2
                color: phase.nomme || ciel.repere && ciel.bureaux.occupe(phase.modelData) || phase.modelData.urgent ? Qt.alpha(phase.ton, phase.nomme ? .16 : .9) : "transparent"
                border.width: phase.nomme ? 0 : 1.3; border.color: phase.ton
            }
            Disque { visible: phase.modelData.urgent && phase.nomme && !ciel.nue; anchors.horizontalCenterOffset: -.5; teinte: phase.ton }
            Text {
                visible: phase.nomme && !ciel.repere
                anchors.centerIn: parent; anchors.horizontalCenterOffset: -.5; anchors.alignWhenCentered: false
                text: ciel.bureaux.nom(phase.modelData); textFormat: Text.PlainText
                font: mesure.font; color: phase.modelData.urgent && !ciel.nue ? Couleurs.texteSur(phase.ton) : ciel.ecrit(phase.ton)
            }
            Text {
                visible: !!ciel.reglages.separator && phase.index + 1 < ciel.liste.length
                x: parent.width - 2; width: ciel.ecart; height: parent.height; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                text: ciel.reglages.separator || ""; textFormat: Text.PlainText
                font: mesure.font; color: ciel.barre.teinte(ciel.reglages.separator_color, ciel.barre.premierPlan)
            }
            BureauZone { id: zone; anchors.fill: parent; bureaux: ciel.bureaux; bureau: phase.modelData }
        }
    }
    Item {
        id: astre
        visible: ciel.affiche >= 0 && !ciel.nue
        x: Math.max(0, ciel.affiche) * ciel.pas + (ciel.repere ? 2.5 : 2); width: ciel.large; height: ciel.disque
        Behavior on x { enabled: ciel.bureaux.mouv.actif; NumberAnimation { duration: ciel.bureaux.mouv.dureeContour; easing.type: Easing.OutCubic } }
        Image {                              // le halo
            anchors.centerIn: parent; width: ciel.large + 20; height: ciel.disque + 11
            sourceSize: Qt.size(Math.round(width * ciel.finesse), Math.round(height * ciel.finesse))
            readonly property string ton: Svg.mel(ciel.lune, 1, "#000000")
            source: Svg.image(width, height, `<radialGradient id="h"><stop offset=".5" stop-color="${ton}" stop-opacity=".42"/><stop offset="1" stop-color="${ton}" stop-opacity="0"/></radialGradient><ellipse cx="${width / 2}" cy="${height / 2}" rx="${width / 2}" ry="${height / 2}" fill="url(#h)"/>`)
        }
        Disque { teinte: ciel.lune }
        Item {                               // les numéros qui se lisent dessus
            anchors.fill: parent; clip: true
            visible: !ciel.repere
            Item {
                x: -astre.x
                Repeater {
                    model: ciel.liste
                    Text {
                        required property var modelData
                        required property int index
                        x: index * ciel.pas; width: ciel.large + 4; height: ciel.disque
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                        visible: ciel.bureaux.montreNom(modelData)
                        text: ciel.bureaux.nom(modelData); textFormat: Text.PlainText
                        font: mesure.font; color: ciel.surLune
                    }
                }
            }
        }
        Row {
            visible: ciel.repere
            anchors.centerIn: parent; spacing: 4
            Image {
                visible: ciel.appli !== ""
                anchors.verticalCenter: parent.verticalCenter
                width: ciel.disque - 4; height: width; sourceSize: Qt.size(width * 2, width * 2); fillMode: Image.PreserveAspectFit
                source: ciel.appli ? Fenetres.icone(ciel.appli, Fenetres.application(ciel.appli)) : ""
            }
            Text {
                visible: ciel.reglages.show_labels !== false
                anchors.verticalCenter: parent.verticalCenter
                text: ciel.affiche >= 0 ? ciel.bureaux.nom(ciel.liste[ciel.affiche]) : ""; textFormat: Text.PlainText
                font: mesure.font; color: ciel.surLune
            }
        }
    }
}
