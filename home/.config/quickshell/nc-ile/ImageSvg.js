// Dessins de thème en SVG, montrés par un Image : gravés une seule fois à la finesse de l'écran, la carte graphique ne fait
// ensuite que les déplacer. Les couleurs sont des chaînes « #rrggbb » tirées de la palette en cours.
.pragma library

function rvb(c) { const h = String(c).slice(-6); return [0, 2, 4].map(i => parseInt(h.slice(i, i + 2), 16)) }
function mel(a, part, b) {                   // part de a dans b, de 0 à 1
    const y = rvb(b)
    return "#" + rvb(a).map((v, i) => Math.round(v * part + y[i] * (1 - part)).toString(16).padStart(2, "0")).join("")
}
function clarte(c) {
    const v = rvb(c).map(x => { x /= 255; return x <= .04045 ? x / 12.92 : Math.pow((x + .055) / 1.055, 2.4) })
    return .2126 * v[0] + .7152 * v[1] + .0722 * v[2]
}
function contraste(a, b) { const x = clarte(a), y = clarte(b); return (Math.max(x, y) + .05) / (Math.min(x, y) + .05) }
function encreSur(fond, a, b) { return contraste(a, fond) >= contraste(b, fond) ? String(a) : String(b) }
// La couleur, mêlée d'encre juste ce qu'il faut pour se lire sur ce fond
function lisible(couleur, fond, encre, seuil) {
    for (let part = 1; part > 0; part -= .1) { const c = mel(couleur, part, encre); if (contraste(c, fond) >= seuil) return c }
    return String(encre)
}

// Le dessin se dit quatre fois plus grand qu'il n'est montré : Qt 6.12 réduit une image « data: » à sourceSize, mais ne l'agrandit
// pas (floue sur un écran à l'échelle 1,6). Même règle partout où un « data:image/svg+xml » est écrit.
function image(l, h, dedans, cadre) {
    return "data:image/svg+xml," + `<svg xmlns="http://www.w3.org/2000/svg" width="${4 * l}" height="${4 * h}" viewBox="${cadre || `0 0 ${l} ${h}`}">${dedans}</svg>`.replace(/#/g, "%23")
}
function degrade(id, arrets, x1, y1, x2, y2) {     // arrets : [place, couleur, opacité]
    return `<linearGradient id="${id}" gradientUnits="userSpaceOnUse" x1="${x1}" y1="${y1}" x2="${x2}" y2="${y2}">`
        + arrets.map(a => `<stop offset="${a[0]}" stop-color="${a[1]}" stop-opacity="${a[2] ?? 1}"/>`).join("") + "</linearGradient>"
}
// Ombre portée : des feuilles presque transparentes l'une dans l'autre (étendue : jusqu'où elle dépasse)
function ombre(x, y, l, h, r, etendue, force) {
    let s = ""
    for (let i = 0; i < 9; i++) {
        const b = etendue * (1 - i / 4.5)
        s += `<rect x="${x - b}" y="${y - b}" width="${l + 2 * b}" height="${h + 2 * b}" rx="${Math.max(2, r + b)}" fill="#000" fill-opacity="${((.018 + .011 * i) * (force || 1)).toFixed(3)}"/>`
    }
    return s
}
