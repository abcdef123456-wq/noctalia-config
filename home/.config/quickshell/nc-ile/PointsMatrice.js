// La trame du thème Matrice : tout y est fait de points, sur une grille. Chaque fonction rend un dessin SVG en une seule
// image, gravée une fois à la finesse de l'écran : jamais un objet par point.
.pragma library

function rvb(c) { const h = String(c).slice(-6); return [0, 2, 4].map(i => parseInt(h.slice(i, i + 2), 16)) }
function mel(a, part, b) {                                    // part de a dans b
    const x = rvb(a), y = rvb(b)
    return "#" + x.map((v, i) => Math.round(v * part + y[i] * (1 - part)).toString(16).padStart(2, "0")).join("")
}
function clarte(c) {
    const v = rvb(c).map(x => { x /= 255; return x <= .04045 ? x / 12.92 : Math.pow((x + .055) / 1.055, 2.4) })
    return .2126 * v[0] + .7152 * v[1] + .0722 * v[2]
}
function contraste(a, b) { const x = clarte(a), y = clarte(b); return (Math.max(x, y) + .05) / (Math.min(x, y) + .05) }
function lisible(c, fond, sinon, seuil) { return contraste(c, fond) >= seuil ? c : sinon }

function image(l, h, dedans) {
    return "data:image/svg+xml," + `<svg xmlns="http://www.w3.org/2000/svg" width="${4 * l}" height="${4 * h}" viewBox="0 0 ${l} ${h}">${dedans}</svg>`.replace(/#/g, "%23")
}
const arrondi = v => +v.toFixed(2)
function point(x, y, r) { const d = arrondi(2 * r); r = arrondi(r); return `M${arrondi(x - r)} ${arrondi(y)}a${r} ${r} 0 1 0 ${d} 0a${r} ${r} 0 1 0 ${-d} 0` }
// c × l points de rayon r au pas p : un trait par rangée, en pointillé de points ronds
function points(c, l, x0, y0, p, r, couleur) {
    let d = ""
    for (let j = 0; j < l; j++) d += `M${arrondi(x0 + p / 2)} ${arrondi(y0 + (j + .5) * p)}h${arrondi((c - 1) * p + .02)}`
    return `<path d="${d}" fill="none" stroke="${couleur}" stroke-width="${arrondi(2 * r)}" stroke-linecap="round" stroke-dasharray=".01 ${p - .01}"/>`
}
// Un module : son cadre et ses points éteints
function module(l, h, c, cols, lignes, p) {
    return image(l, h, `<rect x=".5" y=".5" width="${l - 1}" height="${h - 1}" rx="12" fill="${c.papier}" stroke="${c.filet}"/>`
        + (cols ? points(cols, lignes, 5, 5, p, .17 * p, c.eteint) : ""))
}
// L'ombre de quelques formes [x, y, l, h, rayon] : une seule image, fixe, sous tous les modules
function ombre(l, h, formes) {
    let s = ""
    for (const [x, y, lf, hf, r] of formes) for (let i = 0; i < 6; i++) {
        const b = 9 - 1.8 * i
        s += `<rect x="${arrondi(x - b)}" y="${arrondi(y + 2 - b)}" width="${arrondi(lf + 2 * b)}" height="${arrondi(hf + 2 * b)}" rx="${arrondi(r + b)}" fill="#000" fill-opacity="${(.03 + .014 * i).toFixed(3)}"/>`
    }
    return image(l, h, s)
}
// Le pochoir : une plaque de la couleur du module, percée de n × n points ; l'icône posée dessous n'apparaît qu'au travers.
// ombre : relief, les points rapetissent vers le bas à droite (chaque diagonale a sa taille)
function pochoir(n, p, papier, ombre) {
    let s = `<rect width="${n * p}" height="${n * p}" fill="#fff"/>`
    for (let k = 0; k < 2 * n - 1; k++) {
        const i = Math.max(0, k - n + 1), j = Math.min(k, n - 1), x = (i + .5) * p, y = (j + .5) * p, d = (j - i) * p + .01
        s += `<path d="M${x} ${y}l${d} ${-d}" stroke="#000" stroke-width="${arrondi(.92 * p * (1 - ombre * k / (2 * n - 2)))}" stroke-linecap="round" stroke-dasharray=".01 ${p * Math.SQRT2 - .01}"/>`
    }
    return image(n * p, n * p, `<mask id="m">${s}</mask><rect width="${n * p}" height="${n * p}" fill="${papier}" mask="url(#m)"/>`)
}
// La petite planète : 21 × 21 points dans un disque, éclairés du haut à gauche ; au milieu, des points éteints pour l'icône.
// Une diagonale a partout la même lumière : un seul trait en pointillé
const PLANETE = 65.625, PAS = PLANETE / 21                    // 5 pixels entiers par point sur un écran à 160 %
function planete(c, accent) {
    const m = PLANETE / 2
    let s = `<circle cx="${m}" cy="${m}" r="${m - .5}" fill="${c.papier}" stroke="${c.filet}"/>`, eteints = ""
    for (let k = -20; k <= 20; k++) {
        const ligne = []
        for (let i = -10; i <= 10; i++) if (Math.hypot(i, k - i) <= 10.2) ligne.push(i)
        if (ligne.length === 0) continue
        const i = ligne[0], n = PAS * (ligne.length - 1) + .01, r = .47 * PAS * Math.sqrt(Math.max(.13, Math.min(1, 1.02 - .62 * (.85 * k + 5) / 12)))
        s += `<path d="M${m + PAS * i} ${m + PAS * (k - i)}l${n} ${-n}" stroke="${accent}" stroke-width="${arrondi(2 * r)}" stroke-linecap="round" stroke-dasharray=".01 ${PAS * Math.SQRT2 - .01}"/>`
    }
    for (let j = -7; j <= 7; j++) for (let i = -7; i <= 7; i++) if (Math.hypot(i, j) <= 7.3) eteints += point(m + PAS * i, m + PAS * j, .19 * PAS)
    return image(PLANETE, PLANETE, s + `<circle cx="${m}" cy="${m}" r="${7.7 * PAS}" fill="${c.papier}"/><path d="${eteints}" fill="${accent}"/>`)
}
