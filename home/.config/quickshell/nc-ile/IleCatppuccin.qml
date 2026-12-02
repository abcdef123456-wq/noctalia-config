pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes

CapsuleIle {
    id: ile
    required property int hauteurRepos
    required property bool agrandie
    readonly property bool repliee: page === ""
    readonly property bool mousse: variante === "mousse"
    readonly property bool confettis: variante === "confettis"
    readonly property bool musique: Etat.aMusique && Etat.vues.includes("musique")
    readonly property bool notifications: !Partage.silence && Notifs.liste.length > 0 && Etat.vues.includes("notifications")
    readonly property bool cloud: CloudEtat.actif && CloudEtat.associe
    readonly property bool activites: musique || notifications || VpnEtat.indicateur || cloud || Modes.pastille || ile.montreAppelIntegre || ile.montreAgentsIntegre
    badgeAgentsIntegre: pastilleAgents.visible
    ancreAgents: pastilleAgents
    readonly property int marge: largeurMax < 200 ? 6 : 12
    readonly property real largeurRepos: Math.min(largeurMax, ligne.implicitWidth)
    readonly property Item zonePrincipale: confettis && !agrandie ? noyau : null
    readonly property Item zoneContexte: confettis && !agrandie && activites ? bulle : null
    readonly property Item zoneCarte: confettis ? carte.item : null
    implicitWidth: repliee ? largeurRepos : Math.min(largeurMax, Math.max(largeurRepos, confettis ? 332 : 358))
    implicitHeight: repliee ? hauteurRepos : carte.y + (carte.item?.implicitHeight ?? 0)
    objectName: "nc-catppuccin-" + variante

    component Cadre: Item {
        id: cadre
        required property bool compact
        readonly property real droite: Math.max(.5, width - .5)
        readonly property real bas: Math.max(.5, height - .5)
        readonly property real coin: Math.min(12, width / 4, height / 3)
        readonly property real sommet: Math.min(7, height / 4)
        readonly property real rayon: Math.min(compact ? height / 2 : ile.confettis ? 17 : 26, width / 2, height / 2)
        Loader {
            anchors.fill: parent
            sourceComponent: ile.mousse ? nuage : coque
        }
        Component {
            id: nuage
            Shape {
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: PetalePanneaux.papier; strokeColor: PetalePanneaux.filet
                    startX: .5; startY: cadre.sommet + cadre.coin
                    PathCubic { x: cadre.width * .18; y: 1.5; control1X: .5; control1Y: 3; control2X: cadre.width * .09; control2Y: 5 }
                    PathCubic { x: cadre.width * .80; y: 1.5; control1X: cadre.width * .25; control1Y: 0; control2X: cadre.width * .72; control2Y: 8 }
                    PathCubic { x: cadre.droite; y: cadre.sommet + cadre.coin; control1X: cadre.width * .91; control1Y: 0; control2X: cadre.droite; control2Y: 5 }
                    PathLine { x: cadre.droite; y: cadre.bas - cadre.coin }
                    PathQuad { x: cadre.droite - cadre.coin; y: cadre.bas; controlX: cadre.droite; controlY: cadre.bas }
                    PathLine { x: .5 + cadre.coin; y: cadre.bas }
                    PathQuad { x: .5; y: cadre.bas - cadre.coin; controlX: .5; controlY: cadre.bas }
                    PathLine { x: .5; y: cadre.sommet + cadre.coin }
                }
            }
        }
        Component {
            id: coque
            Rectangle {
                radius: cadre.rayon; color: PetalePanneaux.papier; border.color: PetalePanneaux.filet
                Rectangle {
                    visible: !ile.confettis
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 2; width: Math.max(0, parent.width - cadre.rayon * 2); height: 2; radius: 1
                    color: PetalePanneaux.accent
                }
            }
        }
    }

    component Libelle: Texte {
        color: PetalePanneaux.encre
        font.family: PetalePanneaux.corps
        font.capitalization: Font.MixedCase
        font.pixelSize: 12
        elide: Text.ElideRight
    }
    component Touche: ControleAction {
        id: touche
        anchors.verticalCenter: parent.verticalCenter
        height: Math.max(1, ile.hauteurRepos - 6)
        padding: 0
        background: Rectangle {
            radius: height / 2
            color: touche.contientPointeur || touche.activeFocus ? PetalePanneaux.rose : "transparent"
        }
    }
    component ToucheIcone: Touche {
        id: action
        required property string glyphe
        width: 21
        contentItem: Ico { nom: action.glyphe; taille: 14; color: PetalePanneaux.accent }
    }

    Cadre {
        visible: ile.repliee && !ile.confettis
        width: parent.width; height: ile.hauteurRepos; compact: true
    }
    Row {
        id: ligne
        visible: ile.repliee || ile.confettis
        readonly property real disponible: Math.min(ile.largeurRepos, Math.max(1, ile.width - (ile.agrandie ? 38 : 0)))
        width: implicitWidth; height: ile.hauteurRepos
        x: (ile.width - width * scale) / 2
        scale: Math.min(1, disponible / Math.max(1, width)); transformOrigin: Item.Left
        spacing: ile.confettis ? 6 : 0
        Item {
            id: noyau
            width: heure.width + ile.marge * (ile.confettis || !ile.activites ? 2 : 1)
            height: parent.height
            Rectangle {
                visible: ile.confettis; anchors.fill: parent
                radius: height / 2; color: PetalePanneaux.papier; border.color: PetalePanneaux.filet
            }
            Touche {
                id: heure
                objectName: "nc-catppuccin-heure"
                x: ile.marge; width: horloge.implicitWidth + 3
                anchors.verticalCenterOffset: ile.mousse ? 1 : 0
                text: Reglages.t("Ouvrir le Centre de contrôle", "Open Control Center")
                Accessible.description: Etat.heure
                onClicked: ile.ouvrirControle()
                contentItem: Row {
                    id: horloge
                    spacing: 5
                    Ico { anchors.verticalCenter: parent.verticalCenter; nom: ile.mousse ? "cloud" : ile.confettis ? "scatter_plot" : "waves"; taille: 14; color: PetalePanneaux.accent }
                    Libelle {
                        anchors.verticalCenter: parent.verticalCenter; text: Etat.heure
                        font.pixelSize: 17; font.weight: Font.DemiBold; font.features: ({ "tnum": 1 })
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
            id: bulle
            visible: ile.activites
            width: activite.implicitWidth + (ile.confettis ? 16 : ile.marge + 3); height: parent.height
            Rectangle {
                objectName: "nc-catppuccin-bulle"
                visible: ile.confettis; anchors.fill: parent
                radius: height / 2; color: PetalePanneaux.fondDoux; border.color: PetalePanneaux.filet
            }
            Row {
                id: activite
                x: ile.confettis ? 8 : 3; y: ile.mousse ? 1 : 0
                height: parent.height; spacing: 4
                Rectangle {
                    visible: !ile.confettis
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1; height: 12; color: PetalePanneaux.filet
                }
                Touche {
                    objectName: "nc-catppuccin-ouvrir-musique"
                    visible: ile.musique; width: morceau.implicitWidth + 4
                    text: Reglages.t("Ouvrir la musique", "Open music"); Accessible.description: Etat.titre
                    onClicked: ile.basculerPage("musique")
                    contentItem: Row {
                        id: morceau
                        spacing: 4
                        Ico { anchors.verticalCenter: parent.verticalCenter; nom: "music_note"; taille: 14; color: PetalePanneaux.accent }
                        Libelle {
                            anchors.verticalCenter: parent.verticalCenter; text: Etat.titre
                            width: Math.min(100, implicitWidth, Math.max(0, ile.largeurMax - 175)); visible: width > 0
                        }
                    }
                }
                ToucheIcone {
                    objectName: "nc-catppuccin-ouvrir-notifications"
                    visible: ile.notifications; glyphe: "notifications"; text: "Notifications"
                    onClicked: ile.basculerPage("notifications")
                    Rectangle {
                        visible: Notifs.nonLues > 0
                        anchors.right: parent.right; anchors.rightMargin: 2
                        y: 3; width: 4; height: width; radius: width / 2
                        color: PetalePanneaux.accent
                    }
                }
                ToucheIcone {
                    visible: VpnEtat.indicateur; glyphe: "shield_lock"; text: VpnEtat.libelle
                    onClicked: VpnEtat.demanderPanneau()
                }
                ToucheIcone {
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
                    hauteur: Math.max(20, ile.hauteurRepos - 8)
                    onActiver: ile.ouvrirAppel()
                }
                PastilleAgents {
                    id: pastilleAgents
                    anchors.verticalCenter: parent.verticalCenter
                    visible: ile.montreAgentsIntegre
                    variante: ile.variante
                    compacte: ile.largeurMax < 260
                    hauteur: Math.max(20, ile.hauteurRepos - 8)
                    actif: !!(Agents.panneauOuvert ?? false)
                    onActiver: source => ile.basculerAgents(source)
                }
            }
        }
    }

    Loader {
        id: carte
        active: !ile.repliee
        x: (ile.width - width) / 2; y: ile.confettis && active ? ile.hauteurRepos + 6 : 0
        width: ile.implicitWidth
        sourceComponent: Item {
            implicitHeight: contenu.y + contenu.implicitHeight + 10
            Cadre { anchors.fill: parent; compact: false }
            Item {
                id: entete
                x: Math.min(17, parent.width / 6); width: Math.max(0, parent.width - 2 * x)
                height: 39
                Ico {
                    visible: !ile.mousse && entete.width >= 120
                    anchors.verticalCenter: parent.verticalCenter
                    nom: ile.page === "musique" ? "music_note" : "notifications"
                    taille: 15; color: PetalePanneaux.accent
                }
                Libelle {
                    x: ile.mousse ? fermer.width : entete.width >= 120 ? 21 : 0
                    width: Math.max(0, fermer.x - x)
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: ile.mousse ? Text.AlignHCenter : Text.AlignLeft
                    text: ile.page === "musique" ? Reglages.t("À l’écoute", "Now playing") : "Notifications"
                    font.pixelSize: 19; font.weight: Font.DemiBold
                    Accessible.role: Accessible.Heading
                }
                ToucheIcone {
                    id: fermer
                    objectName: "nc-catppuccin-replier"; anchors.right: parent.right
                    glyphe: "keyboard_arrow_up"; text: ile.libelleHorloge
                    onClicked: ile.replier()
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: PetalePanneaux.filet }
            }
            ContenuIleContextuel {
                id: contenu
                x: entete.x; y: entete.height + 5; width: entete.width
                variante: ile.variante; page: ile.page; catppuccin: true
            }
        }
    }
}
