pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes

CapsuleIle {
    id: aube
    objectName: "nc-rose-aube"

    readonly property bool arche: variante === "arche"
    readonly property bool medaillon: variante === "medaillon"
    readonly property bool deployee: page === "notifications" || page === "musique"
    readonly property bool actionsDansEntete: deployee && !medaillon
    readonly property bool montreMusique: Etat.aMusique && Etat.vues.includes("musique")
    readonly property bool montreNotifs: !Partage.silence && Notifs.liste.length > 0 && Etat.vues.includes("notifications")
    readonly property bool montreAgents: aube.montreAgentsIntegre
    readonly property bool montreAppel: aube.montreAppelIntegre
    readonly property bool aContexte: montreMusique || montreNotifs || montreAppel || montreAgents
    badgeAgentsIntegre: pastilleAgents.visible
    ancreAgents: pastilleAgents
    readonly property int nonLues: Partage.silence ? 0 : Notifs.nonLues
    readonly property bool vpnConnecte: VpnEtat.indicateur
    readonly property color papier: PetalePanneaux.papier
    readonly property color accent: PetalePanneaux.accent

    readonly property bool etroite: largeurMax < (medaillon ? 290 : 220)
    readonly property int hauteurRepos: 30
    readonly property int tailleBouton: medaillon && largeurMax < 188 ? 17 : etroite ? 20 : 24
    readonly property int ecart: etroite ? 4 : 7
    readonly property int margeRepos: etroite ? 5 : arche ? 15 : 10
    readonly property int margeSatellite: etroite ? 4 : 6
    readonly property int margeCarte: largeurMax < 244 ? 8 : 16
    readonly property int hauteurEntete: arche ? 42 : 36
    readonly property int dessusCarte: medaillon ? hauteurRepos + 8 : 0
    readonly property int largeurCarte: Math.min(largeurMax, medaillon ? 320 : arche ? 348 : 342)
    readonly property real largeurReperes: reperes.implicitWidth + (vpnConnecte ? reperes.spacing + tailleBouton : 0)
    readonly property real largeurNoyau: Math.min(largeurMax, largeurReperes + 2 * margeRepos)
    readonly property real gaucheSatellite: largeurNoyau / 2 + ecart
    readonly property real espaceActivites: medaillon ? largeurMax / 2 - gaucheSatellite - 2 * margeSatellite
                                                       : largeurMax - largeurNoyau - ecart - (etroite ? 0 : 1 + ecart)
    readonly property real largeurIcones: (montreMusique ? tailleBouton : 0) + (montreNotifs ? tailleBouton : 0)
                                           + (montreMusique && montreNotifs ? 2 : 0)
                                           + (montreAppel ? pastilleAppel.implicitWidth + ((montreMusique || montreNotifs) ? 2 : 0) : 0)
                                           + (montreAgents ? pastilleAgents.implicitWidth + ((montreMusique || montreNotifs || montreAppel) ? 2 : 0) : 0)
    readonly property real largeurActivites: largeurIcones + (montreMusique ? ouvrirMusique.largeurLibelle : 0)
    readonly property real largeurSatellite: largeurActivites + 2 * margeSatellite
    readonly property real droiteSatellite: gaucheSatellite + largeurSatellite
    readonly property real largeurRepos: Math.min(largeurMax, medaillon
        ? (aContexte ? 2 * droiteSatellite : largeurNoyau)
        : largeurNoyau + (aContexte ? ecart + largeurActivites + (etroite ? 0 : 1 + ecart) : 0))
    readonly property real gaucheCarte: aContexte ? Math.max(-largeurMax / 2, droiteSatellite - largeurCarte) : -largeurCarte / 2

    // La largeur enveloppe aussi le vide à gauche du noyau, pour que l'heure ne quitte jamais le centre.
    implicitWidth: !deployee ? largeurRepos : medaillon
        ? Math.max(largeurRepos, -2 * gaucheCarte, 2 * (gaucheCarte + largeurCarte)) : largeurCarte
    implicitHeight: deployee ? dessusCarte + hauteurCarte : hauteurRepos
    readonly property real hauteurCarte: hauteurEntete + 8 + contenu.height + 10

    // Le parent anime width et height. Le dernier contenu disparaît dans ce viewport, sans rester interactif.
    property string dernierePage: ""
    onPageChanged: if (page === "notifications" || page === "musique") dernierePage = page
    readonly property bool afficheCarte: deployee || (dernierePage !== "" && height > Math.max(hauteurRepos, dessusCarte) + .5)
    readonly property real ouverture: Math.max(0, Math.min(1, medaillon ? surface.height / hauteurCarte
        : (height - hauteurRepos) / Math.max(1, hauteurCarte - hauteurRepos)))
    readonly property real fonduRepos: medaillon ? 1 : Math.max(0, 1 - 2 * ouverture)

    readonly property Item zonePrincipale: medaillon ? noyau : deployee ? surface : empriseRepos
    readonly property Item zoneContexte: medaillon && aContexte ? satellite : null
    readonly property Item zoneCarte: medaillon && deployee && surface.visible ? surface : null
    clip: !medaillon

    Item {
        id: empriseRepos
        width: Math.min(aube.width, aube.largeurRepos); height: aube.hauteurRepos
        x: (aube.width - width) / 2
    }

    Rectangle {
        id: noyau
        objectName: "nc-rose-aube-noyau"
        visible: aube.medaillon
        x: (aube.width - width) / 2
        width: Math.min(aube.width, aube.largeurNoyau); height: aube.hauteurRepos; radius: height / 2
        color: aube.papier; border.color: PetalePanneaux.filet
    }

    Rectangle {
        id: satellite
        objectName: "nc-rose-aube-satellite"
        visible: aube.medaillon && aube.aContexte && width > 0
        x: aube.width / 2 + aube.gaucheSatellite
        width: Math.max(0, Math.min(aube.largeurSatellite, aube.largeurMax / 2 - aube.gaucheSatellite))
        height: aube.hauteurRepos; radius: height / 2
        color: PetalePanneaux.fondDoux; border.color: PetalePanneaux.filet
    }

    Item {
        id: surface
        objectName: aube.medaillon ? "nc-rose-aube-carte-satellite" : "nc-rose-aube-carte"
        property real decalage: 0
        // Ne pas réaligner la carte pendant le repli, même si l'activité s'arrête entre-temps.
        Binding on decalage { value: aube.gaucheCarte; when: aube.deployee; restoreMode: Binding.RestoreNone }
        x: aube.medaillon ? aube.width / 2 + decalage : 0; y: aube.dessusCarte
        width: aube.medaillon ? aube.largeurCarte : aube.width; height: Math.max(0, aube.height - y)
        visible: width > 0 && height > 0 && (!aube.medaillon || aube.afficheCarte)
        opacity: aube.medaillon ? aube.ouverture : 1
        clip: true

        Rectangle {
            visible: !aube.arche
            anchors.fill: parent
            color: aube.papier; radius: aube.medaillon ? 12 : 9; border.color: PetalePanneaux.filet
            Rectangle {
                x: aube.margeCarte; width: Math.max(0, parent.width - 2 * x)
                y: 1; height: 1; color: PetalePanneaux.terracotta
            }
        }
        Shape {
            id: courbe
            anchors.fill: parent
            visible: aube.arche
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: aube.papier; strokeColor: PetalePanneaux.filet; strokeWidth: 1
                PathSvg {
                    path: {
                        const w = Math.max(2, courbe.width) - .5, h = Math.max(2, courbe.height) - .5
                        const r = Math.min(10, h / 5, w / 5), arc = Math.min(30, h * .44)
                        return `M.5,${arc} Q.5,.5 ${w / 2},.5 Q${w},.5 ${w},${arc} V${h - r} Q${w},${h} ${w - r},${h} H${r + .5} Q.5,${h} .5,${h - r} Z`
                    }
                }
            }
        }

        Item {
            id: pageVisuelle
            readonly property real gauche: surface.x + x
            readonly property string page: aube.deployee ? aube.page : aube.dernierePage
            readonly property bool musique: page === "musique"
            readonly property string icone: musique ? "music_note" : "notifications"
            readonly property real finOutils: fermer.x - (aube.actionsDansEntete && aube.vpnConnecte ? aube.tailleBouton + 2 : 0)
            readonly property bool commandesVisibles: aube.deployee && height >= aube.hauteurEntete
            x: (surface.width - width) / 2; width: aube.largeurCarte; height: surface.height
            visible: aube.afficheCarte && aube.ouverture > 0
            enabled: commandesVisibles
            opacity: aube.medaillon ? 1 : Math.min(1, aube.ouverture * 1.5)

            Ico {
                id: signe
                nom: aube.arche ? "wb_twilight" : pageVisuelle.icone
                taille: aube.arche ? 13 : 16
                plein: false; color: aube.accent
                x: aube.arche ? (parent.width - width) / 2 : aube.margeCarte
                y: aube.arche ? 5 : Math.round((aube.hauteurEntete - height) / 2)
                Accessible.ignored: true
            }
            Texte {
                objectName: "nc-rose-aube-entete"
                readonly property real bord: aube.arche ? pageVisuelle.width - pageVisuelle.finOutils + 2 : signe.x + signe.width + 6
                x: bord; y: aube.arche ? 16 : 0
                width: Math.max(0, (aube.arche ? parent.width - bord : pageVisuelle.finOutils) - x)
                height: aube.hauteurEntete - y
                text: pageVisuelle.musique ? Reglages.t("À l’écoute", "Now playing") : Reglages.t("Notifications", "Notifications")
                font.family: PetalePanneaux.titre; font.capitalization: Font.MixedCase
                font.pixelSize: aube.largeurMax < 220 ? 16 : 20; font.weight: Font.DemiBold
                color: PetalePanneaux.encre
                horizontalAlignment: aube.arche ? Text.AlignHCenter : Text.AlignLeft
                Accessible.role: Accessible.Heading
            }
            BoutonRose {
                id: fermer
                objectName: "nc-rose-aube-replier"
                x: parent.width - aube.margeCarte - width
                y: Math.round((aube.hauteurEntete - height) / 2) + (aube.arche ? 5 : 0)
                symbole: "expand_more"
                text: Reglages.t("Replier l’île", "Collapse island")
                onClicked: aube.replier()
            }
            Rectangle {
                y: aube.hauteurEntete; height: 1
                x: aube.margeCarte; width: Math.max(0, parent.width - 2 * x)
                color: PetalePanneaux.filet
            }
            Loader {
                id: contenu
                x: aube.margeCarte; y: aube.hauteurEntete + 8
                width: Math.max(1, parent.width - 2 * x)
                height: item?.implicitHeight ?? 0
                active: aube.afficheCarte
                enabled: aube.deployee && pageVisuelle.height >= y + height - 1
                sourceComponent: ContenuIleContextuel {
                    roseAube: true
                    variante: aube.variante
                    page: pageVisuelle.page
                }
            }
        }
    }

    Row {
        id: reperes
        x: (aube.medaillon ? noyau.x : empriseRepos.x) + aube.margeRepos
        y: (aube.hauteurRepos - height) / 2
        spacing: aube.etroite ? 4 : 7
        opacity: aube.fonduRepos
        Ico {
            visible: !aube.etroite
            anchors.verticalCenter: parent.verticalCenter
            nom: aube.variante === "carnet" ? "notes" : "wb_twilight"
            taille: 15; plein: false; color: aube.accent
            Accessible.ignored: true
        }
        Texte {
            objectName: "nc-rose-aube-heure"
            anchors.verticalCenter: parent.verticalCenter
            text: Etat.heure; color: PetalePanneaux.encre
            font.family: PetalePanneaux.titre; font.pixelSize: aube.etroite ? 16 : 18; font.weight: Font.DemiBold
            font.features: ({ "tnum": 1 })
        }
        Row {
            anchors.verticalCenter: parent.verticalCenter
            visible: Etat.meteoPilule && (!aube.medaillon || aube.largeurMax >= 204 || !aube.aContexte)
            spacing: 3
            Ico {
                visible: !aube.etroite
                anchors.verticalCenter: parent.verticalCenter
                nom: Etat.meteo.icone || "cloud"; taille: 14; plein: false; color: PetalePanneaux.secondaire
                Accessible.ignored: true
            }
            Texte {
                objectName: "nc-rose-aube-meteo"
                anchors.verticalCenter: parent.verticalCenter
                text: Etat.meteo.temp + "°"; color: PetalePanneaux.secondaire
                font.family: PetalePanneaux.corps; font.pixelSize: 11
            }
        }
        TemoinsIle { anchors.verticalCenter: parent.verticalCenter; visible: presents && !aube.etroite }
    }
    ControleAction {
        x: reperes.x; y: 0; width: reperes.width; height: aube.hauteurRepos
        visible: !aube.actionsDansEntete
        text: aube.libelleHorloge
        onClicked: aube.activerHorloge()
    }
    BoutonRose {
        objectName: "nc-rose-aube-vpn"
        visible: aube.vpnConnecte && opacity > 0
        enabled: aube.actionsDansEntete ? pageVisuelle.commandesVisibles : aube.fonduRepos > 0
        opacity: aube.actionsDansEntete ? pageVisuelle.opacity : aube.fonduRepos
        x: aube.actionsDansEntete ? pageVisuelle.gauche + pageVisuelle.finOutils + 2 : reperes.x + reperes.width + reperes.spacing
        y: aube.actionsDansEntete ? fermer.y : (aube.hauteurRepos - height) / 2
        symbole: "shield_lock"
        couleur: PetalePanneaux.sarcelle
        text: Reglages.t("VPN connecté · Ouvrir les tunnels", "VPN connected · Manage tunnels")
        onClicked: VpnEtat.demanderPanneau()
    }

    Rectangle {
        visible: !aube.medaillon && !aube.etroite && aube.aContexte && !aube.actionsDansEntete && opacity > 0
        opacity: aube.fonduRepos
        x: reperes.x + aube.largeurReperes + aube.ecart; y: 8; width: 1; height: 14
        color: PetalePanneaux.filet
    }
    Row {
        visible: aube.aContexte && opacity > 0
        enabled: !aube.actionsDansEntete && aube.fonduRepos > 0
        opacity: aube.fonduRepos
        height: aube.tailleBouton
        spacing: 2
        x: aube.medaillon ? satellite.x + aube.margeSatellite
            : reperes.x + aube.largeurReperes + aube.ecart + (aube.etroite ? 0 : 1 + aube.ecart)
        y: (aube.hauteurRepos - height) / 2
        BoutonRose {
            id: ouvrirMusique
            objectName: "nc-rose-aube-ouvrir-musique"
            visible: aube.montreMusique
            actif: aube.page === "musique"
            symbole: "music_note"
            libelle: Etat.titre
            limiteLibelle: Math.min(100, aube.espaceActivites - aube.largeurIcones - 4)
            text: Reglages.t("Ouvrir le lecteur musical", "Open music player")
            Accessible.description: libelle
            onClicked: aube.basculerPage("musique")
        }
        BoutonRose {
            objectName: "nc-rose-aube-ouvrir-notifications"
            visible: aube.montreNotifs
            actif: aube.page === "notifications"
            symbole: "notifications"
            point: aube.nonLues > 0
            text: Reglages.t("Ouvrir les notifications", "Open notifications")
            Accessible.description: aube.nonLues > 0 ? aube.nonLues + Reglages.t(" non lues", " unread") : ""
            onClicked: aube.basculerPage("notifications")
        }
        PastilleAppel {
            id: pastilleAppel
            anchors.verticalCenter: parent.verticalCenter
            visible: aube.montreAppel
            variante: aube.variante
            compacte: aube.largeurMax < 300 || aube.montreAgents
            hauteur: Math.min(22, aube.tailleBouton)
            onActiver: aube.ouvrirAppel()
        }
        PastilleAgents {
            id: pastilleAgents
            anchors.verticalCenter: parent.verticalCenter
            visible: aube.montreAgents
            variante: aube.variante
            compacte: aube.largeurMax < 260 || (aube.medaillon && aube.montreAppel)
            hauteur: Math.min(22, aube.tailleBouton)
            actif: !!(Agents.panneauOuvert ?? false)
            onActiver: source => aube.basculerAgents(source)
        }
    }

    component BoutonRose: ControleAction {
        id: bouton
        required property string symbole
        property string libelle: ""
        property real limiteLibelle: 0
        property bool actif: false
        property bool point: false
        property color couleur: aube.accent
        readonly property real largeurLibelle: limiteLibelle >= 18 && libelle !== "" ? Math.min(limiteLibelle, legende.implicitWidth) + 4 : 0
        width: aube.tailleBouton + largeurLibelle; height: aube.tailleBouton
        padding: 0
        background: Rectangle {
            radius: height / 2
            color: bouton.contientPointeur ? PetalePanneaux.rose : bouton.actif ? PetalePanneaux.fondDoux : "transparent"
        }
        contentItem: Item {
            Ico {
                x: (aube.tailleBouton - width) / 2
                anchors.verticalCenter: parent.verticalCenter
                nom: bouton.symbole; taille: 15; plein: false; color: bouton.couleur
            }
            Texte {
                id: legende
                visible: bouton.largeurLibelle > 0
                x: aube.tailleBouton; width: Math.max(0, bouton.largeurLibelle - 4)
                anchors.verticalCenter: parent.verticalCenter
                text: bouton.libelle; color: PetalePanneaux.encre
                font.family: PetalePanneaux.corps; font.capitalization: Font.MixedCase; font.pixelSize: 11
                Accessible.ignored: true
            }
            Rectangle {
                visible: bouton.point
                x: aube.tailleBouton - 7; y: 2; width: 5; height: width; radius: width / 2
                color: aube.accent; border.color: aube.papier
            }
        }
    }
}
