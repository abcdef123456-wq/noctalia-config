.pragma library
// Dessins du thème Forêt, en chemins SVG : bûches vues par le bout, mousse, écorce de bouleau (LanceurEverforest.qml,
// BanniereEverforest.qml). Le tirage au sort repart toujours du même nombre : les mêmes bûches à chaque ouverture.
// Chaque dessin est calculé une fois, puis gardé.

const TOUR = 2 * Math.PI
const gardes = {}
function garder(cle, f) { return gardes[cle] || (gardes[cle] = f()) }
function n1(v) { return v.toFixed(1) }
function alea(g) {
    return () => {
        g = g + 0x6D2B79F5 | 0
        let t = Math.imul(g ^ g >>> 15, 1 | g)
        t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t
        return ((t ^ t >>> 14) >>> 0) / 4294967296
    }
}
function serie(n, f) { return Array.from({ length: n }, (_, i) => f(i)) }
// Courbe fermée, lisse, par le milieu de chaque côté
function lisse(p) {
    const n = p.length, m = (a, b) => n1((a[0] + b[0]) / 2) + " " + n1((a[1] + b[1]) / 2)
    return "M" + m(p[n - 1], p[0]) + p.map((q, i) => "Q" + n1(q[0]) + " " + n1(q[1]) + " " + m(q, p[(i + 1) % n])).join("") + "Z"
}
// Ligne brisée fermée : bord déchiré
function brise(p) { return "M" + p.map(q => n1(q[0]) + " " + n1(q[1])).join("L") + "Z" }
// Petite irrégularité d’un rond, propre à chaque bûche
function onde(g) {
    const a = alea(g), k = [2, 3, 5, 7].map(n => [n, (a() - .5) * 2 / n, a() * TOUR])
    return t => k.reduce((s, x) => s + x[1] * Math.sin(x[0] * t + x[2]), 0)
}
function contour(x, y, r, o, amp, n) {
    return lisse(serie(n, i => { const t = i / n * TOUR, d = r + o(t) * amp; return [x + Math.cos(t) * d, y + Math.sin(t) * d] }))
}

// ── Une bûche de rayon r, centrée en (c, c) : écorce entaillée, bois, cernes serrés vers le bord, deux fentes de séchage ──
function buche(r, g, c) {
    return garder("buche" + [r, g, c], () => {
        const o = onde(g), a = alea(g * 7 + 3), ep = r * .086, rb = r - ep
        const pt = (t, d) => n1(c + Math.cos(t) * d) + " " + n1(c + Math.sin(t) * d)
        const d = { ecorce: lisse(serie(56, i => { const t = i / 56 * TOUR, x = r + o(t) * r * .012 - a() * ep * .24; return [c + Math.cos(t) * x, c + Math.sin(t) * x] })),
                    entailles: "", bois: contour(c, c, rb, o, r * .012, 40), cernes: "", gros: "", fentes: "" }
        for (let t = a(); t < 6.6; t += .07 + a() * a() * .62)
            d.entailles += "M" + pt(t, r + 1) + "L" + pt(t + (a() - .5) * .05, r - ep * (.35 + a() * .5))
        const x = (a() - .5) * .12 * r, y = (a() - .5) * .1 * r            // le cœur est un peu décentré
        for (let i = 1; i <= 9; i++) {
            const q = Math.pow(i / 9.7, .8)
            d[i % 3 ? "cernes" : "gros"] += contour(c + x * (1 - q), c + y * (1 - q), rb * q, o, r * .026 * q + .4, Math.max(12, Math.round(34 * q)))
        }
        for (const t of [[-2.5, -.62][g % 2], [2.62, .5, .62][g % 3]])
            d.fentes += "M" + pt(t - 1.1 / rb, rb) + "L" + pt(t + .04, rb * .76) + "L" + pt(t + 1.1 / rb, rb) + "Z"
        return d
    })
}

