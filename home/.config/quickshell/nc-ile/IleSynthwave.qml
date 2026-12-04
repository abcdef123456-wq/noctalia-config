pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes

CapsuleIle {
    id: ile
    required property int hauteurRepos
    required property bool enBas
    required property bool agrandie
    required property bool terminal
    readonly property bool repliee: page === ""
    readonly property bool horizon: variante === "horizon-84"
    readonly property bool grille: variante === "grille-magnetique"
    readonly property bool echo: variante === "echo-rose"
    readonly property bool musique: Etat.aMusique && Etat.vues.includes("musique")
    readonly property bool notifications: !Partage.silence && Notifs.liste.length > 0 && Etat.vues.includes("notifications")
    readonly property bool cloud: CloudEtat.actif && CloudEtat.associe
    readonly property bool contexte: terminal || musique || notifications || VpnEtat.indicateur || cloud || Modes.pastille || ile.montreAppelIntegre || ile.montreAgentsIntegre
    badgeAgentsIntegre: pastilleAgents.visible
    ancreAgents: pastilleAgents
    readonly property real largeurLigne: Math.max(1, width - (agrandie ? 36 : 0))
    readonly property int ecart: echo ? 6 : 0
    readonly property int largeurOuverte: echo ? 342 : 366
    readonly property real largeurRepos: Math.min(largeurMax, ligne.width)
    readonly property Item zonePrincipale: echo && !agrandie ? horloge : null
    readonly property Item zoneContexte: echo && !agrandie && contexte ? activites : null
    readonly property Item zoneCarte: echo && carte.active && carte.height > 0 ? carte : null
    implicitWidth: repliee ? largeurRepos : Math.min(largeurMax, Math.max(largeurRepos, largeurOuverte))
    implicitHeight: repliee ? hauteurRepos : (carte.item?.implicitHeight ?? 0) + (echo ? hauteurRepos + ecart : 0)
    objectName: "nc-synthwave-" + variante

    component Libelle: Texte {
        color: PetalePanneaux.encre; font.family: PetalePanneaux.corps
        font.capitalization: Font.MixedCase; font.pixelSize: 12
    }
    component Pastille: Rectangle {
        color: PetalePanneaux.papier
        border.color: Qt.tint(PetalePanneaux.filet, Qt.alpha(PetalePanneaux.accent, .32))
        radius: Math.min(width, height) / 2
    }
    component AppuiCentre: MouseArea {
        cursorShape: Qt.PointingHandCursor
        onClicked: ile.ouvrirControle()
    }
    component Touche: ControleAction {
        id: touche
        property bool selectionnee: false
        height: Math.max(1, ile.hauteurRepos - 6); padding: 0
        anchors.verticalCenter: parent.verticalCenter
        background: Rectangle {
            radius: ile.grille ? 2 : height / 2
            color: touche.selectionnee || touche.contientPointeur ? PetalePanneaux.rose : "transparent"
        }
    }
    component ToucheIcone: Touche {
        id: touche
        required property string glyphe
        width: 23
        contentItem: Ico { nom: touche.glyphe; taille: 15; color: PetalePanneaux.accent }
    }

    Loader {
        active: !ile.echo
        width: ile.repliee ? ile.largeurLigne : ile.width; height: ile.height
        sourceComponent: Shape {
            id: cadre
            objectName: ile.horizon ? "nc-synthwave-trapeze" : "nc-synthwave-grille"
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: 1; strokeColor: PetalePanneaux.filet
                fillColor: PetalePanneaux.papier
                PathSvg {
                    path: {
                        const x = Math.max(.5, cadre.width - .5), y = Math.max(.5, cadre.height - .5)
                        const p = Math.min(20, x / 7, y * .53), b = Math.min(7, p / 2)
                        const m = ile.repliee ? Math.max(.5, y - b) : Math.min(42, y - b)
                        return ile.horizon ? `M ${p} .5 H ${x-p} L ${x} ${m} V ${y-b} L ${x-b} ${y} H ${b} L .5 ${y-b} V ${m} Z`
                                           : `M .5 .5 H ${x} V ${y} H .5 Z`
                    }
                }
            }
            Rectangle {
                visible: ile.grille; anchors.fill: parent; anchors.margins: 3
                color: "transparent"; border.color: Qt.alpha(PetalePanneaux.sarcelle, .38)
            }
            ShapePath {
                strokeWidth: 1; fillColor: "transparent"
                strokeColor: ile.grille ? PetalePanneaux.accent : "transparent"
                capStyle: ShapePath.FlatCap
                PathSvg {
                    path: {
                        if (!ile.grille) return ""
                        const x = Math.max(2, cadre.width - 1.5), y = Math.max(2, cadre.height - 1.5)
                        const p = Math.min(8, x / 4, y / 4)
                        return `M 1.5 ${1.5+p} v ${-p} h ${p} M ${x-p} 1.5 h ${p} v ${p}
                                M 1.5 ${y-p} v ${p} h ${p} M ${x-p} ${y} h ${p} v ${-p}`
                    }
                }
            }
            ShapePath {
                strokeWidth: 1; fillColor: "transparent"; strokeColor: PetalePanneaux.filet
                capStyle: ShapePath.FlatCap
                PathSvg {
                    path: {
                        if (!ile.grille || ile.repliee || cadre.height < 50) return ""
                        let d = ""
                        for (let x = 7.5; x < cadre.width - 7; x += 8) d += `M ${x} ${cadre.height-9} v 5 `
                        return d
                    }
                }
            }
        }
    }
    AppuiCentre {
        enabled: ile.repliee && !ile.echo
        y: ligne.y; width: ile.largeurLigne; height: ile.hauteurRepos
    }

    Row {
        id: ligne
        visible: ile.repliee || ile.echo
        // À largeur réduite, garder le bord peint d'Écho rose ancré et l'écart de la carte constant.
        readonly property real retrait: ile.echo ? height * (1 - scale) / 2 : 0
        y: (ile.enBas ? ile.height - height : 0) + retrait
        height: ile.hauteurRepos; spacing: ile.echo ? 6 : 0
        scale: Math.min(1, ile.largeurLigne / Math.max(1, width)); transformOrigin: Item.Left
        readonly property real largeurPeinte: width * scale
        x: (ile.largeurLigne - largeurPeinte) / (ile.echo && !ile.repliee ? 1 : 2)
        Item {
            id: horloge
            width: heure.implicitWidth + (ile.echo ? 20 : 32); height: parent.height
            Pastille { anchors.fill: parent; visible: ile.echo }
            AppuiCentre { anchors.fill: parent; enabled: ile.echo }
            Touche {
                objectName: "nc-synthwave-heure"
                anchors.horizontalCenter: parent.horizontalCenter
                width: heure.implicitWidth + 4
                text: Reglages.t("Ouvrir le Centre de contrôle", "Open Control Center")
                Accessible.description: Etat.heure
                onClicked: ile.ouvrirControle()
                contentItem: Row {
                    id: heure
                    spacing: 5
                    Ico { visible: !ile.horizon; anchors.verticalCenter: parent.verticalCenter; nom: ile.grille ? "grid_on" : "auto_awesome"; taille: 15; color: PetalePanneaux.accent }
                    Shape {
                        visible: ile.horizon
                        width: 15; height: 15; anchors.verticalCenter: parent.verticalCenter
                        ShapePath {
                            strokeWidth: 0; fillColor: PetalePanneaux.accent
                            PathSvg { path: "M 1 8 A 6.5 6.5 0 0 1 14 8 Z M 1.5 9.5 H 13.5 L 12.5 11 H 2.5 Z M 3.5 12.5 H 11.5 L 10 14 H 5 Z" }
                        }
                    }
                    Libelle {
                        anchors.verticalCenter: parent.verticalCenter; text: Etat.heure
                        font.pixelSize: 17; font.weight: Font.Bold; font.features: ({ "tnum": 1 })
                    }
                    Libelle {
                        anchors.verticalCenter: parent.verticalCenter; color: PetalePanneaux.secondaire
                        visible: ile.largeurMax >= 320 && Reglages.val("ILE_DATE", "oui") !== "non"
                        text: Etat.dateCourte
                    }
                    Ico { visible: Etat.meteoPilule; anchors.verticalCenter: parent.verticalCenter; nom: Etat.meteo.icone ?? "partly_cloudy_day"; taille: 13; color: PetalePanneaux.secondaire }
                    Libelle { visible: Etat.meteoPilule; anchors.verticalCenter: parent.verticalCenter; text: (Etat.meteo.temp ?? "") + "°"; color: PetalePanneaux.secondaire }
                }
            }
        }
        Item {
            id: activites
            visible: ile.contexte
            width: actions.implicitWidth + (ile.echo ? 14 : 16); height: parent.height
            Pastille { anchors.fill: parent; visible: ile.echo }
            AppuiCentre { anchors.fill: parent; enabled: ile.echo }
            Row {
                id: actions
                x: ile.echo ? 7 : 0; height: parent.height; spacing: 4
                Rectangle { visible: !ile.echo; width: 1; height: 13; anchors.verticalCenter: parent.verticalCenter; color: PetalePanneaux.filet }
                Row {
                    visible: ile.terminal; spacing: 4; anchors.verticalCenter: parent.verticalCenter
                    Ico { anchors.verticalCenter: parent.verticalCenter; nom: "terminal"; taille: 15; color: PetalePanneaux.accent }
                    Libelle {
                        objectName: "nc-synthwave-commande"
                        anchors.verticalCenter: parent.verticalCenter; text: Terminal.commandeAffichee
                        width: Math.min(100, implicitWidth, Math.max(0, ile.largeurMax - 186)); visible: width > 0
                    }
                    Libelle { anchors.verticalCenter: parent.verticalCenter; text: Terminal.dureeTexte; font.family: PetalePanneaux.mono; color: PetalePanneaux.accent }
                }
                Touche {
                    objectName: "nc-synthwave-ouvrir-musique"
                    visible: ile.musique; width: morceau.implicitWidth + 6; selectionnee: ile.page === "musique"
                    text: Reglages.t("Ouvrir la musique", "Open music"); Accessible.description: Etat.titre
                    onClicked: ile.basculerPage("musique")
                    contentItem: Row {
                        id: morceau
                        x: 3; spacing: 4
                        Ico { anchors.verticalCenter: parent.verticalCenter; nom: "music_note"; taille: 15; color: PetalePanneaux.accent }
                        Libelle {
                            anchors.verticalCenter: parent.verticalCenter; text: Etat.titre
                            width: Math.min(110, implicitWidth, Math.max(0, ile.largeurMax - 208)); visible: width > 0
                        }
                    }
                }
                ToucheIcone {
                    objectName: "nc-synthwave-ouvrir-notifications"
                    visible: ile.notifications; glyphe: "notifications"; text: Reglages.t("Notifications", "Notifications")
                    selectionnee: ile.page === "notifications"
                    onClicked: ile.basculerPage("notifications")
                    Rectangle { visible: Notifs.nonLues > 0; anchors.right: parent.right; anchors.rightMargin: 2; y: 3; width: 4; height: width; radius: ile.grille ? 0 : 2; color: PetalePanneaux.accent }
                }
                ToucheIcone { visible: VpnEtat.indicateur; glyphe: "shield_lock"; text: VpnEtat.libelle; onClicked: VpnEtat.demanderPanneau() }
                ToucheIcone { visible: ile.cloud; glyphe: CloudEtat.envoie ? "cloud_upload" : "cloud"; text: "Cloud JARVIS"; onClicked: CloudEtat.basculerPanneau() }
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
        width: ile.width; height: Math.max(0, ile.height - (ile.echo ? ile.hauteurRepos + ile.ecart : 0))
        y: ile.echo && !ile.enBas ? ile.hauteurRepos + ile.ecart : 0
        clip: true
        sourceComponent: Item {
            implicitHeight: contenu.y + contenu.implicitHeight + (ile.grille ? 13 : 9)
            Pastille { visible: ile.echo; anchors.fill: parent; radius: Math.min(18, width / 2, height / 2) }
            Item {
                id: entete
                x: Math.min(21, parent.width / 9); width: Math.max(0, parent.width - 2 * x)
                y: ile.horizon ? 4 : 2; height: 35
                readonly property bool icone: !ile.horizon && width >= 125
                Ico { visible: entete.icone; anchors.verticalCenter: parent.verticalCenter; nom: ile.page === "musique" ? "music_note" : "notifications"; taille: 16; color: PetalePanneaux.accent }
                Libelle {
                    x: ile.horizon ? fermer.width : entete.icone ? 21 : 0
                    width: Math.max(0, fermer.x - x)
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: ile.horizon ? Text.AlignHCenter : Text.AlignLeft
                    text: ile.page === "musique" ? Reglages.t("À l’écoute", "Now playing") : Reglages.t("Notifications", "Notifications")
                    font.pixelSize: 18; font.weight: Font.Bold
                    Accessible.role: Accessible.Heading
                }
                ToucheIcone {
                    id: fermer
                    objectName: "nc-synthwave-replier"; anchors.right: parent.right
                    glyphe: ile.enBas ? "keyboard_arrow_down" : "keyboard_arrow_up"; text: ile.libelleHorloge
                    onClicked: ile.replier()
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: PetalePanneaux.filet }
            }
            ContenuIleContextuel {
                id: contenu
                x: entete.x; y: entete.y + entete.height + 5; width: entete.width
                variante: ile.variante; page: ile.page; synthwave: true
            }
        }
    }
}
