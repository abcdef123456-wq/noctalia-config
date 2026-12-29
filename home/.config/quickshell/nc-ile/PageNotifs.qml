// Page « Notifications » de l'île : l'historique en cartes, comme le centre de notifications de l'iPhone, groupé par
// appli (compteur, groupe repliable d'un clic sur son titre). Filtres Toutes / Non lues / Urgentes, recherche (titre,
// texte, appli). Clic sur une carte : action de l'appli ; croix (au survol) ou clic droit : la retirer ; sur une carte :
// marquer lue, reporter (15 min, 1 h, demain), masquer l'appli (1 h, toujours), réponse rapide si l'appli le permet ;
// « Tout marquer comme lu », « Tout effacer ». Clavier : ↑ ↓ choisir, Entrée ouvrir, Suppr retirer, / chercher, Échap.
// En tête, les mises à jour du système (nc-paquets : ~/.cache/nc/paquets.json) : combien attendent, les importantes,
// quand la dernière vérification a eu lieu ; « Chercher » vérifie tout de suite (le résultat arrive aussi en
// notification), « Mettre à jour » ouvre le terminal de mise à jour.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets

Item {
    id: p
    property string recherche: ""
    property string filtre: "toutes"          // toutes, nonlues, urgentes
    property var replies: ({})               // appli repliée
    property var menus: ({})                 // id -> "reporter" | "masquer" | "repondre"
    property int choix: -1
    readonly property var filtrees: Notifs.liste.filter(x => Notifs.correspond(x, recherche, filtre))
    readonly property var groupes: Notifs.groupes(filtrees)
    // Les cartes visibles, dans l'ordre (groupe replié : seulement la plus récente)
    readonly property var visibles: groupes.reduce((l, g) => l.concat(replies[g.cle] ? [g.notifs[0]] : g.notifs), [])
    function defiler(dy) { return defil.defiler(dy) }
    function replier(cle) { var r = Object.assign({}, replies); if (r[cle]) delete r[cle]; else r[cle] = true; replies = r; choix = -1 }
    function menu(x, nom) { var m = Object.assign({}, menus); if (m[x.id] === nom) delete m[x.id]; else m[x.id] = nom; menus = m }
    onVisibleChanged: { if (visible) { choix = -1; forceActiveFocus(); iaPrete.verifier() } }
    onVisiblesChanged: if (choix >= visibles.length) choix = visibles.length - 1

    Keys.onPressed: e => {
        if (e.key === Qt.Key_Down && visibles.length) { choix = Math.min(visibles.length - 1, choix + 1); e.accepted = true }
        else if (e.key === Qt.Key_Up && visibles.length) { choix = Math.max(0, choix - 1); e.accepted = true }
        else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && choix >= 0 && choix < visibles.length) { Notifs.ouvrir(visibles[choix]); Etat.fermer(); e.accepted = true }
        else if (e.key === Qt.Key_Delete && choix >= 0 && choix < visibles.length) { Notifs.fermer(visibles[choix]); e.accepted = true }
        else if (e.key === Qt.Key_Escape && (recherche !== "" || champ.activeFocus)) { recherche = ""; champ.text = ""; p.forceActiveFocus(); e.accepted = true }
        else if (e.key === Qt.Key_Slash || (e.key === Qt.Key_F && (e.modifiers & Qt.ControlModifier))) { champ.forceActiveFocus(); e.accepted = true }
    }

    // Connexion internet (NetworkManager, suivie sans rien lancer) : hors ligne, l'IA disparaît et revient toute seule.
    // Inconnue (pas de NetworkManager) : considérée comme là.
    readonly property bool enLigne: Connexion.enLigne
    // Résumé par l'IA du bureau (nc-ia), seulement sur demande : le texte des notifications passe par l'entrée standard.
    // Ce texte vient de n'importe qui : toujours --sans-outils (jamais JARVIS ni un moteur avec outils ; l'usage texte de
    // nc-ia l'impose de toute façon) et --local (l'IA de ce PC si elle répond) ; nc-ia l'annonce comme une donnée.
    // IA sur une notification (NotifIA.qml, réglage NOTIFS_IA) : prête ou non, et la carte dont l'appel est en cours (un seul à la fois)
    property string iaOccupee: ""
    IaPrete { id: iaPrete }
    property string resumeIA: ""
    property string resumeQui: ""
    property string resumeErreur: ""        // nc-ia a refusé ou n'a rien répondu : dit dans la carte, jamais un échec muet
    function texteNotifs() {
        return Notifs.liste.slice(0, 40).map(x => (x.appName || x.app || "?") + " : " + (x.summary || "")
            + (x.body ? " — " + String(x.body).replace(/<[^>]+>/g, "").slice(0, 400) : "")).join("\n")
    }
    function resumer() {
        if (resumeur.running) return
        resumeIA = ""; resumeQui = ""; resumeErreur = ""
        resumeur.stdinEnabled = true; resumeur.running = true
    }
    Process {
        id: resumeur
        command: [Quickshell.env("HOME") + "/.local/bin/nc-ia", "texte", "notifications", "--stdin", "--flux", "--sans-outils", "--local"]
        onStarted: { write(p.texteNotifs()); stdinEnabled = false }
        stdout: SplitParser {
            onRead: l => { try { let d = JSON.parse(l); if (d.ia) p.resumeQui = d.ia; p.resumeIA += d.t || "" } catch (e) {} }
        }
        // La première ligne d'erreur de nc-ia (« Choisis une IA sans outils… », « Ollama n'est pas disponible »), en texte brut.
        // Elle remplace le message générique d'onExited : l'ordre entre la fin du flux et la sortie n'est pas garanti
        stderr: StdioCollector {
            onStreamFinished: if (p.resumeIA === "" && text.trim() !== "") p.resumeErreur = text.trim().split("\n")[0].slice(0, 200)
        }
        onExited: if (p.resumeIA.trim() === "" && p.resumeErreur === "") p.resumeErreur = Reglages.t("Pas de réponse de l'IA.", "No answer from the AI.")
    }

    Item {
        id: tete
        width: parent.width; height: 34
        // Police large ou majuscules (matrice, brutaliste…) : le titre rétrécit au lieu de passer sous les boutons
        Texte { objectName: "nc-notifs-titre"; width: parent.width - actionsTete.width - 8; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 12
                anchors.verticalCenter: parent.verticalCenter; leftPadding: 4; text: "Notifications" + (Notifs.nonLues ? "  ·  " + Notifs.nonLues : ""); font.pixelSize: 20; font.weight: Font.Bold }
        Row {
            id: actionsTete
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 12
            Texte {
                objectName: "nc-notifs-resumer"
                visible: Notifs.liste.length >= 2 && !Reglages.iaCoupee && p.enLigne && Reglages.val("IA_TEXTE", "oui") !== "non"
                text: resumeur.running ? Reglages.t("Résumé…", "Summarizing…") : Reglages.t("Résumer", "Summarize")
                color: zr.containsMouse ? Couleurs.accentClair : Couleurs.accent
                MouseArea { id: zr; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; onClicked: p.resumer() }
                Accessible.role: Accessible.Button
                Accessible.name: Reglages.t("Résumer les notifications avec l'IA", "Summarize notifications with AI")
            }
            Texte {
                objectName: "nc-notifs-tout-lu"
                visible: Notifs.nonLues > 0
                text: Reglages.t("Tout lu", "Read all"); color: zl.containsMouse ? Couleurs.accentClair : Couleurs.accent
                MouseArea { id: zl; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; onClicked: Notifs.toutLire() }
                Accessible.role: Accessible.Button
                Accessible.name: Reglages.t("Tout marquer comme lu", "Mark all as read")
            }
            Texte {
                objectName: "nc-notifs-tout-effacer"
                visible: Notifs.liste.length > 0
                text: Reglages.t("Tout effacer", "Clear All"); color: ze.containsMouse ? Couleurs.accentClair : Couleurs.accent
                MouseArea { id: ze; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; onClicked: Notifs.toutEffacer() }
                Accessible.role: Accessible.Button
                Accessible.name: Reglages.t("Tout effacer", "Clear all")
            }
        }
    }

    // Filtres, recherche, applis masquées
    Column {
        id: outils
        anchors.top: tete.bottom; anchors.topMargin: 8
        width: parent.width; spacing: 6
        visible: Notifs.liste.length > 0 || Notifs.applisMasquees.length > 0 || recherche !== ""
        Item {
            width: parent.width; height: 30
            Row {
                id: filtres
                anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                Repeater {
                    model: [{ id: "toutes", nom: Reglages.t("Toutes", "All") }, { id: "nonlues", nom: Reglages.t("Non lues", "Unread") }, { id: "urgentes", nom: Reglages.t("Urgentes", "Urgent") }]
                    Rectangle {
                        id: pf
                        required property var modelData
                        objectName: "nc-notifs-filtre-" + modelData.id
                        width: lf.implicitWidth + 18; height: 26; radius: Couleurs.rayon(13, width, height)
                        color: p.filtre === modelData.id ? Couleurs.accent : (zf.containsMouse ? Couleurs.gris3 : Couleurs.gris2)
                        Texte { id: lf; anchors.centerIn: parent; text: pf.modelData.nom; font.pixelSize: 12; font.weight: Font.DemiBold; color: p.filtre === pf.modelData.id ? Couleurs.surAccent : Couleurs.texte }
                        MouseArea { id: zf; anchors.fill: parent; hoverEnabled: true; onClicked: { p.filtre = pf.modelData.id; p.choix = -1 } }
                        Accessible.role: Accessible.Button
                        Accessible.name: pf.modelData.nom
                    }
                }
            }
            Rectangle {
                anchors.left: filtres.right; anchors.leftMargin: 8; anchors.right: parent.right; height: 30; radius: Couleurs.rayon(15, width, height)
                color: Couleurs.gris2; border.width: 1; border.color: champ.activeFocus ? Couleurs.accent : "transparent"
                Ico { x: 9; anchors.verticalCenter: parent.verticalCenter; nom: "search"; taille: 15; color: Couleurs.texteSec }
                TextInput {
                    id: champ
                    objectName: "nc-notifs-recherche"
                    anchors.left: parent.left; anchors.leftMargin: 28; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                    color: Couleurs.texte; font.pixelSize: 13; clip: true; selectByMouse: true
                    onTextChanged: { p.recherche = text; p.choix = -1 }
                    Keys.onPressed: e => { if (e.key === Qt.Key_Down || e.key === Qt.Key_Up || e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Escape) e.accepted = false }
                    Keys.forwardTo: [p]
                    Texte { anchors.fill: parent; visible: !champ.text && !champ.activeFocus; text: Reglages.t("Rechercher", "Search"); secondaire: true; font.pixelSize: 13; verticalAlignment: Text.AlignVCenter }
                }
            }
        }
        Flow {
            width: parent.width; spacing: 6
            visible: Notifs.applisMasquees.length > 0
            Texte { text: Reglages.t("Masquées :", "Hidden:"); secondaire: true; font.pixelSize: 12; height: 26; verticalAlignment: Text.AlignVCenter }
            Repeater {
                model: Notifs.applisMasquees
                Rectangle {
                    id: pm
                    required property string modelData
                    objectName: "nc-notifs-masquee-" + modelData
                    width: lm.implicitWidth + 36; height: 26; radius: Couleurs.rayon(13, width, height); color: zm.containsMouse ? Couleurs.gris3 : Couleurs.gris2
                    Texte { id: lm; x: 10; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 12
                            text: pm.modelData + (Notifs.masques[pm.modelData] < 0 ? "" : " · " + Qt.formatTime(new Date(Notifs.masques[pm.modelData]), "hh:mm")) }
                    Ico { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; nom: "close"; taille: 13; color: Couleurs.texteSec }
                    MouseArea { id: zm; anchors.fill: parent; hoverEnabled: true; onClicked: Notifs.demasquerAppli(pm.modelData) }
                    Accessible.role: Accessible.Button
                    Accessible.name: Reglages.t("Montrer de nouveau ", "Show again ") + pm.modelData
                }
            }
        }
    }

    Defilement {
        id: defil
        anchors.top: outils.visible ? outils.bottom : tete.bottom; anchors.topMargin: 10; anchors.bottom: parent.bottom
        width: parent.width
        contentHeight: liste.implicitHeight

        Column {
            id: liste
            width: p.width; spacing: 8
            readonly property real voulue: 34 + (outils.visible ? outils.height + 8 : 0) + 10 + implicitHeight
            onVoulueChanged: Etat.annoncerHauteur("notifications", voulue)
            Component.onCompleted: Etat.annoncerHauteur("notifications", voulue)

            // ── Écran partagé (Partage.qml) : les bulles sont retenues ; l'appli qui lit l'écran (son nom seulement) est
            //    nommée, pour arrêter le partage chez elle (Discord garde parfois la capture après la fin du stream) ──
            Rectangle {
                id: carteAppli
                objectName: "nc-notifs-partage"
                visible: Partage.silence
                readonly property string appli: capture.item ? capture.item.appli : ""
                width: parent.width; height: visible ? (appli !== "" ? 74 : 56) : 0; radius: Couleurs.rayon(16, width, height); color: Couleurs.carte
                Loader { id: capture; active: Partage.silence; source: "PartageCapture.qml" }
                Rectangle { id: pointPartage; x: 18; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 10; radius: 5; color: Couleurs.accentClair }
                Column {
                    anchors.left: pointPartage.right; anchors.leftMargin: 14; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                    Texte { width: parent.width; text: Reglages.t("Ton écran est partagé", "Your screen is being shared"); font.weight: Font.DemiBold; font.pixelSize: 13; elide: Text.ElideRight }
                    Texte { width: parent.width; secondaire: true; font.pixelSize: 11; elide: Text.ElideRight
                            text: Reglages.t("Les notifications restent ici, sans bulle, jusqu'à la fin du partage.", "Notifications stay here, without a banner, until sharing ends.") }
                    Texte { objectName: "nc-notifs-partage-appli"; visible: carteAppli.appli !== ""; width: parent.width; secondaire: true
                            font.pixelSize: 11; elide: Text.ElideRight
                            text: Reglages.t(carteAppli.appli + " lit encore l'écran : arrête le partage dans l'appli.",
                                             carteAppli.appli + " is still reading the screen: stop sharing in the app.") }
                }
            }

            // ── Mode jeu ou projection (Ne pas déranger automatique, Partage.qml) : même chose, sans le point du partage ──
            Rectangle {
                objectName: "nc-notifs-npd-auto"
                visible: Partage.auto && !Partage.silence
                width: parent.width; height: visible ? 56 : 0; radius: Couleurs.rayon(16, width, height); color: Couleurs.carte
                Ico { id: iconeNpd; x: 14; anchors.verticalCenter: parent.verticalCenter; nom: Partage.jeuAuto ? "sports_esports" : "cast"; taille: 20; color: Couleurs.accentClair }
                Column {
                    anchors.left: iconeNpd.right; anchors.leftMargin: 12; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                    Texte { width: parent.width; text: Partage.jeuAuto ? Reglages.t("Mode jeu : pas de bannières", "Game Mode: no banners") : Reglages.t("Projection : pas de bannières", "Projection: no banners")
                            font.weight: Font.DemiBold; font.pixelSize: 13; elide: Text.ElideRight }
                    Texte { width: parent.width; secondaire: true; font.pixelSize: 11; elide: Text.ElideRight
                            text: Reglages.t("Les notifications restent ici ; un groupe te dira combien sont arrivées.", "Notifications stay here; one summary will tell you how many arrived.") }
                }
            }

            // ── Résumé par l'IA ──
            Rectangle {
                objectName: "nc-notifs-resume"
                visible: p.resumeIA !== "" || p.resumeErreur !== "" || resumeur.running
                width: parent.width; height: visible ? colResume.implicitHeight + 24 : 0; radius: Couleurs.rayon(16, width, height); color: Couleurs.carte
                Column {
                    id: colResume
                    x: 14; y: 12; width: parent.width - 28 - 24; spacing: 4
                    Texte { secondaire: true; font.pixelSize: 12
                            text: resumeur.running && p.resumeIA === "" ? (p.resumeQui || Reglages.t("L'IA", "The AI")) + Reglages.t(" résume…", " is summarizing…")
                                  : p.resumeErreur !== "" && p.resumeIA === "" ? Reglages.t("Résumé impossible", "Summary unavailable")
                                  : Reglages.t("Résumé · ", "Summary · ") + p.resumeQui }
                    Text { width: parent.width; text: p.resumeIA !== "" ? AssistantEtat.formater(p.resumeIA) : ""; textFormat: Text.MarkdownText; wrapMode: Text.Wrap
                           color: Couleurs.texte; font.family: Couleurs.police; font.pixelSize: 13; visible: p.resumeIA !== "" }
                    Texte { objectName: "nc-notifs-resume-erreur"; width: parent.width; wrapMode: Text.Wrap; elide: Text.ElideNone
                            font.pixelSize: 12; text: p.resumeErreur; visible: p.resumeErreur !== "" && p.resumeIA === "" }
                }
                Ico {
                    anchors.right: parent.right; anchors.rightMargin: 12; y: 12; nom: "close"; taille: 16; color: Couleurs.texteSec
                    MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: { resumeur.running = false; p.resumeIA = ""; p.resumeErreur = "" } }
                }
            }

            // ── Mises à jour du système ──
            Rectangle {
                id: maj
                objectName: "nc-notifs-maj"
                visible: Reglages.val("MAJ_SYSTEME", "notif") !== "non"
                width: parent.width; height: visible ? 56 : 0; radius: Couleurs.rayon(16, width, height); color: Couleurs.carte
                property var detail: null
                readonly property string bin: Quickshell.env("HOME") + "/.local/bin/"
                readonly property int total: detail ? (detail.total || 0) : 0
                function ilYa(t) {
                    var m = Math.max(0, Math.round((Etat.minute.getTime() / 1000 - t) / 60))
                    if (m < 1) return Reglages.t("à l'instant", "just now")
                    if (m < 60) return Reglages.t("il y a " + m + " min", m + " min ago")
                    var h = Math.round(m / 60)
                    return h < 48 ? Reglages.t("il y a " + h + " h", h + " h ago") : Reglages.t("il y a " + Math.round(h / 24) + " jours", Math.round(h / 24) + " days ago")
                }
                // Vérification incomplète (réseau, dépôt indisponible) : jamais « À jour », et l'heure du dernier compte complet
                readonly property var incomplet: detail ? (detail.incomplet || []) : []
                // non_synchro_jours (apt, zypper) : la liste des dépôts date de plusieurs jours ; vide, elle n'est pas « à jour »
                readonly property int vieux: detail ? (detail.non_synchro_jours || 0) : 0
                readonly property bool aFaire: total > 0 || vieux > 0
                readonly property string resume: {
                    if (verif.running) return Reglages.t("Recherche en cours…", "Checking…")
                    if (!detail) return Reglages.t("Pas encore vérifié", "Not checked yet")
                    var ok = detail.date_ok !== undefined ? detail.date_ok : (detail.date || 0)
                    var quand = ok ? Reglages.t("vérifié ", "checked ") + ilYa(ok) : Reglages.t("jamais vérifié en entier", "never fully checked")
                    if (incomplet.length) {
                        let noms = incomplet.map(x => x === "depot" ? Reglages.t("dépôts", "repositories") : x === "aur" ? "AUR" : x === "flatpak" ? "Flatpak" : x)
                        return (total ? total + Reglages.t(" en attente (dernier état)", " pending (last state)") : Reglages.t("Vérification impossible", "Could not check"))
                               + " · " + Reglages.t("pas de réponse : ", "no answer: ") + noms.join(", ") + " · " + quand
                    }
                    var retard = vieux ? Reglages.t("dépôts non synchronisés depuis " + vieux + " j", "repositories not synced for " + vieux + " d") : ""
                    if (!total) return (retard ? retard.charAt(0).toUpperCase() + retard.slice(1) : Reglages.t("À jour", "Up to date")) + " · " + quand
                    var imp = (detail.paquets || []).filter(x => x.important).map(x => x.nom).slice(0, 2)
                    return total + Reglages.t(" en attente", " pending") + (imp.length ? " · " + imp.join(", ") : "")
                           + (detail.noyau ? Reglages.t(" · noyau", " · kernel") : "") + (retard ? " · " + retard : "") + " · " + quand
                }
                FileView {
                    path: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/nc/paquets.json"
                    watchChanges: true; printErrors: false
                    onFileChanged: reload()
                    onLoaded: { try { maj.detail = JSON.parse(text()) } catch (e) { maj.detail = null } }
                }
                Process { id: verif; command: [maj.bin + "nc-paquets", "verifier"] }
                Ico { id: icMaj; x: 14; anchors.verticalCenter: parent.verticalCenter; nom: maj.aFaire ? "system_update" : "verified"; taille: 22
                      color: maj.aFaire ? Couleurs.accent : Couleurs.texteSec }
                Column {
                    anchors.left: icMaj.right; anchors.leftMargin: 12; anchors.right: boutonsMaj.left; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                    Texte { width: parent.width; text: Reglages.t("Mises à jour du système", "System updates"); font.weight: Font.DemiBold; font.pixelSize: 13; elide: Text.ElideRight }
                    Texte { objectName: "nc-notifs-maj-resume"; width: parent.width; text: maj.resume; secondaire: true; font.pixelSize: 11; elide: Text.ElideRight }
                }
                Row {
                    id: boutonsMaj
                    anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                    Repeater {
                        model: maj.aFaire ? [{ id: "chercher", nom: Reglages.t("Chercher", "Check") }, { id: "maj", nom: Reglages.t("Mettre à jour", "Update") }]
                                         : [{ id: "chercher", nom: Reglages.t("Chercher des mises à jour", "Check for updates") }]
                        Rectangle {
                            id: bm
                            required property var modelData
                            objectName: "nc-notifs-maj-" + modelData.id
                            width: lbm.implicitWidth + 20; height: 28; radius: Couleurs.rayon(14, width, height)
                            opacity: modelData.id === "chercher" && verif.running ? 0.5 : 1
                            color: modelData.id === "maj" ? Couleurs.accent : (zbm.containsMouse ? Couleurs.gris3 : Couleurs.gris2)
                            Texte { id: lbm; anchors.centerIn: parent; text: bm.modelData.nom; font.pixelSize: 12; font.weight: Font.DemiBold
                                    color: bm.modelData.id === "maj" ? Couleurs.surAccent : Couleurs.texte }
                            MouseArea {
                                id: zbm; anchors.fill: parent; hoverEnabled: true
                                onClicked: {
                                    if (bm.modelData.id === "maj") { Quickshell.execDetached([maj.bin + "nc-paquets", "mettre-a-jour"]); Etat.fermer() }
                                    else if (!verif.running) verif.running = true
                                }
                            }
                            Accessible.role: Accessible.Button
                            Accessible.name: bm.modelData.nom
                        }
                    }
                }
            }
            // « Expliquer » les mises à jour par l'IA (réglage IA_MAJ) : seulement s'il y en a et que l'IA peut répondre, au clic
            ExpliquerMaj {
                objectName: "nc-paquets-expliquer"
                width: parent.width
                n: maj.visible ? maj.total : 0
                affichee: p.visible
            }

            Item {
                visible: p.visibles.length === 0
                width: parent.width; height: 110
                Column {
                    anchors.centerIn: parent; spacing: 6
                    Ico { anchors.horizontalCenter: parent.horizontalCenter; nom: Notifs.liste.length ? "search_off" : (Notifs.concentration ? "dark_mode" : "notifications"); taille: 30; color: Couleurs.gris4 }
                    Texte {
                        anchors.horizontalCenter: parent.horizontalCenter; secondaire: true
                        text: Notifs.liste.length ? Reglages.t("Rien ne correspond", "Nothing matches")
                            : (Notifs.concentration ? Reglages.t("Concentration activée", "Focus is on") : Reglages.t("Aucune notification", "No Notifications"))
                    }
                }
            }

            Repeater {
                model: p.groupes
                Column {
                    id: groupe
                    required property var modelData
                    readonly property bool replie: !!p.replies[modelData.cle]
                    objectName: "nc-notifs-groupe-" + modelData.cle
                    width: liste.width; spacing: 6
                    // Titre du groupe : appli, compteur, chevron
                    Item {
                        objectName: "nc-notifs-groupe-" + groupe.modelData.cle + "-titre"
                        width: parent.width; height: 26
                        Row {
                            anchors.left: parent.left; anchors.leftMargin: 4; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                            Texte { text: groupe.modelData.nom; font.pixelSize: 12; font.weight: Font.DemiBold; secondaire: true }
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter; width: lc.implicitWidth + 12; height: 18; radius: Couleurs.rayon(9, width, height)
                                color: groupe.modelData.nonLues ? Couleurs.accent : Couleurs.gris3
                                Texte { id: lc; anchors.centerIn: parent; text: groupe.modelData.notifs.length; font.pixelSize: 11; font.weight: Font.DemiBold; color: groupe.modelData.nonLues ? Couleurs.surAccent : Couleurs.texteSec }
                            }
                        }
                        Ico { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; nom: groupe.replie ? "expand_more" : "expand_less"; taille: 18; color: Couleurs.texteSec }
                        MouseArea { anchors.fill: parent; onClicked: p.replier(groupe.modelData.cle) }
                        Accessible.role: Accessible.Button
                        Accessible.name: (groupe.replie ? Reglages.t("Déplier ", "Expand ") : Reglages.t("Replier ", "Collapse ")) + groupe.modelData.nom
                    }
                    Repeater {
                        model: groupe.replie ? [groupe.modelData.notifs[0]] : groupe.modelData.notifs
                        Rectangle {
                            id: carte
                            required property var modelData
                            readonly property bool lue: !!Notifs.lus[modelData.id]
                            readonly property bool choisie: p.choix >= 0 && p.visibles[p.choix] === modelData
                            readonly property string menu: p.menus[modelData.id] || ""
                            objectName: "nc-notif-" + modelData.id
                            width: liste.width
                            height: contenu.implicitHeight + 24
                            radius: Couleurs.rayon(18, width, height)
                            color: survolCarte.hovered || choisie ? Couleurs.gris2 : Couleurs.carte
                            border.width: choisie ? 1.5 : 0; border.color: Couleurs.accent
                            Behavior on color { ColorAnimation { duration: 120 } }
                            scale: zc.pressed ? 0.98 : 1
                            Behavior on scale { SpringAnimation { spring: 6; damping: 0.45 } }

                            // Survol de la carte par un HoverHandler : il reste vrai sur les boutons d'action. Avec le
                            // survol du MouseArea, passer sur un bouton faisait disparaître la rangée, qui revenait aussitôt
                            // (clignotement à chaque image : issue #3)
                            HoverHandler { id: survolCarte }

                            MouseArea {
                                id: zc
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onClicked: e => {
                                    if (e.button === Qt.RightButton) { Notifs.fermer(carte.modelData); return }
                                    Notifs.ouvrir(carte.modelData); Etat.fermer()
                                }
                            }

                            ClippingRectangle {
                                id: ic
                                x: 12; y: 12; width: 34; height: 34; radius: Couleurs.rayon(9, width, height)
                                color: im.status === Image.Ready ? "transparent" : Couleurs.gris2
                                Image { id: im; anchors.fill: parent; source: Notifs.icone(carte.modelData); sourceSize: Qt.size(68, 68); fillMode: Image.PreserveAspectCrop }
                                Ico { anchors.centerIn: parent; nom: "notifications"; taille: 18; visible: im.status !== Image.Ready }
                            }
                            // Point bleu : non lue
                            Rectangle { x: 8; y: 8; width: 9; height: 9; radius: 4.5; color: Couleurs.accent; visible: !carte.lue; border.width: 1.5; border.color: Couleurs.carte }
                            Column {
                                id: contenu
                                anchors.left: ic.right; anchors.leftMargin: 10; anchors.right: parent.right; anchors.rightMargin: 14
                                y: 12; spacing: 1
                                Item {
                                    width: parent.width; height: 16
                                    Texte { text: (groupe.replie && groupe.modelData.notifs.length > 1 ? "+" + (groupe.modelData.notifs.length - 1) + "  " : "") + Notifs.quand(carte.modelData, Etat.minute.getTime()); secondaire: true; font.pixelSize: 12; visible: !survolCarte.hovered && !carte.choisie }
                                    // Actions au survol : lue, reporter, masquer l'appli, répondre
                                    Row {
                                        anchors.right: parent.right; spacing: 2; visible: survolCarte.hovered || carte.choisie || carte.menu !== ""
                                        Repeater {
                                            model: [
                                                { id: "lue", icone: "done_all", aide: Reglages.t("Marquer lue", "Mark as read"), visible: !carte.lue },
                                                { id: "reporter", icone: "snooze", aide: Reglages.t("Reporter", "Snooze"), visible: true },
                                                { id: "masquer", icone: "notifications_off", aide: Reglages.t("Masquer cette application", "Hide this application"), visible: true },
                                                { id: "repondre", icone: "reply", aide: Reglages.t("Répondre", "Reply"), visible: !!carte.modelData.hasInlineReply },
                                                { id: "fermer", icone: "close", aide: Reglages.t("Retirer", "Remove"), visible: true }
                                            ]
                                            Item {
                                                id: ba
                                                required property var modelData
                                                objectName: "nc-notif-" + carte.modelData.id + "-" + modelData.id
                                                width: 22; height: 16; visible: modelData.visible
                                                Ico { anchors.centerIn: parent; nom: ba.modelData.icone; taille: 15; color: carte.menu === ba.modelData.id ? Couleurs.accent : (zba.containsMouse ? Couleurs.texte : Couleurs.texteSec) }
                                                MouseArea { id: zba; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true
                                                            onClicked: ba.modelData.id === "lue" ? Notifs.lire(carte.modelData) : (ba.modelData.id === "fermer" ? Notifs.fermer(carte.modelData) : p.menu(carte.modelData, ba.modelData.id)) }
                                                Accessible.role: Accessible.Button
                                                Accessible.name: ba.modelData.aide
                                            }
                                        }
                                    }
                                }
                                Texte { width: parent.width; text: carte.modelData.summary; font.pixelSize: 14; font.weight: carte.lue ? Font.Normal : Font.DemiBold }
                                Texte {
                                    width: parent.width
                                    text: (carte.modelData.body || "").replace(/<[^>]*>/g, "")
                                    visible: text !== ""
                                    font.pixelSize: 13; color: Couleurs.texteDoux
                                    wrapMode: Text.Wrap; maximumLineCount: 3
                                }
                                Row {
                                    visible: Notifs.boutons(carte.modelData).length > 0
                                    topPadding: 8; spacing: 8
                                    Repeater {
                                        model: Notifs.boutons(carte.modelData)
                                        Rectangle {
                                            required property var modelData
                                            width: lbc.implicitWidth + 24; height: 28; radius: Couleurs.rayon(14, width, height)
                                            color: zbc.pressed ? Couleurs.gris4 : Couleurs.gris3
                                            Texte { id: lbc; anchors.centerIn: parent; text: parent.modelData.text; font.pixelSize: 13; font.weight: Font.DemiBold }
                                            MouseArea { id: zbc; anchors.fill: parent; onClicked: Notifs.agir(carte.modelData, parent.modelData) }
                                        }
                                    }
                                }
                                // « Résumer » et « Réponses suggérées » par l'IA (réglage NOTIFS_IA) : seulement sur un clic
                                NotifIA {
                                    lot: groupe.replie ? groupe.modelData.notifs : [carte.modelData]
                                    prete: iaPrete.prete
                                    cle: String(carte.modelData.id)
                                    occupee: p.iaOccupee
                                    onOccupe: c => p.iaOccupee = c
                                }
                                // Menus : reporter (15 min, 1 h, demain), masquer (1 h, toujours), répondre (champ)
                                Row {
                                    visible: carte.menu === "reporter" || carte.menu === "masquer"
                                    topPadding: 8; spacing: 6
                                    Repeater {
                                        model: carte.menu === "reporter" ? [{ id: "15m", nom: "15 min" }, { id: "1h", nom: "1 h" }, { id: "demain", nom: Reglages.t("Demain", "Tomorrow") }]
                                             : carte.menu === "masquer" ? [{ id: "1h", nom: "1 h" }, { id: "toujours", nom: Reglages.t("Toujours", "Always") }] : []
                                        Rectangle {
                                            id: choixMenu
                                            required property var modelData
                                            objectName: "nc-notif-" + carte.modelData.id + "-" + carte.menu + "-" + modelData.id
                                            width: lcm.implicitWidth + 22; height: 26; radius: Couleurs.rayon(13, width, height)
                                            color: zcm.containsMouse ? Couleurs.gris4 : Couleurs.gris3
                                            Texte { id: lcm; anchors.centerIn: parent; text: choixMenu.modelData.nom; font.pixelSize: 12; font.weight: Font.DemiBold }
                                            MouseArea { id: zcm; anchors.fill: parent; hoverEnabled: true
                                                        // Le menu se ferme avant l'action : la carte peut disparaître avec elle (délégué détruit)
                                                        onClicked: { var n = carte.modelData, c = choixMenu.modelData.id, reporter = carte.menu === "reporter"; p.menus = {}; if (reporter) Notifs.reporter(n, c); else Notifs.masquerAppli(n, c) } }
                                            Accessible.role: Accessible.Button
                                            Accessible.name: (carte.menu === "reporter" ? Reglages.t("Reporter : ", "Snooze: ") : Reglages.t("Masquer : ", "Hide: ")) + choixMenu.modelData.nom
                                        }
                                    }
                                }
                                Rectangle {
                                    visible: carte.menu === "repondre"
                                    width: parent.width; height: 32; radius: Couleurs.rayon(16, width, height); color: Couleurs.gris3
                                    border.width: 1; border.color: reponse.activeFocus ? Couleurs.accent : "transparent"
                                    onVisibleChanged: if (visible) reponse.forceActiveFocus()
                                    TextInput {
                                        id: reponse
                                        objectName: "nc-notif-" + carte.modelData.id + "-reponse"
                                        anchors.left: parent.left; anchors.leftMargin: 12; anchors.right: envoyer.left; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter
                                        color: Couleurs.texte; font.pixelSize: 13; clip: true; selectByMouse: true
                                        onAccepted: { var n = carte.modelData, t = text; text = ""; p.menus = {}; Notifs.repondre(n, t) }
                                        Keys.onEscapePressed: p.menus = {}
                                        Texte { anchors.fill: parent; visible: !reponse.text && !reponse.activeFocus; text: carte.modelData.inlineReplyPlaceholder || Reglages.t("Réponse rapide", "Quick reply"); secondaire: true; font.pixelSize: 13; verticalAlignment: Text.AlignVCenter }
                                    }
                                    Ico { id: envoyer; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; nom: "send"; taille: 16; color: Couleurs.accent
                                          MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: reponse.accepted() } }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
