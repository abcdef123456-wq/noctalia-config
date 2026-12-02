pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes

CapsuleIle {
    id: ile
    required property int hauteurRepos
    required property bool agrandie
    required property bool terminal
    readonly property bool repliee: page === ""
    readonly property bool millimetre: variante === "papier-millimetre"
    readonly property bool heliographe: variante === "heliographe"
    readonly property bool musique: Etat.aMusique && Etat.vues.includes("musique")
    readonly property bool notifications: !Partage.silence && Notifs.liste.length > 0 && Etat.vues.includes("notifications")
    readonly property bool cloud: CloudEtat.actif && CloudEtat.associe
    readonly property bool contexte: terminal || musique || notifications || VpnEtat.indicateur || cloud || Modes.pastille || ile.montreAppelIntegre || ile.montreAgentsIntegre
    badgeAgentsIntegre: pastilleAgents.visible
    ancreAgents: pastilleAgents
    readonly property int ecart: 6
    readonly property real largeurLigne: Math.max(1, width - (agrandie ? 36 : 0))
    readonly property real largeurRepos: Math.min(largeurMax, ligne.width)
    readonly property Item zonePrincipale: heliographe && !agrandie ? horloge : null
    readonly property Item zoneContexte: heliographe && !agrandie && contexte ? activites : null
    readonly property Item zoneCarte: heliographe && carte.active && carte.height > 0 ? carte : null
    readonly property color papier: PetalePanneaux.papier
    readonly property color accent: PetalePanneaux.bleuSoleil
    implicitWidth: repliee ? largeurRepos : Math.min(largeurMax, Math.max(largeurRepos, heliographe ? 342 : 366))
    implicitHeight: repliee ? hauteurRepos : (carte.item?.implicitHeight ?? 0) + (heliographe ? hauteurRepos + ecart : 0)
    objectName: "nc-soleil-" + variante

    component Libelle: Texte {
        color: PetalePanneaux.encre; font.family: PetalePanneaux.corps
        font.capitalization: Font.MixedCase; font.pixelSize: 12
    }
    component Fond: Item {
        id: fond
        property real arrondi: 3
        Rectangle {
            anchors.fill: parent
            radius: Math.min(fond.arrondi, width / 2, height / 2)
            color: Qt.alpha(PetalePanneaux.encre, .37)
        }
        Rectangle {
            anchors.fill: parent; anchors.bottomMargin: 2
            radius: Math.min(fond.arrondi, width / 2, height / 2)
            color: ile.papier; border.color: PetalePanneaux.filet
        }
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
            radius: ile.heliographe ? height / 2 : 2
            color: touche.selectionnee || touche.contientPointeur ? PetalePanneaux.rose : "transparent"
        }
    }
    component ToucheIcone: Touche {
        id: touche
        required property string glyphe
        width: 23
        contentItem: Ico { nom: touche.glyphe; taille: 15; color: PetalePanneaux.encre }
    }

    Loader {
        active: !ile.heliographe
        width: ile.repliee ? ile.largeurLigne : ile.width
        height: ile.repliee ? ile.hauteurRepos : ile.height
        sourceComponent: Fond {
            id: cadre
            objectName: ile.millimetre ? "nc-soleil-cadre-millimetre" : "nc-soleil-cadre-table"
            Rectangle {
                visible: ile.millimetre
                anchors.fill: parent; anchors.margins: 3; anchors.bottomMargin: 5
                radius: 2; color: "transparent"; border.color: Qt.alpha(PetalePanneaux.filet, .52)
            }
            Shape {
                anchors.fill: parent
                ShapePath {
                    strokeWidth: ile.millimetre ? 1 : 2
                    strokeColor: ile.accent; fillColor: "transparent"; capStyle: ShapePath.FlatCap
                    PathSvg {
                        path: {
                            const b = 2.5, x = cadre.width - b, y = cadre.height - 2 - b
                            if (x <= b || y <= b) return ""
                            const d = Math.min(7, (x-b)/3, (y-b)/3)
                            const bas = ile.millimetre ? `M ${b} ${y-d} V ${y} h ${d} M ${x-d} ${y} H ${x} v ${-d}`
                                                      : `M ${b} ${y-d} V ${y} H ${x} v ${-d}`
                            return ile.millimetre ? `${bas} M ${b} ${b+d} V ${b} h ${d} M ${x-d} ${b} H ${x} v ${d}` : bas
                        }
                    }
                }
                ShapePath {
                    strokeWidth: 1; strokeColor: PetalePanneaux.filet; fillColor: "transparent"; capStyle: ShapePath.FlatCap
                    PathSvg {
                        path: {
                            if (!ile.millimetre || ile.repliee) return ""
                            let d = ""
                            for (let x = 14.5; x < cadre.width - 12; x += 8) d += `M ${x} ${cadre.height-8} v ${x % 32 === 14.5 ? 3 : 2} `
                            return d
                        }
                    }
                }
            }
        }
    }
    AppuiCentre {
        enabled: ile.repliee && !ile.heliographe
        width: ile.largeurLigne; height: ile.hauteurRepos
    }

    Row {
        id: ligne
        visible: ile.repliee || ile.heliographe
        height: ile.hauteurRepos; spacing: ile.heliographe ? ile.ecart : 0
        scale: Math.min(1, ile.largeurLigne / Math.max(1, width)); transformOrigin: Item.TopLeft
        x: (ile.largeurLigne - width * scale) / (ile.heliographe && !ile.repliee ? 1 : 2)
        Item {
            id: horloge
            width: heure.implicitWidth + (ile.heliographe ? 20 : 32); height: parent.height
            Fond { visible: ile.heliographe; anchors.fill: parent; arrondi: height / 2 }
            AppuiCentre { anchors.fill: parent; enabled: ile.heliographe }
            Touche {
                objectName: "nc-soleil-heure"
                anchors.horizontalCenter: parent.horizontalCenter
                width: heure.implicitWidth + 4
                text: Reglages.t("Ouvrir le Centre de contrôle", "Open Control Center")
                Accessible.description: Etat.heure
                onClicked: ile.ouvrirControle()
                contentItem: Row {
                    id: heure
                    spacing: 5
                    Ico { anchors.verticalCenter: parent.verticalCenter; nom: ile.millimetre ? "my_location" : ile.heliographe ? "wb_twilight" : "view_column"; taille: 15; color: PetalePanneaux.encre }
                    Libelle {
                        anchors.verticalCenter: parent.verticalCenter; text: Etat.heure
                        font.family: PetalePanneaux.mono; font.pixelSize: 17; font.weight: Font.Bold
                    }
                    Libelle {
                        anchors.verticalCenter: parent.verticalCenter; color: PetalePanneaux.secondaire
                        visible: ile.largeurMax >= 320 && Reglages.val("ILE_DATE", "oui") !== "non"
                        text: Etat.dateCourte
                    }
                    Ico { visible: Etat.meteoPilule; anchors.verticalCenter: parent.verticalCenter; nom: Etat.meteo.icone ?? "partly_cloudy_day"; taille: 13; color: PetalePanneaux.encre }
                    Libelle { visible: Etat.meteoPilule; anchors.verticalCenter: parent.verticalCenter; text: (Etat.meteo.temp ?? "") + "°"; color: PetalePanneaux.secondaire }
                }
            }
        }
        Item {
            id: activites
            visible: ile.contexte
            width: actions.implicitWidth + 14; height: parent.height
            Fond { visible: ile.heliographe; anchors.fill: parent; arrondi: height / 2 }
            AppuiCentre { anchors.fill: parent; enabled: ile.heliographe }
            Row {
                id: actions
                x: ile.heliographe ? 7 : 0; height: parent.height; spacing: 4
                Rectangle { visible: !ile.heliographe; width: 1; height: 13; anchors.verticalCenter: parent.verticalCenter; color: PetalePanneaux.filet }
                Row {
                    visible: ile.terminal; spacing: 4; anchors.verticalCenter: parent.verticalCenter
                    Ico { anchors.verticalCenter: parent.verticalCenter; nom: "terminal"; taille: 15; color: PetalePanneaux.encre }
                    Libelle {
                        objectName: "nc-soleil-commande"
                        anchors.verticalCenter: parent.verticalCenter; text: Terminal.commandeAffichee
                        width: Math.min(100, implicitWidth, Math.max(0, ile.largeurMax - 186)); visible: width > 0
                    }
                    Libelle { anchors.verticalCenter: parent.verticalCenter; text: Terminal.dureeTexte; font.family: PetalePanneaux.mono }
                }
                Touche {
                    objectName: "nc-soleil-ouvrir-musique"
                    visible: ile.musique; width: morceau.implicitWidth + 6; selectionnee: ile.page === "musique"
                    text: Reglages.t("Ouvrir la musique", "Open music"); Accessible.description: Etat.titre
                    onClicked: ile.basculerPage("musique")
                    contentItem: Row {
                        id: morceau
                        x: 3; spacing: 4
                        Ico { anchors.verticalCenter: parent.verticalCenter; nom: "music_note"; taille: 15; color: PetalePanneaux.encre }
                        Libelle {
                            anchors.verticalCenter: parent.verticalCenter; text: Etat.titre
                            width: Math.min(108, implicitWidth, Math.max(0, ile.largeurMax - 208)); visible: width > 0
                        }
                    }
                }
                ToucheIcone {
                    objectName: "nc-soleil-ouvrir-notifications"
                    visible: ile.notifications; glyphe: "notifications"; text: "Notifications"
                    selectionnee: ile.page === "notifications"
                    onClicked: ile.basculerPage("notifications")
                    Rectangle { visible: Notifs.nonLues > 0; anchors.right: parent.right; anchors.rightMargin: 2; y: 3; width: 4; height: width; radius: 2; color: ile.accent }
                }
                ToucheIcone { visible: VpnEtat.indicateur; glyphe: "shield_lock"; text: VpnEtat.libelle; onClicked: VpnEtat.demanderPanneau() }
                ToucheIcone { visible: ile.cloud; glyphe: CloudEtat.envoie ? "cloud_upload" : "cloud"; text: "Cloud JARVIS"; onClicked: CloudEtat.basculerPanneau() }
                Ico { visible: Modes.pastille; anchors.verticalCenter: parent.verticalCenter; nom: Modes.actifIcone; taille: 13; color: PetalePanneaux.encre; Accessible.name: Reglages.t("Mode Concentration actif", "Focus mode on") }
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
        y: ile.heliographe ? ile.hauteurRepos + ile.ecart : 0
        width: ile.width; height: Math.max(0, ile.height - y)
        clip: true
        sourceComponent: Item {
            implicitHeight: contenu.y + contenu.implicitHeight + (ile.millimetre ? 10 : 9)
            Fond { visible: ile.heliographe; anchors.fill: parent; arrondi: 17 }
            Item {
                id: entete
                x: Math.min(20, parent.width / 9); width: Math.max(0, parent.width - 2 * x)
                y: 3; height: 34
                readonly property bool icone: !ile.millimetre && width >= 125
                Ico { visible: entete.icone; anchors.verticalCenter: parent.verticalCenter; nom: ile.page === "musique" ? "music_note" : "notifications"; taille: 16; color: PetalePanneaux.encre }
                Libelle {
                    x: ile.millimetre ? fermer.width : entete.icone ? 21 : 0
                    width: Math.max(0, fermer.x - x)
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: ile.millimetre ? Text.AlignHCenter : Text.AlignLeft
                    text: ile.page === "musique" ? Reglages.t("À l’écoute", "Now playing") : "Notifications"
                    font.family: PetalePanneaux.mono; font.pixelSize: 18; font.weight: Font.Bold
                    Accessible.role: Accessible.Heading
                }
                ToucheIcone {
                    id: fermer
                    objectName: "nc-soleil-replier"; anchors.right: parent.right
                    glyphe: "keyboard_arrow_up"; text: ile.libelleHorloge
                    onClicked: ile.replier()
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: PetalePanneaux.filet }
            }
            ContenuIleContextuel {
                id: contenu
                x: entete.x; y: entete.y + entete.height + 5; width: entete.width
                variante: ile.variante; page: ile.page; soleil: true
            }
        }
    }
}
