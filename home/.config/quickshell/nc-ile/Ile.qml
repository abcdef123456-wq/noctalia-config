// Une île par écran : pilule noire posée sur la barre de Noctalia (couche au-dessus), qui se déploie avec un ressort,
// comme l'île dynamique de l'iPhone. Ouverte, ses pages se suivent verticalement : d'abord les activités en cours
// (musique, minuteur, recharge), puis Notifications et les pages activées dans les Réglages.
// Points sur le bord droit, molette ou deux doigts pour descendre ; l'île prend la taille de chaque page.
// Deux activités en même temps (musique + minuteur) : la seconde dans une petite bulle à côté de la pilule.
// Seule la forme de l'île capte la souris ; un clic ailleurs, Échap, Super + C ou un clic sur la pilule la referment.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: fen
    CadenceFenetre {}
    required property var modelData
    screen: modelData
    readonly property bool ouverte: Etat.ecranOuvert === modelData.name
    readonly property var mouv: Mouvement.pourEcran(modelData.name)
    // Hauteur de l'île fermée, sur une seule ligne : celle des pastilles de la barre du haut du thème (ILE_LIGNE, écrit
    // par nc-reglages) ; 30 sur la barre de base, dans la bande ILE_BANDE ou sans barre en haut
    readonly property int ligne: Reglages.val("ILE_BANDE", "non") === "oui" ? 30 : (parseInt(Reglages.val("ILE_LIGNE", "30")) || 30)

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
    readonly property bool kanagawa: PetalePanneaux.kanagawa
    readonly property bool gruvbox: PetalePanneaux.gruvbox
    readonly property bool dracula: PetalePanneaux.dracula
    readonly property bool catppuccin: PetalePanneaux.catppuccin
    readonly property bool nord: PetalePanneaux.nord
    readonly property bool oled: PetalePanneaux.oled
    readonly property bool apple: PetalePanneaux.apple
    readonly property bool noctalia: PetalePanneaux.noctalia
    readonly property bool vapeur: PetalePanneaux.vapeur
    readonly property bool tokyo: PetalePanneaux.tokyo
    readonly property bool synthwave: PetalePanneaux.synthwave
    readonly property bool soleil: PetalePanneaux.soleil
    readonly property bool lanceurTailleFixe: apple || noctalia || vapeur || tokyo || synthwave || soleil
    readonly property bool atlas: brut || kanagawa || gruvbox || dracula || catppuccin || nord || oled || lanceurTailleFixe
    // Formats du lanceur de l'atlas (largeur × rayon), indépendants des variantes de l'île au repos.
    readonly property size formatLanceurAtlas: {
        switch (Couleurs.themeActif) {
            case "sakura": return Qt.size(330, 20)
            case "rose-aube": return Qt.size(320, 18)
            case "retro": return Qt.size(358, 3)
            case "pluie-verte": return Qt.size(375, 2)
            case "penombre":    // même format que Papier, avec sa propre palette
            case "papier": return Qt.size(365, 5)
            case "ocean": return Qt.size(418, 24)
            case "matrice": return Qt.size(308, 9)
            case "everforest": return Qt.size(354, 19)
            case "cyberjaune": return Qt.size(348, 6)
            case "clair-neutre": return Qt.size(384, 14)
            default: return Qt.size(0, 0)
        }
    }
    readonly property bool lanceurAtlas: atlas || formatLanceurAtlas.width > 0
    // Le thème dessine lui-même son lanceur ou sa notification (PetalePanneaux.presentations), sur une couche à part : la
    // pilule garde sa taille. Le lanceur la remplace, la notification s'accroche sous elle
    readonly property bool lanceurPropre: PetalePanneaux.lanceurPropre !== ""
    readonly property bool ilePropre: lanceurPropre && Etat.recherche      // lu à la source, comme cibleLargeur
    readonly property Item couche: coucheSpot.visible ? coucheSpot : coucheBanniere.visible ? coucheBanniere : null
    // Béton franc : centré dans la barre du haut comme les autres thèmes.
    property real limiteBarreGauche: 0
    property real limiteBarreDroite: 0
    readonly property bool bandeIle: Reglages.val("ILE_BANDE", "non") === "oui"
    readonly property bool basAtlas: (nord || synthwave) && !bandeIle
    readonly property real origineX: (modelData.width - width) / 2
    readonly property real origineY: basAtlas ? Math.max(0, modelData.height - height) : 0
    readonly property real largeurDisponible: Math.max(1, modelData.width)
    function gaucheIle(largeur) { return (modelData.width - largeur) / 2 }
    readonly property bool ligneAtlas: atlas && !ouverte && capsuleActive
    readonly property bool terminalAtlas: brut && !ouverte && !banniere && !enCarte
        && Couleurs.forme !== "point" && compact.mode === "terminal"
    // Capsule du thème entre le Spotlight et la pilule : seulement si la pilule fermée est une capsule (pas le décompte d'un
    // minuteur, un téléchargement…, que Compact montre). Retour identique depuis la pilule, une page ou une bannière
    readonly property bool transitionAtlas: atlas && !lanceurTailleFixe && capsuleAuRepos
        && ((recherche && spotDepuisPilule) || ile.retourSpot)
    // Fond et filet du lanceur gardés tant que son contenu se voit au retour, quelle que soit la pilule qui revient
    readonly property bool fondAtlas: ligneAtlas || terminalAtlas || transitionAtlas || (lanceurAtlas && recherche)
        || (atlas && ile.fondRetour)
    readonly property int margeIle: bandeIle ? 6 : (Number.parseInt(Reglages.val("ILE_Y", "9")) || 9)
    readonly property real yRepos: !atlas && Couleurs.forme === "encoche" ? 0 : margeIle
    readonly property real largeurRecherche: Math.min(largeurDisponible, formatLanceurAtlas.width
        || (brut ? 338 : kanagawa ? 326 : gruvbox ? 314 : dracula ? 306 : catppuccin ? 348 : nord ? 358 : oled ? 350 : apple ? 380 : noctalia ? 344 : vapeur ? 374 : tokyo ? 356 : synthwave ? 360 : soleil ? 334 : 438))
    readonly property real largeurCapsuleMax: Math.min(800, largeurDisponible)
    function hautRepos(h) { return basAtlas ? modelData.height - margeIle - h : yRepos }
    readonly property string variante: {
        if (brut) {
            const choix = Reglages.val("ILE_BRUT_VARIANTE", "bloc")
            return choix === "double-filet" || choix === "socle" ? choix : "bloc"
        }
        if (kanagawa) {
            const choix = Reglages.val("ILE_KANAGAWA_VARIANTE", "estampe")
            return choix === "cartouche" || choix === "ecume" ? choix : "estampe"
        }
        if (gruvbox) {
            const choix = Reglages.val("ILE_GRUVBOX_VARIANTE", "cassette")
            return choix === "cadran" || choix === "kraft" ? choix : "cassette"
        }
        if (dracula) {
            const choix = Reglages.val("ILE_DRACULA_VARIANTE", "penombre")
            return choix === "sceau-nocturne" || choix === "velours" ? choix : "penombre"
        }
        if (catppuccin) {
            const choix = Reglages.val("ILE_CATPPUCCIN_VARIANTE", "mousse")
            return choix === "macaron" || choix === "confettis" ? choix : "mousse"
        }
        if (nord) {
            const choix = Reglages.val("ILE_NORD_VARIANTE", "glacier")
            return choix === "isobare" || choix === "banquise" ? choix : "glacier"
        }
        if (oled) {
            const choix = Reglages.val("ILE_OLED_VARIANTE", "obturateur")
            return choix === "noir-sur-noir" || choix === "pixels-jumeaux" ? choix : "obturateur"
        }
        if (apple) {
            const choix = Reglages.val("ILE_APPLE_VARIANTE", "verre-continu")
            return choix === "encoche" || choix === "verre-double" ? choix : "verre-continu"
        }
        if (noctalia) {
            const choix = Reglages.val("ILE_NOCTALIA_VARIANTE", "halo-adaptatif")
            return choix === "prisme-adaptatif" || choix === "satellites" ? choix : "halo-adaptatif"
        }
        if (vapeur) {
            const choix = Reglages.val("ILE_VAPEUR_VARIANTE", "fenetre-vhs")
            return choix === "prisme-pastel" || choix === "arcade-flottante" ? choix : "fenetre-vhs"
        }
        if (tokyo) {
            const choix = Reglages.val("ILE_TOKYO_VARIANTE", "quai-de-nuit")
            return choix === "ticket-shinjuku" || choix === "panneau-de-ligne" ? choix : "quai-de-nuit"
        }
        if (synthwave) {
            const choix = Reglages.val("ILE_SYNTHWAVE_VARIANTE", "horizon-84")
            return choix === "grille-magnetique" || choix === "echo-rose" ? choix : "horizon-84"
        }
        if (soleil) {
            const choix = Reglages.val("ILE_SOLEIL_VARIANTE", "papier-millimetre")
            return choix === "table-solaire" || choix === "heliographe" ? choix : "papier-millimetre"
        }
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
    readonly property bool ilotsSepares: variante === "bourgeons" || variante === "medaillon" || variante === "colonnes" || variante === "sceau" || variante === "archipel" || variante === "noeuds" || variante === "velours" || variante === "confettis" || variante === "banquise"
        || variante === "pixels-jumeaux" || variante === "verre-double" || variante === "satellites" || variante === "arcade-flottante" || variante === "panneau-de-ligne" || variante === "echo-rose" || variante === "heliographe" || variante === "socle"
    // Garder la même capsule lorsqu'on ouvre ou replie sa carte.
    readonly property bool capsuleActive: PetalePanneaux.actif && (ouverte && !ilePropre
        ? !Etat.recherche && ((Etat.vueActive === "notifications" && !Etat.notifsCompletes) || Etat.vueActive === "musique")
        : capsuleAuRepos)
    // La pilule fermée est-elle une capsule du thème ? Lu aussi île ouverte (Spotlight : quelle pilule revient)
    readonly property bool capsuleAuRepos: PetalePanneaux.actif && !banniere && !enCarte && Couleurs.forme !== "point"
        && (compact.mode === "repos" || compact.mode === "musique" || (compact.mode === "appel" && largeurCapsuleMax >= 220) || (compact.mode === "terminal" && !brut && !noctalia))
    readonly property bool capsuleOuverte: ouverte && !ilePropre && capsuleActive
    readonly property bool carteDetachee: capsuleActive && (ilotsSepares || (neutre && variante === "galerie") || (kanagawa && variante === "ecume"))
    readonly property bool volumeThematique: !ouverte && !banniere && !enCarte && compact.volumePetale
    readonly property bool piluleThematique: !ouverte && !banniere && !enCarte && !capsuleActive && compact.thematique
    readonly property real margeDroiteLibre: !basAtlas && limiteBarreDroite > 0 ? Math.max(0, limiteBarreDroite - 14 - modelData.width / 2) : modelData.width / 2
    readonly property bool agentsEnSatelliteForce: Appel.enCours || (limiteBarreDroite > 0 && (Etat.aMusique || margeDroiteLibre < (ilotsSepares ? 245 : 195)))
    readonly property bool surfaceThematique: volumeThematique || piluleThematique || (PetalePanneaux.actif && banniere)
    readonly property int hauteurAtlas: Math.min(ligne, brut || kanagawa ? 28 : 32)
    readonly property int hauteurPilule: terminalAtlas ? hauteurAtlas
        : ligneAtlas ? (capsule.item?.hauteurRepos ?? ligne)
        : (themePapier || ocean || foret || cyberJaune || neutre || atlas) && capsuleActive ? (capsule.item?.hauteurRepos ?? 34)
        : capsuleActive || volumeThematique || piluleThematique ? 30 : ligne
    readonly property real largeurRepos: capsule.item?.largeurRepos
        ?? ((PetalePanneaux.angulaire || themePapier || ocean || foret || neutre || kanagawa || dracula || catppuccin || nord || oled || lanceurTailleFixe) && (volumeThematique || piluleThematique) ? Math.min(compact.largeur, modelData.width) : compact.largeur)

    function basculerContexte(nom) {
        if (ouverte && Etat.vueActive === nom) { Etat.fermer(); return }
        Etat.ouvrirContexte(modelData.name, nom)
    }

    // Encombrement de la pilule fermée, indépendant des animations et des bulles qui apparaissent à côté.
    readonly property rect obstaclePanneauxRepos: {
        const point = Couleurs.forme === "point"
        const largeur = point ? 10 : largeurRepos
        const h = point ? 10 : hauteurPilule
        const x = Math.floor(gaucheIle(largeur) - 5)
        const haut = hautRepos(h)
        const y = Math.max(0, Math.floor(haut - 5))
        return Qt.rect(x, y, Math.ceil(largeur + 10), Math.ceil(haut + h + 5) - y)
    }

    // Rectangle réellement occupé à l'échelle de l'écran, pas la surface Wayland (800 px, voire tout l'écran).
    // Réserver la taille cible dès le début du ressort, et la taille courante jusqu'à la fin du repli.
    readonly property rect obstaclePanneaux: {
        if (pilCachee && ile.opacity <= 0) return Qt.rect(0, 0, 0, 0)
        const largeur = Math.max(ile.width, ile.cibleLargeur, couche ? couche.width : 0)
        let gauche = gaucheIle(largeur)
        const annexe = pointPrive.montre || pointPrive.visible ? (bulle.montre || bulle.visible ? 52 : 17)
                        : bulle.montre || bulle.visible ? 37 : 0
        const contour = 5
        let droite = gauche + largeur + annexe
        if (pastilleAgentsSatellite.visible) {
            gauche = Math.min(gauche, origineX + pastilleAgentsSatellite.x)
            droite = Math.max(droite, origineX + pastilleAgentsSatellite.x + pastilleAgentsSatellite.width)
        }
        if (bulle.visible) droite = Math.max(droite, origineX + bulle.x + bulle.width)
        if (pointPrive.visible) droite = Math.max(droite, origineX + pointPrive.x + pointPrive.width)
        const x = Math.floor(gauche - contour)
        const hauteur = Math.max(ile.height, ile.cibleHauteur, couche ? (basAtlas ? ile.y + ile.height - couche.y : couche.y + couche.height - ile.y) : 0)
        const haut = basAtlas ? ile.yEcran + ile.height - hauteur : ile.yEcran
        const y = Math.max(0, Math.floor(haut - contour))
        return Qt.rect(x, y, Math.ceil(droite + contour) - x,
                       Math.ceil(haut + hauteur + contour) - y)
    }

    // Emprise courante (animée image par image) de l'île ou d'une surface issue de la pilule sur cet écran.
    readonly property rect empriseLive: {
        const ext = Etat.emprisesExternes[modelData.name]
        const aExt = !!ext && ext.width > 0 && ext.height > 0
        const pilVisible = !(pilCachee && ile.opacity <= 0) && ile.width > 0 && ile.height > 0
        const enPlus = couche ? Math.max(0, (couche.width - ile.width) / 2) : 0
        let aIle = false
        let ix = 0, iy = 0, ir = 0, ib = 0
        if (pilVisible) {
            const contour = 5
            let gauche = ile.xEcran - enPlus
            let droite = ile.xEcran + ile.width + enPlus
            if (pastilleAgentsSatellite.visible) {
                gauche = Math.min(gauche, origineX + pastilleAgentsSatellite.x)
                droite = Math.max(droite, origineX + pastilleAgentsSatellite.x + pastilleAgentsSatellite.width)
            }
            if (bulle.visible) droite = Math.max(droite, origineX + bulle.x + bulle.width)
            if (pointPrive.visible) droite = Math.max(droite, origineX + pointPrive.x + pointPrive.width)
            ix = gauche - contour
            iy = Math.max(0, (couche ? Math.min(ile.yEcran, origineY + couche.y) : ile.yEcran) - contour)
            ir = droite + contour
            ib = Math.max(ile.yEcran + ile.height, couche ? origineY + couche.y + couche.height : 0) + contour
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
    // Toujours la taille au repos, jamais l'île agrandie au survol.
    // Plugin absent : hyprctl répond « unknown request », et l'île n'insiste pas.
    property string _ancreGestes: ""
    function hexGestes(c) { return "#" + [c.r, c.g, c.b].map(v => Math.round(v * 255).toString(16).padStart(2, "0")).join("") }
    readonly property string couleursGestes: hexGestes(capsule.item?.papier ?? Couleurs.fond)
        + " " + hexGestes(capsule.item?.accent ?? Couleurs.accent)
    onCouleursGestesChanged: envoyerAncreGestes(false)
    function envoyerAncreGestes(forcer) {
        const l = Couleurs.forme === "point" ? 10 : largeurRepos
        const h = Couleurs.forme === "point" ? 10 : hauteurPilule
        const a = [modelData.name, Math.round(gaucheIle(l)),
                   Math.round(hautRepos(h)), Math.round(l), h].map(String).concat(couleursGestes.split(" "))
        if (!forcer && (Etat.gestesAbsents || a.join(" ") === _ancreGestes)) return
        _ancreGestes = a.join(" ")
        lanceurGestes.exec(["hyprctl", "nc-gestes", "anchor"].concat(a))
    }
    Process {
        id: lanceurGestes
        stdout: StdioCollector { onStreamFinished: Etat.gestesAbsents = text.trim() === "unknown request" }
    }
    Component.onCompleted: synchroniserEmpriseStable()
    onEmpriseEnMouvementChanged: if (!empriseEnMouvement) synchroniserEmpriseStable()
    onObstaclePanneauxReposChanged: if (!empriseEnMouvement || !mouv.actif) synchroniserEmpriseStable()
    onEmpriseLiveChanged: if (!empriseEnMouvement || !mouv.actif) synchroniserEmpriseStable()

    // Recherche : la fenêtre couvre tout l'écran (invisible) pour qu'un clic à côté la referme. L'île prend alors le
    // clavier en exclusif, et Hyprland ne laisse aucun clic arriver ailleurs : une couche séparée ne les recevait pas
    // Le bord reste fixe pendant l'ouverture et le retour.
    anchors {
        top: !fen.basAtlas
        bottom: fen.basAtlas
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
    NumberAnimation { id: entreeSpot; target: fen; property: "fonduSpot"; from: 0; to: 1; duration: fen.lanceurPropre ? 400 : fen.mouv.dureeSpot; easing.type: fen.lanceurPropre ? Easing.Linear : Easing.InOutQuad }
    // Lanceur du thème : refermé, il rejoue son entrée à rebours, puis rend la place à la pilule
    NumberAnimation { id: sortieSpot; target: fen; property: "fonduSpot"; to: 0; duration: 200; onFinished: repos.restart() }
    onRechercheChanged: {
        if (recherche && Agents.panneauOuvert) Agents.fermerPanneau(false)
        entreeSpot.stop(); sortieSpot.stop()
        if (!recherche && lanceurPropre && !ouverte && !Notifs.enPause && fen.mouv.actif) sortieSpot.start(); else fonduSpot = 1
        if (recherche) {
            pageMontree = false
            retourRecherche.stop()
            spotDepuisPilule = atlas ? ile.height <= hauteurPilule + survolIle.hauteurEnPlus + 1
                : ile.width <= compact.largeur + survolIle.largeurEnPlus + 1
            ouverteParSurvol = false
            if ((kanagawa || gruvbox || dracula || catppuccin || nord || oled || lanceurTailleFixe || lanceurPropre || !spotDepuisPilule) && !Notifs.enPause && fen.mouv.actif) { fonduSpot = 0; entreeSpot.start() }
        } else { retourRecherche.restart(); repos.restart() }
    }
    Timer { id: retourRecherche; interval: 900 }
    // Hors recherche, la surface suit la taille utile de l'île, centrée en haut par Hyprland : Qt redessine toute la
    // fenêtre à chaque image, et Hyprland recompose toute la zone. Une surface de 1600 x 700 pour une pilule de
    // 200 x 30 coûtait les trois quarts de l'iGPU dès que quelque chose bougeait dans l'île (étincelle, onde, minuteur).
    // Largeur fixe, celle de l'écran : une couche centrée en haut qui change de largeur est replacée par Hyprland avant
    // que l'île ait redessiné. L'île faisait un saut de côté en se refermant (issue #13) ; avec 800 px au repos, elle
    // apparaissait deux images à gauche (à 400 px du bord) quand le Spotlight passait la surface en plein écran.
    // Hyprland animait aussi la place et la taille du calque à chaque changement : règle no_anim dans hypr/nc/regles.lua.
    // Seule la hauteur change (56 pour la pilule, 700 ouverte, en bannière ou en demande) : le bord haut reste fixe.
    // À l'ouverture, la surface grandit dans le même tour ; à la fermeture, elle ne rapetisse qu'une fois les ressorts au
    // repos (taille voulue à 0,5 près pendant 120 ms, 900 ms au plus), sinon l'île serait coupée pendant son rebond
    readonly property bool grandeVoulue: ouverte || banniere || enCarte || hauteurSurvol > 0 || annoncePropre || coucheBanniere.visible
    readonly property bool grande: grandeVoulue || retour.running
    onGrandeVoulueChanged: if (grandeVoulue) retour.stop(); else { retour.restart(); repos.restart() }
    Timer { id: retour; interval: 900 }
    // Appelée à chaque pas des ressorts : le repos n'est constaté qu'après 120 ms sans mouvement (un ressort passe sous sa
    // cible avant de rebondir)
    function revenue() { if (retour.running || retourRecherche.running) repos.restart() }
    Timer {
        id: repos
        interval: 120
        onTriggered: if (!sortieSpot.running && Math.abs(ile.width - ile.cibleLargeur) <= 0.5 && Math.abs(ile.height - ile.cibleHauteur) <= 0.5) {
            retour.stop(); retourRecherche.stop()
        }
    }
    implicitWidth: modelData.width
    implicitHeight: pleinEcran ? modelData.height : Math.min(modelData.height, grande ? 700 : hauteurCoucheRepos)
    // La fenêtre Qt prend la nouvelle hauteur tout de suite, sans attendre la réponse de Hyprland. Quickshell envoie la
    // taille demandée avec l'image suivante, mais ne redimensionne la fenêtre qu'à la réponse : cette image avait encore
    // l'ancienne hauteur, et Hyprland la dessine dans la nouvelle boîte. En repassant de 1000 à 56 après le lanceur,
    // tout l'écran tenait sur 56 points : la pilule disparaissait une image, écrasée en haut de l'écran.
    onImplicitHeightChanged: {
        const w = contentItem.Window.window
        if (w && w.height !== implicitHeight) w.height = implicitHeight
    }
    readonly property int hauteurCoucheRepos: Math.max(56, margeIle + hauteurPilule + 5)
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "nc-ile"
    // Le survol reste sans clavier, même avec follow_mouse=1 ; seules les ouvertures explicites y ont droit.
    WlrLayershell.keyboardFocus: recherche ? WlrKeyboardFocus.Exclusive : (ouverte && !ouverteParSurvol ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None)
    readonly property bool recherche: ouverte && Etat.recherche
    // Pilule cachée le temps que le lanceur (Code.qml) sort d'elle : ni survol ni clic ne l'activent (le clic est avalé)
    readonly property bool lanceurSorti: Etat.lanceurFondu === modelData.name
    readonly property bool pilCachee: lanceurSorti || petite
    // Une fenêtre en plein écran (pas seulement agrandie) sur cet écran : l'île se réduit à l'heure et à la batterie
    // (PetiteIle.qml), et ne prend plus les clics autour. Sous la souris, ouverte ou avec quelque chose à dire, elle revient.
    readonly property var bureauVu: Hyprland.monitors.values.find(m => m.name === modelData.name)?.activeWorkspace ?? null
    readonly property var enPleinEcran: bureauVu?.hasFullscreen ? bureauVu.toplevels.values.find(t => t.lastIpcObject?.fullscreen >= 2) ?? null : null
    readonly property bool petite: enPleinEcran !== null && !sourisEnHaut && !lanceurSorti && Etat.activiteType === ""
        && !grande && !retourRecherche.running
    property bool sourisEnHaut: false
    property real reduction: petite ? 1 : 0
    // Hyprland n'annonce pas une vidéo mise en plein écran sous Super + F (sa fenêtre l'était déjà) : relire, sauf en mode jeu
    Timer { interval: 2000; repeat: true; running: fen.enPleinEcran !== null && Etat.ecranVu && !Etat.jeu; onTriggered: Hyprland.refreshToplevels() }
    // L'une s'efface avant que l'autre arrive : jamais deux heures l'une sur l'autre
    Behavior on reduction { enabled: !Notifs.enPause && fen.mouv.actif; NumberAnimation { duration: fen.mouv.dureeContour; easing.type: Easing.OutCubic } }
    // « oui » garde l'agrandissement et la loupe ; « ouvrir » déploie ensuite les pages.
    property bool lanceurOuvert: false
    property bool ouverteParSurvol: false
    readonly property int delaiOuvertureSurvol: 250
    readonly property int delaiRepliSurvol: 400
    readonly property bool peutOuvrirAuSurvol: Reglages.val("ILE_SURVOL", "oui") === "ouvrir"
        && Etat.ecranOuvert === "" && !Etat.recherche && !pilCachee && !annonce && !enCarte
        && !lanceurOuvert && Etat.lanceurFondu === ""
    onPeutOuvrirAuSurvolChanged: if (!peutOuvrirAuSurvol && !ouverte) attenteSurvol.stop()
    property bool survolTenu: false
    readonly property bool survolee: survolTenu && (!capsuleActive || ligneAtlas) && !volumeThematique && !(PetalePanneaux.actif && banniere)
        && !ouverte && !banniere && !enCarte && !pilCachee
    readonly property real hauteurSurvol: survolee ? survolIle.hauteurEnPlus : 0
    readonly property bool appuiRepos: appuiPilule.pressed || survolIle.appuiLoupe || appuiCapsule.active
    onAppuiReposChanged: {
        attenteSurvol.stop()
        // L'action du clic doit finir avant de réarmer le survol au relâchement.
        if (!appuiRepos) Qt.callLater(() => {
            if (!appuiRepos && !ouverte && survol.hovered) attenteSurvol.restart()
        })
    }
    // Au repos, le lanceur ; les thèmes à centre dédié conservent leur clic d'origine.
    readonly property var pageDuMode: ({ musique: "musique", piste: "musique", minuteur: "minuteur", "minuteur-fini": "minuteur",
                                         claude: "claude", "claude-fini": "claude", appel: "appel", "appel-muet": "appel", terminal: "terminal",
                                         charge: "charge", jeu: "jeu" })
    function clicPilule() {
        if (vapeur || tokyo || synthwave || soleil) { Etat.ouvrirControle(modelData.name, "accueil"); return }
        const page = pageDuMode[compact.mode]
        if (page && Etat.ouvrirPage(modelData.name, page)) return
        if (page === "terminal") { Terminal.aller(); return }
        if (page === "musique" && Etat.lecteur && Etat.lecteur.canRaise) { Etat.lecteur.raise(); return }
        Etat.chercher(modelData.name)
    }

    mask: petite ? masquePetite : masqueIle
    Region {
        id: masqueIle
        item: fen.recherche ? fondClic : (capsule.item?.zonePrincipale ?? ile)
        Region { item: fen.annoncePropre ? coucheBanniere : null }
        Region { item: bulle }
        Region { item: pastilleAgentsSatellite.montre ? pastilleAgentsSatellite : null }
        Region { item: capsule.item?.zoneContexte ?? null }
        Region { item: capsule.item?.zoneCarte ?? null }
        Region { item: zonePetite.visible ? zonePetite : null }
    }
    Region { id: masquePetite; item: zonePetite }

    function ancrePourPanneauAgents(source) {
        const cible = source
            || (capsule.item?.badgeAgentsIntegre ? capsule.item.ancreAgents : null)
            || (pastilleAgentsSatellite.montre ? pastilleAgentsSatellite : null)
            || ile
        const p = cible.mapToItem(fen.contentItem, 0, 0)
        return Qt.rect(fen.origineX + p.x, fen.origineY + p.y, cible.width, cible.height)
    }
    function bordPourPanneauAgents() {
        return fen.basAtlas ? "bottom" : "top"
    }
    function basculerPanneauAgents(source) {
        Agents.basculerPanneau(fen.modelData.name, ancrePourPanneauAgents(source), bordPourPanneauAgents())
    }
    function ouvrirPanneauAgents(sid) {
        const ancre = ancrePourPanneauAgents(null)
        const bord = bordPourPanneauAgents()
        if (sid) Agents.montrerDansPanneau(fen.modelData.name, sid, ancre, bord)
        else Agents.ouvrirPanneau(fen.modelData.name, ancre, bord, "")
    }
    function synchroniserAncreAgents() {
        if (Agents.panneauOuvert && Agents.panneauEcran === fen.modelData.name) {
            Agents.panneauAncre = fen.ancrePourPanneauAgents(null)
            Agents.panneauBord = fen.bordPourPanneauAgents()
        }
    }
    onBasAtlasChanged: synchroniserAncreAgents()
    onVarianteChanged: Qt.callLater(synchroniserAncreAgents)
    Connections {
        target: Agents
        function onPanneauFerme(ecran, rendreFocus) {
            if (!rendreFocus || ecran !== fen.modelData.name) return
            const cible = fen.capsuleActive && capsule.item?.badgeAgentsIntegre
                ? capsule.item.ancreAgents
                : (pastilleAgentsSatellite.montre ? pastilleAgentsSatellite : null)
            if (cible && cible.visible) cible.forceActiveFocus(Qt.TabFocusReason)
        }
    }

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
        else if (Agents.panneauOuvert) Agents.fermerPanneau(false)
    }
    // Une page s'est montrée depuis l'ouverture (ou depuis le Spotlight) : avant, l'île s'étire encore depuis la pilule,
    // la bannière ou le lanceur. Les points, le ⚙ et le glissement des pages attendent ce moment
    property bool pageMontree: false
    // Dernier appui gauche sur la pilule ou sa bulle (ms ; position par rapport au milieu de la surface, centrée en haut
    // de l'écran : stable quand elle s'élargit pour le lanceur) : le second clic d'un double-clic, au même endroit, tombe
    // sur fondClic pendant que le lanceur s'élargit ; lui seul n'y ferme rien (plus bas)
    property real appuiT: 0
    property point appuiP: Qt.point(-1e6, -1e6)
    function pointStable(item, e) {
        const p = item.mapToItem(null, e.x, e.y)
        return Qt.point(p.x - fen.width / 2, fen.basAtlas ? p.y - fen.height : p.y)
    }
    function noterAppui(item, e) { if (e.button === Qt.LeftButton) { appuiT = Date.now(); appuiP = pointStable(item, e) } }
    function secondClic(item, e) {
        const p = pointStable(item, e), d = Qt.styleHints.startDragDistance
        return e.button === Qt.LeftButton && Date.now() - appuiT < Qt.styleHints.mouseDoubleClickInterval
               && Math.abs(p.x - appuiP.x) <= d && Math.abs(p.y - appuiP.y) <= d
    }

    // Taille de chaque page
    function adaptee(nom, mini) { return Qt.size(432, Math.max(mini, Math.min(580, (Etat.hauteurs[nom] || mini) + 32))) }
    readonly property var tailles: ({
        musique: Qt.size(430, 214), notifications: adaptee("notifications", 200), sante: adaptee("sante", 300), presse: adaptee("presse", 200),
        claude: adaptee("claude", 180), assistant: Qt.size(Math.min(480, modelData.width - 32), Math.min(620, modelData.height - 80)),
        appel: adaptee("appel", 150), terminal: adaptee("terminal", 150), resume: adaptee("resume", 170), concentration: adaptee("concentration", 260)
    })
    // À part de « taille » : la cible de l'île la lit directement à l'ouverture du Spotlight (voir cibleLargeur)
    readonly property size tailleRecherche: lanceurPropre ? Qt.size(spot.item?.largeurVoulue ?? 0, spot.hauteurVoulue) : Qt.size(largeurRecherche,
        Math.min(spot.hauteurVoulue, Math.max(1, modelData.height - margeIle - (synthwave || soleil ? margeIle : 5))))
    readonly property size taille: recherche ? tailleRecherche
        : capsule.item ? Qt.size(capsule.item.implicitWidth, capsule.item.implicitHeight)
        : (tailles[Etat.vueActive] || tailles.notifications)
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
    // (une commande longue agrandit la carte : DemandeClaude donne sa hauteur)
    readonly property int hauteurDemande: chargeurDemande.item ? Math.ceil(chargeurDemande.item.implicitHeight) : 146
    // Session de confiance de JARVIS en cours (Noeud.qml, SessionNoeud.qml) : un bandeau avec « Arrêter la session »,
    // sous les cartes de confirmation et les demandes (il est persistant, pas urgent)
    readonly property bool sessionNoeud: !ouverte && !confirmGpu && !confirmNoeud && !demandeClaude && Noeud.sessionActive
        && (!Hyprland.focusedMonitor || Hyprland.focusedMonitor.name === modelData.name)
    readonly property int hauteurSession: chargeurSession.item ? Math.ceil(chargeurSession.item.implicitHeight) : 72
    // L'île fermée étirée en carte à boutons (demande de Claude Code, de JARVIS ou confirmation du mode graphique)
    readonly property bool enCarte: demandeClaude || confirmGpu || confirmNoeud || sessionNoeud
    readonly property bool annonce: !ouverte && !enCarte && Notifs.banniere !== null
        && (!Hyprland.focusedMonitor || Hyprland.focusedMonitor.name === modelData.name)
    readonly property bool annoncePropre: annonce && PetalePanneaux.bannierePropre !== ""      // dessinée par le thème (coucheBanniere)
    // Pas « !annoncePropre » : relue après celle-ci, elle valait un instant oui, et la pilule d'un thème à bannière propre
    // grandissait d'un coup avec le dessin commun dedans
    readonly property bool banniere: annonce && PetalePanneaux.bannierePropre === ""
    // Taille de la bannière, celle de son contenu (Banniere.qml) : il se pose à cette taille dès son arrivée et la garde en partant
    readonly property int hauteurBanniereMin: 56
    readonly property int hauteurBanniere: chargeurBanniere.item ? chargeurBanniere.item.hauteurVoulue : hauteurBanniereMin
    readonly property real largeurBanniere: Math.min(400, modelData.width)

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
        readonly property bool montre: !fen.ouverte && !fen.banniere && !fen.enCarte && !fen.pilCachee
                                       && (Etat.cameraActive || (Etat.microActif && !Appel.enCours))
                                       && !retour.running && !retourRecherche.running      // pas avant que l'île ait fini de rétrécir
        x: ressortPoint.valeur
        y: ile.y + (fen.basAtlas ? ile.height - fen.hauteurPilule : 0) + (fen.hauteurPilule - height) / 2
        width: 8; height: 8; radius: 4
        color: Etat.cameraActive ? Couleurs.vert : Couleurs.orange
        opacity: montre ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { enabled: !Notifs.enPause && fen.mouv.actif; NumberAnimation { duration: fen.mouv.duree; easing.type: fen.mouv.courbe } }
        Ressort { id: ressortPoint; cible: ile.x + ile.width + (pastilleAgentsSatellite.montre && !pastilleAgentsSatellite.aGauche ? pastilleAgentsSatellite.width + 8 : 0) + (bulle.montre ? 44 : 9); raideur: fen.mouv.raideur; amorti: fen.mouv.amortiH; epsilon: fen.mouv.epsilonPx; anime: !Notifs.enPause && fen.mouv.actif }
    }

    PastilleAgents {
        id: pastilleAgentsSatellite
        objectName: "nc-agents-pastille-satellite"
        satellite: true
        variante: fen.variante
        readonly property bool montre: !!(Agents.aActivite ?? false)
            && !fen.banniere && !fen.enCarte && !fen.pilCachee && !fen.recherche
            && !(fen.capsuleActive && (capsule.item?.badgeAgentsIntegre ?? false))
        readonly property real bordDroitBarre: !fen.basAtlas && fen.limiteBarreDroite > 0 ? fen.limiteBarreDroite - 14 : (fen.origineX + fen.width - 6)
        readonly property real bordGaucheBarre: !fen.basAtlas && fen.limiteBarreGauche > 0 ? fen.limiteBarreGauche + 14 : (fen.origineX + 6)
        readonly property real bordGauchePilule: {
            if (fen.capsuleActive && capsule.item?.zonePrincipale
                && (fen.variante === "bourgeons" || fen.variante === "medaillon" || fen.variante === "archipel" || fen.variante === "noeuds")) {
                return (fen.width - capsule.item.zonePrincipale.width) / 2
            }
            if (fen.carteDetachee) return (fen.width - fen.largeurRepos) / 2
            return ile.x
        }
        readonly property real bordDroitPilule: {
            if (fen.carteDetachee) return (fen.width + fen.largeurRepos) / 2
            return ile.x + ile.width
        }
        readonly property real espaceDroite: Math.max(0, Math.min(fen.origineX + fen.width - 6, bordDroitBarre) - (fen.origineX + bordDroitPilule + 8))
        readonly property real espaceGauche: Math.max(0, (fen.origineX + bordGauchePilule - 8) - Math.max(fen.origineX + 6, bordGaucheBarre))
        readonly property bool aGauche: espaceGauche >= 96 || espaceGauche >= espaceDroite
        readonly property real placeActive: aGauche ? espaceGauche : espaceDroite
        compacte: Couleurs.forme === "point" || placeActive < 96 || fen.modelData.width < 260
        hauteur: Math.max(24, Math.min(34, fen.hauteurPilule))
        actif: !!(Agents.panneauOuvert ?? false) && Agents.panneauEcran === fen.modelData.name
        x: ressortPastille.valeur
        y: Math.max(0, ile.y + (ile.pointFerme ? (ile.height - height) / 2 : (fen.basAtlas ? ile.height - fen.hauteurPilule : 0) + (fen.hauteurPilule - height) / 2))
        opacity: montre ? 1 : 0
        scale: montre ? 1 : 0.92
        visible: opacity > 0.01
        enabled: montre
        onActiver: source => fen.basculerPanneauAgents(source)
        Behavior on opacity { enabled: !Notifs.enPause && fen.mouv.actif; NumberAnimation { duration: fen.mouv.dureeContour; easing.type: fen.mouv.courbe } }
        Behavior on scale { enabled: !Notifs.enPause && fen.mouv.actif; NumberAnimation { duration: fen.mouv.dureeContour; easing.type: Easing.OutCubic } }
        Ressort {
            id: ressortPastille; raideur: fen.mouv.raideur; amorti: fen.mouv.amortiH; epsilon: fen.mouv.epsilonPx; anime: !Notifs.enPause && fen.mouv.actif && pastilleAgentsSatellite.visible
            readonly property var p: pastilleAgentsSatellite
            cible: Math.max(4, Math.min(fen.width - p.width - 6, p.aGauche ? p.bordGauchePilule - p.width - (p.montre ? 8 : 0)
                                                                           : p.bordDroitPilule + (p.montre ? 8 : -p.width)))
        }
        Behavior on y { enabled: !Notifs.enPause && fen.mouv.actif; NumberAnimation { duration: fen.mouv.dureeContour; easing.type: Easing.OutCubic } }
    }

    // Bulle de la seconde activité (minuteur pendant la musique), comme l'île scindée de l'iPhone
    Rectangle {
        id: bulle
        // Minuteur, sinon une commande longue du terminal, pendant la musique (les agents utilisent la pastille dédiée)
        readonly property bool minuteur: Etat.minuteurFin > 0
        readonly property bool agent: false
        readonly property bool terminal: !minuteur && Terminal.enCours
        readonly property bool montre: !fen.ouverte && !fen.banniere && !fen.enCarte && !fen.pilCachee && Etat.aMusique && !Appel.enCours
                                       && (minuteur || Terminal.enCours) && Etat.activiteType === ""
                                       && !retour.running && !retourRecherche.running
        x: ressortBulle.valeur
        y: ile.y + (fen.basAtlas ? ile.height - fen.hauteurPilule : 0) + (fen.hauteurPilule - height) / 2
        width: 30; height: 30; radius: 15
        color: PetalePanneaux.actif ? PetalePanneaux.papier : Couleurs.fond
        border.width: PetalePanneaux.actif ? 1 : 0
        border.color: PetalePanneaux.filet
        opacity: montre ? 1 : 0
        visible: opacity > 0.01
        Ressort { id: ressortBulle; cible: ile.x + ile.width + (pastilleAgentsSatellite.montre && !pastilleAgentsSatellite.aGauche ? pastilleAgentsSatellite.width + 8 : 0) + (bulle.montre ? 7 : -30); raideur: fen.mouv.raideur; amorti: fen.mouv.amortiH; epsilon: fen.mouv.epsilonPx; anime: !Notifs.enPause && fen.mouv.actif }
        Behavior on opacity { enabled: !Notifs.enPause && fen.mouv.actif; NumberAnimation { duration: fen.mouv.dureeContour; easing.type: fen.mouv.courbe } }
        Canvas {
            anchors.fill: parent
            visible: bulle.minuteur
            property real f: Etat.minuteurDuree > 0 ? Etat.minuteurReste * 1000 / Etat.minuteurDuree : 0
            onFChanged: requestPaint()
            onPaint: {
                var c = getContext("2d"); c.reset(); c.lineWidth = 2.5; c.lineCap = "round"
                c.strokeStyle = String(PetalePanneaux.actif ? PetalePanneaux.ambre : Couleurs.orange); c.beginPath(); c.arc(15, 15, 11, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * f); c.stroke()
            }
        }
        Ico { anchors.centerIn: parent; nom: "timer"; taille: 13; color: PetalePanneaux.actif ? PetalePanneaux.ambre : Couleurs.orange; visible: bulle.minuteur }
        Ico { anchors.centerIn: parent; nom: "terminal"; taille: 14; color: PetalePanneaux.actif ? PetalePanneaux.accent : Couleurs.accentClair; visible: bulle.terminal }
        // Sa page, dans l'île ou au Centre, sinon le terminal (comme un clic sur la pilule, fen.clicPilule). Coupée dès que
        // la bulle part ; son appui est noté pour que le second clic d'un double-clic ne referme pas l'île (fondClic)
        MouseArea { anchors.fill: parent; enabled: bulle.montre
                    onPressed: e => fen.noterAppui(this, e)
                    onClicked: Etat.ouvrirPage(fen.modelData.name, bulle.minuteur ? "minuteur" : "terminal") || Terminal.aller() }
    }

    // Contour de l'île ouverte : le dégradé de la bordure des fenêtres (comme une fenêtre active), dessiné derrière
    // l'île et dépassant de son épaisseur ; pilule fermée : sans contour, sauf ILE_CONTOUR_FERMEE=oui (voir Couleurs.qml).
    // Tout est statique : des rectangles qui suivent l'île, aucune animation au repos
    // Lueur (ILE_LUEUR) : trois filets d'accent très clairs, de plus en plus larges, derrière le contour ; sans flou ni effet
    Repeater {
        model: Couleurs.lueur && !fen.oled && !fen.lanceurTailleFixe ? [10, 6, 3] : []
        Rectangle {
            required property int modelData
            x: ile.x - modelData; y: ile.y - modelData
            width: ile.width + 2 * modelData; height: ile.height + 2 * modelData
            radius: ile.radius + modelData
            color: Qt.alpha(Couleurs.accent, 0.07 + (10 - modelData) * 0.012)
            opacity: fen.ouverte || (Couleurs.contourFermee && !fen.pilCachee) ? 1 : 0
            visible: !fen.fondAtlas && !fen.capsuleActive && !fen.surfaceThematique && opacity > 0.01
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
        visible: !fen.oled && !fen.lanceurTailleFixe && !fen.fondAtlas && !fen.capsuleActive && !fen.surfaceThematique && opacity > 0.01
        Behavior on opacity { enabled: !Notifs.enPause && fen.mouv.actif; NumberAnimation { duration: fen.mouv.dureeContour } }
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Couleurs.contour === "discret" ? Qt.alpha(Couleurs.accent, 0.45) : Couleurs.degrade[0] }
            GradientStop { position: 0.5; color: Couleurs.contour === "discret" ? Qt.alpha(Couleurs.accent, 0.45) : Couleurs.degrade[1] }
            GradientStop { position: 1; color: Couleurs.contour === "discret" ? Qt.alpha(Couleurs.accent, 0.45) : Couleurs.degrade[2] }
        }
    }

    // Notification dessinée par le thème, accrochée au bas de la pilule et derrière elle : elle peut en sortir et y rentrer
    Loader {
        id: coucheBanniere
        property real entree: 1
        property real sortie: 0
        property bool garde: false       // le temps du départ ; posée dès l'arrivée, comme celle de chargeurBanniere
        anchors.horizontalCenter: parent.horizontalCenter
        y: fen.basAtlas ? ile.y - height : ile.y + ile.height
        active: fen.annoncePropre || (garde && !fen.ouverte && !fen.enCarte && !Notifs.enPause && !Partage.silence)
        visible: status === Loader.Ready
        enabled: fen.annoncePropre       // partie, elle ne reçoit plus ni clic ni survol
        sourceComponent: Banniere {
            propre: true
            width: presentation?.largeurVoulue ?? 0; height: presentation?.hauteurVoulue ?? 0
            entree: coucheBanniere.entree; sortie: coucheBanniere.sortie
            largeurPilule: ile.width
        }
        function suivre() {
            arriveeBanniere.stop(); departBanniere.stop()
            const anime = !Notifs.enPause && fen.mouv.actif
            if (fen.annoncePropre) {
                garde = true; sortie = 0; entree = 1
                if (anime) arriveeBanniere.start()
            } else if (anime) departBanniere.start(); else garde = false
        }
        Component.onCompleted: if (fen.annoncePropre) suivre()
        Connections { target: fen; function onAnnoncePropreChanged() { coucheBanniere.suivre() } }
        NumberAnimation { id: arriveeBanniere; target: coucheBanniere; property: "entree"; from: 0; to: 1; duration: 430 }
        NumberAnimation { id: departBanniere; target: coucheBanniere; property: "sortie"; from: 0; to: 1; duration: 360; onFinished: coucheBanniere.garde = false }
    }

    PetiteIle {
        id: petiteIle
        anchors.horizontalCenter: parent.horizontalCenter
        y: fen.basAtlas ? parent.height - height - 3 : 3
        effacee: (fen.enPleinEcran?.lastIpcObject.fullscreenClient ?? 0) >= 2      // demandé par l'appli : une vidéo, un jeu
        opacity: effacee && !temoin ? 0 : Math.max(0, 2 * fen.reduction - 1)
        visible: opacity > 0
        scale: 1 + .3 * (1 - fen.reduction); transformOrigin: fen.basAtlas ? Item.Bottom : Item.Top
        TapHandler { enabled: fen.petite; onTapped: fen.clicPilule() }
    }
    // Ce que l'île prend à la souris en plein écran, depuis le bord : la petite, sinon une ligne de 2 px, puis toute la pilule
    Item {
        id: zonePetite
        objectName: "nc-ile-petite-zone"
        z: 2
        visible: fen.enPleinEcran !== null || fen.reduction > 0      // le masque ne suit pas l'échelle de l'île : il est relu à la fin
        anchors.horizontalCenter: parent.horizontalCenter
        y: fen.basAtlas ? parent.height - height : 0
        width: !fen.petite ? ile.width : petiteIle.effacee ? 160 : petiteIle.width
        height: !fen.petite ? fen.margeIle + ile.height : petiteIle.effacee ? 2 : petiteIle.height + 3
        // La marge : les bulles à côté de la pilule (musique, minuteur, agents) comptent aussi
        HoverHandler { id: survolPetite; margin: fen.petite ? 0 : 80; onHoveredChanged: attentePetite.restart() }
        Timer { id: attentePetite; interval: survolPetite.hovered ? 120 : 400; onTriggered: fen.sourisEnHaut = survolPetite.hovered }
    }

    Rectangle {
        id: ile
        objectName: "nc-ile-fond-compact"
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.alignWhenCentered: !fen.capsuleActive || !fen.ilotsSepares
        y: fen.basAtlas ? parent.height - height - fen.margeIle
            : !fen.oled && !fen.lanceurTailleFixe && !fen.fondAtlas && !fen.capsuleActive && !fen.surfaceThematique && Couleurs.forme === "encoche" ? 0 : fen.margeIle
        readonly property real xEcran: fen.origineX + x
        readonly property real yEcran: fen.origineY + y
        // Tailles voulues (le ressort y mène width et height) : lues par fen.revenue()
        // Forme « point » : fermée, l'île n'est qu'un point plein d'accent de 10 px (ouverte, bannière ou carte : comme d'habitude)
        // Survolé, le point redevient l'île d'une ligne, agrandie comme les autres formes
        readonly property bool pointFerme: Couleurs.forme === "point" && !fen.ouverte && !fen.enCarte && !fen.banniere && !fen.confirmGpu
                                           && !fen.confirmNoeud && !fen.demandeClaude && !fen.sessionNoeud && !fen.recherche && !fen.survolTenu
        // Spotlight : la taille est lue à la source (Etat.recherche, posé avant l'ouverture), pas dans fen.taille. Au tour où
        // l'île s'ouvre, fen.taille vaut encore la page (432 x 330 pour Météo) : l'île sautait à cette taille, vide, puis
        // rétrécissait jusqu'au Spotlight
        readonly property real cibleLargeur: fen.ouverte && !fen.ilePropre ? (Etat.recherche ? fen.tailleRecherche.width : fen.taille.width)
            : fen.enCarte ? 460 : fen.banniere ? fen.largeurBanniere : pointFerme ? 10
            : fen.largeurRepos + (fen.survolee ? survolIle.largeurEnPlus : 0)
        readonly property real cibleHauteur: fen.ouverte && !fen.ilePropre ? (Etat.recherche ? fen.tailleRecherche.height : fen.taille.height) : fen.confirmGpu ? fen.hauteurGpu
            : fen.confirmNoeud ? fen.hauteurNoeud : fen.demandeClaude ? fen.hauteurDemande : fen.sessionNoeud ? fen.hauteurSession
            : fen.banniere ? fen.hauteurBanniere : pointFerme ? 10 : fen.hauteurPilule + fen.hauteurSurvol
        property real largeurCapsule: cibleLargeur
        property real hauteurCapsule: cibleHauteur
        readonly property bool dimensionAnimee: fen.capsuleActive || (fen.atlas && fen.pleinEcran)
        readonly property bool spotOled: fen.oled && (fen.recherche || retourSpot)
        // Ces lanceurs révèlent une surface déjà à sa taille finale.
        readonly property bool spotFixe: fen.lanceurTailleFixe && fen.recherche && !fen.lanceurPropre
        width: ressortLargeur.valeur
        height: ressortHauteur.valeur
        // La page a 16 px de marge. Dans un quart de cercle, le retrait diagonal
        // minimal vaut r × (1 − 1/√2). Garder ses quatre coins dans le fond.
        // Seulement au-delà du rayon d'origine des pages (42) : en dessous, ⚙ et la navigation gardent leur
        // place d'avant, au pixel près (rendus de référence).
        readonly property real retraitCoin: {
            const retrait = Math.ceil(radius * (1 - Math.SQRT1_2))
            return retrait > Math.ceil(42 * (1 - Math.SQRT1_2)) ? retrait : 0
        }
        readonly property real rayonTheme: Couleurs.rayon(fen.ouverte ? (fen.recherche ? 28 : 42) : (fen.banniere || fen.enCarte ? 32 : (pointFerme ? 100 : fen.hauteurPilule / 2)), cibleLargeur, cibleHauteur)
        radius: fen.kanagawa && (fen.fondAtlas || fen.surfaceThematique)
            // Bannière : le rayon passe de celui de la pilule à celui du chenal avec la forme (il sautait à l'arrivée et au départ)
            ? Math.min(width / 2, height / 2, fen.hauteurPilule / 2 + (PetalePanneaux.rayonChenal - fen.hauteurPilule / 2)
                * Math.max(chargeurBanniere.item ? chargeurBanniere.item.presenceRayon : 0, (fen.recherche || retourSpot) ? etirementRecherche : 0))
            : fen.dracula && (fen.recherche || retourSpot || fen.surfaceThematique) ? Math.min(width / 2, height / 2, 23)
            : fen.catppuccin && (fen.recherche || retourSpot || fen.surfaceThematique) ? Math.min(width / 2, height / 2, 19)
            : fen.nord && fen.surfaceThematique ? Math.min(width / 2, height / 2, 7)
            : fen.oled && !pointFerme ? Math.min(width / 2, height / 2, 7)
            : fen.apple && !pointFerme ? Math.min(width / 2, height / 2, 24)
            : fen.noctalia && !pointFerme ? Math.min(width / 2, height / 2, fen.surfaceThematique || !fen.ouverte ? 18 : 20)
            : fen.vapeur && !pointFerme ? Math.min(width / 2, height / 2, 14)
            : fen.tokyo && !pointFerme ? Math.min(width / 2, height / 2, 8)
            : fen.synthwave && !pointFerme ? Math.min(width / 2, height / 2, 8)
            : fen.soleil && !pointFerme ? Math.min(width / 2, height / 2, 4)
            : fen.recherche && fen.formatLanceurAtlas.width > 0 ? Math.min(width / 2, height / 2, fen.formatLanceurAtlas.height)
            : fen.fondAtlas || (fen.brut && fen.surfaceThematique) ? 0
            : (PetalePanneaux.angulaire || fen.themePapier) && fen.surfaceThematique ? (fen.banniere ? 4 : 3) : rayonAnime
        property real rayonAnime: fen.surfaceThematique ? (fen.banniere ? 22 : fen.hauteurPilule / 2)
            : fen.ouverte && !fen.recherche ? Math.min(rayonTheme, 16 / (1 - Math.SQRT1_2)) : rayonTheme
        color: spotOled ? Qt.alpha(PetalePanneaux.papier, contenuSpotOled)
            : fen.nord && (fen.recherche || retourSpot)
            || (fen.brut || fen.kanagawa || fen.gruvbox || fen.dracula || fen.catppuccin || fen.nord || fen.oled) && fen.ligneAtlas && !fondRetour
            || fen.lanceurTailleFixe && (fen.recherche || fen.capsuleActive) ? "transparent"
            : fen.dracula && (fen.recherche || fondRetour) ? PetalePanneaux.fondCour
            : fen.gruvbox && (fen.recherche || fondRetour) ? PetalePanneaux.fondAtelier
            : fen.brut && (fen.recherche || retourSpot) ? PetalePanneaux.fondLanceurBrut
            : fen.fondAtlas || fen.surfaceThematique ? PetalePanneaux.papier : fondAnime
        property color fondAnime: fen.surfaceThematique ? PetalePanneaux.papier
            : fen.capsuleActive ? "transparent" : pointFerme ? Couleurs.accent
            : fen.oled || fen.lanceurTailleFixe ? PetalePanneaux.papier
            : Couleurs.forme === "encoche" ? "transparent" : Qt.alpha(Couleurs.fond, Couleurs.forme === "cadre" ? 0.72 : Couleurs.verre)
        border.width: fen.lanceurTailleFixe ? (fen.capsuleActive || fen.recherche || pointFerme ? 0 : 1)
            : fen.oled ? (fen.recherche || (retourSpot && contenuSpotOled > .01) || fen.surfaceThematique ? 1 : 0)
            : fen.nord && (fen.recherche || retourSpot)
            || (fen.brut || fen.kanagawa || fen.gruvbox || fen.dracula || fen.catppuccin || fen.nord) && fen.ligneAtlas && !fondRetour ? 0
            : fen.fondAtlas ? (fen.kanagawa || fen.recherche || retourSpot ? 1 : 0)
            : fen.surfaceThematique || (!fen.capsuleActive && Couleurs.forme === "cadre") ? 1 : 0
        border.color: fen.oled || fen.lanceurTailleFixe || fen.fondAtlas || fen.surfaceThematique ? PetalePanneaux.filet : Couleurs.accent
        opacity: fen.lanceurSorti || coucheSpot.visible ? 0 : Math.max(0, 1 - 2 * fen.reduction)
        scale: 1 - .35 * fen.reduction; transformOrigin: fen.basAtlas ? Item.Bottom : Item.Top
        // Pilule au repos, fermée et à sa taille : le lanceur peut partir d'elle (LanceurFondu.qml)
        readonly property bool auRepos: !fen.ouverte && !fen.banniere && !fen.enCarte && fen.reduction === 0 && Math.abs(width - cibleLargeur) < 1
                                        && Math.abs(height - cibleHauteur) < 1 && cibleHauteur === fen.hauteurPilule
        // Au repos, une capsule de thème peut céder la place à Compact dès l’annonce.
        // Attendre tout de même la fin du fondu si une carte ou le lanceur cachait la pilule.
        readonly property bool peutAnnoncerTel: visible && !pointFerme && !fen.transitionAtlas && !spotFixe
            && compact.opacity >= 0.99 && (opacity >= 0.99 || fen.reduction > 0)       // petite : elle revient pour l'annonce
            && !fen.ouverte && !fen.banniere && !fen.enCarte && !fen.lanceurSorti
        Component.onCompleted: Etat.enregistrerPilule(fen.modelData.name, ile)
        Component.onDestruction: Etat.oublierPilule(fen.modelData.name, ile)

        // Un seul délai pour l'agrandissement, puis l'ouverture, ou le repli après sortie.
        HoverHandler {
            id: survol
            enabled: fen.ouverteParSurvol || ((!fen.capsuleActive || fen.ligneAtlas) && !fen.volumeThematique && !(PetalePanneaux.actif && fen.banniere)
                && Reglages.val("ILE_SURVOL", "oui") !== "non" && !fen.pilCachee)
            onHoveredChanged: {
                attenteSurvol.stop()
                if (!hovered) fen.survolTenu = false
                if (fen.ouverte) {
                    if (!hovered && fen.ouverteParSurvol && !fen.recherche) attenteSurvol.restart()
                } else if (hovered && !fen.appuiRepos) attenteSurvol.restart()
            }
        }
        Timer {
            id: attenteSurvol
            interval: fen.ouverte ? fen.delaiRepliSurvol : (fen.survolTenu ? fen.delaiOuvertureSurvol : 120)
            onTriggered: {
                if (fen.ouverte) {
                    if (fen.ouverteParSurvol && !survol.hovered && !fen.recherche) Etat.fermer()
                } else if (survol.hovered && !fen.appuiRepos) {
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
        // Observer les appuis sur les capsules qui gèrent leurs propres boutons, sans intercepter leurs clics.
        PointHandler {
            id: appuiCapsule
            acceptedButtons: Qt.AllButtons
            enabled: fen.ligneAtlas && survol.enabled && fen.peutOuvrirAuSurvol
        }
        // Observation passive : les contrôles des pages gardent leurs clics et leurs gestes tactiles.
        PointHandler {
            acceptedButtons: Qt.AllButtons
            enabled: fen.ouverteParSurvol
            onActiveChanged: if (active) { fen.ouverteParSurvol = false; attenteSurvol.stop() }
        }
        Behavior on fondAnime { enabled: !fen.capsuleActive && !fen.surfaceThematique && !Notifs.enPause && fen.mouv.actif; ColorAnimation { duration: fen.mouv.duree } }
        // Chaque îlot découpe son propre fond, indépendamment de l'enveloppe animée.
        clip: fen.nord || !fen.capsuleActive || !fen.ilotsSepares
        FormeIle { visible: !fen.oled && !fen.lanceurTailleFixe && !fen.fondAtlas && !fen.capsuleActive && !fen.surfaceThematique && Couleurs.forme === "encoche"; anchors.fill: parent; rayon: ile.radius; couleur: Qt.alpha(Couleurs.fond, Couleurs.verre) }
        // Émail (île fermée : pilule, survol, bannière, carte) : lumière douce en haut et reflet fin sur l'arête, aux
        // couleurs du thème (Couleurs.qml) ; statique, sans flou ni contour. Ouverte, les pages gardent leur fond
        Rectangle {
            anchors.fill: parent
            radius: ile.radius
            visible: !fen.oled && !fen.lanceurTailleFixe && !fen.fondAtlas && !fen.capsuleActive && !fen.surfaceThematique && opacity > 0.01 && (Couleurs.forme === "pilule" || Couleurs.forme === "rectangle")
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
        // Thèmes de l'atlas : la capsule suit toujours sa cible, même quand elle ne sert pas (page ouverte, au ressort).
        // Activée seulement avec dimensionAnimee, elle dépendait de l'ordre des liaisons à l'ouverture du Spotlight : la cible
        // changée avant dimensionAnimee, l'île prenait sa taille finale d'un coup
        readonly property bool capsuleAnimee: animer && (dimensionAnimee || fen.atlas)
        Behavior on largeurCapsule { enabled: ile.capsuleAnimee; NumberAnimation { duration: ile.dureeCapsule; easing.type: Easing.OutCubic } }
        Behavior on hauteurCapsule { enabled: ile.capsuleAnimee; NumberAnimation { duration: ile.dureeCapsule; easing.type: Easing.OutCubic } }
        Ressort {
            id: ressortLargeur; raideur: fen.mouv.raideur; amorti: fen.mouv.amortiL; epsilon: fen.mouv.epsilonPx; anime: ile.animer && !ile.dimensionAnimee
            cible: ile.spotFixe || !ile.dimensionAnimee ? ile.cibleLargeur
                : Math.min(fen.largeurDisponible, ile.spotOled ? Math.round(ile.largeurCapsule) : ile.largeurCapsule)
        }
        Ressort {
            id: ressortHauteur; raideur: fen.mouv.raideur; amorti: fen.mouv.amortiH; epsilon: fen.mouv.epsilonPx; anime: ile.animer && !ile.dimensionAnimee
            cible: ile.spotFixe || !ile.dimensionAnimee ? ile.cibleHauteur : ile.spotOled ? Math.round(ile.hauteurCapsule) : ile.hauteurCapsule
        }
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
        readonly property real etirementRecherche: fen.lanceurPropre ? 0 : (fen.lanceurAtlas || fen.largeurRecherche < 400)
            ? Math.max(0, Math.min(1, (width - debutEtirement) / Math.max(1, fen.largeurRecherche - debutEtirement)))
            : Math.max(0, Math.min(1, (width - 260) / 140))
        // Retour vers la pilule (atlas) : le lanceur finit de s'effacer à l'arrivée, même quand la pilule est plus large que
        // 65 % du lanceur (Gruvbox, Dracula, OLED) ; sinon son texte restait à 7-26 % sur la pilule jusqu'au repos
        readonly property real debutEtirement: Math.max(fen.largeurRecherche * .65, retourSpot && fen.atlas ? cibleLargeur : 0)
        // Retour du Spotlight vers la pilule (pas vers une page : alors l'île reste ouverte)
        readonly property bool retourSpot: retourRecherche.running && !fen.ouverte && !fen.banniere && !fen.enCarte
        // L'île garde le fond et le filet du lanceur tant que son contenu est dessiné (opacité > 0,01, voir Recherche plus
        // bas), puis plus rien sous la capsule, sans attendre le minuteur « repos » ; ligneAtlas (survol, appui) n'en dépend pas
        readonly property bool fondRetour: retourSpot && etirementRecherche > .01
        // Relief nocturne : premier temps au filet seul, sans déplacement du contenu.
        readonly property real contenuSpotOled: fen.oled ? etirementRecherche * Math.max(0, (fen.fonduSpot - .45) / .55) : 0

        Compact {
            id: compact
            // Toujours sur la ligne du haut : au survol, l'île grandit vers le bas (progression) et des deux côtés (loupe)
            y: fen.basAtlas ? parent.height - height : 0
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width
            height: fen.hauteurPilule
            terminalAtlas: fen.terminalAtlas
            // Un texte qui s'allonge (étape d'un agent) est là tout de suite, l'île le rejoint avec son ressort : le contenu
            // se réduit le temps qu'elle grandisse, au lieu d'être rogné des deux côtés (« 6:50 » ; long avec ILE_ANIM=doux)
            // Contenu de 32 px ou moins (forme « point ») ou largeur pas encore connue : échelle 1, jamais NaN ni 0 au repos
            scale: !(compact.largeur > 32) ? 1 : Math.max(0, Math.min(1, (ile.width - 32) / (compact.largeur - 32)))
            visible: !ile.pointFerme && !fen.capsuleActive && !fen.transitionAtlas && !ile.spotFixe
            opacity: fen.recherche ? (fen.spotDepuisPilule ? 1 - ile.etirementRecherche : 0)
                     : (ile.retourSpot ? 1 - ile.etirementRecherche : (fen.ouverte || fen.banniere || fen.enCarte ? 0 : 1))
            // Durée relue au départ du fondu (targetValue) : liée à fen.banniere, elle gardait 220 ms à l'arrivée d'une
            // bannière, et l'heure de la pilule restait par-dessus son contenu
            Behavior on opacity {
                id: fonduCompact
                enabled: !Notifs.enPause && !fen.recherche && !ile.retourSpot
                NumberAnimation { duration: fonduCompact.targetValue < 0.5 ? 90 : 220; easing.type: Easing.OutCubic }
            }
        }
        Loader {
            id: capsule
            anchors.fill: parent
            active: fen.capsuleActive || fen.transitionAtlas
            enabled: !fen.pilCachee && !fen.recherche
            // Départ d'une bannière : la pilule du thème revient à mesure que la bannière s'efface (sur les thèmes de l'atlas,
            // elle porte aussi le fond de l'île : la retarder laissait le texte sans fond). Ouverte (capsule Notifications
            // ou Musique), la bannière n'est plus là (presence nulle) : pleine opacité
            opacity: fen.transitionAtlas ? (fen.oled && fen.recherche ? 0 : 1 - ile.etirementRecherche) : 1 - (chargeurBanniere.item ? chargeurBanniere.item.presence : 0)
            z: fen.nord && fen.transitionAtlas ? 1 : 0
            sourceComponent: fen.soleil ? capsuleSoleil : fen.synthwave ? capsuleSynthwave : fen.tokyo ? capsuleTokyo : fen.vapeur ? capsuleVapeur : fen.noctalia ? capsuleNoctalia : fen.apple ? capsuleApple : fen.oled ? capsuleOled : fen.nord ? capsuleNord : fen.catppuccin ? capsuleCatppuccin : fen.dracula ? capsuleDracula : fen.gruvbox ? capsuleGruvbox
                : fen.brut ? capsuleBrut
                : fen.ligneAtlas || fen.transitionAtlas ? piluleKanagawa
                : fen.kanagawa ? capsuleKanagawa : fen.neutre ? capsuleNeutre
                : fen.cyberJaune ? capsuleCyberJaune : fen.foret ? capsuleForet
                : fen.matrice ? capsuleMatrice : fen.ocean ? capsuleOcean : fen.themePapier ? capsulePapier
                : fen.penombre ? capsulePenombre : fen.pluieVerte ? capsulePluieVerte
                : fen.retro ? capsuleRetro : fen.roseAube ? capsuleRoseAube : capsuleSakura
        }
        Connections {
            target: capsule.item
            function onBasculerPage(nom) { fen.basculerContexte(nom) }
            function onReplier() { Etat.fermer() }
            function onOuvrirControle() { Etat.ouvrirControle(fen.modelData.name, "accueil") }
            function onBasculerAgents(source) { fen.basculerPanneauAgents(source) }
            function onOuvrirAppel() { Etat.ouvrirPage(fen.modelData.name, "appel") }
        }
        Binding {
            target: capsule.item
            property: "integrerAgents"
            value: !fen.agentsEnSatelliteForce
            when: capsule.item !== null && ("integrerAgents" in capsule.item)
        }
        Component {
            id: piluleKanagawa
            PiluleKanagawa {
                variante: fen.variante
                page: ""
                hauteurRepos: fen.hauteurAtlas
                largeurMax: fen.largeurCapsuleMax
                agrandie: fen.survolee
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
                largeurMax: fen.largeurCapsuleMax
                hauteurRepos: fen.hauteurAtlas
                agrandie: fen.survolee
            }
        }
        Component {
            id: capsuleKanagawa
            IleKanagawa {
                variante: fen.variante
                page: fen.capsuleOuverte ? Etat.vueActive : ""
                largeurMax: fen.largeurCapsuleMax
                hauteurRepos: fen.hauteurAtlas
            }
        }
        Component {
            id: capsuleGruvbox
            IleGruvbox {
                variante: fen.variante
                page: fen.capsuleOuverte ? Etat.vueActive : ""
                largeurMax: fen.largeurCapsuleMax
                hauteurRepos: fen.hauteurAtlas
                agrandie: fen.survolee
            }
        }
        Component {
            id: capsuleDracula
            IleDracula {
                variante: fen.variante
                page: fen.capsuleOuverte ? Etat.vueActive : ""
                largeurMax: fen.largeurCapsuleMax
                hauteurRepos: fen.hauteurAtlas
                agrandie: fen.survolee
                dureeEntree: ile.animer ? fen.mouv.duree : 0
            }
        }
        Component {
            id: capsuleCatppuccin
            IleCatppuccin {
                variante: fen.variante
                page: fen.capsuleOuverte ? Etat.vueActive : ""
                largeurMax: fen.largeurCapsuleMax
                hauteurRepos: fen.hauteurAtlas
                agrandie: fen.survolee
            }
        }
        Component {
            id: capsuleNord
            IleNord {
                variante: fen.variante
                page: fen.capsuleOuverte ? Etat.vueActive : ""
                largeurMax: fen.largeurCapsuleMax
                hauteurRepos: fen.hauteurAtlas
                agrandie: fen.survolee
                enBas: fen.basAtlas
            }
        }
        Component {
            id: capsuleOled
            IleOled {
                variante: fen.variante
                page: fen.capsuleOuverte ? Etat.vueActive : ""
                largeurMax: fen.largeurCapsuleMax
                hauteurRepos: fen.hauteurAtlas
                agrandie: fen.survolee
            }
        }
        Component {
            id: capsuleApple
            IleApple {
                variante: fen.variante
                page: fen.capsuleOuverte ? Etat.vueActive : ""
                largeurMax: fen.largeurCapsuleMax
                hauteurRepos: fen.hauteurAtlas
                agrandie: fen.survolee
            }
        }
        Component {
            id: capsuleNoctalia
            IleNoctalia {
                variante: fen.variante
                page: fen.capsuleOuverte ? Etat.vueActive : ""
                largeurMax: fen.largeurCapsuleMax
                hauteurRepos: fen.hauteurAtlas
                agrandie: fen.survolee
            }
        }
        Component {
            id: capsuleVapeur
            IleVapeur {
                variante: fen.variante
                page: fen.capsuleOuverte ? Etat.vueActive : ""
                largeurMax: fen.largeurCapsuleMax
                hauteurRepos: fen.hauteurAtlas
                agrandie: fen.survolee
                terminal: compact.mode === "terminal"
            }
        }
        Component {
            id: capsuleTokyo
            IleTokyo {
                variante: fen.variante
                page: fen.capsuleOuverte ? Etat.vueActive : ""
                largeurMax: fen.largeurCapsuleMax
                hauteurRepos: fen.hauteurAtlas
                agrandie: fen.survolee
                terminal: compact.mode === "terminal"
            }
        }
        Component {
            id: capsuleSynthwave
            IleSynthwave {
                variante: fen.variante
                page: fen.capsuleOuverte ? Etat.vueActive : ""
                largeurMax: fen.largeurCapsuleMax
                hauteurRepos: fen.hauteurAtlas
                agrandie: fen.survolee
                enBas: fen.basAtlas
                terminal: compact.mode === "terminal"
            }
        }
        Component {
            id: capsuleSoleil
            IleSoleil {
                variante: fen.variante
                page: fen.capsuleOuverte ? Etat.vueActive : ""
                largeurMax: fen.largeurCapsuleMax
                hauteurRepos: fen.hauteurAtlas
                agrandie: fen.survolee
                terminal: compact.mode === "terminal"
            }
        }
        SurvolIle {
            id: survolIle
            anchors.fill: parent
            montre: fen.survolee
            ligne: fen.hauteurPilule
            atlas: fen.ligneAtlas
            enBas: fen.basAtlas
            z: fen.ligneAtlas ? 1 : 0
            onChercher: Etat.chercher(fen.modelData.name)
            mouv: fen.mouv
            largeurRepos: fen.largeurRepos
            largeurMax: fen.largeurDisponible
        }

        // Régie vidéo : dévoiler l'écran à sa taille finale derrière un filet, sans fondu ni zoom.
        Item {
            id: reveleSpot
            objectName: "nc-spotlight-balayage-video"
            width: ile.width
            height: visible ? Math.max(2, Math.round(ile.height * fen.fonduSpot)) : 0
            visible: fen.vapeur && fen.recherche && !fen.lanceurPropre
            clip: true
            Rectangle {
                height: 2; gradient: PetalePanneaux.filetVideo
                visible: fen.fonduSpot < 1
                width: parent.width
                anchors.bottom: parent.bottom
                z: 1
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
            parent: fen.lanceurPropre ? coucheSpot : fen.vapeur ? reveleSpot : ile
            width: parent === coucheSpot ? parent.width : ile.width; height: parent === coucheSpot ? parent.height : ile.height
            active: fen.recherche || fen.pleinEcran || occupe     // pleinEcran : tant que l'île est encore large
            sourceComponent: Recherche {
                actif: fen.recherche
                enabled: fen.recherche
                atlas: fen.lanceurAtlas
                ongletsEnLigne: (fen.catppuccin || fen.nord || fen.oled || fen.apple || fen.soleil) && fen.largeurRecherche >= 320
                avancement: fen.fonduSpot; anime: ile.animer
                largeurPilule: ile.width; hauteurPilule: ile.height
                place: Qt.size(fen.modelData.width, fen.modelData.height - fen.margeIle - 5)
                scale: fen.lanceurPropre ? 1 : fen.synthwave && fen.recherche ? .48 + .52 * fen.fonduSpot
                    : fen.apple && fen.recherche ? .78 + .22 * fen.fonduSpot : 1
                transform: Translate {
                    x: fen.lanceurPropre ? 0 : fen.tokyo && fen.recherche ? ile.width * (1 - fen.fonduSpot)
                        : fen.kanagawa && fen.recherche ? (1 - fen.fonduSpot) * 24 : 0
                    y: fen.lanceurPropre ? 0 : fen.synthwave && fen.recherche ? -Math.min(28, ile.height * .15) * (1 - fen.fonduSpot)
                        : fen.nord && (fen.recherche || ile.retourSpot)
                        ? (1 - (fen.recherche ? fen.fonduSpot : ile.etirementRecherche)) * 24
                        : fen.gruvbox && fen.recherche ? (fen.fonduSpot - 1) * 18 : 0
                }
                opacity: fen.lanceurPropre ? 1 : fen.vapeur || fen.tokyo || fen.synthwave ? (fen.recherche ? 1 : 0)
                    : fen.soleil ? (fen.recherche ? Math.max(0, (fen.fonduSpot - .60) / .40) : 0)
                    : fen.apple || fen.noctalia ? (fen.recherche ? fen.fonduSpot : 0)
                    : !(fen.recherche || ile.retourSpot) ? 0 : fen.oled ? ile.contenuSpotOled
                    : ile.etirementRecherche * (fen.dracula || fen.catppuccin || fen.nord ? 1 : fen.fonduSpot)
                visible: opacity > 0.01
                // Sortie vers une page, une bannière ou une carte : l'île reste large, le contenu s'efface en 120 ms au lieu de sauter
                Behavior on opacity { enabled: !fen.lanceurTailleFixe && !Notifs.enPause && !fen.recherche && !ile.retourSpot; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
            }
            Loader {
                anchors.fill: parent
                active: fen.soleil && !fen.lanceurPropre && fen.recherche && fen.fonduSpot < 1
                sourceComponent: TracePlanCoupe { progression: fen.fonduSpot }
            }
            Repeater {
                model: (fen.dracula || fen.catppuccin) && !fen.lanceurPropre && fen.recherche && fen.fonduSpot < 1 ? 2 : 0
                Rectangle {
                    required property int index
                    readonly property real demi: Math.max(0, (spot.width - 4) / 2)
                    width: demi * (1 - fen.fonduSpot)
                    height: Math.max(0, spot.height - 4)
                    x: index === 0 ? 2 : spot.width - width - 2; y: 2
                    radius: Math.min(fen.catppuccin ? 16 : 21, width / 2, height / 2)
                    z: 1
                    color: fen.catppuccin ? PetalePanneaux.fondDoux : PetalePanneaux.fondCour
                    border.color: fen.catppuccin ? Qt.alpha(PetalePanneaux.accent, .35) : PetalePanneaux.filet
                }
            }
        }
        Connections {
            target: spot.item
            ignoreUnknownSignals: true
            function onOccupeChanged() { spot.occupe = spot.item ? spot.item.occupe : false }
        }

        // Bannière : contenu posé à sa taille finale (le texte n'est pas remis en page à chaque image), qui grandit et
        // apparaît avec l'île, image par image : échelle et opacité suivent la forme (0 : pilule, 1 : bannière), dans les
        // deux sens, sans fondu ni durée à part. Il n'apparaissait qu'à 70 % de la hauteur, puis en 180 ms : l'île restait
        // une forme vide près de 200 ms (ILE_ANIM=doux). Sans animation, la forme est atteinte d'un coup : contenu aussi
        Loader {
            id: chargeurBanniere
            anchors.centerIn: parent
            // Gardée 400 ms après le départ, le temps que le contenu s'efface avec l'île : « garde » est posée dès l'arrivée.
            // Un minuteur relancé au départ l'était parfois après la mise à jour de « active » : la bannière disparaissait
            // d'un coup, puis était recréée, vide et invisible, pour rien
            property bool garde: false
            Component.onCompleted: garde = fen.banniere
            active: fen.banniere || (garde && !Notifs.enPause && !Partage.silence)    // en pause ou écran partagé : retirée tout de suite
            // Partie, elle ne reçoit plus ni clic ni survol : un clic tardif ouvrait une notification déjà fermée
            enabled: fen.banniere
            sourceComponent: Banniere {
                width: fen.largeurBanniere
                height: hauteurVoulue
                // Chemin fait depuis la pilule (0) jusqu'à la taille de cette bannière (1), plafonné : une notification
                // remplacée par une plus petite ou un ressort qui dépasse ne l'effacent pas
                readonly property real forme: Math.max(0, Math.min(1, (ile.height - fen.hauteurPilule) / Math.max(20, height - fen.hauteurPilule)))
                // Nulle dès qu'une page, le Spotlight, une capsule ou une carte prend la place : rien par-dessus
                readonly property real presence: fen.ouverte || fen.enCarte ? 0 : forme
                // Rayon (Kanagawa) : chemin jusqu'à la plus petite bannière, pour qu'il ne bouge pas d'une
                // notification à l'autre, plus haute (il repartait vers celui de la pilule)
                readonly property real presenceRayon: fen.ouverte || fen.enCarte ? 0
                    : Math.max(0, Math.min(1, (ile.height - fen.hauteurPilule) / Math.max(20, fen.hauteurBanniereMin - fen.hauteurPilule)))
                scale: Math.min(1, ile.width / width)               // la largeur seule : pas de saut quand la hauteur change
                opacity: Math.max(0, Math.min(1, (presence - .15) / .45))
                visible: opacity > 0.01
            }
        }
        Timer { id: garderBanniere; interval: 400; onTriggered: if (!fen.banniere) chargeurBanniere.garde = false }
        Loader {
            id: chargeurDemande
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
        Connections { target: fen; function onBanniereChanged() { if (fen.banniere) chargeurBanniere.garde = true; else garderBanniere.restart() } }

        MouseArea {
            id: appuiPilule
            anchors.fill: parent
            enabled: !fen.capsuleActive && !fen.ouverte && !fen.banniere && !fen.enCarte && !fen.pilCachee
            acceptedButtons: Qt.LeftButton | Qt.RightButton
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
                               : fen.clicPilule())))))))))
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
            enabled: !fen.capsuleActive && fen.ouverte && fen.points && !fen.recherche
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
                readonly property size t: fen.tailles[modelData] || fen.tailles.notifications
                readonly property bool active: modelData === Etat.vueActive
                // Une page visitée reste prête tant que l'île est ouverte, et les deux voisines de la page affichée sont
                // préparées à l'avance, sans bloquer (asynchrone) : glisser vers elles ne fige plus l'île le temps de les
                // construire (revue PERF-02) ; tout est libéré quand l'île se ferme
                property bool dejaVue: false
                onActiveChanged: if (active) dejaVue = true
                readonly property bool voisine: Math.abs(index - Etat.vue) <= 1
                Connections { target: fen; function onOuverteChanged() { if (!fen.ouverte) pageIle.dejaVue = false } }
                x: (ile.width - t.width) / 2 + 16
                width: Math.max(0, t.width - 32 - Math.max(fen.points ? 22 : 0, boutonPage.width + boutonPage.anchors.rightMargin - 12))
                height: t.height - 32
                y: ressortPage.valeur
                // Glissement seulement d'une page montrée à une autre : à l'ouverture (« page », Spotlight vers une page),
                // la page arrivait d'une place périmée, celle de la dernière page vue, et remontait en apparaissant
                Ressort { id: ressortPage; cible: 16 + (pageIle.index - Etat.vue) * (ile.height * 0.6); raideur: 3.6; amorti: 0.4; anime: fen.pageMontree && fen.mouv.actif && !Notifs.enPause }
                // Le contenu apparaît quand l'île a presque sa taille ; s'efface dès qu'elle se referme ou change de page
                opacity: !fen.capsuleActive && fen.ouverte && !fen.recherche && active && ile.height > t.height * 0.72 && chargeur.status === Loader.Ready ? 1 : 0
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
                    // Île fermée : la page affichée reste prête, sauf sous une pilule de thème, qui revient après chaque réaction
                    // (volume…) : la page était construite puis jetée à chaque fois
                    active: !fen.capsuleActive && (pageIle.visible || (pageIle.active && (fen.ouverte || !PetalePanneaux.actif))
                                                   || (fen.ouverte && (pageIle.dejaVue || pageIle.voisine)))
                    sourceComponent: ({ concentration: pConcentration, musique: pMusique, sante: pSante, claude: pClaude,
                                        assistant: pAssistant, presse: pPresse, appel: pAppel, terminal: pTerminal,
                                        resume: pResume })[pageIle.modelData] || pNotifs
                }
            }
        }
        Component { id: pAppel; PageAppel {} }
        Component { id: pTerminal; PageTerminal {} }
        Component { id: pResume; PageResume {} }
        Component { id: pConcentration; PageConcentration {} }
        Component { id: pMusique; Musique {} }
        Component { id: pNotifs; PageNotifs {} }
        Component { id: pSante; Sante {} }
        Component { id: pClaude; Claude {} }
        Component { id: pAssistant; Assistant {} }
        Component { id: pPresse; Presse {} }

        // Points de page et ⚙ : ils apparaissent avec la page (pageMontree), en fondu ; dessinés dès l'ouverture, ils
        // tombaient sur la pilule, la bannière ou le lanceur qui s'étiraient encore. Partis tout de suite à la fermeture
        Item {
            anchors.fill: parent
            visible: opacity > 0.01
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
                visible: !fen.capsuleActive && fen.ouverte && fen.points
                pages: Etat.vues; courant: Etat.vue
                onChoisir: nom => Etat.aller(nom)
            }

            // ⚙ : les réglages de la page affichée (fenêtre des réglages sur la bonne section)
            ReglagesIle {
                id: boutonPage
                anchors.right: parent.right; anchors.rightMargin: Math.max(5, ile.retraitCoin)
                anchors.bottom: parent.bottom; anchors.bottomMargin: Math.max(8, ile.retraitCoin)
                visible: !fen.capsuleActive && fen.ouverte && !fen.recherche && ile.height > fen.taille.height * 0.8
                vue: Etat.vueActive
                onOuvert: Etat.fermer()
            }
        }

        focus: fen.ouverte
        Keys.onEscapePressed: Etat.fermer()
        Keys.onUpPressed: e => { if (fen.capsuleActive) e.accepted = false; else Etat.changerVue(-1) }
        Keys.onDownPressed: e => { if (fen.capsuleActive) e.accepted = false; else Etat.changerVue(1) }
        Keys.onLeftPressed: e => { if (fen.capsuleActive) e.accepted = false; else Etat.changerVue(-1) }
        Keys.onRightPressed: e => { if (fen.capsuleActive) e.accepted = false; else Etat.changerVue(1) }
    }
    // Lanceur dessiné par le thème : il part de la pilule, qu'il cache, et prend la place qu'il demande
    Item {
        id: coucheSpot
        anchors.horizontalCenter: parent.horizontalCenter
        y: fen.basAtlas ? ile.y + ile.height - height : ile.y
        width: fen.tailleRecherche.width; height: fen.tailleRecherche.height
        visible: fen.lanceurPropre && (fen.recherche || sortieSpot.running)
    }
}
