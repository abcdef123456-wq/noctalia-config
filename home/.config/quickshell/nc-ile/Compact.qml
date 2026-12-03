// Contenu de la pilule (île fermée), sur une seule ligne :
//   repos   : heure et date ;  musique : pochette, titre (et artiste), lecture / pause
//   réactions (2 à 3 s) : volume, luminosité, nouveau morceau, chargeur, profil d'énergie, mode jeu
//   Claude Code et Antigravity (nc-claude) : ce qu'il fait (son logo qui bouge), « t'attend dans le terminal », « a terminé »
// largeur : largeur voulue de la pilule ; l'île s'y ajuste avec un ressort.
import QtQuick
import Quickshell.Widgets
import Quickshell.Services.UPower

Item {
    id: c
    readonly property string mode: Etat.activiteType !== "" ? Etat.activiteType
                                   : Etat.enregistre ? "video"
                                   : Partage.indicateur ? "partage"
                                   : AssistantEtat.activitePilule !== "" ? AssistantEtat.activitePilule
                                   : Appel.enCours ? "appel"
                                   : Resume.actif ? "resume"
                                   : Etat.telecharge && !Etat.aMusique ? "telechargement"
                                   : (Etat.aMusique ? "musique" : (Etat.minuteurFin > 0 ? "minuteur"
                                   : (Terminal.enCours ? "terminal" : "repos")))
    readonly property real largeur: Math.max(110, actif.implicitWidth + 32)
    implicitHeight: 30
    property bool terminalAtlas: false
    readonly property bool thematique: PetalePanneaux.actif && Couleurs.forme !== "point"
    readonly property bool volumePetale: mode === "volume" && thematique
    readonly property bool jaugePetale: (mode === "volume" || mode === "luminosite") && thematique
    readonly property color encre: thematique ? PetalePanneaux.encre : Couleurs.texte
    readonly property color encreSec: thematique ? PetalePanneaux.secondaire : Couleurs.texteSec
    readonly property color vert: thematique ? PetalePanneaux.vert : Couleurs.vert
    readonly property color ambre: thematique ? PetalePanneaux.ambre : Couleurs.orange
    readonly property color danger: thematique ? PetalePanneaux.danger : Couleurs.rouge
    readonly property color accent: thematique ? PetalePanneaux.accent : Couleurs.accent
    readonly property color accentClair: thematique ? PetalePanneaux.accent : Couleurs.accentClair
    readonly property color surfaceDouce: thematique ? PetalePanneaux.fondDoux : Couleurs.gris2
    readonly property string police: thematique ? PetalePanneaux.corps : Couleurs.police
    // Le point (x, y) de l'île tombe-t-il sur l'indicateur VPN de la pilule au repos ? (le clic ouvre alors le panneau VPN)
    function surVpn(x, y) {
        if (!VpnEtat.indicateur || mode !== "repos") return false
        var p = c.mapToItem(pastilleVpn, x, y)
        return p.x >= -4 && p.x <= pastilleVpn.width + 4 && p.y >= -6 && p.y <= pastilleVpn.height + 6
    }
    function surEnvoiTelechargement(x, y) {
        if (!envoiTelechargement.visible || mode !== "telechargement-fini") return false
        var p = c.mapToItem(envoiTelechargement, x, y)
        return p.x >= -6 && p.x <= envoiTelechargement.width + 6 && p.y >= -8 && p.y <= envoiTelechargement.height + 8
    }
    // Sur l'indicateur Cloud JARVIS ? Le clic bascule le panneau ; le survol n'ouvre pas l'île.
    function surCloud(x, y) {
        if (!pastilleCloud.visible || mode !== "repos") return false
        var p = c.mapToItem(pastilleCloud, x, y)
        return p.x >= -4 && p.x <= pastilleCloud.width + 4 && p.y >= -6 && p.y <= pastilleCloud.height + 6
    }
    // Sur le bouton lecture / pause de la musique ? Le clic met en pause ou relance, sans ouvrir l'île (Ile.qml)
    function surLecture(x, y) {
        if (mode !== "musique") return false
        var p = c.parent.mapToItem(boutonLecture, x, y)
        return p.x >= -6 && p.x <= boutonLecture.width + 6 && p.y >= -8 && p.y <= boutonLecture.height + 8
    }

    readonly property Item actif: ({ repos: repos, musique: musique, volume: jauge, luminosite: jauge,
                                      piste: piste, charge: charge, profil: profil, jeu: jeu,
                                      minuteur: minuteur, "minuteur-fini": fini, micro: micro, casque: casque,
                                      claude: claude, "claude-fini": claudeFini, jarvis: jarvis, "jarvis-fini": jarvis, video: video, partage: partage,
                                      telechargement: telechargement, "telechargement-fini": telechargementFini, chaleur: chaleur,
                                      appel: appel, "appel-muet": appelMuet, "appel-fini": appelFini,
                                      terminal: terminal, "terminal-fini": terminalFini, "pause-yeux": pauseYeux, resume: resume })[mode] || repos

    component Fondu: Row {
        property bool montre: false
        anchors.centerIn: parent
        spacing: 9
        opacity: montre ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { enabled: !Reglages.sobre && !Notifs.enPause; NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
    }

    Fondu {
        id: jarvis
        objectName: "nc-jarvis-pill"
        montre: c.mode === "jarvis" || c.mode === "jarvis-fini"
        // Créé seulement quand la pilule JARVIS se montre (comme dans Etincelle.qml) : l'atlas PNG décodé coûtait
        // de 10 à 35 Mo de mémoire dès le démarrage (selon les arènes de jemalloc, voir nc-ile.service), même pilule
        // cachée. À l'arrivée, l'image est lue en même temps
        // que le fondu commence.
        Loader {
            anchors.verticalCenter: parent.verticalCenter; width: 22; height: 22
            active: jarvis.montre || jarvis.opacity > 0.01
            sourceComponent: LogoAssistant {
                anime: jarvis.montre && c.visible && c.opacity > 0.01 && AssistantEtat.enCours
                    && !Reglages.sobre
            }
        }
        Texte {
            anchors.verticalCenter: parent.verticalCenter; font.weight: Font.DemiBold; color: c.encre; font.family: c.police
            text: AssistantEtat.enCours ? Reglages.t("JARVIS réfléchit…", "JARVIS is thinking…")
                : Reglages.t("JARVIS a répondu", "JARVIS replied")
        }
    }

    // ── Repos : heure et date ──
    Fondu {
        id: repos
        montre: c.mode === "repos"
        // Un tunnel VPN RÉELLEMENT monté (VpnEtat.qml, nc-vpn indicateur) : notre bouclier à cadenas (shield_lock, pas l'icône de tray d'un client) et « Fournisseur · 🇫🇷 FR » (+1 si plusieurs) ;
        // pendant un partage d'écran : « VPN » seul. Un clic ouvre le panneau VPN complet.
        Row {
            id: pastilleVpn
            objectName: "nc-vpn-pill"
            anchors.verticalCenter: parent.verticalCenter; spacing: 4
            visible: VpnEtat.indicateur
            Ico { objectName: "nc-vpn-pill-glyphe"; anchors.verticalCenter: parent.verticalCenter; nom: "shield_lock"; taille: 15; color: c.vert }
            Texte { objectName: "nc-vpn-pill-texte"; anchors.verticalCenter: parent.verticalCenter; text: VpnEtat.libelle; secondaire: true
                    color: c.encreSec; font.family: c.police
                    font.pixelSize: 12; elide: Text.ElideRight; width: Math.min(implicitWidth, 150) }
            Accessible.role: Accessible.StaticText; Accessible.name: VpnEtat.libelle
        }
        // Cloud JARVIS (CLOUD_JARVIS=oui et ce PC associé) : un petit nuage ; pendant un envoi, la flèche d'envoi en
        // couleur d'accent, fixe (aucune animation sans fin dans la pilule : test_ile_cadence).
        Ico {
            id: pastilleCloud
            objectName: "nc-cloud-pill"
            anchors.verticalCenter: parent.verticalCenter
            visible: CloudEtat.actif && CloudEtat.associe
            nom: CloudEtat.envoie ? "cloud_upload" : "cloud"; taille: 15
            color: CloudEtat.envoie ? c.accentClair : c.encreSec
            Accessible.role: Accessible.Button
            Accessible.name: CloudEtat.envoie ? Reglages.t("Cloud JARVIS : envoi en cours", "JARVIS Cloud: uploading") : "Cloud JARVIS"
        }
        // Un mode Concentration actif (Modes.qml) : son icône et son nom court ; le nom est caché pendant un partage d'écran
        Row {
            objectName: "nc-mode-pill"
            anchors.verticalCenter: parent.verticalCenter; spacing: 4
            visible: Modes.pastille
            Ico { anchors.verticalCenter: parent.verticalCenter; nom: Modes.actifIcone; taille: 15; color: c.accentClair }
            Texte { anchors.verticalCenter: parent.verticalCenter; visible: Modes.nomVisible !== ""; text: Modes.nomVisible; secondaire: true
                    color: c.encreSec; font.family: c.police; font.pixelSize: 12; width: Math.min(implicitWidth, 90) }
            Accessible.role: Accessible.StaticText
            Accessible.name: Reglages.t("Mode Concentration actif", "Focus mode on")
        }
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Etat.heure; font.weight: Font.DemiBold; color: c.encre; font.family: c.police }
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Etat.dateCourte; secondaire: true; color: c.encreSec; font.family: c.police
                visible: Reglages.val("ILE_DATE", "oui") !== "non" }       // nc-reglages
        // Météo (nc-reglages, ILE_METEO)
        Row {
            anchors.verticalCenter: parent.verticalCenter; spacing: 3
            visible: Etat.meteoPilule
            Ico { anchors.verticalCenter: parent.verticalCenter; nom: Etat.meteo.icone || "cloud"; taille: 15; color: c.encreSec }
            Texte { anchors.verticalCenter: parent.verticalCenter; text: (Etat.meteo.temp !== undefined ? Etat.meteo.temp : "") + "°"; secondaire: true; color: c.encreSec; font.family: c.police }
        }
        // Point discret de notifications non lues (l'essentiel sans bruit)
        Rectangle {
            objectName: "nc-notifs-pill-point"
            anchors.verticalCenter: parent.verticalCenter
            visible: Notifs.nonLues > 0 && !Partage.silence
            width: 6; height: 6; radius: width / 2
            color: c.accent
        }
    }

    // ── Musique : pochette | titre (et artiste) | lecture / pause ──
    Fondu {
        id: musique
        montre: c.mode === "musique"
        Item {
            readonly property real rayon: Couleurs.rayon(6, width, height)
            width: 20; height: 20
            anchors.verticalCenter: parent.verticalCenter
            Rectangle {
                anchors.fill: parent; radius: parent.rayon
                visible: note.visible
                color: Couleurs.themeActif === "dracula" ? Qt.alpha(Couleurs.accent, 0.16) : c.surfaceDouce
            }
            ClippingRectangle {
                anchors.fill: parent; radius: parent.rayon; color: "transparent"
                visible: pochette.status === Image.Ready
                Image {
                    id: pochette
                    anchors.fill: parent; source: Etat.pochette; fillMode: Image.PreserveAspectCrop
                    asynchronous: true; sourceSize: Qt.size(144, 144)
                }
            }
            Image {
                id: icone
                anchors.fill: parent; sourceSize: Qt.size(40, 40)
                source: pochette.status === Image.Ready ? "" : Etat.iconeLecteur
                visible: status === Image.Ready
            }
            Ico {
                id: note
                anchors.centerIn: parent; nom: "music_note"; taille: 14
                visible: pochette.status !== Image.Ready && !icone.visible
                color: Couleurs.themeActif === "dracula" ? Couleurs.accentClair : c.encre
            }
        }
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Etat.titre; font.weight: Font.DemiBold; width: Math.min(implicitWidth, 130); color: c.encre; font.family: c.police }
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Etat.artiste; secondaire: true; width: Math.min(implicitWidth, 80); visible: Etat.artiste !== ""; color: c.encreSec; font.family: c.police }
        Ico {
            id: boutonLecture
            anchors.verticalCenter: parent.verticalCenter; nom: Etat.joue ? "pause" : "play_arrow"; taille: 17; color: c.encre
            Accessible.role: Accessible.Button
            Accessible.name: Etat.joue ? Reglages.t("Pause", "Pause") : Reglages.t("Lecture", "Play")
        }
    }

    // ── Minuteur en cours : décompte orange ──
    Fondu {
        id: minuteur
        montre: c.mode === "minuteur"
        readonly property color teinte: Etat.pomodoro ? (Etat.pomoPause ? c.vert : c.danger) : c.ambre
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Etat.heure; font.weight: Font.DemiBold; color: c.encre; font.family: c.police }
        Ico { anchors.verticalCenter: parent.verticalCenter; nom: Etat.pomodoro ? (Etat.pomoPause ? "coffee" : "psychology") : "timer"; taille: 17; color: minuteur.teinte }
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Etat.duree(Etat.minuteurReste); font.weight: Font.DemiBold; color: minuteur.teinte; font.family: c.police; font.features: { "tnum": 1 } }
    }
    Fondu {
        id: fini
        montre: c.mode === "minuteur-fini"
        Ico { anchors.verticalCenter: parent.verticalCenter; nom: "alarm"; taille: 18; color: c.ambre }
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Reglages.t("Minuteur terminé", "Timer Done"); font.weight: Font.DemiBold; color: c.encre; font.family: c.police }
    }

    // ── Volume / luminosité ──
    Fondu {
        id: jauge
        readonly property bool vol: c.mode === "volume"
        readonly property real valeur: vol ? (Etat.muet ? 0 : Etat.volume) : Etat.luminosite
        readonly property bool segmentsActifs: c.jaugePetale && PetalePanneaux.angulaire
        readonly property bool cire: c.jaugePetale && PetalePanneaux.penombre
        readonly property bool editorial: c.jaugePetale && PetalePanneaux.themePapier
        readonly property bool oceanique: c.jaugePetale && PetalePanneaux.ocean
        readonly property bool sousBois: c.jaugePetale && PetalePanneaux.foret
        readonly property bool neutre: c.jaugePetale && PetalePanneaux.neutre
        readonly property bool chenal: c.jaugePetale && PetalePanneaux.kanagawa
        readonly property bool nocturne: c.jaugePetale && PetalePanneaux.dracula
        montre: c.mode === "volume" || c.mode === "luminosite"
        Ico {
            anchors.verticalCenter: parent.verticalCenter
            nom: jauge.vol ? (Etat.muet ? "volume_off" : (Etat.volume < 0.34 ? "volume_mute" : (Etat.volume < 0.67 ? "volume_down" : "volume_up"))) : "light_mode"
            taille: 18
            color: (jauge.cire || jauge.editorial || jauge.oceanique || jauge.sousBois) && Etat.muet ? PetalePanneaux.secondaire
                   : c.jaugePetale ? PetalePanneaux.accent : jauge.vol && Etat.muet ? Couleurs.texteSec : Couleurs.texte
            Rectangle {
                anchors.centerIn: parent; width: 24; height: 24; radius: jauge.segmentsActifs ? 2 : 12; z: -1
                visible: c.jaugePetale; color: PetalePanneaux.rose
            }
        }
        Row {
            id: segments
            objectName: PetalePanneaux.gruvbox ? "nc-gruvbox-volume" : PetalePanneaux.brut ? "nc-brut-volume" : PetalePanneaux.cyberJaune ? "nc-cyberjaune-volume" : PetalePanneaux.matrice ? "nc-matrice-volume" : PetalePanneaux.pluieVerte ? "nc-pluie-verte-volume" : "nc-retro-volume"
            visible: jauge.segmentsActifs
            anchors.verticalCenter: parent.verticalCenter
            spacing: PetalePanneaux.matrice ? 3 : 2
            readonly property int nombre: 12
            Repeater {
                model: jauge.segmentsActifs ? segments.nombre : 0
                Rectangle {
                    required property int index
                    anchors.bottom: parent.bottom
                    width: PetalePanneaux.matrice ? 7 : 9
                    height: PetalePanneaux.gruvbox ? (index % 4 === 0 ? 10 : 6) : PetalePanneaux.brut ? 10 : PetalePanneaux.pluieVerte ? 4 + Math.floor(index / 2) : PetalePanneaux.cyberJaune ? (index % 3 === 0 ? 11 : 7) : 7
                    radius: PetalePanneaux.matrice ? 3.5 : 0
                    color: PetalePanneaux.filet
                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, jauge.valeur * segments.nombre - parent.index))
                        height: parent.height
                        radius: parent.radius
                        color: PetalePanneaux.matrice && parent.index >= 10 ? PetalePanneaux.danger
                             : (PetalePanneaux.retro || PetalePanneaux.cyberJaune || PetalePanneaux.gruvbox) && parent.index >= 10 ? PetalePanneaux.ambre : PetalePanneaux.accent
                    }
                }
            }
        }
        Rectangle {
            objectName: jauge.nocturne ? "nc-dracula-volume" : jauge.chenal ? "nc-kanagawa-volume" : jauge.neutre ? "nc-neutre-volume" : jauge.sousBois ? "nc-foret-volume" : jauge.oceanique ? "nc-ocean-volume" : jauge.editorial ? "nc-papier-volume" : jauge.cire ? "nc-penombre-volume" : ""
            visible: !jauge.segmentsActifs
            width: 130; height: jauge.editorial ? 2 : 6
            radius: jauge.editorial ? 0 : c.jaugePetale ? 3 : Couleurs.rayon(3, width, height)
            color: jauge.cire || jauge.editorial || jauge.oceanique || jauge.sousBois || jauge.neutre || jauge.chenal || jauge.nocturne ? PetalePanneaux.filet : c.jaugePetale ? PetalePanneaux.rose : Couleurs.gris3
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: jauge.editorial ? -2 : 0
            Rectangle {
                visible: jauge.editorial
                anchors.top: parent.bottom; anchors.topMargin: 3
                width: parent.width; height: 1; color: PetalePanneaux.boisRose
            }
            Rectangle {
                id: niveau
                width: parent.width * Math.max(0, Math.min(1, jauge.valeur)); height: parent.height
                radius: jauge.editorial ? 0 : c.jaugePetale ? Math.min(3, width / 2) : Couleurs.rayon(3, width, height)
                color: c.jaugePetale ? PetalePanneaux.accent : Couleurs.jauge
                Behavior on width { SpringAnimation { spring: 5; damping: 0.5 } }
            }
            Rectangle {
                visible: (jauge.oceanique || jauge.neutre || jauge.nocturne) && niveau.width > 0
                anchors.verticalCenter: parent.verticalCenter
                x: Math.max(0, Math.min(parent.width - width, niveau.width - width / 2))
                width: 10; height: width; radius: width / 2
                color: jauge.nocturne ? PetalePanneaux.accentTexte : jauge.neutre ? PetalePanneaux.accent : PetalePanneaux.sarcelle
                border.width: 1; border.color: PetalePanneaux.papier
            }
            Rectangle {
                visible: (jauge.cire || jauge.sousBois) && niveau.width > 0
                anchors.verticalCenter: parent.verticalCenter
                x: Math.max(0, Math.min(parent.width - width, niveau.width - width / 2))
                width: 10; height: width; radius: jauge.sousBois ? 2 : width / 2
                rotation: jauge.sousBois ? 45 : 0
                color: PetalePanneaux.accent
                border.width: 1; border.color: PetalePanneaux.ambre
            }
        }
        Texte {
            anchors.verticalCenter: parent.verticalCenter; text: Math.round(jauge.valeur * 100) + Reglages.t(" %", "%")
            font.weight: Font.DemiBold; width: 42; horizontalAlignment: Text.AlignRight
            font.family: jauge.editorial ? PetalePanneaux.titre : jauge.segmentsActifs || jauge.cire || jauge.oceanique || jauge.sousBois || jauge.neutre || jauge.chenal || jauge.nocturne ? PetalePanneaux.corps : c.police
            color: c.jaugePetale ? PetalePanneaux.encre : c.encre
        }
    }

    // ── Nouveau morceau ──
    Fondu {
        id: piste
        montre: c.mode === "piste"
        ClippingRectangle {
            width: 22; height: 22; radius: Couleurs.rayon(6, width, height); color: Etat.pochette === "" && Etat.iconeLecteur !== "" ? "transparent" : c.surfaceDouce
            anchors.verticalCenter: parent.verticalCenter
            Image { anchors.fill: parent; source: Etat.pochette !== "" ? Etat.pochette : Etat.iconeLecteur; sourceSize: Qt.size(44, 44); fillMode: Image.PreserveAspectCrop
                    asynchronous: Etat.pochette !== "" }   // icônes du thème : jamais hors du fil principal (plantage de Qt)
        }
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Etat.titre; font.weight: Font.DemiBold; width: Math.min(implicitWidth, 200); color: c.encre; font.family: c.police }
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Etat.artiste; secondaire: true; width: Math.min(implicitWidth, 140); visible: Etat.artiste !== ""; color: c.encreSec; font.family: c.police }
    }

    // ── Chargeur ──
    Fondu {
        id: charge
        montre: c.mode === "charge"
        Ico { anchors.verticalCenter: parent.verticalCenter; nom: Etat.branche ? "bolt" : "battery_full"; taille: 18; color: Etat.branche ? c.vert : c.encre }
        Texte {
            anchors.verticalCenter: parent.verticalCenter
            text: (Etat.branche ? Reglages.t("En charge · ", "Charging · ") : Reglages.t("Sur batterie · ", "On battery · ")) + Etat.pourcent + Reglages.t(" %", "%")
            font.weight: Font.DemiBold; color: Etat.branche ? c.vert : c.encre; font.family: c.police
        }
    }

    // ── Profil d'énergie ──
    Fondu {
        id: profil
        montre: c.mode === "profil"
        Ico {
            anchors.verticalCenter: parent.verticalCenter
            nom: Etat.profil === PowerProfile.PowerSaver ? "eco" : (Etat.profil === PowerProfile.Performance ? "bolt" : "balance")
            taille: 18
            color: Etat.profil === PowerProfile.PowerSaver ? c.vert : (Etat.profil === PowerProfile.Performance ? c.ambre : c.encre)
        }
        Texte {
            anchors.verticalCenter: parent.verticalCenter; color: c.encre; font.family: c.police
            text: Etat.profil === PowerProfile.PowerSaver ? Reglages.t("Économie", "Power saver") : (Etat.profil === PowerProfile.Performance ? "Performance" : Reglages.t("Équilibré", "Balanced"))
            font.weight: Font.DemiBold
        }
    }

    // ── Micro / caméra : « Discord utilise le micro » ──
    Fondu {
        id: micro
        montre: c.mode === "micro"
        Ico {
            anchors.verticalCenter: parent.verticalCenter
            nom: Etat.cameraActive ? "videocam" : "mic"; taille: 18
            color: Etat.cameraActive ? c.vert : c.ambre
        }
        Texte {
            anchors.verticalCenter: parent.verticalCenter; color: c.encre; font.family: c.police
            text: Etat.cameraActive ? Etat.nomJoli(Etat.appliCamera) + Reglages.t(" utilise la caméra", " is using the camera")
                                     : Etat.nomJoli(Etat.appliMicro) + Reglages.t(" utilise le micro", " is using the microphone")
            font.weight: Font.DemiBold
        }
    }

    // ── Casque Bluetooth connecté : nom et batterie ──
    Fondu {
        id: casque
        montre: c.mode === "casque"
        Ico { anchors.verticalCenter: parent.verticalCenter; nom: "headphones"; taille: 18; color: c.accent }
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Etat.casqueNom; font.weight: Font.DemiBold; width: Math.min(implicitWidth, 220); color: c.encre; font.family: c.police }
        Row {
            anchors.verticalCenter: parent.verticalCenter; spacing: 3
            visible: Etat.casqueBatterie !== ""
            Ico {
                anchors.verticalCenter: parent.verticalCenter; taille: 16; color: c.vert
                nom: parseInt(Etat.casqueBatterie) > 60 ? "battery_full" : (parseInt(Etat.casqueBatterie) > 25 ? "battery_4_bar" : "battery_1_bar")
            }
            Texte { anchors.verticalCenter: parent.verticalCenter; text: Etat.casqueBatterie + Reglages.t(" %", "%"); secondaire: true; color: c.encreSec; font.family: c.police }
        }
    }

    // ── Claude Code : étincelle qui tourne, l'étape en cours, lignes ajoutées / retirées ──
    Fondu {
        id: claude
        readonly property var s: Agents.principale
        readonly property bool terminal: Agents.attendTerminal
        montre: c.mode === "claude"
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Etat.heure; font.weight: Font.DemiBold; color: c.encre; font.family: c.police }
        Etincelle { anchors.verticalCenter: parent.verticalCenter; taille: 16; tourne: !claude.terminal; visible: claude.montre || opacity > 0
                    agent: Agents.agent(claude.terminal ? Agents.attend : claude.s)
                    couleur: c.thematique ? c.encre : (Agents.ias[agent] || Agents.ias.claude).couleur }
        Texte {
            anchors.verticalCenter: parent.verticalCenter
            text: claude.terminal ? Agents.nom(Agents.attend) + Reglages.t(" t'attend dans le terminal", " is waiting in the terminal")
                                  : (claude.s ? (claude.s.etape || Reglages.t("Travaille…", "Working…")) : "")
            font.weight: Font.DemiBold; color: claude.terminal ? c.ambre : c.encre; font.family: c.police
            width: Math.min(implicitWidth, 200)
        }
        Texte {
            anchors.verticalCenter: parent.verticalCenter
            visible: !claude.terminal && claude.s !== null && (claude.s.ajouts || 0) + (claude.s.retraits || 0) > 0
            text: claude.s ? "+" + (claude.s.ajouts || 0) : ""; color: c.vert; font.family: c.police; font.pixelSize: 12
        }
        Texte {
            anchors.verticalCenter: parent.verticalCenter
            visible: !claude.terminal && claude.s !== null && (claude.s.retraits || 0) > 0
            text: claude.s ? "−" + (claude.s.retraits || 0) : ""; color: c.danger; font.family: c.police; font.pixelSize: 12
        }
    }
    Fondu {
        id: claudeFini
        montre: c.mode === "claude-fini"
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Etat.heure; font.weight: Font.DemiBold; color: c.encre; font.family: c.police }
        Etincelle { anchors.verticalCenter: parent.verticalCenter; taille: 16; agent: Agents.dernierFiniAgent
                    couleur: c.thematique ? c.encre : (Agents.ias[agent] || Agents.ias.claude).couleur }
        Texte { anchors.verticalCenter: parent.verticalCenter; font.weight: Font.DemiBold; color: c.encre; font.family: c.police
                text: Agents.ias[Agents.dernierFiniAgent].nom + Reglages.t(" a terminé", " is done") }
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Agents.dernierFini; secondaire: true; width: Math.min(implicitWidth, 160); color: c.encreSec; font.family: c.police }
        Ico { anchors.verticalCenter: parent.verticalCenter; nom: "check_circle"; taille: 17; color: c.vert }
    }

    // ── Enregistrement d'écran : point rouge qui palpite et durée (un clic sur la pilule l'arrête) ──
    // ── Téléchargement en cours : flèche qui descend, nom, taille reçue et vitesse ──
    Fondu {
        id: telechargement
        readonly property var t: Etat.telechargements.length ? Etat.telechargements[0] : null
        montre: c.mode === "telechargement"
        // Une ancre ne se déplace pas : la rangée place ce cadre, à la taille de la flèche,
        // et la flèche monte et descend dedans
        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: flecheTelechargement.width; height: flecheTelechargement.height
            Ico {
                id: flecheTelechargement
                nom: "arrow_downward"; taille: 17; color: c.accent
                // Immobile en Économie ou sans effets (Reglages.sobre)
                readonly property bool bouge: telechargement.montre && !Reglages.sobre
                Pas { running: flecheTelechargement.bouge && Etat.ecranVu            // 30 images/s (voir Pas.qml)
                      onTriggered: flecheTelechargement.y = -3 * Math.cos(2 * Math.PI * t / 1.2)
                      onRunningChanged: if (!running) flecheTelechargement.y = 0 }
            }
        }
        Texte {
            anchors.verticalCenter: parent.verticalCenter; font.weight: Font.DemiBold; width: Math.min(implicitWidth, 190); color: c.encre; font.family: c.police
            text: telechargement.t ? (Partage.silence ? Etat.sansNom : telechargement.t.nom) : ""
        }
        Texte {
            anchors.verticalCenter: parent.verticalCenter; secondaire: true; color: c.encreSec; font.family: c.police; font.features: { "tnum": 1 }
            text: telechargement.t ? Etat.octets(telechargement.t.taille) + (telechargement.t.vitesse > 0 ? " · " + Etat.octets(telechargement.t.vitesse) + "/s" : "")
                  + (Etat.telechargements.length > 1 ? "  +" + (Etat.telechargements.length - 1) : "") : ""
        }
    }
    Fondu {
        id: telechargementFini
        montre: c.mode === "telechargement-fini"
        Ico { anchors.verticalCenter: parent.verticalCenter; nom: "download_done"; taille: 17; color: c.vert }
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Etat.telechargeFini; font.weight: Font.DemiBold; width: Math.min(implicitWidth, 200); color: c.encre; font.family: c.police }
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Reglages.t("téléchargé", "downloaded"); secondaire: true; color: c.encreSec; font.family: c.police }
        // Cloud JARVIS actif et associé : « Envoyer au cloud » ; le clic ouvre le panneau avec ce fichier (Ile.qml)
        Ico {
            id: envoiTelechargement
            objectName: "nc-cloud-envoyer-telechargement"
            anchors.verticalCenter: parent.verticalCenter
            visible: CloudEtat.telechargementEnvoyable(Etat.dossierTel, Etat.telechargeFini)
            nom: "cloud_upload"; taille: 16; color: c.accentClair
            Accessible.role: Accessible.Button
            Accessible.name: Reglages.t("Envoyer au cloud", "Send to cloud")
        }
    }
    // Pause des yeux 20-20-20 (Etat.qml, réglage PAUSE_YEUX) : 20 s, puis la pilule revient à ce qu'elle montrait
    Fondu {
        id: pauseYeux
        objectName: "nc-pause-yeux-pill"
        montre: c.mode === "pause-yeux"
        Ico { anchors.verticalCenter: parent.verticalCenter; nom: "visibility"; taille: 17; color: c.accent }
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Reglages.t("Regarde au loin", "Look far away"); font.weight: Font.DemiBold; color: c.encre; font.family: c.police }
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Reglages.t("20 s, à 6 m", "20 s, 20 ft away"); secondaire: true; color: c.encreSec; font.family: c.police }
    }
    Fondu {
        id: video
        montre: c.mode === "video"
        Rectangle {
            id: pointVideo
            anchors.verticalCenter: parent.verticalCenter; width: 10; height: 10; radius: 5; color: c.danger
            // Point rouge fixe en Économie ou sans effets (Reglages.sobre)
            readonly property bool clignote: video.montre && !Reglages.sobre
            // 30 images/s (voir Pas.qml) ; à l'arrêt, le point redevient plein
            Pas { running: pointVideo.clignote && Etat.ecranVu
                  onTriggered: pointVideo.opacity = 0.675 + 0.325 * Math.cos(2 * Math.PI * t / 1.4)
                  onRunningChanged: if (!running) pointVideo.opacity = 1 }
        }
        Texte {
            anchors.verticalCenter: parent.verticalCenter; font.weight: Font.DemiBold; color: c.encre; font.family: c.police; font.features: { "tnum": 1 }
            // Cachée (aucun enregistrement) : figée, sinon elle changeait chaque seconde et redessinait l'île fermée
            text: video.visible ? Etat.duree(Math.max(0, Math.floor(Etat.maintenant.getTime() / 1000 - Etat.debutVideo))) : ""
        }
        Ico { anchors.verticalCenter: parent.verticalCenter; nom: "stop_circle"; taille: 17; color: c.encreSec }
    }

    // ── Écran partagé (Partage.qml, après 1,5 s de partage continu) : le point du partage devant l'heure, comme l'iPhone
    // qui partage son écran (l'heure reste lisible tout le partage) ; « Partage » pour les lecteurs d'écran.
    // Après l'enregistrement d'écran (nc-video, qui montre déjà qu'on capture et s'arrête d'un clic), avant tout le reste
    Fondu {
        id: partage
        objectName: "nc-partage-pill"
        montre: c.mode === "partage"
        Accessible.role: Accessible.StaticText
        Accessible.name: Reglages.t("Partage", "Sharing") + " · " + Etat.heure
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 10; height: 10; radius: 5; color: c.accentClair }
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Etat.heure; font.weight: Font.DemiBold; color: c.encre; font.family: c.police; font.features: { "tnum": 1 } }
    }

    // ── Surchauffe du processeur (Chaleur.qml, une fois par épisode) : « Processeur à 98 °C » ──
    Fondu {
        id: chaleur
        objectName: "nc-chaleur-pill"
        montre: c.mode === "chaleur"
        Ico { anchors.verticalCenter: parent.verticalCenter; nom: "device_thermostat"; taille: 18; color: c.danger }
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Chaleur.titre(); font.weight: Font.DemiBold; color: c.danger; font.family: c.police }
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Reglages.t("voir Santé", "see Health"); secondaire: true; color: c.encreSec; font.family: c.police }
    }

    // ── Appel en cours (Appel.qml) : icône de l'appli, durée, niveau du micro ; micro coupé : micro barré orange ──
    Fondu {
        id: appel
        objectName: "nc-appel-pill"
        montre: c.mode === "appel"
        Item {
            anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20
            Image { anchors.fill: parent; source: Appel.icone; sourceSize: Qt.size(40, 40); visible: Appel.icone !== "" }
            Ico { anchors.centerIn: parent; nom: "call"; taille: 17; color: c.vert; visible: Appel.icone === "" }
        }
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Appel.dureeTexte; font.weight: Font.DemiBold; color: c.vert; font.family: c.police; font.features: { "tnum": 1 } }
        // Niveau du micro : quatre barres (NiveauMicro.qml, 30 images/s pendant l'appel seulement)
        Row {
            visible: !Appel.muet; spacing: 2
            anchors.verticalCenter: parent.verticalCenter
            Repeater {
                model: 4
                Rectangle {
                    required property int index
                    width: 3; radius: Couleurs.rayon(1.5, width, height)
                    height: 5 + Appel.niveau * [8, 12, 10, 6][index]
                    anchors.verticalCenter: parent.verticalCenter
                    color: c.vert
                }
            }
        }
        Ico { anchors.verticalCenter: parent.verticalCenter; nom: "mic_off"; taille: 17; color: c.ambre; visible: Appel.muet }
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Reglages.t("Micro coupé", "Muted"); font.weight: Font.DemiBold; color: c.ambre; font.family: c.police; visible: Appel.muet }
    }
    // Appel qui commence micro coupé : on parle, personne n'entend
    Fondu {
        id: appelMuet
        montre: c.mode === "appel-muet"
        Ico { anchors.verticalCenter: parent.verticalCenter; nom: "mic_off"; taille: 18; color: c.ambre }
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Reglages.t("Micro coupé", "Microphone muted"); font.weight: Font.DemiBold; color: c.ambre; font.family: c.police }
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Appel.appli + Reglages.t(" ne t'entend pas", " can't hear you"); secondaire: true; width: Math.min(implicitWidth, 200); color: c.encreSec; font.family: c.police }
    }
    Fondu {
        id: appelFini
        montre: c.mode === "appel-fini"
        Ico { anchors.verticalCenter: parent.verticalCenter; nom: "call_end"; taille: 18; color: c.danger }
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Reglages.t("Appel terminé", "Call ended"); font.weight: Font.DemiBold; color: c.encre; font.family: c.police }
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Appel.derniereAppli + " · " + Etat.duree(Appel.derniereDuree); secondaire: true; width: Math.min(implicitWidth, 200); color: c.encreSec; font.family: c.police; font.features: { "tnum": 1 } }
    }

    // ── Commande longue dans le terminal (Terminal.qml) : la commande et sa durée ; finie : coche verte ou croix rouge ──
    Fondu {
        id: terminal
        objectName: "nc-terminal-pill"
        montre: c.mode === "terminal"
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Etat.heure; font.weight: Font.DemiBold
                color: c.terminalAtlas ? PetalePanneaux.encre : c.encre; font.family: c.police }
        Ico { anchors.verticalCenter: parent.verticalCenter; nom: "terminal"; taille: c.terminalAtlas ? 15 : 17
              color: c.terminalAtlas ? PetalePanneaux.accent : c.accentClair }
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Terminal.commandeAffichee; font.family: "monospace"
                color: c.terminalAtlas ? PetalePanneaux.encre : c.encre
                width: Math.min(implicitWidth, 170) }
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Terminal.dureeTexte; font.weight: Font.DemiBold
                color: c.terminalAtlas ? PetalePanneaux.secondaire : c.encreSec; font.family: c.police; font.features: { "tnum": 1 } }
    }
    Fondu {
        id: terminalFini
        montre: c.mode === "terminal-fini"
        readonly property bool ok: Terminal.fini !== null && Terminal.fini.code === 0
        Ico { anchors.verticalCenter: parent.verticalCenter; nom: terminalFini.ok ? "check_circle" : "error"; taille: 17; color: terminalFini.ok ? c.vert : c.danger }
        Texte {
            anchors.verticalCenter: parent.verticalCenter; font.weight: Font.DemiBold; color: c.encre; font.family: c.police
            text: terminalFini.ok ? Reglages.t("Terminée", "Done") : Reglages.t("Échec (code " + (Terminal.fini ? Terminal.fini.code : 0) + ")", "Failed (exit " + (Terminal.fini ? Terminal.fini.code : 0) + ")")
        }
        Texte {
            anchors.verticalCenter: parent.verticalCenter; secondaire: true; color: c.encreSec; font.family: "monospace"; width: Math.min(implicitWidth, 170)
            text: Terminal.finiAffichee
        }
        Texte { anchors.verticalCenter: parent.verticalCenter; secondaire: true; color: c.encreSec; font.family: c.police; font.features: { "tnum": 1 }; text: Terminal.fini ? Etat.duree(Terminal.fini.duree) : "" }
    }

    // ── Résumé au réveil (Resume.qml) : soleil ou lune, puis météo, rendez-vous et mises à jour en court ──
    Fondu {
        id: resume
        objectName: "nc-resume-pill"
        montre: c.mode === "resume"
        Ico { anchors.verticalCenter: parent.verticalCenter; nom: Resume.soir ? "bedtime" : "wb_sunny"; taille: 18; color: Resume.soir ? c.accentClair : c.ambre }
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Resume.salut; font.weight: Font.DemiBold; color: c.encre; font.family: c.police }
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Resume.court; secondaire: true; width: Math.min(implicitWidth, 260); color: c.encreSec; font.family: c.police; font.features: { "tnum": 1 } }
    }

    // ── Mode jeu ──
    Fondu {
        id: jeu
        montre: c.mode === "jeu"
        Ico { anchors.verticalCenter: parent.verticalCenter; nom: "sports_esports"; taille: 19; color: Etat.jeu ? c.ambre : c.encreSec }
        Texte { anchors.verticalCenter: parent.verticalCenter; text: Etat.jeu ? Reglages.t("Mode jeu", "Game Mode") : Reglages.t("Mode jeu désactivé", "Game Mode Off"); font.weight: Font.DemiBold; color: c.encre; font.family: c.police }
    }
}
