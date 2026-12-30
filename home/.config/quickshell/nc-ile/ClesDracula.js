// Dessins du thème Dracula, en SVG : les vieilles clés du château (anneau ouvragé, collier, tige, panneton) et leurs serrures.
.pragma library

function rond(x, y, r) { return `M${x - r} ${y}a${r} ${r} 0 1 0 ${2 * r} 0a${r} ${r} 0 1 0 ${-2 * r} 0Z` }
function polaire(angle, r) { return [Math.cos(angle * Math.PI / 180) * r, Math.sin(angle * Math.PI / 180) * r] }
// Contour d'un anneau : des lobes gothiques (trèfle, quatre-feuilles, cinq, six, huit)
function lobes(n, r, distance, depart) {
    let d = ""
    for (let i = 0; i < n; i++) { const [x, y] = polaire(depart + i * 360 / n, distance); d += rond(x, y, r) }
    return d
}
const LOSANGE = "M-31 0C-22 -5 -16 -10 -14 -15C-10 -19 -5 -23 0 -31C5 -23 10 -19 14 -15C16 -10 22 -5 31 0C22 5 16 10 14 15C10 19 5 23 0 31C-5 23 -10 19 -14 15C-16 10 -22 5 -31 0Z"
const ANNEAUX = [lobes(4, 12.5, 17.5, 45), lobes(3, 16, 14.8, 180), lobes(6, 9.5, 20.5, 30), LOSANGE, lobes(8, 7.6, 22.5, 22.5)]
const JOURS = [[4, 3.6, 23.5, 45], [3, 4.6, 23.6, 180], [6, 2.8, 24, 30], [4, 2.5, 23.4, 0], [8, 2.3, 24.6, 22.5]]      // nombre, rayon, distance, départ
const PANNETONS = ["M0 0H36V24H27V15H21V24H12V11H6V24H0Z", "M0 0H34V11H25V17H34V25H0V17H9V11H0Z", "M0 0H36V25H24V9H18V25H0V17H8V11H0Z",
    "M0 0H34V25H28V14H22V25H12V14H6V25H0Z", "M0 0H36V10H28V16H36V25H20V12H14V25H0Z"]
const MODELES = ANNEAUX.length

// Une clé couchée, le centre de l'anneau à l'origine, la pointe à droite
function cle(k, metal, longueur) {
    const bord = `stroke="${metal.bord}" stroke-width="1.4"`, court = k === 1 || k === 3, [n, r, distance, depart] = JOURS[k]
    let s = `<rect x="22" y="-4" width="${longueur - 22}" height="8" rx="4" fill="${metal.corps}" ${bord}/>
        <g transform="translate(${longueur - 60} 3.4)"><path d="${PANNETONS[k]}" fill="${metal.corps}" ${bord} stroke-linejoin="round"/><rect x=".8" y="-3" width="${court ? 32.4 : 34.4}" height="6" fill="${metal.corps}"/>
        <path d="M2.4 5V${k === 0 || k === 3 ? 21 : 10}" stroke="${metal.clair}" stroke-width="1.3" stroke-linecap="round" opacity=".7"/></g>
        <rect x="54" y="-2.8" width="${longueur - 60}" height="2" rx="1" fill="${metal.clair}"/><rect x="${longueur - 15}" y="-6.5" width="6" height="13" rx="2.5" fill="${metal.corps}" ${bord}/>
        <rect x="31" y="-9" width="7" height="18" rx="3" fill="${metal.corps}" ${bord}/><rect x="40" y="-6.5" width="5" height="13" rx="2.2" fill="${metal.creux}" ${bord}/>
        <rect x="47" y="-8" width="6" height="16" rx="2.8" fill="${metal.corps}" ${bord}/><path d="M33.4 -6.5V-1M49.4 -5.6V-1" stroke="${metal.clair}" stroke-width="1.5" stroke-linecap="round"/>
        <path d="${ANNEAUX[k]}" fill="${metal.bord}" stroke="${metal.bord}" stroke-width="2.8"/><path d="${ANNEAUX[k]}" fill="${metal.corps}"/>
        <g transform="translate(.6 1.4) scale(.94)"><path d="${ANNEAUX[k]}" fill="${metal.creux}"/></g>`
    for (let i = 0; i < n; i++) {
        const [x, y] = polaire(depart + i * 360 / n, distance)
        s += `<circle cx="${x}" cy="${y}" r="${r}" fill="${metal.vide}" stroke="${metal.bord}" stroke-width="1"/><path d="M${x - r} ${y + .4}A${r} ${r} 0 0 0 ${x + r} ${y + .4}" fill="none" stroke="${metal.clair}" stroke-width=".9" opacity=".7"/>`
    }
    return s + `<circle r="18" fill="${metal.corps}" stroke="${metal.bord}" stroke-width="1.2"/><circle r="14.8" fill="${metal.vide}" stroke="${metal.bord}" stroke-width="1.2"/>
        <path d="M-12.6 -10.6A16.4 16.4 0 0 1 12.6 -10.6" fill="none" stroke="${metal.clair}" stroke-width="1.6" stroke-linecap="round"/>`
}

