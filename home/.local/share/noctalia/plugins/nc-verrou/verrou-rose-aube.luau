-- Écran de verrouillage du thème Rose aube : une fenêtre fermée, au petit matin. L'heure est écrite au doigt dans la buée, la
-- date est sur le soleil de l'imposte, le mot de passe sur la jardinière (le champ est celui de Noctalia, posé dessus par
-- verrou-rose-aube.json). Dessin en pixels d'un écran 1600 × 1000, dont l'image prend la partie (300, 130).
local M = { largeur = 1000, hauteur = 780, photo = { x = 468, y = 80, taille = 64 } }

-- Couleurs
local function rvb(c) return tonumber(string.sub(c, 2, 3), 16), tonumber(string.sub(c, 4, 5), 16), tonumber(string.sub(c, 6, 7), 16) end
local function hex(r, v, b) return string.format("#%02x%02x%02x", math.floor(r + .5), math.floor(v + .5), math.floor(b + .5)) end
local function mix(a, b, part)                          -- « part » de a, le reste de b
  local r, v, l = rvb(a)
  local R, V, L = rvb(b)
  return hex(r * part + R * (1 - part), v * part + V * (1 - part), l * part + L * (1 - part))
end
local function teinteDe(c)                              -- en degrés ; clarté de 0 à 1
  local r, v, b = rvb(c)
  local haut, bas = math.max(r, v, b), math.min(r, v, b)
  local d = haut - bas
  if d == 0 then return 0, (haut + bas) / 510 end
  local t = haut == r and (v - b) / d + 6 or haut == v and (b - r) / d + 2 or (r - v) / d + 4
  return t % 6 * 60, (haut + bas) / 510
end
local function couleur(t, s, l)
  local function f(n)
    local k = (n + t / 30) % 12
    return 255 * (l - s * math.min(l, 1 - l) * math.max(-1, math.min(k - 3, 9 - k, 1)))
  end
  return hex(f(0), f(8), f(4))
end

-- Les dix chiffres tracés au doigt, dans une boîte de 100 × 160 ; l'eau qui en coule : x, y, longueur
local DOIGT = {
  ["0"] = { "M50 9C24 9 11 42 11 80C11 122 27 152 51 152C77 152 89 118 89 80C89 40 76 9 50 9Z", { 44, 150, 46 }, { 72, 140, 20 } },
  ["1"] = { "M20 44C36 34 47 22 56 8C54 56 55 104 57 152", { 57, 152, 40 } },
  ["2"] = { "M13 42C14 18 33 8 52 9C74 10 86 27 82 49C76 80 38 110 13 150C40 146 66 148 91 149", { 20, 150, 34 }, { 74, 150, 16 } },
  ["3"] = { "M15 24C28 8 74 0 78 36C81 62 54 73 38 75C64 72 90 86 88 114C85 150 38 162 11 137", { 50, 151, 42 }, { 84, 126, 18 } },
  ["4"] = { "M60 8C46 46 28 78 9 106C38 108 66 106 94 103M68 62C67 94 67 124 65 153", { 65, 153, 38 }, { 22, 107, 24 } },
  ["5"] = { "M83 10C62 13 44 13 27 12C25 34 21 52 18 71C40 56 89 58 89 104C89 148 42 165 11 140", { 52, 152, 40 }, { 24, 146, 16 } },
  ["6"] = { "M73 9C38 24 12 66 12 108C12 138 30 153 52 152C76 151 90 134 88 110C86 86 66 76 48 78C32 80 18 92 13 108", { 46, 152, 44 }, { 78, 138, 18 } },
  ["7"] = { "M11 13C38 10 64 12 90 10C70 52 52 100 42 153M31 80C46 78 62 78 78 76", { 42, 153, 42 } },
  ["8"] = { "M50 74C28 64 20 52 20 38C20 20 33 9 50 9C67 9 80 20 80 38C80 52 68 64 50 74C28 85 13 98 13 117C13 139 30 152 50 152C70 152 87 139 87 117C87 98 72 85 50 74Z",
    { 50, 152, 38 }, { 20, 136, 18 } },
  ["9"] = { "M84 46C80 14 54 4 35 11C11 20 8 58 26 73C46 89 78 76 84 46C86 86 80 122 60 153", { 60, 153, 40 }, { 30, 76, 16 } },
}

