// Tiroir Réseau natif du Centre de contrôle :
// carte d'état Wi-Fi / Ethernet, bascule radio, analyse des réseaux, connexion rapide avec mot de passe inline,
// accès VPN intégré et style adapté à l'archétype du thème actif.
import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: vue
    signal fermerPanneau()

    readonly property bool estBrut: Couleurs.styleBrut || Couleurs.styleTerminal
    readonly property bool estEditorial: Couleurs.styleEditorial
    readonly property bool petale: PetalePanneaux.actif
    readonly property color encre: petale ? PetalePanneaux.encre : Couleurs.texte
    readonly property color secondaire: petale ? PetalePanneaux.secondaireConnexion : Couleurs.texteSec
    readonly property color accent: petale ? PetalePanneaux.accent : Couleurs.accent
    readonly property color filet: petale ? PetalePanneaux.filet : Couleurs.bordureSubtile
    readonly property color erreur: PetalePanneaux.paletteEtendue ? PetalePanneaux.danger : (petale ? PetalePanneaux.accent : Couleurs.rouge)
    readonly property var s: Etat.sys
    readonly property bool masque: Partage.silence
    readonly property bool filaire: service && service.filaire || s.filaire === "1"
    readonly property bool wifiAllume: service && service.disponible ? service.allume : Etat.valeur("wifi", s.wifi) === "on"
    readonly property var reseaux: service && service.disponible ? service.reseaux
        : Etat.liste.filter(e => e.genre === "net").map(e => ({
            nom: e.champs[1], signal: Number(e.champs[2]) || 0, protege: e.champs[3] === "1",
            connecte: e.champs[0] === "1", connu: e.champs[4] === "1", objet: null
        }))
    readonly property var actif: reseaux.filter(e => e.connecte)
    readonly property var enregistres: reseaux.filter(e => !e.connecte && e.connu)
    readonly property var autres: reseaux.filter(e => !e.connecte && !e.connu)

    property var service: null
    property var cibleMdp: null
    property var cibleConnexion: null
    property var essaiLent: null       // annoncé en échec au bout de 35 s, encore suivi : une connexion lente efface le message
    property string message: ""
    readonly property bool scanEnCours: procScan.running

    Component.onCompleted: {
        // Le module est facultatif dans Quickshell, mais son API D-Bus transmet le PSK sans processus ni fichier.
        try {
            service = Qt.createQmlObject(`import QtQuick; import Quickshell.Networking
                QtObject {
                    readonly property bool disponible: Networking.backend === NetworkBackendType.NetworkManager
                    readonly property bool allume: Networking.wifiEnabled
                    readonly property bool filaire: Networking.devices.values.some(d => d.type === DeviceType.Wired && d.connected)
                    readonly property var reseaux: {
                        const parNom = new Map()
                        for (const d of Networking.devices.values) {
                            if (d.type !== DeviceType.Wifi) continue
                            for (const n of d.networks.values) {
                                if (!n.name) continue
                                const autre = parNom.get(n.name)
                                if (!autre || n.connected || (!autre.connected && n.signalStrength > autre.signalStrength))
                                    parNom.set(n.name, n)
                            }
                        }
                        return Array.from(parNom.values(), n => ({
                            nom: n.name, signal: Math.round(n.signalStrength * 100), connecte: n.connected, connu: n.known,
                            protege: n.security !== WifiSecurityType.Open && n.security !== WifiSecurityType.Owe, objet: n
                        })).sort((a, b) => b.signal - a.signal)
                    }
                    function psk(n) {
                        return n.security === WifiSecurityType.WpaPsk || n.security === WifiSecurityType.Wpa2Psk || n.security === WifiSecurityType.Sae
                    }
                    function redemanderSecret(raison) {
                        return raison === ConnectionFailReason.NoSecrets || raison === ConnectionFailReason.WifiClientDisconnected
                            || raison === ConnectionFailReason.WifiAuthTimeout
                    }
                    function basculer() { Networking.wifiEnabled = !Networking.wifiEnabled }
                }`, vue, "ControleReseauBackend")
        } catch (_) { Etat.lirePage() }
    }
    onVisibleChanged: if (!visible) annulerSaisie()
    onMasqueChanged: if (masque) { annulerSaisie(); message = "" }
    onWifiAllumeChanged: if (!wifiAllume) { annulerSaisie(); cibleConnexion = null; finConnexion.stop() }

    function nomVisible(n) { return masque ? Reglages.t("Réseau Wi-Fi", "Wi-Fi network") : n.nom }
    function ouvrirParametres() {
        Quickshell.execDetached(["sh", "-c", "nm-connection-editor || exec noctalia msg panel-open control-center network"])
        fermerPanneau()
    }
    function annulerSaisie() { if (champMdp) champMdp.clear(); cibleMdp = null }
    function demanderMdp(n) {
        cibleMdp = n
        champMdp.clear()
        champMdp.forceActiveFocus()
    }
    function iconeSignal(n) { return n >= 67 ? "wifi" : (n >= 34 ? "wifi_2_bar" : "wifi_1_bar") }
    function connecter(n) {
        if (n.connecte || cibleConnexion || masque) return
        annulerSaisie()
        message = ""
        if (!n.objet) {
            if (n.protege && !n.connu) {
                message = Reglages.t("Utilisez les paramètres réseau avancés pour saisir la clé.", "Use advanced network settings to enter the password.")
            } else {
                Etat.faire(["nmcli", "--wait", "25", "device", "wifi", "connect", n.nom])
            }
        } else if (!n.connu && n.protege) {
            if (service.psk(n.objet)) demanderMdp(n.objet)
            else message = Reglages.t("Ce réseau nécessite les paramètres réseau avancés.", "This network requires advanced network settings.")
        } else {
            cibleConnexion = n.objet
            finConnexion.restart()
            n.objet.connect()
        }
    }
    function envoyerMotDePasse() {
        const n = cibleMdp
        if (!n || !champMdp.text || cibleConnexion || masque) return
        const mdp = champMdp.text
        cibleConnexion = n
        message = ""
        finConnexion.restart()
        annulerSaisie()
        n.connectWithPsk(mdp)
    }
    function echecConnexion() {
        message = Reglages.t("Connexion impossible : vérifiez la clé et le signal.", "Couldn't connect: check the password and signal.")
    }
    Connections {
        id: suivi
        target: vue.cibleConnexion || vue.essaiLent
        function onConnectedChanged() {
            if (suivi.target && suivi.target.connected) {
                finConnexion.stop()
                vue.message = ""
                vue.cibleConnexion = null
                vue.essaiLent = null
                Etat.lire()
            }
        }
        function onConnectionFailed(raison) {
            const n = suivi.target
            finConnexion.stop()
            vue.cibleConnexion = null
            vue.essaiLent = null
            vue.echecConnexion()
            if (n && !vue.masque && vue.service.redemanderSecret(raison) && vue.service.psk(n)) vue.demanderMdp(n)
        }
    }
    Timer {
        id: finConnexion; interval: 35000
        onTriggered: {
            vue.essaiLent = vue.cibleConnexion
            vue.cibleConnexion = null
            vue.echecConnexion()
        }
    }
    Process {
        id: procScan
        command: ["nmcli", "--wait", "10", "device", "wifi", "rescan"]
        onExited: code => {
            Etat.lirePage()
            if (code !== 0) vue.message = Reglages.t("L’analyse Wi-Fi a échoué.", "Wi-Fi scan failed.")
        }
    }

    component TitreSection: Texte {
        width: parent ? parent.width : 300
        font.family: PetalePanneaux.paletteEtendue ? PetalePanneaux.titre : (vue.petale ? PetalePanneaux.corps : Couleurs.police)
        font.pixelSize: vue.petale ? 12 : (vue.estBrut ? 9 : 11)
        font.weight: Font.Bold
        font.letterSpacing: vue.petale ? 0 : (vue.estBrut ? 1.0 : 0.4)
        color: vue.petale ? vue.encre : Couleurs.texteSec
        topPadding: 4; bottomPadding: 2
    }

    component LigneReseau: Rectangle {
        id: row
        required property var modelData
        readonly property bool estActif: modelData.connecte
        width: parent ? parent.width : 300
        height: 44
        radius: PetalePanneaux.angulaire ? (estActif ? 2 : 0) : vue.petale && !estActif ? 0 : Couleurs.rayon(Couleurs.rayonBouton, width, height)
        color: vue.petale ? (estActif || zr.contientPointeur ? PetalePanneaux.fondDoux : "transparent")
               : (estActif ? (vue.estBrut ? Couleurs.accent : Couleurs.accentDoux)
               : (zr.contientPointeur ? Couleurs.carteSurvol : (vue.estEditorial ? "transparent" : Couleurs.surfaceDouce)))
        border.width: vue.petale ? (estActif ? 1 : 0) : ((vue.estBrut || vue.estEditorial || estActif) ? 1 : 0)
        border.color: estActif && !vue.petale ? Couleurs.accent : vue.filet

        readonly property bool plein: estActif && !PetalePanneaux.angulaire && vue.estBrut
        readonly property bool enCours: !!modelData.objet && (vue.cibleConnexion === modelData.objet || modelData.objet.stateChanging)

        Rectangle {
            visible: vue.petale && !row.estActif
            width: parent.width; height: 1; color: vue.filet
        }

        Ico {
            x: 12; anchors.verticalCenter: parent.verticalCenter
            nom: vue.iconeSignal(row.modelData.signal); taille: 17
            color: row.plein ? Couleurs.surAccent : (row.estActif ? vue.accent : vue.secondaire)
        }
        Column {
            x: 38; width: Math.max(0, actions.x - x - 6); anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            Texte {
                width: parent.width
                text: vue.nomVisible(row.modelData)
                font.pixelSize: vue.petale ? 13 : 12; font.weight: row.estActif ? Font.DemiBold : Font.Medium
                font.family: vue.petale ? PetalePanneaux.corps : Couleurs.police
                color: row.plein ? Couleurs.surAccent : vue.encre
            }
            Texte {
                width: parent.width
                text: (row.enCours ? Reglages.t("Connexion…", "Connecting…")
                    : row.estActif ? Reglages.t("Connecté", "Connected")
                    : row.modelData.connu ? Reglages.t("Enregistré", "Saved")
                    : vue.petale ? (row.modelData.protege ? Reglages.t("Sécurisé", "Secured") : Reglages.t("Ouvert", "Open")) : "") +
                    (vue.petale || row.enCours || row.estActif || row.modelData.connu ? " · " : "") + row.modelData.signal + "%"
                font.family: vue.petale ? PetalePanneaux.corps : Couleurs.police
                font.pixelSize: vue.petale ? 12 : 10
                color: row.plein ? Qt.alpha(Couleurs.surAccent, 0.85) : vue.secondaire
            }
        }
        Row {
            id: actions
            z: 1
            anchors.right: parent.right; anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            Ico {
                visible: row.modelData.protege && !row.estActif
                anchors.verticalCenter: parent.verticalCenter
                nom: "lock"; taille: 13
                color: vue.secondaire
            }
            Rectangle {
                visible: row.estActif
                width: 24; height: 24
                radius: PetalePanneaux.angulaire ? 2 : Couleurs.rayon(vue.estBrut ? 2 : 12, width, height)
                color: zDisc.contientPointeur ? Qt.alpha(vue.erreur, 0.22) : "transparent"
                Ico {
                    anchors.centerIn: parent
                    nom: zDisc.contientPointeur ? "link_off" : "check"
                    taille: 15
                    color: zDisc.contientPointeur ? vue.erreur : (row.plein ? Couleurs.surAccent : vue.accent)
                }
                ControleAction {
                    id: zDisc; anchors.fill: parent
                    enabled: !row.enCours && !!row.modelData.objet
                    text: Reglages.t("Déconnecter ", "Disconnect ") + vue.nomVisible(row.modelData)
                    onClicked: row.modelData.objet.disconnect()
                }
            }
            Rectangle {
                visible: row.modelData.connu && !!row.modelData.objet && !vue.masque
                width: 24; height: 24
                radius: PetalePanneaux.angulaire ? 2 : Couleurs.rayon(Couleurs.rayonBouton, width, height)
                color: oublier.contientPointeur ? Qt.alpha(vue.erreur, 0.18) : "transparent"
                Ico {
                    anchors.centerIn: parent; nom: "delete"; taille: 14
                    color: oublier.contientPointeur ? vue.erreur : (row.plein ? Couleurs.surAccent : vue.secondaire)
                }
                ControleAction {
                    id: oublier; anchors.fill: parent
                    enabled: !row.enCours
                    text: Reglages.t("Oublier ", "Forget ") + vue.nomVisible(row.modelData)
                    onClicked: row.modelData.objet.forget()
                }
            }
        }
        ControleAction {
            id: zr; anchors.fill: parent
            enabled: !row.estActif && !row.enCours && !vue.cibleConnexion && !vue.masque
            text: Reglages.t("Connecter à ", "Connect to ") + vue.nomVisible(row.modelData)
            onClicked: vue.connecter(row.modelData)
        }
    }

    Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: col.implicitHeight + 6
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            width: parent.width
            spacing: 8

            // ── En-tête radio Wi-Fi + Scan ──
            Rectangle {
                objectName: "nc-controle-reseau-radio"
                width: parent.width; height: vue.petale ? 58 : 50
                radius: PetalePanneaux.angulaire ? 2 : vue.petale ? Math.min(15, width / 2) : Couleurs.rayon(Couleurs.rayonBloc, width, height)
                color: vue.petale ? (vue.wifiAllume || vue.filaire ? PetalePanneaux.rose : PetalePanneaux.fondDoux)
                                  : (vue.estEditorial ? "transparent" : Couleurs.surfaceDouce)
                border.width: 1; border.color: vue.filet

                Row {
                    x: 12; width: radioActions.x - x - 8; anchors.verticalCenter: parent.verticalCenter; spacing: 10
                    Rectangle {
                        width: 30; height: 30
                        radius: PetalePanneaux.angulaire ? 2 : Couleurs.rayon(vue.estBrut ? 2 : 15, width, height)
                        color: vue.wifiAllume || (vue.petale && vue.filaire) ? vue.accent : (vue.petale ? PetalePanneaux.papier : Qt.alpha(Couleurs.voile, 0.08))
                        Ico {
                            anchors.centerIn: parent; nom: vue.filaire ? "lan" : (vue.wifiAllume ? "wifi" : "wifi_off"); taille: 16
                            color: vue.petale ? (vue.wifiAllume || vue.filaire ? PetalePanneaux.papier : vue.secondaire)
                                              : (vue.wifiAllume ? Couleurs.surAccent : Couleurs.texteSec)
                        }
                    }
                    Column {
                        width: parent.width - 40; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                        Texte {
                            width: parent.width
                            text: vue.filaire ? Reglages.t("Ethernet connecté", "Ethernet connected")
                                : vue.petale && vue.wifiAllume && vue.actif.length ? vue.nomVisible(vue.actif[0]) : "Wi-Fi"
                            color: vue.encre; font.family: vue.petale ? PetalePanneaux.corps : Couleurs.police
                            font.pixelSize: vue.petale ? 14 : 13; font.weight: Font.DemiBold
                        }
                        Texte {
                            objectName: "nc-controle-reseau-statut"
                            width: parent.width
                            text: vue.petale && !vue.filaire && vue.wifiAllume && vue.actif.length
                                ? (vue.actif[0].protege ? Reglages.t("Connecté · Réseau sécurisé", "Connected · Secured network") : Reglages.t("Connecté · Réseau ouvert", "Connected · Open network"))
                                : (vue.wifiAllume ? (vue.actif.length ? vue.nomVisible(vue.actif[0]) : Reglages.t("Wi-Fi activé", "Wi-Fi enabled")) : Reglages.t("Wi-Fi désactivé", "Wi-Fi disabled"))
                            color: vue.secondaire; font.family: vue.petale ? PetalePanneaux.corps : Couleurs.police
                            font.pixelSize: vue.petale ? 12 : 10
                        }
                    }
                }

                Row {
                    id: radioActions
                    anchors.right: parent.right; anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter; spacing: 8

                    Rectangle {
                        visible: vue.wifiAllume
                        width: 28; height: 28
                        radius: PetalePanneaux.angulaire ? 2 : Couleurs.rayon(vue.estBrut ? 2 : 14, width, height)
                        color: zScan.contientPointeur ? (vue.petale ? PetalePanneaux.papier : Couleurs.accentDoux) : "transparent"
                        Ico { anchors.centerIn: parent; nom: "refresh"; taille: 16; color: vue.petale || vue.scanEnCours ? vue.accent : vue.secondaire }
                        ControleAction {
                            id: zScan; anchors.fill: parent
                            enabled: !procScan.running
                            text: Reglages.t("Rechercher des réseaux Wi-Fi", "Scan for Wi-Fi networks")
                            onClicked: { vue.message = ""; procScan.running = true }
                        }
                    }

                    // Interrupteur Wi-Fi
                    Rectangle {
                        width: 40; height: 22
                        radius: PetalePanneaux.angulaire ? 2 : Couleurs.rayon(vue.estBrut ? 2 : 11, width, height)
                        color: vue.wifiAllume ? vue.accent : (vue.petale ? PetalePanneaux.papier : Couleurs.gris3)
                        border.width: vue.petale && !vue.wifiAllume ? 1 : 0
                        border.color: vue.secondaire
                        Behavior on color { enabled: !Reglages.sobre; ColorAnimation { duration: 120 } }
                        Rectangle {
                            x: vue.wifiAllume ? parent.width - width - 3 : 3
                            anchors.verticalCenter: parent.verticalCenter
                            width: 16; height: 16
                            radius: PetalePanneaux.angulaire ? 2 : Couleurs.rayon(vue.estBrut ? 1 : 8, width, height)
                            color: vue.petale ? (vue.wifiAllume ? PetalePanneaux.papier : vue.secondaire)
                                              : (vue.wifiAllume ? Couleurs.surAccent : Couleurs.texte)
                            Behavior on x { enabled: !Reglages.sobre; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        }
                        ControleAction {
                            anchors.fill: parent
                            text: vue.wifiAllume ? Reglages.t("Désactiver le Wi-Fi", "Turn Wi-Fi off") : Reglages.t("Activer le Wi-Fi", "Turn Wi-Fi on")
                            onClicked: {
                                if (vue.service && vue.service.disponible) vue.service.basculer()
                                else Etat.inverser("wifi", ["noctalia", "msg", "wifi-toggle"])
                            }
                        }
                    }
                }
            }

            // ── Bannière VPN rapide ──
            Rectangle {
                width: parent.width; height: 40
                radius: PetalePanneaux.angulaire ? 2 : Couleurs.rayon(Couleurs.rayonBouton, width, height)
                color: vue.petale ? (VpnEtat.actif || zVpn.contientPointeur ? PetalePanneaux.rose : PetalePanneaux.fondDoux)
                                  : (VpnEtat.actif ? Qt.alpha(Couleurs.vert, 0.14) : (zVpn.contientPointeur ? Couleurs.carteSurvol : Couleurs.surfaceDouce))
                border.width: 1; border.color: VpnEtat.actif && !vue.petale ? Qt.alpha(Couleurs.vert, 0.45) : vue.filet

                Row {
                    x: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                    Ico { anchors.verticalCenter: parent.verticalCenter; nom: "shield_lock"; taille: 16; color: VpnEtat.actif ? (vue.petale ? vue.accent : Couleurs.vert) : vue.secondaire }
                    Texte {
                        anchors.verticalCenter: parent.verticalCenter
                        text: VpnEtat.actif ? ("VPN · " + (!vue.masque && VpnEtat.libelle ? VpnEtat.libelle : Reglages.t("Actif", "Connected"))) : Reglages.t("VPN · Ouvrir les tunnels", "VPN · Manage tunnels")
                        font.pixelSize: 12; font.weight: Font.Medium
                        color: VpnEtat.actif && !vue.petale ? Couleurs.vert : vue.encre
                        font.family: vue.petale ? PetalePanneaux.corps : Couleurs.police
                    }
                }
                Ico { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; nom: "chevron_right"; taille: 16; color: vue.secondaire }
                ControleAction {
                    id: zVpn; anchors.fill: parent
                    text: Reglages.t("Gérer les tunnels VPN", "Manage VPN tunnels")
                    onClicked: { VpnEtat.demanderPanneau(); vue.fermerPanneau() }
                }
            }

            Texte {
                visible: vue.message !== ""
                width: parent.width; wrapMode: Text.Wrap; font.pixelSize: vue.petale ? 12 : 11
                color: vue.petale ? vue.erreur : Couleurs.orange
                text: vue.message
            }

            // ── Champ mot de passe inline (si réseau sécurisé sélectionné) ──
            Rectangle {
                visible: !!vue.cibleMdp
                width: parent.width; height: 74
                radius: PetalePanneaux.angulaire ? 2 : Couleurs.rayon(Couleurs.rayonBloc, width, height)
                color: vue.petale ? PetalePanneaux.fondDoux : Couleurs.accentDoux
                border.width: 1; border.color: vue.accent

                Column {
                    anchors.fill: parent; anchors.margins: 10; spacing: 6
                    Row {
                        width: parent.width; spacing: 6
                        Texte {
                            text: vue.cibleMdp ? Reglages.t("Mot de passe pour ", "Password for ") + vue.cibleMdp.name : ""
                            font.pixelSize: 11; font.weight: Font.DemiBold; width: parent.width - 24
                            color: vue.encre
                            font.family: vue.petale ? PetalePanneaux.corps : Couleurs.police
                        }
                        Item {
                            width: 18; height: 18
                            Ico { anchors.centerIn: parent; nom: "close"; taille: 14; color: vue.secondaire }
                            ControleAction {
                                anchors.fill: parent
                                text: Reglages.t("Annuler la saisie", "Cancel password entry")
                                onClicked: vue.annulerSaisie()
                            }
                        }
                    }
                    Row {
                        width: parent.width; spacing: 6
                        Rectangle {
                            width: parent.width - 74; height: 30
                            radius: PetalePanneaux.angulaire ? 2 : Couleurs.rayon(Couleurs.rayonBouton, width, height)
                            color: vue.petale ? PetalePanneaux.papier : Couleurs.fond
                            border.width: 1; border.color: vue.petale ? (champMdp.activeFocus ? vue.accent : vue.secondaire) : Couleurs.accentBord
                            TextInput {
                                id: champMdp
                                objectName: "nc-controle-mot-de-passe"
                                anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                                verticalAlignment: TextInput.AlignVCenter
                                echoMode: TextInput.Password
                                inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                                activeFocusOnTab: visible
                                Accessible.name: Reglages.t("Mot de passe Wi-Fi", "Wi-Fi password")
                                color: vue.encre; font.family: vue.petale ? PetalePanneaux.corps : Couleurs.police; font.pixelSize: 12
                                Binding {
                                    when: PetalePanneaux.paletteEtendue
                                    champMdp.selectionColor: vue.accent
                                    champMdp.selectedTextColor: PetalePanneaux.papier
                                }
                                onAccepted: vue.envoyerMotDePasse()
                                Keys.onEscapePressed: { vue.annulerSaisie(); zAv.forceActiveFocus() }
                            }
                        }
                        Rectangle {
                            width: 68; height: 30
                            radius: PetalePanneaux.angulaire ? 2 : Couleurs.rayon(Couleurs.rayonBouton, width, height)
                            color: vue.accent
                            Texte {
                                anchors.centerIn: parent; text: Reglages.t("Joindre", "Join")
                                font.family: vue.petale ? PetalePanneaux.corps : Couleurs.police
                                font.pixelSize: 11; font.weight: Font.DemiBold
                                color: vue.petale ? PetalePanneaux.papier : Couleurs.surAccent
                            }
                            ControleAction {
                                anchors.fill: parent; enabled: champMdp.text !== ""
                                text: Reglages.t("Joindre", "Join")
                                onClicked: vue.envoyerMotDePasse()
                            }
                        }
                    }
                }
            }

            // ── Réseau actif ──
            TitreSection { visible: vue.wifiAllume && vue.actif.length > 0; text: Reglages.t("RÉSEAU ACTUEL", "CURRENT NETWORK") }
            Repeater {
                model: vue.wifiAllume ? vue.actif : []
                LigneReseau {}
            }

            // ── Réseaux enregistrés ──
            TitreSection { visible: vue.wifiAllume && vue.enregistres.length > 0; text: Reglages.t("ENREGISTRÉS", "SAVED") }
            Repeater {
                model: vue.wifiAllume ? vue.enregistres : []
                LigneReseau {}
            }

            // ── Réseaux disponibles ──
            TitreSection {
                visible: vue.wifiAllume && vue.autres.length > 0
                text: vue.petale ? Reglages.t("Réseaux disponibles", "Available networks") : Reglages.t("DISPONIBLES", "AVAILABLE")
            }
            Repeater {
                model: vue.wifiAllume ? vue.autres : []
                LigneReseau {}
            }

            Texte {
                visible: vue.wifiAllume && vue.reseaux.length === 0
                width: parent.width; topPadding: 8; bottomPadding: 8
                horizontalAlignment: Text.AlignHCenter; color: vue.secondaire; font.pixelSize: 12
                font.family: vue.petale ? PetalePanneaux.corps : Couleurs.police
                text: vue.scanEnCours ? Reglages.t("Recherche des réseaux…", "Scanning networks…") : Reglages.t("Aucun réseau Wi-Fi détecté.", "No Wi-Fi networks found.")
            }

            // ── Lien paramètres réseau avancés ──
            Rectangle {
                width: parent.width; height: 34
                radius: PetalePanneaux.angulaire ? 2 : Couleurs.rayon(Couleurs.rayonBouton, width, height)
                color: zAv.contientPointeur ? (vue.petale ? PetalePanneaux.rose : Couleurs.accentDoux) : "transparent"
                Texte {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.horizontalCenter: vue.petale ? undefined : parent.horizontalCenter
                    anchors.left: vue.petale ? parent.left : undefined
                    anchors.leftMargin: 8
                    text: vue.petale ? Reglages.t("Gérer les réseaux…", "Manage networks…") : Reglages.t("Paramètres réseau avancés…", "Advanced network settings…")
                    font.family: vue.petale ? PetalePanneaux.corps : Couleurs.police
                    font.pixelSize: vue.petale ? 12 : 11; font.weight: Font.Medium
                    color: vue.accent
                }
                ControleAction {
                    id: zAv; anchors.fill: parent
                    text: Reglages.t("Paramètres réseau avancés", "Advanced network settings")
                    onClicked: vue.ouvrirParametres()
                }
            }
        }
    }
}
