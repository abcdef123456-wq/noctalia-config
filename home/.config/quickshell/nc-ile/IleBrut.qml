import QtQuick
import Quickshell.Widgets

CapsuleIle {
    id: ile
    required property int hauteurRepos
    required property bool agrandie

    readonly property bool repliee: page === ""
    readonly property bool doubleFilet: variante === "double-filet"
    readonly property bool socle: variante === "socle"
    readonly property bool musique: Etat.aMusique && Etat.vues.includes("musique")
    readonly property bool notification: Notifs.liste.length > 0 && !Partage.silence && Etat.vues.includes("notifications")
    readonly property bool cloud: CloudEtat.actif && CloudEtat.associe
    readonly property bool activites: musique || notification || VpnEtat.indicateur || cloud || Modes.pastille || ile.montreAppelIntegre || ile.montreAgentsIntegre

    readonly property color papier: PetalePanneaux.papier
    readonly property color fondDoux: PetalePanneaux.fondDoux
    readonly property color filet: PetalePanneaux.filet
    readonly property color accent: PetalePanneaux.accent

    readonly property int touche: Math.min(24, hauteurRepos - (doubleFilet ? 6 : 2))
    readonly property int marge: largeurMax < 180 ? 4 : (doubleFilet ? 14 : 8)
    readonly property int margeCarte: largeurMax < 220 ? 8 : 12
    readonly property real largeurLigne: Math.max(1, width - (agrandie ? 36 : 0))
    readonly property real largeurNoyau: Math.min(largeurMax, noyauContenu.implicitWidth + 2 * marge)
    readonly property real largeurActivites: activites
        ? Math.min(Math.max(36, largeurMax - largeurNoyau - (socle ? 8 : 0)), activiteContenu.implicitWidth + (socle ? 2 * marge : marge))
        : 0
    readonly property real largeurRepos: Math.min(largeurMax, largeurNoyau + (activites ? (socle ? 8 : 0) + largeurActivites : 0))
    readonly property real largeurCarte: Math.min(largeurMax, 330)

    readonly property Item zonePrincipale: socle && !agrandie ? noyau : null
    readonly property Item zoneContexte: socle && !agrandie && activites ? activite : null
    readonly property Item zoneCarte: socle && !repliee && carte.height > 0 ? carte : null

    badgeAgentsIntegre: pastilleAgents.visible && activite.width >= activiteContenu.implicitWidth - 1
    ancreAgents: pastilleAgents

    objectName: "nc-brut-" + variante
    implicitWidth: repliee ? largeurRepos : (socle ? Math.max(largeurRepos, largeurCarte) : largeurCarte)
    implicitHeight: repliee ? hauteurRepos : (socle ? hauteurRepos + 6 + carte.height : carte.height)

    component CadreBrut: Rectangle {
        id: cadre
        property bool repereCoins: ile.doubleFilet
        color: ile.papier
        border.color: ile.filet
        border.width: 1
        radius: 0

        Rectangle {
            visible: cadre.repereCoins && cadre.width > 10 && cadre.height > 10
            anchors.fill: parent
            anchors.margins: 3
            color: "transparent"
            border.color: ile.filet
            border.width: 1
        }
        // 4 repères d'angle en L pour Double filet brut (style « proof » de l'atlas)
        Item {
            visible: cadre.repereCoins && cadre.width > 18 && cadre.height > 18
            anchors.fill: parent
            readonly property int dec: 5
            readonly property int len: 6
            Rectangle { x: parent.dec; y: parent.dec; width: parent.len; height: 1; color: ile.accent }
            Rectangle { x: parent.dec; y: parent.dec; width: 1; height: parent.len; color: ile.accent }
            Rectangle { x: parent.width - parent.dec - parent.len; y: parent.dec; width: parent.len; height: 1; color: ile.accent }
            Rectangle { x: parent.width - parent.dec - 1; y: parent.dec; width: 1; height: parent.len; color: ile.accent }
            Rectangle { x: parent.dec; y: parent.height - parent.dec - 1; width: parent.len; height: 1; color: ile.accent }
            Rectangle { x: parent.dec; y: parent.height - parent.dec - parent.len; width: 1; height: parent.len; color: ile.accent }
            Rectangle { x: parent.width - parent.dec - parent.len; y: parent.height - parent.dec - 1; width: parent.len; height: 1; color: ile.accent }
            Rectangle { x: parent.width - parent.dec - 1; y: parent.height - parent.dec - parent.len; width: 1; height: parent.len; color: ile.accent }
        }
    }

    component Libelle: Texte {
        color: PetalePanneaux.encre
        font.family: PetalePanneaux.corps
        font.capitalization: Font.MixedCase
        font.pixelSize: 13
    }

    component Bouton: ControleAction {
        id: bouton
        required property string glyphe
        property color encre: PetalePanneaux.encre
        property bool actif: false
        width: ile.touche
        height: Math.max(20, ile.hauteurRepos - (ile.doubleFilet ? 8 : 4))
        anchors.verticalCenter: parent.verticalCenter
        padding: 0
        background: Rectangle {
            radius: 0
            color: bouton.actif || bouton.contientPointeur ? PetalePanneaux.rose : "transparent"
        }
        contentItem: Ico { nom: bouton.glyphe; taille: 15; color: bouton.encre }
    }

    // Châssis unifié quand replié sur bloc / double-filet
    CadreBrut {
        visible: (ile.repliee && !ile.socle)
        width: ile.largeurLigne
        height: ile.hauteurRepos
    }

    Row {
        id: barre
        visible: ile.repliee || ile.socle
        x: ile.socle ? (ile.width - width) / 2 : 0
        y: 0
        height: ile.hauteurRepos
        spacing: ile.socle ? 8 : 0

        Item {
            id: noyau
            objectName: "nc-brut-noyau"
            width: Math.min(ile.largeurLigne, ile.largeurNoyau)
            height: ile.hauteurRepos

            CadreBrut {
                visible: ile.socle
                anchors.fill: parent
                repereCoins: false
            }

            Row {
                id: noyauContenu
                anchors.centerIn: parent
                spacing: 6

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 8
                    height: 8
                    color: ile.accent
                }

                ControleAction {
                    id: horloge
                    objectName: "nc-brut-heure"
                    anchors.verticalCenter: parent.verticalCenter
                    width: horlogeLigne.implicitWidth + 8
                    height: Math.max(20, ile.hauteurRepos - (ile.doubleFilet ? 8 : 4))
                    padding: 0
                    text: ile.socle
                        ? Reglages.t("Ouvrir le Centre de contrôle", "Open Control Center")
                        : ile.libelleHorloge
                    Accessible.description: Etat.heure
                    onClicked: ile.socle ? ile.ouvrirControle() : ile.activerHorloge()
                    background: Rectangle {
                        color: horloge.contientPointeur ? PetalePanneaux.fondDoux : "transparent"
                    }
                    contentItem: Item {
                        Row {
                            id: horlogeLigne
                            anchors.centerIn: parent
                            spacing: 6
                            Libelle {
                                anchors.verticalCenter: parent.verticalCenter
                                text: Etat.heure
                                font.weight: Font.Bold
                                font.features: ({ "tnum": 1 })
                            }
                            Libelle {
                                objectName: "nc-brut-meteo"
                                anchors.verticalCenter: parent.verticalCenter
                                visible: Etat.meteoPilule
                                text: (Etat.meteo.temp ?? "") + "°"
                                secondaire: true
                            }
                        }
                    }
                }
            }
        }

        Item {
            id: activite
            objectName: "nc-brut-satellite"
            visible: ile.activites
            width: visible ? Math.max(0, Math.min(ile.largeurLigne - noyau.width - (ile.socle ? 8 : 0), ile.largeurActivites)) : 0
            height: ile.hauteurRepos
            clip: true

            CadreBrut {
                visible: ile.socle
                anchors.fill: parent
                repereCoins: false
            }

            Row {
                id: activiteContenu
                anchors.verticalCenter: parent.verticalCenter
                x: ile.socle ? ile.marge : 0
                spacing: 3

                ControleAction {
                    id: morceau
                    objectName: "nc-brut-ouvrir-musique"
                    visible: ile.musique
                    anchors.verticalCenter: parent.verticalCenter
                    width: vignette.width + 6 + titre.width + 4
                    height: Math.max(20, ile.hauteurRepos - (ile.doubleFilet ? 8 : 4))
                    padding: 0
                    text: Reglages.t("Ouvrir la musique", "Open music")
                    Accessible.description: Etat.titre
                    onClicked: ile.basculerPage("musique")
                    background: Rectangle {
                        color: morceau.contientPointeur ? PetalePanneaux.rose : "transparent"
                    }
                    contentItem: Row {
                        spacing: 6
                        Rectangle {
                            id: vignette
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(18, ile.hauteurRepos - 10)
                            height: width
                            color: ile.accent
                            ClippingRectangle {
                                anchors.fill: parent
                                visible: pochette.status === Image.Ready
                                Image {
                                    id: pochette
                                    anchors.fill: parent
                                    source: Etat.pochette
                                    sourceSize: Qt.size(40, 40)
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                }
                            }
                            Ico {
                                anchors.centerIn: parent
                                nom: "music_note"
                                taille: 12
                                color: ile.papier
                                visible: pochette.status !== Image.Ready
                            }
                        }
                        Libelle {
                            id: titre
                            anchors.verticalCenter: parent.verticalCenter
                            text: Etat.titre
                            width: Math.min(96, implicitWidth, Math.max(24, ile.largeurMax - 170))
                            elide: Text.ElideRight
                        }
                    }
                }

                Bouton {
                    objectName: "nc-brut-lecture-compacte"
                    visible: ile.musique
                    enabled: !!Etat.lecteur && Etat.lecteur.canTogglePlaying
                    glyphe: Etat.joue ? "pause" : "play_arrow"
                    text: Etat.joue ? "Pause" : Reglages.t("Lecture", "Play")
                    onClicked: Etat.lecturePause()
                }

                Bouton {
                    objectName: "nc-brut-ouvrir-notifications"
                    visible: ile.notification
                    actif: ile.page === "notifications"
                    glyphe: Notifs.nonLues ? "notifications_active" : "notifications"
                    encre: Notifs.nonLues ? ile.accent : PetalePanneaux.encre
                    text: Reglages.t("Notifications", "Notifications")
                    onClicked: ile.basculerPage("notifications")
                }

                Bouton {
                    objectName: "nc-brut-vpn"
                    visible: VpnEtat.indicateur
                    glyphe: "shield_lock"
                    text: VpnEtat.libelle
                    onClicked: VpnEtat.demanderPanneau()
                }

                Bouton {
                    visible: ile.cloud
                    glyphe: CloudEtat.envoie ? "cloud_upload" : "cloud"
                    text: "Cloud JARVIS"
                    onClicked: CloudEtat.basculerPanneau()
                }

                Ico {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Modes.pastille
                    nom: Modes.actifIcone
                    taille: 13
                    color: ile.accent
                    Accessible.name: Reglages.t("Mode Concentration actif", "Focus mode on")
                }

                PastilleAppel {
                    id: pastilleAppel
                    anchors.verticalCenter: parent.verticalCenter
                    visible: ile.montreAppelIntegre
                    variante: ile.variante
                    compacte: ile.largeurMax < 300 || ile.montreAgentsIntegre
                    hauteur: Math.max(20, ile.hauteurRepos - (ile.doubleFilet ? 10 : 6))
                    onActiver: ile.ouvrirAppel()
                }
                PastilleAgents {
                    id: pastilleAgents
                    anchors.verticalCenter: parent.verticalCenter
                    visible: ile.montreAgentsIntegre
                    variante: ile.variante
                    compacte: ile.largeurMax < 260
                    hauteur: Math.max(20, ile.hauteurRepos - (ile.doubleFilet ? 10 : 6))
                    actif: Agents.panneauOuvert
                    onActiver: source => ile.basculerAgents(source)
                }
            }
        }
    }

    Item {
        id: carte
        objectName: "nc-brut-carte"
        visible: !ile.repliee
        x: (ile.width - width) / 2
        y: ile.socle ? ile.hauteurRepos + 6 : 0
        width: ile.largeurCarte
        height: visible ? entete.y + entete.height + contenu.implicitHeight + 2 * ile.margeCarte + (ile.doubleFilet ? 4 : 0) : 0

        CadreBrut {
            anchors.fill: parent
            repereCoins: ile.doubleFilet
        }

        Rectangle {
            id: entete
            x: ile.doubleFilet ? 4 : 0
            y: ile.doubleFilet ? 4 : 0
            width: Math.max(0, parent.width - 2 * x)
            height: 30
            color: ile.fondDoux
            border.width: 1
            border.color: ile.filet

            Rectangle {
                id: repere
                x: ile.margeCarte
                anchors.verticalCenter: parent.verticalCenter
                width: 8
                height: 8
                color: ile.accent
            }
            Texte {
                anchors.left: repere.right
                anchors.leftMargin: 8
                anchors.right: replier.left
                anchors.rightMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                text: ile.page === "musique" ? Reglages.t("Musique", "Music") : "Notifications"
                font.family: PetalePanneaux.corps
                font.capitalization: Font.MixedCase
                color: PetalePanneaux.encre
            }
            ControleAction {
                id: replier
                objectName: "nc-brut-replier"
                anchors.right: parent.right
                anchors.rightMargin: 1
                width: 28
                height: parent.height
                padding: 0
                text: ile.libelleHorloge
                onClicked: ile.replier()
                background: Rectangle { color: replier.contientPointeur ? ile.papier : "transparent" }
                contentItem: Item {
                    Ico { anchors.centerIn: parent; nom: "close"; taille: 16; color: PetalePanneaux.encre }
                }
            }
        }

        ContenuIleContextuel {
            id: contenu
            x: ile.margeCarte
            y: entete.y + entete.height + ile.margeCarte
            width: Math.max(0, carte.width - 2 * ile.margeCarte)
            variante: ile.variante
            page: ile.page
            brut: true
        }
    }
}