-- Des points semés toujours aux mêmes places
local function semeur(graine)
  return function()
    graine = (graine * 16807) % 2147483647
    return graine / 2147483647
  end
end

-- Ton message : une ligne, ou deux plus petites. Il arrive déjà échappé : « &amp; » compte pour une lettre
local function mesurer(s, max)                          -- largeur en lettres moyennes ; et ce qui tient, avec « … »
  local n, tient, i = 0, "", 1
  while i <= #s do
    local l = string.match(s, "^&[#%w]+;", i) or string.match(s, "^[^\128-\191][\128-\191]*", i) or string.sub(s, i, i)
    n = n + ((#l > 2 and string.sub(l, 1, 1) ~= "&") and 2 or string.match(l, "^[%u@%%]") and 1.4 or 1)
    if n <= max - 1 then tient = tient .. l end
    i = i + #l
  end
  return n, n <= max and s or tient .. "…"
end
local function enLignes(message)                        -- les lignes, et la taille des lettres
  if message == "" then return {}, 0 end
  if mesurer(message, 90) <= 90 then return { message }, 17 end
  local l = { "" }
  for mot in string.gmatch(message, "%S+") do
    local essai = l[#l] == "" and mot or l[#l] .. " " .. mot
    if #l == 2 or l[#l] == "" or mesurer(essai, 104) <= 104 then l[#l] = essai else table.insert(l, mot) end
  end
  for i, x in ipairs(l) do
    local _, tient = mesurer(x, 104)
    l[i] = tient
  end
  return l, 15
end

-- Un carreau de l'imposte : un rayon au bout rond, tangent à ses deux côtés ; ky : écrasement vertical
local function carreau(cx, cy, angle, demi, r1, r2, jeu, ky)
  local a, t, m = math.rad(demi), math.rad(angle), jeu / 2
  local c = (r2 + m) / (1 + math.sin(a))
  local ro = c * math.sin(a) - m
  local function pt(u, v)
    return string.format("%.2f %.2f", cx + u * math.cos(t) - v * math.sin(t), cy - (u * math.sin(t) + v * math.cos(t)) * ky)
  end
  local v1 = r1 * math.sin(a) - m
  local u1, u2, v2 = math.sqrt(r1 * r1 - v1 * v1), c - ro * math.sin(a), ro * math.cos(a)
  return string.format("M%sL%sA%.2f %.2f 0 1 1 %sL%sA%.2f %.2f 0 0 0 %sZ", pt(u1, v1), pt(u2, v2), ro, ro * ky, pt(u2, -v2), pt(u1, -v1), r1, r1 * ky, pt(u1, v1))
end
local function demiLune(cx, cy, r, ky) return string.format("M%.2f %dA%.2f %.2f 0 0 1 %.2f %dZ", cx - r, cy, r, r * ky, cx + r, cy) end

-- Les rosiers de la moitié gauche ; l'autre est son reflet. f : x, dessous, longueur, angle, teinte, goutte ; r : x, dessous, rayon, tour, teinte
local ROSIERS = {
  { "f", 20, -3, 44, -122, "feuille", true }, { "f", 44, -4, 50, -98, "sombre" }, { "f", 70, -2, 44, -64, "feuille", true }, { "f", 98, -2, 46, -118, "feuille" },
  { "f", 128, 0, 48, -86, "sombre" }, { "f", 158, -2, 42, -52, "feuille" }, { "f", 178, -2, 42, -120, "sombre" }, { "f", 206, -3, 36, -74, "feuille", true },
  { "f", 232, -3, 32, -40, "feuille" }, { "r", 56, 20, 22, 10, "vive" }, { "r", 114, 15, 18, 70, "pale" }, { "r", 86, 8, 13, 20, "or" }, { "r", 166, 14, 20, 40, "vive" },
  { "r", 202, 8, 13, 110, "pale" }, { "r", 28, 8, 12, 60, "or" },
}

function M.svg(c)
  local k, r = c.couleurs, c.reglages
  local papier, encre, doux = k.mSurface or "#fffaf3", k.mOnSurface or "#575279", k.mSurfaceVariant or "#f2e9e1"
  local accent, erreur = k.mPrimary or "#8c5d67", k.mError or "#8b3d4e"
  if accent == "#a1625f" then accent = "#8c5d67" end     -- palette du thème : le vieux rose de son île
  local rouge, clartePapier = teinteDe(accent), nil
  _, clartePapier = teinteDe(papier)
  local jour = clartePapier > .5
  local noir = mix(jour and encre or papier, "#000000", .5)
  -- Le verre reste clair, même dans un cadre sombre. Orange et mauve penchent un peu vers l'accent
  local verre = jour and papier or "#ffffff"
  local function penche(t) return (t + math.max(-15, math.min(15, ((rouge - t + 180) % 360 - 180) * .15))) % 360 end
  local eau = teinteDe(k.mSecondary or "#56949f")
  local vert = math.max(130, math.min(192, eau))
  local ton = { ["or"] = couleur(penche(32), .92, .80), orVif = couleur(penche(32), .90, .70), pale = couleur(rouge, .62, .82), vive = couleur(rouge, .48, .62),
    ciel = couleur(eau, .34, .84), mauve = couleur(penche(268), .34, .86), feuille = couleur(vert, .30, .42), sombre = couleur(vert, .34, .27) }
  local arete, moulure = mix(accent, papier, .42), mix(accent, papier, .22)
  local mienne = c.police and "'" .. c.police .. "', " or ""       -- entre guillemets : « 0xProto » serait refusé

  local s = {}
  local function p(modele, ...) table.insert(s, string.format(modele, ...)) end
  local function arrets(...) local l, t = { ... }, "" for i = 1, #l, 3 do t = t .. string.format('<stop offset="%s" stop-color="%s" stop-opacity="%s"/>', l[i], l[i + 1], l[i + 2]) end return t end

  local W, cx, x, ya, ybas, yc = 904, 800, 348, 364, 646, 742       -- largeur, milieu, gauche ; bas de l'imposte, bas des carreaux, milieu du champ
  local R, ky = W / 2, .47
  local yp, hp, pw = ya + 16, 266, 199.5
  local function px(i) return x + 26 + i * (pw + 12) + (i > 1 and 18 or 0) end
  local function cadre(d, b) return string.format("M%s %sV%dA%s %.2f 0 0 1 %s %dV%sZ", x + d, b, ya, R - d, R * ky - d, x + W - d, ya, b) end
  local lignes, corps = enLignes(c.message)
  local yb, hb = yc - 48, 90 + (#lignes == 1 and 26 or #lignes * 21)
  local buee = { mix(ton.mauve, "#ffffff", .55), mix(ton.pale, "#ffffff", .34), mix(ton["or"], "#ffffff", .42) }
  local jardin = { couleur(penche(268), .26, .43), couleur(eau, .34, .335), couleur(vert, .42, .23) }

  p('<svg xmlns="http://www.w3.org/2000/svg" viewBox="300 130 1000 780" font-family="%sNC Papier, Noto Serif, serif">', mienne)
  p('<defs><filter id="omb" filterUnits="userSpaceOnUse" x="300" y="130" width="1000" height="780"><feGaussianBlur stdDeviation="20"/></filter>')
  p('<filter id="flou" filterUnits="userSpaceOnUse" x="340" y="370" width="920" height="290"><feGaussianBlur stdDeviation="2"/></filter>')
  p('<linearGradient id="bu" gradientUnits="userSpaceOnUse" x1="0" y1="%d" x2="0" y2="%d">%s</linearGradient>', yp, ybas, arrets(0, buee[1], 1, .6, buee[2], 1, 1, buee[3], 1))
  p('<linearGradient id="ja" gradientUnits="userSpaceOnUse" x1="0" y1="%d" x2="0" y2="%d">%s</linearGradient>', yp, ybas, arrets(0, jardin[1], 1, .5, jardin[2], 1, .78, jardin[3], 1))
  p('<radialGradient id="lev" gradientUnits="userSpaceOnUse" cx="%d" cy="%d" r="430" gradientTransform="translate(0 %.2f) scale(1 .64)">%s</radialGradient>', cx, ybas, ybas * .36,
    arrets(0, mix(ton.orVif, "#ffffff", .55), 1, .5, mix(ton["or"], "#ffffff", .6), .55, 1, ton["or"], 0))
  p('<radialGradient id="mat" gradientUnits="userSpaceOnUse" cx="%d" cy="%d" r="%d" gradientTransform="translate(0 %.2f) scale(1 %s)">%s</radialGradient>', cx, ya, R, ya * (1 - ky), ky,
    arrets(.3, mix(ton["or"], verre, .85), 1, .62, mix(ton.pale, verre, .5), 1, 1, mix(ton.ciel, verre, .8), 1))
  p('<linearGradient id="sol" x1="0" y1="0" x2="0" y2="1">%s</linearGradient>', arrets(0, mix(ton["or"], verre, .7), 1, 1, ton["or"], 1))
  p('<radialGradient id="coin" cx=".5" cy=".46" r=".74">%s</radialGradient>', arrets(.55, jardin[2], 0, 1, mix(ton.mauve, couleur(eau, .30, .48), .72), .62))
  p('<radialGradient id="boule" cx=".36" cy=".32" r=".8">%s</radialGradient>', arrets(0, mix(accent, papier, .30), 1, 1, mix(accent, papier, .74), 1))
  p('<linearGradient id="face" x1="0" y1="0" x2="0" y2="1">%s</linearGradient>', arrets(0, mix(papier, doux, .45), 1, .16, papier, 1, 1, papier, 1))
  local vitres = ""
  for i = 0, 3 do vitres = vitres .. string.format('<rect x="%s" y="%d" width="%s" height="%d" rx="3"/>', px(i), yp, pw, hp) end
  p('<clipPath id="vit">%s</clipPath></defs>', vitres)

  -- Le cadre, puis l'imposte : celle du lanceur, écrasée
  p('<path d="%s" transform="translate(0 18)" fill="%s" opacity=".34" filter="url(#omb)"/>', cadre(6, yb + hb), noir)
  p('<path d="%s" fill="%s" stroke="%s"/><path d="%s" fill="none" stroke="%s"/>', cadre(.5, yc - 28), papier, arete, cadre(9.5, yc - 28), moulure)
  local re = R - 22
  local kk = (R * ky - 22) / re
  p('<path d="%s" fill="%s" stroke="%s"/>', demiLune(cx, ya, re, kk), mix(ton.pale, mix(accent, papier, .30), jour and .45 or .25), moulure)
  local carreaux = ""
  for i = 0, 4 do
    local d = carreau(cx, ya, 162 - 36 * i, 18, 150, re - 6, 13, kk)
    p('<path d="%s" fill="none" stroke="%s" stroke-width="15" stroke-linejoin="round"/>', d, papier)
    carreaux = carreaux .. '<path d="' .. d .. '"/>'
  end
  p('<g fill="url(#mat)" stroke="%s" stroke-linejoin="round">%s</g><clipPath id="car">%s</clipPath><g clip-path="url(#car)" fill="#fff" opacity=".36">', arete, carreaux, carreaux)
  for _, X in ipairs({ -420, -220, -10, 190, 380 }) do
    p('<path d="M%d %dl140 -210h30l-140 210zM%d %dl140 -210h9l-140 210z"/>', cx + X, ya, cx + X + 46, ya)
  end
  p('</g><path d="%s" fill="%s"/><path d="%s" fill="url(#sol)" stroke="%s"/>', demiLune(cx, ya, 146, kk), papier, demiLune(cx, ya, 138, kk * 1.02), mix(couleur(penche(32), .5, .32), ton["or"], .45))
  p('<text x="%d" y="%d" font-size="21" font-weight="600" text-anchor="middle" fill="%s">%s</text>', cx, ya - 13, jour and encre or noir,
    c.tr(c.jour .. " " .. (c.t.day == 1 and "1er" or c.t.day) .. " " .. c.mois, c.jour .. " " .. c.t.day .. " " .. c.mois))
  p('<rect x="%d" y="%d" width="%d" height="16" fill="%s"/><path d="M%d %.1fH%d" stroke="%s"/>', x + 10, ya, W - 20, papier, x + 10, ya + .5, x + W - 10, arete)
  if c.photo then p('<circle cx="800" cy="242" r="35" fill="%s" stroke="%s"/>', papier, arete) end

  -- Quatre carreaux embués, un chiffre par carreau
  p('<g clip-path="url(#vit)"><rect x="%d" y="%d" width="%d" height="%d" fill="url(#bu)"/><rect x="%d" y="%d" width="%d" height="%d" fill="url(#lev)"/>', x, yp, W, hp, x, yp, W, hp)
  for i = 0, 3 do p('<rect x="%s" y="%d" width="%s" height="%d" fill="url(#coin)"/>', px(i), yp, pw, hp) end
  local hasard = semeur(42)
  for i = 0, 259 do
    local X, Y, rayon = x + 20 + hasard() * (W - 40), yp + hp * (1 - hasard() ^ 1.7 * .9), .7 + hasard() ^ 3 * 2.2
    p('<circle cx="%.1f" cy="%.1f" r="%.2f" fill="%s" opacity="%.2f"/>', X, Y, rayon, i % 3 > 0 and "#fff" or mix(ton.mauve, couleur(eau, .30, .48), .72), .35 + hasard() * .45)
  end
  local ech, trait = r.VERROU_HORLOGE == "petite" and 1 or 1.25, r.VERROU_HORLOGE == "fine" and 14 or 23
  local traits, coulures = "", ""
  local longueur = { .95, 1.12, .72, 1.05 }
  for i, n in ipairs({ string.sub(c.heure, 1, 1), string.sub(c.heure, 2, 2), string.sub(c.minute, 1, 1), string.sub(c.minute, 2, 2) }) do
    local X, Y = px(i - 1) + pw / 2 - 50 * ech, yp + 115 - 80 * ech
    if c.police then                                     -- ta police, en grosses lettres dans la buée
      traits = traits .. string.format('<text x="%.2f" y="%.1f" font-size="%.0f" text-anchor="middle" stroke-width="%s">%s</text>', X + 50 * ech, yp + 115 + 58 * ech, 160 * ech, trait == 14 and 0 or 5, n)
    else
      traits = traits .. string.format('<path transform="translate(%.2f %.2f) scale(%s) rotate(%s 50 80)" stroke-width="%.2f" d="%s"/>', X, Y, ech, ({ -1.5, 1, -1, 2 })[i], trait / ech, DOIGT[n][1])
      -- L'eau redescend du trait, plus claire que lui, et s'arrête en goutte
      for q = 2, #DOIGT[n] do
        local a, b, h = DOIGT[n][q][1], DOIGT[n][q][2], DOIGT[n][q][3]
        local e, y1, X1 = q == 3 and .72 or 1, Y + b * ech + trait / 2 - 6.5, X + a * ech
        local y2 = math.min(ybas - 12, y1 + h * longueur[i])
        coulures = coulures .. string.format('<path d="M%.2f %.2fC%.2f %.2f %.2f %.2f %.2f %.2fA%.2f %.2f 0 1 0 %.2f %.2fC%.2f %.2f %.2f %.2f %.2f %.2fZ" fill="%s"/><circle cx="%.2f" cy="%.2f" r="%.2f" fill="#fff"/>',
          X1 - 3.4 * e, y1, X1 - 1.2 * e, y1 + 9, X1 - 1.6 * e, y2 - 9, X1 - 3.2 * e, y2, 3.6 * e, 3.9 * e, X1 + 3.2 * e, y2, X1 + 1.6 * e, y2 - 9, X1 + 1.2 * e, y1 + 9, X1 + 3.4 * e, y1,
          mix(jardin[2], buee[3], .62), X1 - 1.2 * e, y2 + .6, 1.2 * e)
      end
    end
  end
  local crayon = c.police and 'fill="#fff" stroke="#fff"' or 'fill="none" stroke="#fff" stroke-linecap="round" stroke-linejoin="round"'
  p('<g %s opacity=".55" filter="url(#flou)">%s</g>%s<mask id="dg"><g %s>%s</g></mask>', crayon, c.police and traits
    or string.gsub(traits, 'stroke%-width="([%d.]+)"', function(l) return string.format('stroke-width="%.2f"', tonumber(l) + 9 / ech) end), coulures, crayon, traits)
  -- Le jardin, derrière : on ne le voit que là où le doigt est passé
  p('<g mask="url(#dg)"><rect x="%d" y="%d" width="%d" height="%d" fill="url(#ja)"/>', x, yp, W, hp)
  for i = 0, 33 do
    local X, Y = x + i * 28 + hasard() * 20, ybas - 20 - hasard() * 70
    p('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s" opacity=".75"/>', X, Y, 16 + hasard() * 22, couleur(vert, .40, .19 + hasard() * .11))
  end
  p('</g><g fill="#fff" opacity=".2">')
  for i = 0, 3 do p('<path d="M%s %dl150 -290h26l-150 290z"/>', px(i) + 30, ybas) end
  p('</g></g><g fill="none" stroke="%s">', arete)
  for i = 0, 3 do p('<rect x="%s" y="%s" width="%s" height="%d" rx="3"/>', px(i) - .5, yp - .5, pw + 1, hp + 1) end
  -- Le montant du milieu : les deux boutons de la crémone tombent à la place des deux-points
  p('</g><path d="M%s %dV%dM%s %dV%d" stroke="%s"/>', cx - 9.5, yp, ybas, cx + 9.5, yp, ybas, moulure)
  for _, Y in ipairs({ yp + hp * .36, yp + hp * .64 }) do
    p('<circle cx="%d" cy="%.1f" r="7.5" fill="%s"/><circle cx="%.1f" cy="%.1f" r="2.2" fill="#fff" opacity=".55"/>', cx, Y, jour and jardin[2] or accent, cx - 2.2, Y - 2.4)
  end
  p('<path d="M%d %sH%d" stroke="%s"/>', x + 10, ybas + 13.5, x + W - 10, moulure)

  -- La jardinière. « Échec de l'authentification » s'écrit entre les roses, 61 px au-dessus du champ : rien au milieu
  for sens = 1, -1, -2 do
    for _, q in ipairs(ROSIERS) do
      local X, Y, l = cx + sens * (x + 14 + q[2] - cx), yb + 3 - q[3], q[4]
      local teinte = ton[q[6]]
      if q[1] == "f" then
        local n, large, haut, bas = 6, l * .29, {}, {}
        for i = 0, n do
          for _, u in ipairs({ i / n, i < n and (i + .72) / n or nil }) do
            local v = large * math.sin(math.pi * u ^ .78) * 1.02 + (u == i / n and 0 or l * .025)
            table.insert(haut, string.format("%.2f %.2f", u * l, -v))
            table.insert(bas, 1, string.format("%.2f %.2f", u * l, v))
          end
        end
        p('<g transform="translate(%.2f %.2f) rotate(%d)"><path d="M%sL%sZ" fill="%s" stroke="%s" stroke-linejoin="round"/>', X, Y, sens == 1 and q[5] or -180 - q[5], table.concat(haut, "L"), table.concat(bas, "L"), teinte, teinte)
        p('<path d="M0 0H%dL%.2f %.2fQ%.2f %.2f 0 0Z" fill="%s" opacity=".5"/>', l, l * .6, large * .9, l * .3, large * 1.15, mix(teinte, noir, .78))
        p('<path d="M0 0H%.2fM%.2f 0L%.2f %.2fM%.2f 0L%.2f %.2fM%.2f 0L%.2f %.2fM%.2f 0L%.2f %.2f" stroke="%s" stroke-width=".8" fill="none"/>', l * .9, l * .24, l * .38, -large * .62, l * .46, l * .6, -large * .6,
          l * .24, l * .38, large * .62, l * .46, l * .6, large * .6, mix(teinte, "#ffffff", .6))
        if q[7] then p('<circle cx="%.2f" cy="%.2f" r="%.2f" fill="#fff" opacity=".8"/><circle cx="%.2f" cy="%.2f" r="%.2f" fill="%s"/>', l * .58, -large * .3, l * .062, l * .595, -large * .27, l * .038, ton.ciel) end
        p('</g>')
      else                                               -- cinq rangs de pétales, du bord au cœur
        local pale, fonce = mix(teinte, "#ffffff", .42), mix(teinte, noir, .78)
        p('<g transform="translate(%.2f %.2f) rotate(%d) scale(%.2f)" stroke="%s" stroke-width=".55" stroke-opacity=".55">', X, Y, q[5], l / 20, fonce)
        for _, g in ipairs({ { 5, 10.6, 10.2, pale, 0 }, { 5, 8, 9, mix(teinte, pale, .35), 36 }, { 5, 5.6, 7.4, mix(teinte, pale, .7), 10 }, { 4, 3.6, 5.6, teinte, 40 }, { 3, 2, 3.8, mix(fonce, teinte, .4), 20 } }) do
          for i = 0, g[1] - 1 do p('<ellipse transform="rotate(%s) translate(%s 0)" rx="%.2f" ry="%s" fill="%s"/>', g[5] + i * 360 / g[1], g[2], g[3] * .86, g[3], g[4]) end
        end
        p('<path d="M-1.6 .6C-1.4 -1.6 1.8 -1.8 2 .3C2.1 1.8 -.2 2.2 -.4 .8" fill="none" stroke-width=".9" stroke-opacity="1" stroke-linecap="round"/></g>')
      end
    end
  end
  p('<rect x="348" y="%d" width="904" height="%d" fill="url(#face)" stroke="%s"/><rect x="362.5" y="%s" width="875" height="%d" rx="6" fill="none" stroke="%s"/>', yb + 6, hb - 6, arete, yb + 19.5, hb - 32, moulure)
  p('<rect x="342.5" y="%s" width="915" height="13" rx="3" fill="%s" stroke="%s"/>', yb + .5, mix(accent, papier, .24), arete)
  for _, X in ipairs({ 346, 1254 }) do
    p('<rect x="%s" y="%s" width="19" height="%d" rx="3" fill="%s" stroke="%s"/><rect x="%s" y="%s" width="11" height="%d" rx="2" fill="none" stroke="%s"/>', X - 9.5, yb - 7.5, hb + 12, papier, arete, X - 5.5, yb + 22.5, hb - 34, moulure)
    p('<circle cx="%s" cy="%d" r="8.5" fill="url(#boule)" stroke="%s"/><rect x="%s" y="%s" width="13" height="7" rx="2" fill="%s" stroke="%s"/>', X, yb - 15, arete, X - 6.5, yb + hb + 4.5, mix(accent, papier, .5), arete)
  end
  for i, l in ipairs(lignes) do
    p('<text x="%d" y="%d" font-size="%d" text-anchor="middle" fill="%s">%s</text>', cx, yc + 42 - (#lignes - 1) * 3 + (i - 1) * 21, corps, encre, l)
  end
  p('</svg>')
  return table.concat(s)
end
return M
