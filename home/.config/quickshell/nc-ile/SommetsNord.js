// Les dessins à facettes du thème Nord : sommets, crêtes et plaques de glace, en balises SVG. Couleurs : « #rrggbb ».
.pragma library

function hexa(c) { const s = String(c); return s.length === 9 ? "#" + s.slice(3) : s }
function rvb(c) { return [1, 3, 5].map(i => parseInt(hexa(c).substr(i, 2), 16)) }
function melange(a, b, part) {                          // part : celle de a
    const x = rvb(a), y = rvb(b)
    return "#" + x.map((v, i) => Math.round(v * part + y[i] * (1 - part)).toString(16).padStart(2, "0")).join("")
}
function hasard(graine) {                               // toujours le même tirage pour une même graine
    return () => {
        graine = (graine + 0x6D2B79F5) | 0
        let t = Math.imul(graine ^ graine >>> 15, 1 | graine)
        t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t
        return ((t ^ t >>> 14) >>> 0) / 4294967296
    }
}
function ligne(points) { return "M" + points.map(p => p[0].toFixed(1) + " " + p[1].toFixed(1)).join("L") }

// Crête gauche, arête du milieu, crête droite : parts de largeur et de hauteur, du sommet au pied
const SOMMETS = [
    { g: [[.07, .09], [.13, .13], [.24, .30], [.31, .34], [.45, .53], [.56, .60], [.75, .82], [1, 1]], m: [[.03, .10], [-.06, .22], [.05, .36], [-.08, .52], [.06, .70], [-.05, .86], [.02, 1]],
      d: [[.06, .12], [.16, .20], [.22, .33], [.36, .44], [.44, .58], [.62, .70], [.72, .84], [1, 1]], neige: .46 },
    { g: [[.10, .05], [.20, .16], [.27, .18], [.42, .42], [.58, .52], [.72, .74], [1, 1]], m: [[.05, .14], [.14, .30], [.02, .46], [.12, .64], [-.02, .82], [.05, 1]],
      d: [[.12, .03], [.20, .10], [.30, .30], [.45, .38], [.60, .62], [.78, .76], [1, 1]], neige: .40 },
    { g: [[.05, .10], [.14, .22], [.20, .24], [.33, .46], [.50, .58], [.64, .78], [.82, .86], [1, 1]], m: [[-.03, .14], [.07, .28], [-.05, .44], [.08, .60], [-.04, .80], [.03, 1]],
      d: [[.09, .08], [.17, .24], [.28, .30], [.38, .50], [.56, .60], [.70, .80], [1, 1]], neige: .50 },
    { g: [[.12, .12], [.22, .17], [.36, .40], [.52, .48], [.70, .72], [1, 1]], m: [[.02, .16], [.12, .34], [.0, .50], [.10, .72], [.0, 1]],
      d: [[.06, .14], [.18, .22], [.26, .40], [.44, .50], [.60, .72], [.80, .82], [1, 1]], neige: .42 },
    { g: [[.08, .07], [.15, .20], [.29, .28], [.38, .48], [.55, .56], [.68, .76], [1, 1]], m: [[.04, .12], [-.07, .26], [.06, .42], [-.05, .58], [.05, .78], [-.03, 1]],
      d: [[.10, .10], [.20, .14], [.30, .36], [.46, .44], [.55, .62], [.76, .74], [1, 1]], neige: .48 }]

