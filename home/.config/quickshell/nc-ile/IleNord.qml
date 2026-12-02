pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes

CapsuleIle {
    id: ile
    required property int hauteurRepos
    required property bool agrandie
    required property bool enBas
    readonly property bool repliee: page === ""
    readonly property bool glacier: variante === "glacier"
    readonly property bool isobare: variante === "isobare"
    readonly property bool banquise: variante === "banquise"
    readonly property int ecartCarte: banquise ? hauteurRepos + 7 : 0
    readonly property bool musique: Etat.aMusique && Etat.vues.includes("musique")
    readonly property bool notifications: !Partage.silence && Notifs.liste.length > 0 && Etat.vues.includes("notifications")
    readonly property bool cloud: CloudEtat.actif && CloudEtat.associe
    readonly property bool activites: musique || notifications || VpnEtat.indicateur || cloud || Modes.pastille || ile.montreAppelIntegre || ile.montreAgentsIntegre
    badgeAgentsIntegre: pastilleAgents.visible
    ancreAgents: pastilleAgents
    readonly property int marge: largeurMax < 200 ? 6 : glacier ? 16 : 12
    readonly property real largeurRepos: Math.min(largeurMax, ligne.implicitWidth)
    readonly property Item zonePrincipale: banquise && !agrandie ? noyau : null
    readonly property Item zoneContexte: banquise && !agrandie && activites ? activite : null
    readonly property Item zoneCarte: banquise && carte.y >= -.5 ? carte.item : null
    implicitWidth: repliee ? largeurRepos : Math.min(largeurMax, Math.max(largeurRepos, banquise ? 340 : 372))
    implicitHeight: repliee ? hauteurRepos : ecartCarte + (carte.item?.implicitHeight ?? 0)
    objectName: "nc-nord-" + variante

    component CadreGlacier: Shape {
        id: cadre
        required property bool compact
        readonly property real droite: Math.max(.5, width - .5)
        readonly property real bas: Math.max(.5, height - .5)
        readonly property real biseau: Math.min(compact ? 14 : 16, width / 8, height / 3)
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: PetalePanneaux.papier; strokeColor: PetalePanneaux.filet
            startX: .5; startY: cadre.biseau + 3
            PathLine { x: cadre.biseau + .5; y: 3.5 }
            PathLine { x: cadre.biseau * 1.65; y: 6.5 }
            PathLine { x: cadre.biseau * 2.85; y: .5 }
            PathLine { x: cadre.biseau * 4.25; y: 5.5 }
            PathLine { x: cadre.biseau * 5.2; y: 3.5 }
            PathLine { x: cadre.droite - cadre.biseau; y: 3.5 }
            PathLine { x: cadre.droite; y: cadre.biseau + 3 }
            PathLine { x: cadre.droite; y: cadre.bas - cadre.biseau * .65 }
            PathLine { x: cadre.droite - cadre.biseau; y: cadre.bas }
            PathLine { x: cadre.biseau + .5; y: cadre.bas }
            PathLine { x: .5; y: cadre.bas - cadre.biseau * .65 }
            PathLine { x: .5; y: cadre.biseau + 3 }
        }
        Rectangle {
            x: cadre.biseau + 2; y: cadre.bas - 3
            width: Math.min(62, cadre.width * .19); height: 1
            color: Qt.alpha(PetalePanneaux.accent, .6)
        }
    }
    component Dalle: Rectangle {
        radius: ile.isobare ? 2 : 5
        color: PetalePanneaux.papier; border.color: PetalePanneaux.filet
    }
    component CadrePlat: Dalle {
        id: dalle
        Shape {
            visible: ile.isobare
            anchors.fill: parent
            ShapePath {
                fillColor: "transparent"; strokeColor: PetalePanneaux.accent; strokeWidth: 2
                startX: 2; startY: dalle.height - 7
                PathLine { x: 2; y: dalle.height - 1 }
                PathLine { x: dalle.width - 2; y: dalle.height - 1 }
                PathLine { x: dalle.width - 2; y: dalle.height - 7 }
            }
        }
    }
    component Cadre: Loader {
        required property bool compact
        id: chargeur
        sourceComponent: ile.glacier ? glace : plat
        Component { id: glace; CadreGlacier { compact: chargeur.compact } }
        Component { id: plat; CadrePlat {} }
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
        property bool selectionnee: false
        anchors.verticalCenter: parent.verticalCenter
        height: Math.max(1, ile.hauteurRepos - 8)
        padding: 0
        background: Rectangle {
            radius: 4
            color: touche.selectionnee || touche.contientPointeur || touche.activeFocus ? PetalePanneaux.rose : "transparent"
        }
    }
    component ToucheIcone: Touche {
        id: action
        required property string glyphe
        width: 21
        contentItem: Ico { nom: action.glyphe; taille: 14; color: PetalePanneaux.accent }
    }

    Cadre {
        active: ile.repliee && !ile.banquise
        width: parent.width; height: ile.hauteurRepos; compact: true
        y: ile.enBas ? ile.height - height : 0
    }
    Row {
        id: ligne
        visible: ile.repliee || ile.banquise
        width: implicitWidth; height: ile.hauteurRepos
        y: ile.enBas ? ile.height - height : 0
        x: (ile.width - width * scale) / 2
        scale: Math.min(1, Math.min(ile.largeurRepos, Math.max(1, ile.width - (ile.agrandie ? 38 : 0))) / Math.max(1, width))
        transformOrigin: Item.Left
        spacing: ile.banquise ? 7 : 0
        Item {
            id: noyau
            width: heure.width + ile.marge + (ile.banquise || !ile.activites ? ile.marge : 4)
            height: ligne.height
            Dalle { visible: ile.banquise; anchors.fill: parent }
            Touche {
                id: heure
                objectName: "nc-nord-heure"
                x: ile.marge; width: horloge.implicitWidth + 3
                anchors.verticalCenterOffset: ile.glacier ? 2 : 0
                text: Reglages.t("Ouvrir le Centre de contrôle", "Open Control Center")
                Accessible.description: Etat.heure
                onClicked: ile.ouvrirControle()
                contentItem: Row {
                    id: horloge
                    spacing: 5
                    Ico { anchors.verticalCenter: parent.verticalCenter; nom: ile.glacier ? "ac_unit" : ile.isobare ? "straighten" : "diamond"; taille: 14; color: PetalePanneaux.accent }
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
            width: actions.implicitWidth + (ile.banquise ? 16 : ile.marge); height: ligne.height
            Dalle { visible: ile.banquise; anchors.fill: parent; color: PetalePanneaux.fondDoux }
            Row {
                id: actions
                x: ile.banquise ? 8 : 0; y: ile.glacier ? 2 : 0
                height: parent.height; spacing: 4
                Rectangle {
                    visible: !ile.banquise; anchors.verticalCenter: parent.verticalCenter
                    width: 1; height: 12; color: PetalePanneaux.filet
                }
                Touche {
                    objectName: "nc-nord-ouvrir-musique"
                    visible: ile.musique; width: morceau.implicitWidth + 4; selectionnee: ile.page === "musique"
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
                    objectName: "nc-nord-ouvrir-notifications"
                    visible: ile.notifications; glyphe: "notifications"; text: "Notifications"
                    selectionnee: ile.page === "notifications"
                    onClicked: ile.basculerPage("notifications")
                    Rectangle {
                        visible: Notifs.nonLues > 0; anchors.right: parent.right; anchors.rightMargin: 2
                        y: 3; width: 4; height: width; radius: width / 2; color: PetalePanneaux.sarcelle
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
        x: (ile.width - width) / 2
        y: ile.enBas ? ile.height - ile.ecartCarte - height : ile.ecartCarte
        width: ile.implicitWidth
        sourceComponent: Item {
            implicitHeight: contenu.y + contenu.implicitHeight + 10
            Cadre { anchors.fill: parent; compact: false }
            Item {
                id: entete
                x: Math.min(ile.glacier ? 22 : 17, parent.width / 6); width: Math.max(0, parent.width - 2 * x)
                height: ile.glacier ? 47 : 40
                Ico {
                    visible: !ile.isobare && entete.width >= 120
                    anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: ile.glacier ? 4 : 0
                    nom: ile.page === "musique" ? "music_note" : "notifications"
                    taille: 15; color: PetalePanneaux.accent
                }
                Libelle {
                    x: ile.isobare ? fermer.width : entete.width >= 120 ? 21 : 0
                    width: Math.max(0, fermer.x - x)
                    anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: ile.glacier ? 4 : 0
                    horizontalAlignment: ile.isobare ? Text.AlignHCenter : Text.AlignLeft
                    text: ile.page === "musique" ? Reglages.t("À l’écoute", "Now playing") : "Notifications"
                    font.pixelSize: 19; font.weight: Font.DemiBold
                    Accessible.role: Accessible.Heading
                }
                ToucheIcone {
                    id: fermer
                    objectName: "nc-nord-replier"; anchors.right: parent.right
                    anchors.verticalCenterOffset: ile.glacier ? 4 : 0
                    glyphe: "keyboard_arrow_up"; text: ile.libelleHorloge
                    onClicked: ile.replier()
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: PetalePanneaux.filet }
            }
            ContenuIleContextuel {
                id: contenu
                x: entete.x; y: entete.height + 5; width: entete.width
                variante: ile.variante; page: ile.page; nord: true
            }
        }
    }
}
