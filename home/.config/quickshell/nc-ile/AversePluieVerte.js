.pragma library
// Pluie verte : où s'arrête chaque filet. La pluie tombe sur les mots et suit la forme de leurs lettres.
// Haut des lettres de JetBrains Mono, de « ! » à « ſ » : huit relevés par lettre, en 64es de la taille (0-9 A-Z a-z) ;
// « - » : le filet longerait un trait de la lettre, il n'est pas dessiné. Lettre absente : la hauteur d'une majuscule.
var HAUTS = "--llll--llllllll-Ycl--l--fkllkgeilli-cjl-eklli-N--llll---e-joqrrrrqoj-e-QU-ee-UQOO-aa-OO-0-999---OOOOOO---6AA6--0----prregkllkgedeill-66" +
    "egkllkfe-llllll-KOWell-Rlllllll-IQZhl--Illllllll-gkllkf-agkllkga--XaaW---WXaaW--PPSUXZbcWWWWWWWWcbZWUSPPllllki-ecgkllkie---ll---llllljf-" +
    "dfkllkgfllllkjecllllllllllllllllefkllkgell---lllllllllllEE65-lllll---hlllll-6666lll--llllllc--lldfkllkfdlllllkhdegkllkgelllllkga-gkllkfd" +
    "llllllllll----llll----lllh-ll-gl-lh--hlllle--ellllllllll-rrrrrr-rrp----0-rrrrrr-P-cllb-O00000000-oooih---VZaaZUSll--aZUSSUYaaZVTTVZa-lll" +
    "SUYaaYUSUU-jllllTVZaZTZZll--aZUS-Z-no-66ZZZ-non-lll-PXZZllll-666ZZZaWaZVZZTZaZUSSUYaaYUSZZTZaZUSTVZaZTZZZZZYaZWPUWZaaZVTZZZjZZZZZZ----ZZ" +
    "ZZT--TZZZY-ZZ-XZZZYQQYZZZZU--TZZZZZZZZZ-QQ--prrr--rrrr--rrrp--QQNSTSOLTTllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllll" +
    "llllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllll" +
    "llllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllll--ZZZZ--SUYaaZVTfgkllkg-ceZbbZeclle--ell--rrrr--fhklllhgnnonnonm" +
    "dhkllkhd-jbllik-JPVXOUXXQQQQQQQQlllllllldhkllkhdmmmmmmm--ijllih-OO-aa-OO-nprrpo-Y-rrrr-Y--hiooo-ZZ---ZZZdiklllll--ORRN---0-2000--norr-TT" +
    "-jhllgj-XXUOXVPJ-kl-Vcjl-kl-Vcjl-lll-cjl95D-aY-0--zys------syz----vzzu----yyvy----z--z----yzzy----lllllldfkllkgfl-zztllllllryz-llluzzvql" +
    "l-z--z--l-zysllllllsyz-lr-vzzu-ry-z--z-x-lllkjecl-yyvy-ld-zyskfddfksyz-d--vzzu--d-yyvy-d--z--z--WVWRRWVW-fkllkmml-zys-llll-syz-ll-vzzu-l" +
    "--z--z-lll-syz-lllbbbbYUdfkllkg---ooi-US-VZhno-S--kookf---noko-S--o--o----nrro-S-ZaYYaZSSUYaaZVTS-ooiYUSSUYioo-S--kook----o--o----ooj-66" +
    "-ZZgmo-6--joolg---om-om---llik--Z-noko-SS-ooi-USSUYioo-S--kook--S-ooko-S--o--o--OO-dd-OO-UYaaYccZ-ooi-ZZZZ-ioo-ZZ-kook-Z--o--o--ZZ-ioo-Z" +
    "ll--aZUS--o--o----xxxx----mmmm-S--zuuz----ojjo-S---ll----VZaaZU-dfksyz-fSUYhno-T--uzzvq-S-kookg-df-yy-gfSU-no-VT--zwwzz-S-omloo---zwwz--" +
    "SXaa-lll-lllkjecOR-ffllfl-xxxx-lS-mmmm-Sl-zuuz-lS-ojjo-Sll-yy-llSU-nn-USllllllllSUYaaYURl-zxwzz---ommo----vzzu---fkook-Ze-zuuz-eT-ojjo-Z" +
    "ef-yy-geTV-nn-ZZefkllkgeTV-muu-Zl-vzzu-lwzzv-ZUSdldddlldflfff-ROu-yyvy-l--nolo--x-xxxx-l--mmmm--z-zuuz-z--okjo--llllllll-Z-no-66ll-yy-ll" +
    "-ZZZZ-66llllllllllllllllEE--vzzuZZ-kookfll---hlllll-PXZZZZZ-PWZ-sswz-666llqxz-66lll-6666llll-666lll--l-6llll-bl-lll--RSQllll--QSL-l-Y-66" +
    "llll-X-6lllsyz-lZZ-hno-Slllc--llZZTZaZUS--zwwz----ommoo-kpp-aZUSllld--llZZTZaZUSd-xxxx-dS-mmmm-Sd-zuuz-dS-ojjo-Sd-uzzxzzS-joomoohklkllll" +
    "SZaYYaZRlllsyz-aZZZgmo-Plllllkga-ZZYaZWP--zwwz--o-onloo--gksyz-dUWZioo-T--vzzu----kook---gkllkfdUWZaaZVT--zwwz----ommo--llllllllZZZjZZZZ" +
    "--zwwz--ZZZj-p-ZllllllllZZZjZZZZl-yyvy-lZ-ooko-Zl-xxxx-lZ-mmmm-Zl-zuuz-lZ-ojjo-Zl-yzzy-lZ-orrn-ZlluzzxzzZ-joomooll----llZZ----ZZl-vzzu-l" +
    "Z-kook-Zl-vzzu-lZ-kook-Z--z--z-llllsyz-lZZZioo--ll-yy-llZZ-nn-Z---zwwz----ommo---egkllll"
