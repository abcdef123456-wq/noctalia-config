pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes

CapsuleIle {
    id: ile
    readonly property string edition: variante === "sonar" || variante === "archipel" ? variante : "maree"
    readonly property bool maree: edition === "maree"
    readonly property bool sonar: edition === "sonar"
    readonly property bool archipel: edition === "archipel"
    objectName: "nc-ocean-" + edition

    readonly property bool deployee: page === "notifications" || page === "musique"
    readonly property bool montreMusique: page === "musique" || (Etat.aMusique && Etat.vues.includes("musique"))
    readonly property bool montreNotifs: !Partage.silence && (page === "notifications"
        || (Notifs.liste.length > 0 && Etat.vues.includes("notifications")))
    readonly property bool montreAgents: ile.montreAgentsIntegre && page === ""
    readonly property bool montreAppel: ile.montreAppelIntegre && page === ""
    readonly property bool aContexte: montreMusique || montreNotifs || montreAppel || montreAgents
    badgeAgentsIntegre: pastilleAgents.visible
    ancreAgents: pastilleAgents
    readonly property int nonLues: montreNotifs ? Notifs.nonLues : 0
    readonly property string compte: nonLues > 99 ? "99+" : nonLues > 0 ? String(nonLues) : ""
    readonly property color papier: PetalePanneaux.papier
    readonly property color accent: PetalePanneaux.accent

    readonly property bool etroite: largeurMax < 226
    readonly property int hauteurRepos: 32
    readonly property int touche: largeurMax < 136 ? 19 : etroite ? 20 : 24
    readonly property int marge: largeurMax < 136 ? 5 : etroite ? 7 : 12
    readonly property int margeSatellite: etroite ? 5 : 7
    readonly property int ecartIlots: etroite ? 4 : 7
    readonly property int ecartActivite: etroite ? 4 : 10
    readonly property int nombreActions: Number(VpnEtat.indicateur) + Number(montreMusique) + Number(montreNotifs)
    readonly property int totalActions: nombreActions + Number(montreAppel) + Number(montreAgents)
    readonly property int actionsSatellite: Number(montreMusique) + Number(montreNotifs)
    readonly property int totalSatellite: actionsSatellite + Number(montreAppel) + Number(montreAgents)
    readonly property real largeurAgents: (montreAppel ? pastilleAppel.implicitWidth : 0) + (montreAgents ? pastilleAgents.implicitWidth : 0)
    readonly property real largeurCompte: montreNotifs && compte !== "" && largeurMax >= 150 ? mesureCompte.advanceWidth + 3 : 0

    readonly property real largeurReperes: reperes.implicitWidth + (archipel && VpnEtat.indicateur ? 4 + touche : 0)
    readonly property real largeurNoyau: Math.min(largeurMax, largeurReperes + 2 * marge)
    readonly property real gaucheSatelliteBase: largeurNoyau / 2 + ecartIlots
    readonly property real largeurSatelliteBase: totalSatellite > 0
        ? 2 * margeSatellite + actionsSatellite * touche + largeurAgents + Math.max(0, totalSatellite - 1) * 2 + largeurCompte
        : 0

    readonly property real largeurFixe: archipel
        ? (aContexte ? largeurNoyau + ecartIlots + largeurSatelliteBase : largeurNoyau)
        : 2 * marge + reperes.implicitWidth + largeurCompte
          + (totalActions > 0 ? ecartActivite + nombreActions * touche + largeurAgents + Math.max(0, totalActions - 1) * 2 : 0)
    readonly property real espaceTitre: archipel
        ? Math.min(112, Math.max(0, largeurMax / 2 - gaucheSatelliteBase - largeurSatelliteBase))
        : Math.min(112, Math.max(0, largeurMax - largeurFixe))
    readonly property real largeurTitre: {
        const disponible = Math.min(espaceTitre, mesureTitre.advanceWidth + 4)
        return montreMusique && Etat.titre !== "" && disponible >= 24 ? disponible : 0
    }
    readonly property real largeurSatellite: aContexte ? largeurSatelliteBase + largeurTitre : 0
    readonly property real droiteSatellite: gaucheSatelliteBase + largeurSatellite
    readonly property bool paireEtroite: archipel && aContexte && droiteSatellite > largeurMax / 2

    readonly property real largeurNaturelle: archipel
        ? (aContexte ? (paireEtroite ? largeurNoyau + ecartIlots + largeurSatelliteBase : 2 * droiteSatellite) : largeurNoyau)
        : largeurFixe + largeurTitre
    readonly property real largeurRepos: Math.min(largeurMax, largeurNaturelle)
    readonly property real largeurCarte: Math.min(largeurMax, sonar ? 364 : 356)
    readonly property int margeCarte: etroite ? 9 : 18
    readonly property int hauteurEntete: etroite ? 33 : 38
    readonly property int dessusCarte: archipel ? hauteurRepos + 8 : hauteurRepos
    readonly property int margeBas: 10
    readonly property real gaucheCarte: aContexte && !paireEtroite
        ? Math.max(-largeurMax / 2, droiteSatellite - largeurCarte)
        : -largeurCarte / 2

    implicitWidth: !deployee ? largeurRepos : archipel
        ? Math.max(largeurRepos, -2 * gaucheCarte, 2 * (gaucheCarte + largeurCarte))
        : Math.max(largeurRepos, largeurCarte)
    implicitHeight: deployee ? dessusCarte + hauteurEntete + (contenu.item?.implicitHeight ?? 0) + margeBas : hauteurRepos
    clip: !archipel

    TextMetrics { id: mesureCompte; text: ile.compte; font: chiffre.font }
    TextMetrics { id: mesureTitre; text: Etat.titre; font: titreCompact.font }

    readonly property Item zonePrincipale: archipel ? noyau : ile
    readonly property Item zoneContexte: archipel && aContexte ? satellite : null
    readonly property Item zoneCarte: archipel && deployee && carte.visible ? carte : null

    // Le contenu garde sa dernière page pendant le repli, mais n'intercepte plus les entrées.
    property string dernierePage: ""
    Binding on dernierePage { when: ile.deployee; value: ile.page; restoreMode: Binding.RestoreNone }
    readonly property string pageCarte: deployee ? page : dernierePage
    readonly property bool dessineCarte: deployee || (dernierePage !== "" && height > dessusCarte + .5)

    // ── Coque unique pour Marée (silhouette fluide à crête d'écume) et Sonar (boîtier biseauté) ──
    Shape {
        id: coque
        anchors.fill: parent
        visible: !ile.archipel
        preferredRendererType: Shape.CurveRenderer
        Accessible.ignored: true
        readonly property real droite: Math.max(1, width - .5)
        readonly property real bas: Math.max(1, height - .5)
        readonly property real r: Math.min(16, (droite - .5) / 4, (bas - .5) / 2)
        readonly property real b: Math.min(7, (droite - .5) / 6, (bas - .5) / 3)
        ShapePath {
            fillColor: PetalePanneaux.papier
            strokeColor: PetalePanneaux.filet
            strokeWidth: 1
            PathSvg {
                path: {
                    const w = coque.droite, h = coque.bas, r = coque.r, b = coque.b
                    if (ile.sonar) return `M${b},.5 H${w-b} L${w},${b} V${h-b} L${w-b},${h} H${b} L.5,${h-b} V${b} Z`
                    return `M${r},.5 H${w-r} Q${w},.5 ${w},${r} V${h-r} Q${w},${h} ${w-r},${h} H${r} Q.5,${h} .5,${h-r} V${r} Q.5,.5 ${r},.5 Z`
                }
            }
        }
        // Crête de marée lumineuse sur la bordure haute de Marée
        ShapePath {
            fillColor: "transparent"
            strokeColor: PetalePanneaux.sarcelle
            strokeWidth: 1.5
            capStyle: ShapePath.RoundCap
            PathSvg {
                path: {
                    if (!ile.maree || coque.droite < 80) return ""
                    const deb = Math.min(20, coque.droite * .15)
                    const fin = Math.min(coque.droite - deb, deb + 76)
                    const mid = (deb + fin) / 2
                    return `M${deb},2.5 Q${(deb + mid) / 2},0.8 ${mid},2.5 T${fin},2.5`
                }
            }
        }
        // Repères d'angle bathymétriques sur Sonar
        ShapePath {
            fillColor: "transparent"
            strokeColor: PetalePanneaux.sarcelle
            strokeWidth: 1.3
            capStyle: ShapePath.FlatCap
            PathSvg {
                path: {
                    if (!ile.sonar || coque.droite < 36) return ""
                    const w = coque.droite - 3, h = coque.bas - 3, s = 5
                    return `M3.5,${3.5+s} V3.5 H${3.5+s} M${w-s},3.5 H${w} V${3.5+s} M3.5,${h-s} V${h} H${3.5+s} M${w-s},${h} H${w} V${h-s}`
                }
            }
        }
    }

    // ── Bande supérieure : noyau + actions (ou Archipel scindé) ──
    Item {
        id: bande
        objectName: "nc-ocean-bande"
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: ile.archipel ? parent.width : Math.min(parent.width, ile.largeurRepos)
        height: ile.hauteurRepos
        readonly property real echelle: ile.archipel
            ? (ile.paireEtroite ? Math.max(0, Math.min(1, ile.largeurMax / Math.max(1, ile.largeurNoyau + ile.ecartIlots + ile.largeurSatelliteBase))) : 1)
            : Math.max(0, Math.min(1, width / Math.max(1, ile.largeurNaturelle)))
        readonly property real largeurPaire: (ile.largeurNoyau + ile.ecartIlots + ile.largeurSatelliteBase) * echelle
        readonly property real xPaire: (width - largeurPaire) / 2

        // Noyau Archipel (heure + météo + VPN)
        Rectangle {
            id: noyau
            objectName: "nc-ocean-noyau"
            visible: ile.archipel
            x: ile.paireEtroite ? bande.xPaire : (parent.width - width) / 2
            width: Math.min(ile.largeurMax, ile.largeurNoyau) * (ile.paireEtroite ? bande.echelle : 1)
            height: ile.hauteurRepos
            radius: height / 2
            color: PetalePanneaux.papier
            border.color: PetalePanneaux.filet; border.width: 1
        }

        // Satellite Archipel (musique + notifications)
        Rectangle {
            id: satellite
            objectName: "nc-ocean-satellite"
            visible: ile.archipel && ile.aContexte && width > 0
            x: ile.paireEtroite
                ? bande.xPaire + (ile.largeurNoyau + ile.ecartIlots) * bande.echelle
                : parent.width / 2 + ile.gaucheSatelliteBase
            width: ile.paireEtroite
                ? ile.largeurSatelliteBase * bande.echelle
                : Math.max(0, Math.min(ile.largeurSatellite, ile.largeurMax / 2 - ile.gaucheSatelliteBase))
            height: ile.hauteurRepos
            radius: height / 2
            color: PetalePanneaux.fondDoux
            border.color: PetalePanneaux.filet; border.width: 1
        }

        // Repères d'horloge (communs à toutes les variantes, placés dans le noyau en Archipel)
        Item {
            id: zoneReperes
            x: ile.archipel ? noyau.x : 0
            width: ile.archipel ? noyau.width : parent.width
            height: parent.height
            Row {
                anchors.verticalCenter: parent.verticalCenter
                x: ile.archipel
                    ? Math.max(4, (parent.width - implicitWidth * bande.echelle) / 2)
                    : ile.marge * bande.echelle
                spacing: 4 * bande.echelle
                scale: bande.echelle; transformOrigin: Item.Left

                ControleAction {
                    width: reperes.implicitWidth; height: ile.touche
                    anchors.verticalCenter: parent.verticalCenter
                    padding: 0
                    text: ile.libelleHorloge
                    Accessible.description: Etat.heure + (meteo.visible ? " · " + temperature.text : "")
                    onClicked: ile.activerHorloge()
                    background: Rectangle {
                        radius: ile.sonar ? 3 : height / 2
                        color: parent.contientPointeur ? PetalePanneaux.rose : "transparent"
                    }
                    contentItem: Row {
                        id: reperes
                        spacing: ile.etroite ? 4 : 7
                        // Emblème océanique : cadran sonar ou icône marée / archipel
                        Item {
                            objectName: ile.sonar ? "nc-ocean-sonar-cadran" : "nc-ocean-embleme"
                            anchors.verticalCenter: parent.verticalCenter
                            visible: ile.largeurMax >= 150 && !(ile.archipel && ile.etroite)
                            width: 16; height: 16
                            Accessible.ignored: true
                            Rectangle {
                                anchors.centerIn: parent; width: 14; height: 14; radius: 7
                                visible: ile.sonar
                                color: "transparent"; border.width: 1; border.color: PetalePanneaux.sarcelle
                                Rectangle {
                                    anchors.centerIn: parent; width: 6; height: 6; radius: 3
                                    color: PetalePanneaux.accent
                                }
                            }
                            Ico {
                                anchors.centerIn: parent
                                visible: !ile.sonar
                                nom: ile.archipel ? "bubble_chart" : "waves"
                                taille: 15; width: taille
                                color: PetalePanneaux.sarcelle
                            }
                        }
                        Libelle {
                            anchors.verticalCenter: parent.verticalCenter
                            objectName: "nc-ocean-heure"
                            text: Etat.heure
                            font.family: ile.sonar && Qt.fontFamilies().includes("JetBrains Mono") ? "JetBrains Mono" : PetalePanneaux.titre
                            font.pixelSize: ile.etroite ? 15 : (ile.sonar ? 16 : 17)
                            font.weight: Font.DemiBold
                            font.features: ({ "tnum": 1 })
                        }
                        Row {
                            id: meteo
                            anchors.verticalCenter: parent.verticalCenter
                            visible: Etat.meteoPilule && ile.largeurMax >= 140
                            spacing: 3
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
                                objectName: "nc-ocean-meteo"
                                text: Etat.meteo.temp + "°"
                                color: PetalePanneaux.secondaire
                                font.pixelSize: 11
                                font.features: ({ "tnum": 1 })
                            }
                        }
                        TemoinsIle { anchors.verticalCenter: parent.verticalCenter; visible: presents && !ile.etroite }
                    }
                }
                Bouton {
                    objectName: ile.archipel ? "nc-ocean-vpn" : ""
                    visible: ile.archipel && VpnEtat.indicateur
                    anchors.verticalCenter: parent.verticalCenter
                    symbole: "shield_lock"; teinte: PetalePanneaux.boisRose
                    text: Reglages.t("VPN connecté · Ouvrir les tunnels", "VPN connected · Manage tunnels")
                    onClicked: VpnEtat.demanderPanneau()
                }
            }
        }

        // Séparateur vertical discret pour Marée et Sonar
        Rectangle {
            x: (ile.marge + reperes.implicitWidth + (ile.ecartActivite - 1) / 2) * bande.echelle
            y: 8; width: 1; height: 16
            visible: !ile.archipel && ile.nombreActions > 0 && !ile.etroite && bande.echelle >= .8
            color: PetalePanneaux.filet
            Accessible.ignored: true
        }

        // Actions contextuelles (dans le satellite pour Archipel, à droite pour Marée / Sonar)
        Row {
            id: actions
            x: ile.archipel
                ? satellite.x + Math.max(2, (satellite.width - implicitWidth * bande.echelle) / 2)
                : parent.width - (implicitWidth + ile.marge) * bande.echelle
            y: (parent.height - height) / 2
            height: ile.touche; spacing: 2
            scale: bande.echelle; transformOrigin: Item.Left
            visible: !ile.archipel || ile.aContexte
            Bouton {
                objectName: "nc-ocean-ouvrir-musique"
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
                objectName: "nc-ocean-ouvrir-notifications"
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
                    text: ile.compte; color: PetalePanneaux.sarcelle; font.pixelSize: 10; font.weight: Font.DemiBold
                    font.features: ({ "tnum": 1 })
                }
                Rectangle {
                    x: ile.touche - 6; y: 3; width: 4; height: 4; radius: 2
                    visible: ile.nonLues > 0 && ile.largeurCompte === 0
                    color: PetalePanneaux.sarcelle
                }
            }
            Bouton {
                objectName: !ile.archipel ? "nc-ocean-vpn" : ""
                visible: !ile.archipel && VpnEtat.indicateur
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

    // ── Carte déployée (notifications / musique) ──
    Item {
        id: carte
        objectName: "nc-ocean-carte"
        property real decalage: 0
        Binding on decalage { value: ile.gaucheCarte; when: ile.deployee; restoreMode: Binding.RestoreNone }
        x: ile.archipel ? ile.width / 2 + decalage : (parent.width - width) / 2
        y: ile.dessusCarte
        width: ile.archipel ? ile.largeurCarte : Math.min(parent.width, ile.largeurCarte)
        height: Math.max(0, parent.height - y)
        visible: ile.dessineCarte && height > 0
        opacity: ile.archipel ? Math.max(0, Math.min(1, height / Math.max(1, ile.hauteurEntete + (contenu.item?.implicitHeight ?? 0) + ile.margeBas))) : 1
        enabled: ile.deployee && ile.width >= ile.largeurCarte - 1 && height >= ile.hauteurEntete
        clip: true

        Rectangle {
            anchors.fill: parent
            visible: ile.archipel
            radius: 14
            color: PetalePanneaux.papier
            border.color: PetalePanneaux.filet; border.width: 1
            Rectangle {
                x: ile.margeCarte; y: 1
                width: Math.max(0, parent.width - 2 * x); height: 2; radius: 1
                color: PetalePanneaux.sarcelle
            }
        }

        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: ile.largeurCarte; height: parent.height
            readonly property bool iconeEntete: !ile.sonar && width >= 160
            readonly property bool pleineLargeur: width >= 110
            Rectangle {
                x: ile.margeCarte; y: 0
                visible: !ile.archipel
                width: Math.max(0, parent.width - 2 * x); height: 1
                color: PetalePanneaux.filet
            }
            Ico {
                x: ile.margeCarte; y: (ile.hauteurEntete - height) / 2
                visible: parent.iconeEntete
                nom: ile.pageCarte === "musique" ? "music_note" : "notifications"
                taille: 16; width: taille
                color: PetalePanneaux.sarcelle
                Accessible.ignored: true
            }
            Libelle {
                x: ile.margeCarte + (ile.sonar && parent.pleineLargeur ? fermer.width + 3 : parent.iconeEntete ? 22 : 0)
                width: Math.max(0, fermer.x - x - 3); height: ile.hauteurEntete
                horizontalAlignment: ile.sonar ? Text.AlignHCenter : Text.AlignLeft
                text: ile.pageCarte === "musique" ? Reglages.t("À l’écoute", "Now playing") : Reglages.t("Notifications", "Notifications")
                font.family: PetalePanneaux.titre; font.pixelSize: ile.etroite ? 15 : 19; font.weight: Font.DemiBold
                Accessible.role: Accessible.Heading
            }
            Bouton {
                id: fermer
                objectName: "nc-ocean-replier"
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
                    ocean: true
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
            radius: ile.sonar ? 4 : height / 2
            color: bouton.enCours || bouton.contientPointeur ? PetalePanneaux.rose : "transparent"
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
