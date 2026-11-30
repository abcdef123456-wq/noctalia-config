// Tuile tactile du Centre de contrôle : bascule directe sur le corps + chevron vers le tiroir natif dédié.
// Adapte son esthétique à l'archétype du thème actif (Apple, Brutaliste, Terminal, Éditorial, Néon, Noctalia).
import QtQuick

Rectangle {
    id: tuile
    property string icone: "tune"
    property string titre: ""
    property string sousTitre: ""
    property bool actif: false
    property bool aDetails: false
    property bool compact: false
    property color couleurActive: Couleurs.accent
    signal basculer(Item bouton)
    signal ouvrirDetails(Item bouton)

    readonly property bool estBrut: !PetalePanneaux.kanagawa && !PetalePanneaux.gruvbox && (Couleurs.styleBrut || Couleurs.styleTerminal)
    readonly property bool estEditorial: Couleurs.styleEditorial
    readonly property bool estNeon: Couleurs.styleNeon
    readonly property bool petale: PetalePanneaux.actif
    readonly property bool pleinActif: actif && estBrut
    readonly property bool selectionBrut: PetalePanneaux.brut && actif

    implicitHeight: compact ? 48 : (petale ? 60 : 56)
    height: implicitHeight
    radius: PetalePanneaux.kanagawa ? PetalePanneaux.rayonChenal : PetalePanneaux.brut ? 0 : PetalePanneaux.angulaire ? 2
        : petale ? Math.min(16, width / 2) : Couleurs.rayon(estBrut ? 3 : (compact ? 14 : 16), width, height)
    color: {
        if (selectionBrut) return PetalePanneaux.accent
        if (petale) return actif || zm.contientPointeur ? PetalePanneaux.rose : PetalePanneaux.fondDoux
        if (pleinActif) return zm.contientPointeur ? Qt.lighter(couleurActive, 1.08) : couleurActive
        if (actif) return zm.contientPointeur ? Qt.alpha(couleurActive, Couleurs.sombre ? 0.28 : 0.20)
                                             : Qt.alpha(couleurActive, Couleurs.sombre ? (estNeon ? 0.22 : 0.17) : 0.13)
        if (estEditorial) return zm.contientPointeur ? Couleurs.surfaceDouce : "transparent"
        return zm.contientPointeur ? Couleurs.carteSurvol : Couleurs.surfaceDouce
    }
    border.width: (estBrut || estEditorial || estNeon || actif) ? Couleurs.epaisseurBordureCarte : 1
    border.color: {
        if (selectionBrut || ((PetalePanneaux.kanagawa || PetalePanneaux.gruvbox) && actif)) return PetalePanneaux.accent
        if (petale) return PetalePanneaux.filet
        if (actif) return estBrut || estNeon ? couleurActive : Qt.alpha(couleurActive, Couleurs.sombre ? 0.45 : 0.36)
        return zm.contientPointeur ? Couleurs.accentBord : Couleurs.bordureSubtile
    }
    Behavior on color { enabled: !Reglages.sobre; ColorAnimation { duration: 120 } }
    Behavior on border.color { enabled: !Reglages.sobre; ColorAnimation { duration: 120 } }

    ControleAction {
        id: zm
        objectName: "nc-controle-action"
        anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left
        anchors.right: tuile.aDetails ? btnDetails.left : parent.right
        text: tuile.titre + (tuile.sousTitre ? " · " + tuile.sousTitre : "")
        onClicked: tuile.basculer(zm)
    }

    // Pastille d'icône (cercle translucide sur Apple/Noctalia, bloc net sur Brutaliste/Terminal)
    Rectangle {
        id: pastilleIco
        x: tuile.compact ? 9 : 11
        anchors.verticalCenter: parent.verticalCenter
        width: tuile.compact ? 28 : 32
        height: width
        radius: PetalePanneaux.kanagawa ? 4 : PetalePanneaux.angulaire ? 2 : Couleurs.rayon(tuile.estBrut ? 2 : width / 2, width, height)
        color: tuile.selectionBrut ? PetalePanneaux.papier
               : tuile.petale ? (tuile.actif ? PetalePanneaux.accent : PetalePanneaux.papier)
               : (tuile.pleinActif ? Qt.alpha(Couleurs.surAccent, 0.18)
               : (tuile.actif ? tuile.couleurActive : (Couleurs.sombre ? Qt.alpha(Couleurs.voile, 0.08) : Qt.alpha(Couleurs.voile, 0.07))))
        border.width: tuile.petale && !tuile.actif ? 1 : 0
        border.color: PetalePanneaux.filet
        Behavior on color { enabled: !Reglages.sobre; ColorAnimation { duration: 120 } }

        Ico {
            anchors.centerIn: parent
            nom: tuile.icone
            taille: tuile.compact ? 15 : 17
            color: tuile.selectionBrut ? PetalePanneaux.accent
                               : tuile.petale ? (tuile.actif ? PetalePanneaux.papier : PetalePanneaux.secondaire)
                               : (tuile.pleinActif ? Couleurs.surAccent : (tuile.actif ? Couleurs.surCouleur : Couleurs.texte))
            plein: tuile.actif
        }
    }

    Column {
        anchors.left: pastilleIco.right; anchors.leftMargin: tuile.compact ? 8 : 10
        anchors.right: tuile.aDetails ? btnDetails.left : parent.right
        anchors.rightMargin: tuile.aDetails ? 2 : 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        Texte {
            width: parent.width
            text: tuile.estBrut ? tuile.titre.toUpperCase() : tuile.titre
            font.family: tuile.petale ? PetalePanneaux.corps : Couleurs.police
            font.pixelSize: tuile.petale ? 13 : (tuile.estBrut ? 10 : (tuile.compact ? 11 : 12))
            font.weight: Font.DemiBold
            font.letterSpacing: tuile.estBrut ? 0.6 : 0
            color: tuile.selectionBrut ? PetalePanneaux.papier
                : tuile.petale ? PetalePanneaux.encre : (tuile.pleinActif ? Couleurs.surAccent : Couleurs.texte)
        }
        Texte {
            width: parent.width
            visible: tuile.sousTitre !== ""
            text: tuile.sousTitre
            font.family: tuile.petale ? PetalePanneaux.corps : Couleurs.police
            font.pixelSize: tuile.petale ? 11 : 10
            secondaire: !tuile.pleinActif
            color: tuile.selectionBrut ? PetalePanneaux.papier : tuile.petale ? PetalePanneaux.secondaire
                               : (tuile.pleinActif ? Qt.alpha(Couleurs.surAccent, 0.85) : (tuile.actif ? Couleurs.texteDoux : Couleurs.texteSec))
        }
    }

    // Bouton chevron indépendant (ouvre la sous-vue dédiée sans basculer l'interrupteur)
    Item {
        id: btnDetails
        visible: tuile.aDetails
        anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right
        width: 30

        Rectangle {
            visible: !tuile.petale
            anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
            width: 1; height: parent.height - 20
            color: PetalePanneaux.angulaire ? PetalePanneaux.filet : tuile.pleinActif ? Qt.alpha(Couleurs.surAccent, 0.25) : Couleurs.separateur
        }
        Rectangle {
            anchors.centerIn: parent
            width: 22; height: 22
            radius: PetalePanneaux.angulaire ? 2 : Couleurs.rayon(tuile.estBrut ? 2 : 11, width, height)
            color: zd.contientPointeur
                   ? (tuile.selectionBrut ? Qt.alpha(PetalePanneaux.papier, 0.14)
                      : tuile.petale ? PetalePanneaux.papier : (tuile.pleinActif ? Qt.alpha(Couleurs.surAccent, 0.22) : Qt.alpha(Couleurs.voile, 0.12)))
                   : "transparent"
        }
        Ico {
            anchors.centerIn: parent
            nom: "chevron_right"; taille: 16
            color: tuile.selectionBrut ? PetalePanneaux.papier
                               : tuile.petale ? (tuile.actif || zd.contientPointeur ? PetalePanneaux.accent : PetalePanneaux.secondaire)
                               : (tuile.pleinActif ? Couleurs.surAccent : (zd.contientPointeur ? Couleurs.texte : Couleurs.texteSec))
        }
        ControleAction {
            id: zd
            objectName: "nc-controle-details"
            anchors.fill: parent
            text: Reglages.t("Détails : ", "Details: ") + tuile.titre
            onClicked: tuile.ouvrirDetails(zd)
        }
    }

}
