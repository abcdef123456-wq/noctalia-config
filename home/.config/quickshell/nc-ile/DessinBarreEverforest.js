.pragma library
.import "DessinEverforest.js" as Foret
// La barre du thème Forêt : des bûches couchées, vues de côté, en SVG. Chaque morceau fait 36 px de haut, la bûche de 4 à 32.
// c : les couleurs de PaletteEverforest.qml.

const HAUT = 4, BAS = 32, MILIEU = 18, RY = 14
function volume(c) {
    return `<linearGradient id="v" gradientUnits="userSpaceOnUse" x1="0" y1="${HAUT}" x2="0" y2="${BAS}"><stop stop-color="${c.dessus}"/><stop offset=".2" stop-color="${c.ecorce}"/>`
        + `<stop offset=".68" stop-color="${c.ecorce}"/><stop offset="1" stop-color="${c.dessous}"/></linearGradient>`
}
// Les sillons de l'écorce sur une longueur L, comptés une fois ; celui qui dépasse à droite revient à gauche : les longueurs se
// suivent sans couture. Au milieu, là où l'on écrit, ils sont à peine marqués
const L = 160
const SILLONS = (() => {
    const a = Foret.alea(5), liste = []
    for (const y of [6.4, 8.9, 12.6, 16.2, 19.8, 23.4, 26.9, 29.3]) {
        const bord = y < 10 || y > 26
        for (let x = 4 + a() * 22; x < L - 4; x += 5 + a() * (bord ? 9 : 40)) {
            const w = 9 + a() * 26
            liste.push([x, y + (a() - .5) * 1.2, w, bord ? .9 + a() * .7 : .7 + a() * .4, bord])
            x += w
        }
    }
    return liste
})()
function sillons(c, dx, de) {                // décalés de dx ; seulement ceux qui commencent après de
    const trace = bord => SILLONS.filter(s => s[4] === bord).map(([x, y, w, e]) => (x + dx > de ? Foret.fuseau(x + dx, y, w, e) : "")
        + (x + w > L && de < 0 ? Foret.fuseau(x + dx - L, y, w, e) : "")).join("")
    const d = trace(true), f = trace(false)
    return (d ? `<path d="${d}" fill="${c.sillon}" fill-opacity=".8"/>` : "") + (f ? `<path d="${f}" fill="${c.sillon}" fill-opacity=".26"/>` : "")
}
function troncon(c) {
    return volume(c) + `<path d="M0 ${HAUT}H${L}V${BAS}H0Z" fill="url(#v)"/>` + sillons(c, 0, -1)
        + `<path d="M0 ${HAUT + .5}H${L}M0 ${BAS - .5}H${L}" stroke="${c.sillon}" fill="none"/>`
}
// Le bout du fond, à gauche : arrondi, sans coupe ; ses sillons continuent dans la longueur qui suit
function fond(l, c) {
    return volume(c) + `<path d="M${l} ${HAUT}H7A6.5 ${RY} 0 0 0 7 ${BAS}H${l}Z" fill="url(#v)"/>` + sillons(c, l - L, 5)
        + `<path d="M${l} ${HAUT + .5}H7A6 ${RY - .5} 0 0 0 7 ${BAS - .5}H${l}" stroke="${c.sillon}" fill="none"/>`
}
// Le bout coupé, à droite, dans 16 px : le bois et ses cernes, dans son anneau d'écorce
function coupe(c) {
    const anneau = k => `<ellipse cx="${8 + .8 * (1 - k)}" cy="${MILIEU - .8 * (1 - k)}" rx="${5.3 * k}" ry="${12 * k}" fill="none" stroke="${c.cerne}" stroke-width=".9"/>`
    return `<ellipse cx="8" cy="${MILIEU}" rx="7" ry="${RY}" fill="${c.sillon}"/><ellipse cx="8" cy="${MILIEU}" rx="6.1" ry="${RY - 1}" fill="${c.dessus}"/>`
        + `<ellipse cx="8" cy="${MILIEU}" rx="5.3" ry="12" fill="${c.coupe}"/>` + anneau(.78) + anneau(.54) + anneau(.28)
}
// Un coussin de mousse sur le dos de la bûche, long de l
function mousse(l, c) {
    const nappe = (de, a, h, ep, graine, teinte) => {
        const al = Foret.alea(graine), dessus = [], dessous = [], n = Math.round((a - de) / 3.6)
        for (let i = 0; i <= n; i++) {
            const e = i / n, b = Math.pow(Math.max(0, Math.sin(e * Math.PI)), .5), x = de + (a - de) * e
            dessus.push([x, HAUT + 1.2 - (h * (.55 + al() * .6) + (i % 2 ? .5 : 0)) * b])
            dessous.unshift([x, HAUT + 1.2 + (ep * (.4 + al() * .7) + (i % 3 ? 0 : 1.3)) * b])
        }
        return `<path d="${Foret.lisse(dessus.concat(dessous))}" fill="${teinte}"/>`
    }
    return nappe(1, l - 1, 2.2, 4.6, 4, c.mousse1) + nappe(4, l * .72, 2.8, 2.9, 5, c.mousse2) + nappe(9, l * .5, 3, 1.1, 6, c.mousse)
}
