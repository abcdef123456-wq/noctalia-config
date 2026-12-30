-- Écran de verrouillage du thème Forêt : un grand arbre. L’heure est gravée dans le bois nu d’une entaille, le mot de passe se
-- tape dans un creux du tronc (le champ est celui de Noctalia, posé par verrou-everforest.json), et un lierre monte : une
-- feuille par heure.
-- Le dessin est compté dans le cadre de 1600 × 1000 du verrou ; le tronc le dépasse en haut et en bas, pour les écrans carrés.
local X0, Y0, L, H = 690, -150, 880, 1300
local X = 1130                                         -- le milieu du tronc
local M = { largeur = L, hauteur = H, photo = { x = X + 5 - 42 - X0, y = 118 - Y0, taille = 84 } }

local function mel(a, b, part)                         -- part de a dans b
  local s = "#"
  for i = 2, 6, 2 do
    s = s .. string.format("%02x", math.floor(tonumber(string.sub(a, i, i + 1), 16) * part + tonumber(string.sub(b, i, i + 1), 16) * (1 - part) + .5))
  end
  return s
end
local function clarte(c)
  return tonumber(string.sub(c, 2, 3), 16) * 3 + tonumber(string.sub(c, 4, 5), 16) * 6 + tonumber(string.sub(c, 6, 7), 16)
end
local function teintes(k)
  local clair, fonce = k.mOnSurface or "#d3c6aa", k.mSurface or "#2d353b"
  if clarte(clair) < clarte(fonce) then clair, fonce = fonce, clair end
  local t = { encre = mel(clair, "#ffffff", .6), papier = mel(fonce, "#000000", .85), accent = k.mPrimary or "#a7c080" }
  -- Du vrai bois : un ambre et un brun rosé, à la lumière de la palette
  t.clair = mel(t.encre, "#e4c58b", .5)
  t.brun = mel(mel(t.clair, "#deb7a5", .55), "#000000", .42)
  t.cerne, t.aubier = mel(t.clair, t.brun, .6), mel(t.encre, "#e4c58b", .68)
  t.creux = mel(mel(t.brun, t.papier, .35), "#000000", .42)
  t.ecorce = mel(t.brun, t.papier, .62)
  t.peau = mel(mel(t.clair, t.brun, .34), t.papier, .8)
  t.tige = mel("#deb7a5", t.papier, .5)
  return t
end

local graine = 1
local function alea()                                  -- le même arbre à chaque fois
  graine = graine * 16807 % 2147483647
  return graine / 2147483647
end
local function pt(x, y) return string.format("%.1f %.1f", x, y) end
local function lisse(p)                                -- courbe fermée, par le milieu de chaque côté
  local n, d = #p, {}
  local function milieu(a, b) return pt((a[1] + b[1]) / 2, (a[2] + b[2]) / 2) end
  for i, q in ipairs(p) do d[i] = "Q" .. pt(q[1], q[2]) .. " " .. milieu(q, p[i % n + 1]) end
  return "M" .. milieu(p[n], p[1]) .. table.concat(d) .. "Z"
