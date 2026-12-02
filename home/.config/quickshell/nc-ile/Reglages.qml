pragma Singleton
// Tes réglages (commande nc-reglages) : ~/.config/nc/reglages.conf, lignes CLE=valeur, relu dès qu'il change.
// Le style du bureau (style Apple…) donne ses propres valeurs dans ~/.config/nc/style.conf ; tes réglages passent devant.
// val(CLE, défaut) : la valeur choisie, sinon celle du style, sinon le défaut.
// Langue (réglage LANGUE : auto, fr, en ; auto = celle du système) : Reglages.t("texte français", "English text"),
// dates et heures avec Reglages.locale.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

Singleton {
    id: r
    property var valeurs: ({})
    property var style: ({})
    // Entiers lus par l'île : bornes et défauts du catalogue nc-reglages (R.valider / valeur_sure).
    // Les choix réellement décimaux, comme ANIMATIONS_VITESSE, ne passent pas par cette validation.
    readonly property var entiers: ({
        ILE_CONTOUR_EPAISSEUR: [0, 4, "2"],
        ILE_VERRE: [85, 100, "100"],
        ILE_ANIM_VITESSE: [50, 200, "100"],
        ILE_BANNIERE_DUREE: [3, 5, "4"],
        SPOTLIGHT_RESULTATS: [3, 10, "6"],
        BATTERIE_ALERTE: [0, 50, "20"],
        CHALEUR_ALERTE: [0, 110, "95"],
        VUE_DUREE: [150, 1500, "320"],
        FENETRES_ARRONDI: [0, 20, "14"],
        FONDS_JOUR_DE: [0, 22, "7"],
        FONDS_NUIT_DE: [1, 23, "19"],
        BAT_RAPPEL_SEUIL: [50, 100, "80"],
        CODE_NVIM_PART: [30, 80, "62"]
    })
    function entierValide(v, bornes) {
        if (v === undefined) return false
        const texte = String(v).trim()
        if (!/^-?[0-9]{1,5}$/.test(texte)) return false
        const nombre = Number(texte)
        return nombre >= bornes[0] && nombre <= bornes[1]
    }
    function val(cle, defaut) {
        const bornes = entiers[cle]
        if (bornes) {
            if (entierValide(valeurs[cle], bornes)) return valeurs[cle]
            if (entierValide(style[cle], bornes)) return style[cle]
            return bornes[2]
        }
        if (valeurs[cle] !== undefined && valeurs[cle] !== "") return valeurs[cle]
        if (style[cle] !== undefined && style[cle] !== "") return style[cle]
        return defaut
    }
    // IA du bureau coupée (nc-reglages → Intelligence artificielle → Aucune) : plus de pages JARVIS ni Agents, plus d'IA
    // dans le Spotlight ; les réponses de la config (sans IA) restent
    // En profil Économie sur batterie, seule l'IA d'arrière-plan se met en pause (IA_ECONOMIE, nc-ia --fond) : rien dans
    // l'île ne tourne tout seul, tout ce qu'on y lance reste disponible
    readonly property bool iaCoupee: val("IA_MODE", "auto") === "non"
    // Pages coupées par défaut dans l'île (déplacées vers le Centre de contrôle dédié ; même liste dans nc-reglages).
    // Seules Notifications et Musique sont activées par défaut ; un « oui » dans reglages.conf réactive les autres.
    readonly property var pagesCoupees: ["centre", "son", "reseau", "bluetooth", "systeme", "charge", "sante",
                                         "calendrier", "meteo", "presse", "concentration",
                                         "assistant", "claude", "appel", "terminal", "fenetres", "minuteur"]
    function pageActive(nom) { return !(iaCoupee && (nom === "claude" || nom === "assistant")) && val("ILE_PAGE_" + nom.toUpperCase(), pagesCoupees.indexOf(nom) >= 0 ? "non" : "oui") !== "non" }
    function filtrerPages(pages) { return pages.filter(nom => pageActive(nom)) }
    readonly property bool en: {
        var l = Quickshell.env("NC_LANGUE") || ""
        if (l !== "fr" && l !== "en") l = val("LANGUE", "auto")
        if (l !== "fr" && l !== "en") l = (Quickshell.env("LC_ALL") || Quickshell.env("LC_MESSAGES") || Quickshell.env("LANG") || "fr").startsWith("fr") ? "fr" : "en"
        return l === "en"
    }
    function t(fr, en) { return r.en ? en : fr }
    // Économie (profil d'énergie, quel que soit le service : power-profiles-daemon, tuned-ppd, tlp-pd) : l'île coupe ses
    // animations et l'analyse du son (ECO_EFFETS, comme Hyprland et Noctalia) et ses images décoratives (ECO_IMAGES :
    // pochettes, images des notifications, fond flouté de la vue des fenêtres, icônes des logiciels à installer).
    // « Effets visuels : aucun » coupe les animations dans tous les profils.
    readonly property bool economie: PowerProfiles.profile === PowerProfile.PowerSaver
    readonly property bool sobre: val("EFFETS", "tous") === "aucun" || (economie && val("ECO_EFFETS", "oui") !== "non")
    readonly property bool imagesLegeres: economie && val("ECO_IMAGES", "oui") !== "non"
    readonly property var locale: Qt.locale(en ? "en_US" : "fr_FR")
    function lire(texte) {
        var v = {}
        texte.split("\n").forEach(l => {
            var m = l.match(/^\s*([A-Z0-9_]+)\s*=\s*(.*?)\s*$/)
            if (m) v[m[1]] = m[2].replace(/^"(.*)"$/, "$1")
        })
        return v
    }

    FileView {
        path: Quickshell.env("HOME") + "/.config/nc/reglages.conf"
        watchChanges: true
        printErrors: false                       // pas de fichier : aucun réglage changé
        onFileChanged: reload()
        onLoaded: r.valeurs = r.lire(text())
        onLoadFailed: r.valeurs = {}
    }
    FileView {
        path: Quickshell.env("HOME") + "/.config/nc/style.conf"
        watchChanges: true
        printErrors: false                       // pas de fichier : style de la config
        onFileChanged: reload()
        onLoaded: r.style = r.lire(text())
        onLoadFailed: r.style = {}
    }
}