// L'entrée de serrure : un écusson en ogive, centré sur l'origine
const ECUSSON = "M0 -29C7 -24 17 -21 17 -10V12C17 21 8 24 0 30C-8 24 -17 21 -17 12V-10C-17 -21 -7 -24 0 -29Z"
const TROU = "M-3.2 .5A6.2 6.2 0 1 1 3.2 .5L5.6 13H-5.6Z"
function serrure(c) {
    return `<path d="${ECUSSON}" fill="${c.fond}" stroke="${c.bord}" stroke-width="1.4"/><path d="${ECUSSON}" transform="scale(.84)" fill="none" stroke="${c.filet}" stroke-width="1"/>
        <path d="${TROU}" fill="${c.trou}"/><circle cy="-20" r="1.7" fill="${c.clou}"/><circle cy="21" r="1.7" fill="${c.clou}"/>`
}
function halo(couleur) {
    return `<defs><radialGradient id="h"><stop stop-color="${couleur}" stop-opacity=".55"/><stop offset=".45" stop-color="${couleur}" stop-opacity=".17"/><stop offset="1" stop-color="${couleur}" stop-opacity="0"/></radialGradient></defs>
        <ellipse rx="88" ry="62" fill="url(#h)"/>`
}
// Étiquette à bouts en accolade
function cartel(l, h, bout) {
    const m = h / 2
    return `M${bout} 0H${l - bout}Q${l - .77 * bout} ${m - .16 * h} ${l} ${m}Q${l - .77 * bout} ${m + .16 * h} ${l - bout} ${h}H${bout}Q${.77 * bout} ${m + .16 * h} 0 ${m}Q${.77 * bout} ${m - .16 * h} ${bout} 0Z`
}

// Cachet de cire de 35 de rayon environ : bord irrégulier, creux du cachet ; fond, dessus, reflet, creux, ombre portée
const BORD = [31.4, 34.1, 30.6, 33.2, 30.9, 34.4, 31.8, 30.2, 33.6, 31.1, 34.0, 32.4, 30.3, 33.8, 31.5, 34.5, 30.8, 32.9, 30.4, 33.9, 31.7, 32.6]
function sceau(fond, dessus, reflet, creux, ombre) {
    const pts = BORD.map((r, i) => polaire(i * 360 / BORD.length, r)), milieu = (a, b) => `${(a[0] + b[0]) / 2} ${(a[1] + b[1]) / 2}`
    const d = `M${milieu(pts[pts.length - 1], pts[0])}` + pts.map((q, i) => `Q${q[0]} ${q[1]} ${milieu(q, pts[(i + 1) % pts.length])}`).join("")
    return `<path d="${d}" transform="translate(0 3)" fill="${ombre}" fill-opacity=".45"/><path d="${d}" fill="${fond}"/><path d="${d}" transform="translate(-.6 -1.2) scale(.955)" fill="${dessus}"/>
        <path d="M-25 -12A28 28 0 0 1 9 -27" fill="none" stroke="${reflet}" stroke-width="2.4" stroke-linecap="round" stroke-opacity=".85"/><circle r="22" fill="${creux}"/>
        <path d="M-22 0A22 22 0 0 1 22 0" fill="none" stroke="${fond}" stroke-width="1.8"/><path d="M-22 0A22 22 0 0 0 22 0" fill="none" stroke="${reflet}" stroke-width="1.5" stroke-opacity=".8"/>`
}