end
local function souple(p)
  local d = { "M" .. pt(p[1][1], p[1][2]) }
  for i = 2, #p - 1 do d[i] = "Q" .. pt(p[i][1], p[i][2]) .. " " .. pt((p[i][1] + p[i + 1][1]) / 2, (p[i][2] + p[i + 1][2]) / 2) end
  return table.concat(d) .. "L" .. pt(p[#p][1], p[#p][2])
end
local function onde(g)                                 -- petite irrégularité d’un contour
  graine = g * 7919
  local k = {}
  for i, n in ipairs({ 2, 3, 5, 7 }) do k[i] = { n, (alea() - .5) * 2 / n, alea() * 6.283 } end
  return function(t)
    local s = 0
    for _, x in ipairs(k) do s = s + x[2] * math.sin(x[1] * t + x[3]) end
    return s
  end
end
local function dos(y) return X + math.sin(y / 330) * 7 end
local function largeur(y)                              -- demi-largeur du tronc : il s’ouvre en racines
  return 242 - 14 * math.sin(math.max(0, math.min(1, y / 760)) * 3.14) + (y > 770 and (math.min(y - 770, 230) / 230) ^ 2.1 * 130 or 0) + math.max(0, y - 1000) * .4
end
local function surTronc(u, y) return dos(y) + largeur(y) * math.sin(u * 1.5) end       -- u : de -1 à 1, enroulé sur le tronc

-- Un sillon de l’écorce : ses deux bords
local function sillon(u, y0, long, large, derive)
  local n, g, d, phase = math.max(4, math.floor(long / 26 + .5)), {}, {}, alea() * 6
  for i = 0, n do
    local f = i / n
    local y = y0 + long * f
    local c = u + math.sin(y / 58 + phase) * .018 + derive * f * f
    local w = large * math.sin((.03 + f * .94) * 3.1416) ^ .7 * (.7 + alea() * .6) * math.max(.35, math.cos(c * 1.5))
    local x = surTronc(c, y)
    table.insert(g, { x - w, y })
    table.insert(d, { x + w, y })
  end
  return g, d
end

-- Tout ce qui ne change pas avec l’heure
local function arbre(t)
  local s = {}
  local function p(modele, ...) table.insert(s, string.format(modele, ...)) end
  graine = 77
  local gauche, contour = {}, {}
  for y = -170, 1170, 17 do table.insert(gauche, { dos(y) - largeur(y) + (alea() - .5) * 3.4, y }) end
  for _, q in ipairs(gauche) do table.insert(contour, q) end
  for y = 1170, -170, -17 do table.insert(contour, { dos(y) + largeur(y) + (alea() - .5) * 3.4, y }) end
  local tronc = lisse(contour)

  p([[<defs><filter id="o" filterUnits="userSpaceOnUse" x="690" y="-150" width="880" height="1300"><feGaussianBlur stdDeviation="20"/></filter>
<linearGradient id="vol"><stop stop-color="#000" stop-opacity=".55"/><stop offset=".2" stop-color="#000" stop-opacity=".12"/><stop offset=".36" stop-color="#000" stop-opacity="0"/><stop offset=".62" stop-color="#000" stop-opacity=".16"/><stop offset="1" stop-color="#000" stop-opacity=".72"/></linearGradient>
<linearGradient id="bv"><stop stop-color="%s"/><stop offset=".16" stop-color="%s"/><stop offset=".6" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>]],
    mel(t.clair, t.cerne, .62), t.clair, t.aubier, mel(t.clair, t.cerne, .7))
  p([[<linearGradient id="lev" x2="1" y2=".5"><stop stop-color="%s"/><stop offset=".5" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>
<linearGradient id="trou" x2="0" y2="1"><stop stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>
<linearGradient id="pied" gradientUnits="userSpaceOnUse" x1="0" x2="0" y1="800" y2="1000"><stop stop-color="%s" stop-opacity="0"/><stop offset="1" stop-color="%s" stop-opacity=".85"/></linearGradient>]],
    mel(t.peau, t.encre, .86), t.peau, mel(t.ecorce, t.creux, .8), mel(t.papier, "#000000", .3), mel(t.papier, "#000000", .74),
    mel(t.papier, "#000000", .3), mel(t.papier, "#000000", .3))
  p([[<clipPath id="tr"><path d="%s"/></clipPath></defs><path d="%s" transform="translate(12 6)" fill="#000" opacity=".6" filter="url(#o)"/><g clip-path="url(#tr)"><path d="%s" fill="%s"/>]],
    tronc, tronc, tronc, mel(t.peau, t.ecorce, .55))

  -- L’écorce : une peau claire, creusée de longs sillons qui se rejoignent
  local fines = { {}, {}, {}, {} }
  for i = 0, 189 do
    local g = sillon(-1 + alea() * 2, -190 + alea() * 1330, 40 + alea() * 110, 1, 0)
    table.insert(fines[i % 4 + 1], souple(g))
  end
  for i, d in ipairs(fines) do
    p([[<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round" opacity="%s"/>]], table.concat(d),
      i % 2 == 0 and mel(t.peau, t.encre, .9) or t.ecorce, 1 + i * .35, .3 + i * .1)
  end
  local bords, fonds = {}, {}
  for c = 0, 20 do
    local y = -290 + alea() * 120
    while y < 1160 do
      local long = 96 + alea() * 170
      local g, d = sillon(-1 + (c + .5) * 2 / 21 + (alea() - .5) * .03, y, long, 3.1 + alea() * 2.9, (alea() - .5) * .13)
      local bord = {}
      for i, q in ipairs(d) do bord[i] = { q[1] + 1.5, q[2] + 1 } end
      table.insert(bords, souple(bord))
      for i = #d, 1, -1 do table.insert(g, d[i]) end
      table.insert(fonds, lisse(g))
      y = y + long * (.8 + alea() * .16)
    end
  end
  p([[<path d="%s" fill="none" stroke="%s" stroke-width="1.6" stroke-linecap="round" opacity=".55"/><path d="%s" fill="%s"/>]],
    table.concat(bords), mel(t.peau, t.encre, .8), table.concat(fonds), t.creux)
  p([[<path d="%s" fill="url(#vol)"/><rect x="690" y="800" width="880" height="350" fill="url(#pied)"/></g>]], tronc)

  -- L’entaille : le bois nu, dans le bourrelet que l’arbre a refermé
  local cx, cy, rx, ry = dos(330) + 2, 330, 172, 262
  local ox, oy = onde(3), onde(14)
  local function amande(k, e)
    local q = {}
    for i = 0, 43 do
      local f = i / 44 * 6.2832
      local c = math.cos(f)
      q[i + 1] = { cx + math.abs(c) ^ 1.22 * (c < 0 and -1 or 1) * (rx + k) + ox(f) * 5 + e, cy + math.sin(f) * (ry + k * 1.5) + oy(f) * 4 }
    end
    return lisse(q)
  end
  local bourrelet = mel(t.peau, t.encre, .6)
  p([[<path d="%s" fill="%s" opacity=".9"/><path d="%s" fill="url(#lev)"/><path d="%s" fill="none" stroke="%s" stroke-width="2" opacity=".35"/>]],
    amande(23, 0), t.creux, amande(18, 0), amande(11, -1), bourrelet)
  p([[<path d="%s" fill="%s"/><path d="%s" fill="url(#bv)"/><clipPath id="am"><path d="%s"/></clipPath><g clip-path="url(#am)">]],
    amande(3, 0), mel(t.cerne, t.papier, .42), amande(-1, 0), amande(-2, 0))
  -- Le fil du bois s’écarte autour d’un petit nœud
  local nx, ny = cx + 44, cy + 150
  local fil, gros = {}, {}
  for i = 0, 57 do
    local x, q = cx - rx - 6 + i * (2 * rx + 12) / 57, {}
    for y = cy - ry - 8, cy + ry + 10, 18 do
      local e = x - nx
      table.insert(q, { x + (e < 0 and -20 or 20) * math.exp(-math.abs(e) / 26) * math.exp(-((y - ny) / 34) ^ 2) + math.sin(y / 120 + i * .35) * 2.6, y })
    end
    table.insert(i % 4 == 0 and gros or fil, souple(q))
  end
  p([[<path d="%s" fill="none" stroke="%s" opacity=".3"/><path d="%s" fill="none" stroke="%s" stroke-width="1.8" opacity=".46"/>]], table.concat(fil), t.cerne, table.concat(gros), t.cerne)
  p([[<ellipse cx="%.1f" cy="%d" rx="10" ry="15" fill="%s"/><ellipse cx="%.1f" cy="%d" rx="5.5" ry="9" fill="%s"/></g>]], nx, ny, mel(t.cerne, t.papier, .6), nx, ny, mel(t.cerne, t.papier, .34))

  -- Le creux où l’on tape le mot de passe. « Échec de l’authentification » s’y écrit aussi, 61 px au-dessus du champ
  local hx, hy, ax, ay = dos(760), 754, onde(8), onde(5)
  local function creux(k)
    local q = {}
    local function carre(v) return (v < 0 and -1 or 1) * math.abs(v) ^ .72 end
    for i = 0, 39 do
      local f = i / 40 * 6.2832
      local c, z = math.cos(f), math.sin(f)
      q[i + 1] = { hx + carre(c) * (186 + k) * (1 - .05 * z) + ax(f) * 7, hy + carre(z) * (80 + k) + ay(f) * 6 }
    end
    return lisse(q)
  end
  p([[<path d="%s" fill="%s" opacity=".9"/><path d="%s" fill="url(#lev)"/><path d="%s" fill="none" stroke="%s" stroke-width="2" opacity=".35"/><path d="%s" fill="%s"/><path d="%s" fill="url(#trou)"/>]],
    creux(22), t.creux, creux(17), creux(10), bourrelet, creux(1), mel(t.papier, "#000000", .3), creux(-2))
  return table.concat(s)
end

-- Le lierre part du pied et prend une feuille par heure ; sa tige monte avec les minutes
local FEUILLE = "M0 0C-4 -1 -7 3 -11 4C-15 4 -17 0 -18 -3C-20 -7 -23 -8 -24 -11C-20 -13 -16 -13 -13 -15C-11 -18 -11 -22 -9 -24C-5 -27 -2 -32 0 -37C2 -32 5 -27 9 -24C11 -22 11 -18 13 -15C16 -13 20 -13 24 -11C23 -8 20 -7 18 -3C17 0 15 4 11 4C7 3 4 -1 0 0Z"
local NERVURES = "M0 0V-31M0 -1L-18 -9.5M0 -1L18 -9.5M0 -1L-10 1.6M0 -1L10 1.6M0 -11L-6.5 -20M0 -11L6.5 -20"
local function lierre(t, heures, minutes)
  local s, tige, PAS, BAS = {}, {}, 38.5, 978
  local function x(y) return dos(y) - largeur(y) + 6 + math.sin(y / 41) * 13 - math.max(0, y - 860) * .16 end
  local cime = BAS - (heures + minutes / 60) * PAS
  for y = 1160, cime, -9 do table.insert(tige, { x(y), y }) end
  table.insert(tige, { x(cime), cime })
  local d = souple(tige)
  table.insert(s, string.format([[<g fill="none" stroke-linecap="round"><path d="%s" stroke="%s" stroke-width="7" opacity=".7"/><path d="%s" stroke="%s" stroke-width="3.6"/></g>]],
    d, mel(t.papier, "#000000", .4), d, t.tige))
  graine = 4242
  for i = 0, heures - 1 do
    local y, derniere = BAS - (i + .5) * PAS, i == heures - 1
    local ton = derniere and mel(t.accent, t.encre, .8) or mel(t.accent, t.papier, .5 + .08 * (i % 3))
    table.insert(s, string.format([[<g transform="translate(%.1f %.1f) rotate(%.0f) scale(%.2f)"><path d="M0 0V-9" stroke="%s" stroke-width="2.4"/><path transform="translate(5 -2)" d="%s" opacity=".45"/><g transform="translate(2 -6)"><path d="%s" fill="%s"/><path d="%s" fill="none" stroke="%s" stroke-width="1.1" stroke-linecap="round"/></g></g>]],
      x(y), y, (i % 2 == 0 and -1 or 1) * (62 + alea() * 22), 1.06 + alea() * .2, t.tige, FEUILLE, FEUILLE, ton, NERVURES, mel(ton, derniere and t.papier or t.encre, .7)))
  end
  return table.concat(s)
end

-- Ton message, sur trois lignes au plus. Il arrive déjà échappé : « &amp; » compte pour une lettre
local LIGNE, LIGNES = 30, 3
local function mesurer(s)                              -- largeur en lettres moyennes ; et ce qui tient sur une ligne, avec « … »
  local n, tient, i = 0, "", 1
  while i <= #s do
    local l = string.match(s, "^&[#%w]+;", i) or string.match(s, "^[^\128-\191][\128-\191]*", i) or string.sub(s, i, i)
    n = n + ((#l > 2 and string.sub(l, 1, 1) ~= "&") and 2 or string.match(l, "^[%u@%%]") and 1.4 or 1)
    if n <= LIGNE - 1 then tient = tient .. l end
    i = i + #l
  end
  return n, n <= LIGNE and s or tient .. "…"
end
local function enLignes(message)
  local l = {}
  for mot in string.gmatch(message, "%S+") do
    local essai = l[#l] and l[#l] .. " " .. mot
    if essai and (#l == LIGNES or mesurer(essai) <= LIGNE) then l[#l] = essai else table.insert(l, mot) end
  end
  for i, x in ipairs(l) do
    local _, tient = mesurer(x)
    l[i] = tient
  end
  return l
end

local garde, cle = "", nil                             -- l’arbre, gardé tant que les couleurs ne changent pas
function M.svg(c)
  local t, r = teintes(c.couleurs), c.reglages
  local ici = t.encre .. t.papier .. t.accent
  if ici ~= cle then garde, cle = arbre(t), ici end
  local s = { string.format([[<svg xmlns="http://www.w3.org/2000/svg" viewBox="%d %d %d %d" text-anchor="middle" font-family="%sNoto Serif, serif">]],
    X0, Y0, L, H, c.police and "\x27" .. c.police .. "\x27, " or ""), garde }                       -- entre guillemets : « 0xProto » serait refusé
  -- Gravé au couteau : un filet de lumière sous chaque lettre
  local function grave(y, taille, graisse, contenu)
    for _, x in ipairs({ { 1.8, mel(t.aubier, "#ffffff", .7) }, { 0, t.papier } }) do
      table.insert(s, string.format([[<text x="%.1f" y="%.1f" font-size="%d" font-weight="%d" fill="%s">%s</text>]], dos(330) + 2, y + x[1], taille, graisse, x[2], contenu))
    end
  end
  local message = enLignes(c.message)
  local y = 348 - 14 * #message
  local petite = r.VERROU_HORLOGE == "petite"
  if c.photo then table.insert(s, string.format([[<circle cx="%d" cy="160" r="46" fill="%s"/>]], X + 5, t.brun)) end
  grave(y, petite and 78 or c.police and 84 or 104, r.VERROU_HORLOGE == "fine" and 300 or 500, c.heure .. ":" .. c.minute)
  grave(y + 44, 23, 500, c.jour)
  grave(y + 74, 23, 400, (c.t.day == 1 and c.tr("1er", "1") or c.t.day) .. " " .. c.mois)
  for i, l in ipairs(message) do grave(y + 84 + 22 * i, 17, 500, l) end
  table.insert(s, lierre(t, c.t.hour, c.t.min) .. "</svg>")
  return table.concat(s)
end
return M
