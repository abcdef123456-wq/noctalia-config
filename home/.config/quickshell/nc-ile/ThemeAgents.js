.pragma library

function _rgb(c) {
    if (c === undefined || c === null) return [0, 0, 0]
    if (typeof c === "object" && c.r !== undefined && c.g !== undefined && c.b !== undefined) {
        return [
            Math.max(0, Math.min(255, Math.round(c.r * 255))),
            Math.max(0, Math.min(255, Math.round(c.g * 255))),
            Math.max(0, Math.min(255, Math.round(c.b * 255)))
        ]
    }
    var s = String(c).trim()
    if (!s.startsWith("#")) return [0, 0, 0]
    var h = s.slice(1)
    if (h.length === 3) h = h[0] + h[0] + h[1] + h[1] + h[2] + h[2]
    else if (h.length === 8) h = h.slice(2)
    if (h.length !== 6) return [0, 0, 0]
    return [parseInt(h.slice(0, 2), 16) || 0, parseInt(h.slice(2, 4), 16) || 0, parseInt(h.slice(4, 6), 16) || 0]
}

function _hex(rgb) {
    return "#" + rgb.map(v => Math.max(0, Math.min(255, Math.round(v))).toString(16).padStart(2, "0")).join("")
}

function luminance(c) {
    var rgb = _rgb(c)
    var coeffs = [0.2126, 0.7152, 0.0722]
    var sum = 0
    for (var i = 0; i < 3; i++) {
        var v = rgb[i] / 255
        sum += coeffs[i] * (v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4))
    }
    return sum
}

function contraste(c1, c2) {
    var l1 = luminance(c1) + 0.05
    var l2 = luminance(c2) + 0.05
    return Math.max(l1, l2) / Math.min(l1, l2)
}

function melanger(c1, poids, c2) {
    var a = _rgb(c1), b = _rgb(c2)
    return _hex([
        a[0] * poids + b[0] * (1 - poids),
        a[1] * poids + b[1] * (1 - poids),
        a[2] * poids + b[2] * (1 - poids)
    ])
}

function lisible(couleur, fond, encre) {
    for (var i = 10; i >= 0; i--) {
        var cand = melanger(couleur, i / 10, encre)
        if (contraste(cand, fond) >= 4.5) return cand
    }
    return _hex(_rgb(encre))
}

var VARIANTES_ANGLES_VIFS = {
    "dos": true, "vumetre": true, "tube": true,
    "averse": true, "journal": true, "colonnes": true,
    "trame": true, "console": true, "noeuds": true,
    "signal": true, "balise": true, "circuit": true,
    "bloc": true, "double-filet": true, "socle": true,
    "cassette": true, "cadran": true, "kraft": true,
    "feuillet": true, "epreuve": true, "fiche": true,
    "papier-millimetre": true, "table-solaire": true, "heliographe": true,
    "ligne": true, "cartouche": true, "galerie": true,
    "quai-de-nuit": true, "ticket-shinjuku": true, "panneau-de-ligne": true,
    "fenetre-vhs": true, "ticket": true, "carnet": true, "macaron": true,
    "isobare": true, "banquise": true, "pli": true
}

function rayonPastille(themeActif, angulaire, variante) {
    if (themeActif === "brutaliste") return 2
    if (angulaire || (variante && VARIANTES_ANGLES_VIFS[variante])) return 3
    return 11
}

function rayonPanneau(themeActif, angulaire) {
    if (themeActif === "brutaliste") return 2
    if (themeActif === "oled") return 9
    if (angulaire || themeActif === "tokyo" || themeActif === "solarized-clair") return 5
    return 13
}
