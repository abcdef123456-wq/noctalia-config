pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes

CapsuleIle {
    id: ile
    objectName: "nc-penombre-" + variante

    readonly property bool pli: variante === "pli"
    readonly property bool sceau: variante === "sceau"
    readonly property bool deployee: page === "notifications" || page === "musique"
    readonly property bool montreMusique: page === "musique" || (Etat.aMusique && Etat.vues.includes("musique"))
    readonly property bool montreNotifs: !Partage.silence && (page === "notifications"
        || (Notifs.liste.length > 0 && Etat.vues.includes("notifications")))
    readonly property color papier: PetalePanneaux.papier
    readonly property color accent: PetalePanneaux.accent

    readonly property bool etroite: largeurMax < 226
    readonly property int hauteurRepos: 30
    readonly property int touche: largeurMax < 136 ? 19 : etroite ? 21 : 24
    readonly property int marge: largeurMax < 136 ? 5 : pli ? 13 : 10
    readonly property int nombreActions: Number(VpnEtat.indicateur) + Number(montreMusique) + Number(montreNotifs)
    readonly property bool montreAppel: ile.montreAppelIntegre
    readonly property bool montreAgents: ile.montreAgentsIntegre && !ile.sceau
    badgeAgentsIntegre: pastilleAgents.visible
    ancreAgents: pastilleAgents
    readonly property real largeurExtra: (montreAppel ? pastilleAppel.implicitWidth : 0) + (montreAgents ? pastilleAgents.implicitWidth : 0) + (montreAppel && montreAgents ? actions.spacing : 0)
    readonly property real largeurFixe: 2 * marge + reperes.implicitWidth
        + (nombreActions > 0 || largeurExtra > 0 ? 6 + nombreActions * touche + Math.max(0, nombreActions - 1) * actions.spacing + (largeurExtra > 0 ? largeurExtra + (nombreActions > 0 ? actions.spacing : 0) : 0) : 0)
    readonly property real largeurTitre: {
        const disponible = Math.min(112, titreCompact.implicitWidth + 5, largeurMax - largeurFixe)
        return montreMusique && !etroite && disponible >= 24 ? disponible : 0
    }
    readonly property real largeurNaturelle: largeurFixe + largeurTitre
    readonly property real largeurRepos: Math.min(largeurMax, largeurNaturelle)
    readonly property real largeurCarte: Math.min(largeurMax, pli ? 352 : sceau ? 320 : 342)
    readonly property int margeCarte: etroite ? 9 : 16
    readonly property int hauteurEntete: etroite ? 32 : 39
    readonly property int dessusCarte: hauteurRepos + (sceau ? 8 : 0)
    readonly property int margeBas: pli ? 16 : 12
    readonly property real hauteurCarte: hauteurEntete + (contenu.item?.implicitHeight ?? 0) + margeBas
    implicitWidth: deployee ? Math.max(largeurRepos, largeurCarte) : largeurRepos
    implicitHeight: deployee ? dessusCarte + hauteurCarte : hauteurRepos
    clip: true

    readonly property Item zonePrincipale: sceau ? bande : ile
    readonly property Item zoneCarte: sceau && deployee && carte.height > 0 ? carte : null

    // Le fond suit la géométrie animée. Au repli, le dessin finit sa course sans garder de zones cliquables.
    property string dernierePage: ""
    Binding on dernierePage { when: ile.deployee; value: ile.page; restoreMode: Binding.RestoreNone }
    readonly property string pageCarte: deployee ? page : dernierePage
    readonly property bool dessineCarte: deployee || (dernierePage !== "" && height > dessusCarte + .5)

    Shape {
        id: feuille
        anchors.fill: parent
        visible: !ile.sceau
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: ile.papier
            strokeColor: PetalePanneaux.filet
            strokeWidth: 1
            PathSvg {
                path: {
                    const w = Math.max(1, feuille.width - .5), h = Math.max(1, feuille.height - .5)
                    const b = Math.min(ile.pli ? 12 : 7, w / 5, h / 3)
                    return ile.pli ? `M${b},.5 H${w} V${h-b} L${w-b},${h} H.5 V${b} Z`
                        : `M${b},.5 H${w-b} L${w},${b} V${h-b} L${w-b},${h} H${b} L.5,${h-b} V${b} Z`
                }
            }
        }
        ShapePath {
            fillColor: PetalePanneaux.rose
            strokeColor: "transparent"
            PathSvg {
                path: {
                    const w = Math.max(1, feuille.width - 1), h = Math.max(1, feuille.height - 1)
                    const b = Math.min(ile.pli ? 11 : 5, w / 5, h / 3)
                    return ile.pli ? `M${w-b},${h} V${h-b} H${w} Z` : `M${b+1},${h} L1,${h-b} L${b*6},${h} Z`
                }
            }
        }
    }

    Item {
        id: bande
        objectName: "nc-penombre-bande"
        anchors.horizontalCenter: parent.horizontalCenter
        height: ile.hauteurRepos
        width: Math.min(parent.width, ile.sceau ? ile.largeurRepos : parent.width)
        readonly property real echelle: Math.min(1, width / Math.max(1, ile.largeurNaturelle))

        Rectangle {
            anchors.fill: parent
            visible: ile.sceau
            radius: height / 2
            color: ile.papier
            border.color: PetalePanneaux.filet
        }
        ControleAction {
            x: ile.marge * bande.echelle; y: (parent.height - height) / 2
            width: reperes.implicitWidth; height: ile.touche
            scale: bande.echelle; transformOrigin: Item.Left
            text: ile.libelleHorloge
            onClicked: ile.activerHorloge()
            background: Rectangle {
                radius: ile.sceau ? height / 2 : 4
                color: parent.contientPointeur ? PetalePanneaux.rose : "transparent"
            }
            contentItem: Row {
                id: reperes
                spacing: ile.etroite ? 4 : 7
                Signature { visible: ile.largeurMax >= 158; anchors.verticalCenter: parent.verticalCenter }
                Libelle {
                    anchors.verticalCenter: parent.verticalCenter
                    objectName: "nc-penombre-heure"
                    text: Etat.heure
                    font.family: PetalePanneaux.titre; font.pixelSize: ile.etroite ? 15 : 18; font.weight: Font.DemiBold
                    font.features: ({ "tnum": 1 })
                }
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Etat.meteoPilule && ile.largeurMax >= 145
                    spacing: 3
                    Ico {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !ile.etroite
                        nom: Etat.meteo.icone || "cloud"; taille: 13; width: taille
                        color: PetalePanneaux.secondaire; Accessible.ignored: true
                    }
                    Libelle {
                        anchors.verticalCenter: parent.verticalCenter
                        objectName: "nc-penombre-meteo"
                        text: Etat.meteo.temp + "°"; color: PetalePanneaux.secondaire; font.pixelSize: 11
                    }
                }
            }
        }
        Row {
            id: actions
            x: parent.width - (implicitWidth + ile.marge) * bande.echelle
            y: (parent.height - height) / 2
            height: ile.touche; spacing: 2
            scale: bande.echelle; transformOrigin: Item.Left
            visible: VpnEtat.indicateur || ile.montreMusique || ile.montreNotifs || ile.montreAppel || ile.montreAgents
            Bouton {
                objectName: "nc-penombre-vpn"
                visible: VpnEtat.indicateur
                symbole: "shield_lock"
                text: Reglages.t("VPN connecté · Ouvrir les tunnels", "VPN connected · Manage tunnels")
                onClicked: VpnEtat.demanderPanneau()
            }
            Bouton {
                id: ouvrirMusique
                objectName: "nc-penombre-ouvrir-musique"
                visible: ile.montreMusique
                enCours: ile.page === "musique"
                width: ile.touche + ile.largeurTitre
                symbole: "music_note"
                text: Reglages.t("Ouvrir le lecteur musical", "Open music player")
                Accessible.description: Etat.titre
                onClicked: ile.basculerPage("musique")
                Libelle {
                    id: titreCompact
                    x: ile.touche; width: Math.max(0, ile.largeurTitre - 5)
                    anchors.verticalCenter: parent.verticalCenter
                    visible: width > 0
                    text: Etat.titre; font.pixelSize: 11
                }
            }
            Bouton {
                objectName: "nc-penombre-ouvrir-notifications"
                visible: ile.montreNotifs
                enCours: ile.page === "notifications"
                symbole: "notifications"
                text: Reglages.t("Ouvrir les notifications", "Open notifications")
                Accessible.description: Notifs.nonLues ? Notifs.nonLues + Reglages.t(" non lues", " unread") : ""
                onClicked: ile.basculerPage("notifications")
                Rectangle {
                    x: parent.width - 7; y: 3; width: 4; height: 4; radius: 2
                    visible: Notifs.nonLues > 0; color: ile.accent
                }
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

    Item {
        id: carte
        objectName: "nc-penombre-carte"
        anchors.horizontalCenter: parent.horizontalCenter
        y: ile.dessusCarte
        width: Math.min(parent.width, ile.largeurCarte)
        height: Math.max(0, parent.height - y)
        visible: ile.dessineCarte && height > 0
        enabled: ile.deployee && width >= ile.largeurCarte - 1 && height >= ile.hauteurEntete
        clip: true
        Rectangle {
            anchors.fill: parent
            visible: ile.sceau
            color: ile.papier; border.color: PetalePanneaux.filet; radius: 10
        }
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: ile.largeurCarte; height: parent.height
            Rectangle {
                x: ile.margeCarte; y: ile.sceau ? ile.hauteurEntete - 5 : .5
                width: Math.max(0, parent.width - 2 * x); height: 1
                color: PetalePanneaux.filet
            }
            Libelle {
                x: ile.sceau ? ile.margeCarte + fermer.width + 3 : ile.margeCarte
                width: Math.max(0, fermer.x - x - 3)
                height: ile.hauteurEntete - (ile.sceau ? 5 : 0)
                horizontalAlignment: ile.sceau ? Text.AlignHCenter : ile.pli ? Text.AlignRight : Text.AlignLeft
                text: ile.pageCarte === "musique" ? Reglages.t("À l’écoute", "Now playing") : Reglages.t("Notifications", "Notifications")
                font.family: PetalePanneaux.titre; font.pixelSize: ile.etroite ? 15 : 19; font.weight: Font.DemiBold
                Accessible.role: Accessible.Heading
            }
            Bouton {
                id: fermer
                objectName: "nc-penombre-replier"
                x: parent.width - ile.margeCarte - width
                y: Math.round((ile.hauteurEntete - height - (ile.sceau ? 5 : 0)) / 2)
                symbole: "expand_less"
                text: Reglages.t("Replier l’île", "Collapse island")
                onClicked: ile.replier()
            }
            Loader {
                id: contenu
                x: ile.margeCarte; y: ile.hauteurEntete
                width: Math.max(1, parent.width - 2 * x)
                active: ile.dessineCarte
                enabled: carte.height >= y + height - 1
                sourceComponent: ContenuIleContextuel {
                    penombre: true
                    variante: ile.variante
                    page: ile.pageCarte
                }
            }
        }
    }

    component Signature: Item {
        width: 22; height: 20
        Accessible.ignored: true
        Rectangle {
            anchors.centerIn: parent
            width: 18; height: 18; radius: 9
            visible: ile.sceau
            color: PetalePanneaux.rose; border.color: ile.accent
        }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: ile.sceau ? ile.accent : PetalePanneaux.rose
                strokeColor: ile.accent; strokeWidth: 1
                PathSvg {
                    path: ile.sceau ? "M11 5 L15 10 L11 15 L7 10 Z"
                        : ile.pli ? "M4 3 H13 L18 8 V17 H4 Z M13 3 V8 H18"
                        : "M1 12 L6 10 L3 3 L11 8 L16 2 L15 9 L21 7 L18 10 L14 14 L10 17 Z"
                }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: ile.accent; strokeWidth: .8
                PathSvg { path: ile.sceau ? "" : ile.pli ? "M7 11 H15 M7 14 H12" : "M3 3 L10 17 L11 8 L14 14 L16 2" }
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
        property bool enCours: false
        width: ile.touche; height: ile.touche
        padding: 0
        Accessible.name: text
        background: Rectangle {
            radius: ile.sceau ? height / 2 : ile.pli ? 3 : 6
            color: bouton.enCours || bouton.contientPointeur ? PetalePanneaux.rose : "transparent"
        }
        contentItem: Item {
            Ico {
                x: (ile.touche - width) / 2
                anchors.verticalCenter: parent.verticalCenter
                nom: bouton.symbole; taille: 15; width: taille; plein: false; color: ile.accent
                Accessible.ignored: true
            }
        }
    }
}
