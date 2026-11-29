import QtQuick
import Quickshell.Widgets

CapsuleIle {
    id: ile
    required property string prefixe
    required property int hauteurRepos
    required property real rayon
    required property bool encadree
    required property bool invite
    required property bool enBas
    readonly property bool musique: Etat.aMusique && Etat.vues.includes("musique")
    readonly property bool notification: Notifs.liste.length > 0 && !Partage.silence && Etat.vues.includes("notifications")
    readonly property bool cloud: CloudEtat.actif && CloudEtat.associe
    readonly property color papier: PetalePanneaux.papier
    readonly property color accent: PetalePanneaux.accent
    readonly property int touche: Math.min(25, hauteurRepos)
    readonly property int marge: largeurMax < 180 ? 4 : 8
    readonly property real largeurRepos: Math.min(largeurMax, ligne.implicitWidth + 2 * marge)
    objectName: prefixe + variante
    implicitWidth: largeurRepos
    implicitHeight: hauteurRepos

    component Libelle: Texte {
        color: secondaire ? PetalePanneaux.secondaire : PetalePanneaux.encre
        font.family: PetalePanneaux.corps
        font.capitalization: Font.MixedCase
        font.pixelSize: 13
    }
    component Bouton: ControleAction {
        id: bouton
        required property string glyphe
        property color encre: PetalePanneaux.encre
        width: ile.touche
        height: ile.hauteurRepos
        padding: 0
        background: Rectangle {
            color: bouton.contientPointeur ? PetalePanneaux.rose : "transparent"
            radius: ile.rayon
        }
        contentItem: Ico { nom: bouton.glyphe; taille: 15; color: bouton.encre }
    }

    Row {
        id: ligne
        y: ile.enBas ? parent.height - height : 0
        anchors.horizontalCenter: parent.horizontalCenter
        height: ile.hauteurRepos
        spacing: 3
        scale: Math.min(1, Math.max(0, ile.largeurRepos - 2 * ile.marge) / Math.max(1, implicitWidth))
        Libelle {
            anchors.verticalCenter: parent.verticalCenter
            visible: ile.invite && ile.musique
            text: Reglages.t("lecture /", "playing /")
            secondaire: true
        }
        ControleAction {
            id: morceau
            objectName: ile.prefixe + "ouvrir-musique"
            visible: ile.musique
            width: vignette.width + 7 + titre.width + 5
            height: ile.hauteurRepos
            padding: 0
            text: Reglages.t("Ouvrir la musique", "Open music")
            Accessible.description: Etat.titre
            onClicked: ile.basculerPage("musique")
            background: Rectangle {
                radius: ile.rayon
                color: morceau.contientPointeur ? PetalePanneaux.rose : "transparent"
            }
            contentItem: Row {
                spacing: 7
                Rectangle {
                    id: vignette
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(18, ile.hauteurRepos - 8); height: width
                    radius: ile.rayon <= 2 ? 1 : 3
                    color: ile.accent
                    ClippingRectangle {
                        anchors.fill: parent; radius: vignette.radius
                        visible: pochette.status === Image.Ready
                        Image {
                            id: pochette
                            anchors.fill: parent
                            source: Etat.pochette
                            sourceSize: Qt.size(40, 40)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                    }
                    Ico { anchors.centerIn: parent; nom: "music_note"; taille: 12; color: ile.papier; visible: pochette.status !== Image.Ready }
                }
                Libelle {
                    id: titre
                    anchors.verticalCenter: parent.verticalCenter
                    text: Etat.titre
                    width: Math.min(125, implicitWidth, Math.max(24, ile.largeurMax - 110))
                    elide: Text.ElideRight
                }
            }
        }
        Bouton {
            objectName: ile.prefixe + "lecture-compacte"
            visible: ile.musique
            enabled: !!Etat.lecteur && Etat.lecteur.canTogglePlaying
            glyphe: Etat.joue ? "pause" : "play_arrow"
            text: Etat.joue ? "Pause" : Reglages.t("Lecture", "Play")
            onClicked: Etat.lecturePause()
        }
        ControleAction {
            id: horloge
            objectName: ile.prefixe + "heure"
            width: heure.implicitWidth + (meteo.visible ? meteo.implicitWidth + 7 : 0) + 10
            height: ile.hauteurRepos
            padding: 0
            text: ile.libelleHorloge
            Accessible.description: Etat.heure
            onClicked: ile.activerHorloge()
            background: Rectangle {
                radius: ile.rayon
                color: horloge.contientPointeur || (ile.musique && ile.encadree) ? PetalePanneaux.fondDoux : "transparent"
            }
            contentItem: Item {
                Row {
                    anchors.centerIn: parent
                    spacing: 7
                    Libelle {
                        id: heure
                        anchors.verticalCenter: parent.verticalCenter
                        text: Etat.heure
                        font.features: ({ "tnum": 1 })
                    }
                    Libelle {
                        id: meteo
                        objectName: ile.prefixe + "meteo"
                        anchors.verticalCenter: parent.verticalCenter
                        visible: Etat.meteoPilule
                        text: (Etat.meteo.temp ?? "") + "°"
                        secondaire: true
                    }
                }
            }
        }
        Bouton {
            objectName: ile.prefixe + "ouvrir-notifications"
            visible: ile.notification
            glyphe: Notifs.nonLues ? "notifications_active" : "notifications"
            encre: Notifs.nonLues ? ile.accent : PetalePanneaux.encre
            text: Reglages.t("Notifications", "Notifications")
            onClicked: ile.basculerPage("notifications")
        }
        Bouton {
            objectName: ile.prefixe + "vpn"
            visible: VpnEtat.indicateur
            glyphe: "shield_lock"
            text: VpnEtat.libelle
            onClicked: VpnEtat.demanderPanneau()
        }
        Bouton {
            visible: ile.cloud
            glyphe: CloudEtat.envoie ? "cloud_upload" : "cloud"
            text: "Cloud JARVIS"
            onClicked: CloudEtat.basculerPanneau()
        }
        Ico {
            anchors.verticalCenter: parent.verticalCenter
            visible: Modes.pastille
            nom: Modes.actifIcone
            taille: 13
            color: ile.accent
            Accessible.name: Reglages.t("Mode Concentration actif", "Focus mode on")
        }
    }
}
