pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes

CapsuleIle {
    id: ile
    required property int hauteurRepos
    required property bool agrandie
    required property int dureeEntree
    readonly property bool repliee: page === ""
    readonly property bool arche: variante === "penombre"
    readonly property bool velours: variante === "velours"
    readonly property bool musique: Etat.aMusique && Etat.vues.includes("musique")
    readonly property bool notifications: Notifs.liste.length > 0 && !Partage.silence && Etat.vues.includes("notifications")
    readonly property bool cloud: CloudEtat.actif && CloudEtat.associe
    readonly property bool activites: musique || notifications || VpnEtat.indicateur || cloud || Modes.pastille || ile.montreAppelIntegre || ile.montreAgentsIntegre
    badgeAgentsIntegre: pastilleAgents.visible
    ancreAgents: pastilleAgents
    readonly property int marge: largeurMax < 220 ? 7 : 15
    readonly property int espaceCarte: velours ? hauteurRepos + 5 : 0
    readonly property real largeurRepos: Math.min(largeurMax, ligne.implicitWidth)
    readonly property Item zonePrincipale: velours && !agrandie ? blocHorloge : null
    readonly property Item zoneContexte: velours && !agrandie && blocActivites.visible ? blocActivites : null
    readonly property Item zoneCarte: velours ? carte.item : null
    implicitWidth: repliee ? largeurRepos : Math.min(largeurMax, Math.max(largeurRepos, velours ? 332 : 352))
    implicitHeight: repliee ? hauteurRepos : espaceCarte + (carte.item?.implicitHeight ?? 0)
    objectName: "nc-dracula-" + variante

    Arche {
        visible: ile.arche && ile.repliee
        width: parent.width; height: ile.hauteurRepos
        compact: true
    }

    component Arche: Shape {
        id: cadre
        property bool compact: false
        preferredRendererType: Shape.CurveRenderer
        readonly property real droite: Math.max(.5, width - .5)
        readonly property real bas: Math.max(.5, height - .5)
        readonly property real coin: Math.min(compact ? 13 : 16, width / 4, height / 4)
        readonly property real retombee: Math.min(compact ? 26 : 36, height - .5 - coin)
        ShapePath {
            fillColor: PetalePanneaux.papier
            strokeColor: PetalePanneaux.filet
            startX: .5; startY: cadre.retombee
            PathCubic {
                x: cadre.droite; y: cadre.retombee
                control1X: .5; control1Y: 1 - cadre.retombee / 3
                control2X: cadre.droite; control2Y: control1Y
            }
            PathLine { x: cadre.droite; y: cadre.bas - cadre.coin }
            PathQuad { x: cadre.droite - cadre.coin; y: cadre.bas; controlX: cadre.droite; controlY: cadre.bas }
            PathLine { x: .5 + cadre.coin; y: cadre.bas }
            PathQuad { x: .5; y: cadre.bas - cadre.coin; controlX: .5; controlY: cadre.bas }
            PathLine { x: .5; y: cadre.retombee }
        }
    }

    component Sceau: Shape {
        id: sceau
        preferredRendererType: Shape.CurveRenderer
        property bool compact: false
        readonly property real droite: Math.max(.5, width - .5)
        readonly property real bas: Math.max(.5, height - .5)
        readonly property real coin: Math.min(15, width / 4)
        readonly property real biseau: Math.min(compact ? 11 : 13, height / 2)
        ShapePath {
            fillColor: PetalePanneaux.papier
            strokeColor: PetalePanneaux.filet
            startX: .5 + sceau.coin; startY: .5
            PathLine { x: sceau.droite - sceau.coin; y: .5 }
            PathLine { x: sceau.droite; y: .5 + sceau.biseau }
            PathLine { x: sceau.droite; y: sceau.bas - sceau.biseau }
            PathLine { x: sceau.droite - sceau.coin; y: sceau.bas }
            PathLine { x: .5 + sceau.coin; y: sceau.bas }
            PathLine { x: .5; y: sceau.bas - sceau.biseau }
            PathLine { x: .5; y: .5 + sceau.biseau }
            PathLine { x: .5 + sceau.coin; y: .5 }
        }
    }
    Sceau {
        visible: !ile.velours && !ile.arche && ile.repliee
        width: parent.width; height: ile.hauteurRepos
        compact: true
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
        anchors.verticalCenter: parent.verticalCenter
        height: Math.max(1, ile.hauteurRepos - (ile.arche && ile.repliee ? 9 : 4))
        padding: 0
        background: Rectangle {
            radius: 6
            color: bouton.contientPointeur || bouton.activeFocus ? PetalePanneaux.rose : "transparent"
        }
    }
    component ActionIcone: Bouton {
        id: action
        required property string glyphe
        width: 22
        contentItem: Ico { nom: action.glyphe; taille: 14; color: PetalePanneaux.accent }
    }

    Row {
        id: ligne
        visible: ile.repliee || ile.velours
        readonly property real disponible: Math.min(ile.implicitWidth, Math.max(1, ile.width - (ile.agrandie ? 38 : 0)))
        scale: Math.min(1, disponible / Math.max(1, implicitWidth))
        transformOrigin: Item.Left
        x: !ile.repliee ? Math.max(0, ile.width - implicitWidth * scale) : Math.max(0, (ile.width - implicitWidth * scale) / 2)
        y: ile.arche ? 3 : 0
        height: ile.hauteurRepos
        spacing: ile.velours ? 6 : 0

        Item {
            id: blocHorloge
            height: parent.height; width: heure.width + ile.marge * (ile.velours || !ile.activites ? 2 : 1)
            Rectangle {
                visible: ile.velours; anchors.fill: parent
                radius: height / 2; color: PetalePanneaux.papier; border.color: PetalePanneaux.filet
            }
            Bouton {
                id: heure
                objectName: "nc-dracula-heure"
                x: ile.marge; width: horloge.implicitWidth + 3
                text: Reglages.t("Ouvrir le Centre de contrôle", "Open Control Center")
                Accessible.description: Etat.heure
                onClicked: ile.ouvrirControle()
                contentItem: Row {
                    id: horloge
                    spacing: 4
                    Ico {
                        anchors.verticalCenter: parent.verticalCenter
                        nom: ile.arche ? "dark_mode" : ile.velours ? "view_week" : "diamond"
                        taille: 14; color: PetalePanneaux.accent
                    }
                    Libelle {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Etat.heure; font.family: PetalePanneaux.titre
                        font.weight: Font.DemiBold; font.pixelSize: 17; font.features: ({ "tnum": 1 })
                    }
                    Libelle {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: ile.largeurMax >= 300 && Reglages.val("ILE_DATE", "oui") !== "non"
                        text: Etat.dateCourte; color: PetalePanneaux.secondaire
                    }
                    Ico {
                        anchors.verticalCenter: parent.verticalCenter; visible: Etat.meteoPilule
                        nom: Etat.meteo.icone ?? "partly_cloudy_day"; taille: 13; color: PetalePanneaux.secondaire
                    }
                    Libelle {
                        anchors.verticalCenter: parent.verticalCenter; visible: Etat.meteoPilule
                        text: (Etat.meteo.temp ?? "") + "°"; color: PetalePanneaux.secondaire
                    }
                }
            }
        }
        Item {
            id: blocActivites
            visible: ile.activites
            height: parent.height
            width: activite.implicitWidth + (ile.velours ? 18 : ile.marge + 4)
            Rectangle {
                visible: ile.velours; anchors.fill: parent
                radius: height / 2; color: PetalePanneaux.fondDoux; border.color: PetalePanneaux.filet
            }
            Row {
                id: activite
                x: ile.velours ? 9 : 4
                height: parent.height; spacing: 3
                Rectangle {
                    visible: !ile.velours
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1; height: 12; color: PetalePanneaux.filet
                }
                Bouton {
                    objectName: "nc-dracula-ouvrir-musique"
                    visible: ile.musique; width: morceau.implicitWidth + 4
                    text: Reglages.t("Ouvrir la musique", "Open music")
                    Accessible.description: Etat.titre
                    onClicked: ile.basculerPage("musique")
                    contentItem: Row {
                        id: morceau
                        spacing: 4
                        Ico { anchors.verticalCenter: parent.verticalCenter; nom: "music_note"; taille: 14; color: PetalePanneaux.accent }
                        Libelle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(96, implicitWidth, Math.max(0, ile.largeurMax - 170)); visible: width > 0
                            text: Etat.titre
                        }
                    }
                }
                ActionIcone {
                    objectName: "nc-dracula-ouvrir-notifications"
                    visible: ile.notifications; glyphe: "notifications"; text: "Notifications"
                    onClicked: ile.basculerPage("notifications")
                    Rectangle {
                        visible: Notifs.nonLues > 0
                        anchors.top: parent.top; anchors.topMargin: 3; anchors.right: parent.right; anchors.rightMargin: 3
                        width: 4; height: width; radius: width / 2; color: PetalePanneaux.accent
                    }
                }
                ActionIcone {
                    visible: VpnEtat.indicateur; glyphe: "shield_lock"; text: VpnEtat.libelle
                    onClicked: VpnEtat.demanderPanneau()
                }
                ActionIcone {
                    visible: ile.cloud; glyphe: CloudEtat.envoie ? "cloud_upload" : "cloud"; text: "Cloud JARVIS"
                    onClicked: CloudEtat.basculerPanneau()
                }
                Ico {
                    visible: Modes.pastille; anchors.verticalCenter: parent.verticalCenter
                    nom: Modes.actifIcone; taille: 13; color: PetalePanneaux.accent
                    Accessible.name: Reglages.t("Mode Concentration actif", "Focus mode on")
                }
                PastilleAppel {
                    id: pastilleAppel
                    anchors.verticalCenter: parent.verticalCenter
                    visible: ile.montreAppelIntegre
                    variante: ile.variante
                    compacte: ile.largeurMax < 300 || ile.montreAgentsIntegre
                    hauteur: Math.max(20, ile.hauteurRepos - (ile.arche ? 10 : 6))
                    onActiver: ile.ouvrirAppel()
                }
                PastilleAgents {
                    id: pastilleAgents
                    anchors.verticalCenter: parent.verticalCenter
                    visible: ile.montreAgentsIntegre
                    variante: ile.variante
                    compacte: ile.largeurMax < 260
                    hauteur: Math.max(20, ile.hauteurRepos - (ile.arche ? 10 : 6))
                    actif: !!(Agents.panneauOuvert ?? false)
                    onActiver: source => ile.basculerAgents(source)
                }
            }
        }
    }
    Loader {
        active: !ile.repliee
        id: carte
        x: Math.max(0, (ile.width - width) / 2); y: ile.espaceCarte
        width: ile.implicitWidth
        sourceComponent: Item {
            id: panneau
            implicitHeight: contenu.y + contenu.implicitHeight + 9
            readonly property int retrait: Math.min(Math.floor(width / 5), ile.marge + 4)
            readonly property int decalage: ile.velours ? 9 : 0
            readonly property bool glisse: ile.velours && ile.dureeEntree > 0
            transform: Translate {
                x: panneau.glisse ? panneau.decalage * (1 - panneau.opacity) : 0
                y: panneau.glisse ? -panneau.decalage * (1 - panneau.opacity) : 0
            }
            NumberAnimation on opacity {
                from: 0; to: 1; duration: ile.dureeEntree; easing.type: Easing.OutCubic
                running: panneau.glisse
            }
            Arche { visible: ile.arche; anchors.fill: parent }
            Sceau { visible: !ile.arche && !ile.velours; anchors.fill: parent }
            Rectangle {
                visible: ile.velours; anchors.fill: parent
                radius: Math.min(17, width / 2); color: PetalePanneaux.papier; border.color: PetalePanneaux.filet
            }
            Item {
                id: entete
                x: panneau.retrait; width: Math.max(0, parent.width - 2 * x)
                height: ile.arche ? 45 : 35
                Ico {
                    visible: entete.width >= 120
                    x: ile.arche ? (entete.width - width) / 2 : 0
                    y: ile.arche ? 8 : (entete.height - height) / 2
                    nom: ile.arche ? "dark_mode" : ile.page === "musique" ? "music_note" : "notifications"
                    taille: ile.arche ? 12 : 15; color: PetalePanneaux.accent
                }
                Libelle {
                    x: ile.arche ? fermer.width : entete.width >= 120 ? 22 : 0
                    width: Math.max(0, fermer.x - x)
                    anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: ile.arche ? 6 : 0
                    horizontalAlignment: ile.arche ? Text.AlignHCenter : Text.AlignLeft
                    text: ile.page === "musique" ? Reglages.t("À l’écoute", "Now playing") : "Notifications"
                    font.family: PetalePanneaux.titre; font.pixelSize: 19; font.weight: Font.DemiBold
                    Accessible.role: Accessible.Heading
                }
                ActionIcone {
                    id: fermer
                    objectName: "nc-dracula-replier"; anchors.right: parent.right
                    anchors.verticalCenterOffset: ile.arche ? 6 : 0
                    glyphe: "keyboard_arrow_down"; text: ile.libelleHorloge
                    onClicked: ile.replier()
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: PetalePanneaux.filet }
            }
            ContenuIleContextuel {
                id: contenu
                x: entete.x; y: entete.height + 4; width: entete.width
                variante: ile.variante; page: ile.page; dracula: true
            }
        }
    }
}
