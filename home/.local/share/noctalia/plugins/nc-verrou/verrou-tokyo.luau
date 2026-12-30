-- Écran de verrouillage du thème Tokyo, « L'immeuble d'en face » : les fenêtres allumées écrivent l'heure, l'enseigne donne la
-- date, le mot de passe se tape sur le rideau de fer de la boutique. Le fond d'écran reste visible autour.
local M = { largeur = 1200, hauteur = 960, photo = { x = 1016, y = 420, taille = 84 } }

-- Chaque chiffre : sept étages de cinq fenêtres
local CHIFFRES = {
  ["0"] = "01110100011000110001100011000101110", ["1"] = "00100011000010000100001000010001110",
  ["2"] = "01110100010000100010001000100011111", ["3"] = "11110000010000101110000010000111110",
  ["4"] = "00010001100101010010111110001000010", ["5"] = "11111100001111000001000011000101110",
  ["6"] = "01110100001000011110100011000101110", ["7"] = "11111000010001000100010000100001000",
  ["8"] = "01110100011000101110100011000101110", ["9"] = "01110100011000101111000010000101110",
}
local PAS = 34
local NUIT = "#1a1b26"                                 -- la palette Tokyo Night n'a que quatre teintes ici : son ambre et son cyan sont repris

local function rvb(c) return { tonumber(string.sub(c, 2, 3), 16), tonumber(string.sub(c, 4, 5), 16), tonumber(string.sub(c, 6, 7), 16) } end
local function mel(a, part, b)                         -- part de a dans b
  local x, y, c = rvb(a), rvb(b), "#"
  for i = 1, 3 do c = c .. string.format("%02x", math.floor(x[i] * part + y[i] * (1 - part) + .5)) end
  return c
end
local function clarte(c)
  local v = rvb(c)
  for i = 1, 3 do
    local x = v[i] / 255
    v[i] = x <= .04045 and x / 12.92 or ((x + .055) / 1.055) ^ 2.4
  end
  return .2126 * v[1] + .7152 * v[2] + .0722 * v[3]
end
local function contraste(a, b)
  local x, y = clarte(a), clarte(b)
  return (math.max(x, y) + .05) / (math.min(x, y) + .05)
end
local function majuscules(s) return (string.gsub(string.gsub(string.upper(s), "é", "É"), "û", "Û")) end
-- Les premières lettres d'un texte ; coupé : « … ». Ton message arrive déjà échappé : « &amp; » compte pour une lettre
local function debut(texte, place, suite)
  local l, i = {}, 1
  while i <= #texte do
    if #l == place then
      if suite then l[place] = "…" end
      break
    end
    local x = string.match(texte, "^&[#%w]+;", i) or string.match(texte, "^[^\128-\191][\128-\191]*", i) or string.sub(texte, i, i)
    table.insert(l, x)
    i = i + #x
  end
  return table.concat(l), #l
end
local function abrege(nom)                             -- LUN, DÉC ; MARS, JUIN, JUIL, AOÛT en entier ou presque
  local _, lettres = debut(nom, 5)
  return majuscules((debut(nom, (lettres < 5 or string.sub(nom, 1, 4) == "juil") and 4 or 3)))
end
local function hasard(x)                               -- toujours le même : les fenêtres des voisins ne changent pas
  local v = math.sin(x * 91.7) * 40000
  return v - math.floor(v)
end

