pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes

CapsuleIle {
    id: ile
    readonly property string edition: variante === "epreuve" || variante === "fiche" ? variante : "feuillet"
    readonly property bool feuillet: edition === "feuillet"
    readonly property bool epreuve: edition === "epreuve"
    readonly property bool fiche: edition === "fiche"
    objectName: "nc-papier-" + edition

    readonly property bool deployee: page === "notifications" || page === "musique"
    readonly property bool montreMusique: page === "musique" || (Etat.aMusique && Etat.vues.includes("musique"))
    readonly property bool montreNotifs: !Partage.silence && (page === "notifications"
        || (Notifs.liste.length > 0 && Etat.vues.includes("notifications")))
    readonly property int nonLues: montreNotifs ? Notifs.nonLues : 0
    readonly property string compte: nonLues > 99 ? "99+" : nonLues > 0 ? String(nonLues) : ""
    readonly property bool etroite: largeurMax < 226
    readonly property int hauteurRepos: 34
    readonly property int touche: largeurMax < 136 ? 20 : 24
    readonly property int margeGauche: largeurMax < 136 ? 5 : fiche ? 13 : 11
    readonly property int margeDroite: largeurMax < 136 ? 5 : feuillet ? 19 : 11
    readonly property int nombreActions: Number(VpnEtat.indicateur) + Number(montreMusique) + Number(montreNotifs)
    readonly property bool montreAppel: ile.montreAppelIntegre
    readonly property bool montreAgents: ile.montreAgentsIntegre
    badgeAgentsIntegre: pastilleAgents.visible
    ancreAgents: pastilleAgents
    readonly property real largeurCompte: montreNotifs && compte !== "" && largeurMax >= 150 ? mesureCompte.advanceWidth + 3 : 0
    readonly property real largeurExtra: (montreAppel ? pastilleAppel.implicitWidth : 0) + (montreAgents ? pastilleAgents.implicitWidth : 0) + (montreAppel && montreAgents ? actions.spacing : 0)
    readonly property real largeurFixe: margeGauche + margeDroite + reperes.implicitWidth + largeurCompte
        + (nombreActions > 0 || largeurExtra > 0 ? ecartActivite + nombreActions * touche + Math.max(0, nombreActions - 1) * actions.spacing + (largeurExtra > 0 ? largeurExtra + (nombreActions > 0 ? actions.spacing : 0) : 0) : 0)
    readonly property int ecartActivite: etroite ? 5 : 12
    readonly property real largeurTitre: {
        const disponible = Math.min(112, mesureTitre.advanceWidth + 4, largeurMax - largeurFixe)
        return montreMusique && Etat.titre !== "" && disponible >= 24 ? disponible : 0
    }
    readonly property real largeurNaturelle: largeurFixe + largeurTitre
    readonly property real largeurRepos: Math.min(largeurMax, largeurNaturelle)
    readonly property real largeurCarte: Math.min(largeurMax, epreuve ? 368 : 360)
    readonly property int margeCarte: etroite ? (epreuve ? 9 : 7) : (epreuve ? 21 : 18)
    readonly property int hauteurEntete: etroite ? 33 : 38
    readonly property int margeBas: 9
    implicitWidth: deployee ? Math.max(largeurRepos, largeurCarte) : largeurRepos
    implicitHeight: deployee ? hauteurRepos + hauteurEntete + (contenu.item?.implicitHeight ?? 0) + margeBas : hauteurRepos
    clip: true

    TextMetrics { id: mesureCompte; text: ile.compte; font: chiffre.font }
    TextMetrics { id: mesureTitre; text: Etat.titre; font: titreCompact.font }

    readonly property Item zonePrincipale: ile

    // Le contenu garde sa dernière page pendant le repli, mais n'intercepte plus les entrées.
    property string dernierePage: ""
    Binding on dernierePage { when: ile.deployee; value: ile.page; restoreMode: Binding.RestoreNone }
    readonly property string pageCarte: deployee ? page : dernierePage
    readonly property bool dessineCarte: deployee || (dernierePage !== "" && height > hauteurRepos + .5)

    Shape {
        id: feuille
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        Accessible.ignored: true
        readonly property real droite: Math.max(.5, width - .5)
        readonly property real bas: Math.max(.5, height - 2.5)
        readonly property real coupe: Math.min(ile.feuillet ? 16 : 9, (droite - .5) / 4, bas / 3)
        ShapePath {
            fillColor: PetalePanneaux.papier
            strokeColor: PetalePanneaux.filet
            strokeWidth: 1
            PathSvg {
                path: {
                    const w = feuille.droite, h = feuille.bas, c = feuille.coupe
                    if (ile.feuillet) return `M.5,.5 H${w-c} L${w},${c+.5} V${h} H.5 Z`
                    if (ile.fiche) return `M.5,${c+.5} Q.5,.5 ${2*c+.5},.5 H${w-c} L${w},${c+.5} V${h-c} L${w-c},${h} H.5 Z`
                    return `M.5,.5 H${w} V${h} H.5 Z`
                }
            }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: Qt.alpha(PetalePanneaux.secondaire, .38)
            strokeWidth: 2
            capStyle: ShapePath.FlatCap
            PathSvg {
                path: ile.fiche ? `M.5,${feuille.bas+1} H${feuille.droite-feuille.coupe}`
                    : `M.5,${feuille.bas+1} H${feuille.droite}`
            }
        }
        ShapePath {
            fillColor: ile.feuillet ? PetalePanneaux.fondDoux : "transparent"
            strokeColor: PetalePanneaux.filet
            strokeWidth: 1
            PathSvg {
                path: ile.feuillet ? `M${feuille.droite-feuille.coupe},.5 v${feuille.coupe} h${feuille.coupe} Z` : ""
            }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: PetalePanneaux.filet
            strokeWidth: 1
            PathSvg {
                path: ile.epreuve && feuille.droite > 10
                    ? `M4.5,4.5 H${feuille.droite-4} V${feuille.bas-4} H4.5 Z` : ""
            }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: PetalePanneaux.accent
            strokeWidth: 1.3
            capStyle: ShapePath.FlatCap
            PathSvg {
                path: {
                    if (!ile.epreuve || feuille.droite < 25) return ""
                    const w = feuille.droite - 2, h = feuille.bas - 2
                    return `M2.5,9.5 V2.5 H9.5 M${w-7},2.5 H${w} V9.5 M2.5,${h-7} V${h} H9.5 M${w-7},${h} H${w} V${h-7}`
                }
            }
        }
    }
    Rectangle {
        x: 3; y: 10; width: 3; height: Math.max(0, ile.height - 22)
        visible: ile.fiche && ile.width >= 35
        color: PetalePanneaux.accent
        Accessible.ignored: true
    }

    Item {
        id: bande
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width; height: ile.hauteurRepos
        readonly property real echelle: Math.max(0, Math.min(1, width / Math.max(1, ile.largeurNaturelle)))

        ControleAction {
            x: ile.margeGauche * bande.echelle; y: (parent.height - height) / 2 - 1
            width: reperes.implicitWidth; height: ile.touche
            scale: bande.echelle; transformOrigin: Item.Left
            padding: 0
            text: ile.libelleHorloge
            Accessible.description: Etat.heure + (meteo.visible ? " · " + temperature.text : "")
            onClicked: ile.activerHorloge()
            background: Rectangle {
                radius: 2
                color: parent.contientPointeur ? PetalePanneaux.fondDoux : "transparent"
            }
            contentItem: Row {
                id: reperes
                spacing: ile.etroite ? 4 : 7
                Ico {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: ile.largeurMax >= 150
                    nom: ile.feuillet ? "draft" : ile.epreuve ? "straighten" : "description"
                    taille: 15; width: taille; color: PetalePanneaux.accent
                    Accessible.ignored: true
                }
                Libelle {
                    anchors.verticalCenter: parent.verticalCenter
                    objectName: "nc-papier-heure"
                    text: Etat.heure
                    font.family: PetalePanneaux.titre; font.pixelSize: ile.etroite ? 16 : 19; font.weight: Font.DemiBold
                    font.features: ({ "tnum": 1 })
                }
                Row {
                    id: meteo
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Etat.meteoPilule && ile.largeurMax >= 140
                    spacing: 4
                    Ico {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !ile.etroite
                        nom: Etat.meteo.icone || "cloud"; taille: 14; width: taille
                        color: PetalePanneaux.secondaire
                        Accessible.ignored: true
                    }
                    Libelle {
                        id: temperature
                        anchors.verticalCenter: parent.verticalCenter
                        objectName: "nc-papier-meteo"
                        text: Etat.meteo.temp + "°"; color: PetalePanneaux.secondaire; font.pixelSize: 11
                    }
                }
                TemoinsIle { anchors.verticalCenter: parent.verticalCenter; visible: presents && !ile.etroite }
            }
        }
        Rectangle {
            x: (ile.margeGauche + reperes.implicitWidth + (ile.ecartActivite - 1) / 2) * bande.echelle
            y: 9; width: 1; height: 14
            visible: (ile.nombreActions > 0 || ile.montreAppel || ile.montreAgents) && !ile.etroite && bande.echelle >= .8
            color: PetalePanneaux.filet
            Accessible.ignored: true
        }
        Row {
            id: actions
            x: parent.width - (implicitWidth + ile.margeDroite) * bande.echelle
            y: (parent.height - height) / 2 - 1
            height: ile.touche; spacing: 2
            scale: bande.echelle; transformOrigin: Item.Left
            Bouton {
                objectName: "nc-papier-ouvrir-musique"
                visible: ile.montreMusique
                enCours: ile.page === "musique"
                width: ile.touche + ile.largeurTitre
                symbole: "music_note"
                text: Reglages.t("Ouvrir le lecteur musical", "Open music player")
                Accessible.description: Etat.titre
                onClicked: ile.basculerPage("musique")
                Libelle {
                    id: titreCompact
                    x: ile.touche; width: Math.max(0, ile.largeurTitre - 4)
                    anchors.verticalCenter: parent.verticalCenter
                    visible: width > 0
                    text: Etat.titre; font.pixelSize: 11
                }
            }
            Bouton {
                objectName: "nc-papier-ouvrir-notifications"
                visible: ile.montreNotifs
                enCours: ile.page === "notifications"
                width: ile.touche + ile.largeurCompte
                symbole: "notifications"
                text: Reglages.t("Ouvrir les notifications", "Open notifications")
                Accessible.description: ile.nonLues ? ile.nonLues + Reglages.t(" non lues", " unread") : ""
                onClicked: ile.basculerPage("notifications")
                Libelle {
                    id: chiffre
                    x: ile.touche - 1; width: ile.largeurCompte
                    anchors.verticalCenter: parent.verticalCenter
                    visible: width > 0
                    text: ile.compte; color: PetalePanneaux.accent; font.pixelSize: 10; font.weight: Font.DemiBold
                    font.features: ({ "tnum": 1 })
                }
                Rectangle {
                    x: ile.touche - 6; y: 3; width: 4; height: 4; radius: 2
                    visible: ile.nonLues > 0 && ile.largeurCompte === 0
                    color: PetalePanneaux.accent
                }
            }
            Bouton {
                objectName: "nc-papier-vpn"
                visible: VpnEtat.indicateur
                symbole: "shield_lock"; teinte: PetalePanneaux.boisRose
                text: Reglages.t("VPN connecté · Ouvrir les tunnels", "VPN connected · Manage tunnels")
                onClicked: VpnEtat.demanderPanneau()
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
        objectName: "nc-papier-carte"
        anchors.horizontalCenter: parent.horizontalCenter
        y: ile.hauteurRepos
        width: Math.min(parent.width, ile.largeurCarte)
        height: Math.max(0, parent.height - y)
        visible: ile.dessineCarte && height > 0
        enabled: ile.deployee && width >= ile.largeurCarte - 1 && height >= ile.hauteurEntete
        clip: true

        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: ile.largeurCarte; height: parent.height
            readonly property bool iconeEntete: !ile.epreuve && width >= 160
            readonly property bool pleineLargeur: width >= 110
            Rectangle {
                x: ile.margeCarte; y: 0
                width: Math.max(0, parent.width - 2 * x); height: 1
                color: PetalePanneaux.filet
            }
            Ico {
                x: ile.margeCarte; y: (ile.hauteurEntete - height) / 2
                visible: parent.iconeEntete
                nom: ile.pageCarte === "musique" ? "music_note" : "notifications"
                taille: 16; width: taille; height: taille
                color: PetalePanneaux.accent
                Accessible.ignored: true
            }
            Libelle {
                x: ile.margeCarte + (ile.epreuve && parent.pleineLargeur ? fermer.width + 3 : parent.iconeEntete ? 22 : 0)
                width: Math.max(0, fermer.x - x - 3); height: ile.hauteurEntete
                horizontalAlignment: ile.epreuve ? Text.AlignHCenter : Text.AlignLeft
                text: ile.pageCarte === "musique" ? Reglages.t("À l’écoute", "Now playing") : Reglages.t("Notifications", "Notifications")
                font.family: PetalePanneaux.titre; font.pixelSize: ile.etroite ? 16 : 22; font.weight: Font.DemiBold
                Accessible.role: Accessible.Heading
            }
            Bouton {
                id: fermer
                objectName: "nc-papier-replier"
                x: Math.max(0, parent.width - ile.margeCarte - width)
                y: (ile.hauteurEntete - height) / 2
                symbole: "expand_less"
                text: Reglages.t("Replier l’île", "Collapse island")
                onClicked: ile.replier()
            }
            Rectangle {
                x: ile.margeCarte; y: ile.hauteurEntete - 4
                width: Math.max(0, parent.width - 2 * x); height: 1
                color: PetalePanneaux.filet
            }
            Loader {
                id: contenu
                x: ile.margeCarte; y: ile.hauteurEntete
                width: Math.max(1, parent.width - 2 * x)
                active: ile.dessineCarte
                enabled: carte.height >= y + height - 1
                sourceComponent: ContenuIleContextuel {
                    papierEditorial: true
                    variante: ile.edition
                    page: ile.pageCarte
                }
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
        property color teinte: PetalePanneaux.accent
        width: ile.touche; height: ile.touche
        padding: 0
        Accessible.name: text
        background: Rectangle {
            radius: 2
            color: bouton.enCours || bouton.contientPointeur ? PetalePanneaux.fondDoux : "transparent"
        }
        contentItem: Item {
            Ico {
                x: (ile.touche - width) / 2
                anchors.verticalCenter: parent.verticalCenter
                nom: bouton.symbole; taille: 15; width: taille; plein: false; color: bouton.teinte
                Accessible.ignored: true
            }
        }
    }
}
