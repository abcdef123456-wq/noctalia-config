// Projection & agencement visuel des écrans : Super + O (ou nc-ecrans).
// Glisser un écran : déplacer (passer par-dessus un autre pour les inverser) · Coin bas-droit : redimensionner virtuellement
// ← → : choisir un mode · ↓ ↑ : choisir le côté (Étendre) · Tab : parcourir · Entrée : appliquer · Échap : fermer
import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: w
    CadenceFenetre {}
    screen: Quickshell.screens.find(s => Hyprland.focusedMonitor && s.name === Hyprland.focusedMonitor.name) || Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "nc-projection"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    color: "transparent"

    // État des écrans, lu par nc-ecrans etat : principal, autres écrans, mode et côté retenus, logo de la distribution
    property var etat: null
    readonly property var externes: etat && etat.externes ? etat.externes : []
    readonly property bool aExterne: externes.length > 0
    readonly property bool portable: !!(etat && etat.principal && etat.principal.interne)
    readonly property string logo: etat && etat.logo ? "file://" + etat.logo : ""
    readonly property var compatibles: etat && etat.compatibles ? etat.compatibles : []
    readonly property var profils: etat && etat.profils ? etat.profils : []
    readonly property bool peutEnregistrer: !!(etat && etat.peutEnregistrer)
    readonly property var sortieCompatible: compatibles.find(e => e.nom === connecteur) || compatibles[0]
    readonly property bool occupe: commande.running || lecteur.running || essaiProc.running
    property string connecteur: ""
    property string erreurEtat: ""
    property string message: ""
    property bool echec: false
    property bool aRelire: false

    // Brouillon interactif de l'agencement : ListModel pour des mises à jour en place ultra-fluides (sans recréer les tuiles)
    ListModel { id: modeleEcrans }
    property var ecransOrigine: []
    property var modesParEcran: ({})
    property int versionBrouillon: 0
    property string ecranChoisi: ""
    property bool aModifications: false
    property bool interactionEnCours: false
    property bool identifiantActif: false
    property var identifiantFenetres: []
    property real cameraMinX: 0
    property real cameraMinY: 0
    property real cameraEchelle: 0.08
    property bool cameraPret: false
    property bool aSnapX: false
    property real snapX: 0
    property bool aSnapY: false
    property real snapY: 0

    // Confirmation en direct dans le panneau (façon Windows : impossible à manquer)
    property bool confirmationEnCours: false
    property bool confirmationPrete: false
    property bool confirmationGardee: false
    property int confirmationReste: 15

    readonly property var echellesPropres: [0.5, 0.67, 0.75, 0.8, 0.9, 1.0, 1.1, 1.2, 1.25, 1.33, 1.5, 1.6, 1.75, 2.0, 2.25, 2.5, 3.0]
    readonly property var echellesRapides: [0.75, 1.0, 1.25, 1.5, 2.0]
    readonly property var ecranSelectionne: {
        void(versionBrouillon)
        return trouverEcran(ecranChoisi) || (modeleEcrans.count > 0 ? lireItem(0) : null)
    }
    readonly property int bureauxActifs: {
        void(versionBrouillon)
        let n = 0
        for (let i = 0; i < modeleEcrans.count; i++) {
            const it = modeleEcrans.get(i)
            if (it.actif && it.miroirDe === "") n++
        }
        return n
    }

    readonly property var modes: [
        { id: "pc",      titre: portable ? Reglages.t("Portable seul", "Laptop only")
                                         : Reglages.t("Écran du PC seulement", "PC screen only"), allume: [true, false] },
        { id: "miroir",  titre: Reglages.t("Dupliquer", "Duplicate"),                       allume: [true, true] },
        { id: "etendre", titre: Reglages.t("Étendre", "Extend"),                            allume: [true, true] },
        { id: "externe", titre: Reglages.t("Second écran seulement", "Second screen only"), allume: [false, true] }
    ]
    readonly property var cotes: [
        { id: "gauche", titre: Reglages.t("← À gauche", "← Left") },
        { id: "droite", titre: Reglages.t("À droite →", "Right →") },
        { id: "haut",   titre: Reglages.t("↑ Au-dessus", "↑ Above") },
        { id: "bas",    titre: Reglages.t("↓ En dessous", "↓ Below") }
    ]
    property int choix: 2
    property string cote: "droite"
    property bool surCotes: false        // clavier sur la rangée des côtés (Étendre)

    // ── Accès au ListModel & helpers géométriques ──
    function lireItem(i) {
        const it = modeleEcrans.get(i)
        if (!it) return null
        return {
            index: it.idx, nom: it.nom, description: it.description, modele: it.modele,
            interne: it.interne, principal: it.principal, actif: it.actif,
            miroir: it.miroir, miroirDe: it.miroirDe,
            x: it.px, y: it.py, largeur: it.largeur, hauteur: it.hauteur,
            echelle: it.echelle, rotation: it.rotation, hz: it.hz,
            modeActuel: it.modeActuel, modes: modesParEcran[it.nom] || []
        }
    }
    function indexDe(nom) {
        for (let i = 0; i < modeleEcrans.count; i++)
            if (modeleEcrans.get(i).nom === nom) return i
        return -1
    }
    function trouverEcran(nom) {
        const i = indexDe(nom)
        return i >= 0 ? lireItem(i) : null
    }
    function tailleLogiqueDe(largeur, hauteur, rotation, echelle) {
        const rot = (rotation || 0) % 2 === 1
        const pw = rot ? hauteur : largeur
        const ph = rot ? largeur : hauteur
        const sc = echelle > 0 ? echelle : 1.0
        return { w: Math.max(320, Math.round(pw / sc)), h: Math.max(200, Math.round(ph / sc)) }
    }
    function tailleLogique(e) {
        if (!e) return { w: 1920, h: 1080 }
        return tailleLogiqueDe(e.largeur, e.hauteur, e.rotation, e.echelle)
    }
    function titreCourtDe(interne, modele, nom) {
        if (interne) return Reglages.t("Portable", "Laptop")
        const m = (modele || "").trim()
        return m !== "" ? m : nom
    }
    function titreCourt(e) { return e ? titreCourtDe(e.interne, e.modele, e.nom) : "" }

    function chargerBrouillon(suivant) {
        const liste = []
        const mapModes = {}
        function ajouter(e) {
            const nom = e.nom || ""
            mapModes[nom] = Array.isArray(e.modes) ? e.modes.slice() : []
            liste.push({
                idx: 0, nom: nom, description: e.description || "",
                modele: e.modele || e.description || nom,
                interne: !!e.interne, principal: !!e.principal,
                actif: e.actif !== false, miroir: !!e.miroir, miroirDe: e.miroirDe || "",
                px: typeof e.x === "number" ? Math.round(e.x) : liste.length * 1920,
                py: typeof e.y === "number" ? Math.round(e.y) : 0,
                largeur: e.largeur > 0 ? e.largeur : 1920,
                hauteur: e.hauteur > 0 ? e.hauteur : 1080,
                echelle: e.echelle > 0 ? Number(e.echelle) : 1.0,
                rotation: typeof e.rotation === "number" ? e.rotation : 0,
                hz: e.hz || 0, modeActuel: e.modeActuel || ""
            })
        }
        if (suivant && suivant.principal) ajouter(suivant.principal)
        if (suivant && Array.isArray(suivant.externes)) {
            for (let i = 0; i < suivant.externes.length; i++) ajouter(suivant.externes[i])
        }
        // Trier de gauche à droite pour des numéros 1, 2, 3 intuitifs
        liste.sort((a, b) => (a.px !== b.px) ? a.px - b.px : (a.py !== b.py ? a.py - b.py : a.nom.localeCompare(b.nom)))
        for (let i = 0; i < liste.length; i++) liste[i].idx = i

        modesParEcran = mapModes
        ecransOrigine = liste.map(e => Object.assign({}, e))
        modeleEcrans.clear()
        for (let i = 0; i < liste.length; i++) modeleEcrans.append(liste[i])
        if (indexDe(ecranChoisi) < 0)
            ecranChoisi = liste.length > 0 ? liste[0].nom : ""
        aModifications = false
        versionBrouillon++
        recalculerCamera()
    }

    function reinitialiserBrouillon() {
        for (let i = 0; i < ecransOrigine.length && i < modeleEcrans.count; i++) {
            const o = ecransOrigine[i]
            modeleEcrans.set(i, Object.assign({}, o))
        }
        aModifications = false
        aSnapX = false
        aSnapY = false
        versionBrouillon++
        recalculerCamera()
    }

    function verifierModifications() {
        if (modeleEcrans.count !== ecransOrigine.length) { aModifications = false; return }
        let mod = false
        for (let i = 0; i < modeleEcrans.count; i++) {
            const a = modeleEcrans.get(i), b = ecransOrigine[i]
            if (a.px !== b.px || a.py !== b.py || Math.abs(a.echelle - b.echelle) > 0.005
                || a.rotation !== b.rotation || a.actif !== b.actif
                || a.miroirDe !== b.miroirDe || a.modeActuel !== b.modeActuel) {
                mod = true
                break
            }
        }
        aModifications = mod
    }

    function recalculerCamera() {
        const cw = zoneCanvas.width > 0 ? zoneCanvas.width : 760
        const ch = zoneCanvas.height > 0 ? zoneCanvas.height : 236
        if (modeleEcrans.count === 0) { cameraPret = false; return }
        let minX = Infinity, minY = Infinity, maxX = -Infinity, maxY = -Infinity
        for (let i = 0; i < modeleEcrans.count; i++) {
            const e = modeleEcrans.get(i)
            const t = tailleLogiqueDe(e.largeur, e.hauteur, e.rotation, e.echelle)
            if (e.px < minX) minX = e.px
            if (e.py < minY) minY = e.py
            if (e.px + t.w > maxX) maxX = e.px + t.w
            if (e.py + t.h > maxY) maxY = e.py + t.h
        }
        const bw = Math.max(1, maxX - minX)
        const bh = Math.max(1, maxY - minY)
        const sc = Math.min((cw - 76) / bw, (ch - 66) / bh, 0.12)
        cameraEchelle = Math.max(0.02, sc)
        const vuW = bw * cameraEchelle
        const vuH = bh * cameraEchelle
        cameraMinX = minX - (cw - vuW) / (2 * cameraEchelle)
        cameraMinY = minY - (ch - vuH) / (2 * cameraEchelle)
        cameraPret = true
    }

    function majEcran(nom, patch) {
        const i = indexDe(nom)
        if (i < 0) return
        for (const cle in patch) {
            if (cle === "x") modeleEcrans.setProperty(i, "px", Math.round(patch[cle]))
            else if (cle === "y") modeleEcrans.setProperty(i, "py", Math.round(patch[cle]))
            else modeleEcrans.setProperty(i, cle, patch[cle])
        }
        verifierModifications()
        versionBrouillon++
    }

    function arrondirEchellePropre(val) {
        const bornee = Math.max(0.5, Math.min(3.0, val))
        let meilleur = echellesPropres[0]
        let ecartMin = Math.abs(bornee - meilleur)
        for (let i = 1; i < echellesPropres.length; i++) {
            const ec = Math.abs(bornee - echellesPropres[i])
            if (ec < ecartMin) { ecartMin = ec; meilleur = echellesPropres[i] }
        }
        return meilleur
    }

    function pasEchelle(nom, delta) {
        const e = trouverEcran(nom)
        if (!e) return
        let idx = 0, dMin = Infinity
        for (let i = 0; i < echellesPropres.length; i++) {
            const d = Math.abs(echellesPropres[i] - e.echelle)
            if (d < dMin) { dMin = d; idx = i }
        }
        const suivant = echellesPropres[Math.max(0, Math.min(echellesPropres.length - 1, idx + delta))]
        majEcran(nom, { echelle: suivant })
        resoudreChevauchement(nom)
        recalculerCamera()
    }

    function changerModeEcran(nom, delta) {
        const e = trouverEcran(nom)
        if (!e || !e.modes || e.modes.length < 2) return
        let idx = e.modes.indexOf(e.modeActuel)
        if (idx < 0) idx = 0
        const suivant = e.modes[(idx + delta + e.modes.length) % e.modes.length]
        const m = /^(\d+)x(\d+)@([\d.]+)/.exec(suivant)
        if (!m) return
        majEcran(nom, {
            modeActuel: suivant,
            largeur: parseInt(m[1], 10),
            hauteur: parseInt(m[2], 10),
            hz: Math.round(parseFloat(m[3]))
        })
        resoudreChevauchement(nom)
        recalculerCamera()
    }

    function pivoterEcran(nom) {
        const e = trouverEcran(nom)
        if (!e) return
        majEcran(nom, { rotation: ((e.rotation || 0) + 1) % 4 })
        resoudreChevauchement(nom)
        recalculerCamera()
    }

    function basculerActif(nom) {
        const i = indexDe(nom)
        if (i < 0) return
        const e = modeleEcrans.get(i)
        if (e.actif && e.miroirDe === "" && bureauxActifs <= 1) return
        if (e.actif) {
            modeleEcrans.setProperty(i, "actif", false)
            modeleEcrans.setProperty(i, "miroir", false)
            modeleEcrans.setProperty(i, "miroirDe", "")
            for (let k = 0; k < modeleEcrans.count; k++) {
                if (modeleEcrans.get(k).miroirDe === nom) {
                    modeleEcrans.setProperty(k, "miroir", false)
                    modeleEcrans.setProperty(k, "miroirDe", "")
                }
            }
        } else {
            modeleEcrans.setProperty(i, "actif", true)
        }
        verifierModifications()
        versionBrouillon++
        recalculerCamera()
    }

    function basculerMiroir(nom) {
        const i = indexDe(nom)
        if (i < 0) return
        const e = modeleEcrans.get(i)
        if (e.miroirDe !== "") {
            majEcran(nom, { miroir: false, miroirDe: "" })
            resoudreChevauchement(nom)
        } else {
            let source = null
            for (let k = 0; k < modeleEcrans.count; k++) {
                const it = modeleEcrans.get(k)
                if (it.nom !== nom && it.actif && it.miroirDe === "") { source = it; break }
            }
            if (!source) return
            majEcran(nom, { actif: true, miroir: true, miroirDe: source.nom, x: source.px, y: source.py })
        }
        recalculerCamera()
    }

    function alignerCoteACote() {
        const actifs = []
        for (let i = 0; i < modeleEcrans.count; i++) {
            const it = modeleEcrans.get(i)
            if (it.actif && it.miroirDe === "") actifs.push({ i: i, x: it.px, t: tailleLogiqueDe(it.largeur, it.hauteur, it.rotation, it.echelle) })
        }
        if (actifs.length < 2) return
        actifs.sort((a, b) => a.x - b.x)
        let curX = 0
        const maxH = Math.max(...actifs.map(a => a.t.h))
        for (let k = 0; k < actifs.length; k++) {
            modeleEcrans.setProperty(actifs[k].i, "px", curX)
            modeleEcrans.setProperty(actifs[k].i, "py", Math.round((maxH - actifs[k].t.h) / 2))
            curX += actifs[k].t.w
        }
        verifierModifications()
        versionBrouillon++
        recalculerCamera()
    }

    // Inversion en direct quand l'écran glissé passe par-dessus un autre écran
    function verifierInversion(idxA, curX, curY, slotX, slotY) {
        const a = modeleEcrans.get(idxA)
        if (!a || !a.actif || a.miroirDe !== "") return null
        const at = tailleLogiqueDe(a.largeur, a.hauteur, a.rotation, a.echelle)
        const acx = curX + at.w / 2
        const acy = curY + at.h / 2

        for (let j = 0; j < modeleEcrans.count; j++) {
            if (j === idxA) continue
            const b = modeleEcrans.get(j)
            if (!b.actif || b.miroirDe !== "") continue
            const bt = tailleLogiqueDe(b.largeur, b.hauteur, b.rotation, b.echelle)

            // Déclencher l'inversion dès que le centre de A entre dans B (ou recouvrement > 40%)
            const centreDedans = acx >= b.px && acx <= b.px + bt.w && acy >= b.py && acy <= b.py + bt.h
            const ovX = Math.max(0, Math.min(curX + at.w, b.px + bt.w) - Math.max(curX, b.px))
            const ovY = Math.max(0, Math.min(curY + at.h, b.py + bt.h) - Math.max(curY, b.py))
            const aireMin = Math.min(at.w * at.h, bt.w * bt.h)
            if (!centreDedans && (ovX * ovY) < aireMin * 0.40) continue

            // Axe dominant entre l'ancienne position (slot) de A et la position de B
            const dx = (slotX + at.w / 2) - (b.px + bt.w / 2)
            const dy = (slotY + at.h / 2) - (b.py + bt.h / 2)
            let bNewX = b.px, bNewY = b.py
            let newSlotX = slotX, newSlotY = slotY

            if (Math.abs(dx) >= Math.abs(dy)) {
                if (dx > 0) {
                    // A était à droite de B → A prend la gauche, B glisse à droite
                    newSlotX = b.px
                    bNewX = b.px + at.w
                } else {
                    // A était à gauche de B → B glisse à gauche, A prend la droite
                    bNewX = slotX
                    newSlotX = slotX + bt.w
                }
                newSlotY = b.py
                bNewY = slotY
            } else {
                if (dy > 0) {
                    // A était sous B → A monte, B descend
                    newSlotY = b.py
                    bNewY = b.py + at.h
                } else {
                    // A était au-dessus de B → B monte, A descend
                    bNewY = slotY
                    newSlotY = slotY + bt.h
                }
                newSlotX = b.px
                bNewX = slotX
            }

            modeleEcrans.setProperty(j, "px", Math.round(bNewX))
            modeleEcrans.setProperty(j, "py", Math.round(bNewY))
            verifierModifications()
            versionBrouillon++
            return { slotX: Math.round(newSlotX), slotY: Math.round(newSlotY) }
        }
        return null
    }

    // Aimantation magnétique pendant le glisser
    function calculerAimantation(idxA, nx, ny) {
        const a = modeleEcrans.get(idxA)
        if (!a) return { x: nx, y: ny, sx: false, vx: 0, sy: false, vy: 0 }
        const t = tailleLogiqueDe(a.largeur, a.hauteur, a.rotation, a.echelle)
        const seuil = Math.max(70, Math.round(16 / Math.max(0.02, cameraEchelle)))
        let bestX = nx, dX = seuil + 1, sx = false, vx = 0
        let bestY = ny, dY = seuil + 1, sy = false, vy = 0

        for (let i = 0; i < modeleEcrans.count; i++) {
            if (i === idxA) continue
            const o = modeleEcrans.get(i)
            if (!o.actif || o.miroirDe !== "") continue
            const ot = tailleLogiqueDe(o.largeur, o.hauteur, o.rotation, o.echelle)
            const candX = [
                { pos: o.px + ot.w, guide: o.px + ot.w },
                { pos: o.px - t.w,  guide: o.px },
                { pos: o.px,        guide: o.px },
                { pos: o.px + ot.w - t.w, guide: o.px + ot.w },
                { pos: Math.round(o.px + (ot.w - t.w) / 2), guide: o.px + ot.w / 2 }
            ]
            for (let k = 0; k < candX.length; k++) {
                const d = Math.abs(nx - candX[k].pos)
                if (d < dX) { dX = d; bestX = candX[k].pos; sx = true; vx = candX[k].guide }
            }
            const candY = [
                { pos: o.py + ot.h, guide: o.py + ot.h },
                { pos: o.py - t.h,  guide: o.py },
                { pos: o.py,        guide: o.py },
                { pos: o.py + ot.h - t.h, guide: o.py + ot.h },
                { pos: Math.round(o.py + (ot.h - t.h) / 2), guide: o.py + ot.h / 2 }
            ]
            for (let k = 0; k < candY.length; k++) {
                const d = Math.abs(ny - candY[k].pos)
                if (d < dY) { dY = d; bestY = candY[k].pos; sy = true; vy = candY[k].guide }
            }
        }
        return { x: Math.round(bestX), y: Math.round(bestY), sx: sx, vx: vx, sy: sy, vy: vy }
    }

    // Empêcher deux écrans actifs non-miroir de se chevaucher au relâcher
    function resoudreChevauchement(nom) {
        const idxA = indexDe(nom)
        if (idxA < 0) return
        const a = modeleEcrans.get(idxA)
        if (!a.actif || a.miroirDe !== "") return
        let nx = a.px, ny = a.py
        const t = tailleLogiqueDe(a.largeur, a.hauteur, a.rotation, a.echelle)
        for (let passe = 0; passe < 4; passe++) {
            let deplace = false
            for (let i = 0; i < modeleEcrans.count; i++) {
                if (i === idxA) continue
                const o = modeleEcrans.get(i)
                if (!o.actif || o.miroirDe !== "") continue
                const ot = tailleLogiqueDe(o.largeur, o.hauteur, o.rotation, o.echelle)
                const ovX = Math.min(nx + t.w, o.px + ot.w) - Math.max(nx, o.px)
                const ovY = Math.min(ny + t.h, o.py + ot.h) - Math.max(ny, o.py)
                if (ovX > 0 && ovY > 0) {
                    const pGauche = (nx + t.w) - o.px
                    const pDroite = (o.px + ot.w) - nx
                    const pHaut = (ny + t.h) - o.py
                    const pBas = (o.py + ot.h) - ny
                    const minP = Math.min(pGauche, pDroite, pHaut, pBas)
                    if (minP === pGauche) nx = o.px - t.w
                    else if (minP === pDroite) nx = o.px + ot.w
                    else if (minP === pHaut) ny = o.py - t.h
                    else ny = o.py + ot.h
                    deplace = true
                }
            }
            if (!deplace) break
        }
        if (nx !== a.px || ny !== a.py) {
            modeleEcrans.setProperty(idxA, "px", Math.round(nx))
            modeleEcrans.setProperty(idxA, "py", Math.round(ny))
            verifierModifications()
            versionBrouillon++
        }
    }

    function appliquerDisposition() {
        if (occupe || modeleEcrans.count === 0) return
        let ancre = null
        for (let i = 0; i < modeleEcrans.count; i++) {
            const it = modeleEcrans.get(i)
            if (it.principal && it.actif && it.miroirDe === "") { ancre = it; break }
        }
        if (!ancre) {
            for (let i = 0; i < modeleEcrans.count; i++) {
                const it = modeleEcrans.get(i)
                if (it.actif && it.miroirDe === "") { ancre = it; break }
            }
        }
        const ox = ancre ? ancre.px : 0
        const oy = ancre ? ancre.py : 0
        const payload = {}
        for (let i = 0; i < modeleEcrans.count; i++) {
            const e = modeleEcrans.get(i)
            const entree = {
                disabled: !e.actif,
                mirror: e.actif ? e.miroirDe : "",
                x: Math.round(e.px - ox),
                y: Math.round(e.py - oy),
                scale: Number(e.echelle),
                transform: e.rotation || 0
            }
            if (e.modeActuel !== "") entree.mode = e.modeActuel
            payload[e.nom] = entree
        }
        tester(["disposition", JSON.stringify(payload)])
    }

    function fermerIdentifiants() {
        identifiantActif = false
        for (let i = 0; i < identifiantFenetres.length; i++) {
            try { identifiantFenetres[i].destroy() } catch (e) {}
        }
        identifiantFenetres = []
    }
    function identifierEcrans() {
        fermerIdentifiants()
        const creees = []
        const qml = 'import QtQuick; import Quickshell; import Quickshell.Wayland; '
            + 'PanelWindow { '
            + '  property var cibleScreen; property string numTxt: ""; property string nomTxt: ""; '
            + '  screen: cibleScreen; '
            + '  anchors { bottom: true; left: true } margins { bottom: 36; left: 36 } '
            + '  implicitWidth: 168; implicitHeight: 112; exclusionMode: ExclusionMode.Ignore; '
            + '  WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "nc-projection-id"; '
            + '  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None; color: "transparent"; '
            + '  Rectangle { '
            + '    anchors.fill: parent; radius: Couleurs.rayon(Couleurs.rayonBloc, width, height); '
            + '    color: Qt.alpha(Couleurs.fond, 0.94); border.width: 2; border.color: Couleurs.accent; '
            + '    Column { anchors.centerIn: parent; spacing: 2; '
            + '      Texte { anchors.horizontalCenter: parent.horizontalCenter; text: numTxt; font.pixelSize: 44; font.weight: Font.Bold; color: Couleurs.accent } '
            + '      Texte { anchors.horizontalCenter: parent.horizontalCenter; text: nomTxt; font.pixelSize: 12; secondaire: true } '
            + '    } '
            + '  } '
            + '}'
        for (let i = 0; i < Quickshell.screens.length; i++) {
            const sc = Quickshell.screens[i]
            const info = trouverEcran(sc.name)
            try {
                const win = Qt.createQmlObject(qml, w, "IdentifiantEcran")
                win.cibleScreen = sc
                win.numTxt = info ? String(info.index + 1) : String(i + 1)
                win.nomTxt = info ? titreCourt(info) : sc.name
                creees.push(win)
            } catch (e) {}
        }
        identifiantFenetres = creees
        identifiantActif = creees.length > 0
        if (identifiantActif) finIdentifiant.restart()
    }
    Timer { id: finIdentifiant; interval: 2600; onTriggered: w.fermerIdentifiants() }
    Component.onDestruction: {
        fermerIdentifiants()
        if (essaiProc.running) {
            try { essaiProc.write("annuler\n") } catch (e) {}
            essaiProc.stdinEnabled = false
        }
    }

    // ── Processus d'essai interactif avec confirmation dans le panneau ──
    Timer {
        id: compteRebours
        interval: 1000
        repeat: true
        running: w.confirmationEnCours && w.confirmationPrete && w.confirmationReste > 0
        onTriggered: if (w.confirmationReste > 0) w.confirmationReste--
    }

    Process {
        id: essaiProc
        stdinEnabled: false
        stdout: SplitParser {
            onRead: ligne => {
                if (ligne.trim() === "ATTENTE_CONFIRMATION") {
                    w.confirmationPrete = true
                    w.confirmationReste = 15
                    btnGarder.forceActiveFocus()
                }
            }
        }
        stderr: StdioCollector { id: erreurEssai }
        onExited: (code, status) => terminer(code !== 0 || status !== 0, erreurEssai.text.trim())
        onRunningChanged: if (!running && w.confirmationEnCours)
            terminer(true, Reglages.t("Impossible de démarrer nc-ecrans.", "Could not start nc-ecrans."))

        function terminer(echec, diagnostic) {
            const etaitGarde = w.confirmationGardee
            const etaitPret = w.confirmationPrete
            w.confirmationEnCours = false
            w.confirmationPrete = false
            w.confirmationGardee = false
            stdinEnabled = false
            w.echec = echec
            if (echec) {
                w.message = diagnostic || Reglages.t("Impossible d’appliquer la disposition.", "Could not apply the display layout.")
            } else if (etaitGarde) {
                w.message = Reglages.t("Disposition enregistrée.", "Display layout saved.")
            } else if (etaitPret) {
                w.message = Reglages.t("Disposition rétablie.", "Display layout reverted.")
            }
            Qt.callLater(w.actualiser)
        }
    }

    function repondreConfirmation(garder) {
        if (!confirmationEnCours || !essaiProc.running) return
        confirmationGardee = garder
        try { essaiProc.write(garder ? "garder\n" : "annuler\n") } catch (e) {}
        essaiProc.stdinEnabled = false
    }

    Process {
        id: lecteur
        property bool lectureEnCours: false
        command: [Etat.bin + "nc-ecrans", "etat"]
        stdout: StdioCollector { id: reponse }
        stderr: StdioCollector { id: erreurLecture }
        onExited: (code, status) => terminer(code === 0 && status === 0, erreurLecture.text.trim())
        onRunningChanged: if (!running && lectureEnCours) terminer(false, "")

        function terminer(succes, diagnostic) {
            lectureEnCours = false
            let suivant
            if (succes) {
                try { suivant = JSON.parse(reponse.text) } catch (e) {}
            }
            if (suivant && Array.isArray(suivant.externes)) {
                if (!w.etat) {
                    w.choix = Math.max(0, w.modes.findIndex(m => m.id === suivant.mode))
                    w.cote = suivant.position || "droite"
                }
                w.etat = suivant
                w.erreurEtat = ""
                w.chargerBrouillon(suivant)
            } else {
                w.erreurEtat = diagnostic
                               || Reglages.t("Impossible de lire l’état des écrans.", "Could not read the display status.")
                w.etat = null
                w.ecransOrigine = []
                modeleEcrans.clear()
                w.aModifications = false
                w.versionBrouillon++
            }
            if (w.aRelire) Qt.callLater(w.actualiser)
        }
    }

    Process {
        id: commande
        property string action: ""
        stderr: StdioCollector { id: erreurCommande }
        onExited: (code, status) => terminer(code !== 0 || status !== 0, erreurCommande.text.trim())
        onRunningChanged: if (!running && action !== "")
            terminer(true, Reglages.t("Impossible de démarrer nc-ecrans.", "Could not start nc-ecrans."))

        function terminer(echec, diagnostic) {
            const actionTerminee = action
            action = ""
            w.echec = echec
            if (w.echec) {
                w.message = diagnostic
                            || Reglages.t("Impossible de modifier les profils.", "Could not update the profiles.")
            } else if (actionTerminee === "profil-enregistrer") {
                nomProfil.clear()
                w.message = Reglages.t("Profil enregistré.", "Profile saved.")
            } else {
                w.message = Reglages.t("Profil supprimé.", "Profile deleted.")
            }
            Qt.callLater(w.actualiser)
        }
    }

    function actualiser() {
        w.aRelire = lecteur.running || commande.running || essaiProc.running
        if (!w.aRelire) {
            lecteur.lectureEnCours = true
            lecteur.running = true
        }
    }
    function lancer(action, args) {
        if (occupe) return
        message = ""
        echec = false
        commande.action = action
        commande.command = [Etat.bin + "nc-ecrans", action].concat(args)
        commande.running = true
    }
    function tester(args) {
        if (occupe) return
        fermerIdentifiants()
        message = ""
        echec = false
        confirmationEnCours = true
        confirmationPrete = false
        confirmationGardee = false
        confirmationReste = 15
        essaiProc.stdinEnabled = true
        essaiProc.command = [Etat.bin + "nc-ecrans", "--confirmer-stdin"].concat(args)
        essaiProc.running = true
    }

    function fermer() {
        if (confirmationEnCours) {
            repondreConfirmation(false)
            return
        }
        fermerIdentifiants()
        Etat.projection = false
    }
    function appliquer(mode, cote) {
        if (!aExterne) return
        tester([mode, cote || w.cote])
    }
    function deplacerCote(delta) {
        const i = cotes.findIndex(c => c.id === cote)
        cote = cotes[(i + delta + cotes.length) % cotes.length].id
    }
    function deplacerSortie(delta) {
        const i = compatibles.indexOf(sortieCompatible)
        connecteur = compatibles[(i + delta + compatibles.length) % compatibles.length].nom
    }
    function appliquerCompatible(mode) {
        if (!sortieCompatible) return
        tester(mode === "etendre" ? ["compatible", mode, sortieCompatible.nom, cote]
                                 : ["compatible", mode, sortieCompatible.nom])
    }
    function nomEcran(e) {
        if (e.interne) return Reglages.t("Écran du portable", "Laptop screen")
        return e.description && e.description !== "" ? e.description : e.nom
    }
    function detailEcran(e) {
        if (!e.actif) return Reglages.t("éteint", "off")
        var d = e.largeur + " × " + e.hauteur + (e.hz > 0 ? " · " + e.hz + " Hz" : "")
        return e.miroir ? d + Reglages.t(" · miroir", " · mirror") : d
    }

    // Relire la topologie à la fin de la rafale d’événements, sans sondage.
    Timer { id: relecture; interval: 350; onTriggered: if (!w.confirmationEnCours) w.actualiser() }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (/^(monitoradded|monitorremoved|monitoraddedv2|monitorremovedv2|configreloaded)$/.test(event.name))
                relecture.restart()
        }
    }
    Connections {
        target: Quickshell
        function onScreensChanged() {
            if (Quickshell.screens.length === 0) w.fermer()
            else if (!w.confirmationEnCours && Quickshell.screens.indexOf(w.screen) < 0) w.fermer()
            else relecture.restart()
        }
    }

    // Ouverture : fondu et léger zoom
    property real entree: 0
    Component.onCompleted: {
        entree = 1
        w.actualiser()
    }
    Behavior on entree { NumberAnimation { duration: Reglages.sobre ? 0 : 200; easing.type: Easing.OutCubic } }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.45 * w.entree)
        MouseArea { anchors.fill: parent; onClicked: if (!w.confirmationEnCours) w.fermer() }
    }

    // Un écran dessiné : portable (avec sa base) ou écran (avec son pied)
    component Dessin: Item {
        property bool allume: true
        property bool enPortable: false
        property bool avecLogo: true
        property string image: ""
        property color de1: Qt.rgba(Couleurs.accent.r, Couleurs.accent.g, Couleurs.accent.b, 0.30)
        property color de2: Qt.rgba(Couleurs.violet.r, Couleurs.violet.g, Couleurs.violet.b, 0.30)
        width: 58; height: 46
        Rectangle {
            id: dalle
            width: parent.width; height: 36; radius: Couleurs.rayon(Couleurs.rayonBouton * 0.5, width, height)
            color: Couleurs.fond
            border.width: 1.5
            border.color: allume ? Couleurs.accent : Couleurs.gris4
            Rectangle {
                anchors.fill: parent; anchors.margins: 3; radius: Couleurs.rayon(3.5, width, height)
                visible: allume
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: de1 }
                    GradientStop { position: 1; color: de2 }
                }
            }
            Image {
                anchors.centerIn: parent
                width: 20; height: 22
                visible: allume && avecLogo && image !== ""
                source: image
                cache: false
                fillMode: Image.PreserveAspectFit
                smooth: true; mipmap: true
                sourceSize.height: 66
            }
        }
        Rectangle {
            visible: enPortable
            anchors { top: dalle.bottom; topMargin: 2; horizontalCenter: dalle.horizontalCenter }
            width: dalle.width + 12; height: 4; radius: Couleurs.rayon(2, width, height)
            color: allume ? Couleurs.gris5 : Couleurs.gris3
        }
        Rectangle {
            id: pied
            visible: !enPortable
            anchors { top: dalle.bottom; horizontalCenter: dalle.horizontalCenter }
            width: 4; height: 5
            color: allume ? Couleurs.gris5 : Couleurs.gris3
        }
        Rectangle {
            visible: !enPortable
            anchors { top: pied.bottom; horizontalCenter: dalle.horizontalCenter }
            width: 22; height: 3; radius: Couleurs.rayon(1.5, width, height)
            color: allume ? Couleurs.gris5 : Couleurs.gris3
        }
    }

    component ActionProjection: Rectangle {
        id: action
        property alias texte: libelle.text
        property bool primaire: false
        property bool compact: false
        signal clic()
        width: libelle.implicitWidth + (compact ? 18 : 26)
        height: compact ? 28 : 34
        radius: Couleurs.rayon(Couleurs.rayonBouton, width, height)
        color: primaire
               ? (souris.containsMouse ? Couleurs.accentClair : Couleurs.accent)
               : (souris.containsMouse || activeFocus ? Couleurs.gris3 : Couleurs.gris2)
        opacity: enabled ? 1 : 0.48
        activeFocusOnTab: true
        border.width: activeFocus ? 2 : (primaire ? 0 : (Couleurs.styleBrut || Couleurs.styleTerminal ? 1 : 0))
        border.color: activeFocus ? Couleurs.accent : Couleurs.bordureSubtile
        Accessible.role: Accessible.Button
        Accessible.name: texte
        Accessible.onPressAction: if (enabled) clic()
        onActiveFocusChanged: if (activeFocus) defilement.reveler(action)
        Keys.onReturnPressed: clic()
        Keys.onEnterPressed: clic()
        Keys.onSpacePressed: clic()
        Behavior on color { ColorAnimation { duration: Reglages.sobre ? 0 : 120 } }
        Texte {
            id: libelle
            anchors.centerIn: parent
            font.pixelSize: compact ? 12 : 13
            font.weight: Font.Medium
            color: primaire ? Couleurs.surAccent : Couleurs.texte
        }
        MouseArea {
            id: souris
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: if (action.enabled) action.clic()
        }
    }

    FocusScope {
        id: carte
        focus: true
        anchors.centerIn: parent
        anchors.verticalCenterOffset: (1 - w.entree) * 16
        width: Math.min(860, parent.width - 24)
        height: Math.min(entete.implicitHeight + contenu.implicitHeight + pied.implicitHeight + 76, parent.height - 24)
        opacity: w.entree
        scale: 0.97 + 0.03 * w.entree

        Rectangle {
            anchors.fill: parent
            radius: Couleurs.rayon(Couleurs.rayonPanneau, width, height)
            color: Qt.alpha(Couleurs.fond, Reglages.sobre ? 1.0 : Couleurs.opacitePanneau)
            border.width: Couleurs.epaisseurBordureCarte
            border.color: Couleurs.styleNeon || Couleurs.styleTerminal ? Couleurs.accentBord : Couleurs.bordureSubtile
            Rectangle {
                visible: Couleurs.aContour && !Reglages.sobre
                anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 28; rightMargin: 28 }
                height: 2
                radius: 1
                opacity: Couleurs.styleNeon || Couleurs.styleTerminal ? 0.75 : 0.4
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 0.3; color: Couleurs.accent }
                    GradientStop { position: 0.7; color: Couleurs.violet }
                    GradientStop { position: 1; color: "transparent" }
                }
            }
        }
        MouseArea { anchors.fill: parent }      // un clic dans la carte ne la ferme pas

        Keys.onEscapePressed: w.fermer()

        // ── En-tête ──
        Item {
            id: entete
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: 22 }
            implicitHeight: Math.max(enteteGauche.implicitHeight, enteteDroite.implicitHeight)

            Row {
                id: enteteGauche
                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                spacing: 14
                Image {
                    width: 38; height: 44
                    anchors.verticalCenter: parent.verticalCenter
                    visible: w.logo !== ""
                    source: w.logo
                    cache: false
                    fillMode: Image.PreserveAspectFit
                    smooth: true; mipmap: true
                    sourceSize.height: 132
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Texte {
                        text: Reglages.t("Écrans & Projection", "Displays & Projection")
                        font.pixelSize: 20
                        font.weight: Font.DemiBold
                    }
                    Texte {
                        secondaire: true
                        readonly property int nombre: w.externes.length + (w.etat && w.etat.principal ? 1 : 0)
                        text: (w.etat && w.etat.distribution ? w.etat.distribution + "  ·  " : "")
                              + (w.etat === null ? "…"
                                 : w.aExterne ? Reglages.t(nombre + " écrans", nombre + " displays")
                                 : Reglages.t("1 écran connecté", "1 display connected"))
                    }
                }
            }

            Row {
                id: enteteDroite
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 8
                ActionProjection {
                    visible: modeleEcrans.count > 1
                    enabled: !w.confirmationEnCours
                    compact: true
                    texte: Reglages.t("Identifier", "Identify")
                    onClic: w.identifierEcrans()
                }
                ActionProjection {
                    compact: true
                    texte: "×"
                    Accessible.name: Reglages.t("Fermer", "Close")
                    onClic: w.fermer()
                }
            }
        }

        Flickable {
            id: defilement
            anchors { top: entete.bottom; bottom: pied.top; left: parent.left; right: parent.right; topMargin: 12; bottomMargin: 12; leftMargin: 22; rightMargin: 10 }
            contentWidth: width
            contentHeight: contenu.implicitHeight
            flickableDirection: Flickable.VerticalFlick
            boundsBehavior: Flickable.StopAtBounds
            interactive: !w.interactionEnCours && !w.confirmationEnCours
            clip: true
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; activeFocusOnTab: false }

            function reveler(item) {
                let ancetre = item.parent
                while (ancetre && ancetre !== contentItem) ancetre = ancetre.parent
                if (!ancetre) return
                const haut = item.mapToItem(contentItem, 0, 0).y
                const bas = haut + item.height
                if (haut < contentY || bas > contentY + height) {
                    cancelFlick()
                    contentY = haut < contentY ? haut : bas - height
                }
            }

            Column {
                id: contenu
                width: defilement.width - 12
                spacing: 14

                // ══════════════════════════════════════════════════════════════
                // 1. AGENCEMENT VISUEL INTERACTIF DES ÉCRANS (façon Windows+)
                // ══════════════════════════════════════════════════════════════
                Rectangle {
                    id: blocAgencement
                    visible: modeleEcrans.count > 0
                    width: parent.width
                    height: colAgencement.implicitHeight + 24
                    radius: Couleurs.rayon(Couleurs.rayonBloc, width, height)
                    color: Couleurs.surfaceDouce
                    border.width: Couleurs.epaisseurBordureCarte
                    border.color: Couleurs.bordureSubtile

                    Column {
                        id: colAgencement
                        anchors { top: parent.top; left: parent.left; right: parent.right; margins: 12 }
                        spacing: 10

                        // Barre de titre du canevas + actions rapides
                        Item {
                            width: parent.width
                            implicitHeight: Math.max(titreAgencement.implicitHeight, actionsAgencement.implicitHeight)
                            Row {
                                id: titreAgencement
                                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                spacing: 8
                                Texte {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: Reglages.t("Agencement des écrans", "Display arrangement")
                                    font.pixelSize: 14
                                    font.weight: Font.DemiBold
                                }
                                Rectangle {
                                    visible: w.aModifications
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: pillMod.implicitWidth + 14; height: 20
                                    radius: Couleurs.rayon(10, width, height)
                                    color: Couleurs.accentDoux
                                    border.width: 1; border.color: Couleurs.accentBord
                                    Texte {
                                        id: pillMod
                                        anchors.centerIn: parent
                                        font.pixelSize: 11; font.weight: Font.Medium
                                        color: Couleurs.accent
                                        text: Reglages.t("Modifié", "Modified")
                                    }
                                }
                            }
                            Row {
                                id: actionsAgencement
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                spacing: 6
                                ActionProjection {
                                    visible: w.bureauxActifs >= 2
                                    enabled: !w.occupe
                                    compact: true
                                    texte: Reglages.t("Aligner", "Align")
                                    Accessible.name: Reglages.t("Aligner les écrans côte à côte", "Align displays side by side")
                                    onClic: w.alignerCoteACote()
                                }
                                ActionProjection {
                                    visible: w.aModifications
                                    enabled: !w.occupe
                                    compact: true
                                    texte: Reglages.t("Réinitialiser", "Reset")
                                    onClic: w.reinitialiserBrouillon()
                                }
                                ActionProjection {
                                    compact: true
                                    primaire: w.aModifications
                                    enabled: w.aModifications && !w.occupe && w.bureauxActifs > 0
                                    texte: Reglages.t("Appliquer l’agencement", "Apply layout")
                                    onClic: w.appliquerDisposition()
                                }
                            }
                        }

                        // Canevas 2D interactif
                        Rectangle {
                            id: zoneCanvas
                            width: parent.width
                            height: 236
                            radius: Couleurs.rayon(Math.max(4, Couleurs.rayonBloc - 4), width, height)
                            color: Qt.alpha(Couleurs.fond, Couleurs.sombre ? 0.55 : 0.72)
                            border.width: 1
                            border.color: Couleurs.separateur
                            clip: true
                            onWidthChanged: if (!w.interactionEnCours) w.recalculerCamera()

                            // Grille de points subtile + lignes d'aimantation
                            Canvas {
                                id: grilleCanvas
                                anchors.fill: parent
                                readonly property color cGrille: Couleurs.separateur
                                readonly property color cSnap: Couleurs.accent
                                onCGrilleChanged: requestPaint()
                                onCSnapChanged: requestPaint()
                                onWidthChanged: requestPaint()
                                onHeightChanged: requestPaint()
                                Connections {
                                    target: w
                                    function onASnapXChanged() { grilleCanvas.requestPaint() }
                                    function onSnapXChanged() { grilleCanvas.requestPaint() }
                                    function onASnapYChanged() { grilleCanvas.requestPaint() }
                                    function onSnapYChanged() { grilleCanvas.requestPaint() }
                                    function onCameraMinXChanged() { grilleCanvas.requestPaint() }
                                    function onCameraEchelleChanged() { grilleCanvas.requestPaint() }
                                }
                                onPaint: {
                                    const ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    ctx.fillStyle = cGrille
                                    const pas = 22
                                    for (let gx = pas; gx < width; gx += pas) {
                                        for (let gy = pas; gy < height; gy += pas) {
                                            ctx.fillRect(gx - 0.75, gy - 0.75, 1.5, 1.5)
                                        }
                                    }
                                    if (w.aSnapX) {
                                        const px = (w.snapX - w.cameraMinX) * w.cameraEchelle
                                        ctx.strokeStyle = cSnap
                                        ctx.lineWidth = 1.5
                                        ctx.beginPath()
                                        ctx.moveTo(px, 0)
                                        ctx.lineTo(px, height)
                                        ctx.stroke()
                                    }
                                    if (w.aSnapY) {
                                        const py = (w.snapY - w.cameraMinY) * w.cameraEchelle
                                        ctx.strokeStyle = cSnap
                                        ctx.lineWidth = 1.5
                                        ctx.beginPath()
                                        ctx.moveTo(0, py)
                                        ctx.lineTo(width, py)
                                        ctx.stroke()
                                    }
                                }
                            }

                            // Indication discrète en haut à gauche du canevas
                            Texte {
                                anchors { top: parent.top; left: parent.left; topMargin: 8; leftMargin: 10 }
                                font.pixelSize: 11
                                secondaire: true
                                opacity: 0.75
                                text: modeleEcrans.count > 1
                                      ? Reglages.t("Glisse un écran pour déplacer ou inverser · Coin bas-droit pour redimensionner virtuellement",
                                                   "Drag a display to move or swap · Bottom-right corner to resize virtually")
                                      : Reglages.t("Coin bas-droit ou contrôles ci-dessous pour redimensionner virtuellement",
                                                   "Bottom-right corner or controls below to resize virtually")
                            }

                            // Tuiles d'écrans proportionnelles (liées à modeleEcrans : zéro recréation pendant le glisser)
                            Repeater {
                                model: modeleEcrans
                                Item {
                                    id: tuileEcran
                                    required property int index
                                    required property int idx
                                    required property string nom
                                    required property string modele
                                    required property bool interne
                                    required property bool principal
                                    required property bool actif
                                    required property string miroirDe
                                    required property int px
                                    required property int py
                                    required property int largeur
                                    required property int hauteur
                                    required property real echelle
                                    required property int rotation

                                    readonly property var tLog: w.tailleLogiqueDe(largeur, hauteur, rotation, echelle)
                                    readonly property bool sel: w.ecranChoisi === nom
                                    readonly property bool deplacable: actif && miroirDe === ""
                                    property bool enGlisser: false
                                    property bool enRedim: false

                                    x: Math.round((px - w.cameraMinX) * w.cameraEchelle)
                                    y: Math.round((py - w.cameraMinY) * w.cameraEchelle)
                                    width: Math.max(66, Math.round(tLog.w * w.cameraEchelle))
                                    height: Math.max(46, Math.round(tLog.h * w.cameraEchelle))
                                    z: enGlisser || enRedim ? 30 : (sel ? 20 : 10)

                                    // L'écran qui n'est pas glissé glisse doucement lors d'une inversion !
                                    Behavior on x { enabled: !tuileEcran.enGlisser && !Reglages.sobre; NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                                    Behavior on y { enabled: !tuileEcran.enGlisser && !Reglages.sobre; NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                                    Behavior on width { enabled: !tuileEcran.enRedim && !Reglages.sobre; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                    Behavior on height { enabled: !tuileEcran.enRedim && !Reglages.sobre; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                                    Rectangle {
                                        id: corpsEcran
                                        anchors.fill: parent
                                        radius: Couleurs.rayon(Couleurs.rayonBouton, width, height)
                                        opacity: tuileEcran.actif ? (tuileEcran.enGlisser ? 0.92 : 1.0) : 0.45
                                        scale: tuileEcran.enGlisser ? 1.03 : 1.0
                                        Behavior on scale { enabled: !Reglages.sobre; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                                        color: tuileEcran.sel
                                               ? (Couleurs.styleBrut || Couleurs.styleTerminal ? Couleurs.accent : Couleurs.surfaceActive)
                                               : (zoneDepl.containsMouse ? Couleurs.carteSurvol : Couleurs.carte)
                                        border.width: tuileEcran.sel ? 2 : 1.5
                                        border.color: tuileEcran.sel
                                                      ? Couleurs.accent
                                                      : (tuileEcran.actif ? Couleurs.bordureSubtile : Couleurs.gris4)

                                        Rectangle {
                                            visible: tuileEcran.actif && !Couleurs.styleBrut && !Couleurs.styleTerminal
                                            anchors.fill: parent
                                            anchors.margins: 2
                                            radius: Couleurs.rayon(Math.max(2, Couleurs.rayonBouton - 2), width, height)
                                            opacity: tuileEcran.sel ? 0.22 : 0.10
                                            gradient: Gradient {
                                                orientation: Gradient.Horizontal
                                                GradientStop { position: 0; color: Couleurs.accent }
                                                GradientStop { position: 1; color: Couleurs.violet }
                                            }
                                        }

                                        // Pastille d'état en haut à gauche
                                        Row {
                                            anchors { top: parent.top; left: parent.left; topMargin: 6; leftMargin: 7 }
                                            spacing: 5
                                            Rectangle {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 7; height: 7; radius: 3.5
                                                color: !tuileEcran.actif ? Couleurs.gris5
                                                       : (tuileEcran.miroirDe !== "" ? Couleurs.orange : Couleurs.vert)
                                            }
                                            Texte {
                                                visible: tuileEcran.width >= 105
                                                font.pixelSize: 10
                                                font.weight: Font.Medium
                                                color: tuileEcran.sel ? Couleurs.texteSurSurfaceActive : Couleurs.texteSec
                                                text: !tuileEcran.actif ? Reglages.t("Éteint", "Off")
                                                      : (tuileEcran.miroirDe !== "" ? Reglages.t("Miroir", "Mirror")
                                                         : (tuileEcran.principal ? Reglages.t("Principal", "Primary") : tuileEcran.nom))
                                            }
                                        }

                                        // Numéro central (façon Windows)
                                        Texte {
                                            anchors.centerIn: parent
                                            anchors.verticalCenterOffset: tuileEcran.height >= 84 ? -6 : 0
                                            text: String(tuileEcran.idx + 1)
                                            font.pixelSize: Math.max(18, Math.min(34, Math.round(tuileEcran.height * 0.32)))
                                            font.weight: Font.Bold
                                            color: tuileEcran.sel
                                                   ? (Couleurs.styleBrut || Couleurs.styleTerminal ? Couleurs.surAccent : Couleurs.accent)
                                                   : Couleurs.texte
                                        }

                                        // Nom court + taille virtuelle en bas de la tuile
                                        Column {
                                            visible: tuileEcran.height >= 74
                                            anchors { bottom: parent.bottom; left: parent.left; right: parent.right; bottomMargin: 6; leftMargin: 8; rightMargin: 18 }
                                            spacing: 1
                                            Texte {
                                                width: parent.width
                                                horizontalAlignment: Text.AlignHCenter
                                                elide: Text.ElideRight
                                                font.pixelSize: 11
                                                font.weight: Font.Medium
                                                color: tuileEcran.sel ? Couleurs.texteSurSurfaceActive : Couleurs.texte
                                                text: w.titreCourtDe(tuileEcran.interne, tuileEcran.modele, tuileEcran.nom)
                                            }
                                            Texte {
                                                visible: tuileEcran.height >= 94
                                                width: parent.width
                                                horizontalAlignment: Text.AlignHCenter
                                                elide: Text.ElideRight
                                                font.pixelSize: 10
                                                color: tuileEcran.sel ? Couleurs.texteSurSurfaceActive : Couleurs.texteSec
                                                opacity: tuileEcran.sel ? 0.85 : 1.0
                                                text: tuileEcran.tLog.w + "×" + tuileEcran.tLog.h + " · " + Math.round(tuileEcran.echelle * 100) + "%"
                                            }
                                        }
                                    }

                                    // Zone de sélection + glisser-déposer fluide avec inversion automatique
                                    MouseArea {
                                        id: zoneDepl
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        preventStealing: true
                                        cursorShape: !tuileEcran.deplacable ? Qt.PointingHandCursor
                                                     : (pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor)
                                        property real departSourisX: 0
                                        property real departSourisY: 0
                                        property int departX: 0
                                        property int departY: 0
                                        property int slotX: 0
                                        property int slotY: 0
                                        property bool aInverse: false

                                        onPressed: mouse => {
                                            w.ecranChoisi = tuileEcran.nom
                                            if (!tuileEcran.deplacable) return
                                            const pt = mapToItem(zoneCanvas, mouse.x, mouse.y)
                                            departSourisX = pt.x
                                            departSourisY = pt.y
                                            departX = tuileEcran.px
                                            departY = tuileEcran.py
                                            slotX = tuileEcran.px
                                            slotY = tuileEcran.py
                                            aInverse = false
                                            tuileEcran.enGlisser = true
                                            w.interactionEnCours = true
                                        }
                                        onPositionChanged: mouse => {
                                            if (!tuileEcran.enGlisser) return
                                            const pt = mapToItem(zoneCanvas, mouse.x, mouse.y)
                                            const sc = Math.max(0.02, w.cameraEchelle)
                                            const brutX = departX + Math.round((pt.x - departSourisX) / sc)
                                            const brutY = departY + Math.round((pt.y - departSourisY) / sc)

                                            // Si on passe par-dessus un autre écran, il glisse à notre ancienne place !
                                            const inv = w.verifierInversion(tuileEcran.index, brutX, brutY, slotX, slotY)
                                            if (inv) {
                                                slotX = inv.slotX
                                                slotY = inv.slotY
                                                aInverse = true
                                            }

                                            const snap = w.calculerAimantation(tuileEcran.index, brutX, brutY)
                                            w.aSnapX = snap.sx
                                            w.snapX = snap.vx
                                            w.aSnapY = snap.sy
                                            w.snapY = snap.vy
                                            modeleEcrans.setProperty(tuileEcran.index, "px", snap.x)
                                            modeleEcrans.setProperty(tuileEcran.index, "py", snap.y)
                                            w.verifierModifications()
                                            w.versionBrouillon++
                                        }
                                        onReleased: {
                                            if (!tuileEcran.enGlisser) return
                                            tuileEcran.enGlisser = false
                                            w.interactionEnCours = false
                                            w.aSnapX = false
                                            w.aSnapY = false
                                            // Si on a inversé et relâché près du nouveau slot, caler proprement dessus
                                            if (aInverse) {
                                                const dist = Math.hypot(tuileEcran.px - slotX, tuileEcran.py - slotY)
                                                if (dist < Math.max(420, tuileEcran.tLog.w * 0.45)) {
                                                    modeleEcrans.setProperty(tuileEcran.index, "px", slotX)
                                                    modeleEcrans.setProperty(tuileEcran.index, "py", slotY)
                                                }
                                            }
                                            w.resoudreChevauchement(tuileEcran.nom)
                                            w.verifierModifications()
                                            w.versionBrouillon++
                                            w.recalculerCamera()
                                        }
                                        onCanceled: {
                                            tuileEcran.enGlisser = false
                                            w.interactionEnCours = false
                                            w.aSnapX = false
                                            w.aSnapY = false
                                        }
                                    }

                                    // Poignée de redimensionnement virtuel (coin bas-droit)
                                    Item {
                                        visible: tuileEcran.sel && tuileEcran.actif
                                        anchors { right: parent.right; bottom: parent.bottom }
                                        width: 22; height: 22
                                        z: 5
                                        Rectangle {
                                            anchors { right: parent.right; bottom: parent.bottom; margins: 4 }
                                            width: 10; height: 10
                                            radius: Couleurs.rayon(3, width, height)
                                            color: Couleurs.accent
                                            border.width: 1.5
                                            border.color: Couleurs.surAccent
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            preventStealing: true
                                            cursorShape: Qt.SizeFDiagCursor
                                            property real departSourisX: 0
                                            property real departLogW: 1920
                                            property real physW: 1920

                                            onPressed: mouse => {
                                                w.ecranChoisi = tuileEcran.nom
                                                const pt = mapToItem(zoneCanvas, mouse.x, mouse.y)
                                                departSourisX = pt.x
                                                departLogW = tuileEcran.tLog.w
                                                const rot = (tuileEcran.rotation || 0) % 2 === 1
                                                physW = rot ? tuileEcran.hauteur : tuileEcran.largeur
                                                tuileEcran.enRedim = true
                                                w.interactionEnCours = true
                                            }
                                            onPositionChanged: mouse => {
                                                if (!tuileEcran.enRedim) return
                                                const pt = mapToItem(zoneCanvas, mouse.x, mouse.y)
                                                const sc = Math.max(0.02, w.cameraEchelle)
                                                const cibleW = Math.max(640, departLogW + (pt.x - departSourisX) / sc)
                                                const nouvelleEchelle = w.arrondirEchellePropre(physW / cibleW)
                                                if (Math.abs(nouvelleEchelle - tuileEcran.echelle) > 0.001) {
                                                    modeleEcrans.setProperty(tuileEcran.index, "echelle", nouvelleEchelle)
                                                    w.verifierModifications()
                                                    w.versionBrouillon++
                                                }
                                            }
                                            onReleased: {
                                                if (!tuileEcran.enRedim) return
                                                tuileEcran.enRedim = false
                                                w.interactionEnCours = false
                                                w.resoudreChevauchement(tuileEcran.nom)
                                                w.recalculerCamera()
                                            }
                                            onCanceled: {
                                                tuileEcran.enRedim = false
                                                w.interactionEnCours = false
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ── Inspecteur de l'écran sélectionné ──
                        Rectangle {
                            id: inspecteur
                            visible: !!w.ecranSelectionne
                            width: parent.width
                            height: colInspecteur.implicitHeight + 16
                            radius: Couleurs.rayon(Math.max(4, Couleurs.rayonBloc - 4), width, height)
                            color: Couleurs.carte
                            border.width: 1
                            border.color: Couleurs.separateur

                            Column {
                                id: colInspecteur
                                anchors { top: parent.top; left: parent.left; right: parent.right; margins: 8 }
                                spacing: 8

                                Item {
                                    width: parent.width
                                    implicitHeight: Math.max(infoSel.implicitHeight, btnsSel.implicitHeight)
                                    Row {
                                        id: infoSel
                                        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                        spacing: 8
                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 22; height: 22
                                            radius: Couleurs.rayon(11, width, height)
                                            color: Couleurs.accent
                                            Texte {
                                                anchors.centerIn: parent
                                                font.pixelSize: 12; font.weight: Font.Bold
                                                color: Couleurs.surAccent
                                                text: w.ecranSelectionne ? String(w.ecranSelectionne.index + 1) : ""
                                            }
                                        }
                                        Column {
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 1
                                            Texte {
                                                font.pixelSize: 13; font.weight: Font.DemiBold
                                                text: w.ecranSelectionne
                                                      ? w.titreCourt(w.ecranSelectionne) + "  ·  " + w.ecranSelectionne.nom
                                                      : ""
                                            }
                                            Texte {
                                                font.pixelSize: 11; secondaire: true
                                                readonly property var tl: w.tailleLogique(w.ecranSelectionne)
                                                text: w.ecranSelectionne
                                                      ? Reglages.t("Virtuel : ", "Virtual: ") + tl.w + " × " + tl.h
                                                        + "  ·  " + Reglages.t("Position : ", "Pos: ") + w.ecranSelectionne.x + ", " + w.ecranSelectionne.y
                                                      : ""
                                            }
                                        }
                                    }

                                    Row {
                                        id: btnsSel
                                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                        spacing: 6
                                        ActionProjection {
                                            compact: true
                                            enabled: !!w.ecranSelectionne && w.ecranSelectionne.actif && !w.occupe
                                            texte: Reglages.t("Rotation ", "Rotate ") + ((w.ecranSelectionne ? w.ecranSelectionne.rotation : 0) * 90) + "°"
                                            onClic: if (w.ecranSelectionne) w.pivoterEcran(w.ecranSelectionne.nom)
                                        }
                                        ActionProjection {
                                            visible: modeleEcrans.count > 1
                                            compact: true
                                            enabled: !!w.ecranSelectionne && w.ecranSelectionne.actif && !w.occupe
                                                     && (!!w.ecranSelectionne.miroirDe || w.bureauxActifs > 1)
                                            texte: w.ecranSelectionne && w.ecranSelectionne.miroirDe
                                                   ? Reglages.t("Séparer", "Unmirror")
                                                   : Reglages.t("Dupliquer", "Mirror")
                                            onClic: if (w.ecranSelectionne) w.basculerMiroir(w.ecranSelectionne.nom)
                                        }
                                        ActionProjection {
                                            visible: modeleEcrans.count > 1
                                            compact: true
                                            enabled: !!w.ecranSelectionne && !w.occupe && (!w.ecranSelectionne.actif || !!w.ecranSelectionne.miroirDe || w.bureauxActifs > 1)
                                            texte: w.ecranSelectionne && w.ecranSelectionne.actif
                                                   ? Reglages.t("Éteindre", "Turn off")
                                                   : Reglages.t("Allumer", "Turn on")
                                            onClic: if (w.ecranSelectionne) w.basculerActif(w.ecranSelectionne.nom)
                                        }
                                    }
                                }

                                Flow {
                                    width: parent.width
                                    spacing: 8
                                    visible: !!w.ecranSelectionne && w.ecranSelectionne.actif

                                    Row {
                                        spacing: 4
                                        Texte {
                                            anchors.verticalCenter: parent.verticalCenter
                                            secondaire: true; font.pixelSize: 12
                                            rightPadding: 4
                                            text: Reglages.t("Échelle :", "Scale:")
                                        }
                                        ActionProjection {
                                            compact: true; enabled: !w.occupe
                                            texte: "−"
                                            Accessible.name: Reglages.t("Réduire l’échelle", "Decrease scale")
                                            onClic: if (w.ecranSelectionne) w.pasEchelle(w.ecranSelectionne.nom, -1)
                                        }
                                        Repeater {
                                            model: w.echellesRapides
                                            ActionProjection {
                                                required property real modelData
                                                compact: true; enabled: !w.occupe
                                                primaire: !!w.ecranSelectionne && Math.abs(w.ecranSelectionne.echelle - modelData) < 0.02
                                                texte: Math.round(modelData * 100) + "%"
                                                onClic: if (w.ecranSelectionne) {
                                                    w.majEcran(w.ecranSelectionne.nom, { echelle: modelData })
                                                    w.resoudreChevauchement(w.ecranSelectionne.nom)
                                                    w.recalculerCamera()
                                                }
                                            }
                                        }
                                        ActionProjection {
                                            compact: true; enabled: !w.occupe
                                            texte: "+"
                                            Accessible.name: Reglages.t("Augmenter l’échelle", "Increase scale")
                                            onClic: if (w.ecranSelectionne) w.pasEchelle(w.ecranSelectionne.nom, 1)
                                        }
                                    }

                                    Row {
                                        visible: !!w.ecranSelectionne && w.ecranSelectionne.modes.length > 1
                                        spacing: 4
                                        Texte {
                                            anchors.verticalCenter: parent.verticalCenter
                                            secondaire: true; font.pixelSize: 12
                                            rightPadding: 4
                                            text: Reglages.t("Mode :", "Mode:")
                                        }
                                        ActionProjection {
                                            compact: true; enabled: !w.occupe
                                            texte: "‹"
                                            Accessible.name: Reglages.t("Mode précédent", "Previous mode")
                                            onClic: if (w.ecranSelectionne) w.changerModeEcran(w.ecranSelectionne.nom, -1)
                                        }
                                        Rectangle {
                                            height: 28
                                            width: modeTxt.implicitWidth + 16
                                            radius: Couleurs.rayon(Couleurs.rayonBouton, width, height)
                                            color: Couleurs.surfaceDouce
                                            border.width: 1; border.color: Couleurs.separateur
                                            Texte {
                                                id: modeTxt
                                                anchors.centerIn: parent
                                                font.pixelSize: 12; font.weight: Font.Medium
                                                text: w.ecranSelectionne
                                                      ? w.ecranSelectionne.largeur + "×" + w.ecranSelectionne.hauteur
                                                        + (w.ecranSelectionne.hz > 0 ? " @ " + w.ecranSelectionne.hz + " Hz" : "")
                                                      : ""
                                            }
                                        }
                                        ActionProjection {
                                            compact: true; enabled: !w.occupe
                                            texte: "›"
                                            Accessible.name: Reglages.t("Mode suivant", "Next mode")
                                            onClic: if (w.ecranSelectionne) w.changerModeEcran(w.ecranSelectionne.nom, 1)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ══════════════════════════════════════════════════════════════
                // 2. MODES RAPIDES (Windows + P)
                // ══════════════════════════════════════════════════════════════
                Row {
                    id: clavierModes
                    width: parent.width
                    focus: true
                    activeFocusOnTab: true
                    onActiveFocusChanged: if (activeFocus) defilement.reveler(clavierModes)
                    Keys.onPressed: e => {
                        if (w.confirmationEnCours) return
                        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space)
                            w.appliquer(w.modes[w.choix].id)
                        else if (e.key === Qt.Key_Left || e.key === Qt.Key_Right) {
                            const d = e.key === Qt.Key_Left ? -1 : 1
                            if (w.surCotes) w.deplacerCote(d)
                            else w.choix = (w.choix + d + w.modes.length) % w.modes.length
                        } else if (e.key === Qt.Key_Down && w.modes[w.choix].id === "etendre") {
                            w.surCotes = true
                            defilement.reveler(coteEtendre)
                        } else if (e.key === Qt.Key_Up) {
                            w.surCotes = false
                            defilement.reveler(clavierModes)
                        } else if (e.key === Qt.Key_Tab && w.choix < w.modes.length - 1) {
                            w.surCotes = false
                            ++w.choix
                        } else return
                        e.accepted = true
                    }
                    spacing: 10
                    Repeater {
                        model: w.modes
                        Rectangle {
                            id: tuile
                            required property var modelData
                            required property int index
                            readonly property bool choisi: w.choix === index
                            readonly property bool actuel: w.aExterne && w.etat && w.etat.mode === modelData.id
                            width: (clavierModes.width - clavierModes.spacing * (w.modes.length - 1)) / w.modes.length
                            height: 108
                            radius: Couleurs.rayon(Couleurs.rayonBloc, width, height)
                            color: zt.containsMouse && w.aExterne && !w.occupe ? Couleurs.carteSurvol : Couleurs.carte
                            border.width: choisi ? 2 : (Couleurs.styleBrut || Couleurs.styleTerminal ? 1 : 0)
                            border.color: choisi ? Couleurs.accent : Couleurs.bordureSubtile
                            opacity: w.aExterne ? 1 : 0.5
                            Behavior on color { ColorAnimation { duration: Reglages.sobre ? 0 : 120 } }

                            Row {
                                anchors { top: parent.top; topMargin: 12; horizontalCenter: parent.horizontalCenter }
                                scale: Math.min(1, (tuile.width - 12) / implicitWidth)
                                transformOrigin: Item.Top
                                spacing: tuile.modelData.id === "etendre" ? 4 : 10
                                Dessin {
                                    image: w.logo
                                    enPortable: w.portable
                                    allume: tuile.modelData.allume[0]
                                    de2: tuile.modelData.id === "etendre"
                                         ? Qt.rgba((Couleurs.accent.r + Couleurs.violet.r) / 2, (Couleurs.accent.g + Couleurs.violet.g) / 2, (Couleurs.accent.b + Couleurs.violet.b) / 2, 0.30)
                                         : Qt.rgba(Couleurs.violet.r, Couleurs.violet.g, Couleurs.violet.b, 0.30)
                                }
                                Dessin {
                                    image: w.logo
                                    allume: tuile.modelData.allume[1]
                                    avecLogo: tuile.modelData.id !== "etendre"
                                    de1: tuile.modelData.id === "etendre"
                                         ? Qt.rgba((Couleurs.accent.r + Couleurs.violet.r) / 2, (Couleurs.accent.g + Couleurs.violet.g) / 2, (Couleurs.accent.b + Couleurs.violet.b) / 2, 0.30)
                                         : Qt.rgba(Couleurs.accent.r, Couleurs.accent.g, Couleurs.accent.b, 0.30)
                                }
                            }
                            Texte {
                                anchors { top: parent.top; topMargin: 64; horizontalCenter: parent.horizontalCenter }
                                width: parent.width - 20
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignTop
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                text: tuile.modelData.titre
                                font.pixelSize: 13; font.weight: Font.DemiBold
                            }
                            Rectangle {
                                visible: tuile.actuel
                                anchors { top: parent.top; topMargin: 9; right: parent.right; rightMargin: 9 }
                                width: 8; height: 8; radius: 4
                                color: Couleurs.vert
                            }
                            Accessible.role: Accessible.Button
                            Accessible.name: modelData.titre
                            Accessible.onPressAction: w.appliquer(modelData.id)
                            MouseArea {
                                id: zt
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: w.aExterne ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onEntered: {
                                    if (clavierModes.activeFocus) {
                                        w.surCotes = false
                                        w.choix = tuile.index
                                    }
                                }
                                onClicked: w.appliquer(tuile.modelData.id)
                            }
                        }
                    }
                }

                // ── Côté du second écran (Étendre) ──
                Row {
                    id: coteEtendre
                    spacing: 8
                    opacity: w.modes[w.choix].id === "etendre" && w.aExterne ? 1 : 0.4
                    Behavior on opacity { NumberAnimation { duration: Reglages.sobre ? 0 : 150 } }
                    Texte {
                        anchors.verticalCenter: parent.verticalCenter
                        secondaire: true
                        rightPadding: 6
                        text: Reglages.t("Second écran :", "Second display:")
                    }
                    Repeater {
                        model: w.cotes
                        Rectangle {
                            id: puce
                            required property var modelData
                            readonly property bool pris: w.cote === modelData.id
                            width: etiq.implicitWidth + 26; height: 32; radius: Couleurs.rayon(Couleurs.rayonBouton, width, height)
                            color: pris ? Couleurs.accent : (zc.containsMouse ? Couleurs.gris3 : Couleurs.gris2)
                            border.width: w.surCotes && pris ? 2 : 0
                            border.color: Couleurs.texte
                            Behavior on color { ColorAnimation { duration: Reglages.sobre ? 0 : 120 } }
                            Texte {
                                id: etiq
                                anchors.centerIn: parent
                                text: puce.modelData.titre
                                color: puce.pris ? Couleurs.surAccent : Couleurs.texte
                                font.weight: Font.Medium
                            }
                            MouseArea {
                                id: zc
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { w.cote = puce.modelData.id; w.appliquer("etendre", puce.modelData.id) }
                            }
                        }
                    }
                }

                // ══════════════════════════════════════════════════════════════
                // 3. MODE COMPATIBLE & PROFILS D'AFFICHAGE (conservés)
                // ══════════════════════════════════════════════════════════════
                Column {
                    width: parent.width
                    spacing: 6
                    Texte { text: Reglages.t("Mode compatible", "Compatible mode"); font.weight: Font.DemiBold }
                    Texte {
                        visible: w.etat !== null && !w.sortieCompatible
                        secondaire: true
                        text: Reglages.t("Aucune sortie compatible détectée.", "No compatible output detected.")
                    }
                    Row {
                        width: parent.width
                        visible: !!w.sortieCompatible
                        spacing: 8
                        ActionProjection {
                            id: sortiePrecedente
                            visible: w.compatibles.length > 1
                            texte: "←"
                            Accessible.name: Reglages.t("Sortie compatible précédente", "Previous compatible output")
                            onClic: w.deplacerSortie(-1)
                        }
                        Texte {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - (sortiePrecedente.visible ? sortiePrecedente.width + sortieSuivante.width + 2 * parent.spacing : 0)
                            elide: Text.ElideRight
                            text: w.sortieCompatible
                                  ? w.sortieCompatible.nom + " · " + w.sortieCompatible.mode
                                    + (w.sortieCompatible.description ? " · " + w.sortieCompatible.description : "")
                                  : ""
                        }
                        ActionProjection {
                            id: sortieSuivante
                            visible: sortiePrecedente.visible
                            texte: "→"
                            Accessible.name: Reglages.t("Sortie compatible suivante", "Next compatible output")
                            onClic: w.deplacerSortie(1)
                        }
                    }
                    Flow {
                        visible: !!w.sortieCompatible
                        width: parent.width
                        spacing: 8
                        ActionProjection {
                            texte: Reglages.t("Dupliquer", "Duplicate")
                            Accessible.name: Reglages.t("Dupliquer en mode compatible", "Duplicate in compatible mode")
                            enabled: !w.occupe
                            onClic: w.appliquerCompatible("miroir")
                        }
                        ActionProjection {
                            texte: Reglages.t("Étendre", "Extend")
                            Accessible.name: Reglages.t("Étendre en mode compatible", "Extend in compatible mode")
                            enabled: !w.occupe
                            onClic: w.appliquerCompatible("etendre")
                        }
                        ActionProjection {
                            texte: w.cotes.find(c => c.id === w.cote).titre
                            Accessible.name: Reglages.t("Changer le côté de l’extension : ", "Change the extension side: ") + texte
                            onClic: w.deplacerCote(1)
                            Keys.onLeftPressed: w.deplacerCote(-1)
                            Keys.onRightPressed: w.deplacerCote(1)
                        }
                    }
                }

                // ── Profils : choix manuel, même si plusieurs écrans correspondent ──
                Column {
                    width: parent.width
                    spacing: 6
                    Texte { text: Reglages.t("Profils d’affichage", "Display profiles"); font.weight: Font.DemiBold }
                    Texte {
                        visible: w.etat !== null && w.profils.length === 0
                        secondaire: true
                        text: Reglages.t("Aucun profil enregistré.", "No saved profiles.")
                    }
                    Repeater {
                        model: w.profils
                        Row {
                            id: profil
                            required property var modelData
                            width: parent.width
                            spacing: 8
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: profil.width - appliquerProfil.width - supprimerProfil.width - 2 * profil.spacing
                                Texte { width: parent.width; text: profil.modelData.nom; elide: Text.ElideRight; font.weight: Font.Medium }
                                Texte {
                                    visible: text !== ""
                                    width: parent.width
                                    elide: Text.ElideRight
                                    secondaire: true
                                    text: !profil.modelData.disponible ? Reglages.t("Écrans requis indisponibles", "Required displays unavailable")
                                          : profil.modelData.ambigu ? Reglages.t("Correspondance ambiguë : vérifie l’appareil",
                                                                                "Ambiguous match: check the device") : ""
                                }
                            }
                            ActionProjection {
                                id: appliquerProfil
                                texte: Reglages.t("Appliquer", "Apply")
                                Accessible.name: texte + " : " + profil.modelData.nom
                                                 + (profil.modelData.ambigu ? Reglages.t(" · vérifie l’appareil", " · check the device") : "")
                                enabled: !w.occupe && profil.modelData.disponible
                                onClic: w.tester(["profil-appliquer", profil.modelData.nom])
                            }
                            ActionProjection {
                                id: supprimerProfil
                                texte: Reglages.t("Supprimer", "Delete")
                                Accessible.name: texte + " : " + profil.modelData.nom
                                enabled: !w.occupe
                                onClic: w.lancer("profil-supprimer", [profil.modelData.nom])
                            }
                        }
                    }
                    Row {
                        visible: w.peutEnregistrer
                        width: parent.width
                        spacing: 8
                        Rectangle {
                            width: parent.width - enregistrerProfil.width - parent.spacing
                            height: 34
                            radius: Couleurs.rayon(Couleurs.rayonBouton, width, height)
                            color: Couleurs.gris2
                            border.width: nomProfil.activeFocus ? 2 : 0
                            border.color: Couleurs.accent
                            TextInput {
                                id: nomProfil
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                color: Couleurs.texte
                                selectionColor: Couleurs.accent
                                selectedTextColor: Couleurs.surAccent
                                font.family: Couleurs.police
                                font.pixelSize: 13
                                verticalAlignment: TextInput.AlignVCenter
                                clip: true
                                selectByMouse: true
                                activeFocusOnTab: true
                                Accessible.name: Reglages.t("Nom du profil", "Profile name")
                                onAccepted: if (enregistrerProfil.enabled) enregistrerProfil.clic()
                                onActiveFocusChanged: if (activeFocus) defilement.reveler(nomProfil)
                                Texte {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: nomProfil.text === "" && !nomProfil.activeFocus
                                    secondaire: true
                                    text: nomProfil.Accessible.name
                                }
                            }
                        }
                        ActionProjection {
                            id: enregistrerProfil
                            texte: w.profils.some(p => p.nom === nomProfil.text.trim())
                                   ? Reglages.t("Remplacer le profil", "Replace profile")
                                   : Reglages.t("Enregistrer la disposition", "Save layout")
                            enabled: w.peutEnregistrer && !w.occupe && nomProfil.text.trim() !== ""
                            onClic: w.lancer("profil-enregistrer", [nomProfil.text.trim()])
                        }
                    }
                    Texte {
                        visible: w.etat !== null && !w.peutEnregistrer
                        width: parent.width
                        wrapMode: Text.WordWrap
                        secondaire: true
                        text: Reglages.t("Enregistrement indisponible. Si un test est en cours, termine-le puis actualise.",
                                         "Saving is unavailable. If a preview is in progress, finish it and then refresh.")
                    }
                }

                // ── Écrans branchés (résumé) ──
                Column {
                    spacing: 6
                    width: parent.width
                    Repeater {
                        model: w.etat && w.etat.principal ? [w.etat.principal].concat(w.externes) : w.externes
                        Row {
                            required property var modelData
                            width: parent.width
                            spacing: 10
                            Rectangle {
                                id: voyant
                                anchors.verticalCenter: parent.verticalCenter
                                width: 7; height: 7; radius: 3.5
                                color: modelData.actif ? Couleurs.vert : Couleurs.gris5
                            }
                            Texte {
                                width: Math.min(implicitWidth, parent.width - voyant.width - detail.width - 2 * parent.spacing)
                                text: w.nomEcran(modelData); font.weight: Font.Medium; elide: Text.ElideRight
                            }
                            Texte { id: detail; secondaire: true; text: w.detailEcran(modelData) }
                        }
                    }
                    Texte {
                        visible: w.etat !== null && !w.aExterne
                        secondaire: true
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: Reglages.t("Branche un écran ou un projecteur (HDMI, USB-C…) : il apparaîtra ici.",
                                         "Connect a display or a projector (HDMI, USB-C…): it will show up here.")
                    }
                }
            }
        }

        Column {
            id: pied
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right; margins: 22 }
            spacing: 6
            Texte {
                width: parent.width
                visible: text !== ""
                maximumLineCount: 2
                wrapMode: Text.Wrap
                elide: Text.ElideRight
                textFormat: Text.PlainText
                color: w.echec || w.erreurEtat !== "" ? Couleurs.rouge : Couleurs.texte
                text: w.echec && w.message !== "" ? w.message : w.erreurEtat || w.message
            }
            Flow {
                width: parent.width
                spacing: 8
                ActionProjection {
                    texte: Reglages.t("Actualiser", "Refresh")
                    enabled: !w.occupe
                    onClic: {
                        w.echec = false
                        w.message = ""
                        w.actualiser()
                    }
                }
                ActionProjection {
                    visible: w.etat !== null && w.etat.sansfil === true
                    texte: Reglages.t("Projeter sans fil…", "Wireless display…")
                    enabled: !w.occupe
                    onClic: { Quickshell.execDetached([Etat.bin + "nc-ecrans", "sans-fil"]); w.fermer() }
                }
                Texte {
                    height: 34
                    verticalAlignment: Text.AlignVCenter
                    secondaire: true
                    font.pixelSize: 12
                    text: Reglages.t("← → mode   ↓ côté   Tab parcourir   Entrée appliquer   Échap fermer",
                                     "← → mode   ↓ side   Tab browse   Enter apply   Esc close")
                }
            }
        }

        // ══════════════════════════════════════════════════════════════
        // OVERLAY DE CONFIRMATION (façon Windows, centré, impossible à manquer)
        // ══════════════════════════════════════════════════════════════
        Rectangle {
            visible: w.confirmationEnCours
            anchors.fill: parent
            radius: Couleurs.rayon(Couleurs.rayonPanneau, width, height)
            color: Qt.rgba(0, 0, 0, 0.58)
            z: 100
            MouseArea { anchors.fill: parent }

            Rectangle {
                anchors.centerIn: parent
                width: Math.min(420, parent.width - 48)
                height: colConfirm.implicitHeight + 44
                radius: Couleurs.rayon(Couleurs.rayonBloc, width, height)
                color: Couleurs.fond
                border.width: 2
                border.color: Couleurs.accent

                Column {
                    id: colConfirm
                    anchors { top: parent.top; left: parent.left; right: parent.right; margins: 22 }
                    spacing: 12

                    Texte {
                        width: parent.width
                        font.pixelSize: 17
                        font.weight: Font.DemiBold
                        text: w.confirmationPrete
                              ? Reglages.t("Garder cet affichage ?", "Keep this display layout?")
                              : Reglages.t("Application en cours…", "Applying layout…")
                    }
                    Texte {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        secondaire: true
                        text: w.confirmationPrete
                              ? Reglages.t("Confirme si l’affichage te convient. Retour automatique dans " + w.confirmationReste + " s.",
                                           "Confirm if the display looks right. Reverting automatically in " + w.confirmationReste + " s.")
                              : Reglages.t("Mise à jour de la disposition des écrans…", "Updating display layout…")
                    }

                    // Barre de compte à rebours
                    Rectangle {
                        visible: w.confirmationPrete
                        width: parent.width
                        height: 4
                        radius: 2
                        color: Couleurs.gris2
                        Rectangle {
                            anchors { top: parent.top; bottom: parent.bottom; left: parent.left }
                            width: parent.width * Math.max(0, Math.min(1, w.confirmationReste / 15))
                            radius: 2
                            color: Couleurs.accent
                            Behavior on width { enabled: !Reglages.sobre; NumberAnimation { duration: 950; easing.type: Easing.Linear } }
                        }
                    }

                    Row {
                        visible: w.confirmationPrete
                        anchors.right: parent.right
                        spacing: 10
                        topPadding: 4
                        ActionProjection {
                            texte: Reglages.t("Rétablir", "Revert")
                            onClic: w.repondreConfirmation(false)
                        }
                        ActionProjection {
                            id: btnGarder
                            primaire: true
                            texte: Reglages.t("Garder", "Keep")
                            onClic: w.repondreConfirmation(true)
                        }
                    }
                }
            }
        }
    }
}
