-- Écran de verrouillage du thème Matrice : l'année en points. Une rangée par mois, un point par jour ; aujourd'hui porte la
-- couleur, et l'heure s'écrit dans les points d'avril à octobre. Dessous, la date et le mot de passe ; le fond d'écran reste visible.
local M = { largeur = 1048, hauteur = 760, photo = { x = 482, y = 18, taille = 84 } }

-- Chaque chiffre : sept rangées de cinq points
local CHIFFRES = {
  ["0"] = "01110 10001 10001 10001 10001 10001 01110", ["1"] = "00100 01100 00100 00100 00100 00100 01110",
  ["2"] = "01110 10001 00001 00110 01000 10000 11111", ["3"] = "01110 10001 00001 00110 00001 10001 01110",
  ["4"] = "00010 00110 01010 10010 11111 00010 00010", ["5"] = "11111 10000 11110 00001 00001 10001 01110",
  ["6"] = "01110 10000 10000 11110 10001 10001 01110", ["7"] = "11111 00001 00010 00100 01000 01000 01000",
  ["8"] = "01110 10001 10001 01110 10001 10001 01110", ["9"] = "01110 10001 10001 01111 00001 00001 01110",
}
local PAS = 30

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
-- Ton message, sur une ligne. Il arrive déjà échappé : « &amp; » compte pour une lettre
local function ligne(message, place)
  local l, i = {}, 1
  while i <= #message do
    if #l == place then
      l[place] = "…"
      break
    end
    local x = string.match(message, "^&[#%w]+;", i) or string.match(message, "^[^\128-\191][\128-\191]*", i) or string.sub(message, i, i)
    table.insert(l, x)
    i = i + #x
  end
  return table.concat(l)
end

function M.svg(c)
  local k = c.couleurs
  local papier, encre = k.mSurface or "#050a06", k.mOnSurface or "#d6ffe0"
  local touche = papier                                -- le module du mot de passe : l'avis d'échec de Noctalia s'y écrit
  -- Palette claire : le tableau reste noir, la batterie s'y écrit en blanc
  if clarte(papier) > clarte(encre) then papier, encre = encre, papier end
  if contraste(k.mError or encre, papier) >= 4.5 then touche = papier end
  local sec, filet = mel(encre, .68, papier), mel(encre, .2, papier)
  local accent = k.mPrimary or encre
  for _ = 1, 20 do
    if contraste(accent, papier) >= 3 then break end
    accent = mel(encre, .1, accent)
  end

  local s = {}
  local function p(modele, ...) table.insert(s, string.format(modele, ...)) end
  p('<svg xmlns="http://www.w3.org/2000/svg" viewBox="276 120 1048 760">')
  local function module(x, y, l, h, fond, bord)
    for i = 0, 4 do
      local b = 18 - 4 * i
      p('<rect x="%d" y="%d" width="%d" height="%d" rx="%d" fill="#000" fill-opacity=".07"/>', x - b, y + 5 - b, l + 2 * b, h + 2 * b, 18 + b)
    end
    p('<rect x="%.1f" y="%.1f" width="%d" height="%d" rx="18" fill="%s" stroke="%s"/>', x + .5, y + .5, l - 1, h - 1, fond, bord)
  end
  module(300, 236, 1000, 400, papier, filet)
  module(300, 644, 496, 120, papier, filet)
  module(804, 644, 496, 120, touche, touche == papier and filet or mel(papier, .2, touche))

  -- Des points à la suite, dans une rangée : un seul trait en pointillé
  local traits = {}
  local function points(sorte, mois, debut, fin)
    if fin >= debut then traits[sorte] = (traits[sorte] or "") .. string.format("M%d %dh%d.02", 365 + (debut - 1) * PAS, 271 + (mois - 1) * PAS, (fin - debut) * PAS) end
  end
  local function tracer(sorte, rayon, couleur)
    if traits[sorte] then p('<path d="%s" stroke="%s" stroke-width="%.1f" stroke-linecap="round" stroke-dasharray=".01 29.99"/>', traits[sorte], couleur, 2 * rayon) end
  end
  local an = c.t.year
  local bissextile = an % 4 == 0 and (an % 100 ~= 0 or an % 400 == 0)
  for m, jours in ipairs({ 31, bissextile and 29 or 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }) do
    local passes = m < c.t.month and jours or m == c.t.month and c.t.day - 1 or 0
    points("passe", m, 1, passes)
    points("avenir", m, m == c.t.month and c.t.day + 1 or passes + 1, jours)
  end
  local colonne = 4
  for i, texte in ipairs({ c.heure, c.minute }) do
    for chiffre in string.gmatch(texte, "%d") do
      local mois = 4
      for rangee in string.gmatch(CHIFFRES[chiffre], "%d+") do
        for debut, fin in string.gmatch(rangee, "()1+()") do points("heure", mois, colonne + debut - 1, colonne + fin - 2) end
        mois = mois + 1
      end
      colonne = colonne + 6
    end
    if i == 1 then
      points("heure", 6, colonne, colonne)
      points("heure", 8, colonne, colonne)
      colonne = colonne + 2
    end
  end
  points("jour", c.t.month, c.t.day, c.t.day)
  local rayon = ({ fine = 9.5, petite = 11.5 })[c.reglages.VERROU_HORLOGE] or 13.6
  tracer("passe", 5.4, mel(sec, .62, papier))
  tracer("avenir", 2, sec)
  tracer("heure", rayon, encre)
  tracer("jour", 13.6, accent)

  local mienne = c.police and "'" .. c.police .. "', " or ""       -- entre guillemets : « 0xProto » serait refusé
  p('<g font-family="%sJetBrains Mono, monospace" font-weight="700" fill="%s" font-size="14" text-anchor="middle">', mienne, sec)
  for m = 1, 12 do p('<text x="330" y="%d">%s</text>', 276 + (m - 1) * PAS, string.sub("JFMAMJJASOND", m, m)) end
  p('</g><text x="325" y="705" font-family="%sNC Doto, Doto, JetBrains Mono, monospace" font-size="48" fill="%s">%s</text>', mienne, encre, majuscules(c.jour))
  p('<g font-family="%sJetBrains Mono, monospace" font-weight="500"><text x="328" y="739" font-size="16" fill="%s">%s %s %d</text>', mienne, sec,
    c.tr(c.t.day == 1 and "1er" or tostring(c.t.day), tostring(c.t.day)), majuscules(c.mois), an)
  if c.message ~= "" then
    module(300, 772, 1000, 52, papier, filet)
    p('<text x="800" y="804" font-size="17" text-anchor="middle" fill="%s">%s</text>', encre, ligne(c.message, 90))
  end
  p("</g>")
  if c.photo then                                      -- ta photo, au-dessus : une planète cerclée de points
    p('<circle cx="800" cy="180" r="50" fill="%s" stroke="%s" stroke-width="5" stroke-linecap="round" stroke-dasharray=".01 8.717"/>', papier, accent)
  end
  p("</svg>")
  return table.concat(s)
end
return M
