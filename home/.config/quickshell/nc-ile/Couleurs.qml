pragma Singleton
// Couleurs de l'île : celles du terminal, pour qu'elle fasse partie de la config comme les fenêtres.
// nc-theme-sync les tire du fond d'écran (comme le thème de kitty) dans ~/.config/nc/palette-ile.json, relu dès
// qu'il change : fond et textes du terminal, gris en paliers au-dessus du fond, accent du terminal (curseur,
// onglet actif) et couleurs ANSI pour les états (vert : recharge, orange : minuteur, rouge : alerte…), contour
// dans la teinte de l'accent (adoucie, nuancée d'un bord à l'autre). Sur une couleur vive, icônes et textes prennent la couleur du fond (comme l'onglet actif).
// Réglages (nc-reglages, ~/.config/nc/reglages.conf) :
//   ILE_STYLE=terminal (par défaut) | noir (île noire d'iPhone, couleurs d'Apple)
//   ILE_CONTOUR=degrade (par défaut, l'accent fondu au milieu) | discret (filet de l'accent) | aucun
//   Allure (par défaut : celle d'avant, rien ne change) :
//   ILE_RAYON=auto ou normal (rayons d'origine, 100) | carre (0) | doux (50) | rond (200) ; ou 0 à 200 : % des rayons d'origine, plafonné à la demi-taille
//   ILE_CONTOUR_EPAISSEUR=2 (0 à 4 px) ; ILE_VERRE=100 (85 à 100 % d'opacité du fond, sans flou)
//   ILE_POLICE=Adwaita Sans, ou une liste « A, B » : la première installée (aucune : Adwaita Sans) ; ILE_MAJUSCULES=non | oui
//   ILE_FORME=pilule (par défaut) | encoche (collée au bord haut, coins du haut carrés) | rectangle (coins faibles) | cadre (bordure d'accent fine, voile du fond à 72 % : le texte reste lisible sur un fond clair) | point (fermée : un point d'accent de 10 px)
//   ILE_ANIM=ressort (allure d'origine) | doux | vif | sec ; ILE_LUEUR=non | oui (halo autour de l'île ouverte)
//   ILE_EMAIL=email (par défaut) | petale | velours | estampe | feuillet | trace | strate | relief : finition de l'Émail de l'île fermée (plus bas)
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: c

    property var p: ({})                 // palette du terminal (vide : couleurs d'Apple)
    readonly property string style: Reglages.val("ILE_STYLE", "terminal") === "noir" ? "noir" : "terminal"
    readonly property string contour: ["degrade", "discret", "aucun"].indexOf(Reglages.val("ILE_CONTOUR", "")) >= 0
                                      ? Reglages.val("ILE_CONTOUR", "") : "degrade"

    // Allure : chaque valeur invalide retombe sur celle d'origine
    readonly property real rayonPct: {
        const r = Reglages.val("ILE_RAYON", "auto")
        const noms = { "auto": 100, "normal": 100, "carre": 0, "doux": 50, "rond": 200 }
        if (Object.keys(noms).indexOf(r) >= 0) return noms[r]
        const n = /^[0-9]+$/.test(r) ? parseInt(r) : 100
        return n <= 200 ? n : 100                   // 100 : rayons d'origine
    }
    readonly property string forme: ["encoche", "rectangle", "cadre", "point"].indexOf(Reglages.val("ILE_FORME", "")) >= 0 ? Reglages.val("ILE_FORME", "") : "pilule"
    // Rectangle et cadre : tous les rayons de l'île (pages comprises) restent faibles
    readonly property real rayonFinal: forme === "rectangle" || forme === "point" ? Math.min(rayonPct, 12) : (forme === "cadre" ? Math.min(rayonPct, 5) : rayonPct)
    // Rayon d'un élément de taille w x h : « base » est son rayon d'origine, multiplié par le réglage, jamais au-delà de la demi-taille
    function rayon(base, w, h) { return Math.min(base * rayonFinal / 100, Math.min(w, h) / 2) }
    function entier(cle, defaut, mini, maxi) {
        const r = Reglages.val(cle, "")
        const n = /^[0-9]+$/.test(r) ? parseInt(r) : defaut
        return n >= mini && n <= maxi ? n : defaut
    }
    readonly property int epaisseur: entier("ILE_CONTOUR_EPAISSEUR", 2, 0, 4)
    readonly property real verre: entier("ILE_VERRE", 100, 85, 100) / 100
    readonly property bool majuscules: Reglages.val("ILE_MAJUSCULES", "non") === "oui"
    // ILE_ACCENTS=accent : jauges, barres de la musique et du volume dans la couleur d'accent du thème (sinon : texte)
    readonly property color jauge: Reglages.val("ILE_ACCENTS", "texte") === "accent" ? accent : texte
    readonly property bool lueur: Reglages.val("ILE_LUEUR", "non") === "oui"
    // ILE_CONTOUR_FERMEE=oui : contour et lueur aussi autour de la pilule fermée (sinon : île ouverte seulement)
    readonly property bool contourFermee: Reglages.val("ILE_CONTOUR_FERMEE", "non") === "oui"
    readonly property string police: {
        var installees = Qt.fontFamilies(), liste = String(Reglages.val("ILE_POLICE", "")).split(",")
        for (var i = 0; i < liste.length; i++) {
            var nom = liste[i].trim()
            if (nom !== "" && installees.indexOf(nom) >= 0) return nom
        }
        return "Adwaita Sans"
    }
    // Délègue à Mouvement quand présent (repli autonome pour les essais hors écran ne chargeant que Couleurs)
    readonly property string animNom: {
        if (typeof Mouvement !== "undefined") return Mouvement.profilBase
        var v = Reglages.val("ILE_ANIM", "ressort")
        return (v === "ressort" || v === "doux" || v === "vif" || v === "sec") ? v : "ressort"
    }
    readonly property var anim: {
        if (typeof Mouvement !== "undefined") {
            var b = Mouvement.profils[Mouvement.profilBase]
            var f = Mouvement.vitessePct / 100
            return {
                raideur: f === 1 ? b.raideur : Number((b.raideur * f).toFixed(3)),
                amortiL: b.amortiL,
                amortiH: b.amortiH,
                duree: Mouvement.echelonnerDuree(b.duree, f),
                courbe: b.courbe,
                contour: Mouvement.echelonnerDuree(b.dureeContour, f),
                spot: Mouvement.echelonnerDuree(b.dureeSpot, f)
            }
        }
        var def = ({
            "ressort": { raideur: 3.4, amortiL: 0.34, amortiH: 0.36, duree: 280, courbe: Easing.OutCubic, contour: 220, spot: 170 },
            "doux":    { raideur: 2.2, amortiL: 0.7,  amortiH: 0.7,  duree: 400, courbe: Easing.InOutQuad, contour: 320, spot: 240 },
            "vif":     { raideur: 5.5, amortiL: 0.28, amortiH: 0.3,  duree: 200, courbe: Easing.OutBack,  contour: 150, spot: 120 },
            "sec":     { raideur: 8,   amortiL: 1,    amortiH: 1,    duree: 120, courbe: Easing.Linear,   contour: 100, spot: 90 }
        })
        return def[animNom]
    }

    FileView {
        path: Quickshell.env("HOME") + "/.config/nc/palette-ile.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { c.p = JSON.parse(text()) } catch (e) { c.p = {} } }
        onLoadFailed: c.p = {}
    }

    readonly property bool terminal: style === "terminal" && p.fond !== undefined
    function v(cle, apple) { return terminal && p[cle] ? p[cle] : apple }

    // Palette sombre (par défaut, y compris sans palette ni style noir) ou claire (fond clair, texte sombre) : « sombre » de palette-ile.json
    readonly property bool sombre: !(terminal && p.sombre === false)
    // Filet ou reflet posé sur un fond de carte : blanc en sombre, la couleur du texte en clair (le blanc y serait invisible)
    readonly property color voile: sombre ? "#ffffff" : texte

    readonly property color fond: v("fond", "#000000")
    readonly property color texte: v("texte", "#ffffff")
    readonly property color texteSec: v("texteSec", "#98989d")
    readonly property color texteDoux: v("texteDoux", "#d1d1d6")

    readonly property color carte: v("carte", "#1c1c1e")
    readonly property color carteSurvol: v("carteSurvol", "#242426")
    readonly property color gris2: v("gris2", "#2c2c2e")
    readonly property color gris3: v("gris3", "#3a3a3c")
    readonly property color gris4: v("gris4", "#48484a")
    readonly property color gris5: v("gris5", "#5a5a5e")

    readonly property color accent: v("accent", "#0a84ff")
    readonly property color accentClair: terminal ? Qt.lighter(accent, 1.12) : "#409cff"
    readonly property color surAccent: v("surAccent", "#ffffff")
    // Icône ou texte posé sur une couleur vive (vert, orange, jaune…) : sombre dans le terminal, blanc chez Apple
    readonly property color surCouleur: v("surCouleur", "#ffffff")

    readonly property color rouge: v("rouge", "#ff453a")
    readonly property color vert: v("vert", "#30d158")
    readonly property color jaune: v("jaune", "#ffd60a")
    readonly property color orange: v("orange", "#ff9f0a")
    readonly property color bleu: v("bleu", "#0a84ff")
    readonly property color violet: v("violet", "#5e5ce6")
    readonly property color rose: v("rose", "#ff375f")
    readonly property color fondVert: v("fondVert", "#0d3318")
    readonly property color fondOrange: v("fondOrange", "#3a2a10")

    // Contour : dégradé des fenêtres, filet de l'accent, ou rien
    readonly property var degrade: terminal && p.bordure ? p.bordure : [accent, accent, accent]
    readonly property bool aContour: contour !== "aucun" && (terminal || contour === "discret")

    // Émail (île fermée, Ile.qml) : surface mate du fond du thème, une lumière douce en haut et un reflet fin sur
    // l'arête ; du blanc posé sur le fond, donc teinté par chaque thème. Pas de flou, pas de contour
    // ILE_EMAIL (posé par le thème) : sa finition, mêmes règles pour toutes, chacune dans la famille du geste de son thème
    // (docs/superpowers/specs/2026-11-30-iles-par-theme.md) ; inconnue ou absente : « email », l'allure d'origine.
    //   voile : part d'accent posée sur la surface ; lumiere, reflet : blanc, accent ou texte ;
    //   debut, pic, fin : le reflet le long de l'arête (opacité à gauche, endroit le plus vif, opacité à droite) ;
    //   assise : filet sous l'île, l'épaisseur de l'émail (accent, ombre ou texte) ; trace : l'assise part de la gauche
    //   et s'efface ; coin : coin haut droit replié ; portee : ombre portée d'accent, en aplats décalés (sans flou), pour
    //   détacher l'île d'un fond d'écran presque de sa couleur (Sakura clair)
    readonly property var finitions: ({
        email:    { voile: 0,    lumiere: "blanc",  reflet: "blanc",  debut: 0,    pic: 0.46, fin: 0,    assise: "",       trace: false, coin: false, portee: false },
        petale:   { voile: 0.1,  lumiere: "blanc",  reflet: "blanc",  debut: 0.35, pic: 0.5,  fin: 0.35, assise: "accent", trace: false, coin: false, portee: true },
        velours:  { voile: 0.05, lumiere: "accent", reflet: "accent", debut: 0,    pic: 0.5,  fin: 0,    assise: "ombre",  trace: false, coin: false, portee: false },
        estampe:  { voile: 0,    lumiere: "blanc",  reflet: "texte",  debut: 1,    pic: 0.22, fin: 0.12, assise: "",       trace: false, coin: false, portee: false },
        feuillet: { voile: 0,    lumiere: "blanc",  reflet: "blanc",  debut: 0.5,  pic: 0.5,  fin: 0.5,  assise: "texte",  trace: false, coin: true,  portee: false },
        trace:    { voile: 0.03, lumiere: "blanc",  reflet: "blanc",  debut: 0,    pic: 0.46, fin: 0,    assise: "accent", trace: true,  coin: false, portee: false },
        strate:   { voile: 0,    lumiere: "blanc",  reflet: "blanc",  debut: 0.5,  pic: 0.5,  fin: 0.5,  assise: "texte",  trace: false, coin: false, portee: false },
        relief:   { voile: 0.1,  lumiere: "blanc",  reflet: "texte",  debut: 0.35, pic: 0.5,  fin: 0.35, assise: "texte",  trace: false, coin: false, portee: true }
    })
    readonly property string finition: finitions.hasOwnProperty(Reglages.val("ILE_EMAIL", "")) ? Reglages.val("ILE_EMAIL", "") : "email"
    readonly property var email: finitions[finition]
    readonly property color emailVoile: Qt.alpha(accent, email.voile)
    readonly property color emailLumiere: email.lumiere === "accent" ? Qt.alpha(accent, sombre ? 0.1 : 0.16) : Qt.rgba(1, 1, 1, sombre ? 0.06 : 0.3)
    readonly property color emailReflet: Qt.tint(fond, email.reflet === "accent" ? Qt.alpha(accent, sombre ? 0.6 : 0.75)
                                                 : email.reflet === "texte" ? Qt.alpha(texte, sombre ? 0.85 : 0.6)
                                                 : Qt.rgba(1, 1, 1, sombre ? 0.4 : 0.85))
    readonly property color emailAssise: email.assise === "accent" ? Qt.alpha(accent, email.trace ? 0.9 : (sombre ? 0.45 : 0.6))
                                         : email.assise === "ombre" ? Qt.rgba(0, 0, 0, sombre ? 0.4 : 0.12) : Qt.alpha(texte, sombre ? 0.2 : 0.14)
    readonly property color emailPortee: Qt.alpha(accent, sombre ? 0.22 : 0.14)
}