// Un sommet : pied en (x, base), hauteur h, versants de largeur lg et ld. teintes : neige et roche, [versant éclairé, versant à l'ombre]
function sommet(n, x, base, h, lg, ld, teintes, graine) {
    const S = SOMMETS[n], tirage = hasard(graine), cime = [0, 0]
    const point = p => [x + p[0] * (p[0] < 0 ? lg : ld), base - h * (1 - p[1])]
    const g = [cime].concat(S.g.map(p => [-p[0], p[1]])), d = [cime].concat(S.d), m = [cime].concat(S.m)
    const mi = (a, b) => {                              // entre l'arête et la crête : deux rangs de facettes par versant
        const o = [cime]
        for (let i = 1; i < b.length; i++) {
            const v = (b[i][1] + b[i - 1][1]) / 2, j = a.findIndex(p => p[1] >= v), p = a[Math.max(1, j)], q = a[Math.max(0, j - 1)]
            const u = q[0] + (p[0] - q[0]) * (v - q[1]) / ((p[1] - q[1]) || 1)
            o.push([(b[i][0] + u) / 2 + (tirage() - .5) * .05, v + (tirage() - .5) * .04])
        }
        o.push([(a[a.length - 1][0] + b[b.length - 1][0]) / 2, 1])
        return o
    }
    let s = ""
    const facettes = (a, b, cote, dehors) => {
        let i = 0, j = 0
        while (i < a.length - 1 || j < b.length - 1) {
            let t
            if (j >= b.length - 1 || (i < a.length - 1 && a[i + 1][1] <= b[j + 1][1])) { t = [a[i], a[i + 1], b[j]]; i++ }
            else { t = [a[i], b[j + 1], b[j]]; j++ }
            const v = (t[0][1] + t[1][1] + t[2][1]) / 3, enneige = v < S.neige - .1 + (dehors ? -.05 : .07) + (tirage() - .5) * .1, k = tirage()
            const c = enneige ? melange(teintes.neige[cote], teintes.neige2[cote], .45 + k * .55) : melange(teintes.roche[cote], teintes.roche2[cote], k)
            s += `<path d="${ligne(t.map(point))}Z" fill="${c}" stroke="${c}" stroke-width=".6" stroke-linejoin="round"/>`
        }
    }
    const mg = mi(g, m), md = mi(d, m)
    facettes(mg, g, 0, true); facettes(m, mg, 0, false); facettes(m, md, 1, false); facettes(md, d, 1, true)
    return s + `<path d="${ligne(g.map(point).reverse().concat(d.slice(1).map(point)))}" fill="none" stroke="${teintes.bord}" stroke-width=".9" stroke-linejoin="round"/>`
}

// Dans l'ombre, puis au soleil. c : neige, ombre, roche, givre, accent
function eteint(c) {
    const m = melange, n = c.givre, o = c.ombre
    return { neige: [m(n, o, .66), m(n, o, .36)], neige2: [m(n, o, .52), m(n, o, .28)], roche: [m(c.roche, o, .95), m(c.roche, o, .42)], roche2: [m(c.roche, o, .68), m(c.roche, o, .18)], bord: m(n, o, .5) }
}
function eclaire(c) {
    const m = melange, a = c.accent, o = c.ombre
    return { neige: ["#ffffff", m(c.neige, a, .42)], neige2: [m(c.neige, a, .86), m(c.neige, a, .22)], roche: [m(a, o, .92), m(a, o, .42)], roche2: [m(a, o, .70), m(a, o, .26)], bord: m(c.neige, a, .7) }
}
function uni(couleur, bord) {
    const d = [couleur, couleur]
    return { neige: d, neige2: d, roche: d, roche2: d, bord: bord }
}

// Une plaque de glace vue d'un peu haut : dessus clair, tranche sous les bords qui regardent vers le bas
function plaque(points, epaisseur, dessus, accent, ombre, graine) {
    const tirage = hasard(graine)
    let s = ""
    points.forEach((p, i) => {
        const q = points[(i + 1) % points.length]
        if (q[0] >= p[0] - .5) return
        const pente = (q[1] - p[1]) / (p[0] - q[0]), c = melange(accent, ombre, Math.max(.34, Math.min(.95, .68 + pente * .45 + (tirage() - .5) * .14)))
        s += `<path d="${ligne([p, q, [q[0], q[1] + epaisseur], [p[0], p[1] + epaisseur]])}Z" fill="${c}" stroke="${c}" stroke-width=".6"/>`
    })
    return s + `<path d="${ligne(points)}Z" fill="${dessus}"/>`
}

// Le cadre de la pilule (IleNord.qml) : la petite crête en haut à gauche, les coins cassés
function cadre(l, h, biseau) {
    const x = l - .5, y = h - .5, b = biseau
    return ligne([[.5, b + 3], [b + .5, 3.5], [b * 1.65, 6.5], [b * 2.85, .5], [b * 4.25, 5.5], [b * 5.2, 3.5], [x - b, 3.5], [x, b + 3], [x, y - b * .65], [x - b, y], [b + .5, y], [.5, y - b * .65]]) + "Z"
}
// La même sans crête, pour les petites pastilles de la barre
function dalle(l, h, biseau) {
    const x = l - .5, y = h - .5, b = biseau
    return ligne([[.5, b + 3], [b + .5, 3.5], [x - b, 3.5], [x, b + 3], [x, y - b * .65], [x - b, y], [b + .5, y], [.5, y - b * .65]]) + "Z"
}