// ── Les petites bûches des creux : x, y, rayon. Places calculées une fois pour toutes (à chaque tour, le plus grand rond qui
// tient entre les grandes), dans un abri de 634 px ; clé : le nombre de grandes bûches ──
const CREUX = {
    3: [30,29,31, 561,29,31, 604,75,31, 48,89,31, 579,133,31, 27,146,29, 238,25,28, 396,25,28, 87,22,25, 614,19,22, 77,154,21,
        238,155,19.5, 396,155,19.5, 619,159,16, 517,13,15, 197,12,14.5, 279,12,14.5, 355,12,14.5, 437,12,14.5, 542,161,14,
        622,117,14, 125,11,13.5, 10,68,11.5, 78,58,11, 10,109,11, 561,72,11, 169,8,11, 305,8,11, 328,8,11, 463,8,11, 486,8,11,
        564,94,10, 74,122,10, 148,7,9, 105,166,8.5, 7,89,8.5, 211,167,8.5, 264,167,8.5, 369,167,8.5, 422,167,8.5, 238,62,7.5,
        396,62,7.5, 596,168,7, 629,45,7, 563,168,6.5, 629,138,6.5, 522,168,6.5, 57,126,6.5, 63,48,6.5, 60,5,6, 238,128,6,
        396,128,6, 54,169,5.5, 616,137,5.5, 576,170,5.5],
    5: [30,29,31, 93,29,31, 484,29,31, 547,29,31, 604,55,31, 128,81,31, 60,84,31, 514,84,31, 572,109,31, 95,136,31, 30,139,31,
        604,163,31, 54,197,31, 585,223,31, 30,255,31, 604,281,29.5, 154,26,29, 317,25,27, 524,140,25, 74,287,22.5, 147,134,20,
        555,290,19.5, 554,174,19.5, 238,290,19.5, 396,290,19.5, 482,137,16.5, 619,101,16, 14,74,15.5, 440,13,15, 196,12,14.5,
        621,12,14.5, 276,11,14, 357,11,14, 589,11,14, 12,297,13.5, 12,181,13, 12,213,13, 317,141,12.5, 40,298,12.5, 238,187,12,
        396,187,12, 624,202,12, 624,243,12, 561,259,11.5, 10,101,11, 69,237,11, 414,8,10.5, 222,8,10.5, 554,71,10.5, 382,8,10,
        625,127,10, 251,8,10, 90,177,9.5, 104,301,9.5, 483,111,9, 528,301,8.5, 211,302,8.5, 264,302,8.5, 369,302,8.5,
        422,302,8.5],
    7: [30,29,31, 563,29,31, 604,77,31, 48,89,31, 607,138,29, 238,25,27, 396,25,27, 25,142,26, 86,22,24.5, 615,18,21,
        159,290,19.5, 317,290,19.5, 475,290,19.5, 70,135,18.5, 569,111,16.5, 519,13,15, 13,296,14, 621,296,14, 197,11,14,
        278,11,14, 355,11,14, 436,11,14, 559,140,13.5, 123,11,13, 238,141,12.5, 396,141,12.5, 159,187,12, 317,187,12,
        475,187,12, 10,68,11.5, 624,175,11, 77,57,11, 9,106,11, 9,176,11, 493,8,10.5, 562,72,10.5, 303,8,10, 461,8,10,
        172,8,10, 330,8,10, 147,7,10, 132,302,8.5, 185,302,8.5, 290,302,8.5, 343,302,8.5, 448,302,8.5, 501,302,8.5, 628,45,8,
        238,61,7.5, 396,61,7.5, 6,87,7, 628,108,7, 6,275,7, 628,275,7, 33,303,6.5, 601,303,6.5, 159,263,6, 317,263,6,
        475,263,6, 92,148,6],
    4: [159,160,28, 317,160,28, 475,160,28, 19,153,21, 615,153,21, 159,290,19.5, 317,290,19.5, 475,290,19.5, 118,147,14.5,
        200,147,14.5, 276,147,14.5, 358,147,14.5, 434,147,14.5, 516,147,14.5, 13,296,14, 621,296,14, 53,145,12.5, 581,145,12.5,
        90,143,11, 226,143,11, 249,143,11, 384,143,11, 407,143,11, 542,143,11, 8,182,9, 626,182,9, 132,302,8.5, 185,302,8.5,
        290,302,8.5, 343,302,8.5, 448,302,8.5, 501,302,8.5, 159,197,7.5, 317,197,7.5, 475,197,7.5, 561,140,7.5, 6,275,7,
        628,275,7, 33,303,6.5, 601,303,6.5, 72,140,6.5, 159,263,6, 317,263,6, 475,263,6],
    // « Rien dans le tas de bois » : il en reste cinq, dans les coins
    0: [26,104,26, 72,109,21, 49,73,17, 604,101,29, 556,111,19]
}
// Une couche sur trois : elles tombent l’une après l’autre, chacune en un seul dessin
function creux(cle, couche) {
    return garder("creux" + [cle, couche], () => {
        const d = { ecorce: "", bois: "", cernes: "", fentes: "" }, l = CREUX[cle]
        for (let i = couche; i < l.length / 3; i += 3) {
            const x = l[3 * i], y = l[3 * i + 1], r = l[3 * i + 2], o = onde(i + 40), a = alea(i * 7 + 283), rb = r - Math.max(2, r * .1)
            const n = Math.max(16, Math.round(r * .62))
            d.ecorce += lisse(serie(n, k => [x + Math.cos(k / n * TOUR) * (r - a() * .5), y + Math.sin(k / n * TOUR) * (r - a() * .5)]))
            d.bois += contour(x, y, rb, o, r * .012, 24)
            const nb = Math.max(2, Math.round(r / 6.6)), u = (a() - .5) * .12 * r, v = (a() - .5) * .1 * r
            for (let k = 1; k <= nb; k++) {
                const q = Math.pow(k / (nb + .7), .8)
                d.cernes += contour(x + u * (1 - q), y + v * (1 - q), rb * q, o, r * .026 * q + .3, Math.max(12, Math.round(26 * q)))
            }
            if (r > 18) {
                const t = a() * TOUR, pt = (f, e) => n1(x + Math.cos(f) * e) + " " + n1(y + Math.sin(f) * e)
                d.fentes += "M" + pt(t - .8 / rb, rb) + "L" + pt(t + .04, rb * .3) + "L" + pt(t + .8 / rb, rb) + "Z"
            }
        }
        return d
    })
}

