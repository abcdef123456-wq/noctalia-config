.pragma library
// Les boutons d'une notification, rangés sur toute la largeur : une rangée s'ils y tiennent, sinon deux ou plus.
// largeurs : la plus petite de chacun ; rend leur place [{ x, rang, largeur }], égales dans une rangée quand c'est possible.
// À la première des tailles [police, marge, écart] qui les met tous sur une rangée ; aucune : la première, sur plusieurs rangées.
// larges : la largeur de chaque texte pour une police de 1 px.
function serrer(larges, tailles, dispo) {
    const mini = t => larges.map(l => Math.ceil(l * t[0]) + t[1])
    const t = tailles.find(t => mini(t).reduce((s, l) => s + l + t[2], -t[2]) <= dispo) ?? tailles[0]
    return { police: t[0], places: ranger(mini(t), dispo, t[2]) }
}
function ranger(largeurs, dispo, ecart) {
    const rangees = [[]], places = []
    let reste = dispo
    largeurs.forEach((l, i) => {
        l = Math.min(l, dispo)
        if (rangees[rangees.length - 1].length > 0 && l > reste) { rangees.push([]); reste = dispo }
        rangees[rangees.length - 1].push({ i: i, l: l })
        reste -= l + ecart
    })
    rangees.forEach((rangee, rang) => {
        const libre = dispo - ecart * (rangee.length - 1), egale = libre / rangee.length
        const memes = rangee.every(b => b.l <= egale)
        const enPlus = (libre - rangee.reduce((s, b) => s + b.l, 0)) / rangee.length
        let x = 0
        for (const b of rangee) {
            const largeur = memes ? egale : b.l + enPlus
            places[b.i] = { x: x, rang: rang, largeur: largeur }
            x += largeur + ecart
        }
    })
    return places
}
