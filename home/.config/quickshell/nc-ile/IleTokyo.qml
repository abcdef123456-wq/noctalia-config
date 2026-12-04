pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes

CapsuleIle {
    id: ile
    required property int hauteurRepos
    required property bool agrandie
    required property bool terminal
    readonly property bool repliee: page === ""
    readonly property bool quai: variante === "quai-de-nuit"
    readonly property bool ticket: variante === "ticket-shinjuku"
    readonly property bool panneau: variante === "panneau-de-ligne"
    readonly property bool musique: Etat.aMusique && Etat.vues.includes("musique")
    readonly property bool notifications: !Partage.silence && Notifs.liste.length > 0 && Etat.vues.includes("notifications")
    readonly property bool cloud: CloudEtat.actif && CloudEtat.associe
    readonly property bool contexte: terminal || musique || notifications || VpnEtat.indicateur || cloud || Modes.pastille || ile.montreAppelIntegre || ile.montreAgentsIntegre
    badgeAgentsIntegre: pastilleAgents.visible
    ancreAgents: pastilleAgents
    readonly property real largeurLigne: Math.max(1, width - (agrandie ? 36 : 0))
    // Le panneau horaire reste sur l'axe tant que l'écran permet d'afficher les deux blocs.
    readonly property real largeurRepos: Math.min(largeurMax, ligne.width + (panneau && contexte ? signalisation.width + ligne.spacing : 0))
    readonly property Item zonePrincipale: panneau && !agrandie ? noyau : null
    readonly property Item zoneContexte: panneau && !agrandie && contexte ? signalisation : null
    readonly property Item zoneCarte: panneau && carte.active && carte.height > 0 ? carte : null
    implicitWidth: repliee ? largeurRepos : Math.min(largeurMax, Math.max(largeurRepos, panneau ? 344 : 366))
    implicitHeight: repliee ? hauteurRepos : carte.y + (carte.item?.implicitHeight ?? 0)
    objectName: "nc-tokyo-" + variante

    component Bloc: Rectangle {
        color: PetalePanneaux.papier
        border.color: PetalePanneaux.filet
        radius: Math.min(5, width / 2, height / 2)
    }
    component Libelle: Texte {
        color: PetalePanneaux.encre; font.family: PetalePanneaux.corps
        font.capitalization: Font.MixedCase; font.pixelSize: 12
    }
    component Touche: ControleAction {
        id: touche
        property bool selectionnee: false
        anchors.verticalCenter: parent.verticalCenter
        height: Math.max(1, ile.hauteurRepos - 8); padding: 0
        background: Rectangle {
            radius: 4
            color: touche.selectionnee || touche.contientPointeur ? PetalePanneaux.rose : "transparent"
        }
    }
    component ToucheIcone: Touche {
        id: touche
        required property string glyphe
        width: 23
        contentItem: Ico { nom: touche.glyphe; taille: 15; color: PetalePanneaux.accent }
    }
    component FondCliquable: MouseArea {
        cursorShape: Qt.PointingHandCursor
        onClicked: ile.ouvrirControle()
    }

    Loader {
        active: !ile.panneau
        width: ile.largeurLigne; height: ile.height
        sourceComponent: Shape {
            id: profil
            objectName: ile.quai ? "nc-tokyo-toit" : "nc-tokyo-decoupe"
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: PetalePanneaux.filet; strokeWidth: 1
                fillColor: PetalePanneaux.papier
                PathSvg {
                    path: {
                        const x = Math.max(.5, profil.width - .5), y = Math.max(.5, profil.height - .5)
                        const s = Math.min(9, x / 22, y / 6)
                        if (ile.quai) {
                            const b = .5 + s * .9, p = Math.min(12, x / 7, y / 4)
                            return `M .5 ${b} H ${2*s} v ${-s*.55} h ${2*s} v ${s*.55} h ${s} V .5 h ${3*s} V ${b} h ${s} v ${-s*.4} h ${2*s} v ${s*.4}
                                H ${x-3*s} v ${-s*.4} h ${2*s} v ${s*.4} H ${x} V ${y-p} L ${x-p} ${y} H ${p} L .5 ${y-p} Z`
                        }
                        const r = Math.min(6, x / 6, y / 6), n = Math.min(5, r)
                        const m = ile.repliee ? (y + .5) / 2 : Math.min(38, y / 2)
                        return `M ${r} .5 H ${x-r} Q ${x} .5 ${x} ${r} V ${m-n} Q ${x-2*n} ${m} ${x} ${m+n}
                            V ${y-r} Q ${x} ${y} ${x-r} ${y} H ${r} Q .5 ${y} .5 ${y-r} V ${m+n} Q ${.5+2*n} ${m} .5 ${m-n} V ${r} Q .5 .5 ${r} .5 Z`
                    }
                }
            }
            Rectangle {
                visible: ile.quai
                x: Math.min(22, parent.width / 6); y: parent.height - 4
                width: Math.min(60, parent.width / 3); height: 1
                color: Qt.alpha(PetalePanneaux.accent, .78)
            }
        }
    }
    FondCliquable {
        enabled: ile.repliee && !ile.panneau
        width: ile.largeurLigne; height: ile.hauteurRepos
    }

    Row {
        id: ligne
        visible: ile.repliee || ile.panneau
        height: ile.hauteurRepos
        spacing: ile.panneau ? 7 : 0
        readonly property real largeurPeinte: width * scale
        x: ile.panneau ? Math.max(0, Math.min(ile.largeurLigne - largeurPeinte, (ile.width - noyau.width * scale) / 2))
            : (ile.largeurLigne - largeurPeinte) / 2
        scale: Math.min(1, ile.largeurLigne / Math.max(1, width))
        transformOrigin: Item.Left
        Item {
            id: noyau
            width: horloge.implicitWidth + (ile.panneau ? 22 : 36)
            height: ligne.height
            Bloc { visible: ile.panneau; anchors.fill: parent }
            FondCliquable { enabled: ile.panneau; anchors.fill: parent }
            Touche {
                objectName: "nc-tokyo-heure"
                anchors.horizontalCenter: parent.horizontalCenter
                width: horloge.implicitWidth + 4
                text: Reglages.t("Ouvrir le Centre de contrôle", "Open Control Center")
                Accessible.description: Etat.heure
                onClicked: ile.ouvrirControle()
                contentItem: Row {
                    id: horloge
                    spacing: 5
                    Ico { anchors.verticalCenter: parent.verticalCenter; nom: ile.quai ? "linear_scale" : ile.ticket ? "confirmation_number" : "view_week"; taille: 15; color: PetalePanneaux.accent }
                    Libelle {
                        anchors.verticalCenter: parent.verticalCenter; text: Etat.heure
                        font.family: PetalePanneaux.mono; font.pixelSize: 17; font.weight: Font.DemiBold
                    }
                    Libelle {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: ile.largeurMax >= 320 && Reglages.val("ILE_DATE", "oui") !== "non"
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
            id: signalisation
            visible: ile.contexte
            width: actions.implicitWidth + (ile.panneau ? 16 : 12)
            height: ligne.height
            Bloc { visible: ile.panneau; anchors.fill: parent; color: PetalePanneaux.fondDoux }
            FondCliquable { enabled: ile.panneau; anchors.fill: parent }
            Row {
                id: actions
                x: ile.panneau ? 8 : 0; height: parent.height; spacing: 4
                Rectangle { visible: !ile.panneau; anchors.verticalCenter: parent.verticalCenter; width: 1; height: 13; color: PetalePanneaux.filet }
                Row {
                    visible: ile.terminal
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    Ico { anchors.verticalCenter: parent.verticalCenter; nom: "terminal"; taille: 15; color: PetalePanneaux.accent }
                    Libelle {
                        objectName: "nc-tokyo-commande"
                        anchors.verticalCenter: parent.verticalCenter; text: Terminal.commandeAffichee
                        width: Math.min(100, implicitWidth, Math.max(0, ile.largeurMax - 186)); visible: width > 0
                    }
                    Libelle {
                        anchors.verticalCenter: parent.verticalCenter; text: Terminal.dureeTexte
                        font.family: PetalePanneaux.mono; color: PetalePanneaux.accent
                    }
                }
                Touche {
                    objectName: "nc-tokyo-ouvrir-musique"
                    visible: ile.musique; width: morceau.implicitWidth + 6; selectionnee: ile.page === "musique"
                    text: Reglages.t("Ouvrir la musique", "Open music"); Accessible.description: Etat.titre
                    onClicked: ile.basculerPage("musique")
                    contentItem: Row {
                        id: morceau
                        x: 3; spacing: 4
                        Ico { anchors.verticalCenter: parent.verticalCenter; nom: "music_note"; taille: 15; color: PetalePanneaux.accent }
                        Libelle {
                            anchors.verticalCenter: parent.verticalCenter; text: Etat.titre
                            width: Math.min(110, implicitWidth, Math.max(0, ile.largeurMax - 208)); visible: width > 0
                        }
                    }
                }
                ToucheIcone {
                    objectName: "nc-tokyo-ouvrir-notifications"
                    visible: ile.notifications; glyphe: "notifications"; text: Reglages.t("Notifications", "Notifications")
                    selectionnee: ile.page === "notifications"
                    onClicked: ile.basculerPage("notifications")
                    Rectangle { visible: Notifs.nonLues > 0; anchors.right: parent.right; anchors.rightMargin: 2; y: 3; width: 4; height: width; radius: ile.quai ? 0 : 2; color: PetalePanneaux.accent }
                }
                ToucheIcone {
                    visible: VpnEtat.indicateur; glyphe: "shield_lock"; text: VpnEtat.libelle
                    onClicked: VpnEtat.demanderPanneau()
                }
                ToucheIcone {
                    visible: ile.cloud; glyphe: CloudEtat.envoie ? "cloud_upload" : "cloud"; text: "Cloud JARVIS"
                    onClicked: CloudEtat.basculerPanneau()
                }
                Ico { visible: Modes.pastille; anchors.verticalCenter: parent.verticalCenter; nom: Modes.actifIcone; taille: 13; color: PetalePanneaux.accent; Accessible.name: Reglages.t("Mode Concentration actif", "Focus mode on") }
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
        x: (ile.width - width) / 2
        y: ile.panneau ? ile.hauteurRepos + 8 : 0
        width: Math.min(ile.width, ile.panneau ? 344 : 366)
        height: Math.max(0, ile.height - y)
        clip: true
        sourceComponent: Item {
            implicitHeight: contenu.y + contenu.implicitHeight + (ile.quai ? 15 : 10)
            Bloc { objectName: "nc-tokyo-carte-detachee"; visible: ile.panneau; anchors.fill: parent }
            Item {
                id: entete
                x: Math.min(21, parent.width / 9)
                y: ile.quai ? 8 : 3; width: Math.max(0, parent.width - 2 * x); height: 35
                readonly property bool icone: !ile.panneau && width >= 125
                Ico {
                    visible: entete.icone
                    anchors.verticalCenter: parent.verticalCenter
                    nom: ile.page === "musique" ? "music_note" : "notifications"; taille: 16; color: PetalePanneaux.accent
                }
                Libelle {
                    x: entete.icone ? 21 : ile.panneau ? fermer.width : 0
                    width: Math.max(0, fermer.x - x)
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: ile.panneau ? Text.AlignHCenter : Text.AlignLeft
                    text: ile.page === "musique" ? Reglages.t("À l’écoute", "Now playing") : Reglages.t("Notifications", "Notifications")
                    font.family: PetalePanneaux.mono; font.pixelSize: 18; font.weight: Font.DemiBold
                    Accessible.role: Accessible.Heading
                }
                ToucheIcone {
                    id: fermer
                    objectName: "nc-tokyo-replier"; anchors.right: parent.right
                    glyphe: "keyboard_arrow_up"; text: ile.libelleHorloge
                    onClicked: ile.replier()
                }
                Rectangle { visible: !ile.ticket; anchors.bottom: parent.bottom; width: parent.width; height: 1; color: PetalePanneaux.filet }
                Shape {
                    visible: ile.ticket; anchors.bottom: parent.bottom; width: parent.width; height: 1
                    ShapePath {
                        fillColor: "transparent"; strokeColor: PetalePanneaux.filet
                        strokeStyle: ShapePath.DashLine; dashPattern: [3, 3]; capStyle: ShapePath.FlatCap
                        startY: .5
                        PathLine { x: entete.width; y: .5 }
                    }
                }
            }
            ContenuIleContextuel {
                id: contenu
                x: entete.x; y: entete.y + entete.height + 5; width: entete.width
                variante: ile.variante; page: ile.page; tokyo: true
            }
        }
    }
}
