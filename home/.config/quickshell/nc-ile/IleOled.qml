pragma ComponentBehavior: Bound
import QtQuick

CapsuleIle {
    id: ile
    required property int hauteurRepos
    required property bool agrandie
    readonly property bool repliee: page === ""
    readonly property bool obturateur: variante === "obturateur"
    readonly property bool noirSurNoir: variante === "noir-sur-noir"
    readonly property bool jumeaux: variante === "pixels-jumeaux"
    readonly property bool musique: Etat.aMusique && Etat.vues.includes("musique")
    readonly property bool notifications: !Partage.silence && Notifs.liste.length > 0 && Etat.vues.includes("notifications")
    readonly property bool cloud: CloudEtat.actif && CloudEtat.associe
    readonly property bool activites: musique || notifications || VpnEtat.indicateur || cloud || Modes.pastille || ile.montreAppelIntegre || ile.montreAgentsIntegre
    badgeAgentsIntegre: pastilleAgents.visible
    ancreAgents: pastilleAgents
    readonly property int marge: largeurMax < 200 ? 6 : 12
    readonly property int fente: obturateur ? 12 : 0
    readonly property int ecartCarte: jumeaux ? hauteurRepos + 8 : 0
    readonly property real largeurRepos: Math.min(largeurMax, ligne.implicitWidth + fente)
    readonly property real largeurLigne: Math.max(1, width - (agrandie ? 36 : 0))
    readonly property Item zonePrincipale: jumeaux && !agrandie ? noyau : null
    readonly property Item zoneContexte: jumeaux && !agrandie && activites ? activite : null
    readonly property Item zoneCarte: jumeaux && carte.y + carte.height <= height + .5 ? carte.item : null
    implicitWidth: repliee ? largeurRepos : Math.min(largeurMax, Math.max(largeurRepos, 354))
    implicitHeight: repliee ? hauteurRepos : ecartCarte + (carte.item?.implicitHeight ?? 0)
    objectName: "nc-oled-" + variante

    component Cadre: Rectangle {
        id: cadre
        objectName: "nc-oled-surface"
        color: PetalePanneaux.papier
        radius: Math.min(ile.noirSurNoir ? 8 : 5, width / 2, height / 2)
        border.width: ile.jumeaux ? 1 : 0
        border.color: PetalePanneaux.filet
        Item {
            visible: ile.obturateur
            objectName: "nc-oled-fente"
            anchors.right: parent.right; anchors.rightMargin: 3
            y: 3; width: 9; height: Math.max(0, cadre.height - 6)
            Rectangle { width: 1; height: parent.height; color: PetalePanneaux.filet }
            Rectangle {
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                width: 1; height: Math.min(parent.height, Math.max(8, cadre.height - 24))
                color: PetalePanneaux.sarcelle
            }
        }
    }
    component Libelle: Texte {
        color: PetalePanneaux.encre; font.family: PetalePanneaux.corps
        font.capitalization: Font.MixedCase; font.pixelSize: 12; elide: Text.ElideRight
    }
    component Touche: ControleAction {
        id: touche
        property bool selectionnee: false
        anchors.verticalCenter: parent.verticalCenter
        height: Math.max(1, ile.hauteurRepos - 8); padding: 0
        background: Rectangle {
            radius: ile.noirSurNoir ? height / 2 : 4
            color: touche.selectionnee || touche.contientPointeur || touche.activeFocus ? PetalePanneaux.rose : "transparent"
        }
    }
    component ToucheIcone: Touche {
        id: touche
        required property string glyphe
        width: 22
        contentItem: Ico { nom: touche.glyphe; taille: 14; color: PetalePanneaux.accent }
    }

    Cadre {
        visible: ile.repliee && !ile.jumeaux
        width: ile.largeurLigne; height: ile.hauteurRepos
    }
    Row {
        id: ligne
        visible: ile.repliee || ile.jumeaux
        width: implicitWidth; height: ile.hauteurRepos
        x: (ile.largeurLigne - width * scale - ile.fente) / 2
        scale: Math.min(1, Math.max(1, Math.min(ile.largeurRepos, ile.largeurLigne) - ile.fente) / Math.max(1, width))
        transformOrigin: Item.Left
        spacing: ile.jumeaux ? 7 : 0
        Item {
            id: noyau
            width: heure.width + ile.marge + (ile.jumeaux || !ile.activites ? ile.marge : 4); height: ligne.height
            Cadre { visible: ile.jumeaux; anchors.fill: parent }
            Touche {
                id: heure
                objectName: "nc-oled-heure"
                x: ile.marge; width: horloge.implicitWidth + 3
                text: Reglages.t("Ouvrir le Centre de contrôle", "Open Control Center")
                Accessible.description: Etat.heure
                onClicked: ile.ouvrirControle()
                contentItem: Row {
                    id: horloge
                    spacing: 5
                    Ico { anchors.verticalCenter: parent.verticalCenter; nom: ile.obturateur ? "view_sidebar" : ile.jumeaux ? "tab_group" : "fiber_manual_record"; taille: ile.noirSurNoir ? 7 : 13; color: PetalePanneaux.accent }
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
            width: actions.implicitWidth + (ile.jumeaux ? 16 : ile.marge); height: ligne.height
            Cadre { visible: ile.jumeaux; anchors.fill: parent; color: PetalePanneaux.fondDoux }
            Row {
                id: actions
                x: ile.jumeaux ? 8 : 0; height: parent.height; spacing: 4
                Rectangle { visible: !ile.jumeaux; anchors.verticalCenter: parent.verticalCenter; width: 1; height: 12; color: PetalePanneaux.filet }
                Touche {
                    objectName: "nc-oled-ouvrir-musique"
                    visible: ile.musique; width: morceau.implicitWidth + 4; selectionnee: ile.page === "musique"
                    text: Reglages.t("Ouvrir la musique", "Open music"); Accessible.description: Etat.titre
                    onClicked: ile.basculerPage("musique")
                    contentItem: Row {
                        id: morceau
                        spacing: 4
                        Ico { anchors.verticalCenter: parent.verticalCenter; nom: "music_note"; taille: 14; color: PetalePanneaux.accent }
                        Libelle {
                            anchors.verticalCenter: parent.verticalCenter; text: Etat.titre
                            width: Math.min(102, implicitWidth, Math.max(0, ile.largeurMax - 175)); visible: width > 0
                        }
                    }
                }
                ToucheIcone {
                    objectName: "nc-oled-ouvrir-notifications"
                    visible: ile.notifications; glyphe: "notifications"; text: "Notifications"; selectionnee: ile.page === "notifications"
                    onClicked: ile.basculerPage("notifications")
                    Rectangle { visible: Notifs.nonLues > 0; anchors.right: parent.right; anchors.rightMargin: 2; y: 3; width: 4; height: width; radius: 2; color: PetalePanneaux.accent }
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
        x: (ile.width - width) / 2; y: ile.ecartCarte
        width: Math.min(ile.width, ile.implicitWidth)
        sourceComponent: Item {
            implicitHeight: contenu.y + contenu.implicitHeight + 10
            Cadre { anchors.fill: parent }
            Item {
                id: entete
                x: Math.min(16, parent.width / 8); width: Math.max(0, parent.width - 2 * x - ile.fente)
                height: 37
                Ico {
                    visible: !ile.noirSurNoir && entete.width >= 120
                    anchors.verticalCenter: parent.verticalCenter
                    nom: ile.page === "musique" ? "music_note" : "notifications"; taille: 15; color: PetalePanneaux.accent
                }
                Libelle {
                    x: ile.noirSurNoir ? fermer.width : entete.width >= 120 ? 21 : 0
                    width: Math.max(0, fermer.x - x)
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: ile.noirSurNoir ? Text.AlignHCenter : Text.AlignLeft
                    text: ile.page === "musique" ? Reglages.t("À l’écoute", "Now playing") : "Notifications"
                    font.pixelSize: 19; font.weight: Font.DemiBold
                    Accessible.role: Accessible.Heading
                }
                ToucheIcone {
                    id: fermer
                    objectName: "nc-oled-replier"; anchors.right: parent.right
                    glyphe: "keyboard_arrow_up"; text: ile.libelleHorloge
                    onClicked: ile.replier()
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: PetalePanneaux.filet }
            }
            ContenuIleContextuel {
                id: contenu
                x: entete.x; y: entete.height + 5; width: entete.width
                variante: ile.variante; page: ile.page; oled: true
            }
        }
    }
}