// ── Le dos moussu de la bûche choisie, tirée vers toi : centre (c, c + haut), rayon r, le dessus vu sur `haut` px ──
function dos(r, c, haut) {
    return garder("dos" + [r, c, haut], () => {
        const a = alea(7), y0 = c + haut
        const d = { flanc: `M${n1(c - r)} ${y0}V${c}A${r} ${r} 0 0 1 ${n1(c + r)} ${c}V${y0}Z`, veines: "", mousse: [], brins: "" }
        for (let q = 0; q < 13; q++) {
            const t = -2.75 + q * .2 + (a() - .5) * .08, y = y0 + Math.sin(t) * (r - 1.5)
            d.veines += `M${n1(c + Math.cos(t) * (r - 1.5))} ${n1(y)}V${n1(y - haut * (.55 + a() * .4))}`
        }
        const nappe = (large, h, ep, g) => {
            const al = alea(g), dessus = [], dessous = []
            for (let q = 0; q <= 26; q++) {
                const e = q / 26, t = -Math.PI / 2 + (e - .5) * large, b = Math.pow(Math.max(0, Math.sin(e * Math.PI)), .45)
                const x = c + Math.cos(t) * (r - 1), y = c + Math.sin(t) * (r - 1)
                dessus.push([x, y - h * b - (q % 2 ? 1.3 : -.7) * (.5 + al()) * b])
                dessous.unshift([x, y + (ep * (.45 + al() * .55) + (q % 2 ? 2.5 : 0)) * b])
            }
            return lisse(dessus.concat(dessous))
        }
        d.mousse = [nappe(1.86, 1.9, haut * .8, 4), nappe(1.62, 2.4, haut * .44, 5), nappe(1.3, 2.7, haut * .16, 6)]
        for (let q = 0; q < 26; q++) {
            const t = -Math.PI / 2 + (a() - .5) * 1.5
            d.brins += `M${n1(c + Math.cos(t) * r)} ${n1(c + Math.sin(t) * r + a() * haut * .5)}l${n1(a() * 1.6 - .8)} ${n1(-2 - a() * 2)}`
        }
        return d
    })
}

