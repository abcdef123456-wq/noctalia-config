pragma Singleton
// Presse-papiers de l'île : ce que tu copies (nc-presse-capture, lancé par wl-paste --watch), gardé d'une session à
// l'autre (Memo « presse » ; les images en fichiers privés de ~/.local/state/nc/ile/images). 50 textes et 12 images au
// plus, 64 Mio d'images en tout : les plus anciens non épinglés partent, leurs fichiers aussi. Jamais ce qu'un
// gestionnaire de mots de passe marque comme secret ; rien du contenu n'est journalisé. Réglage ILE_PRESSE (nc-reglages).
import QtQuick
import Quickshell
import Quickshell.Io
import "PresseTransforme.js" as Transforme

Singleton {
    id: pp
    readonly property int maxTextes: 50
    readonly property int maxImages: 12
    readonly property int maxOctets: 64 * 1024 * 1024
    property var entrees: []              // { id, genre: texte|image, texte | chemin + octets, t, epingle }, plus récent d'abord
    property bool prete: false            // historique gardé relu
    readonly property bool active: Reglages.val("ILE_PRESSE", "oui") !== "non"
    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/"

    // Épinglés d'abord, puis du plus récent au plus ancien
    readonly property var liste: entrees.slice().sort((a, b) => (b.epingle ? 1 : 0) - (a.epingle ? 1 : 0) || b.t - a.t)

    Component.onCompleted: Memo.lire("presse", v => {
        var l = v && Array.isArray(v.entrees) ? v.entrees.filter(e => e && (e.genre === "texte" ? typeof e.texte === "string" && e.texte.trim() !== ""
                                                                     : e.genre === "image" && typeof e.chemin === "string" && typeof e.id === "string")) : []
        entrees = l.map(e => ({ id: String(e.id || e.t || Date.now()), genre: e.genre, texte: e.texte, chemin: e.chemin, octets: e.octets || 0, t: e.t || 0, epingle: !!e.epingle }))
        prete = true
        purger()
        nettoyerImages()
    })
    // Remplace la liste ; les fichiers des images qui en sortent sont supprimés (jamais ceux des autres)
    function garder(nouvelle) {
        nouvelle = expirer(nouvelle)
        var restantes = {}
        nouvelle.forEach(e => { if (e.genre === "image") restantes[e.id] = true })
        var parties = entrees.filter(e => e.genre === "image" && !restantes[e.id]).map(e => e.id)
        entrees = nouvelle
        Memo.ecrire("presse", { entrees: entrees })
        if (parties.length) Quickshell.execDetached([bin + "nc-ile-memo", "images-supprimer"].concat(parties))
    }
    // Durée de garde PRESSE_DUREE (jours ; « jamais » : pas d'expiration). Les épinglés ne partent jamais. Pas de minuteur :
    // l'expiration se fait quand la liste est relue (démarrage, ouverture de la page) ou écrite (chaque copie, changement).
    function expirer(l) {
        var v = Reglages.val("PRESSE_DUREE", "7")
        var jours = v === "jamais" ? 0 : (parseFloat(v) || 7)
        if (jours <= 0) return l
        var limite = Date.now() - jours * 86400000
        return l.filter(e => e.epingle || !(e.t > 0 && e.t < limite))
    }
    function purger() {
        var r = expirer(entrees)
        if (r.length !== entrees.length) garder(r)
    }
    // Au démarrage seulement : les images orphelines d'une session passée (vieilles d'au moins une minute) sont supprimées
    function nettoyerImages() {
        Quickshell.execDetached([bin + "nc-ile-memo", "images-garder"].concat(entrees.filter(e => e.genre === "image").map(e => e.id)))
    }
    function ajouter(e) {
        e.t = Date.now(); e.epingle = false
        if (e.genre === "texte") e.id = "t" + e.t
        // Même texte, ou même image (l'identifiant vient de l'empreinte du contenu) : l'ancienne entrée est remplacée
        var pareil = x => x.genre === e.genre && (e.genre === "texte" ? x.texte === e.texte : x.id === e.id)
        var l = entrees.filter(x => !(pareil(x) && !x.epingle))
        // Une entrée déjà épinglée n'est pas ajoutée une seconde fois
        if (!l.some(x => pareil(x) && x.epingle)) l.unshift(e)
        garder(borner(l))
    }
    // Les limites : textes, images, octets ; les épinglés ne partent pas, les plus anciens d'abord
    function borner(l) {
        var textes = l.filter(e => e.genre === "texte" && !e.epingle), images = l.filter(e => e.genre === "image" && !e.epingle)
        var retirer = textes.slice(maxTextes).concat(images.slice(maxImages))
        var total = l.reduce((n, e) => n + (e.genre === "image" ? (e.octets || 0) : 0), 0)
        for (let i = images.length - 1; i >= 0 && total > maxOctets; i--) {
            if (retirer.indexOf(images[i]) < 0) retirer.push(images[i])
            total -= images[i].octets || 0
        }
        return l.filter(e => retirer.indexOf(e) < 0)
    }
    function supprimer(e) { garder(entrees.filter(x => x.id !== e.id)) }
    function epingler(e) { garder(borner(entrees.map(x => x.id === e.id ? Object.assign({}, x, { epingle: !x.epingle }) : x))) }
    function toutEffacer() { garder(entrees.filter(e => e.epingle)) }
    function oublierPresse() { toutEffacer() }
    // Recopier : le texte brut seulement (text/plain), ou l'image
    function recopier(e) {
        if (e.genre === "texte") Quickshell.execDetached(["wl-copy", "-t", "text/plain", "--", e.texte])
        else Quickshell.execDetached(["sh", "-c", "wl-copy -t image/png < \"$1\"", "sh", e.chemin])
    }
    // Transformer un texte (PresseTransforme.js) : seulement une entrée de l'historique ; le résultat est recopié par recopier() (même voie)
    function transformations(e) { return e && e.genre === "texte" && entrees.some(x => x.id === e.id && x.genre === "texte") ? Transforme.proposees(e.texte) : [] }
    function transformer(e, mode) {
        var r = transformations(e).indexOf(mode) >= 0 ? Transforme.appliquer(mode, e.texte) : undefined
        if (r === undefined) return false
        recopier({ genre: "texte", texte: r })
        return true
    }
    // Coller en texte brut dans la fenêtre active : recopie, ferme l'île, puis Ctrl + V (send_shortcut de Hyprland, en
    // Lua : depuis Hyprland 0.56, hyprctl dispatch évalue hl.dispatch(...), l'ancienne forme « sendshortcut CTRL,V, » échoue)
    function coller(e) {
        recopier(e)
        Etat.fermer()
        Quickshell.execDetached(["sh", "-c", "sleep 0.2; hyprctl dispatch \"hl.dsp.send_shortcut({ mods = 'CTRL', key = 'V' })\" >/dev/null 2>&1"])
    }
    // L'IA du bureau sur une entrée : un texte ouvre le Spotlight sur « ! » (résumer, traduire… ce texte-là) ; une image
    // est expliquée dans une notification (nc-ia fichier)
    function demanderIA(e) {
        if (e.genre === "texte") {
            Etat.texteIA = e.texte; Etat.saisie = "! "
            Etat.chercher(Etat.ecranOuvert)                // l'île est déjà ouverte sur cet écran : elle passe au Spotlight
        } else {
            Quickshell.execDetached([bin + "nc-ia", "fichier", e.chemin, "--notifier"])
            Etat.fermer()
        }
    }
    function correspond(e, recherche, filtre) {
        if (filtre === "textes" && e.genre !== "texte") return false
        if (filtre === "images" && e.genre !== "image") return false
        if (!recherche) return true
        var r = recherche.toLowerCase()
        return e.genre === "texte" ? e.texte.toLowerCase().indexOf(r) >= 0 : "image".indexOf(r) >= 0
    }

    // Chaque copie : une ligne de nc-presse-capture. Deux veilles typées (texte, image PNG) : wl-paste --type ne lance la
    // capture que pour une copie qui a ce type, avec les octets et l'état (sensible ou non) de cette même copie.
    // Si wl-paste meurt, la capture repart après 2 s, 5 essais de suite au plus (le compteur repart à chaque copie reçue) ;
    // jamais avec un wl-clipboard d'avant 2.3, qui ne signale pas les copies sensibles (code 3 : historique désactivé)
    property int essais: 0
    onActiveChanged: essais = 0
    Timer {
        id: relance
        interval: 2000
        onTriggered: if (pp.prete && pp.active) { pp.essais++; veilleTexte.running = true; veilleImage.running = true }
    }
    function relancer(code) { if (code !== 3 && pp.prete && pp.active && pp.essais < 5) relance.restart() }
    function lire(ligne) {
        pp.essais = 0
        if (ligne.indexOf("T:") === 0) {
            let t = ligne.slice(2).replace(/\x1f/g, "\n")    // retours à la ligne passés en \x1f (une ligne par copie)
            if (t.trim() !== "") pp.ajouter({ genre: "texte", texte: t })
        } else if (ligne.indexOf("I:") === 0) {
            let image = ligne.match(/^I:(\d+):([a-z0-9_-]+):(.*)$/)
            if (image) pp.ajouter({ genre: "image", octets: +image[1], id: image[2], chemin: image[3] })
        }
    }
    // La capture ignore la sélection déjà là quand wl-paste démarre (voir nc-presse-capture)
    Process {
        id: veilleTexte
        running: pp.prete && pp.active
        command: [pp.bin + "nc-presse-capture", "veille", "texte"]
        environment: ({ "NC_PRESSE_VEILLE": "1" })
        onExited: code => pp.relancer(code)
        stdout: SplitParser { onRead: ligne => pp.lire(ligne) }
    }
    Process {
        id: veilleImage
        running: pp.prete && pp.active
        command: [pp.bin + "nc-presse-capture", "veille", "image"]
        environment: ({ "NC_PRESSE_VEILLE": "1" })
        onExited: code => pp.relancer(code)
        stdout: SplitParser { onRead: ligne => pp.lire(ligne) }
    }
}
