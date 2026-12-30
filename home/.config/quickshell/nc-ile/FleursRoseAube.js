// Rosiers du thème Rose aube, en SVG : une image par touffe, dessinée une fois ; à l'écran elles ne font que glisser.
// t : rose, rosePale, coeur, feuille, sombre, noir, eau (couleurs tirées de la palette en cours par PaletteRoseAube.qml)
.pragma library

function rvb(c) { const h = String(c).slice(-6); return [0, 2, 4].map(i => parseInt(h.slice(i, i + 2), 16)) }
function mel(a, part, b) { const x = rvb(a), y = rvb(b); return "#" + x.map((v, i) => Math.round(v * part + y[i] * (1 - part)).toString(16).padStart(2, "0")).join("") }     // part de a dans b
function n(v) { return +v.toFixed(2) }

// Trois rangs de pétales, du bord au cœur ; le trait garde une épaisseur qui se voit sur une petite rose
function rose(x, y, r, tourne, couleur, t) {
    const pale = mel(couleur, .42, "#ffffff"), trait = mel(couleur, .72, t.noir)
    let s = `<g transform="translate(${n(x)} ${n(y)}) rotate(${tourne}) scale(${n(r / 20)})" stroke="${trait}" stroke-opacity=".42" stroke-width="${n(10 / r)}">`
    for (const [nombre, loin, rayon, teinte, depart] of [[5, 10.6, 10.2, pale, 0], [5, 5.6, 7.4, mel(couleur, .7, pale), 10], [3, 2, 3.8, mel(trait, .4, couleur), 20]])
        for (let i = 0; i < nombre; i++)
            s += `<ellipse transform="rotate(${n(depart + i * 360 / nombre)}) translate(${loin} 0)" rx="${n(rayon * .86)}" ry="${rayon}" fill="${teinte}"/>`
    return s + "</g>"
}
// Feuille de rosier : bord en dents, moitié à l'ombre, nervures claires, parfois une goutte de rosée
function feuille(x, y, long, angle, couleur, goutte, t) {
    const large = long * .29, haut = [], v = u => large * Math.sin(Math.PI * Math.pow(u, .78)) * 1.02
    for (let i = 0; i <= 6; i++) {
        haut.push([i / 6 * long, -v(i / 6)])
        if (i < 6) haut.push([(i + .72) / 6 * long, -v((i + .72) / 6) - long * .025])
    }
    const tour = haut.concat(haut.map(([a, b]) => [a, -b]).reverse()).map(q => n(q[0]) + " " + n(q[1])).join("L")
    const nervures = [[.24, .38, .62], [.46, .6, .6]].map(([a, b, c]) => `M${n(long * a)} 0L${n(long * b)} ${n(-large * c)}M${n(long * a)} 0L${n(long * b)} ${n(large * c)}`).join("")
    return `<g transform="translate(${n(x)} ${n(y)}) rotate(${angle})"><path d="M${tour}Z" fill="${couleur}" stroke="${couleur}" stroke-linejoin="round"/>`
        + `<path d="M0 0H${n(long)}L${n(long * .6)} ${n(large * .9)}Q${n(long * .3)} ${n(large * 1.15)} 0 0Z" fill="${mel(couleur, .78, t.noir)}" opacity=".5"/>`
        + `<path d="M0 0H${n(long * .9)}${nervures}" stroke="${mel(couleur, .6, "#ffffff")}" stroke-width=".7" fill="none"/>`
        + (goutte ? `<circle cx="${n(long * .58)}" cy="${n(-large * .3)}" r="${n(long * .07)}" fill="#fff" opacity=".85"/><circle cx="${n(long * .59)}" cy="${n(-large * .27)}" r="${n(long * .042)}" fill="${t.eau}"/>` : "") + "</g>"
}
// plantes : ["f", x, y, longueur, angle, "feuille" | "sombre", goutte] ou ["r", x, y, rayon, tour, "rose" | "rosePale" | "coeur"]
function touffe(l, h, plantes, t) {
    return "data:image/svg+xml," + (`<svg xmlns="http://www.w3.org/2000/svg" width="${4 * l}" height="${4 * h}" viewBox="0 0 ${l} ${h}">`
        + plantes.map(p => p[0] === "f" ? feuille(p[1], p[2], p[3], p[4], t[p[5]], p[6], t) : rose(p[1], p[2], p[3], p[4], t[p[5]], t)).join("") + "</svg>").replace(/#/g, "%23")
}
