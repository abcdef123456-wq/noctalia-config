// Pièces du thème Rétro terminal : les encres du tube et du papier, et le code des cartes perforées.
.pragma library
.import "ImageSvg.js" as Svg

// Le tube est toujours sombre et le papier toujours clair, quelle que soit la palette en cours
function encres(p) {
    const papier = String(p.papier), encre = String(p.encre), accent = String(p.accent)
    const sombre = Svg.clarte(papier) < Svg.clarte(encre)
    const nuit = sombre ? papier : Svg.mel(encre, .86, accent), jour = sombre ? encre : papier
    const phosphore = Svg.lisible(accent, nuit, jour, 5)
    const pale = Svg.mel(Svg.mel(Svg.mel(jour, .45, "#ffffff"), .92, accent), .84, nuit), bande = Svg.mel(phosphore, .3, pale)
    const feuille = Svg.mel(Svg.mel(Svg.mel(jour, .3, "#ffffff"), .93, nuit), .97, accent)
    return {
        nuit, pale, bande, phosphore, jour, feuille, raie: Svg.mel(accent, .22, feuille), plastique: Svg.mel(pale, .66, nuit),
        coque: String(p.fondDoux), filet: String(p.filet), rouge: Svg.lisible(p.danger, nuit, jour, 4.6),
        encre: Svg.mel(nuit, .94, pale), encre2: Svg.mel(nuit, .82, bande), trou: Svg.mel(nuit, .8, "#000000"),
        tape: Svg.lisible(accent, bande, nuit, 4.6), alerte: Svg.lisible(p.danger, bande, nuit, 4.6)
    }
}

// Code Hollerith : les trous d'une lettre parmi les douze lignes d'une carte (12, 11, 0 à 9) ; un accent se perce sans son accent
function trous(lettre) {
    const n = lettre.normalize("NFD").toUpperCase().charCodeAt(0)
    return n >= 48 && n <= 57 ? [n - 46] : n >= 65 && n <= 73 ? [0, n - 62] : n >= 74 && n <= 82 ? [1, n - 71] : n >= 83 && n <= 90 ? [2, n - 79] : []
}
