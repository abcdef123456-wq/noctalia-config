pragma ComponentBehavior: Bound
import QtQuick

CapsuleIle {
    id: pluie
    objectName: "nc-pluie-verte-" + variante

    readonly property bool averse: variante === "averse"
    readonly property bool journal: variante === "journal"
    readonly property bool colonnes: variante === "colonnes"
    readonly property bool deployee: page === "notifications" || page === "musique"
    readonly property bool montreMusique: page === "musique" || (Etat.aMusique && Etat.vues.includes("musique"))
    readonly property bool montreNotifs: !Partage.silence && (page === "notifications"
        || (Notifs.liste.length > 0 && Etat.vues.includes("notifications")))
    readonly property bool montreAgents: pluie.montreAgentsIntegre
    readonly property bool montreAppel: pluie.montreAppelIntegre
    readonly property bool aContexte: montreMusique || montreNotifs || montreAppel || montreAgents
    badgeAgentsIntegre: pastilleAgents.visible
    ancreAgents: pastilleAgents
    readonly property int nonLues: montreNotifs ? Notifs.nonLues : 0
    readonly property color papier: PetalePanneaux.papier
    readonly property color accent: PetalePanneaux.accent

    readonly property bool etroite: largeurMax < 220
    readonly property int hauteurRepos: 30
    readonly property int margeRepos: largeurMax < 120 ? 3 : etroite ? 5 : 10
    readonly property int ecart: etroite ? 3 : 6
    readonly property int tailleBouton: largeurMax < 120 ? 16 : etroite ? 20 : 24
    readonly property int intervalle: colonnes ? (etroite ? 4 : 7) : 1 + 2 * ecart
    readonly property int bordPluie: averse ? 5 : 0
    readonly property real largeurHorloge: reperes.implicitWidth + margeRepos * (colonnes || !aContexte ? 2 : 1)
    readonly property real largeurActivites: (montreMusique ? tailleBouton : 0) + (montreNotifs ? tailleBouton : 0)
        + (montreMusique && montreNotifs ? 2 : 0)
        + (montreAppel ? pastilleAppel.implicitWidth + ((montreMusique || montreNotifs) ? 2 : 0) : 0)
        + (montreAgents ? pastilleAgents.implicitWidth + ((montreMusique || montreNotifs || montreAppel) ? 2 : 0) : 0)
        + margeRepos * (colonnes ? 2 : 1)
    readonly property real largeurFixe: largeurHorloge + (aContexte ? intervalle + largeurActivites : 0)
    readonly property real largeurTitre: {
        if (!montreMusique) return 0
        const disponible = Math.min(120, largeurMax - largeurFixe, titreCompact.implicitWidth + 4)
        return disponible >= 18 ? disponible : 0
    }
    readonly property real largeurRepos: Math.min(largeurMax, largeurFixe + largeurTitre)
    readonly property real largeurCarte: Math.min(largeurMax, colonnes ? 336 : 352)
    readonly property int margeCarte: Math.floor(Math.min(largeurCarte / 10, etroite ? 8 : 16))
    readonly property int hauteurEntete: 35
    readonly property int dessusCarte: colonnes ? hauteurRepos + 8 : 0
    readonly property real hauteurCarte: hauteurEntete + 7 + (contenu.item?.implicitHeight ?? 0) + 9 + bordPluie
    implicitWidth: deployee ? Math.max(largeurRepos, largeurCarte) : largeurRepos
    implicitHeight: deployee ? dessusCarte + hauteurCarte : hauteurRepos
    clip: true

    readonly property Item zonePrincipale: colonnes ? moduleHorloge : pluie
    readonly property Item zoneContexte: colonnes && aContexte ? moduleActivites : null
    readonly property Item zoneCarte: colonnes && deployee && carte.height > 0 ? carte : null

    // Le repli conserve son dessin, mais ni son contenu ni sa zone ne captent encore de clics.
    property string dernierePage: ""
    Binding on dernierePage { when: pluie.deployee; value: pluie.page; restoreMode: Binding.RestoreNone }
    readonly property bool afficheCarte: deployee || (dernierePage !== "" && height > Math.max(hauteurRepos, dessusCarte) + .5)
    readonly property real ouverture: Math.max(0, Math.min(1,
        (height - Math.max(hauteurRepos, dessusCarte)) / Math.max(1, dessusCarte + hauteurCarte - Math.max(hauteurRepos, dessusCarte))))

    Rectangle {
        anchors.fill: parent
        anchors.bottomMargin: pluie.bordPluie
        visible: !pluie.colonnes
        radius: pluie.journal ? 3 : 0
        color: pluie.papier
        border.color: PetalePanneaux.filet
    }
    Loader {
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        height: 5
        active: pluie.averse
        sourceComponent: Item {
            objectName: "nc-pluie-verte-lisiere"
            Repeater {
                model: [3, 5, 2, 4, 2, 5, 3, 4, 2, 5, 3]
                Rectangle {
                    required property int index
                    required property int modelData
                    // Seule la lisière se prolonge sous le fond opaque, jamais dans la zone de lecture.
                    x: Math.round(1 + (parent.width - 3) * (index + 1) / 12)
                    width: 1; height: modelData
                    color: index % 3 === 1 ? PetalePanneaux.sarcelle : PetalePanneaux.filet
                }
            }
        }
    }
    Loader {
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        anchors.margins: 1
        height: 5
        active: pluie.journal
        sourceComponent: Item {
            objectName: "nc-pluie-verte-soulignement"
            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 2; color: pluie.accent }
            Rectangle { anchors.left: parent.left; height: parent.height; width: 2; color: pluie.accent }
            Rectangle { anchors.right: parent.right; height: parent.height; width: 2; color: pluie.accent }
        }
    }

    Item {
        id: compact
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width, pluie.largeurRepos)
        height: pluie.hauteurRepos
        readonly property real echelle: Math.min(1, width / Math.max(1, pluie.largeurFixe + pluie.largeurTitre))
        opacity: pluie.colonnes ? 1 : Math.max(0, 1 - 2 * pluie.ouverture)
        visible: opacity > 0
        enabled: pluie.colonnes || (!pluie.deployee && opacity >= .95)

        Rectangle {
            id: moduleHorloge
            objectName: "nc-pluie-verte-module-horloge"
            width: pluie.largeurHorloge * compact.echelle
            height: compact.height - pluie.bordPluie
            color: pluie.colonnes ? pluie.papier : "transparent"
            radius: 5
            border.width: pluie.colonnes ? 1 : 0
            border.color: PetalePanneaux.filet

            Row {
                id: reperes
                x: pluie.margeRepos * compact.echelle
                anchors.verticalCenter: parent.verticalCenter
                spacing: pluie.ecart
                scale: compact.echelle; transformOrigin: Item.Left
                Libelle {
                    visible: pluie.journal && !pluie.etroite
                    anchors.verticalCenter: parent.verticalCenter
                    text: ">_"; color: pluie.accent; font.pixelSize: 12
                    Accessible.ignored: true
                }
                Ico {
                    visible: !pluie.journal && !pluie.etroite
                    anchors.verticalCenter: parent.verticalCenter
                    nom: pluie.colonnes ? "view_column" : "graphic_eq"
                    taille: 15; width: taille; plein: false; color: pluie.accent
                    Accessible.ignored: true
                }
                Libelle {
                    objectName: "nc-pluie-verte-heure"
                    anchors.verticalCenter: parent.verticalCenter
                    text: Etat.heure
                    font.pixelSize: pluie.etroite ? 14 : 17; font.weight: Font.DemiBold
                    font.features: ({ "tnum": 1 })
                }
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Etat.meteoPilule && pluie.largeurMax >= (pluie.aContexte && VpnEtat.indicateur ? 155 : 110)
                    spacing: 3
                    Ico {
                        visible: !pluie.etroite
                        anchors.verticalCenter: parent.verticalCenter
                        nom: Etat.meteo.icone || "cloud"
                        taille: 13; width: taille; plein: false; color: PetalePanneaux.secondaire
                        Accessible.ignored: true
                    }
                    Libelle {
                        objectName: "nc-pluie-verte-meteo"
                        anchors.verticalCenter: parent.verticalCenter
                        text: Etat.meteo.temp + "°"
                        color: PetalePanneaux.secondaire; font.pixelSize: 11
                    }
                }
                TemoinsIle { anchors.verticalCenter: parent.verticalCenter; visible: presents && !pluie.etroite }
                Bouton {
                    id: vpn
                    objectName: "nc-pluie-verte-vpn"
                    anchors.verticalCenter: parent.verticalCenter
                    visible: VpnEtat.indicateur
                    symbole: "shield_lock"
                    text: Reglages.t("VPN connecté · Ouvrir les tunnels", "VPN connected · Manage tunnels")
                    onClicked: VpnEtat.demanderPanneau()
                }
            }
            ControleAction {
                height: parent.height
                width: vpn.visible ? reperes.x + vpn.x * compact.echelle : parent.width
                text: pluie.libelleHorloge
                onClicked: pluie.activerHorloge()
            }
        }
        Rectangle {
            visible: !pluie.colonnes && pluie.aContexte
            x: moduleHorloge.width + pluie.ecart * compact.echelle
            y: (moduleHorloge.height - height) / 2
            width: 1; height: 13; color: PetalePanneaux.filet
        }
        Rectangle {
            id: moduleActivites
            objectName: "nc-pluie-verte-module-activites"
            visible: pluie.aContexte
            x: moduleHorloge.width + pluie.intervalle * compact.echelle
            width: (pluie.largeurActivites + pluie.largeurTitre) * compact.echelle
            height: moduleHorloge.height
            color: pluie.colonnes ? PetalePanneaux.fondDoux : "transparent"
            radius: 5
            border.width: pluie.colonnes ? 1 : 0
            border.color: PetalePanneaux.filet

            Row {
                x: pluie.colonnes ? pluie.margeRepos * compact.echelle : 0
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                scale: compact.echelle; transformOrigin: Item.Left
                Bouton {
                    objectName: "nc-pluie-verte-ouvrir-musique"
                    visible: pluie.montreMusique
                    enCours: pluie.page === "musique"
                    width: pluie.tailleBouton + pluie.largeurTitre
                    symbole: "music_note"
                    text: Reglages.t("Ouvrir le lecteur musical", "Open music player")
                    Accessible.description: Etat.titre
                    onClicked: pluie.basculerPage("musique")
                    Libelle {
                        id: titreCompact
                        x: pluie.tailleBouton
                        width: Math.max(0, pluie.largeurTitre - 4)
                        anchors.verticalCenter: parent.verticalCenter
                        visible: width > 0
                        text: Etat.titre; font.pixelSize: 11
                    }
                }
                Bouton {
                    objectName: "nc-pluie-verte-ouvrir-notifications"
                    visible: pluie.montreNotifs
                    enCours: pluie.page === "notifications"
                    symbole: "notifications"
                    text: Reglages.t("Ouvrir les notifications", "Open notifications")
                    Accessible.description: pluie.nonLues > 0 ? pluie.nonLues + Reglages.t(" non lues", " unread") : ""
                    onClicked: pluie.basculerPage("notifications")
                    Rectangle {
                        x: parent.width - 7; y: 3; width: 4; height: 4
                        radius: pluie.colonnes ? 0 : 2
                        color: pluie.accent; visible: pluie.nonLues > 0
                    }
                }
                PastilleAppel {
                    id: pastilleAppel
                    anchors.verticalCenter: parent.verticalCenter
                    visible: pluie.montreAppel
                    variante: pluie.variante
                    compacte: pluie.largeurMax < 300 || pluie.montreAgents
                    hauteur: Math.min(22, pluie.tailleBouton)
                    onActiver: pluie.ouvrirAppel()
                }
                PastilleAgents {
                    id: pastilleAgents
                    anchors.verticalCenter: parent.verticalCenter
                    visible: pluie.montreAgents
                    variante: pluie.variante
                    compacte: pluie.largeurMax < 260 || (pluie.colonnes && pluie.montreAppel)
                    hauteur: Math.min(22, pluie.tailleBouton)
                    actif: !!(Agents.panneauOuvert ?? false)
                    onActiver: source => pluie.basculerAgents(source)
                }
            }
        }
    }

    Item {
        id: carte
        objectName: "nc-pluie-verte-carte"
        anchors.horizontalCenter: parent.horizontalCenter
        y: pluie.dessusCarte
        width: Math.min(parent.width, pluie.largeurCarte)
        height: Math.max(0, parent.height - y - pluie.bordPluie)
        visible: pluie.afficheCarte && opacity > 0
        opacity: Math.min(1, pluie.ouverture * 1.6)
        enabled: pluie.deployee && width >= pluie.largeurCarte - 1 && height >= pluie.hauteurEntete
        clip: true
        readonly property bool musique: (pluie.deployee ? pluie.page : pluie.dernierePage) === "musique"

        Rectangle {
            anchors.fill: parent
            visible: pluie.colonnes
            radius: 6; color: pluie.papier; border.color: PetalePanneaux.filet
        }
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: pluie.largeurCarte; height: parent.height
            readonly property real finTexte: (vpnCarte.visible ? vpnCarte.x : fermer.x) - 3
            Ico {
                id: signe
                x: pluie.margeCarte; y: (pluie.hauteurEntete - height) / 2
                visible: !pluie.colonnes && pluie.largeurCarte >= 160
                nom: carte.musique ? "music_note" : "notifications"
                taille: 16; width: taille; plein: false; color: pluie.accent
                Accessible.ignored: true
            }
            Libelle {
                x: pluie.colonnes ? parent.width - parent.finTexte : signe.visible ? signe.x + signe.width + 6 : pluie.margeCarte
                width: Math.max(0, parent.finTexte - x)
                height: pluie.hauteurEntete
                horizontalAlignment: pluie.colonnes ? Text.AlignHCenter : Text.AlignLeft
                text: carte.musique ? Reglages.t("À l’écoute", "Now playing") : Reglages.t("Notifications", "Notifications")
                font.family: PetalePanneaux.titre; font.pixelSize: pluie.etroite ? 14 : 18; font.weight: Font.DemiBold
                Accessible.role: Accessible.Heading
            }
            Bouton {
                id: fermer
                objectName: "nc-pluie-verte-replier"
                x: Math.max(0, parent.width - width - pluie.margeCarte)
                y: (pluie.hauteurEntete - height) / 2
                symbole: "expand_less"
                text: Reglages.t("Replier l’île", "Collapse island")
                onClicked: pluie.replier()
            }
            Bouton {
                id: vpnCarte
                objectName: "nc-pluie-verte-vpn-carte"
                x: fermer.x - width - 2; y: fermer.y
                visible: !pluie.colonnes && VpnEtat.indicateur
                symbole: "shield_lock"
                text: Reglages.t("VPN connecté · Ouvrir les tunnels", "VPN connected · Manage tunnels")
                onClicked: VpnEtat.demanderPanneau()
            }
            Rectangle {
                x: pluie.margeCarte; y: pluie.hauteurEntete
                width: Math.max(0, parent.width - 2 * x); height: 1
                color: PetalePanneaux.filet
            }
            Loader {
                id: contenu
                x: pluie.margeCarte; y: pluie.hauteurEntete + 7
                width: Math.max(0, parent.width - 2 * x)
                active: pluie.afficheCarte
                enabled: carte.height >= y + height - 1
                sourceComponent: ContenuIleContextuel {
                    pluieVerte: true
                    variante: pluie.variante
                    page: pluie.deployee ? pluie.page : pluie.dernierePage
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
        width: pluie.tailleBouton; height: pluie.tailleBouton
        padding: 0
        Accessible.name: text
        background: Rectangle {
            radius: pluie.colonnes ? 4 : 2
            color: bouton.enCours || bouton.contientPointeur ? PetalePanneaux.rose : "transparent"
        }
        contentItem: Item {
            Ico {
                x: (pluie.tailleBouton - width) / 2
                anchors.verticalCenter: parent.verticalCenter
                nom: bouton.symbole; taille: Math.min(16, pluie.tailleBouton - 2); width: taille; plein: false
                color: pluie.accent
                Accessible.ignored: true
            }
        }
    }
}
