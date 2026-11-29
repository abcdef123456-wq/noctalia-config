// Une île par écran, au-dessus de la barre de Noctalia. Ouverte, la navigation et la composition des pages
// suivent le thème ; la molette et les flèches passent entre les vues et l'île prend la taille du contenu.
// Deux activités en même temps (musique + minuteur) : la seconde dans une petite bulle à côté de la pilule.
// Seule la forme de l'île capte la souris ; un clic ailleurs, Échap, Super + C ou un clic sur la pilule la referment.
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "IdentitesIle.js" as Identites
import "CompositionIle.js" as Composition

PanelWindow {
    id: fen
    required property var modelData
    screen: modelData
    signal ouvrirThemes()
    readonly property bool ouverte: Etat.ecranOuvert === modelData.name
    readonly property var mouv: Mouvement.pourEcran(modelData.name)
    readonly property var identite: Identites.pour(Couleurs.themeActif)
    readonly property bool nocturne: !!identite.continu
    readonly property var plan: Composition.pour(Couleurs.themeActif)
    function ouvrirControle() { Etat.ouvrirControle(modelData.name, "accueil") }

    readonly property bool roseAube: PetalePanneaux.roseAube
    readonly property bool retro: PetalePanneaux.retro
    readonly property bool pluieVerte: PetalePanneaux.pluieVerte
    readonly property bool penombre: PetalePanneaux.penombre
    readonly property bool themePapier: PetalePanneaux.themePapier
    readonly property bool ocean: PetalePanneaux.ocean
    readonly property bool matrice: PetalePanneaux.matrice
    readonly property bool foret: PetalePanneaux.foret
    readonly property bool cyberJaune: PetalePanneaux.cyberJaune
    readonly property bool neutre: PetalePanneaux.neutre
    readonly property bool brut: PetalePanneaux.brut
    // Atlas : préfixe des commandes, variante, centre, bord, rayons et largeur du lanceur.
    readonly property var atlas: ({
        "sakura": ["sakura", "petale", .50, "haut", 5, 20, 330],
        "rose-aube": ["rose-aube", "arche", .46, "haut", 13, 18, 320],
        "retro": ["retro", "tube", .48, "bas", 2, 3, 358],
        "pluie-verte": ["pluie-verte", "averse", .25, "haut", 1, 2, 375],
        "papier": ["papier", "feuillet", .24, "sous-barre", 2, 5, 365],
        "ocean": ["ocean", "maree", .56, "bas", 14, 24, 418],
        "matrice": ["matrice", "trame", .27, "haut", 5, 9, 308],
        "everforest": ["foret", "canopee", .50, "haut", 9, 19, 354],
        "cyberjaune": ["cyberjaune", "signal", .76, "bas", 2, 6, 348],
        "clair-neutre": ["neutre", "ligne", .50, "haut", 3, 14, 384],
        "brutaliste": ["brut", "bloc", .50, "haut", 0, 1, 338]
    })[Couleurs.themeActif] ?? null
    readonly property bool atlasRepos: !!atlas && variante === atlas[1] && !ouverte
    readonly property bool ligneAtlas: atlasRepos && capsuleActive
    readonly property bool transitionAtlas: !!atlas && variante === atlas[1] && spotDepuisPilule
        && Couleurs.forme !== "point" && (recherche || ile.retourSpot)
    readonly property bool fondAtlas: ligneAtlas || transitionAtlas || (!!atlas && recherche)
    readonly property bool placeAtlas: !!atlas && Reglages.val("ILE_BANDE", "non") !== "oui"
    readonly property bool basAtlas: placeAtlas && atlas[3] === "bas"
    readonly property real centreX: {
        if (!placeAtlas) return modelData.width / 2
        const marge = Math.min(modelData.width / 2, 224)
        return Math.round(Math.max(marge, Math.min(modelData.width - marge, modelData.width * atlas[2])))
    }
    readonly property real origineX: placeAtlas
        ? Math.max(0, Math.min(modelData.width - width, Math.round(centreX - width / 2)))
        : (modelData.width - width) / 2
    readonly property real origineY: basAtlas ? Math.max(0, modelData.height - height) : 0
    readonly property int margeIle: Reglages.val("ILE_BANDE", "non") === "oui" ? 6
        : placeAtlas && atlas[3] === "sous-barre" ? 42
        : (Number.parseInt(Reglages.val("ILE_Y", "9")) || 9)
          + (brut && placeAtlas ? Math.floor((ligne - hauteurAtlas) / 2) : 0)
    readonly property real yRepos: basAtlas ? modelData.height - margeIle - hauteurPilule
        : !atlasRepos && Couleurs.forme === "encoche" ? 0 : margeIle
    readonly property int rayonAtlas: atlas ? atlas[recherche ? 5 : 4] : 0
    readonly property string variante: {
        if (brut) return "bloc"
        if (neutre) {
            const choix = Reglages.val("ILE_NEUTRE_VARIANTE", "ligne")
            return choix === "cartouche" || choix === "galerie" ? choix : "ligne"
        }
        if (cyberJaune) {
            const choix = Reglages.val("ILE_CYBERJAUNE_VARIANTE", "signal")
            return choix === "balise" || choix === "circuit" ? choix : "signal"
        }
        if (foret) {
            const choix = Reglages.val("ILE_FORET_VARIANTE", "canopee")
            return choix === "sentier" || choix === "clairiere" ? choix : "canopee"
        }
        if (matrice) {
            const choix = Reglages.val("ILE_MATRICE_VARIANTE", "trame")
            return choix === "console" || choix === "noeuds" ? choix : "trame"
        }
        if (ocean) {
            const choix = Reglages.val("ILE_OCEAN_VARIANTE", "maree")
            return choix === "sonar" || choix === "archipel" ? choix : "maree"
        }
        if (themePapier) {
            const choix = Reglages.val("ILE_PAPIER_VARIANTE", "feuillet")
            return choix === "epreuve" || choix === "fiche" ? choix : "feuillet"
        }
        if (penombre) {
            const choix = Reglages.val("ILE_PENOMBRE_VARIANTE", "grue")
            return choix === "pli" || choix === "sceau" ? choix : "grue"
        }
        if (pluieVerte) {
            const choix = Reglages.val("ILE_PLUIE_VERTE_VARIANTE", "averse")
            return choix === "journal" || choix === "colonnes" ? choix : "averse"
        }
        if (retro) {
            const choix = Reglages.val("ILE_RETRO_VARIANTE", "tube")
            return choix === "dos" || choix === "vumetre" ? choix : "tube"
        }
        if (roseAube) {
            const choix = Reglages.val("ILE_ROSE_AUBE_VARIANTE", "arche")
            return choix === "carnet" || choix === "medaillon" ? choix : "arche"
        }
        const choix = Reglages.val("ILE_SAKURA_VARIANTE", "petale")
        return choix === "ticket" || choix === "bourgeons" ? choix : "petale"
    }
    readonly property bool ilotsSepares: variante === "bourgeons" || variante === "medaillon" || variante === "colonnes" || variante === "sceau" || variante === "archipel" || variante === "noeuds"
    // Ne pas recréer la capsule lorsqu'on ouvre ou replie sa carte.
    readonly property bool capsuleActive: PetalePanneaux.actif && (ouverte
        ? !Etat.recherche && (Etat.vueActive === "notifications" || Etat.vueActive === "musique"
            || (!penombre && !themePapier && !ocean && !matrice && !foret && !cyberJaune && !neutre && !brut && Etat.vueActive === "essentiel"))
        : !banniere && !enCarte && Couleurs.forme !== "point" && (compact.mode === "repos" || compact.mode === "musique"))
    readonly property bool capsuleOuverte: ouverte && capsuleActive
    function basculerContexte(nom) {
        if (ouverte && Etat.vueActive === nom) { Etat.fermer(); return }
        Etat.ouvrirContexte(modelData.name, nom)
    }

    // Hauteur de l'île fermée, sur une seule ligne : celle des pastilles de la barre du haut du thème (ILE_LIGNE, écrit
    // par nc-reglages) ; 30 sur la barre de base, dans la bande ILE_BANDE ou sans barre en haut
    readonly property int ligne: Reglages.val("ILE_BANDE", "non") === "oui" ? 30 : (parseInt(Reglages.val("ILE_LIGNE", "30")) || 30)
    readonly property int hauteurAtlas: Math.min(ligne, brut ? 28 : 30)
    readonly property bool volumeThematique: !ouverte && !banniere && !enCarte && compact.volumeThematique
    readonly property bool surfaceThematique: volumeThematique || (PetalePanneaux.actif && banniere)
    readonly property int hauteurPilule: ligneAtlas ? (capsule.item?.hauteurRepos ?? ligne)
        : (themePapier || ocean || foret || cyberJaune || neutre || brut) && capsuleActive ? (capsule.item?.hauteurRepos ?? 34)
        : capsuleActive || volumeThematique ? 30 : ligne
    readonly property real largeurRepos: capsule.item?.largeurRepos
        ?? ((PetalePanneaux.angulaire || themePapier || ocean || foret || neutre) && volumeThematique ? Math.min(compact.largeur, modelData.width) : compact.largeur)

    // Encombrement de la pilule fermée, indépendant des animations et des bulles qui apparaissent à côté.
    readonly property rect obstaclePanneauxRepos: {
        const point = Couleurs.forme === "point"
        const largeur = point ? 10 : largeurRepos
        const h = point ? 10 : hauteurPilule
        const x = Math.floor(centreX - largeur / 2 - 5)
        const haut = basAtlas ? modelData.height - margeIle - h : yRepos
        const y = Math.max(0, Math.floor(haut - 5))
        return Qt.rect(x, y, Math.ceil(largeur + 10), Math.ceil(haut + h + 5) - y)
    }

    // Rectangle réellement occupé à l'échelle de l'écran, pas la surface Wayland (800 px, voire tout l'écran).
    // Réserver la taille cible dès le début du ressort, et la taille courante jusqu'à la fin du repli.
    readonly property rect obstaclePanneaux: {
        if (pilCachee && ile.opacity <= 0) return Qt.rect(0, 0, 0, 0)
        const largeur = Math.max(ile.width, ile.cibleLargeur)
        const gauche = centreX - largeur / 2
        const annexe = pointPrive.montre || pointPrive.visible ? (bulle.montre || bulle.visible ? 52 : 17)
                        : bulle.montre || bulle.visible ? 37 : 0
        const contour = 5
        let droite = gauche + largeur + annexe
        if (bulle.visible) droite = Math.max(droite, origineX + bulle.x + bulle.width)
        if (pointPrive.visible) droite = Math.max(droite, origineX + pointPrive.x + pointPrive.width)
        const x = Math.floor(gauche - contour)
        const haut = basAtlas ? Math.min(ile.yEcran, yRepos + hauteurPilule - ile.cibleHauteur) : ile.yEcran
        const y = Math.max(0, Math.floor(haut - contour))
        return Qt.rect(x, y, Math.ceil(droite + contour) - x,
                       Math.ceil(haut + Math.max(ile.height, ile.cibleHauteur) + contour) - y)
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
            const gauche = ile.xEcran
            let droite = gauche + ile.width
            if (bulle.visible) droite = Math.max(droite, origineX + bulle.x + bulle.width)
            if (pointPrive.visible) droite = Math.max(droite, origineX + pointPrive.x + pointPrive.width)
            ix = gauche - contour
            iy = Math.max(0, ile.yEcran - contour)
            ib = ile.yEcran + ile.height + contour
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
    readonly property string couleursGestes: hexGestes(capsule.item?.papier ?? Couleurs.fond)
        + " " + hexGestes(capsule.item?.accent ?? Couleurs.accent)
    onCouleursGestesChanged: envoyerAncreGestes(false)
    function envoyerAncreGestes(forcer) {
        const l = Couleurs.forme === "point" ? 10 : largeurRepos
        const h = Couleurs.forme === "point" ? 10 : hauteurPilule
        const a = [modelData.name, Math.round(centreX - l / 2),
                   Math.round(basAtlas ? modelData.height - margeIle - h : yRepos), Math.round(l), h].map(String).concat(couleursGestes.split(" "))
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
    // Le bord est fixe pendant l’ouverture et le retour, pour ne pas recréer la surface pendant le ressort.
    anchors {
        top: !fen.basAtlas
        bottom: fen.basAtlas
        left: fen.placeAtlas
    }
    margins {
        left: fen.placeAtlas ? fen.origineX : 0
    }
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
            retourRecherche.stop(); spotDepuisPilule = ile.width <= compact.largeur + survolIle.largeurEnPlus + 1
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
    implicitHeight: pleinEcran ? modelData.height : Math.min(modelData.height, grande ? 700 : hauteurCoucheRepos)
    readonly property int hauteurCoucheRepos: Math.max(56, margeIle + hauteurPilule + 5)
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "nc-ile"
    // Recherche : le clavier va tout de suite à l'île ; sinon seulement quand on clique dedans
    WlrLayershell.keyboardFocus: recherche ? WlrKeyboardFocus.Exclusive : (ouverte ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None)
    readonly property bool recherche: ouverte && Etat.recherche
    // Pilule cachée le temps que le lanceur (Code.qml) sort d'elle : ni survol ni clic ne l'activent (le clic est avalé)
    readonly property bool pilCachee: Etat.lanceurFondu === modelData.name
    // La ligne de référence se déploie aussi au survol ; les variantes gardent leurs propres commandes.
    property bool survolTenu: false
    readonly property bool survolee: survolTenu && (!capsuleActive || ligneAtlas) && !surfaceThematique
        && !ouverte && !banniere && !enCarte && !pilCachee
    readonly property real hauteurSurvol: survolee ? survolIle.hauteurEnPlus : 0
    mask: masqueIle
    Region {
        id: masqueIle
        item: fen.recherche ? fondClic : (capsule.item?.zonePrincipale ?? ile)
        Region { item: bulle }
        Region { item: capsule.item?.zoneContexte ?? null }
        Region { item: capsule.item?.zoneCarte ?? null }
    }

    // Clic hors de l'île : elle se referme. Activé un instant après l'ouverture : en recherche, l'île prend le clavier
    // en même temps, et Hyprland annulait la prise aussitôt (l'île se refermait seule)
    HyprlandFocusGrab {
        windows: [fen]
        active: fen.ouverte && prise.prete
        onCleared: Etat.fermer()
    }
    Timer {
        id: prise
        property bool prete: false
        interval: 120
        onTriggered: prete = true
    }
    onOuverteChanged: { prise.prete = false; if (ouverte) prise.restart() }

    // Le bandeau décoratif reste au-dessus des pages. La navigation occupe un autre bord selon le thème.
    readonly property bool multiPages: Etat.vues.length > 1
    readonly property bool reglagesPage: Etat.vueActive !== "essentiel"
    readonly property var disposition: Composition.cadre(plan, modelData.width, multiPages, reglagesPage)
    function adaptee(nom, mini) { return Math.max(mini, Math.min(548, Etat.hauteurs[nom] || mini)) }
    readonly property var hauteurs: ({
        essentiel: Math.max(0, Etat.hauteurs.essentiel ?? 0), musique: 66,
        minuteur: Etat.minuteurFin > 0 ? 118 : 302, charge: adaptee("charge", 108),
        centre: adaptee("centre", 462), son: adaptee("son", 268), reseau: adaptee("reseau", 228),
        bluetooth: adaptee("bluetooth", 188), notifications: adaptee("notifications", 168),
        systeme: 568, sante: adaptee("sante", 268), calendrier: adaptee("calendrier", 378),
        claude: adaptee("claude", 148), assistant: 530, meteo: 298, presse: adaptee("presse", 168),
        fenetres: adaptee("fenetres", 128), appel: adaptee("appel", 118), terminal: adaptee("terminal", 118),
        resume: adaptee("resume", 138), concentration: adaptee("concentration", 228)
    })
    readonly property real margeScene: scene.item ? scene.item.implicitHeight + 8 : 0
    readonly property real hautContenu: disposition.haut + (disposition.bord === "haut" ? disposition.bande : 0)
    readonly property real retraitGauche: disposition.bord === "gauche" && disposition.rail > 0 ? disposition.rail + 12 : 0
    readonly property real retraitDroit: disposition.bord === "droite" && disposition.rail > 0 ? disposition.rail + 12 : (points ? 18 : 0)
    readonly property real hauteurPage: Math.min(hauteurs[Etat.vueActive] ?? hauteurs.essentiel,
        Math.max(0, Math.min(620, modelData.height - margeIle - 8) - disposition.surHauteur - margeScene))
    readonly property real largeurRecherche: Math.min(modelData.width, atlas?.[6] ?? 438)
    readonly property size taille: recherche ? Qt.size(largeurRecherche,
        Math.min(spot.hauteurVoulue, Math.max(1, modelData.height - margeIle - 5)))
        : capsule.item ? Qt.size(capsule.item.implicitWidth, capsule.item.implicitHeight)
        : Qt.size(disposition.largeur, hauteurPage + disposition.surHauteur + margeScene)
    readonly property bool points: Etat.vues.length > 4 && !recherche && !disposition.lateral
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
            // dessous (un bouton de la barre, une fenêtre…) et le déclenchait
            onReleased: Etat.fermer()
        }
    }
    Rectangle {
        id: pointPrive
        readonly property bool montre: !fen.ouverte && !fen.banniere && !fen.enCarte && !fen.pilCachee && (Etat.microActif || Etat.cameraActive)
                                       && !retour.running && !retourRecherche.running      // pas avant que l'île ait fini de rétrécir
        x: ile.x + ile.width + (bulle.montre ? 44 : 9)
        y: ile.y + fen.hauteurPilule / 2 - height / 2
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
        y: ile.y + (fen.hauteurPilule - height) / 2; width: 30; height: 30; radius: 15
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
        MouseArea { anchors.fill: parent; onClicked: { Etat.basculer(fen.modelData.name, false); Etat.aller(bulle.minuteur ? "minuteur" : (bulle.terminal ? "terminal" : "claude")) } }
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
            visible: !fen.fondAtlas && !fen.capsuleActive && !fen.surfaceThematique && !ile.fondDessine && opacity > 0.01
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
        visible: !fen.fondAtlas && !fen.capsuleActive && !fen.surfaceThematique && !ile.fondDessine && opacity > 0.01
        Behavior on opacity { enabled: !Notifs.enPause && fen.mouv.actif; NumberAnimation { duration: fen.mouv.dureeContour } }
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Couleurs.contour === "discret" ? Qt.alpha(Couleurs.accent, 0.45) : Couleurs.degrade[0] }
            GradientStop { position: 0.5; color: Couleurs.contour === "discret" ? Qt.alpha(Couleurs.accent, 0.45) : Couleurs.degrade[1] }
            GradientStop { position: 1; color: Couleurs.contour === "discret" ? Qt.alpha(Couleurs.accent, 0.45) : Couleurs.degrade[2] }
        }
    }

    // L'encoche et les formes choisies à la main restent prioritaires dans les modes spéciaux ou personnalisés.
    Rectangle {
        objectName: "nc-ile-fond-compact"
        anchors.fill: ile
        radius: ile.radius
        color: fen.surfaceThematique ? PetalePanneaux.papier : ile.color
        opacity: ile.opacity
        visible: !fen.fondAtlas && !fen.capsuleActive && !ile.fondDessine && (fen.surfaceThematique || ile.pointFerme || Couleurs.forme !== "encoche")
        border.width: fen.surfaceThematique || Couleurs.forme === "cadre" ? 1 : 0
        border.color: fen.surfaceThematique ? PetalePanneaux.filet : Couleurs.accent
    }
    FormeIle {
        anchors.fill: ile
        visible: !fen.fondAtlas && !fen.capsuleActive && !fen.surfaceThematique && !ile.fondDessine && Couleurs.forme === "encoche"
        opacity: ile.opacity
        rayon: ile.radius
        couleur: ile.color
    }
    Loader {
        anchors.fill: ile
        active: !fen.fondAtlas && !fen.capsuleActive && (ile.fondDessine || ile.pageIdentite)
        opacity: ile.opacity
        sourceComponent: HabillageIle {
            plan: fen.identite
            pigment: scene.item?.papier?.accent ?? Couleurs.accent
            encre: scene.item?.papier?.ink ?? Couleurs.texte
            page: ile.pageIdentite
            dessinerFond: ile.fondDessine
            fond: ile.color
            contour: cadre.opacity * cadre.e
            lueur: Couleurs.lueur && (fen.ouverte || Couleurs.contourFermee)
        }
    }
    Rectangle {
        objectName: "nc-ile-fond-atlas"
        anchors.fill: ile
        visible: fen.fondAtlas && !fen.pilCachee
        color: PetalePanneaux.papier
        radius: fen.rayonAtlas
        border.width: fen.recherche || (!fen.neutre && !fen.brut) ? 1 : 0
        border.color: PetalePanneaux.filet
    }

    Item {
        id: ile
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: fen.centreX - fen.origineX - parent.width / 2
        anchors.alignWhenCentered: !fen.capsuleActive || !fen.ilotsSepares
        y: fen.basAtlas ? parent.height - height - fen.margeIle
            : !fen.fondAtlas && !fen.capsuleActive && !fen.surfaceThematique && Couleurs.forme === "encoche" ? 0 : fen.margeIle
        readonly property real xEcran: fen.origineX + x
        readonly property real yEcran: fen.origineY + y
        // Tailles voulues (le ressort y mène width et height) : lues par fen.revenue()
        // Forme « point » : fermée, l'île n'est qu'un point plein d'accent de 10 px (ouverte, bannière ou carte : comme d'habitude)
        // Survolé, le point redevient l'île d'une ligne, agrandie comme les autres formes
        readonly property bool pointFerme: Couleurs.forme === "point" && !fen.ouverte && !fen.enCarte && !fen.banniere && !fen.confirmGpu
                                           && !fen.confirmNoeud && !fen.demandeClaude && !fen.sessionNoeud && !fen.recherche && !fen.survolee
        readonly property bool pageIdentite: fen.ouverte && !fen.recherche && width >= 240 && height >= 76
        readonly property bool geometrieManuelle: {
            const rayon = Reglages.valeurs["ILE_RAYON"]
            return !!Reglages.valeurs["ILE_FORME"] || (!!rayon && rayon !== "auto")
        }
        readonly property bool fondDessine: !fen.surfaceThematique && !geometrieManuelle && (fen.nocturne
            ? (!pointFerme && !fen.recherche && !fen.banniere && !fen.enCarte
                && (fen.ouverte || retour.running || (height >= 22 && height <= 40)))
            : (pageIdentite || (!fen.grandeVoulue && !pointFerme && width >= 100 && height >= 24 && height <= 36)))
        readonly property real cibleLargeur: fen.ouverte ? fen.taille.width
            : fen.enCarte ? 460 : fen.banniere ? ((PetalePanneaux.angulaire || fen.themePapier || fen.ocean || fen.foret || fen.neutre) ? Math.min(440, fen.modelData.width) : 440) : pointFerme ? 10
            : fen.largeurRepos + (fen.survolee ? survolIle.largeurEnPlus : 0)
        readonly property real cibleHauteur: fen.ouverte ? fen.taille.height
            : fen.confirmGpu ? fen.hauteurGpu : fen.confirmNoeud ? fen.hauteurNoeud
            : fen.demandeClaude ? fen.hauteurDemande : fen.sessionNoeud ? fen.hauteurSession
            : fen.banniere ? fen.hauteurBanniere : pointFerme ? 10 : fen.hauteurPilule + fen.hauteurSurvol
        property real largeurCapsule: cibleLargeur
        property real hauteurCapsule: cibleHauteur
        width: fen.capsuleActive ? Math.min(fen.modelData.width, largeurCapsule) : cibleLargeur
        height: fen.capsuleActive ? hauteurCapsule : cibleHauteur
        // La page a 16 px de marge. Dans un quart de cercle, le retrait diagonal
        // minimal vaut r × (1 − 1/√2). Garder ses quatre coins dans le fond.
        // Seulement au-delà du rayon d'origine des pages (42) : en dessous, ⚙ et la navigation gardent leur
        // place d'avant, au pixel près (rendus de référence).
        readonly property real retraitCoin: {
            const retrait = Math.ceil(radius * (1 - Math.SQRT1_2))
            return retrait > Math.ceil(42 * (1 - Math.SQRT1_2)) ? retrait : 0
        }
        readonly property real rayonTheme: Couleurs.rayon(fen.ouverte ? (fen.recherche ? 28 : 42) : (fen.banniere || fen.enCarte ? 32 : (pointFerme ? 100 : fen.hauteurPilule / 2)), cibleLargeur, cibleHauteur)
        readonly property real radius: fen.fondAtlas ? fen.rayonAtlas : fen.brut && fen.surfaceThematique ? 0
            : (PetalePanneaux.angulaire || fen.themePapier) && fen.surfaceThematique ? (fen.banniere ? 4 : 3) : rayonAnime
        property real rayonAnime: fen.surfaceThematique ? (fen.banniere ? 22 : fen.hauteurPilule / 2)
            : fen.ouverte && !fen.recherche ? Math.min(rayonTheme, 16 / (1 - Math.SQRT1_2)) : rayonTheme
        property color color: fen.fondAtlas || fen.surfaceThematique ? PetalePanneaux.papier : (fen.ouverte ? scene.item?.papier?.paper : null)
            ?? (pointFerme ? Couleurs.accent : Couleurs.forme === "cadre"
            ? Qt.alpha(Couleurs.fond, 0.72) : Qt.alpha(Couleurs.fond, Couleurs.verre))
        opacity: fen.pilCachee ? 0 : 1
        // Pilule au repos, fermée et à sa taille : le lanceur peut partir d'elle (LanceurFondu.qml)
        readonly property bool auRepos: !fen.ouverte && !fen.banniere && !fen.enCarte && Math.abs(width - cibleLargeur) < 1
                                        && Math.abs(height - cibleHauteur) < 1 && cibleHauteur === fen.hauteurPilule
        Component.onCompleted: Etat.enregistrerPilule(fen.modelData.name, ile)
        Component.onDestruction: Etat.oublierPilule(fen.modelData.name, ile)

        // Survol : après 120 ms sur l'île (juste passer dessus vers la barre ne l'agrandit pas) ; repliée dès la sortie
        HoverHandler {
            id: survol
            enabled: (!fen.capsuleActive || fen.ligneAtlas) && !fen.surfaceThematique && Reglages.val("ILE_SURVOL", "oui") !== "non" && !fen.pilCachee
            onHoveredChanged: if (hovered) attenteSurvol.restart(); else { attenteSurvol.stop(); fen.survolTenu = false }
        }
        Timer {
            id: attenteSurvol
            interval: 120
            onTriggered: fen.survolTenu = survol.hovered
        }
        Behavior on color { enabled: !fen.surfaceThematique && !Notifs.enPause && fen.mouv.actif; ColorAnimation { duration: fen.mouv.duree } }
        // Chaque îlot découpe son propre fond, indépendamment de l'enveloppe animée.
        clip: !fen.capsuleActive || !fen.ilotsSepares
        // Émail (île fermée : pilule, survol, bannière, carte) : lumière douce en haut et reflet fin sur l'arête, aux
        // couleurs du thème (Couleurs.qml) ; statique, sans flou ni contour. Ouverte, les pages gardent leur fond
        Rectangle {
            anchors.fill: parent
            radius: ile.radius
            visible: !fen.fondAtlas && !fen.capsuleActive && !fen.surfaceThematique && !ile.fondDessine && opacity > 0.01
                && (Couleurs.forme === "pilule" || Couleurs.forme === "rectangle")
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
        readonly property bool animer: !Notifs.enPause && fen.mouv.actif
        readonly property int dureeCapsule: Math.round(fen.mouv.duree * (fen.capsuleOuverte ? .925 : .86))
        Behavior on largeurCapsule { enabled: ile.animer && fen.capsuleActive; NumberAnimation { duration: ile.dureeCapsule; easing.type: Easing.OutCubic } }
        Behavior on hauteurCapsule { enabled: ile.animer && fen.capsuleActive; NumberAnimation { duration: ile.dureeCapsule; easing.type: Easing.OutCubic } }
        Behavior on width { enabled: ile.animer && !fen.capsuleActive; SpringAnimation { spring: fen.mouv.raideur; damping: fen.mouv.amortiL; epsilon: fen.mouv.epsilonPx } }
        Behavior on height { enabled: ile.animer && !fen.capsuleActive; SpringAnimation { spring: fen.mouv.raideur; damping: fen.mouv.amortiH; epsilon: fen.mouv.epsilonPx } }
        Behavior on rayonAnime {
            enabled: ile.animer && !(PetalePanneaux.angulaire && fen.surfaceThematique)
            NumberAnimation { duration: fen.mouv.duree; easing.type: fen.mouv.courbe }
        }
        onWidthChanged: fen.revenue()
        onHeightChanged: fen.revenue()
        // Lanceur : son contenu apparaît avec la largeur de l'île (0 à 260 px, 1 à 400 px), et la pilule ne s'efface qu'à
        // mesure : l'île n'est jamais une forme vide pendant qu'elle s'étire (un « carré noir » quand la pilule partait en
        // 90 ms et le lanceur n'apparaissait qu'au-delà de sa taille). Suit le ressort image par image : rien de plus lent.
        // Géométrie pure, aussi à la fermeture : la pilule et le lanceur suivent la largeur dans les deux sens
        readonly property real etirementRecherche: (fen.atlas || fen.largeurRecherche < 400)
            ? Math.max(0, Math.min(1, (width - fen.largeurRecherche * .65) / Math.max(1, fen.largeurRecherche * .35)))
            : Math.max(0, Math.min(1, (width - 260) / 140))
        // Retour du Spotlight vers la pilule (pas vers une page : alors l'île reste ouverte)
        readonly property bool retourSpot: retourRecherche.running && !fen.ouverte && !fen.banniere && !fen.enCarte

        Compact {
            id: compact
            // Toujours sur la ligne du haut : au survol, l'île grandit vers le bas (progression) et des deux côtés (loupe)
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width
            height: fen.hauteurPilule
            // Un texte qui s'allonge (étape d'un agent) est là tout de suite, l'île le rejoint avec son ressort : le contenu
            // se réduit le temps qu'elle grandisse, au lieu d'être rogné des deux côtés (« 6:50 » ; long avec ILE_ANIM=doux)
            // Contenu de 32 px ou moins (forme « point ») ou largeur pas encore connue : échelle 1, jamais NaN ni 0 au repos
            scale: !(compact.largeur > 32) ? 1 : Math.max(0, Math.min(1, (ile.width - 32) / (compact.largeur - 32)))
            visible: !ile.pointFerme && !fen.capsuleActive && !fen.transitionAtlas
            opacity: fen.recherche ? (fen.spotDepuisPilule ? 1 - ile.etirementRecherche : 0)
                     : (ile.retourSpot ? 1 - ile.etirementRecherche : (fen.ouverte || fen.banniere || fen.enCarte ? 0 : 1))
            Behavior on opacity { enabled: !Notifs.enPause && !fen.recherche && !ile.retourSpot; NumberAnimation { duration: fen.ouverte || fen.banniere || fen.enCarte ? 90 : 220; easing.type: Easing.OutCubic } }
        }
        SurvolIle {
            id: survolIle
            anchors.fill: parent
            montre: fen.survolee
            ligne: fen.hauteurPilule
            atlas: fen.ligneAtlas
            z: fen.ligneAtlas ? 1 : 0
            onChercher: Etat.chercher(fen.modelData.name)
            mouv: fen.mouv
        }

        Loader {
            id: capsule
            anchors.fill: parent
            active: fen.capsuleActive || fen.transitionAtlas
            enabled: !fen.pilCachee && !fen.recherche
            opacity: fen.transitionAtlas ? 1 - ile.etirementRecherche : 1
            sourceComponent: fen.ligneAtlas || fen.transitionAtlas ? capsuleAtlas
                : fen.brut ? capsuleBrut : fen.neutre ? capsuleNeutre : fen.cyberJaune ? capsuleCyberJaune : fen.foret ? capsuleForet
                : fen.matrice ? capsuleMatrice : fen.ocean ? capsuleOcean : fen.themePapier ? capsulePapier
                : fen.penombre ? capsulePenombre : fen.pluieVerte ? capsulePluieVerte
                : fen.retro ? capsuleRetro : fen.roseAube ? capsuleRoseAube : capsuleSakura
        }
        Connections {
            target: capsule.item
            function onBasculerPage(nom) { fen.basculerContexte(nom) }
            function onReplier() { Etat.fermer() }
            function onOuvrirControle() { fen.ouvrirControle() }
        }
        Component {
            id: capsuleAtlas
            IleAtlas {
                objectName: fen.roseAube || Couleurs.themeActif === "sakura" ? prefixe.slice(0, -1) : prefixe + variante
                prefixe: "nc-" + (fen.atlas?.[0] ?? "") + "-"
                variante: fen.variante
                page: ""
                hauteurRepos: fen.hauteurAtlas
                rayon: fen.atlas?.[4] ?? 0
                enBas: fen.basAtlas && fen.transitionAtlas
                encadree: fen.brut || fen.cyberJaune || fen.retro
                invite: fen.pluieVerte
                largeurMax: Math.max(1, Math.min(800, fen.modelData.width))
            }
        }
        Component {
            id: capsuleSakura
            IleSakura {
                variante: fen.variante
                page: fen.capsuleOuverte ? Etat.vueActive : ""
                largeurMax: Math.max(1, Math.min(800, fen.modelData.width))
            }
        }
        Component {
            id: capsuleRoseAube
            IleRoseAube {
                variante: fen.variante
                page: fen.capsuleOuverte ? Etat.vueActive : ""
                largeurMax: Math.max(1, Math.min(800, fen.modelData.width))
            }
        }
        Component {
            id: capsuleRetro
            IleRetro {
                variante: fen.variante
                page: fen.capsuleOuverte ? Etat.vueActive : ""
                largeurMax: Math.max(1, Math.min(800, fen.modelData.width))
            }
        }
        Component {
            id: capsulePluieVerte
            IlePluieVerte {
                variante: fen.variante
                page: fen.capsuleOuverte ? Etat.vueActive : ""
                largeurMax: Math.max(1, Math.min(800, fen.modelData.width))
            }
        }
        Component {
            id: capsulePenombre
            IlePenombre {
                variante: fen.variante
                page: fen.capsuleOuverte ? Etat.vueActive : ""
                largeurMax: Math.max(1, Math.min(800, fen.modelData.width))
            }
        }
        Component {
            id: capsulePapier
            IlePapier {
                variante: fen.variante
                page: fen.capsuleOuverte ? Etat.vueActive : ""
                largeurMax: Math.max(1, Math.min(800, fen.modelData.width))
            }
        }
        Component {
            id: capsuleOcean
            IleOcean {
                variante: fen.variante
                page: fen.capsuleOuverte ? Etat.vueActive : ""
                largeurMax: Math.max(1, Math.min(800, fen.modelData.width))
            }
        }
        Component {
            id: capsuleMatrice
            IleMatrice {
                variante: fen.variante
                page: fen.capsuleOuverte ? Etat.vueActive : ""
                largeurMax: Math.max(1, Math.min(800, fen.modelData.width))
            }
        }
        Component {
            id: capsuleForet
            IleForet {
                variante: fen.variante
                page: fen.capsuleOuverte ? Etat.vueActive : ""
                largeurMax: Math.max(1, Math.min(800, fen.modelData.width))
            }
        }
        Component {
            id: capsuleCyberJaune
            IleCyberJaune {
                variante: fen.variante
                page: fen.capsuleOuverte ? Etat.vueActive : ""
                largeurMax: Math.max(1, Math.min(800, fen.modelData.width))
            }
        }
        Component {
            id: capsuleNeutre
            IleNeutre {
                variante: fen.variante
                page: fen.capsuleOuverte ? Etat.vueActive : ""
                largeurMax: Math.max(1, Math.min(800, fen.modelData.width))
            }
        }
        Component {
            id: capsuleBrut
            IleBrut {
                variante: fen.variante
                page: fen.capsuleOuverte ? Etat.vueActive : ""
                largeurMax: Math.max(1, Math.min(800, fen.modelData.width))
            }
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
                enabled: fen.recherche
                atlas: !!fen.atlas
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
                Behavior on opacity {
                    enabled: !PetalePanneaux.angulaire || ile.animer
                    NumberAnimation { duration: fen.banniere ? 180 : 90; easing.type: Easing.OutCubic }
                }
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
            anchors.fill: parent
            enabled: !fen.capsuleActive && !fen.ouverte && !fen.banniere && !fen.enCarte && !fen.pilCachee
            acceptedButtons: Qt.LeftButton | Qt.RightButton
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
                               // Un agent t'attend dans son terminal : sa question, directement
                               : (Agents.ouvrirAttente(fen.modelData.name) || Etat.basculer(fen.modelData.name, false)))))))))))
        }

        // La molette est commune aux pilules fermées, sans intercepter leurs clics.
        MouseArea {
            anchors.fill: parent
            enabled: !fen.ouverte && !fen.banniere && !fen.enCarte && !fen.pilCachee
            acceptedButtons: Qt.NoButton
            onWheel: w => {
                const dy = w.angleDelta.y
                w.accepted = dy !== 0
                if (dy) Etat.reglerVolume(Etat.volume + (dy > 0 ? 0.05 : -0.05))
            }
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
            enabled: !fen.capsuleActive && fen.ouverte && fen.multiPages && !fen.recherche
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

        // La navigation reste cliquable sur le bord propre au thème, séparée du contenu des pages.
        EnteteIle {
            id: barreEntete
            objectName: "nc-ile-entete"
            lateral: fen.disposition.lateral
            style: fen.plan.onglets
            papier: scene.item?.papier ?? null
            x: (ile.width - fen.disposition.largeur) / 2 + (fen.disposition.bord === "droite" ? fen.disposition.largeur - width - 14 : 16)
            y: fen.disposition.bord === "bas" ? ile.height - height - fen.disposition.bas : fen.disposition.haut
            width: lateral ? fen.disposition.rail : Math.max(0, fen.disposition.largeur - 32)
            height: lateral ? Math.max(0, ile.height - fen.disposition.haut - fen.disposition.bas) : fen.disposition.bande
            z: 1
            pages: Etat.vues
            active: Etat.vueActive
            nonLues: Partage.silence ? 0 : Notifs.nonLues
            opacity: !fen.capsuleActive && fen.ouverte && !fen.recherche && fen.multiPages && ile.height > fen.taille.height * 0.65 ? 1 : 0
            visible: opacity > 0.01 && fen.multiPages
            Behavior on opacity { NumberAnimation { duration: fen.ouverte && !fen.recherche ? 180 : 70; easing.type: Easing.OutCubic } }
            onChoisir: nom => Etat.aller(nom)
            onOuvrirControle: fen.ouvrirControle()
        }

        // Une seule scène interactive, libérée à la fermeture.
        Loader {
            id: scene
            objectName: "nc-ile-scene"
            active: !fen.capsuleActive && fen.ouverte && !fen.recherche
            opacity: active && ile.height > fen.taille.height * (fen.nocturne ? 0.65 : 0.75) ? 1 : 0
            Behavior on opacity { enabled: fen.nocturne && scene.active && !Notifs.enPause && fen.mouv.actif; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            visible: active && opacity > 0.01
            x: (ile.width - fen.disposition.largeur) / 2 + 16 + fen.retraitGauche
            y: fen.hautContenu
            width: Math.max(0, fen.disposition.largeur - 32 - fen.retraitGauche - fen.retraitDroit)
            sourceComponent: SceneOuverte {
                page: Etat.vueActive
                rubrique: barreEntete.meta(page).nom
                readonly property var contenu: pages.itemAt(Etat.vue)?.contenu ?? null
                filtre: boite && contenu ? (contenu.filtre ?? "toutes") : "toutes"
                onChoisirFiltre: valeur => { if (contenu) { contenu.filtre = valeur; contenu.choix = -1 } }
                onOuvrirControle: fen.ouvrirControle()
                onOuvrirRecherche: Etat.chercher(fen.modelData.name)
                onOuvrirThemes: { Etat.fermer(); fen.ouvrirThemes() }
            }
        }
        Repeater {
            id: pages
            model: Etat.vues
            Item {
                id: pageIle
                readonly property var contenu: chargeur.item
                required property string modelData
                required property int index
                objectName: "nc-ile-page-" + modelData
                readonly property bool active: modelData === Etat.vueActive
                // Une page visitée reste prête tant que l'île est ouverte, et les deux voisines de la page affichée sont
                // préparées à l'avance, sans bloquer (asynchrone) : glisser vers elles ne fige plus l'île le temps de les
                // construire (revue PERF-02) ; tout est libéré quand l'île se ferme
                property bool dejaVue: false
                onActiveChanged: if (active) dejaVue = true
                readonly property bool voisine: Math.abs(index - Etat.vue) <= 1
                Connections { target: fen; function onOuverteChanged() { if (!fen.ouverte) pageIle.dejaVue = false } }
                x: scene.x
                width: scene.width
                height: Math.max(0, Math.min(fen.hauteurs[modelData] ?? fen.hauteurs.essentiel, fen.hauteurPage))
                property real decalage: (index - Etat.vue) * (ile.height * 0.6)
                y: fen.hautContenu + fen.margeScene + decalage
                Behavior on decalage { enabled: fen.mouv.actif && !Notifs.enPause; SpringAnimation { spring: 3.6; damping: 0.4 } }
                // Le contenu apparaît quand l'île a presque sa taille ; s'efface dès qu'elle se referme ou change de page
                opacity: !fen.capsuleActive && fen.ouverte && !fen.recherche && active && ile.height > fen.taille.height * 0.65 && chargeur.status === Loader.Ready ? 1 : 0
                visible: opacity > 0.01
                Behavior on opacity { NumberAnimation { duration: fen.ouverte && !fen.recherche ? 200 : 80; easing.type: Easing.OutCubic } }
                Rectangle {
                    anchors.fill: parent
                    visible: !!scene.item?.papier
                    color: modelData === "musique" ? (scene.item?.papier?.paper ?? Couleurs.fond) : Couleurs.fond
                    radius: modelData === "musique" ? 0 : Couleurs.rayonBloc
                }
                Loader {
                    id: chargeur
                    anchors.fill: parent
                    asynchronous: true
                    active: !fen.capsuleActive && (pageIle.visible || pageIle.active || (fen.ouverte && (pageIle.dejaVue || pageIle.voisine)))
                    sourceComponent: ({ essentiel: pEssentiel, concentration: pConcentration, musique: pMusique, minuteur: pMinuteur, charge: pCharge, centre: pCentre,
                                        son: pSon, notifications: pNotifs, reseau: pReseau, bluetooth: pBluetooth, systeme: pSysteme,
                                        sante: pSante, calendrier: pCalendrier, claude: pClaude, assistant: pAssistant, meteo: pMeteo, presse: pPresse, fenetres: pFenetres,
                                        appel: pAppel, terminal: pTerminal, resume: pResume })[pageIle.modelData] || pEssentiel
                }
            }
        }
        Component {
            id: pEssentiel
            EssentielIle {
                Component.onCompleted: Etat.annoncerHauteur("essentiel", implicitHeight)
                onImplicitHeightChanged: Etat.annoncerHauteur("essentiel", implicitHeight)
            }
        }
        Component { id: pAppel; PageAppel {} }
        Component { id: pTerminal; PageTerminal {} }
        Component { id: pResume; PageResume {} }
        Component { id: pConcentration; PageConcentration {} }
        Component {
            id: pMusique
            Musique { planche: scene.item?.papier ?? null }
        }
        Component { id: pMinuteur; Minuteur {} }
        Component { id: pCharge; Charge {} }
        Component { id: pCentre; Centre {} }
        Component { id: pSon; Son {} }
        Component { id: pNotifs; PageNotifs { dansScene: true } }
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

        // Raccourci visuel pour les listes longues ; un rail latéral contient déjà toutes les pages.
        NavigationIle {
            anchors.right: parent.right; anchors.rightMargin: 8
            y: fen.hautContenu + fen.margeScene + (fen.hauteurPage - height) / 2
            height: Math.max(0, Math.min(fen.hauteurPage - 20, Etat.vues.length * 14))
            visible: !fen.capsuleActive && fen.ouverte && fen.points
            pages: Etat.vues; courant: Etat.vue
            onChoisir: nom => Etat.aller(nom)
        }

        // ⚙ : les réglages de la page affichée (fenêtre des réglages sur la bonne section)
        ReglagesIle {
            id: boutonPage
            x: Math.max(0, ile.width - width - Math.max(16, ile.retraitCoin)
                - (fen.disposition.bord === "droite" && fen.disposition.rail > 0 ? fen.disposition.rail + 12 : 0))
            y: ile.height - fen.disposition.bas - height - (fen.disposition.bord === "bas" ? fen.disposition.bande : 0)
            visible: !fen.capsuleActive && fen.ouverte && !fen.recherche && fen.reglagesPage && ile.height > fen.taille.height * 0.8
            vue: Etat.vueActive
            onOuvert: Etat.fermer()
        }

        focus: fen.ouverte
        Keys.onEscapePressed: Etat.fermer()
        Keys.onUpPressed: e => { if (fen.capsuleActive) e.accepted = false; else Etat.changerVue(-1) }
        Keys.onDownPressed: e => { if (fen.capsuleActive) e.accepted = false; else Etat.changerVue(1) }
        Keys.onLeftPressed: e => { if (fen.capsuleActive) e.accepted = false; else Etat.changerVue(-1) }
        Keys.onRightPressed: e => { if (fen.capsuleActive) e.accepted = false; else Etat.changerVue(1) }
    }
}
