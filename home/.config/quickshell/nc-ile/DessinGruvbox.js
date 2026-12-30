.pragma library
// Dessins du thème Gruvbox, en chemins SVG (LanceurGruvbox.qml, BanniereGruvbox.qml). Chacun est calculé une fois.

const gardes = {}
function garder(cle, f) { return gardes[cle] || (gardes[cle] = f()) }
function serie(n, f) { return Array.from({ length: n }, (_, i) => f(i)) }
function n1(v) { return v.toFixed(1) }

// Fil du bois d’une joue de l × h
function fil(l, h, g) {
    return garder("fil" + [l, h, g], () => serie(Math.floor(l / 3.4), i => {
        const x = 2 + i * 3.4
        return `M${n1(x)} 1C${n1(x + Math.sin(g + i) * 2.4)} ${n1(h * .28)} ${n1(x - Math.cos(g + i * 2) * 2.4)} ${n1(h * .64)} ${n1(x + Math.sin(g * 2 + i) * 1.6)} ${h - 1}`
    }).join(""))
}
// Métal brossé : une ligne sur deux, tous les 3 px
function brosse(l, h, reste) { return garder("brosse" + [l, h, reste], () => serie(Math.floor(h / 6), i => `M0 ${i * 6 + 1.5 + 3 * reste}H${l}`).join("")) }
// Cadran : grands traits aux stations, moyens au milieu, petits entre eux ; pas : écart entre deux stations
function graduations(pas, n, grands) {
    return garder("grad" + [pas, n, grands], () => serie(n * 20, i => grands === (i % 20 === 0) ? `M${n1(i * pas / 20)} 0V${i % 20 === 0 ? -14 : i % 10 === 0 ? -9 : -5}` : "").join(""))
}
// Crans du gros bouton, entre deux rayons
function crans(r1, r2, n) {
    return garder("crans" + [r1, r2, n], () => serie(n, i => {
        const a = i / n * 2 * Math.PI, c = Math.cos(a), s = Math.sin(a)
        return `M${n1(c * r1)} ${n1(s * r1)}L${n1(c * r2)} ${n1(s * r2)}`
    }).join(""))
}
function rond(r) { return `M${-r} 0a${r} ${r} 0 0 1 ${2 * r} 0a${r} ${r} 0 0 1 ${-2 * r} 0Z` }
// Grille du haut-parleur : des trous ronds de rayon r tous les pas, dans l × h, sauf autour du rond de l’icône (rayon vide)
function trous(l, h, pas, r, vide) {
    return garder("trous" + [l, h, pas, r, vide], () => {
        const nx = Math.floor((l - 2 * r) / pas), ny = Math.floor((h - 2 * r) / pas)
        return serie((nx + 1) * (ny + 1), i => {
            const x = l / 2 + (i % (nx + 1) - nx / 2) * pas, y = h / 2 + (Math.floor(i / (nx + 1)) - ny / 2) * pas
            return Math.hypot(x - l / 2, y - h / 2) < vide ? "" : `M${n1(x - r)} ${n1(y)}a${r} ${r} 0 0 1 ${2 * r} 0a${r} ${r} 0 0 1 ${-2 * r} 0Z`
        }).join("")
    })
}
