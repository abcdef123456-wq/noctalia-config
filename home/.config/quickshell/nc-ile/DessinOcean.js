// Pièces du thème Océan : côtes et lignes de fond de la carte marine, bord gradué, rose des vents, route, vagues.
.pragma library
.import "ImageSvg.js" as Svg

// Côte irrégulière : même graine, même île ; k écarte la courbe (ligne de fond) et l'adoucit. Gardée : l'ouverture ne la recalcule pas.
const cotes = {}
function cote(graine, rayon, k) {
    const cle = `${graine} ${rayon} ${k}`
    return cotes[cle] || (cotes[cle] = calculerCote(graine, rayon, k))
}
function calculerCote(graine, rayon, k) {
    const n = 54, p = [], h = [2, 3, 4, 6, 9].map((f, i) => [f, (Math.sin(graine * (i + 3) * 12.9898) * 43758.5453 % 1) * Math.PI * 2, [.14, .11, .08, .05, .045][i]])
    for (let i = 0; i < n; i++) {
        const t = i / n * 2 * Math.PI
        let r = 1
        for (const [f, phase, a] of h) r += a * Math.cos(f * t + phase) / (1 + k / rayon * f * .22)
        p.push([Math.cos(t) * (rayon * r + k) * 1.1, Math.sin(t) * (rayon * r + k) * .88])
    }
    const q = i => p[(i + n) % n], v = x => Math.round(x * 10) / 10
    let d = `M${v(p[0][0])} ${v(p[0][1])}`
    for (let i = 0; i < n; i++) {
        const a = q(i - 1), b = q(i), c = q(i + 1), e = q(i + 2)
        d += `C${v(b[0] + (c[0] - a[0]) / 6)} ${v(b[1] + (c[1] - a[1]) / 6)} ${v(c[0] - (e[0] - b[0]) / 6)} ${v(c[1] - (e[1] - b[1]) / 6)} ${v(c[0])} ${v(c[1])}`
    }
    return d + "Z"
}

function rose(r, trait, fond) {              // rose des vents, centrée sur 0
    let s = `<g stroke="${trait}" stroke-width=".9" stroke-linejoin="round"><circle r="${r * .78}" fill="none"/><path fill="none" d="`
    for (let a = 0; a < 72; a++) {
        const x = Math.sin(a * Math.PI / 36), y = -Math.cos(a * Math.PI / 36)
        s += `M${(x * r * .65).toFixed(2)} ${(y * r * .65).toFixed(2)}L${(x * r * .75).toFixed(2)} ${(y * r * .75).toFixed(2)}`
    }
    s += '" stroke-width=".7"/>'
    for (const [tour, l, w] of [[45, .62, .13], [0, 1, .17]])
        for (let a = 0; a < 4; a++)
            s += `<g transform="rotate(${tour + a * 90})"><path d="M0 ${-r * l}L${r * w} ${-r * w}L0 0Z" fill="${fond}"/><path d="M0 ${-r * l}L${-r * w} ${-r * w}L0 0Z" fill="${trait}"/></g>`
    return s + "</g>"
}

// Bord gradué des cartes : 52 traits pleins et 52 vides, sur un rectangle aux coins ronds
function bordure(l, h, marge, coin, trait, fond) {
    const a = l - marge, b = h - marge, tour = 2 * (a - marge + b - marge) - 8 * coin + 4 * 1.6232 * coin, pas = tour / 104
    const d = `M${l / 2} ${marge}H${a - coin}Q${a} ${marge} ${a} ${marge + coin}V${b - coin}Q${a} ${b} ${a - coin} ${b}H${marge + coin}Q${marge} ${b} ${marge} ${b - coin}V${marge + coin}Q${marge} ${marge} ${marge + coin} ${marge}Z`
    return `<g fill="none"><path d="${d}" stroke="${trait}" stroke-width="5.6"/><path d="${d}" stroke="${fond}" stroke-width="4"/>`
        + `<path d="${d}" stroke="${trait}" stroke-width="4" stroke-dasharray="${pas.toFixed(3)} ${pas.toFixed(3)}" stroke-dashoffset="${(pas / 2).toFixed(3)}"/></g>`
}

function vague(x0, x1, y, a, l) {            // houle régulière, d'un bout à l'autre
    let d = `M${x0} ${y}`, s = 1
    for (let x = x0; x < x1 - 1; x += l) { const e = Math.min(l, x1 - x); d += `q${e / 2} ${-s * a * 2} ${e} 0`; s = -s }
    return d
}
