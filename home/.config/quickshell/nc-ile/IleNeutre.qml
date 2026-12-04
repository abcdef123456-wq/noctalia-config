pragma ComponentBehavior: Bound
import QtQuick

CapsuleIle {
    id: ile
    objectName: "nc-neutre-" + variante
    readonly property bool cartouche: variante === "cartouche"
    readonly property bool galerie: variante === "galerie"
    readonly property bool deployee: page === "musique" || page === "notifications"
    readonly property bool musique: page === "musique" || (Etat.aMusique && Etat.vues.includes("musique"))
    readonly property bool notifications: !Partage.silence && (page === "notifications"
        || (Notifs.liste.length > 0 && Etat.vues.includes("notifications")))
    readonly property bool cloud: CloudEtat.actif && CloudEtat.associe
    readonly property int nonLues: notifications ? Notifs.nonLues : 0
    readonly property string compte: nonLues > 99 ? "99+" : nonLues > 0 ? String(nonLues) : ""
    readonly property bool etroite: largeurMax < 220
    readonly property int hauteurRepos: galerie ? 42 : cartouche ? 34 : 30
    readonly property int touche: galerie ? (etroite ? 28 : 34) : etroite ? 22 : 24
    readonly property int marge: galerie ? 5 : etroite ? 8 : 12
    readonly property bool montreAgents: ile.montreAgentsIntegre && !deployee
    readonly property bool montreAppel: ile.montreAppelIntegre && !deployee
    badgeAgentsIntegre: pastilleAgents.visible
    ancreAgents: pastilleAgents
    readonly property int nombreActions: Number(musique) + Number(notifications) + Number(VpnEtat.indicateur) + Number(cloud)
    readonly property int totalActions: nombreActions + Number(montreAppel) + Number(montreAgents)
    readonly property real largeurAgents: (montreAppel ? pastilleAppel.implicitWidth : 0) + (montreAgents ? pastilleAgents.implicitWidth : 0)
    readonly property real largeurCompte: largeurMax >= 152 && compte !== "" ? mesureCompte.advanceWidth + 6 : 0
    readonly property real largeurFixe: 2 * marge + horloge.implicitWidth
        + (totalActions ? ligne.spacing + nombreActions * touche + largeurAgents + Math.max(0, totalActions - 1) * actions.spacing + largeurCompte : 0)
    readonly property real largeurTitre: {
        const place = Math.min(galerie ? 126 : 88, largeurMax - largeurFixe,
            Math.max(mesureTitre.advanceWidth, galerie ? mesureArtiste.advanceWidth : 0) + 8)
        return musique && Etat.titre !== "" && place >= 30 ? place : 0
    }
    readonly property real largeurRepos: Math.min(largeurMax, largeurFixe + largeurTitre)
    readonly property real largeurCarte: Math.min(largeurMax, galerie ? 366 : cartouche ? 326 : 322)
    readonly property int margeCarte: etroite ? 10 : galerie ? 18 : cartouche ? 16 : 14
    readonly property int hauteurEntete: galerie ? 38 : 34
    readonly property color papier: PetalePanneaux.papier
    readonly property color accent: PetalePanneaux.accent
    implicitWidth: deployee ? Math.max(largeurRepos, largeurCarte) : largeurRepos
    implicitHeight: deployee ? hauteurRepos + hauteurEntete + (contenu.item?.implicitHeight ?? 0) + margeCarte : hauteurRepos
    clip: true

    property string dernierePage: ""
    Binding on dernierePage { when: ile.deployee; value: ile.page; restoreMode: Binding.RestoreNone }
    readonly property bool dessineCarte: deployee || (dernierePage !== "" && height > hauteurRepos + .5)

    TextMetrics { id: mesureCompte; text: ile.compte; font: chiffre.font }
    TextMetrics { id: mesureTitre; text: Etat.titre; font: titreCompact.font }
    TextMetrics { id: mesureArtiste; text: ile.galerie ? Etat.artiste : ""; font: artisteCompact.font }

    Rectangle {
        anchors.fill: parent
        visible: !ile.galerie
        radius: ile.cartouche ? 11 : 15
        color: ile.papier
        border.width: 1; border.color: PetalePanneaux.filet
        Rectangle {
            visible: ile.cartouche
            x: 1; y: 1
            width: Math.max(0, parent.width - 2)
            height: Math.max(0, Math.min(parent.height - 2, ile.hauteurRepos - 1))
            radius: 10
            bottomLeftRadius: ile.dessineCarte ? 0 : radius
            bottomRightRadius: bottomLeftRadius
            color: PetalePanneaux.fondDoux
            Rectangle {
                visible: ile.dessineCarte
                anchors.bottom: parent.bottom; width: parent.width; height: 1
                color: PetalePanneaux.filet
            }
        }
    }
    Item {
        anchors.top: parent.top
        anchors.horizontalCenter: ile.cartouche ? undefined : parent.horizontalCenter
        x: ile.cartouche ? (parent.width - Math.max(width, Math.min(parent.width, ile.largeurCarte))) / 2 : 0
        width: Math.min(parent.width, ile.largeurRepos); height: ile.hauteurRepos
        Row {
            id: ligne
            anchors.centerIn: parent
            scale: Math.min(1, parent.width / Math.max(1, ile.largeurFixe + ile.largeurTitre))
            spacing: ile.galerie ? 12 : ile.cartouche ? 7 : 5
            ControleAction {
                id: horloge
                objectName: "nc-neutre-heure"
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: reperes.implicitWidth + (ile.galerie ? 16 : ile.cartouche ? 12 : 8)
                width: implicitWidth; height: ile.touche; padding: 0
                text: ile.libelleHorloge
                Accessible.description: Etat.heure + (meteo.visible ? " · " + meteo.text : "")
                    + (Modes.pastille ? " · " + Reglages.t("Mode Concentration actif", "Focus mode on") : "")
                onClicked: ile.activerHorloge()
                background: Rectangle {
                    radius: ile.galerie ? 9 : ile.cartouche ? 6 : height / 2
                    color: horloge.contientPointeur ? PetalePanneaux.rose : ile.galerie ? ile.papier : "transparent"
                    border.width: ile.galerie ? 1 : 0
                    border.color: PetalePanneaux.filet
                }
                contentItem: Item {
                    Row {
                        id: reperes
                        anchors.centerIn: parent; spacing: 6
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: ile.galerie
                            width: 21; height: 21; radius: 5
                            color: PetalePanneaux.rose
                            Ico {
                                anchors.centerIn: parent
                                nom: "schedule"; taille: 14; color: ile.accent
                                Accessible.ignored: true
                            }
                        }
                        Libelle {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Etat.heure
                            font.pixelSize: ile.etroite ? 14 : ile.galerie ? 17 : ile.cartouche ? 16 : 15
                            font.weight: Font.DemiBold; font.features: ({ "tnum": 1 })
                        }
                        Libelle {
                            id: meteo
                            anchors.verticalCenter: parent.verticalCenter
                            visible: Etat.meteoPilule && ile.largeurMax >= 152
                            text: Etat.meteo.temp + "°"; color: PetalePanneaux.secondaire
                            font.pixelSize: 11; font.features: ({ "tnum": 1 })
                        }
                        Ico {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: Modes.pastille; nom: Modes.actifIcone; taille: 14
                            color: PetalePanneaux.sarcelle
                            Accessible.ignored: true
                        }
                    }
                    Rectangle {
                        visible: ile.cartouche && ile.totalActions > 0
                        anchors.right: parent.right; anchors.rightMargin: -3
                        anchors.verticalCenter: parent.verticalCenter
                        width: 1; height: 13; color: PetalePanneaux.filet
                    }
                }
            }
            Item {
                anchors.verticalCenter: parent.verticalCenter
                width: actions.implicitWidth; height: ile.touche
                visible: ile.totalActions > 0
                Rectangle {
                    visible: ile.galerie
                    anchors.fill: parent
                    anchors.leftMargin: -4; anchors.rightMargin: -4
                    radius: 9; color: ile.papier
                    border.width: 1; border.color: PetalePanneaux.filet
                }
                Row {
                    id: actions
                    spacing: ile.galerie ? 4 : 2
                    Bouton {
                        objectName: "nc-neutre-ouvrir-musique"
                        visible: ile.musique; actif: ile.page === "musique"
                        width: ile.touche + ile.largeurTitre
                        symbole: "music_note"; afficheSymbole: !ile.galerie
                        text: Reglages.t("Ouvrir le lecteur musical", "Open music player")
                        Accessible.description: Etat.titre
                        onClicked: ile.basculerPage("musique")
                        Loader {
                            active: ile.galerie && ile.musique
                            width: ile.touche - 10; height: width
                            x: 5; anchors.verticalCenter: parent.verticalCenter
                            sourceComponent: Rectangle {
                                radius: 5; color: PetalePanneaux.rose
                                Accessible.ignored: true
                                Image {
                                    id: pochetteCompacte
                                    anchors.fill: parent
                                    source: Etat.pochette
                                    clip: true
                                    sourceSize: Qt.size(64, 64)
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                }
                                Ico {
                                    anchors.centerIn: parent
                                    visible: pochetteCompacte.status !== Image.Ready
                                    nom: Etat.joue ? "graphic_eq" : "music_note"; taille: 14; color: ile.accent
                                }
                            }
                        }
                        Column {
                            x: ile.touche; width: Math.max(0, ile.largeurTitre - 5)
                            anchors.verticalCenter: parent.verticalCenter
                            visible: width > 0
                            Libelle {
                                id: titreCompact
                                width: parent.width; text: Etat.titre; font.pixelSize: 11
                                font.weight: ile.galerie ? Font.DemiBold : Font.Normal
                            }
                            Libelle {
                                id: artisteCompact
                                visible: ile.galerie && text !== ""
                                width: parent.width; text: Etat.artiste
                                color: PetalePanneaux.secondaire; font.pixelSize: 9
                            }
                        }
                        Rectangle {
                            visible: ile.galerie && ile.nombreActions > 1
                            anchors.left: parent.right; anchors.leftMargin: 1
                            anchors.verticalCenter: parent.verticalCenter
                            width: 1; height: 16; color: PetalePanneaux.filet
                        }
                    }
                    Bouton {
                        objectName: "nc-neutre-ouvrir-notifications"
                        visible: ile.notifications; actif: ile.page === "notifications"
                        width: ile.touche + ile.largeurCompte; symbole: "notifications"
                        text: Reglages.t("Ouvrir les notifications", "Open notifications")
                        Accessible.description: ile.nonLues ? ile.nonLues + Reglages.t(" non lues", " unread") : ""
                        onClicked: ile.basculerPage("notifications")
                        Libelle {
                            id: chiffre
                            x: ile.touche; width: ile.largeurCompte
                            anchors.verticalCenter: parent.verticalCenter
                            visible: width > 0; text: ile.compte; color: ile.accent; font.pixelSize: 10
                            font.features: ({ "tnum": 1 })
                        }
                        Rectangle {
                            visible: ile.nonLues > 0 && ile.largeurCompte === 0
                            x: ile.touche - 6; y: 3; width: 4; height: 4; radius: 2; color: ile.accent
                        }
                    }
                    Bouton {
                        visible: VpnEtat.indicateur; symbole: "shield_lock"; teinte: PetalePanneaux.sarcelle
                        text: Reglages.t("VPN connecté · Ouvrir les tunnels", "VPN connected · Manage tunnels")
                        onClicked: VpnEtat.demanderPanneau()
                    }
                    Bouton {
                        visible: ile.cloud; symbole: CloudEtat.envoie ? "cloud_upload" : "cloud"
                        text: CloudEtat.envoie ? Reglages.t("Cloud JARVIS : envoi en cours", "JARVIS Cloud: uploading") : "Cloud JARVIS"
                        onClicked: CloudEtat.basculerPanneau()
                    }
                    PastilleAppel {
                        id: pastilleAppel
                        anchors.verticalCenter: parent.verticalCenter
                        visible: ile.montreAppel
                        variante: ile.variante
                        compacte: ile.largeurMax < 300 || ile.montreAgents
                        hauteur: Math.min(22, ile.touche)
                        onActiver: ile.ouvrirAppel()
                    }
                    PastilleAgents {
                        id: pastilleAgents
                        anchors.verticalCenter: parent.verticalCenter
                        visible: ile.montreAgents
                        variante: ile.variante
                        compacte: ile.largeurMax < 260
                        hauteur: Math.min(22, ile.touche)
                        actif: !!(Agents.panneauOuvert ?? false)
                        onActiver: source => ile.basculerAgents(source)
                    }
                }
            }
        }
    }

    Item {
        id: carte
        objectName: "nc-neutre-carte"
        anchors.horizontalCenter: parent.horizontalCenter; y: ile.hauteurRepos
        width: ile.largeurCarte; height: Math.max(0, ile.height - y)
        visible: ile.dessineCarte && height > 0
        enabled: ile.deployee && ile.width >= width - 1 && height >= ile.hauteurEntete
        Rectangle {
            visible: ile.galerie
            anchors.fill: parent
            radius: 12; color: ile.papier
            border.width: 1; border.color: PetalePanneaux.filet
        }
        Rectangle {
            visible: !ile.cartouche && !ile.galerie
            x: ile.margeCarte; width: Math.max(0, parent.width - 2 * x)
            height: 1; color: PetalePanneaux.filet
        }
        Libelle {
            x: ile.margeCarte; width: Math.max(0, fermer.x - x - 4); height: ile.hauteurEntete
            text: ile.dernierePage === "musique" ? Reglages.t("Lecteur", "Player") : "Notifications"
            color: ile.galerie ? PetalePanneaux.encre : ile.accent
            font.pixelSize: ile.etroite ? 12 : ile.galerie ? 17 : 14; font.weight: Font.DemiBold
            font.capitalization: ile.cartouche ? Font.AllUppercase : Font.MixedCase
            font.letterSpacing: ile.cartouche ? 1.2 : 0
            Accessible.role: Accessible.Heading
        }
        Bouton {
            id: fermer
            objectName: "nc-neutre-replier"
            x: Math.max(0, parent.width - ile.margeCarte - width); y: (ile.hauteurEntete - height) / 2
            symbole: "expand_less"; text: Reglages.t("Replier l’île", "Collapse island")
            onClicked: ile.replier()
        }
        Loader {
            id: contenu
            x: ile.margeCarte; y: ile.hauteurEntete
            width: Math.max(1, parent.width - 2 * x)
            active: ile.dessineCarte
            enabled: carte.height >= y + height - 1
            sourceComponent: ContenuIleContextuel {
                neutre: true
                variante: ile.variante
                page: ile.deployee ? ile.page : ile.dernierePage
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
        property bool actif: false
        property bool afficheSymbole: true
        property color teinte: ile.accent
        width: ile.touche; height: ile.touche; padding: 0
        Accessible.name: text
        background: Rectangle {
            radius: ile.cartouche || ile.galerie ? 6 : height / 2
            color: bouton.actif || bouton.contientPointeur ? PetalePanneaux.rose : "transparent"
        }
        contentItem: Item {
            Ico {
                visible: bouton.afficheSymbole
                x: (ile.touche - width) / 2; anchors.verticalCenter: parent.verticalCenter
                nom: bouton.symbole; taille: 15; width: taille; color: bouton.teinte
                Accessible.ignored: true
            }
        }
    }
}