function M.svg(c)
  local k = c.couleurs
  local papier, encre = string.lower(k.mSurface or NUIT), k.mOnSurface or "#c0caf5"
  local rouge, accent = k.mError or "#f7768e", k.mPrimary or "#7aa2f7"
  local bandeau = papier                               -- l'avis d'échec de Noctalia s'y écrit, en mError : clair si la palette est claire
  local filet, doux = k.mOutline, k.mSurfaceVariant
  if clarte(papier) > clarte(encre) then papier, encre, filet, doux = encre, papier, nil, nil end      -- la nuit, toujours
  while clarte(papier) > .1 do papier = mel("#000000", .2, papier) end    -- palette toute en teintes moyennes : sans cela, vif() ne finirait jamais
  filet, doux = filet or mel(encre, .16, papier), doux or mel(encre, .07, papier)
  local sombre = mel("#000000", .55, papier)
  if contraste(rouge, sombre) >= 4.5 then bandeau = sombre end
  local function vif(couleur)                          -- une lumière : assez claire pour porter un texte sombre
    while contraste(couleur, papier) < 4.5 do couleur = mel("#ffffff", .1, couleur) end
    return couleur
  end
  local ambre = papier == NUIT and "#e0af68" or vif(accent)
  local cyan = papier == NUIT and "#7dcfff" or vif(k.mTertiary or accent)
  local lum = mel("#ffffff", .45, encre)
  local mur, voisins = mel("#000000", .22, papier), mel("#000000", .48, papier)
  local arete, chaud = mel(filet, .8, papier), mel("#ffffff", .42, ambre)

  local s = {}
  local function p(modele, ...) table.insert(s, string.format(modele, ...)) end
  local function pave(x, y, l, h, fond, r, bord) p('<rect x="%.4g" y="%.4g" width="%d" height="%d" rx="%d" fill="%s"%s/>', x, y, l, h, r or 0, fond, bord and ' stroke="' .. bord .. '" stroke-width="1.5"' or "") end
  local function trait(d, couleur, epais) p('<path d="%s" stroke="%s" stroke-width="%s" fill="none"/>', d, couleur, epais) end
  -- Des fenêtres d'une même couleur : un seul tracé, dont le trait arrondit les coins
  local fenetres, ordre = {}, {}
  local function fenetre(couleur, x, y, l, h)
    if not fenetres[couleur] then
      fenetres[couleur] = {}
      table.insert(ordre, couleur)
    end
    table.insert(fenetres[couleur], string.format("M%.4g %.4gh%.4gv%.4gh-%.4gz", x + 1.5, y + 1.5, l - 3, h - 3, l - 3))
  end
  local function poser()
    for _, couleur in ipairs(ordre) do p('<path d="%s" fill="%s" stroke="%s" stroke-width="3" stroke-linejoin="round"/>', table.concat(fenetres[couleur]), couleur, couleur) end
    fenetres, ordre = {}, {}
  end

  p('<svg xmlns="http://www.w3.org/2000/svg" viewBox="200 40 1200 960"><defs>')
  p('<linearGradient id="mur"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>', mel("#000000", .08, papier), mur)
  p('<linearGradient id="feu" gradientUnits="userSpaceOnUse" x1="0" y1="116" x2="0" y2="150" spreadMethod="repeat"><stop offset="0" stop-color="%s"/><stop offset=".8" stop-color="%s"/></linearGradient>', mel("#ffffff", .3, chaud), chaud)
  p('<radialGradient id="halo"><stop offset="0" stop-color="%s" stop-opacity=".34"/><stop offset="1" stop-color="%s" stop-opacity="0"/></radialGradient>', ambre, ambre)
  p('<linearGradient id="rue"><stop offset="0" stop-color="%s" stop-opacity="0"/><stop offset=".22" stop-color="%s"/><stop offset=".78" stop-color="%s"/><stop offset="1" stop-color="%s" stop-opacity="0"/></linearGradient>', voisins, voisins, voisins, voisins)
  p('<filter id="flou" x="-.1" width="1.2" y="-.3" height="1.6"><feGaussianBlur stdDeviation="7 3"/></filter></defs>')

  -- Les immeubles voisins
  for _, v in ipairs({ { 330, 486, 204, 2 }, { 1066, 560, 214, 9 } }) do
    local x, y, l = v[1], v[2], v[3]
    pave(x, y, l, 944 - y, voisins)
    pave(x - 4, y - 6, l + 8, 8, mel(filet, .34, voisins))
    trait(string.format("M%.1f %dV944M%.1f %dV944", x + .5, y, x + l - .5, y), arete, ".5")
    for r = 0, math.floor((899 - y) / 30) do
      for i = 0, 4 do
        local a = hasard(v[4] + r * 7.3 + i * 3.1)
        fenetre(a > .86 and mel(ambre, .46, voisins) or a > .8 and mel(cyan, .34, voisins) or mel(filet, .3, voisins), x + 14 + i * (l - 20) / 5, y + 20 + r * 30, (l - 20) / 5 - 8, 15)
      end
    end
  end
  poser()

  -- Le toit, la tour
  trait("M600 98V52M592 62H608M595 72H605", arete, 3)
  trait("M938 86V98M992 86V98", arete, 2.5)
  pave(928, 52, 74, 34, mur, 4, arete)
  trait("M928 69H1002", arete, 2.5)
  pave(654, 72, 96, 26, mur, 2, arete)
  local grille = { "M524 80H1076M524 89H1076" }
  for i = 0, 23 do table.insert(grille, string.format("M%d 80V98", 524 + i * 24)) end
  trait(table.concat(grille), mel(filet, .6, voisins), 1.5)
  pave(530, 98, 540, 846, "url(#mur)")
  pave(524, 96, 552, 9, mel(filet, .62, papier), 2)
  trait("M530.75 112V944M1069.25 112V944", arete, 1.5)
  p('<ellipse cx="800" cy="265" rx="268" ry="180" fill="url(#halo)"/><ellipse cx="800" cy="537" rx="268" ry="180" fill="url(#halo)"/>')

  -- Les fenêtres : vingt étages de quinze ; l'heure du 2e au 8e, les minutes du 10e au 16e
  local eteinte = mel(filet, .42, papier)
  local large, haute = 28, 26
  if c.reglages.VERROU_HORLOGE == "petite" then large, haute = 20, 18 elseif c.reglages.VERROU_HORLOGE == "fine" then large = 14 end
  for r = 0, 19 do
    if c.message == "" or r < 17 or r > 18 then
      local nombre, etage = nil, nil
      if r >= 1 and r <= 7 then nombre, etage = c.heure, r - 1 elseif r >= 9 and r <= 15 then nombre, etage = c.minute, r - 9 end
      for i = 0, 14 do
        local x, y, a = 548 + i * PAS, 116 + r * PAS, hasard(r * 5.7 + i * 2.3)
        fenetre(not nombre and a > .86 and mel(ambre, .24, mur) or eteinte, x, y, 28, 26)
        if not nombre and a > .62 and a <= .86 then fenetre(mel(filet, .7, mur), x, y, 28, 9 + a * 8) end
        local j = i < 7 and i - 2 or i - 8                -- la colonne dans le chiffre des dizaines, puis dans celui des unités
        if nombre and j >= 0 and j < 5 then
          local dessin = CHIFFRES[string.sub(nombre, i < 7 and 1 or 2, i < 7 and 1 or 2)]
          if string.sub(dessin, etage * 5 + j + 1, etage * 5 + j + 1) == "1" then fenetre("url(#feu)", x + (28 - large) / 2, y + (26 - haute) / 2, large, haute) end
        end
      end
    end
  end
  poser()

  -- La boutique : bandeau, néon, rideau de fer, cadre du mot de passe
  pave(522, 810, 556, 48, bandeau, 4, arete)
  pave(540, 865, 520, 79, doux)
  local lames = {}
  for y = 873, 943, 8 do table.insert(lames, string.format("M540 %dH1060", y)) end
  trait(table.concat(lames), mel("#000000", .34, doux), 2)
  pave(540, 861, 520, 4, lum, 2)
  trait("M540 865V944M1060 865V944", mel(filet, .8, papier), 6)
  pave(614, 872, 372, 54, mel("#000000", .3, papier), 12, filet)

  -- L'enseigne debout : le jour, sa date, le mois
  local mienne = c.police and "'" .. c.police .. "', " or ""       -- entre guillemets : « 0xProto » serait refusé
  trait("M1068 214H1092M1068 330H1092M1068 446H1092", mel(encre, .5, papier), 6)
  pave(1084, 188, 120, 292, voisins, 8, arete)
  p('<g font-family="%sNC Rond, Inter, sans-serif" font-weight="800" text-anchor="middle" fill="%s">', mienne, papier)
  for _, e in ipairs({ { 196, 82, vif(rouge), abrege(c.jour), 37 }, { 282, 104, lum, tostring(c.t.day), 66 }, { 390, 82, cyan, abrege(c.mois), 37 } }) do
    local _, lettres = debut(e[4], 9)
    local taille = lettres > 3 and 31 or e[5]
    pave(1092, e[1], 104, e[2], e[3], 4)
    p('<text x="1144" y="%.1f" font-size="%d">%s</text>', e[1] + e[2] / 2 + taille * .355, taille, e[4])
  end
  p("</g>")

  if c.message ~= "" then                              -- ton message : un afficheur à la place de deux étages
    pave(546, 694, 508, 60, mel("#000000", .68, papier), 6, filet)
    local texte, lettres = debut(c.message, 54, true)
    p('<text x="800" y="%d" font-family="%sNC Quai, JetBrains Mono, monospace" font-size="%d" text-anchor="middle" fill="%s">%s</text>', lettres > 40 and 730 or 732, mienne, lettres > 40 and 18 or 24, ambre, texte)
  end
  if c.photo then                                      -- ta photo : un panneau rond sur le toit d'à côté
    trait("M1242 540V556M1274 540V556", arete, 4)
    p('<circle cx="1258" cy="502" r="47" fill="%s" stroke="%s" stroke-width="3"/>', voisins, vif(accent))
  end

  -- La rue mouillée et ses reflets ; la batterie s'y écrit
  pave(200, 944, 1200, 56, "url(#rue)")
  trait("M330 944.75H1280", arete, 1.5)
  p('<g filter="url(#flou)">')
  for _, r in ipairs({ { 626, ambre }, { 704, ambre }, { 884, ambre }, { 956, ambre }, { 1096, vif(rouge) }, { 1130, lum }, { 1164, cyan } }) do
    for i = 0, 2 do p('<rect x="%d" y="946" width="24" height="%d" fill="%s" fill-opacity=".17"/>', r[1], 48 - 15 * i, r[2]) end
  end
  p("</g></svg>")
  return table.concat(s)
end
return M
