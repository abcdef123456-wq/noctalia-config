.pragma library
// Les boutons d'une notification, rangés sur toute la largeur : une rangée s'ils y tiennent, sinon deux ou plus.
// largeurs : la plus petite de chacun ; rend leur place [{ x, rang, largeur }], égales dans une rangée quand c'est possible.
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
