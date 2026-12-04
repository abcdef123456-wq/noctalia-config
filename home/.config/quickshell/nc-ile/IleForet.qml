pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes

CapsuleIle {
    id: ile
    objectName: "nc-foret-" + variante
    readonly property bool sentier: variante === "sentier"
    readonly property bool clairiere: variante === "clairiere"
    readonly property bool deployee: page === "musique" || page === "notifications"
    readonly property bool musique: page === "musique" || (Etat.aMusique && Etat.vues.includes("musique"))
    readonly property bool notifications: !Partage.silence && (page === "notifications"
        || (Notifs.liste.length > 0 && Etat.vues.includes("notifications")))
    readonly property bool cloud: CloudEtat.actif && CloudEtat.associe
    readonly property int nonLues: notifications ? Notifs.nonLues : 0
    readonly property string compte: nonLues > 99 ? "99+" : nonLues > 0 ? String(nonLues) : ""
    readonly property bool etroite: largeurMax < 220
    readonly property int hauteurRepos: 34
    readonly property int marge: largeurMax < 136 ? 7 : sentier ? 16 : 10
    readonly property int touche: etroite ? 20 : 24
    readonly property bool montreAgents: ile.montreAgentsIntegre && !deployee
    readonly property bool montreAppel: ile.montreAppelIntegre && !deployee
    badgeAgentsIntegre: pastilleAgents.visible
    ancreAgents: pastilleAgents
    readonly property int nombreActions: Number(musique) + Number(notifications) + Number(VpnEtat.indicateur) + Number(cloud)
    readonly property int totalActions: nombreActions + Number(montreAppel) + Number(montreAgents)
    readonly property real largeurAgents: (montreAppel ? pastilleAppel.implicitWidth : 0) + (montreAgents ? pastilleAgents.implicitWidth : 0)
    readonly property real largeurCompte: largeurMax >= 150 && compte !== "" ? mesureCompte.advanceWidth + 4 : 0
    readonly property real largeurFixe: 2 * marge + reperes.implicitWidth
        + (totalActions > 0 ? 5 + nombreActions * touche + largeurAgents + Math.max(0, totalActions - 1) * actions.spacing + largeurCompte : 0)
    readonly property real largeurTitre: {
        const place = Math.min(96, largeurMax - largeurFixe, mesureTitre.advanceWidth + 4)
        return musique && Etat.titre !== "" && place >= 24 ? place : 0
    }
    readonly property real largeurRepos: Math.min(largeurMax, largeurFixe + largeurTitre)
    readonly property real largeurCarte: Math.min(largeurMax, clairiere ? 358 : 344)
    readonly property int margeCarte: etroite ? 10 : 18
    readonly property int hauteurEntete: 36
    implicitWidth: deployee ? Math.max(largeurRepos, largeurCarte) : largeurRepos
    implicitHeight: deployee ? hauteurRepos + hauteurEntete + (contenu.item?.implicitHeight ?? 0) + 10 : hauteurRepos
    clip: true

    // Conserver la carte pendant le repli, sans lui laisser intercepter les entrées.
    property string dernierePage: ""
    Binding on dernierePage { when: ile.deployee; value: ile.page; restoreMode: Binding.RestoreNone }
    readonly property bool dessineCarte: deployee || (dernierePage !== "" && height > hauteurRepos + .5)

    TextMetrics { id: mesureCompte; text: ile.compte; font: chiffre.font }
    TextMetrics { id: mesureTitre; text: Etat.titre; font: titreCompact.font }

    Shape {
        id: coque
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        Accessible.ignored: true
        readonly property real droite: Math.max(1, width - .5)
        readonly property real bas: Math.max(1, height - .5)
        ShapePath {
            fillColor: Qt.darker(PetalePanneaux.papier, 1.08)
            strokeColor: PetalePanneaux.filet; strokeWidth: 1
            PathSvg {
                path: {
                    const w = coque.droite, h = coque.bas
                    if (ile.sentier) {
                        const b = Math.min(11, w / 5, h / 3)
                        return `M${b},.5 H${w-b} L${w},${h/2} ${w-b},${h} H${b} L.5,${h/2} Z`
                    }
                    const r = Math.min(ile.clairiere ? 17 : 11, w / 3, h / 2)
                    return `M${r},.5 H${w-r} Q${w},.5 ${w},${r} V${h-r} Q${w},${h} ${w-r},${h} H${r} Q.5,${h} .5,${h-r} V${r} Q.5,.5 ${r},.5 Z`
                }
            }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: ile.sentier || ile.clairiere ? PetalePanneaux.ambre : PetalePanneaux.accent
            strokeWidth: 1; capStyle: ShapePath.RoundCap
            PathSvg {
                path: {
                    const w = coque.droite, h = coque.bas, c = w / 2
                    if (w < 42 || h < 26) return ""
                    if (ile.sentier) return `M10,${h/2-4} l-2,4 2,4 M${w-10},${h/2-4} l2,4 -2,4`
                    if (ile.clairiere) return `M${c-19},3 Q${c},1 ${c+19},3 M${c-14},${h-3} H${c+14}`
                    return `M12,3 Q27,5 43,2.5 M19,3.7 l5,-2 M28,3.8 l5,-2 M${w-43},${h-2.5} Q${w-27},${h-5} ${w-12},${h-3} M${w-33},${h-1.8} l5,-2 M${w-24},${h-1.7} l5,-2`
                }
            }
        }
    }

    Item {
        anchors.top: parent.top; anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width, ile.largeurRepos); height: ile.hauteurRepos
        Row {
            anchors.centerIn: parent
            scale: Math.min(1, parent.width / Math.max(1, ile.largeurFixe + ile.largeurTitre))
            spacing: 5
            ControleAction {
                objectName: "nc-foret-heure"
                anchors.verticalCenter: parent.verticalCenter
                width: reperes.implicitWidth; height: ile.touche; padding: 0
                text: ile.libelleHorloge
                Accessible.description: Etat.heure + (meteo.visible ? " · " + meteo.text : "")
                    + (Modes.pastille ? " · " + Reglages.t("Mode Concentration actif", "Focus mode on") : "")
                onClicked: ile.activerHorloge()
                background: Rectangle { radius: ile.sentier ? 4 : height / 2; color: parent.contientPointeur ? PetalePanneaux.rose : "transparent" }
                contentItem: Row {
                    id: reperes
                    spacing: ile.etroite ? 4 : 7
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: ile.largeurMax >= 132
                        width: 22; height: 22; radius: ile.sentier ? 4 : 11
                        color: ile.clairiere ? PetalePanneaux.ambre : PetalePanneaux.fondDoux
                        Ico {
                            anchors.centerIn: parent
                            nom: ile.sentier ? "signpost" : ile.clairiere ? "wb_sunny" : "forest"
                            taille: 16
                            color: ile.clairiere ? (Couleurs.couleursFond ? Couleurs.texteSur(PetalePanneaux.ambre) : PetalePanneaux.papier)
                                : ile.sentier ? PetalePanneaux.ambre : PetalePanneaux.accent
                            Accessible.ignored: true
                        }
                    }
                    Libelle {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Etat.heure
                        font.family: ile.sentier ? PetalePanneaux.corps : PetalePanneaux.titre
                        font.pixelSize: ile.etroite ? 15 : 18; font.weight: Font.DemiBold
                        font.features: ({ "tnum": 1 })
                    }
                    Libelle {
                        id: meteo
                        objectName: "nc-foret-meteo"
                        anchors.verticalCenter: parent.verticalCenter
                        visible: Etat.meteoPilule && ile.largeurMax >= 140
                        text: Etat.meteo.temp + "°"; color: PetalePanneaux.secondaire
                        font.pixelSize: 11; font.features: ({ "tnum": 1 })
                    }
                    Ico {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: Modes.pastille
                        nom: Modes.actifIcone; taille: 14; color: PetalePanneaux.sarcelle
                        Accessible.ignored: true
                    }
                }
            }
            Row {
                id: actions
                visible: ile.totalActions > 0
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Bouton {
                    objectName: "nc-foret-ouvrir-musique"
                    visible: ile.musique; actif: ile.page === "musique"
                    width: ile.touche + ile.largeurTitre; symbole: "music_note"
                    text: Reglages.t("Ouvrir le lecteur musical", "Open music player")
                    Accessible.description: Etat.titre
                    onClicked: ile.basculerPage("musique")
                    Libelle {
                        id: titreCompact
                        x: ile.touche; width: Math.max(0, ile.largeurTitre - 4)
                        anchors.verticalCenter: parent.verticalCenter
                        visible: width > 0; text: Etat.titre; font.pixelSize: 11
                    }
                }
                Bouton {
                    objectName: "nc-foret-ouvrir-notifications"
                    visible: ile.notifications; actif: ile.page === "notifications"
                    width: ile.touche + ile.largeurCompte; symbole: "notifications"
                    text: Reglages.t("Ouvrir les notifications", "Open notifications")
                    Accessible.description: ile.nonLues ? ile.nonLues + Reglages.t(" non lues", " unread") : ""
                    onClicked: ile.basculerPage("notifications")
                    Libelle {
                        id: chiffre
                        x: ile.touche; width: ile.largeurCompte
                        anchors.verticalCenter: parent.verticalCenter
                        visible: width > 0; text: ile.compte; color: PetalePanneaux.ambre; font.pixelSize: 10
                        font.features: ({ "tnum": 1 })
                    }
                    Rectangle {
                        visible: ile.nonLues > 0 && ile.largeurCompte === 0
                        x: ile.touche - 6; y: 3; width: 4; height: 4; radius: 2; color: PetalePanneaux.ambre
                    }
                }
                Bouton {
                    objectName: "nc-foret-vpn"
                    visible: VpnEtat.indicateur
                    symbole: "shield_lock"; teinte: PetalePanneaux.sarcelle
                    text: Reglages.t("VPN connecté · Ouvrir les tunnels", "VPN connected · Manage tunnels")
                    onClicked: VpnEtat.demanderPanneau()
                }
                Bouton {
                    visible: ile.cloud
                    symbole: CloudEtat.envoie ? "cloud_upload" : "cloud"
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

    Item {
        id: carte
        objectName: "nc-foret-carte"
        anchors.horizontalCenter: parent.horizontalCenter; y: ile.hauteurRepos
        width: ile.largeurCarte; height: Math.max(0, ile.height - y)
        visible: ile.dessineCarte && height > 0
        enabled: ile.deployee && ile.width >= width - 1 && height >= ile.hauteurEntete
        Rectangle {
            x: ile.margeCarte; width: Math.max(0, parent.width - 2 * x); height: 1
            color: ile.sentier ? PetalePanneaux.ambre : PetalePanneaux.filet
        }
        Libelle {
            x: ile.margeCarte; width: Math.max(0, fermer.x - x - 4); height: ile.hauteurEntete
            text: ile.dernierePage === "musique" ? Reglages.t("À l’écoute", "Now playing") : Reglages.t("Notifications", "Notifications")
            font.family: PetalePanneaux.titre; font.pixelSize: ile.etroite ? 15 : 18; font.weight: Font.DemiBold
            Accessible.role: Accessible.Heading
        }
        Bouton {
            id: fermer
            objectName: "nc-foret-replier"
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
                foret: true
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
        property color teinte: PetalePanneaux.accent
        width: ile.touche; height: ile.touche; padding: 0
        Accessible.name: text
        background: Rectangle {
            radius: ile.sentier ? 4 : height / 2
            color: bouton.actif || bouton.contientPointeur ? PetalePanneaux.rose : "transparent"
        }
        contentItem: Item {
            Ico {
                x: (ile.touche - width) / 2; anchors.verticalCenter: parent.verticalCenter
                nom: bouton.symbole; taille: 15; width: taille; color: bouton.teinte
                Accessible.ignored: true
            }
        }
    }
}