var RANG = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
var CHASSE = .6                              // une lettre fait 0,6 fois sa taille, dans toutes les graisses

function haut(lettre, ou) {                  // en part de la taille ; -1 : pas de filet
    const n = lettre.charCodeAt(0) - 33
    if (n < 0) return -1
    const r = n < HAUTS.length / 8 ? HAUTS[8 * n + Math.min(7, Math.floor(8 * ou))] : "l"
    return r === "-" ? -1 : RANG.indexOf(r) / 64
}

// Toujours la même averse : deux hasards par filet (0 à 1)
function hasards(graine, nombre) {
    const l = []
    for (let i = 0; i < nombre; i++) {
        graine = graine + 0x6D2B79F5 | 0
        let t = Math.imul(graine ^ graine >>> 15, 1 | graine)
        t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t
        l.push(((t ^ t >>> 14) >>> 0) / 4294967296)
    }
    return l
}

// Où finit chaque filet de places (px). obstacles, de haut en bas : un mot { x, y (ligne de base), t, taille, choisi }, ou un
// bloc { x, y (son haut), l }. fins : 0 = pas de filet ; choisis : ceux qui tombent sur le mot choisi ; libres : jusqu'en bas
function chutes(places, obstacles, bas) {
    const r = { fins: [], choisis: [], libres: [] }
    for (const px of places) {
        let fin = bas, choisi = false, libre = true
        for (const o of obstacles) {
            const d = px - o.x, pas = CHASSE * o.taille
            if (d < 0 || d >= (o.l ?? o.t.length * pas)) continue
            const u = o.l ? 0 : haut(o.t[Math.floor(d / pas)], d / pas % 1) * o.taille
            fin = u < 0 ? 0 : Math.max(0, o.y - u - (o.choisi ? 5 : 3.5))
            choisi = !!o.choisi; libre = false
            break
        }
        r.fins.push(fin); r.choisis.push(choisi); r.libres.push(libre)
    }
    return r
}