// Fuseau couché : une lenticelle de bouleau
function fuseau(x, y, l, h, p = .5) {
    const a = n1(x + l * .18), b = n1(x + l * .82), haut = n1(y - h * p * 1.3), dessous = n1(y + h * (1 - p) * 1.3)
    return `M${n1(x)} ${n1(y)}C${a} ${haut} ${b} ${haut} ${n1(x + l)} ${n1(y)}C${b} ${dessous} ${a} ${dessous} ${n1(x)} ${n1(y)}Z`
}
// Feuille d’écorce de l × h : bords à peine déchirés, voiles gris, lenticelles hors des zones écrites [x, y, l, h], déchirures.
// Pas gardée : elle suit les textes de chaque notification
function ecorce(l, h, libre) {
    const a = alea(12), dans = (x, y, w, e) => libre.some(z => x + w > z[0] - 5 && x < z[0] + z[2] + 5 && y + e > z[1] - 1 && y - e < z[1] + z[3])
    const bord = (y, s) => serie(27, i => [-3 + i * (l + 6) / 26, y + s * (a() * 1.5 + (i % 9 === 4 ? 1.4 : 0))])
    const d = { feuille: brise(bord(0, 1).concat(bord(h, -1).reverse())), voiles: "", grandes: "", petites: "", dechirures: "", levres: "" }
    for (let i = 0; i < 18; i++) { const w = 50 + a() * 140; d.voiles += fuseau(a() * l - w / 2, a() * h, w, 1.5 + a() * 3.4) }
    for (let i = 0, mis = 0; i < 700 && mis < 62; i++) {
        const gr = a() < .2, w = gr ? 19 + a() * 33 : 5 + a() * 13, e = gr ? 1.9 + a() * 1.9 : .9 + a() * 1.1
        const x = 18 + a() * (l - 36) - w / 2, y = 3 + a() * (h - 6)
        if (dans(x, y, w, e)) continue
        mis++
        d[gr ? "grandes" : "petites"] += fuseau(x, y, w, e)
    }
    for (const [x, y, w, e] of [[l - 78, h - 22, 42, 5.5], [34, h - 9, 48, 5]]) {
        if (dans(x, y, w, e)) continue
        d.dechirures += fuseau(x, y, w, e, .3)
        d.levres += `M${x} ${y}C${x + w * .18} ${y - e * .4} ${x + w * .82} ${y - e * .4} ${x + w} ${y}`
    }
    return d
}
// L’œil de bouleau qui porte l’icône, autour de (0, 0), et ses lenticelles de chaque côté
function oeil() {
    return garder("oeil", () => {
        const o = onde(21), tache = k => lisse(serie(22, i => { const f = i / 22 * 6.2832; return [Math.cos(f) * (20 + k) + o(f) * 1.4, Math.sin(f) * (19.4 + k) + o(f + 2) * 1.4] }))
        const cotes = [[-1, -6.5, 17, 3.2], [-1, .7, 22, 4.3], [-1, 8, 14, 2.9], [1, -5, 5, 2.4], [1, 3, 8, 3.2], [1, 9.4, 4, 2.1]]
        return { tache: tache(0), anneau: tache(-3.2), cotes: cotes.map(([c, y, l, e]) => fuseau(c < 0 ? -17 - l : 16, y, l + 6, e)).join("") }
    })
}
// Lenticelles d’un rouleau de l × h
function rouleau(graine, l, h) {
    return garder(`rouleau ${graine} ${l} ${h}`, () => {
        const a = alea(graine)
        return serie(7, i => { const w = 4 + a() * 8; return fuseau(2 + a() * (l - w - 4), 9 + (i + a() * .7) * (h - 11) / 7, w, 1.2) }).join("")
    })
}
