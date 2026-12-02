pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes

CapsuleIle {
    id: ile
    required property int hauteurRepos
    required property bool agrandie
    readonly property bool repliee: page === ""
    readonly property bool encoche: variante === "encoche"
    readonly property bool doubleVerre: variante === "verre-double"
    readonly property bool musique: Etat.aMusique && Etat.vues.includes("musique")
    readonly property bool notifications: !Partage.silence && Notifs.liste.length > 0 && Etat.vues.includes("notifications")
    readonly property bool cloud: CloudEtat.actif && CloudEtat.associe
    readonly property bool activites: musique || notifications || VpnEtat.indicateur || cloud || Modes.pastille || ile.montreAppelIntegre || ile.montreAgentsIntegre
    badgeAgentsIntegre: pastilleAgents.visible
    ancreAgents: pastilleAgents
    readonly property int marge: largeurMax < 240 ? 7 : 12
    readonly property real largeurRepos: Math.min(largeurMax, ligne.implicitWidth)
    readonly property real largeurLigne: Math.max(1, width - (agrandie ? 36 : 0))
    readonly property Item zonePrincipale: doubleVerre && !agrandie ? noyau : null
    readonly property Item zoneContexte: doubleVerre && !agrandie && activites ? activite : null
    readonly property Item zoneCarte: doubleVerre && carte.active && carte.height > 0 ? carte : null
    implicitWidth: repliee ? largeurRepos : Math.min(largeurMax, Math.max(largeurRepos, doubleVerre ? 348 : 378))
    implicitHeight: repliee ? hauteurRepos : carte.y + (carte.item?.implicitHeight ?? 0)
    objectName: "nc-apple-" + variante

    component Verre: Rectangle {
        objectName: "nc-apple-verre"
        color: PetalePanneaux.papier
        border.width: 1; border.color: PetalePanneaux.filet
        radius: Math.min(26, width / 2, height / 2)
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
            radius: height / 2
            color: touche.selectionnee || touche.contientPointeur || touche.activeFocus
                ? Qt.alpha(PetalePanneaux.bleuApple, .22) : "transparent"
        }
    }
    component ToucheIcone: Touche {
        id: touche
        required property string glyphe
        width: 23
        contentItem: Ico { nom: touche.glyphe; taille: 15; color: PetalePanneaux.accent }
    }

    Verre {
        visible: !ile.encoche && !ile.doubleVerre
        width: ile.largeurLigne; height: ile.height
    }
    Loader {
        active: ile.encoche
        width: ile.largeurLigne; height: ile.height
        sourceComponent: Shape {
            id: profil
            objectName: "nc-apple-profil-encoche"
            preferredRendererType: Shape.CurveRenderer
            readonly property real rayon: Math.min(28, width / 4, height * .78)
            ShapePath {
                fillColor: PetalePanneaux.papier; strokeColor: PetalePanneaux.filet; strokeWidth: 1
                startX: .5; startY: .5
                PathLine { x: profil.width - .5; y: .5 }
                PathCubic {
                    control1X: profil.width - .5; control1Y: profil.height * .58
                    control2X: profil.width - profil.rayon * .35; control2Y: profil.height - .5
                    x: profil.width - profil.rayon; y: profil.height - .5
                }
                PathLine { x: profil.rayon; y: profil.height - .5 }
                PathCubic {
                    control1X: profil.rayon * .35; control1Y: profil.height - .5
                    control2X: .5; control2Y: profil.height * .58
                    x: .5; y: .5
                }
            }
        }
    }

    Row {
        id: ligne
        visible: ile.repliee || ile.doubleVerre
        height: ile.hauteurRepos
        x: ((ile.doubleVerre ? Math.min(ile.largeurRepos, ile.largeurLigne) : ile.largeurLigne) - width * scale) / 2
            + (ile.doubleVerre && !ile.agrandie ? (ile.width - Math.min(ile.largeurRepos, ile.largeurLigne)) / 2 : 0)
        scale: Math.min(1, Math.min(ile.largeurRepos, ile.largeurLigne) / Math.max(1, width))
        transformOrigin: Item.Left
        spacing: ile.doubleVerre ? 8 : 0
        Item {
            id: noyau
            width: heure.width + ile.marge + (ile.doubleVerre || !ile.activites ? ile.marge : 4)
                + (ile.encoche ? 6 : 0)
            height: ligne.height
            Verre { visible: ile.doubleVerre; anchors.fill: parent }
            Touche {
                id: heure
                objectName: "nc-apple-heure"
                x: ile.marge + (ile.encoche ? 6 : 0); width: horloge.implicitWidth + 3
                text: Reglages.t("Ouvrir le Centre de contrôle", "Open Control Center")
                Accessible.description: Etat.heure
                onClicked: ile.ouvrirControle()
                contentItem: Row {
                    id: horloge
                    spacing: 5
                    Ico { anchors.verticalCenter: parent.verticalCenter; nom: ile.encoche ? "menu" : ile.doubleVerre ? "tune" : "auto_awesome"; taille: 14; color: PetalePanneaux.accent }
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
            id: activite
            visible: ile.activites
            width: actions.implicitWidth + (ile.doubleVerre ? 16 : ile.marge + (ile.encoche ? 6 : 0)); height: ligne.height
            Verre { visible: ile.doubleVerre; anchors.fill: parent; color: PetalePanneaux.fondDoux }
            Row {
                id: actions
                x: ile.doubleVerre ? 8 : 0; height: parent.height; spacing: 4
                Rectangle { visible: !ile.doubleVerre; anchors.verticalCenter: parent.verticalCenter; width: 1; height: 12; color: PetalePanneaux.filet }
                Touche {
                    objectName: "nc-apple-ouvrir-musique"
                    visible: ile.musique; width: morceau.implicitWidth + 6; selectionnee: ile.page === "musique"
                    text: Reglages.t("Ouvrir la musique", "Open music"); Accessible.description: Etat.titre
                    onClicked: ile.basculerPage("musique")
                    contentItem: Row {
                        id: morceau
                        x: 3; spacing: 4
                        Ico { anchors.verticalCenter: parent.verticalCenter; nom: "music_note"; taille: 15; color: PetalePanneaux.accent }
                        Libelle {
                            anchors.verticalCenter: parent.verticalCenter; text: Etat.titre
                            width: Math.min(105, implicitWidth, Math.max(0, ile.largeurMax - 218)); visible: width > 0
                        }
                    }
                }
                ToucheIcone {
                    objectName: "nc-apple-ouvrir-notifications"
                    visible: ile.notifications; glyphe: "notifications"; text: Reglages.t("Notifications", "Notifications")
                    selectionnee: ile.page === "notifications"
                    onClicked: ile.basculerPage("notifications")
                    Rectangle { visible: Notifs.nonLues > 0; anchors.right: parent.right; anchors.rightMargin: 2; y: 3; width: 4; height: width; radius: 2; color: PetalePanneaux.bleuApple }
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
        y: ile.doubleVerre ? ile.hauteurRepos + 8 : 0
        width: Math.min(ile.width, ile.implicitWidth)
        height: Math.max(0, ile.height - y)
        clip: true
        sourceComponent: Item {
            implicitHeight: contenu.y + contenu.implicitHeight + 10
            Verre { visible: ile.doubleVerre; anchors.fill: parent; radius: Math.min(18, width / 2, height / 2) }
            Rectangle {
                visible: ile.encoche
                anchors.horizontalCenter: parent.horizontalCenter
                y: 6; width: Math.min(40, parent.width / 4); height: 2; radius: 1; color: PetalePanneaux.filet
            }
            Item {
                id: entete
                x: Math.min(ile.encoche ? 24 : 20, parent.width / 8)
                y: ile.encoche ? 7 : 2
                width: Math.max(0, parent.width - 2 * x); height: 37
                Ico {
                    visible: (ile.encoche || ile.doubleVerre) && entete.width >= 120
                    anchors.verticalCenter: parent.verticalCenter
                    nom: ile.page === "musique" ? "music_note" : "notifications"; taille: 16; color: PetalePanneaux.accent
                }
                Libelle {
                    x: ile.encoche || ile.doubleVerre ? (entete.width >= 120 ? 21 : 0) : fermer.width
                    width: Math.max(0, fermer.x - x)
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: ile.encoche || ile.doubleVerre ? Text.AlignLeft : Text.AlignHCenter
                    text: ile.page === "musique" ? Reglages.t("À l’écoute", "Now playing") : Reglages.t("Notifications", "Notifications")
                    font.pixelSize: 19; font.weight: Font.DemiBold
                    Accessible.role: Accessible.Heading
                }
                ToucheIcone {
                    id: fermer
                    objectName: "nc-apple-replier"; anchors.right: parent.right
                    glyphe: "keyboard_arrow_up"; text: ile.libelleHorloge
                    onClicked: ile.replier()
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: PetalePanneaux.filet }
            }
            ContenuIleContextuel {
                id: contenu
                x: entete.x; y: entete.y + entete.height + 5; width: entete.width
                variante: ile.variante; page: ile.page; apple: true
            }
        }
    }
}
