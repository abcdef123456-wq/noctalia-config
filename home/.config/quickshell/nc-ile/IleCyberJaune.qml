pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes

CapsuleIle {
    id: ile
    objectName: "nc-cyberjaune-" + variante
    readonly property bool modeSignal: variante === "signal"
    readonly property bool balise: variante === "balise"
    readonly property bool circuit: variante === "circuit"
    readonly property bool deployee: page === "musique" || page === "notifications"
    readonly property bool musique: page === "musique" || (Etat.aMusique && Etat.vues.includes("musique"))
    readonly property bool notifications: !Partage.silence && (page === "notifications"
        || (Notifs.liste.length > 0 && Etat.vues.includes("notifications")))
    readonly property bool cloud: CloudEtat.actif && CloudEtat.associe
    readonly property int nonLues: notifications ? Notifs.nonLues : 0
    readonly property string compte: nonLues > 99 ? "99+" : nonLues > 0 ? String(nonLues) : ""
    readonly property bool etroite: largeurMax < 220
    readonly property int hauteurRepos: 32
    readonly property int marge: largeurMax < 150 ? 9 : balise ? 27 : circuit ? 21 : 14
    readonly property int touche: etroite ? 22 : 24
    readonly property bool montreAgents: ile.montreAgentsIntegre && !deployee
    readonly property bool montreAppel: ile.montreAppelIntegre && !deployee
    badgeAgentsIntegre: pastilleAgents.visible
    ancreAgents: pastilleAgents
    readonly property int nombreActions: Number(musique) + Number(notifications) + Number(VpnEtat.indicateur) + Number(cloud)
    readonly property int totalActions: nombreActions + Number(montreAppel) + Number(montreAgents)
    readonly property real largeurAgents: (montreAppel ? pastilleAppel.implicitWidth : 0) + (montreAgents ? pastilleAgents.implicitWidth : 0)
    readonly property real largeurCompte: largeurMax >= 152 && compte !== "" ? mesureCompte.advanceWidth + 4 : 0
    readonly property real largeurFixe: 2 * marge + horloge.implicitWidth
        + (totalActions ? commandes.spacing + nombreActions * touche + largeurAgents + Math.max(0, totalActions - 1) * actions.spacing + largeurCompte : 0)
    readonly property real largeurTitre: {
        const place = Math.min(112, largeurMax - largeurFixe, mesureTitre.advanceWidth + 5)
        return musique && Etat.titre !== "" && place >= 26 ? place : 0
    }
    readonly property real largeurRepos: Math.min(largeurMax, largeurFixe + largeurTitre)
    readonly property real largeurCarte: Math.min(largeurMax, circuit ? 364 : 348)
    readonly property int margeCarte: etroite ? 11 : 18
    readonly property int hauteurEntete: 36
    implicitWidth: deployee ? Math.max(largeurRepos, largeurCarte) : largeurRepos
    implicitHeight: deployee ? hauteurRepos + hauteurEntete + (contenu.item?.implicitHeight ?? 0) + 12 : hauteurRepos
    clip: true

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
        readonly property real droite: Math.max(1, width - 1)
        readonly property real bas: Math.max(1, height - 1)
        ShapePath {
            fillColor: PetalePanneaux.papier
            strokeColor: ile.balise ? PetalePanneaux.accent : PetalePanneaux.filet; strokeWidth: 1
            PathSvg {
                path: {
                    const w = coque.droite, h = coque.bas, b = Math.min(10, w / 5, h / 3)
                    if (ile.balise) return `M${b},1 H${w} V${h-b} L${w-b},${h} H1 V${b} Z`
                    if (ile.circuit) return `M1,5 H${b+1} V1 H${w-b} V5 H${w} V${h-4} H${w-b} V${h} H${b+1} V${h-4} H1 Z`
                    return `M1,1 H${w-b} L${w},${b+1} V${h} H${b+1} L1,${h-b} Z`
                }
            }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: PetalePanneaux.accent; strokeWidth: ile.balise ? 2 : 1
            PathSvg {
                path: {
                    const w = coque.droite, h = coque.bas
                    if (w < 52 || h < 26) return ""
                    if (ile.balise) return `M5,15 l10,-10 M5,22 l17,-17 M${w-5},17 l-10,10 M${w-5},10 l-17,17`
                    if (ile.circuit) return `M3,9 h10 l5,-5 h12 M3,22 h6 M${w-3},9 h-10 l-5,-5 h-12 M${w-3},22 h-6 M16,${h-3} h12 M${w-16},${h-3} h-12`
                    return `M5,4 h22 M${w-27},${h-3} h22`
                }
            }
        }
    }

    Item {
        anchors.top: parent.top; anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width, ile.largeurRepos); height: ile.hauteurRepos
        Row {
            id: commandes
            anchors.centerIn: parent
            scale: Math.min(1, parent.width / Math.max(1, ile.largeurFixe + ile.largeurTitre))
            spacing: 5
            ControleAction {
                id: horloge
                objectName: "nc-cyberjaune-heure"
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: reperes.implicitWidth + 8
                width: implicitWidth; height: ile.touche; padding: 0
                text: ile.libelleHorloge
                Accessible.description: Etat.heure + (meteo.visible ? " · " + meteo.text : "")
                    + (Modes.pastille ? " · " + Reglages.t("Mode Concentration actif", "Focus mode on") : "")
                onClicked: ile.activerHorloge()
                readonly property color texteSignal: !Couleurs.couleursFond ? PetalePanneaux.papier
                    : contientPointeur ? Couleurs.texteSur(PetalePanneaux.ambre) : PetalePanneaux.surAccent
                background: Rectangle {
                    color: ile.modeSignal ? (horloge.contientPointeur ? PetalePanneaux.ambre : PetalePanneaux.accent)
                        : horloge.contientPointeur ? PetalePanneaux.rose : ile.circuit ? PetalePanneaux.fondDoux : "transparent"
                    border.width: ile.circuit ? 1 : 0; border.color: PetalePanneaux.filet
                }
                contentItem: Item {
                    Row {
                        id: reperes
                        anchors.centerIn: parent
                        spacing: 6
                        Ico {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: ile.largeurMax >= 150
                            nom: ile.balise ? "warning" : ile.circuit ? "memory" : "bolt"
                            taille: 14; color: ile.modeSignal ? horloge.texteSignal : PetalePanneaux.accent
                            Accessible.ignored: true
                        }
                        Libelle {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Etat.heure
                            color: ile.modeSignal ? horloge.texteSignal : PetalePanneaux.accent
                            font.pixelSize: ile.etroite ? 15 : ile.balise ? 16 : 18; font.weight: Font.Bold
                            font.features: ({ "tnum": 1 })
                        }
                        Libelle {
                            id: meteo
                            objectName: "nc-cyberjaune-meteo"
                            anchors.verticalCenter: parent.verticalCenter
                            visible: Etat.meteoPilule && ile.largeurMax >= 150
                            text: Etat.meteo.temp + "°"
                            color: ile.modeSignal ? PetalePanneaux.papier : PetalePanneaux.secondaire
                            font.pixelSize: 11; font.features: ({ "tnum": 1 })
                        }
                        Ico {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: Modes.pastille; nom: Modes.actifIcone; taille: 14
                            color: ile.modeSignal ? PetalePanneaux.papier : PetalePanneaux.sarcelle
                            Accessible.ignored: true
                        }
                    }
                }
            }
            Row {
                id: actions
                visible: ile.totalActions > 0
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Bouton {
                    objectName: "nc-cyberjaune-ouvrir-musique"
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
                    objectName: "nc-cyberjaune-ouvrir-notifications"
                    visible: ile.notifications; actif: ile.page === "notifications"
                    width: ile.touche + ile.largeurCompte; symbole: "notifications"
                    text: Reglages.t("Ouvrir les notifications", "Open notifications")
                    Accessible.description: ile.nonLues ? ile.nonLues + Reglages.t(" non lues", " unread") : ""
                    onClicked: ile.basculerPage("notifications")
                    Libelle {
                        id: chiffre
                        x: ile.touche; width: ile.largeurCompte
                        anchors.verticalCenter: parent.verticalCenter
                        visible: width > 0; text: ile.compte; color: PetalePanneaux.accent; font.pixelSize: 10
                        font.features: ({ "tnum": 1 })
                    }
                    Rectangle {
                        visible: ile.nonLues > 0 && ile.largeurCompte === 0
                        x: ile.touche - 6; y: 3; width: 4; height: 4; color: PetalePanneaux.accent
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

    Item {
        id: carte
        objectName: "nc-cyberjaune-carte"
        anchors.horizontalCenter: parent.horizontalCenter; y: ile.hauteurRepos
        width: ile.largeurCarte; height: Math.max(0, ile.height - y)
        visible: ile.dessineCarte && height > 0
        enabled: ile.deployee && ile.width >= width - 1 && height >= ile.hauteurEntete
        Rectangle {
            x: ile.margeCarte; width: Math.max(0, parent.width - 2 * x); height: 1
            color: PetalePanneaux.filet
            Rectangle { width: Math.min(parent.width, ile.balise ? 28 : 12); height: 1; color: PetalePanneaux.accent }
        }
        Libelle {
            x: ile.margeCarte; width: Math.max(0, fermer.x - x - 4); height: ile.hauteurEntete
            text: ile.dernierePage === "musique" ? Reglages.t("LECTEUR", "PLAYER") : "NOTIFICATIONS"
            color: PetalePanneaux.accent
            font.pixelSize: ile.etroite ? 12 : 14; font.weight: Font.Bold; font.letterSpacing: 1
            Accessible.role: Accessible.Heading
        }
        Bouton {
            id: fermer
            objectName: "nc-cyberjaune-replier"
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
                cyberJaune: true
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
