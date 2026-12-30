import QtQuick

CapsuleIle {
    id: ile
    required property int hauteurRepos
    property bool agrandie: false
    readonly property bool ecume: variante === "ecume"
    readonly property bool musique: Etat.aMusique && Etat.vues.includes("musique")
    readonly property int marge: largeurMax < 220 ? 5 : 9
    readonly property bool notifications: Notifs.liste.length > 0 && !Partage.silence && Etat.vues.includes("notifications")
    readonly property bool cloud: CloudEtat.actif && CloudEtat.associe
    readonly property bool activitesPresentes: musique || notifications || VpnEtat.indicateur || cloud || Modes.pastille || ile.montreAppelIntegre || ile.montreAgentsIntegre
    readonly property real largeurRepos: Math.min(largeurMax, ligne.implicitWidth)
    badgeAgentsIntegre: pastilleAgents.visible
    ancreAgents: pastilleAgents
    implicitWidth: largeurRepos
    implicitHeight: hauteurRepos
    objectName: "nc-kanagawa-" + variante

    component Libelle: Texte {
        color: secondaire ? PetalePanneaux.secondaire : PetalePanneaux.encre
        font.capitalization: Font.MixedCase
        font.family: PetalePanneaux.titre
        font.pixelSize: 13
    }
    component Bouton: ControleAction {
        id: bouton
        height: ile.hauteurRepos
        padding: 0
        background: Rectangle {
            radius: ile.variante === "cartouche" ? 2 : height / 2
            color: bouton.contientPointeur ? PetalePanneaux.fondDoux : "transparent"
        }
    }
    component ActionIcone: Bouton {
        id: action
        required property string glyphe
        property color encre: PetalePanneaux.encre
        width: Math.min(24, ile.hauteurRepos)
        contentItem: Ico { nom: action.glyphe; taille: 14; color: action.encre }
    }

    CadreKanagawa {
        anchors.fill: parent
        visible: !ile.ecume || ile.agrandie
        variante: ile.variante
    }
    Row {
        id: ligne
        // Survol sur un écran étroit : l'île ne peut pas s'élargir, le contenu laisse la place de la loupe
        readonly property real disponible: Math.max(0, Math.min(ile.width, ile.largeurRepos, ile.largeurMax - (ile.agrandie ? 38 : 0)))
        x: (disponible - implicitWidth) / 2
        height: ile.hauteurRepos
        spacing: ile.ecume ? 8 : 0
        scale: Math.min(1, disponible / Math.max(1, implicitWidth))

        Item {
            width: horloge.width + 2 * ile.marge; height: ligne.height
            CadreKanagawa {
                anchors.fill: parent
                visible: ile.ecume
                variante: ile.variante
                objectName: "nc-kanagawa-noyau"
            }
            Bouton {
                id: horloge
                x: ile.marge
                objectName: "nc-kanagawa-heure"
                width: heure.implicitWidth
                text: ile.libelleHorloge
                Accessible.description: Etat.heure
                onClicked: ile.activerHorloge()
                contentItem: Row {
                    id: heure
                    spacing: 6
                    Ico {
                        anchors.verticalCenter: parent.verticalCenter
                        nom: ile.ecume ? "cloud" : ile.variante === "cartouche" ? "crop_square" : "waves"
                        taille: 14; color: PetalePanneaux.accent
                    }
                    Libelle {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Etat.heure
                        font.features: ({ "tnum": 1 })
                        font.weight: Font.DemiBold
                    }
                    Libelle {
                        objectName: "nc-kanagawa-meteo"
                        anchors.verticalCenter: parent.verticalCenter
                        visible: Etat.meteoPilule
                        text: (Etat.meteo.temp ?? "") + "°"
                        secondaire: true
                    }
                }
            }
        }
        Item {
            visible: ile.activitesPresentes
            width: activites.implicitWidth + (ile.ecume ? 2 * ile.marge : ile.marge)
            height: ligne.height
            CadreKanagawa {
                anchors.fill: parent
                visible: ile.ecume
                variante: ile.variante
                fond: PetalePanneaux.fondDoux
                objectName: "nc-kanagawa-satellite"
            }
            Rectangle {
                visible: !ile.ecume
                anchors.verticalCenter: parent.verticalCenter
                width: 1; height: 12; color: PetalePanneaux.filet
            }
            Row {
                id: activites
                x: ile.ecume ? ile.marge : 4
                height: parent.height
                spacing: 2
                Bouton {
                    id: morceau
                    objectName: "nc-kanagawa-ouvrir-musique"
                    visible: ile.musique
                    width: libelle.implicitWidth
                    text: Reglages.t("Ouvrir la musique", "Open music")
                    Accessible.description: Etat.titre
                    onClicked: ile.basculerPage("musique")
                    contentItem: Row {
                        id: libelle
                        spacing: 5
                        Ico {
                            anchors.verticalCenter: parent.verticalCenter
                            nom: "music_note"; taille: 13; color: PetalePanneaux.accent
                        }
                        Libelle {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Etat.titre
                            width: Math.min(116, implicitWidth, Math.max(18, ile.largeurMax - 145))
                            elide: Text.ElideRight
                        }
                    }
                }
                ActionIcone {
                    objectName: "nc-kanagawa-lecture-compacte"
                    visible: ile.musique
                    enabled: !!Etat.lecteur && Etat.lecteur.canTogglePlaying
                    glyphe: Etat.joue ? "pause" : "play_arrow"
                    text: Etat.joue ? "Pause" : Reglages.t("Lecture", "Play")
                    onClicked: Etat.lecturePause()
                }
                ActionIcone {
                    objectName: "nc-kanagawa-ouvrir-notifications"
                    visible: ile.notifications
                    glyphe: Notifs.nonLues ? "notifications_active" : "notifications"
                    encre: Notifs.nonLues ? PetalePanneaux.accent : PetalePanneaux.encre
                    text: Reglages.t("Notifications", "Notifications")
                    onClicked: ile.basculerPage("notifications")
                }
                ActionIcone {
                    objectName: "nc-kanagawa-vpn"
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
                    nom: Modes.actifIcone; taille: 13; color: PetalePanneaux.accent
                    Accessible.name: Reglages.t("Mode Concentration actif", "Focus mode on")
                }
                PastilleAppel {
                    id: pastilleAppel
                    anchors.verticalCenter: parent.verticalCenter
                    visible: ile.montreAppelIntegre
                    variante: ile.variante
                    compacte: ile.largeurMax < 300 || ile.montreAgentsIntegre
                    hauteur: Math.max(20, ile.hauteurRepos - 6)
                    onActiver: ile.ouvrirAppel()
                }
                PastilleAgents {
                    id: pastilleAgents
                    anchors.verticalCenter: parent.verticalCenter
                    visible: ile.montreAgentsIntegre
                    variante: ile.variante
                    compacte: ile.largeurMax < 260
                    hauteur: Math.max(20, ile.hauteurRepos - 6)
                    actif: !!(Agents.panneauOuvert ?? false)
                    onActiver: source => ile.basculerAgents(source)
                }
            }
        }
    }
}
