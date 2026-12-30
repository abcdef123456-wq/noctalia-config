// Ligne de résultat du lanceur : titre, sous-titre et aide à droite. La confirmation reste sur la ligne même.
// Dans l'atlas, un aplat sur toute la largeur remplace le cadre et le repère latéral.
import QtQuick

Rectangle {
    id: ligne
    required property var modelData
    required property int index
    property bool choisi: false
    property bool confirme: false
    property bool atlas: false
    property bool numerote: false
    readonly property QtObject paletteAtlas: PetalePanneaux.paletteLanceur
    readonly property bool selectionJaune: atlas && choisi && !confirme && (PetalePanneaux.cyberJaune || PetalePanneaux.brut)
    readonly property color encre: atlas ? (selectionJaune ? PetalePanneaux.surAccent : paletteAtlas.encre) : Couleurs.texte
    readonly property color secondaire: atlas ? (selectionJaune ? encre : paletteAtlas.secondaire) : Couleurs.texteSec
    readonly property color erreur: atlas ? paletteAtlas.danger : Couleurs.rouge
    readonly property string corps: atlas ? PetalePanneaux.corps : Couleurs.police
    readonly property bool supprimable: !!modelData.suppr
    signal survol(var point)              // position dans la fenêtre : la sélection ne suit que si la souris a bougé
    signal valider(bool nouveau)
    signal clicDroit()
    signal supprimer()
    radius: atlas ? (PetalePanneaux.apple ? 7 : PetalePanneaux.angulaire || PetalePanneaux.themePapier || PetalePanneaux.kanagawa ? 0 : 3) : Couleurs.rayon(8, width, height)
    color: confirme ? Qt.tint(atlas ? paletteAtlas.papier : Couleurs.fond, Qt.alpha(erreur, 0.14))
        : !choisi ? "transparent"
        : selectionJaune ? paletteAtlas.accent : atlas ? paletteAtlas.rose : Couleurs.gris2
    border.width: !atlas && choisi && !confirme ? 1 : 0
    border.color: Qt.alpha(Couleurs.accent, 0.48)
    Rectangle {
        visible: !ligne.atlas && ligne.choisi && !ligne.confirme
        x: 6; anchors.verticalCenter: parent.verticalCenter
        width: 2; height: 16; radius: Couleurs.rayon(1, width, height); color: Couleurs.texte
    }
    Item {
        id: ic
        x: ligne.atlas ? 7 : 13; anchors.verticalCenter: parent.verticalCenter
        width: ligne.atlas ? 20 : 26; height: width
        Image {
            id: img
            anchors.fill: parent
            source: ligne.numerote || (ligne.modelData.icone || "").toLowerCase().endsWith(".jxl") ? "" : (ligne.modelData.icone || "")
            sourceSize: Qt.size(52, 52)
            visible: status === Image.Ready
        }
        Ico { anchors.centerIn: parent; nom: ligne.modelData.glyphe || "search"; taille: ligne.atlas ? 15 : 20
              color: ligne.atlas ? ligne.secondaire : Couleurs.texteDoux
              visible: !ligne.numerote && img.status !== Image.Ready && !ligne.modelData.emoji }
        Texte { anchors.centerIn: parent; visible: ligne.numerote
                text: ligne.numerote ? String(ligne.index + 1).padStart(2, "0") : ""; color: ligne.secondaire
                font.family: ligne.corps; font.pixelSize: 10; font.features: ({ "tnum": 1 }) }
        Texte { objectName: "nc-spotlight-emoji"; anchors.centerIn: parent; visible: !!ligne.modelData.emoji
                text: ligne.modelData.emoji || ""; font.pixelSize: ligne.atlas ? 17 : 22 }
    }
    Texte {
        id: titre
        visible: !ligne.confirme
        anchors.left: ic.right; anchors.leftMargin: 5; anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, sous.x - x - (ligne.atlas ? 8 : 12))
        textFormat: Text.PlainText      // titres et sous-titres viennent du bilan, de systemctl, des fenêtres : jamais du HTML
        text: ligne.modelData.titre; font.pixelSize: ligne.atlas ? 13 : 14; font.weight: Font.Medium
        font.family: ligne.atlas ? PetalePanneaux.titre : Couleurs.police; color: ligne.encre
    }
    // Pas titre.implicitWidth : elle bouge avec la largeur d'un texte coupé (« Binding loop »)
    TextMetrics { id: mesure; font: titre.font; text: titre.text }
    Texte {
        id: sous
        visible: !ligne.confirme
        anchors.right: parent.right; anchors.rightMargin: (ligne.atlas ? 8 : 12) + (moins.visible ? moins.width + 10 : 0)
        anchors.verticalCenter: parent.verticalCenter
        // La place qu'un titre court laisse, sinon l'aide (« ↵ · Alt P… ») était coupée
        width: Math.min(implicitWidth, Math.max(ligne.atlas ? parent.width * 0.44 : 190,
                                                parent.width - anchors.rightMargin - titre.x - Math.ceil(mesure.advanceWidth) - (ligne.atlas ? 8 : 12)))
        textFormat: Text.PlainText
        text: ligne.modelData.sous + (ligne.choisi ? "  ·  " + (ligne.modelData.aide || "↵") : "")
        secondaire: true; font.pixelSize: ligne.atlas ? 11 : 12
        font.family: ligne.corps; color: ligne.secondaire
        horizontalAlignment: Text.AlignRight
    }
    Texte {
        objectName: "nc-spotlight-confirmation"
        visible: ligne.confirme
        anchors.left: ic.right; anchors.leftMargin: 5; anchors.right: parent.right; anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        text: ligne.confirme ? ligne.modelData.suppr.libelle + "  " + Reglages.t("↵ oui · Échap non", "↵ yes · Esc no") : ""
        color: ligne.erreur; font.family: ligne.corps
        font.pixelSize: ligne.atlas ? 12 : 14; font.weight: Font.DemiBold
    }
    // Clic droit sur une appli : l'épingler au dock, ou l'en retirer
    MouseArea {
        id: zoneLigne
        objectName: "nc-spotlight-zone"
        anchors.fill: parent; hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        // pas onEntered : la souris immobile sous une liste qui bouge ne vole pas la sélection
        onPositionChanged: e => ligne.survol(zoneLigne.mapToItem(null, e ? e.x : 0, e ? e.y : 0))
        onClicked: e => {
            if (e.button === Qt.RightButton) ligne.clicDroit()
            else ligne.valider((e.modifiers & Qt.ControlModifier) !== 0)
        }
    }
    // − : la même suppression, à la souris (au survol ou sur la ligne choisie) ; rouge seulement au survol
    Rectangle {
        id: moins
        objectName: "nc-spotlight-moins"
        readonly property bool montre: ligne.supprimable && !ligne.confirme && (ligne.choisi || zoneLigne.containsMouse || zMoins.containsMouse)
        opacity: montre ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { enabled: !Reglages.sobre; NumberAnimation { duration: 120 } }
        anchors.right: parent.right; anchors.rightMargin: ligne.atlas ? 8 : 12; anchors.verticalCenter: parent.verticalCenter
        width: ligne.atlas ? 18 : 22; height: width; radius: width / 2
        color: ligne.atlas ? (zMoins.containsMouse ? ligne.paletteAtlas.rose : ligne.paletteAtlas.papier)
                          : zMoins.containsMouse ? Couleurs.carteSurvol : Couleurs.carte
        border.width: 1; border.color: ligne.atlas ? ligne.paletteAtlas.filet : Qt.alpha(Couleurs.texte, 0.28)
        Texte { anchors.centerIn: parent; text: "−"; font.pixelSize: ligne.atlas ? 14 : 16; font.weight: Font.Bold
                color: zMoins.containsMouse ? ligne.erreur : ligne.atlas ? ligne.paletteAtlas.encre : Couleurs.texte }
        MouseArea {
            id: zMoins
            anchors.fill: parent; anchors.margins: -4; hoverEnabled: true
            enabled: moins.montre
            onClicked: ligne.supprimer()
        }
    }
}
