pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes

CapsuleIle {
    id: ile
    required property int hauteurRepos
    required property bool agrandie
    readonly property bool repliee: page === ""
    readonly property bool prisme: variante === "prisme-adaptatif"
    readonly property bool satellites: variante === "satellites"
    readonly property bool musique: Etat.aMusique && Etat.vues.includes("musique")
    readonly property bool notifications: !Partage.silence && Notifs.liste.length > 0 && Etat.vues.includes("notifications")
    readonly property bool cloud: CloudEtat.actif && CloudEtat.associe
    readonly property bool activites: musique || notifications || VpnEtat.indicateur || cloud || Modes.pastille || ile.montreAppelIntegre || ile.montreAgentsIntegre
    badgeAgentsIntegre: pastilleAgents.visible
    ancreAgents: pastilleAgents
    readonly property int marge: largeurMax < 240 ? 7 : 12
    readonly property real largeurLigne: Math.max(1, width - (agrandie ? 36 : 0))
    // Au large, garder la capsule de l'heure sur l'axe de l'écran. À l'étroit, réserver d'abord la place aux actions.
    readonly property real debord: satellites && activites ? ligne.width - noyau.width : 0
    readonly property real largeurRepos: Math.min(largeurMax, ligne.width + debord)
    readonly property Item zonePrincipale: satellites && !agrandie ? noyau : null
    readonly property Item zoneContexte: satellites && !agrandie && activites ? activite : null
    readonly property Item zoneCarte: satellites && carte.active && carte.height > 0 ? carte : null
    implicitWidth: repliee ? largeurRepos : Math.min(largeurMax, Math.max(largeurRepos, satellites ? 346 : 370))
    implicitHeight: repliee ? hauteurRepos : carte.y + (carte.item?.implicitHeight ?? 0)
    objectName: "nc-noctalia-" + variante

    component Surface: Rectangle {
        objectName: "nc-noctalia-surface"
        color: PetalePanneaux.papier
        border.width: 1; border.color: PetalePanneaux.filet
        radius: Math.min(27, width / 2, height / 2)
    }
    component Libelle: Texte {
        color: PetalePanneaux.encre; font.family: PetalePanneaux.corps
        font.capitalization: Font.MixedCase; font.pixelSize: 12
    }
    component Touche: ControleAction {
        id: touche
        property bool selectionnee: false
        anchors.verticalCenter: parent.verticalCenter
        height: Math.max(1, ile.hauteurRepos - 6); padding: 0
        background: Rectangle {
            radius: ile.prisme ? 3 : height / 2
            color: touche.selectionnee || touche.contientPointeur ? PetalePanneaux.rose : "transparent"
        }
    }
    component ToucheIcone: Touche {
        id: touche
        required property string glyphe
        width: 23
        contentItem: Ico { nom: touche.glyphe; taille: 15; color: PetalePanneaux.accent }
    }

    Surface {
        visible: !ile.prisme && !ile.satellites
        width: ile.largeurLigne; height: ile.height
        border.color: Qt.tint(PetalePanneaux.filet, Qt.alpha(PetalePanneaux.accent, .20))
    }
    Loader {
        active: ile.prisme
        width: ile.largeurLigne; height: ile.height
        sourceComponent: Shape {
            id: profil
            objectName: "nc-noctalia-biseaux"
            preferredRendererType: Shape.CurveRenderer
            readonly property real angle: Math.min(ile.repliee ? 10 : 16, width / 4, height / 3)
            ShapePath {
                strokeColor: PetalePanneaux.filet; strokeWidth: 1
                fillGradient: LinearGradient {
                    y2: Math.min(profil.height, ile.hauteurRepos * 1.5)
                    GradientStop { position: 0; color: Qt.tint(PetalePanneaux.fondDoux, Qt.alpha(PetalePanneaux.sarcelle, .10)) }
                    GradientStop { position: 1; color: PetalePanneaux.papier }
                }
                startX: profil.angle; startY: .5
                PathLine { x: profil.width - profil.angle; y: .5 }
                PathLine { x: profil.width - .5; y: profil.angle }
                PathLine { x: profil.width - .5; y: profil.height - profil.angle }
                PathLine { x: profil.width - profil.angle / 2; y: profil.height - .5 }
                PathLine { x: profil.angle / 2; y: profil.height - .5 }
                PathLine { x: .5; y: profil.height - profil.angle }
                PathLine { x: .5; y: profil.angle }
                PathLine { x: profil.angle; y: .5 }
            }
        }
    }

    Row {
        id: ligne
        visible: ile.repliee || ile.satellites
        height: ile.hauteurRepos
        readonly property real bloc: width * scale
        x: ile.satellites ? Math.max(0, Math.min(ile.largeurLigne - bloc, (ile.width - noyau.width * scale) / 2))
            : (ile.largeurLigne - bloc) / 2
        scale: Math.min(1, ile.largeurLigne / Math.max(1, width))
        transformOrigin: Item.Left
        spacing: ile.satellites ? 8 : 0
        Item {
            id: noyau
            width: horloge.implicitWidth + 2 * ile.marge + (ile.prisme ? 6 : 0)
            height: ligne.height
            Surface { visible: ile.satellites; anchors.fill: parent }
            Touche {
                id: heure
                objectName: "nc-noctalia-heure"
                anchors.horizontalCenter: parent.horizontalCenter
                width: horloge.implicitWidth + 4
                text: Reglages.t("Ouvrir le Centre de contrôle", "Open Control Center")
                Accessible.description: Etat.heure
                onClicked: ile.ouvrirControle()
                contentItem: Row {
                    id: horloge
                    spacing: 5
                    Ico { anchors.verticalCenter: parent.verticalCenter; nom: ile.prisme ? "diamond" : "adjust"; taille: 15; color: PetalePanneaux.accent }
                    Libelle {
                        anchors.verticalCenter: parent.verticalCenter; text: Etat.heure
                        font.pixelSize: 17; font.weight: Font.DemiBold; font.features: ({ "tnum": 1 })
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
            id: activite
            visible: ile.activites
            width: actions.implicitWidth + ile.marge + (ile.satellites ? 8 : ile.prisme ? 3 : 0)
            height: ligne.height
            Surface { visible: ile.satellites; anchors.fill: parent; color: PetalePanneaux.fondDoux }
            Row {
                id: actions
                x: ile.satellites ? 8 : 0; height: parent.height; spacing: 4
                Rectangle { visible: !ile.satellites; anchors.verticalCenter: parent.verticalCenter; width: 1; height: 12; color: PetalePanneaux.filet }
                Touche {
                    objectName: "nc-noctalia-ouvrir-musique"
                    visible: ile.musique; width: morceau.implicitWidth + 6; selectionnee: ile.page === "musique"
                    text: Reglages.t("Ouvrir la musique", "Open music"); Accessible.description: Etat.titre
                    onClicked: ile.basculerPage("musique")
                    contentItem: Row {
                        id: morceau
                        x: 3; spacing: 4
                        Ico { anchors.verticalCenter: parent.verticalCenter; nom: "music_note"; taille: 15; color: ile.prisme ? PetalePanneaux.sarcelle : PetalePanneaux.accent }
                        Libelle {
                            anchors.verticalCenter: parent.verticalCenter; text: Etat.titre
                            width: Math.min(116, implicitWidth, Math.max(0, ile.largeurMax - 218)); visible: width > 0
                        }
                    }
                }
                ToucheIcone {
                    objectName: "nc-noctalia-ouvrir-notifications"
                    visible: ile.notifications; glyphe: "notifications"; text: Reglages.t("Notifications", "Notifications")
                    selectionnee: ile.page === "notifications"
                    onClicked: ile.basculerPage("notifications")
                    Rectangle { visible: Notifs.nonLues > 0; anchors.right: parent.right; anchors.rightMargin: 2; y: 3; width: 4; height: width; radius: ile.prisme ? 0 : 2; color: PetalePanneaux.accent }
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
        y: ile.satellites ? ile.hauteurRepos + 8 : 0
        width: Math.min(ile.width, ile.implicitWidth, ile.satellites ? 346 : 370)
        height: Math.max(0, ile.height - y)
        clip: true
        sourceComponent: Item {
            implicitHeight: contenu.y + contenu.implicitHeight + 10
            Surface { visible: ile.satellites; anchors.fill: parent; radius: Math.min(17, width / 2, height / 2) }
            Item {
                id: entete
                x: Math.min(ile.prisme ? 20 : 19, parent.width / 8)
                y: 2; width: Math.max(0, parent.width - 2 * x); height: 35
                readonly property bool icone: (ile.prisme || ile.satellites) && width >= 120
                Ico {
                    visible: entete.icone
                    anchors.verticalCenter: parent.verticalCenter
                    nom: ile.page === "musique" ? "music_note" : "notifications"; taille: 16
                    color: ile.prisme ? PetalePanneaux.sarcelle : PetalePanneaux.accent
                }
                Libelle {
                    x: entete.icone ? 21 : ile.prisme || ile.satellites ? 0 : fermer.width
                    width: Math.max(0, fermer.x - x)
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: ile.prisme || ile.satellites ? Text.AlignLeft : Text.AlignHCenter
                    text: ile.page === "musique" ? Reglages.t("À l’écoute", "Now playing") : Reglages.t("Notifications", "Notifications")
                    font.pixelSize: 19; font.weight: Font.DemiBold
                    Accessible.role: Accessible.Heading
                }
                ToucheIcone {
                    id: fermer
                    objectName: "nc-noctalia-replier"; anchors.right: parent.right
                    glyphe: "keyboard_arrow_up"; text: ile.libelleHorloge
                    onClicked: ile.replier()
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: PetalePanneaux.filet }
            }
            ContenuIleContextuel {
                id: contenu
                x: entete.x; y: entete.y + entete.height + 5; width: entete.width
                variante: ile.variante; page: ile.page; noctalia: true
            }
        }
    }
}
