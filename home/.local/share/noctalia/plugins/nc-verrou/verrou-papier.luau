-- Écran de verrouillage du thème Papier : un bloc éphéméride. Le jour, l'heure, la date, puis la ligne du mot de passe
-- (le champ lui-même est celui de Noctalia, posé dessus par verrou-papier.json).
local M = { largeur = 590, hauteur = 820, photo = { x = 264, y = 112, taille = 62 } }

-- Ton message, sur trois lignes au plus. Il arrive déjà échappé : « &amp; » compte pour une lettre
local LIGNE, LIGNES = 41, 3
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

-- L'accent d'un fond clair peut être trop pâle pour se lire sur le papier : foncé vers l'encre jusqu'à 4,5 de contraste
local function part(c, i) return tonumber(string.sub(c, 2 * i, 2 * i + 1), 16) end
local function clarte(c)
  local n = 0
  for i, poids in ipairs({ .2126, .7152, .0722 }) do
    local v = part(c, i) / 255
    n = n + poids * (v <= .04045 and v / 12.92 or ((v + .055) / 1.055) ^ 2.4)
  end
  return n + .05
end
local function lisible(accent, encre, papier)
  local c, fond = accent, clarte(papier)
  for pas = 1, 10 do
    if math.max(clarte(c), fond) / math.min(clarte(c), fond) >= 4.5 then return c end
    c = "#"
    for i = 1, 3 do c = c .. string.format("%02x", math.floor(part(accent, i) + (part(encre, i) - part(accent, i)) * pas / 10 + .5)) end
  end
  return c
end

function M.svg(c)
  local k, r = c.couleurs, c.reglages
  local papier, encre = k.mSurface or "#f5efdf", k.mOnSurface or "#1c1a17"
  local accent = lisible(k.mPrimary or "#8b1a1a", encre, papier)
  local sec, filet = k.mOnSurfaceVariant or "#5c5548", k.mOutline or "#c9bf9f"
  local mienne = c.police and "'" .. c.police .. "', " or ""       -- entre guillemets : « 0xProto » serait refusé
  local corps = r.VERROU_HORLOGE == "petite" and 120 or c.police and 130 or 164        -- une autre police peut être plus large
  local message = enLignes(c.message)
  local haut = 120 - 30 * #message                      -- le message agrandit le bloc par le haut : le mot de passe ne bouge pas
  M.photo.y = haut - 8

  local s = {}
  local function p(modele, ...) table.insert(s, string.format(modele, ...)) end
  local function texte(x, y, taille, couleur, plus, contenu)
    p('<text x="%s" y="%s" font-size="%d" fill="%s" %s>%s</text>', x, y, taille, couleur, plus, contenu)
  end
  p('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 590 820" text-anchor="middle" font-family="%sNC Papier, Noto Serif, serif">', mienne)
  p('<filter id="o" filterUnits="userSpaceOnUse" x="0" y="0" width="590" height="820"><feGaussianBlur stdDeviation="24"/></filter>')
  p('<rect x="77" y="%d" width="436" height="%d" fill="#000" fill-opacity=".27" filter="url(#o)"/>', haut + 20, 720 - haut)

  -- Les feuilles, puis la reliure
  for i, bas in ipairs({ 720, 713, 706 }) do
    p('<rect x="%s" y="%d" width="%d" height="%d" fill="%s" stroke="%s"/>', 89.5 - 3 * i, haut + 40, 411 + 6 * i, bas - haut - 40, papier, filet)
  end
  p('<rect x="74" y="%d" width="442" height="46" rx="3" fill="%s"/>', haut, encre)
  for _, x in ipairs({ 166, 424 }) do p('<circle cx="%d" cy="%d" r="8" fill="%s"/>', x, haut + 23, papier) end
  if c.photo then p('<circle cx="295" cy="%d" r="35" fill="%s"/>', haut + 23, encre) end
  p('<path d="M88 %dh414" stroke="%s" stroke-width="2" stroke-dasharray="3 6"/>', haut + 52, filet)

  -- La page du jour
  texte(294, haut + 105, 44, accent, 'font-weight="700" letter-spacing="2.6" font-family="' .. mienne .. 'NC Papier Titre, Noto Serif, serif"', string.upper(c.jour))
  texte(295, haut + 267 - (164 - corps) * .35, corps, encre, string.format('font-weight="%d" letter-spacing="%.1f" font-family="%sNC Papier Titre, Noto Serif, serif"',
    r.VERROU_HORLOGE == "fine" and 400 or 600, c.police and 0 or -.035 * corps, mienne), c.heure .. ":" .. c.minute)
  texte(295, haut + 341.5, 34, encre, 'font-weight="600" letter-spacing="-.2"',
    c.tr((c.t.day == 1 and "1er" or c.t.day) .. " " .. c.mois .. " " .. c.t.year, c.mois .. " " .. c.t.day .. ", " .. c.t.year))
  texte(295, haut + 387, 20, sec, 'font-style="italic"', c.tr("semaine ", "week ") .. c.semaine .. c.tr(", jour ", ", day ") .. c.t.yday)
  for i, l in ipairs(message) do texte(295, haut + 394 + 30 * i, 20, encre, 'font-style="italic"', l) end

  -- La place du mot de passe. Le champ de Noctalia dit déjà « Mot de passe » quand il est vide ; il garde 38 px, et son
  -- « Échec de l'authentification » s'écrit 61 px plus haut, quelle que soit l'échelle : rien d'autre entre ces deux traits
  p('<path d="M116 540h358" stroke="%s" stroke-width="1.5"/>', encre)
  p('<path d="M116 679h358" stroke="%s" stroke-width="1.5" stroke-dasharray="1.5 5"/></svg>', encre)
  return table.concat(s)
end
return M
