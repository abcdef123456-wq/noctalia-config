pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes

CapsuleIle {
    id: ile
    required property int hauteurRepos
    required property bool agrandie
    required property bool terminal
    readonly property bool repliee: page === ""
    readonly property bool vhs: variante === "fenetre-vhs"
    readonly property bool prisme: variante === "prisme-pastel"
    readonly property bool arcade: variante === "arcade-flottante"
    readonly property bool musique: Etat.aMusique && Etat.vues.includes("musique")
    readonly property bool notifications: !Partage.silence && Notifs.liste.length > 0 && Etat.vues.includes("notifications")
    readonly property bool cloud: CloudEtat.actif && CloudEtat.associe
    readonly property bool activites: terminal || musique || notifications || VpnEtat.indicateur || cloud || Modes.pastille || ile.montreAppelIntegre || ile.montreAgentsIntegre
    badgeAgentsIntegre: pastilleAgents.visible
    ancreAgents: pastilleAgents
    readonly property int marge: largeurMax < 240 ? 7 : 12
    readonly property real largeurLigne: Math.max(1, width - (agrandie ? 36 : 0))
    // Au large, garder la capsule de l'heure sur l'axe de l'écran. À l'étroit, réserver d'abord la place aux actions.
    readonly property real debord: arcade && activites ? ligne.width - noyau.width : 0
    readonly property real largeurRepos: Math.min(largeurMax, ligne.width + debord)
    readonly property Item zonePrincipale: arcade && !agrandie ? noyau : null
    readonly property Item zoneContexte: arcade && !agrandie && activites ? activite : null
    readonly property Item zoneCarte: arcade && carte.active && carte.height > 0 ? carte : null
    implicitWidth: repliee ? largeurRepos : Math.min(largeurMax, Math.max(largeurRepos, arcade ? 346 : 370))
    implicitHeight: repliee ? hauteurRepos : carte.y + (carte.item?.implicitHeight ?? 0)
    objectName: "nc-vapeur-" + variante

    component Surface: Rectangle {
        objectName: "nc-vapeur-surface"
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
            radius: ile.vhs ? 3 : height / 2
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
        active: !ile.arcade
        width: ile.largeurLigne; height: ile.height
        sourceComponent: Shape {
            id: profil
            objectName: ile.vhs ? "nc-vapeur-decroche" : "nc-vapeur-trapeze"
            preferredRendererType: Shape.CurveRenderer
            readonly property real droite: Math.max(.5, width - .5)
            readonly property real bas: Math.max(.5, height - .5)
            readonly property real pan: Math.min(ile.repliee ? 13 : 20, width / 5)
            readonly property real epaule: Math.min(ile.repliee ? 19 : 38, height * .74)
            readonly property real marche: Math.min(6, height / 6)
            ShapePath {
                strokeColor: PetalePanneaux.filet; strokeWidth: 1
                fillColor: PetalePanneaux.papier
                PathPolyline {
                    path: {
                        const { droite: x, bas: y, pan: p, epaule: e, marche: m } = profil
                        const points = ile.vhs
                            ? [[.5,.5], [x-p,.5], [x-p,m], [x,m], [x,y-m], [x-p,y-m], [x-p,y], [p,y], [p,y-m], [.5,y-m], [.5,.5]]
                            : [[p,.5], [x-p,.5], [x,e], [x,y-4], [x-5,y], [5,y], [.5,y-4], [.5,e], [p,.5]]
                        return points.map(([a, b]) => Qt.point(a, b))
                    }
                }
            }
            Rectangle {
                height: 2; gradient: PetalePanneaux.filetVideo
                x: Math.min(ile.vhs ? 10 : 24, parent.width / 4)
                y: 1
                width: Math.max(0, parent.width - 2 * x)
                opacity: ile.vhs ? .88 : .40
            }
        }
    }
    FondCliquable {
        enabled: ile.repliee && !ile.arcade
        width: ile.largeurLigne; height: ile.hauteurRepos
    }


    Row {
        id: ligne
        visible: ile.repliee || ile.arcade
        height: ile.hauteurRepos
        readonly property real bloc: width * scale
        x: ile.arcade ? Math.max(0, Math.min(ile.largeurLigne - bloc, (ile.width - noyau.width * scale) / 2))
            : (ile.largeurLigne - bloc) / 2
        scale: Math.min(1, ile.largeurLigne / Math.max(1, width))
        transformOrigin: Item.Left
        spacing: ile.arcade ? 7 : 0
        Item {
            id: noyau
            width: horloge.implicitWidth + 2 * ile.marge + (ile.arcade ? 0 : 14)
            height: ligne.height
            Surface { visible: ile.arcade; anchors.fill: parent }
            FondCliquable { enabled: ile.arcade; anchors.fill: parent }
            Touche {
                id: heure
                objectName: "nc-vapeur-heure"
                anchors.horizontalCenter: parent.horizontalCenter
                width: horloge.implicitWidth + 4
                text: Reglages.t("Ouvrir le Centre de contrôle", "Open Control Center")
                Accessible.description: Etat.heure
                onClicked: ile.ouvrirControle()
                contentItem: Row {
                    id: horloge
                    spacing: 5
                    Ico { anchors.verticalCenter: parent.verticalCenter; nom: ile.prisme ? "change_history" : ile.arcade ? "bubble_chart" : "videocam"; taille: 15; color: PetalePanneaux.accent }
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
            width: actions.implicitWidth + ile.marge + (ile.arcade ? 8 : ile.prisme ? 3 : 0)
            height: ligne.height
            Surface { visible: ile.arcade; anchors.fill: parent; color: PetalePanneaux.fondDoux }
            FondCliquable { enabled: ile.arcade; anchors.fill: parent }
            Row {
                id: actions
                x: ile.arcade ? 8 : 0; height: parent.height; spacing: 4
                Rectangle { visible: !ile.arcade; anchors.verticalCenter: parent.verticalCenter; width: 1; height: 12; color: PetalePanneaux.filet }
                Row {
                    visible: ile.terminal
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    Ico { anchors.verticalCenter: parent.verticalCenter; nom: "terminal"; taille: 15; color: PetalePanneaux.accent }
                    Libelle {
                        objectName: "nc-vapeur-commande"
                        anchors.verticalCenter: parent.verticalCenter
                        text: Terminal.commandeAffichee
                        width: Math.min(110, implicitWidth, Math.max(0, ile.largeurMax - 172)); visible: width > 0
                    }
                    Libelle {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Terminal.dureeTexte; color: PetalePanneaux.accent
                        font.features: ({ "tnum": 1 })
                    }
                }
                Touche {
                    objectName: "nc-vapeur-ouvrir-musique"
                    visible: ile.musique; width: morceau.implicitWidth + 6; selectionnee: ile.page === "musique"
                    text: Reglages.t("Ouvrir la musique", "Open music"); Accessible.description: Etat.titre
                    onClicked: ile.basculerPage("musique")
                    contentItem: Row {
                        id: morceau
                        x: 3; spacing: 4
                        Ico { anchors.verticalCenter: parent.verticalCenter; nom: "music_note"; taille: 15; color: PetalePanneaux.accent }
                        Libelle {
                            anchors.verticalCenter: parent.verticalCenter; text: Etat.titre
                            width: Math.min(116, implicitWidth, Math.max(0, ile.largeurMax - 218)); visible: width > 0
                        }
                    }
                }
                ToucheIcone {
                    objectName: "nc-vapeur-ouvrir-notifications"
                    visible: ile.notifications; glyphe: "notifications"; text: Reglages.t("Notifications", "Notifications")
                    selectionnee: ile.page === "notifications"
                    onClicked: ile.basculerPage("notifications")
                    Rectangle { visible: Notifs.nonLues > 0; anchors.right: parent.right; anchors.rightMargin: 2; y: 3; width: 4; height: width; radius: ile.vhs ? 0 : 2; color: PetalePanneaux.accent }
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
        y: ile.arcade ? ile.hauteurRepos + 8 : 0
        width: Math.min(ile.width, ile.implicitWidth, ile.arcade ? 346 : 370)
        height: Math.max(0, ile.height - y)
        clip: true
        sourceComponent: Item {
            implicitHeight: contenu.y + contenu.implicitHeight + 10
            Surface { visible: ile.arcade; anchors.fill: parent; radius: Math.min(16, width / 2, height / 2) }
            Item {
                id: entete
                x: Math.min(ile.arcade ? 18 : 24, parent.width / 8)
                y: ile.vhs ? 4 : 2; width: Math.max(0, parent.width - 2 * x); height: 35
                readonly property bool icone: !ile.prisme && width >= 120
                Ico {
                    visible: entete.icone
                    anchors.verticalCenter: parent.verticalCenter
                    nom: ile.page === "musique" ? "music_note" : "notifications"; taille: 16
                    color: ile.prisme ? PetalePanneaux.sarcelle : PetalePanneaux.accent
                }
                Libelle {
                    x: entete.icone ? 21 : ile.prisme ? fermer.width : 0
                    width: Math.max(0, fermer.x - x)
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: !ile.prisme ? Text.AlignLeft : Text.AlignHCenter
                    text: ile.page === "musique" ? Reglages.t("À l’écoute", "Now playing") : Reglages.t("Notifications", "Notifications")
                    font.pixelSize: 19; font.weight: Font.DemiBold
                    Accessible.role: Accessible.Heading
                }
                ToucheIcone {
                    id: fermer
                    objectName: "nc-vapeur-replier"; anchors.right: parent.right
                    glyphe: "keyboard_arrow_up"; text: ile.libelleHorloge
                    onClicked: ile.replier()
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: PetalePanneaux.filet }
            }
            ContenuIleContextuel {
                id: contenu
                x: entete.x; y: entete.y + entete.height + 5; width: entete.width
                variante: ile.variante; page: ile.page; vapeur: true
            }
        }
    }
}
