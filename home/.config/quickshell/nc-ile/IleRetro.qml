pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes

CapsuleIle {
    id: retro
    objectName: "nc-retro-" + variante

    readonly property bool tube: variante === "tube"
    readonly property bool dos: variante === "dos"
    readonly property bool vumetre: variante === "vumetre"
    readonly property bool deployee: page === "notifications" || page === "musique"
    readonly property bool montreMusique: Etat.aMusique && Etat.vues.includes("musique")
    readonly property bool montreNotifs: !Partage.silence && Notifs.liste.length > 0 && Etat.vues.includes("notifications")
    readonly property bool montreAgents: retro.montreAgentsIntegre
    readonly property bool montreAppel: retro.montreAppelIntegre
    readonly property bool aContexte: montreMusique || montreNotifs || montreAppel || montreAgents
    badgeAgentsIntegre: pastilleAgents.visible
    ancreAgents: pastilleAgents
    readonly property int nonLues: montreNotifs ? Notifs.nonLues : 0
    readonly property bool vpnConnecte: VpnEtat.indicateur
    readonly property color papier: PetalePanneaux.papier
    readonly property color accent: PetalePanneaux.accent

    readonly property bool etroite: largeurMax < 220
    readonly property bool tresEtroite: largeurMax < 130
    readonly property int hauteurRepos: 30
    readonly property int margeRepos: tresEtroite ? 4 : etroite ? 6 : vumetre ? 13 : 11
    readonly property int ecart: tresEtroite ? 2 : etroite ? 3 : 6
    readonly property int tailleBouton: tresEtroite ? 16 : largeurMax < 156 ? 18 : etroite ? 20 : 24
    readonly property real largeurIcones: (montreMusique ? tailleBouton : 0) + (montreNotifs ? tailleBouton : 0)
        + (montreMusique && montreNotifs ? 2 : 0)
        + (montreAppel ? pastilleAppel.implicitWidth + ((montreMusique || montreNotifs) ? 2 : 0) : 0)
        + (montreAgents ? pastilleAgents.implicitWidth + ((montreMusique || montreNotifs || montreAppel) ? 2 : 0) : 0)
    readonly property real largeurFixe: 2 * margeRepos + reperes.implicitWidth
        + (aContexte ? largeurIcones + 2 * ecart + 1 : 0)
    readonly property real largeurTitre: {
        if (!montreMusique) return 0
        const disponible = Math.min(124, largeurMax - largeurFixe, titrePiste.implicitWidth + 3)
        return disponible >= 15 ? disponible : 0
    }
    readonly property real largeurRepos: Math.min(largeurMax, largeurFixe + largeurTitre)
    readonly property int largeurCarte: Math.min(largeurMax, tube ? 348 : 340)
    readonly property int margeCarte: Math.min(largeurCarte / 10, etroite ? 9 : 17)
    readonly property int hauteurEntete: 35
    readonly property real hauteurCarte: hauteurEntete + 7 + (contenu.item?.implicitHeight ?? 0) + 10

    implicitWidth: deployee ? largeurCarte : largeurRepos
    implicitHeight: deployee ? hauteurCarte : hauteurRepos
    clip: true
    readonly property Item zonePrincipale: retro
    readonly property Item zoneContexte: null
    readonly property Item zoneCarte: null

    // Garder le contenu visible pendant le repli, mais jamais ses zones interactives.
    property string dernierePage: ""
    Binding on dernierePage { when: retro.deployee; value: retro.page; restoreMode: Binding.RestoreNone }
    readonly property bool afficheCarte: deployee || (dernierePage !== "" && height > hauteurRepos + .5)
    readonly property real ouverture: Math.max(0, Math.min(1, (height - hauteurRepos) / Math.max(1, hauteurCarte - hauteurRepos)))

    Rectangle {
        anchors.fill: parent
        visible: !retro.vumetre
        radius: retro.tube ? Math.min(width / 2, height / 2, 16) : 0
        color: retro.tube ? PetalePanneaux.fondDoux : retro.papier
        border.color: PetalePanneaux.filet
        Rectangle {
            anchors.fill: parent
            anchors.margins: 5
            visible: retro.tube && width > 0 && height > 0
            radius: Math.max(0, parent.radius - 4)
            color: retro.papier
            border.color: PetalePanneaux.filet
        }
        Column {
            objectName: "nc-retro-tube-balayage"
            visible: retro.tube && parent.width >= 100
            x: parent.width - parent.radius - width - 2
            y: 2
            spacing: .5
            Repeater {
                model: retro.tube ? 3 : 0
                Rectangle {
                    required property int index
                    width: 20; height: 1
                    color: Qt.alpha(retro.accent, .25)
                    opacity: .55 + index * .16
                }
            }
        }
        Rectangle {
            objectName: "nc-retro-dos-ligne"
            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
            height: 2; color: retro.accent; visible: retro.dos
            Rectangle { anchors.left: parent.left; anchors.bottom: parent.bottom; width: 2; height: 5; color: retro.accent }
            Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 2; height: 5; color: retro.accent }
        }
    }

    Loader {
        anchors.fill: parent
        active: retro.vumetre
        sourceComponent: Shape {
            id: chassis
            objectName: "nc-retro-vumetre-chassis"
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: retro.papier; strokeColor: PetalePanneaux.filet; strokeWidth: 1
                PathSvg {
                    path: {
                        const w = Math.max(2, chassis.width) - .5, h = Math.max(2, chassis.height) - .5
                        const pied = Math.min(6, w / 8), retrait = Math.min(10, w / 6), cran = Math.min(5, h / 4)
                        return `M.5,.5 H${w - retrait} V${cran} H${w} V${h - cran} H${w - pied} V${h} H${pied} V${h - cran} H.5 Z`
                    }
                }
            }
            Rectangle { x: 6; y: 1; width: Math.max(0, parent.width - 21); height: 1; color: retro.accent }
        }
    }

    Item {
        id: replie
        objectName: "nc-retro-replie"
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width, retro.largeurRepos)
        height: retro.hauteurRepos
        opacity: Math.max(0, 1 - 2 * retro.ouverture)
        // La rangée mesure aussi la pilule au repos pendant que sa carte est affichée.
        enabled: !retro.deployee && opacity >= .95

        Row {
            id: reperes
            objectName: "nc-retro-reperes"
            x: retro.margeRepos; anchors.verticalCenter: parent.verticalCenter
            spacing: retro.ecart
            Ico {
                anchors.verticalCenter: parent.verticalCenter
                visible: !retro.etroite && !retro.dos
                nom: retro.vumetre ? "equalizer" : "tv"
                taille: 15; plein: false
                color: retro.vumetre ? PetalePanneaux.terracotta : retro.accent
                Accessible.ignored: true
            }
            Row {
                objectName: "nc-retro-dos-invite"
                anchors.verticalCenter: parent.verticalCenter
                visible: retro.dos && retro.largeurMax >= 156
                spacing: 1
                Libelle { text: ">"; color: retro.accent; font.pixelSize: 13 }
                Rectangle { anchors.bottom: parent.bottom; anchors.bottomMargin: 3; width: 5; height: 5; color: retro.accent }
            }
            Libelle {
                objectName: "nc-retro-heure"
                anchors.verticalCenter: parent.verticalCenter
                text: Etat.heure
                font.pixelSize: retro.tresEtroite ? 13 : retro.etroite ? 15 : 17; font.weight: Font.DemiBold
                font.features: ({ "tnum": 1 })
            }
            Row {
                anchors.verticalCenter: parent.verticalCenter
                visible: Etat.meteoPilule && retro.largeurMax >= (retro.aContexte && retro.vpnConnecte ? 175 : 140)
                spacing: 3
                Ico {
                    visible: !retro.etroite
                    anchors.verticalCenter: parent.verticalCenter
                    nom: Etat.meteo.icone || "cloud"; taille: 13; plein: false
                    color: PetalePanneaux.secondaire; Accessible.ignored: true
                }
                Libelle {
                    objectName: "nc-retro-meteo"
                    anchors.verticalCenter: parent.verticalCenter
                    text: Etat.meteo.temp + "°"
                    color: PetalePanneaux.secondaire; font.pixelSize: 11
                }
            }
            TemoinsIle { anchors.verticalCenter: parent.verticalCenter; visible: presents && !retro.etroite }
            Bouton {
                objectName: "nc-retro-vpn"
                anchors.verticalCenter: parent.verticalCenter
                visible: retro.vpnConnecte
                symbole: "shield_lock"
                text: Reglages.t("VPN connecté · Ouvrir les tunnels", "VPN connected · Manage tunnels")
                onClicked: VpnEtat.demanderPanneau()
            }
        }
        ControleAction {
            id: horloge
            x: reperes.x; y: 0
            width: reperes.width - (retro.vpnConnecte ? retro.tailleBouton + retro.ecart : 0)
            height: parent.height
            text: retro.libelleHorloge
            background: Rectangle {
                radius: retro.tube ? 10 : 0
                color: horloge.contientPointeur ? Qt.alpha(retro.accent, .1) : "transparent"
            }
            onClicked: retro.activerHorloge()
        }
        Rectangle {
            x: reperes.x + reperes.width + retro.ecart
            width: 1; height: 14; anchors.verticalCenter: parent.verticalCenter
            visible: retro.aContexte; color: PetalePanneaux.filet
        }
        Rectangle {
            x: activites.x; width: activites.width
            height: 20; anchors.verticalCenter: parent.verticalCenter
            visible: retro.vumetre && retro.aContexte
            color: PetalePanneaux.fondDoux
        }
        Row {
            id: activites
            objectName: "nc-retro-activites"
            x: reperes.x + reperes.width + 2 * retro.ecart + 1
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Bouton {
                objectName: "nc-retro-ouvrir-musique"
                visible: retro.montreMusique
                width: retro.tailleBouton + retro.largeurTitre
                symbole: "music_note"
                text: Reglages.t("Ouvrir le lecteur musical", "Open music player")
                Accessible.description: Etat.titre
                onClicked: retro.basculerPage("musique")
                Libelle {
                    id: titrePiste
                    x: retro.tailleBouton; width: Math.max(0, retro.largeurTitre - 3)
                    anchors.verticalCenter: parent.verticalCenter
                    visible: width >= 12
                    text: Etat.titre; font.pixelSize: 11
                }
            }
            Bouton {
                objectName: "nc-retro-ouvrir-notifications"
                visible: retro.montreNotifs
                symbole: "notifications"
                text: Reglages.t("Ouvrir les notifications", "Open notifications")
                Accessible.description: retro.nonLues > 0 ? retro.nonLues + Reglages.t(" non lues", " unread") : ""
                onClicked: retro.basculerPage("notifications")
                Rectangle {
                    objectName: "nc-retro-notifs-non-lues"
                    x: parent.width - 7; y: 3; width: 4; height: 4
                    radius: retro.tube ? 2 : 0
                    color: retro.accent; visible: retro.nonLues > 0
                }
            }
            PastilleAppel {
                id: pastilleAppel
                anchors.verticalCenter: parent.verticalCenter
                visible: retro.montreAppel
                variante: retro.variante
                compacte: retro.largeurMax < 300 || retro.montreAgents
                hauteur: Math.min(22, retro.tailleBouton)
                onActiver: retro.ouvrirAppel()
            }
            PastilleAgents {
                id: pastilleAgents
                anchors.verticalCenter: parent.verticalCenter
                visible: retro.montreAgents
                variante: retro.variante
                compacte: retro.largeurMax < 260
                hauteur: Math.min(22, retro.tailleBouton)
                actif: !!(Agents.panneauOuvert ?? false)
                onActiver: source => retro.basculerAgents(source)
            }
        }
    }

    Item {
        id: carte
        objectName: "nc-retro-carte"
        anchors.horizontalCenter: parent.horizontalCenter
        width: retro.largeurCarte; height: parent.height
        visible: retro.afficheCarte && opacity > 0
        opacity: Math.min(1, retro.ouverture * 1.5)
        enabled: retro.deployee && retro.width >= width - 1 && height >= retro.hauteurEntete
        readonly property bool musique: (retro.deployee ? retro.page : retro.dernierePage) === "musique"
        readonly property string icone: musique ? "music_note" : "notifications"
        readonly property real finTexte: (vpnCarte.visible ? vpnCarte.x : fermer.x) - 2

        Ico {
            id: signe
            x: retro.margeCarte; y: (retro.hauteurEntete - height) / 2
            visible: !retro.tube && width + retro.margeCarte < carte.finTexte
            nom: carte.icone; taille: 16; plein: false; color: retro.accent
            Accessible.ignored: true
        }
        Libelle {
            objectName: "nc-retro-entete"
            x: retro.tube ? carte.width - carte.finTexte
                : signe.visible ? signe.x + signe.width + 5 : retro.margeCarte
            width: Math.max(0, retro.tube ? 2 * carte.finTexte - carte.width : carte.finTexte - x)
            height: retro.hauteurEntete
            horizontalAlignment: retro.tube ? Text.AlignHCenter : Text.AlignLeft
            text: carte.musique ? Reglages.t("À l’écoute", "Now playing") : Reglages.t("Notifications", "Notifications")
            font.family: PetalePanneaux.titre; font.pixelSize: retro.etroite ? 14 : 18; font.weight: Font.DemiBold
            Accessible.role: Accessible.Heading
        }
        Bouton {
            id: fermer
            objectName: "nc-retro-replier"
            x: Math.max(0, parent.width - width - retro.margeCarte)
            y: (retro.hauteurEntete - height) / 2
            symbole: "expand_more"
            text: Reglages.t("Replier l’île", "Collapse island")
            onClicked: retro.replier()
        }
        Bouton {
            id: vpnCarte
            objectName: "nc-retro-vpn-carte"
            x: fermer.x - width - 2; y: fermer.y
            visible: retro.vpnConnecte
            symbole: "shield_lock"
            text: Reglages.t("VPN connecté · Ouvrir les tunnels", "VPN connected · Manage tunnels")
            onClicked: VpnEtat.demanderPanneau()
        }
        Rectangle {
            x: retro.margeCarte; y: retro.hauteurEntete
            width: Math.max(0, parent.width - 2 * x); height: 1
            color: PetalePanneaux.filet
        }
        Loader {
            id: contenu
            x: retro.margeCarte; y: retro.hauteurEntete + 7
            width: Math.max(0, parent.width - 2 * x)
            active: retro.afficheCarte
            enabled: carte.height >= y + height - 1
            sourceComponent: ContenuIleContextuel {
                terminalRetro: true
                variante: retro.variante
                page: retro.deployee ? retro.page : retro.dernierePage
            }
        }
    }

    component Libelle: Texte {
        color: PetalePanneaux.encre
        font.family: PetalePanneaux.corps
        font.capitalization: Font.MixedCase
    }

    component Bouton: ControleAction {
        id: bouton
        required property string symbole
        width: retro.tailleBouton; height: retro.tailleBouton
        padding: 0
        Accessible.name: text
        background: Rectangle {
            radius: retro.tube ? height / 2 : retro.vumetre ? 2 : 0
            color: bouton.contientPointeur ? PetalePanneaux.rose : "transparent"
        }
        contentItem: Item {
            Ico {
                x: (retro.tailleBouton - width) / 2
                anchors.verticalCenter: parent.verticalCenter
                nom: bouton.symbole; taille: Math.min(16, retro.tailleBouton - 2); plein: false
                color: retro.accent
                Accessible.ignored: true
            }
        }
    }
}
