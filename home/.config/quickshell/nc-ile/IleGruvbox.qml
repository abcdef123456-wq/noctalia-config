pragma ComponentBehavior: Bound
import QtQuick

CapsuleIle {
    id: ile
    required property int hauteurRepos
    property bool agrandie: false
    readonly property bool repliee: page === ""
    readonly property bool cassette: variante === "cassette"
    readonly property bool kraft: variante === "kraft"
    readonly property bool musique: Etat.aMusique && Etat.vues.includes("musique")
    readonly property bool notifications: Notifs.liste.length > 0 && !Partage.silence && Etat.vues.includes("notifications")
    readonly property bool cloud: CloudEtat.actif && CloudEtat.associe
    readonly property bool activites: musique || notifications || VpnEtat.indicateur || cloud || Modes.pastille || ile.montreAppelIntegre || ile.montreAgentsIntegre
    badgeAgentsIntegre: pastilleAgents.visible
    ancreAgents: pastilleAgents
    readonly property int marge: largeurMax < 220 ? 7 : 16
    readonly property int retrait: cassette ? 13 : kraft ? 6 : 0
    readonly property real largeurRepos: Math.min(largeurMax, ligne.implicitWidth + 2 * marge + retrait)
    readonly property color voyant: kraft ? PetalePanneaux.ambre : PetalePanneaux.accent
    implicitWidth: repliee ? largeurRepos : Math.min(largeurMax, 352)
    implicitHeight: repliee ? hauteurRepos : carte.item?.implicitHeight ?? 0
    objectName: "nc-gruvbox-" + (repliee ? variante : "carte")

    CadreGruvbox {
        anchors.fill: parent
        variante: ile.variante
    }

    component Libelle: Texte {
        color: PetalePanneaux.encre
        font.family: PetalePanneaux.corps
        font.capitalization: Font.MixedCase
        font.pixelSize: 12
        elide: Text.ElideRight
    }

    component Bouton: ControleAction {
        id: bouton
        height: ile.hauteurRepos - (ile.cassette ? 7 : 4)
        anchors.verticalCenter: parent.verticalCenter
        padding: 0
        background: Rectangle {
            radius: 2
            color: bouton.contientPointeur || bouton.activeFocus ? PetalePanneaux.rose : "transparent"
        }
    }

    component ActionIcone: Bouton {
        id: action
        required property string glyphe
        width: 22
        contentItem: Ico { nom: action.glyphe; taille: 14; color: ile.voyant }
    }

    Row {
        id: ligne
        visible: ile.repliee
        readonly property real disponible: Math.max(0, Math.min(ile.width - (ile.agrandie ? 40 : 0), ile.largeurRepos))
        x: (ile.width - implicitWidth * scale - ile.retrait) / 2
        y: ile.cassette ? -2 : 0
        height: ile.hauteurRepos
        spacing: 4
        scale: Math.min(1, Math.max(0, disponible - 2 * ile.marge - ile.retrait) / Math.max(1, implicitWidth))
        transformOrigin: Item.Left

        Bouton {
            objectName: "nc-gruvbox-heure"
            width: horloge.implicitWidth + 4
            text: ile.libelleHorloge
            Accessible.description: Etat.heure
            onClicked: ile.activerHorloge()
            contentItem: Row {
                id: horloge
                spacing: 5
                Ico {
                    anchors.verticalCenter: parent.verticalCenter
                    nom: ile.cassette ? "voicemail" : ile.kraft ? "label" : "straighten"
                    taille: 15; color: ile.voyant
                }
                Libelle {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Etat.heure
                    font.family: PetalePanneaux.titre
                    font.weight: Font.DemiBold; font.pixelSize: 17
                    font.features: ({ "tnum": 1 })
                }
                Libelle {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: ile.largeurMax >= 250 && Reglages.val("ILE_DATE", "oui") !== "non"
                    text: Etat.dateCourte
                    color: PetalePanneaux.secondaire
                }
                Ico {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Etat.meteoPilule
                    nom: Etat.meteo.icone ?? "partly_cloudy_day"
                    taille: 13; color: PetalePanneaux.secondaire
                }
                Libelle {
                    objectName: "nc-gruvbox-meteo"
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Etat.meteoPilule
                    text: (Etat.meteo.temp ?? "") + "°"
                    color: PetalePanneaux.secondaire
                }
            }
        }
        Rectangle {
            visible: ile.activites
            anchors.verticalCenter: parent.verticalCenter
            width: 1; height: 12; color: PetalePanneaux.filet
        }
        Bouton {
            objectName: "nc-gruvbox-ouvrir-musique"
            visible: ile.musique
            width: morceau.implicitWidth + 4
            text: Reglages.t("Ouvrir la musique", "Open music")
            Accessible.description: Etat.titre
            onClicked: ile.basculerPage("musique")
            contentItem: Row {
                id: morceau
                spacing: 4
                Ico { anchors.verticalCenter: parent.verticalCenter; nom: "music_note"; taille: 14; color: ile.voyant }
                Libelle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(112, implicitWidth, Math.max(0, ile.largeurMax - 165))
                    visible: width > 0
                    text: Etat.titre
                }
            }
        }
        ActionIcone {
            objectName: "nc-gruvbox-ouvrir-notifications"
            visible: ile.notifications
            glyphe: Notifs.nonLues ? "notifications_active" : "notifications"
            text: "Notifications"
            onClicked: ile.basculerPage("notifications")
            Rectangle {
                visible: Notifs.nonLues
                anchors.top: parent.top; anchors.right: parent.right
                anchors.margins: 2; width: 4; height: width; radius: width / 2
                color: ile.voyant
            }
        }
        ActionIcone {
            visible: VpnEtat.indicateur
            glyphe: "shield_lock"; text: VpnEtat.libelle
            onClicked: VpnEtat.demanderPanneau()
        }
        ActionIcone {
            visible: ile.cloud
            glyphe: CloudEtat.envoie ? "cloud_upload" : "cloud"; text: "Cloud JARVIS"
            onClicked: CloudEtat.basculerPanneau()
        }
        Ico {
            anchors.verticalCenter: parent.verticalCenter
            visible: Modes.pastille
            nom: Modes.actifIcone; taille: 13; color: ile.voyant
            Accessible.name: Reglages.t("Mode Concentration actif", "Focus mode on")
        }
        PastilleAppel {
            id: pastilleAppel
            anchors.verticalCenter: parent.verticalCenter
            visible: ile.montreAppelIntegre
            variante: ile.variante
            compacte: ile.largeurMax < 300 || ile.montreAgentsIntegre
            hauteur: Math.max(20, ile.hauteurRepos - (ile.cassette ? 9 : 6))
            onActiver: ile.ouvrirAppel()
        }
        PastilleAgents {
            id: pastilleAgents
            anchors.verticalCenter: parent.verticalCenter
            visible: ile.montreAgentsIntegre
            variante: ile.variante
            compacte: ile.largeurMax < 260
            hauteur: Math.max(20, ile.hauteurRepos - (ile.cassette ? 9 : 6))
            actif: !!(Agents.panneauOuvert ?? false)
            onActiver: source => ile.basculerAgents(source)
        }
    }

    Loader {
        id: carte
        active: !ile.repliee
        width: ile.implicitWidth
        sourceComponent: Item {
            implicitHeight: contenu.y + contenu.implicitHeight + (ile.cassette ? 13 : 8)

            Item {
                id: entete
                x: ile.marge
                width: Math.max(0, parent.width - 2 * x - ile.retrait)
                height: 35
                Ico {
                    id: icone
                    visible: !ile.cassette && entete.width >= 140
                    anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                    nom: ile.page === "musique" ? "music_note" : "notifications"
                    taille: 16; color: ile.voyant
                }
                Libelle {
                    anchors.left: parent.left; anchors.leftMargin: ile.cassette ? fermer.width : icone.visible ? icone.width + 6 : 0
                    anchors.right: fermer.left
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: ile.cassette ? Text.AlignHCenter : Text.AlignLeft
                    text: ile.page === "musique" ? Reglages.t("À l’écoute", "Now playing") : "Notifications"
                    font.family: PetalePanneaux.titre; font.pixelSize: 17; font.weight: Font.DemiBold
                    Accessible.role: Accessible.Heading
                }
                ActionIcone {
                    id: fermer
                    objectName: "nc-gruvbox-replier"
                    anchors.right: parent.right
                    glyphe: "keyboard_arrow_up"; text: ile.libelleHorloge
                    onClicked: ile.replier()
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: PetalePanneaux.filet }
            }
            ContenuIleContextuel {
                id: contenu
                x: entete.x; y: entete.height + 4; width: entete.width
                variante: ile.variante; page: ile.page; gruvbox: true
            }
        }
    }
}
