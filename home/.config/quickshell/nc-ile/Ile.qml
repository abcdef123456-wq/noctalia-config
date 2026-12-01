// Une île par écran : pilule noire posée sur la barre de Noctalia (couche au-dessus), qui se déploie avec un ressort,
// comme l'île dynamique de l'iPhone. Ouverte, ses pages se suivent verticalement : d'abord les activités en cours
// (musique, minuteur, recharge, mode jeu), puis le centre de contrôle, Son, Wi-Fi, Bluetooth, Système, Calendrier.
// Points sur le bord droit, molette ou deux doigts pour descendre ; l'île prend la taille de chaque page.
// Deux activités en même temps (musique + minuteur) : la seconde dans une petite bulle à côté de la pilule.
// Seule la forme de l'île capte la souris ; un clic ailleurs, Échap, Super + C ou un clic sur la pilule la referment.
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: fen
    required property var modelData
    screen: modelData
    readonly property bool ouverte: Etat.ecranOuvert === modelData.name
    readonly property var mouv: Mouvement.pourEcran(modelData.name)
    // Hauteur de l'île fermée, sur une seule ligne : celle des pastilles de la barre du haut du thème (ILE_LIGNE, écrit
    // par nc-reglages) ; 30 sur la barre de base, dans la bande ILE_BANDE ou sans barre en haut
    readonly property int ligne: Reglages.val("ILE_BANDE", "non") === "oui" ? 30 : (parseInt(Reglages.val("ILE_LIGNE", "30")) || 30)

    // Encombrement de la pilule fermée, indépendant des animations et des bulles qui apparaissent à côté.
    readonly property rect obstaclePanneauxRepos: {
        const point = Couleurs.forme === "point"
        const largeur = point ? 10 : compact.largeur
        const x = Math.floor((modelData.width - largeur) / 2 - 5)
        const y = Math.max(0, Math.floor(ile.y - 5))
        return Qt.rect(x, y, modelData.width - 2 * x, Math.ceil(ile.y + (point ? 10 : ligne) + 5) - y)
    }

    // Rectangle réellement occupé à l'échelle de l'écran, pas la surface Wayland (800 px, voire tout l'écran).
    // Réserver la taille cible dès le début du ressort, et la taille courante jusqu'à la fin du repli.
    readonly property rect obstaclePanneaux: {
        if (pilCachee && ile.opacity <= 0) return Qt.rect(0, 0, 0, 0)
        const largeur = Math.max(ile.width, ile.cibleLargeur)
        const gauche = (modelData.width - largeur) / 2
        const annexe = pointPrive.montre || pointPrive.visible ? (bulle.montre || bulle.visible ? 52 : 17)
                        : bulle.montre || bulle.visible ? 37 : 0
        const contour = 5
        const centreLocal = ile.x + ile.width / 2
        let droite = gauche + largeur + annexe
        if (bulle.visible) droite = Math.max(droite, modelData.width / 2 + bulle.x + bulle.width - centreLocal)
        if (pointPrive.visible) droite = Math.max(droite, modelData.width / 2 + pointPrive.x + pointPrive.width - centreLocal)
        const x = Math.floor(gauche - contour)
        const y = Math.max(0, Math.floor(ile.y - contour))
        return Qt.rect(x, y, Math.ceil(droite + contour) - x,
                       Math.ceil(ile.y + Math.max(ile.height, ile.cibleHauteur) + contour) - y)
    }

    // Emprise courante (animée image par image) de l'île ou d'une surface issue de la pilule sur cet écran.
    readonly property rect empriseLive: {
        const ext = Etat.emprisesExternes[modelData.name]
        const aExt = !!ext && ext.width > 0 && ext.height > 0
        const pilVisible = !(pilCachee && ile.opacity <= 0) && ile.width > 0 && ile.height > 0
        let aIle = false
        let ix = 0, iy = 0, ir = 0, ib = 0
        if (pilVisible) {
            const contour = 5
            const gauche = (modelData.width - ile.width) / 2
            const centreLocal = ile.x + ile.width / 2
            let droite = gauche + ile.width
            if (bulle.visible) droite = Math.max(droite, modelData.width / 2 + bulle.x + bulle.width - centreLocal)
            if (pointPrive.visible) droite = Math.max(droite, modelData.width / 2 + pointPrive.x + pointPrive.width - centreLocal)
            ix = gauche - contour
            iy = Math.max(0, ile.y - contour)
            ir = droite + contour
            ib = ile.y + ile.height + contour
            aIle = ir > ix && ib > iy
        }
        if (aExt && aIle) {
            // Un tiroir descendu sous la bande haute ne doit pas élargir l'emprise au niveau de la pilule.
            if (ext.y < ib && ext.y + ext.height > iy) {
                const ux = Math.min(ix, ext.x)
                const uy = Math.min(iy, ext.y)
                const ur = Math.max(ir, ext.x + ext.width)
                const ub = Math.max(ib, ext.y + ext.height)
                return Qt.rect(ux, uy, ur - ux, ub - uy)
            }
            return Qt.rect(ix, iy, ir - ix, ib - iy)
        }
        if (aExt) return Qt.rect(ext.x, ext.y, ext.width, ext.height)
        if (aIle) return Qt.rect(ix, iy, ir - ix, ib - iy)
        return Qt.rect(0, 0, 0, 0)
    }

    readonly property bool empriseEnMouvement: retour.running || retourRecherche.running
        || Math.abs(ile.width - ile.cibleLargeur) > 0.5 || Math.abs(ile.height - ile.cibleHauteur) > 0.5
        || Etat.lanceurFondu === modelData.name

    // Emprise stabilisée pour le mask Wayland des barres : jamais mise à jour pendant un ressort.
    property rect _empriseStable: Qt.rect(0, 0, 0, 0)
    readonly property rect empriseStable: _empriseStable
    function synchroniserEmpriseStable() {
        const r = empriseLive
        if (Math.abs(_empriseStable.x - r.x) > 0.5 || Math.abs(_empriseStable.y - r.y) > 0.5
            || Math.abs(_empriseStable.width - r.width) > 0.5 || Math.abs(_empriseStable.height - r.height) > 0.5)
            _empriseStable = r
        envoyerAncreGestes(false)
    }
    // Pilule au repos (logique, locale à l'écran) pour le plugin Hyprland nc-gestes : la goutte de Rose Aube en part,
    // faite de son émail (surface de la pilule, accent pour le filet).
    // Envoyée hors ressort et seulement quand elle change ; nc-plugin-sync la redemande (forcer) après un chargement.
    // Toujours la ligne au repos (largeur du contenu, hauteur « ligne »), jamais l'île agrandie au survol.
    // Plugin absent : hyprctl répond une erreur, ignorée.
    property string _ancreGestes: ""
    function hexGestes(c) { return "#" + [c.r, c.g, c.b].map(v => Math.round(v * 255).toString(16).padStart(2, "0")).join("") }
    readonly property string couleursGestes: hexGestes(Couleurs.fond) + " " + hexGestes(Couleurs.accent)
    onCouleursGestesChanged: envoyerAncreGestes(false)
    function envoyerAncreGestes(forcer) {
        const l = Couleurs.forme === "point" ? 10 : compact.largeur
        const a = [modelData.name, Math.round((modelData.width - l) / 2), Math.round(ile.y), Math.round(l),
                   Couleurs.forme === "point" ? 10 : ligne].map(String).concat(couleursGestes.split(" "))
        if (!forcer && a.join(" ") === _ancreGestes) return
        _ancreGestes = a.join(" ")
        Quickshell.execDetached(["hyprctl", "nc-gestes", "anchor"].concat(a))
    }
    Component.onCompleted: synchroniserEmpriseStable()
    onEmpriseEnMouvementChanged: if (!empriseEnMouvement) synchroniserEmpriseStable()
    onObstaclePanneauxReposChanged: if (!empriseEnMouvement || !mouv.actif) synchroniserEmpriseStable()
    onEmpriseLiveChanged: if (!empriseEnMouvement || !mouv.actif) synchroniserEmpriseStable()

    // Recherche : la fenêtre couvre tout l'écran (invisible) pour qu'un clic à côté la referme. L'île prend alors le
    // clavier en exclusif, et Hyprland ne laisse aucun clic arriver ailleurs : une couche séparée ne les recevait pas
    // Toujours ancrée en haut seulement : en recherche, la surface prend la taille de l'écran. Changer les ancres faisait
    // disparaître l'île quelques images, et changer la géométrie pendant le ressort la faisait sauter d'un côté à l'autre :
    // pleinEcran reste donc vrai après la recherche, le temps que l'île revienne à sa taille
    anchors.top: true
    readonly property bool pleinEcran: recherche || retourRecherche.running
    // Super + R sur une page déjà ouverte : la pilule n'est pas là, son heure ne doit pas clignoter (largeur lue, pas l'opacité).
    // shortcut: une pilule plus large qu'une page ouverte (432 px) ferait réapparaître l'heure, à revoir si ce cas arrive
    property bool spotDepuisPilule: true
    // Entrée dans le Spotlight depuis une page, une bannière ou une carte : l'île est déjà large (etirementRecherche vaut
    // 0,5 à 0,6 dès la première image), le contenu part donc de 0 et monte en 170 ms pendant que la page s'efface en 80 ms
    // (InOutQuad : 0,5 vers 85 ms, la page est déjà partie, même pour une page de 560 px ou plus).
    // Depuis la pilule : 1 tout de suite, le fondu suit seulement la largeur (déjà validé). Sans animation en pause.
    property real fonduSpot: 1
    NumberAnimation { id: entreeSpot; target: fen; property: "fonduSpot"; from: 0; to: 1; duration: fen.mouv.dureeSpot; easing.type: Easing.InOutQuad }
    onRechercheChanged: {
        entreeSpot.stop(); fonduSpot = 1
        if (recherche) {
            pageMontree = false
            retourRecherche.stop(); spotDepuisPilule = ile.width <= compact.largeur + survolIle.largeurEnPlus + 1
            ouverteParSurvol = false
            if (!spotDepuisPilule && !Notifs.enPause && fen.mouv.actif) { fonduSpot = 0; entreeSpot.start() }
        } else { retourRecherche.restart(); repos.restart() }
    }
    Timer { id: retourRecherche; interval: 900 }
    // Hors recherche, la surface suit la taille utile de l'île, centrée en haut par Hyprland : Qt redessine toute la
    // fenêtre à chaque image, et Hyprland recompose toute la zone. Une surface de 1600 x 700 pour une pilule de
    // 200 x 30 coûtait les trois quarts de l'iGPU dès que quelque chose bougeait dans l'île (étincelle, onde, minuteur).
    // Largeur fixe de 800 (le coût est par image, pas par pixel) : une couche centrée en haut qui change de largeur est
    // recentrée par Hyprland avec une image de retard, et l'île faisait un saut de côté en se refermant (issue #13).
    // Hyprland animait aussi la place et la taille du calque à chaque changement : règle no_anim dans hypr/nc/regles.lua.
    // Seule la hauteur change (56 pour la pilule, 700 ouverte, en bannière ou en demande) : le bord haut reste fixe.
    // À l'ouverture, la surface grandit dans le même tour ; à la fermeture, elle ne rapetisse qu'une fois les ressorts au
    // repos (taille voulue à 0,5 près pendant 120 ms, 900 ms au plus), sinon l'île serait coupée pendant son rebond
    readonly property bool grandeVoulue: ouverte || banniere || enCarte || hauteurSurvol > 0
    readonly property bool grande: grandeVoulue || retour.running
    onGrandeVoulueChanged: if (grandeVoulue) retour.stop(); else { retour.restart(); repos.restart() }
    Timer { id: retour; interval: 900 }
    // Appelée à chaque pas des ressorts : le repos n'est constaté qu'après 120 ms sans mouvement (un ressort passe sous sa
    // cible avant de rebondir)
    function revenue() { if (retour.running || retourRecherche.running) repos.restart() }
    Timer {
        id: repos
        interval: 120
        onTriggered: if (Math.abs(ile.width - ile.cibleLargeur) <= 0.5 && Math.abs(ile.height - ile.cibleHauteur) <= 0.5) {
            retour.stop(); retourRecherche.stop()
        }
    }
    implicitWidth: pleinEcran ? modelData.width : Math.min(modelData.width, 800)
    implicitHeight: pleinEcran ? modelData.height : (grande ? 700 : 56)
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "nc-ile"
    // Le survol reste sans clavier, même avec follow_mouse=1 ; seules les ouvertures explicites y ont droit.
    WlrLayershell.keyboardFocus: recherche ? WlrKeyboardFocus.Exclusive : (ouverte && !ouverteParSurvol ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None)
    readonly property bool recherche: ouverte && Etat.recherche
    // Pilule cachée le temps que le lanceur (Code.qml) sort d'elle : ni survol ni clic ne l'activent (le clic est avalé)
    readonly property bool pilCachee: Etat.lanceurFondu === modelData.name
    // « oui » garde l'agrandissement et la loupe ; « ouvrir » déploie ensuite les pages.
    property bool lanceurOuvert: false
    property bool ouverteParSurvol: false
    readonly property int delaiOuvertureSurvol: 250
    readonly property int delaiRepliSurvol: 400
    readonly property bool peutOuvrirAuSurvol: Reglages.val("ILE_SURVOL", "oui") === "ouvrir"
        && Etat.ecranOuvert === "" && !Etat.recherche && !pilCachee && !banniere && !enCarte
        && !lanceurOuvert && Etat.lanceurFondu === ""
    onPeutOuvrirAuSurvolChanged: if (!peutOuvrirAuSurvol && !ouverte) attenteSurvol.stop()
    property bool survolTenu: false
    readonly property bool survolee: survolTenu && !ouverte && !banniere && !enCarte && !pilCachee
    readonly property real hauteurSurvol: survolee ? survolIle.hauteurEnPlus : 0
    // Clic sur la pilule fermée (hors boutons et cas particuliers) : l'île n'ouvre plus le centre de contrôle (décision
    // du 26/11). Une activité en cours ouvre sa page si elle est affichée (nc-reglages → Pages de l'île) ; la musique sans
    // sa page met l'appli qui joue devant. Sinon, et toujours au repos : le lanceur, comme la loupe et Super + R
    readonly property var pageDuMode: ({ musique: "musique", piste: "musique", minuteur: "minuteur", "minuteur-fini": "minuteur",
                                         claude: "claude", "claude-fini": "claude", appel: "appel", "appel-muet": "appel", terminal: "terminal",
                                         charge: "charge", jeu: "jeu" })
    function clicPilule() {
        const page = pageDuMode[compact.mode]
        if (page && Etat.ouvrirSur(modelData.name, page)) return
        if (page === "musique" && Etat.lecteur && Etat.lecteur.canRaise) { Etat.lecteur.raise(); return }
        Etat.chercher(modelData.name)
    }
    mask: Region { item: fen.recherche ? fondClic : ile; Region { item: bulle } }

    // L'aperçu au survol reste passif : démarrer un grab Hyprland prend aussi le clavier.
    readonly property bool priseVoulue: ouverte && !ouverteParSurvol
    onPriseVoulueChanged: {
        prise.stop()
        prise.prete = false
        if (priseVoulue) prise.restart()
    }
    // Clic hors de l'île : elle se referme. Activé un instant après l'ouverture : en recherche, l'île prend le clavier
    // en même temps, et Hyprland annulait la prise aussitôt (l'île se refermait seule)
    HyprlandFocusGrab {
        windows: [fen]
        active: fen.priseVoulue && prise.prete
        onCleared: Etat.fermer()
    }
    Timer {
        id: prise
        property bool prete: false
        interval: 120
        onTriggered: prete = true
    }
    // Aperçu au survol : sans clavier ni prise, il se replie 400 ms après la sortie du pointeur (attenteSurvol) ;
    // clic extérieur et Échap le ferment après un clic dedans, qui le rend explicite
    onOuverteChanged: {
        attenteSurvol.stop()
        pageMontree = false
        if (!ouverte) ouverteParSurvol = false
    }
    // Une page s'est montrée depuis l'ouverture (ou depuis le Spotlight) : avant, l'île s'étire encore depuis la pilule,
    // la bannière ou le lanceur. Les points, le ⚙ et le glissement des pages attendent ce moment
    property bool pageMontree: false
    // Dernier appui gauche sur la pilule ou sa bulle (ms ; position par rapport au milieu de la surface, centrée en haut
    // de l'écran : stable quand elle s'élargit pour le lanceur) : le second clic d'un double-clic, au même endroit, tombe
    // sur fondClic pendant que le lanceur s'élargit ; lui seul n'y ferme rien (plus bas)
    property real appuiT: 0
    property point appuiP: Qt.point(-1e6, -1e6)
    function pointStable(item, e) { const p = item.mapToItem(null, e.x, e.y); return Qt.point(p.x - fen.width / 2, p.y) }
    function noterAppui(item, e) { if (e.button === Qt.LeftButton) { appuiT = Date.now(); appuiP = pointStable(item, e) } }
    function secondClic(item, e) {
        const p = pointStable(item, e), d = Qt.styleHints.startDragDistance
        return e.button === Qt.LeftButton && Date.now() - appuiT < Qt.styleHints.mouseDoubleClickInterval
               && Math.abs(p.x - appuiP.x) <= d && Math.abs(p.y - appuiP.y) <= d
    }

    // Taille de chaque page
    function adaptee(nom, mini) { return Qt.size(432, Math.max(mini, Math.min(580, (Etat.hauteurs[nom] || mini) + 32))) }
    readonly property var tailles: ({
        musique: Qt.size(430, 214), minuteur: Qt.size(430, Etat.minuteurFin > 0 ? 150 : 334), charge: adaptee("charge", 140),
        jeu: Qt.size(432, 250), centre: adaptee("centre", 494), son: adaptee("son", 300), reseau: adaptee("reseau", 260),
        bluetooth: adaptee("bluetooth", 220), notifications: adaptee("notifications", 200), systeme: Qt.size(432, 600), sante: adaptee("sante", 300), calendrier: adaptee("calendrier", 410),
        claude: adaptee("claude", 180), assistant: Qt.size(Math.min(480, modelData.width - 32), Math.min(620, modelData.height - 80)), meteo: Qt.size(432, 330), presse: adaptee("presse", 200),
        fenetres: adaptee("fenetres", 160), appel: adaptee("appel", 150), terminal: adaptee("terminal", 150), resume: adaptee("resume", 170), concentration: adaptee("concentration", 260)
    })
    readonly property size taille: recherche ? Qt.size(438, spot.hauteurVoulue) : (tailles[Etat.vueActive] || tailles.centre)
    readonly property bool points: Etat.vues.length > 1 && !recherche
    // Notification en cours : l'île fermée s'étire en bannière (sur l'écran actif seulement)
    // Confirmation du mode graphique (ModeGraphique.qml, ConfirmationGpu.qml) : c'est toi qui l'as demandée, elle passe
    // avant tout le reste
    readonly property bool confirmGpu: !ouverte && ModeGraphique.demande
        && (!Hyprland.focusedMonitor || Hyprland.focusedMonitor.name === modelData.name)
    readonly property int hauteurGpu: chargeurGpu.item ? Math.ceil(chargeurGpu.item.implicitHeight) : 176
    // JARVIS qui veut agir sur ce PC (Noeud.qml, ConfirmationNoeud.qml, nc-noeud) : rien n'est fait sans ta réponse,
    // elle passe avant les demandes des agents et les notifications
    readonly property bool confirmNoeud: !ouverte && !confirmGpu && Noeud.demande !== null
        && (!Hyprland.focusedMonitor || Hyprland.focusedMonitor.name === modelData.name)
    readonly property int hauteurNoeud: chargeurNoeud.item ? Math.ceil(chargeurNoeud.item.implicitHeight) : 190
    // Demande de Claude Code (autoriser, question) : l'île s'étire en bannière, avant les notifications
    readonly property bool demandeClaude: !ouverte && !confirmGpu && !confirmNoeud && Agents.demande !== null
        && (!Hyprland.focusedMonitor || Hyprland.focusedMonitor.name === modelData.name)
    readonly property int hauteurDemande: Agents.demande && Agents.demande.genre === "question"
                                          ? 78 + 40 * Math.ceil((Agents.demande.options || []).length / 2) : 146
    // Session de confiance de JARVIS en cours (Noeud.qml, SessionNoeud.qml) : un bandeau avec « Arrêter la session »,
    // sous les cartes de confirmation et les demandes (il est persistant, pas urgent)
    readonly property bool sessionNoeud: !ouverte && !confirmGpu && !confirmNoeud && !demandeClaude && Noeud.sessionActive
        && (!Hyprland.focusedMonitor || Hyprland.focusedMonitor.name === modelData.name)
    readonly property int hauteurSession: chargeurSession.item ? Math.ceil(chargeurSession.item.implicitHeight) : 72
    // L'île fermée étirée en carte à boutons (demande de Claude Code, de JARVIS ou confirmation du mode graphique)
    readonly property bool enCarte: demandeClaude || confirmGpu || confirmNoeud || sessionNoeud
    readonly property bool banniere: !ouverte && !enCarte && Notifs.banniere !== null
        && (!Hyprland.focusedMonitor || Hyprland.focusedMonitor.name === modelData.name)
    readonly property int hauteurBanniere: (Notifs.banniere && Notifs.banniere.body !== "" ? 92 : 74)
                                           + (Notifs.boutons(Notifs.banniere).length > 0 ? 36 : 0)

    // Point d'activité du micro (orange) ou de la caméra (vert), à droite de la pilule, comme sur iPhone
    // Spotlight : clic n'importe où à côté = fermer (sous l'île, qui garde ses propres clics)
    Item {
        id: fondClic
        anchors.fill: parent
        MouseArea {
            anchors.fill: parent
            enabled: fen.recherche
            acceptedButtons: Qt.AllButtons
            // Fermée au relâchement : le clic entier reste ici. Fermée à l'appui, le relâchement tombait sur ce qu'il y a
            // dessous (un bouton de la barre, une fenêtre…) et le déclenchait. Seul le second clic d'un double-clic sur la
            // pilule ou la bulle (même endroit, dans le délai du système) n'y ferme rien : le lanceur s'élargit encore
            onReleased: e => { if (!fen.secondClic(this, e)) Etat.fermer() }
        }
    }
    Rectangle {
        id: pointPrive
        readonly property bool montre: !fen.ouverte && !fen.banniere && !fen.enCarte && !fen.pilCachee && (Etat.microActif || Etat.cameraActive)
                                       && !retour.running && !retourRecherche.running      // pas avant que l'île ait fini de rétrécir
        x: ile.x + ile.width + (bulle.montre ? 44 : 9)
        y: ile.y + fen.ligne / 2 - height / 2
        width: 8; height: 8; radius: 4
        color: Etat.cameraActive ? Couleurs.vert : Couleurs.orange
        opacity: montre ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { enabled: !Notifs.enPause && fen.mouv.actif; NumberAnimation { duration: fen.mouv.duree; easing.type: fen.mouv.courbe } }
        Behavior on x { enabled: !Notifs.enPause && fen.mouv.actif; SpringAnimation { spring: fen.mouv.raideur; damping: fen.mouv.amortiH; epsilon: fen.mouv.epsilonPx } }
    }

    // Bulle de la seconde activité (minuteur pendant la musique), comme l'île scindée de l'iPhone
    Rectangle {
        id: bulle
        // Minuteur, sinon Claude Code qui travaille (étincelle), sinon une commande longue du terminal, pendant la musique
        readonly property bool minuteur: Etat.minuteurFin > 0
        readonly property bool agent: !minuteur && Agents.travaille
        readonly property bool terminal: !minuteur && !agent && Terminal.enCours
        readonly property bool montre: !fen.ouverte && !fen.banniere && !fen.enCarte && !fen.pilCachee && Etat.aMusique && !Appel.enCours
                                       && (minuteur || Agents.travaille || Terminal.enCours) && Etat.activiteType === ""
                                       && !retour.running && !retourRecherche.running
        x: ile.x + ile.width + (montre ? 7 : -30)
        y: ile.y + (fen.ligne - height) / 2; width: 30; height: 30; radius: 15
        color: Couleurs.fond
        opacity: montre ? 1 : 0
        visible: opacity > 0.01
        Behavior on x { enabled: !Notifs.enPause && fen.mouv.actif; SpringAnimation { spring: fen.mouv.raideur; damping: fen.mouv.amortiH; epsilon: fen.mouv.epsilonPx } }
        Behavior on opacity { enabled: !Notifs.enPause && fen.mouv.actif; NumberAnimation { duration: fen.mouv.dureeContour; easing.type: fen.mouv.courbe } }
        Canvas {
            anchors.fill: parent
            visible: bulle.minuteur
            property real f: Etat.minuteurDuree > 0 ? Etat.minuteurReste * 1000 / Etat.minuteurDuree : 0
            onFChanged: requestPaint()
            onPaint: {
                var c = getContext("2d"); c.reset(); c.lineWidth = 2.5; c.lineCap = "round"
                c.strokeStyle = String(Couleurs.orange); c.beginPath(); c.arc(15, 15, 11, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * f); c.stroke()
            }
        }
        Ico { anchors.centerIn: parent; nom: "timer"; taille: 13; color: Couleurs.orange; visible: bulle.minuteur }
        Ico { anchors.centerIn: parent; nom: "terminal"; taille: 14; color: Couleurs.accentClair; visible: bulle.terminal }
        Etincelle { anchors.centerIn: parent; taille: 15; tourne: bulle.montre && bulle.agent; visible: bulle.agent
                    agent: Agents.agent(Agents.principale) }
        // Sa page si elle est affichée, sinon le lanceur (comme un clic sur la pilule, fen.clicPilule). Coupée dès que la
        // bulle part ; son appui est noté pour que le second clic d'un double-clic ne ferme pas le lanceur (fondClic).
        MouseArea { anchors.fill: parent; enabled: bulle.montre
                    onPressed: e => fen.noterAppui(this, e)
                    onClicked: Etat.ouvrirSur(fen.modelData.name, bulle.minuteur ? "minuteur" : (bulle.terminal ? "terminal" : "claude"))
                               || Etat.chercher(fen.modelData.name) }
    }

    // Contour de l'île ouverte : le dégradé de la bordure des fenêtres (comme une fenêtre active), dessiné derrière
    // l'île et dépassant de son épaisseur ; pilule fermée : sans contour, sauf ILE_CONTOUR_FERMEE=oui (voir Couleurs.qml).
    // Tout est statique : des rectangles qui suivent l'île, aucune animation au repos
    // Lueur (ILE_LUEUR) : trois filets d'accent très clairs, de plus en plus larges, derrière le contour ; sans flou ni effet
    Repeater {
        model: Couleurs.lueur ? [10, 6, 3] : []
        Rectangle {
            required property int modelData
            x: ile.x - modelData; y: ile.y - modelData
            width: ile.width + 2 * modelData; height: ile.height + 2 * modelData
            radius: ile.radius + modelData
            color: Qt.alpha(Couleurs.accent, 0.07 + (10 - modelData) * 0.012)
            opacity: fen.ouverte || (Couleurs.contourFermee && !fen.pilCachee) ? 1 : 0
            visible: opacity > 0.01
            Behavior on opacity { enabled: !Notifs.enPause && fen.mouv.actif; NumberAnimation { duration: fen.mouv.dureeContour } }
        }
    }

    Rectangle {
        id: cadre
        readonly property real e: Couleurs.aContour ? Couleurs.epaisseur : 0
        x: ile.x - e; y: ile.y - e
        width: ile.width + 2 * e; height: ile.height + 2 * e
        radius: ile.radius + e
        opacity: Couleurs.aContour && e > 0 && (fen.ouverte || fen.banniere || fen.enCarte || (Couleurs.contourFermee && !fen.pilCachee)) ? 1 : 0
        visible: opacity > 0.01                     // le fondu de fermeture (220 ms) se joue avant de cacher
        Behavior on opacity { enabled: !Notifs.enPause && fen.mouv.actif; NumberAnimation { duration: fen.mouv.dureeContour } }
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Couleurs.contour === "discret" ? Qt.alpha(Couleurs.accent, 0.45) : Couleurs.degrade[0] }
            GradientStop { position: 0.5; color: Couleurs.contour === "discret" ? Qt.alpha(Couleurs.accent, 0.45) : Couleurs.degrade[1] }
            GradientStop { position: 1; color: Couleurs.contour === "discret" ? Qt.alpha(Couleurs.accent, 0.45) : Couleurs.degrade[2] }
        }
    }

    Rectangle {
        id: ile
        anchors.horizontalCenter: parent.horizontalCenter
        // Encoche : collée au bord haut. Sinon centrée dans la barre du haut du thème (ILE_Y, écrit par nc-reglages ; 9 =
        // barre de base : 6 du bord, 36 de haut), ou dans la bande réservée de 42 px quand ILE_BANDE=oui
        y: Couleurs.forme === "encoche" ? 0 : (Reglages.val("ILE_BANDE", "non") === "oui" ? 6 : (parseInt(Reglages.val("ILE_Y", "9")) || 9))
        // Tailles voulues (le ressort y mène width et height) : lues par fen.revenue()
        // Forme « point » : fermée, l'île n'est qu'un point plein d'accent de 10 px (ouverte, bannière ou carte : comme d'habitude)
        // Survolé, le point redevient l'île d'une ligne, agrandie comme les autres formes
        readonly property bool pointFerme: Couleurs.forme === "point" && !fen.ouverte && !fen.enCarte && !fen.banniere && !fen.confirmGpu
                                           && !fen.confirmNoeud && !fen.demandeClaude && !fen.sessionNoeud && !fen.recherche && !fen.survolTenu
        readonly property real cibleLargeur: fen.ouverte ? fen.taille.width : (fen.enCarte ? 460 : (fen.banniere ? 440 : (pointFerme ? 10
                                                   : compact.largeur + (fen.survolee ? survolIle.largeurEnPlus : 0))))
        readonly property real cibleHauteur: fen.ouverte ? fen.taille.height : (fen.confirmGpu ? fen.hauteurGpu : (fen.confirmNoeud ? fen.hauteurNoeud
                                                   : (fen.demandeClaude ? fen.hauteurDemande : (fen.sessionNoeud ? fen.hauteurSession
                                                   : (fen.banniere ? fen.hauteurBanniere : (pointFerme ? 10 : fen.ligne + fen.hauteurSurvol))))))
        width: cibleLargeur
        height: cibleHauteur
        // La page a 16 px de marge. Dans un quart de cercle, le retrait diagonal
        // minimal vaut r × (1 − 1/√2). Garder ses quatre coins dans le fond.
        // Seulement au-delà du rayon d'origine des pages (42) : en dessous, ⚙ et la navigation gardent leur
        // place d'avant, au pixel près (rendus de référence).
        readonly property real retraitCoin: {
            const retrait = Math.ceil(radius * (1 - Math.SQRT1_2))
            return retrait > Math.ceil(42 * (1 - Math.SQRT1_2)) ? retrait : 0
        }
        readonly property real rayonTheme: Couleurs.rayon(fen.ouverte ? (fen.recherche ? 28 : 42) : (fen.banniere || fen.enCarte ? 32 : (pointFerme ? 100 : fen.ligne / 2)), cibleLargeur, cibleHauteur)
        radius: fen.ouverte && !fen.recherche ? Math.min(rayonTheme, 16 / (1 - Math.SQRT1_2)) : rayonTheme
        color: pointFerme ? Couleurs.accent : Couleurs.forme === "encoche" ? "transparent" : Qt.alpha(Couleurs.fond, Couleurs.forme === "cadre" ? 0.72 : Couleurs.verre)
        border.width: Couleurs.forme === "cadre" ? 1 : 0
        border.color: Couleurs.accent
        opacity: fen.pilCachee ? 0 : 1
        // Pilule au repos, fermée et à sa taille : le lanceur peut partir d'elle (LanceurFondu.qml)
        readonly property bool auRepos: !fen.ouverte && !fen.banniere && !fen.enCarte && Math.abs(width - cibleLargeur) < 1
                                        && Math.abs(height - cibleHauteur) < 1 && cibleHauteur === fen.ligne
        Component.onCompleted: Etat.enregistrerPilule(fen.modelData.name, ile)
        Component.onDestruction: Etat.oublierPilule(fen.modelData.name, ile)

        // Un seul délai pour l'agrandissement, puis l'ouverture, ou le repli après sortie.
        HoverHandler {
            id: survol
            enabled: (Reglages.val("ILE_SURVOL", "oui") !== "non" && !fen.pilCachee) || fen.ouverteParSurvol
            onHoveredChanged: {
                attenteSurvol.stop()
                if (!hovered) fen.survolTenu = false
                if (fen.ouverte) {
                    if (!hovered && fen.ouverteParSurvol && !fen.recherche) attenteSurvol.restart()
                } else if (hovered && !appuiPilule.pressed) attenteSurvol.restart()
            }
        }
        Timer {
            id: attenteSurvol
            interval: fen.ouverte ? fen.delaiRepliSurvol : (fen.survolTenu ? fen.delaiOuvertureSurvol : 120)
            onTriggered: {
                if (fen.ouverte) {
                    if (fen.ouverteParSurvol && !survol.hovered && !fen.recherche) Etat.fermer()
                } else if (survol.hovered && !appuiPilule.pressed) {
                    if (!fen.survolTenu) {
                        fen.survolTenu = true
                        if (fen.peutOuvrirAuSurvol) restart()
                    } else if (fen.peutOuvrirAuSurvol) {
                        fen.ouverteParSurvol = true
                        Etat.basculer(fen.modelData.name, false)
                        if (!fen.ouverte) fen.ouverteParSurvol = false
                    }
                }
            }
        }
        // Observation passive : les contrôles des pages gardent leurs clics et leurs gestes tactiles.
        PointHandler {
            acceptedButtons: Qt.AllButtons
            enabled: fen.ouverteParSurvol
            onActiveChanged: if (active) { fen.ouverteParSurvol = false; attenteSurvol.stop() }
        }
        Behavior on color { enabled: !Notifs.enPause && fen.mouv.actif; ColorAnimation { duration: fen.mouv.duree } }
        clip: true
        FormeIle { visible: Couleurs.forme === "encoche"; anchors.fill: parent; rayon: ile.radius; couleur: Qt.alpha(Couleurs.fond, Couleurs.verre) }
        // Émail (île fermée : pilule, survol, bannière, carte) : lumière douce en haut et reflet fin sur l'arête, aux
        // couleurs du thème (Couleurs.qml) ; statique, sans flou ni contour. Ouverte, les pages gardent leur fond
        Rectangle {
            anchors.fill: parent
            radius: ile.radius
            visible: opacity > 0.01 && (Couleurs.forme === "pilule" || Couleurs.forme === "rectangle")
            opacity: fen.ouverte ? 0 : 1
            Behavior on opacity { enabled: !Notifs.enPause && fen.mouv.actif; NumberAnimation { duration: fen.mouv.dureeContour } }
            gradient: Gradient {
                GradientStop { position: 0; color: Couleurs.emailLumiere }
                GradientStop { position: 0.6; color: Qt.alpha(Couleurs.emailLumiere, 0) }
            }
            Rectangle {
                x: ile.radius; y: 1; width: Math.max(0, parent.width - 2 * ile.radius); height: 1
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Qt.alpha(Couleurs.emailReflet, 0) }
                    GradientStop { position: 0.46; color: Couleurs.emailReflet }
                    GradientStop { position: 1; color: Qt.alpha(Couleurs.emailReflet, 0) }
                }
            }
        }

        // Ressort façon iOS : rapide, avec un léger rebond ; le rayon suit sans à-coup. Bannières en pause (nc-session
        // capture l'aperçu d'une session, Notifs.enPause) : l'île revient en pilule d'un coup, sans animation.
        // Pendant un partage d'écran (Partage.qml), les transitions restent EXACTEMENT les mêmes : seules les bannières
        // sont coupées (Loader plus bas, retirées sans attendre) et le contenu sensible masqué ; un cadre qui saute à
        // chaque page faisait une île « trop brute » en stream
        Behavior on width { enabled: !Notifs.enPause && fen.mouv.actif; SpringAnimation { spring: fen.mouv.raideur; damping: fen.mouv.amortiL; epsilon: fen.mouv.epsilonPx } }
        Behavior on height { enabled: !Notifs.enPause && fen.mouv.actif; SpringAnimation { spring: fen.mouv.raideur; damping: fen.mouv.amortiH; epsilon: fen.mouv.epsilonPx } }
        Behavior on radius { enabled: !Notifs.enPause && fen.mouv.actif; NumberAnimation { duration: fen.mouv.duree; easing.type: fen.mouv.courbe } }
        onWidthChanged: fen.revenue()
        onHeightChanged: fen.revenue()
        // Lanceur : son contenu apparaît avec la largeur de l'île (0 à 260 px, 1 à 400 px), et la pilule ne s'efface qu'à
        // mesure : l'île n'est jamais une forme vide pendant qu'elle s'étire (un « carré noir » quand la pilule partait en
        // 90 ms et le lanceur n'apparaissait qu'au-delà de sa taille). Suit le ressort image par image : rien de plus lent.
        // Géométrie pure, aussi à la fermeture : la pilule et le lanceur suivent la largeur dans les deux sens
        readonly property real etirementRecherche: Math.max(0, Math.min(1, (width - 260) / 140))
        // Retour du Spotlight vers la pilule (pas vers une page : alors l'île reste ouverte)
        readonly property bool retourSpot: retourRecherche.running && !fen.ouverte && !fen.banniere && !fen.enCarte

        Compact {
            id: compact
            // Toujours sur la ligne du haut : au survol, l'île grandit vers le bas (progression) et des deux côtés (loupe)
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width
            height: fen.ligne
            // Un texte qui s'allonge (étape d'un agent) est là tout de suite, l'île le rejoint avec son ressort : le contenu
            // se réduit le temps qu'elle grandisse, au lieu d'être rogné des deux côtés (« 6:50 » ; long avec ILE_ANIM=doux)
            // Contenu de 32 px ou moins (forme « point ») ou largeur pas encore connue : échelle 1, jamais NaN ni 0 au repos
            scale: !(compact.largeur > 32) ? 1 : Math.max(0, Math.min(1, (ile.width - 32) / (compact.largeur - 32)))
            visible: !ile.pointFerme
            opacity: fen.recherche ? (fen.spotDepuisPilule ? 1 - ile.etirementRecherche : 0)
                     : (ile.retourSpot ? 1 - ile.etirementRecherche : (fen.ouverte || fen.banniere || fen.enCarte ? 0 : 1))
            Behavior on opacity { enabled: !Notifs.enPause && !fen.recherche && !ile.retourSpot; NumberAnimation { duration: fen.ouverte || fen.banniere || fen.enCarte ? 90 : 220; easing.type: Easing.OutCubic } }
        }
        SurvolIle {
            id: survolIle
            anchors.fill: parent
            montre: fen.survolee
            ligne: fen.ligne
            mouv: fen.mouv
            largeurRepos: compact.largeur
        }

        // Spotlight : longue capsule de recherche
        // Chargés seulement quand ils servent (mémoire), gardés le temps de l'animation de fermeture
        Loader {
            id: spot
            readonly property int hauteurVoulue: item ? item.hauteurVoulue : 136      // saisie, onglets et pied
            // Travail en cours après la fermeture (appli lancée suivie…) : reste chargé. Recopié par un signal, pas lu
            // directement sur item (active dépendrait de item, qui dépend de active : boucle de liaisons)
            property bool occupe: false
            anchors.fill: parent
            active: fen.recherche || fen.pleinEcran || occupe     // pleinEcran : tant que l'île est encore large
            sourceComponent: Recherche {
                actif: fen.recherche
                opacity: fen.recherche || ile.retourSpot ? ile.etirementRecherche * fen.fonduSpot : 0
                visible: opacity > 0.01
                // Sortie vers une page, une bannière ou une carte : l'île reste large, le contenu s'efface en 120 ms au lieu de sauter
                Behavior on opacity { enabled: !Notifs.enPause && !fen.recherche && !ile.retourSpot; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
            }
        }
        Connections {
            target: spot.item
            ignoreUnknownSignals: true
            function onOccupeChanged() { spot.occupe = spot.item ? spot.item.occupe : false }
        }

        Loader {
            anchors.fill: parent
            active: fen.banniere || (garderBanniere.running && !Notifs.enPause && !Partage.silence)    // en pause ou écran partagé : retirée tout de suite
            sourceComponent: Banniere {
                opacity: fen.banniere && ile.height > fen.hauteurBanniere * 0.7 ? 1 : 0
                visible: opacity > 0.01
                Behavior on opacity { NumberAnimation { duration: fen.banniere ? 180 : 90; easing.type: Easing.OutCubic } }
            }
        }
        Timer { id: garderBanniere; interval: 400 }
        Loader {
            anchors.fill: parent
            active: fen.demandeClaude || garderDemande.running
            sourceComponent: DemandeClaude {
                opacity: fen.demandeClaude && ile.height > fen.hauteurDemande * 0.7 ? 1 : 0
                visible: opacity > 0.01
                Behavior on opacity { NumberAnimation { duration: fen.demandeClaude ? 180 : 90; easing.type: Easing.OutCubic } }
            }
        }
        Timer { id: garderDemande; interval: 400 }
        // Confirmation du mode graphique (ConfirmationGpu.qml), gardée le temps de la fermeture
        Loader {
            id: chargeurGpu
            anchors.fill: parent
            active: fen.confirmGpu || garderGpu.running
            sourceComponent: ConfirmationGpu {
                opacity: fen.confirmGpu && ile.height > fen.hauteurGpu * 0.7 ? 1 : 0
                visible: opacity > 0.01
                Behavior on opacity { enabled: !Reglages.sobre; NumberAnimation { duration: fen.confirmGpu ? 180 : 90; easing.type: Easing.OutCubic } }
            }
        }
        Timer { id: garderGpu; interval: 400 }
        // Confirmation d'une action de JARVIS sur ce PC (ConfirmationNoeud.qml), gardée le temps de la fermeture
        Loader {
            id: chargeurNoeud
            anchors.fill: parent
            active: fen.confirmNoeud || garderNoeud.running
            sourceComponent: ConfirmationNoeud {
                opacity: fen.confirmNoeud && ile.height > fen.hauteurNoeud * 0.7 ? 1 : 0
                visible: opacity > 0.01
                Behavior on opacity { enabled: !Reglages.sobre; NumberAnimation { duration: fen.confirmNoeud ? 180 : 90; easing.type: Easing.OutCubic } }
            }
        }
        Timer { id: garderNoeud; interval: 400 }
        // Bandeau de la session de confiance de JARVIS (SessionNoeud.qml), gardé le temps de la fermeture
        Loader {
            id: chargeurSession
            anchors.fill: parent
            active: fen.sessionNoeud || garderSession.running
            sourceComponent: SessionNoeud {
                opacity: fen.sessionNoeud && ile.height > fen.hauteurSession * 0.7 ? 1 : 0
                visible: opacity > 0.01
                Behavior on opacity { enabled: !Reglages.sobre; NumberAnimation { duration: fen.sessionNoeud ? 180 : 90; easing.type: Easing.OutCubic } }
            }
        }
        Timer { id: garderSession; interval: 400 }
        Connections { target: fen; function onSessionNoeudChanged() { if (!fen.sessionNoeud) garderSession.restart() } }
        Connections { target: fen; function onConfirmNoeudChanged() { if (!fen.confirmNoeud) garderNoeud.restart() } }
        Connections { target: fen; function onConfirmGpuChanged() { if (!fen.confirmGpu) garderGpu.restart() } }
        Connections { target: fen; function onDemandeClaudeChanged() { if (!fen.demandeClaude) garderDemande.restart() } }
        Connections { target: fen; function onBanniereChanged() { if (!fen.banniere) garderBanniere.restart() } }

        MouseArea {
            id: appuiPilule
            anchors.fill: parent
            enabled: !fen.ouverte && !fen.banniere && !fen.enCarte && !fen.pilCachee
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onPressedChanged: {
                attenteSurvol.stop()
                // onClicked doit finir avant de décider si le survol peut reprendre (relâchement ou annulation).
                if (!pressed) Qt.callLater(() => {
                    if (!pressed && !fen.ouverte && survol.hovered) attenteSurvol.restart()
                })
            }
            onPressed: e => fen.noterAppui(this, e)
            onClicked: e => e.button === Qt.RightButton ? Etat.lecturePause()
                            // Loupe de l'île survolée : la recherche part de l'île, au même endroit que Super + R
                            : (survolIle.surLoupe(e.x, e.y) ? Etat.chercher(fen.modelData.name)
                            : (compact.surLecture(e.x, e.y) ? Etat.lecturePause()
                            : (Etat.enregistre ? Etat.arreterVideo()
                               // « Bonjour » au réveil : un clic ouvre le résumé
                               : (Resume.actif && !Resume.ouvert && Etat.activiteType === "" ? Resume.ouvrir(fen.modelData.name)
                               // « Terminée » / « Échec » d'une commande longue : retour à son terminal
                               : (VpnEtat.indicateur && compact.surVpn(e.x, e.y) ? VpnEtat.demanderPanneau()
                               : (compact.surCloud(e.x, e.y) ? CloudEtat.basculerPanneau()
                               // « Envoyer au cloud » d'un téléchargement fini : le panneau avec ce fichier, rien ne part encore
                               : (compact.surEnvoiTelechargement(e.x, e.y) ? (CloudEtat.recevoirTelechargement(Etat.dossierTel, Etat.telechargeFini) && CloudEtat.ouvrirPanneau())
                               : (Etat.activiteType === "telechargement-fini" && Etat.dossierTel !== "" ? Etat.ouvrirTelechargements()
                               : (Etat.activiteType === "terminal-fini" && Terminal.fini ? Terminal.aller(Terminal.fini.pid)
                               // Un agent t'attend dans son terminal : sa question, directement ; sinon fen.clicPilule()
                               : (Agents.ouvrirAttente(fen.modelData.name) || fen.clicPilule()))))))))))
            onWheel: w => Etat.reglerVolume(Etat.volume + (w.angleDelta.y > 0 ? 0.05 : -0.05))
        }

        // Des fichiers glissés sur l'île FERMÉE (Cloud JARVIS actif et associé) : cadre d'accent, puis au lâcher le panneau
        // s'ouvre avec les fichiers reçus ; rien ne part avant « Envoyer ici ». Copie seulement. L'île ouverte (la page
        // JARVIS et ses pièces jointes) garde son propre dépôt
        DropArea {
            id: depotCloud
            objectName: "nc-cloud-depot"
            anchors.fill: parent
            enabled: CloudEtat.actif && CloudEtat.associe && !fen.ouverte && !fen.banniere && !fen.enCarte && !fen.pilCachee
            // Des fichiers (adresses file:///) suivent le dépôt de fichiers ; un texte seul devient une note (rien ne part
            // avant « Enregistrer la note »)
            onEntered: drag => { if (!drag.hasUrls && !drag.hasText) { drag.accepted = false; return } drag.accept(Qt.CopyAction) }
            onDropped: drop => {
                var fichiers = drop.hasUrls && drop.urls.some(u => String(u).startsWith("file:///"))
                if (!fichiers && !drop.hasText) return
                drop.accept(Qt.CopyAction)
                if (fichiers ? CloudEtat.recevoir(drop.urls) : CloudEtat.recevoirTexte(drop.text)) CloudEtat.ouvrirPanneau()
            }
        }
        Rectangle {
            anchors.fill: parent
            radius: ile.radius
            color: "transparent"
            border.width: 2
            border.color: Couleurs.accent
            visible: depotCloud.containsDrag
        }

        // Glisser entre les pages : molette ou deux doigts, partout dans l'île (les curseurs ne prennent pas la molette)
        MouseArea {
            anchors.fill: parent
            enabled: fen.ouverte && fen.points && !fen.recherche
            acceptedButtons: Qt.NoButton
            property real cumul: 0
            property real dernier: 0         // heure du dernier événement : un trou de 200 ms = nouveau geste
            property bool geste: false       // le geste en cours a déjà servi (liste défilée ou page changée)
            onWheel: w => {
                var t = Date.now()
                if (t - dernier > 200) { geste = false; cumul = 0 }
                dernier = t
                var dy = w.pixelDelta.y !== 0 ? w.pixelDelta.y : w.angleDelta.y / 2
                // Un geste ne sert qu'une fois : il fait défiler la liste de la page d'un grand coup, ou, si la liste
                // est déjà au bout (ou qu'il n'y en a pas), change de page. L'élan du pavé tactile ne compte pas.
                if (verrou.running || geste) return
                cumul += dy
                if (Math.abs(cumul) < 30) return
                var page = pages.itemAt(Etat.vue), contenu = page ? page.contenu : null
                if (contenu && contenu.defiler && contenu.defiler(cumul)) { cumul = 0; geste = true; return }
                if (Math.abs(cumul) >= 60) {
                    Etat.changerVue(cumul > 0 ? -1 : 1)
                    cumul = 0
                    geste = true
                    verrou.restart()
                }
            }
            Timer { id: verrou; interval: 300 }
        }

        // Pages empilées : celle de la vue active est à sa place, les autres glissent hors de l'île
        Repeater {
            id: pages
            model: Etat.vues
            Item {
                id: pageIle
                readonly property var contenu: chargeur.item
                required property string modelData
                required property int index
                readonly property size t: fen.tailles[modelData] || fen.tailles.centre
                readonly property bool active: modelData === Etat.vueActive
                // Une page visitée reste prête tant que l'île est ouverte, et les deux voisines de la page affichée sont
                // préparées à l'avance, sans bloquer (asynchrone) : glisser vers elles ne fige plus l'île le temps de les
                // construire (revue PERF-02) ; tout est libéré quand l'île se ferme
                property bool dejaVue: false
                onActiveChanged: if (active) dejaVue = true
                readonly property bool voisine: Math.abs(index - Etat.vue) <= 1
                Connections { target: fen; function onOuverteChanged() { if (!fen.ouverte) pageIle.dejaVue = false } }
                x: (ile.width - t.width) / 2 + 16
                width: Math.max(0, t.width - 32 - (fen.points ? Math.max(22, boutonPage.width + boutonPage.anchors.rightMargin - 16 + 4) : 0))
                height: t.height - 32
                y: 16 + (index - Etat.vue) * (ile.height * 0.6)
                // Glissement seulement d'une page montrée à une autre : à l'ouverture (« page », Spotlight vers une page),
                // la page arrivait d'une place périmée, celle de la dernière page vue, et remontait en apparaissant
                Behavior on y { enabled: fen.pageMontree; SpringAnimation { spring: 3.6; damping: 0.4 } }
                // Le contenu apparaît quand l'île a presque sa taille ; s'efface dès qu'elle se referme ou change de page
                opacity: fen.ouverte && !fen.recherche && active && ile.height > t.height * 0.72 && chargeur.status === Loader.Ready ? 1 : 0
                visible: opacity > 0.01
                onVisibleChanged: if (visible) fen.pageMontree = true
                // Durée relue quand la cible change (targetValue), juste avant le départ du fondu : liée seulement à
                // fen.ouverte et fen.recherche, elle gardait parfois l'ancienne valeur (200 ms au lieu de 80 : la page
                // restait sous le Spotlight qui s'ouvrait par-dessus)
                Behavior on opacity {
                    id: fonduPage
                    NumberAnimation { duration: fonduPage.targetValue > 0 || (fen.ouverte && !fen.recherche) ? 200 : 80; easing.type: Easing.OutCubic }
                }
                Loader {
                    id: chargeur
                    anchors.fill: parent
                    asynchronous: true
                    active: pageIle.visible || pageIle.active || (fen.ouverte && (pageIle.dejaVue || pageIle.voisine))
                    sourceComponent: ({ concentration: pConcentration, musique: pMusique, minuteur: pMinuteur, charge: pCharge, jeu: pJeu, centre: pCentre,
                                        son: pSon, notifications: pNotifs, reseau: pReseau, bluetooth: pBluetooth, systeme: pSysteme,
                                        sante: pSante, calendrier: pCalendrier, claude: pClaude, assistant: pAssistant, meteo: pMeteo, presse: pPresse, fenetres: pFenetres,
                                        appel: pAppel, terminal: pTerminal, resume: pResume })[pageIle.modelData] || pCentre
                }
            }
        }
        Component { id: pAppel; PageAppel {} }
        Component { id: pTerminal; PageTerminal {} }
        Component { id: pResume; PageResume {} }
        Component { id: pConcentration; PageConcentration {} }
        Component { id: pMusique; Musique {} }
        Component { id: pMinuteur; Minuteur {} }
        Component { id: pCharge; Charge {} }
        Component { id: pJeu; Jeu {} }
        Component { id: pCentre; Centre {} }
        Component { id: pSon; Son {} }
        Component { id: pNotifs; PageNotifs {} }
        Component { id: pReseau; PageListe { mode: "wifi" } }
        Component { id: pBluetooth; PageListe { mode: "bluetooth" } }
        Component { id: pSysteme; Systeme {} }
        Component { id: pSante; Sante {} }
        Component { id: pCalendrier; Calendrier {} }
        Component { id: pClaude; Claude {} }
        Component { id: pAssistant; Assistant {} }
        Component { id: pMeteo; Meteo {} }
        Component { id: pPresse; Presse {} }
        Component { id: pFenetres; Fenetres {} }

        // Points de page et ⚙ : ils apparaissent avec la page (pageMontree), en fondu ; dessinés dès l'ouverture, ils
        // tombaient sur la pilule, la bannière ou le lanceur qui s'étiraient encore. Partis tout de suite à la fermeture
        Item {
            anchors.fill: parent
            visible: fen.ouverte && fen.points && opacity > 0.01
            opacity: fen.pageMontree ? 1 : 0
            Behavior on opacity {
                id: fonduCommandes
                NumberAnimation { duration: fonduCommandes.targetValue > 0 ? 200 : 0; easing.type: Easing.OutCubic }
            }

            // Points de page sur le bord droit (comme le Centre de contrôle de l'iPhone)
            NavigationIle {
                anchors.right: parent.right; anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                width: 18; height: Math.max(0, Math.min(parent.height - (ile.retraitCoin > 0 ? 2 * (boutonPage.height + boutonPage.anchors.bottomMargin + 2) : 64), Etat.vues.length * 14))
                pages: Etat.vues; courant: Etat.vue
                onChoisir: nom => Etat.aller(nom)
            }

            // ⚙ : les réglages de la page affichée (fenêtre des réglages sur la bonne section)
            ReglagesIle {
                id: boutonPage
                anchors.right: parent.right; anchors.rightMargin: Math.max(5, ile.retraitCoin)
                anchors.bottom: parent.bottom; anchors.bottomMargin: Math.max(8, ile.retraitCoin)
                vue: Etat.vueActive
                onOuvert: Etat.fermer()
            }
        }

        focus: fen.ouverte
        Keys.onEscapePressed: Etat.fermer()
        Keys.onUpPressed: Etat.changerVue(-1)
        Keys.onDownPressed: Etat.changerVue(1)
    }
}
