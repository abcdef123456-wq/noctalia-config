-- Écran de verrouillage du thème Sakura, « Kakejiku » : un rouleau suspendu. L'heure en est l'œuvre ; le mot de passe se tape
-- dans le tissu du bas (le champ lui-même est celui de Noctalia, posé dessus par verrou-sakura.json).
local M = { largeur = 520, hauteur = 930, photo = { x = 121, y = 726, taille = 28 } }

local function meler(a, b, part)                       -- « part » de a dans b
  local s = "#"
  for i = 2, 6, 2 do
    local x, y = tonumber(string.sub(a, i, i + 1), 16), tonumber(string.sub(b, i, i + 1), 16)
    s = s .. string.format("%02x", math.floor(x * part + y * (1 - part) + .5))
  end
  return s
end

-- Ton message, sur deux lignes au plus. Il arrive déjà échappé : « &amp; » compte pour une lettre
local LIGNE = 34
local function mesurer(s)                              -- largeur en lettres moyennes ; et ce qui tient sur une ligne
  local n, tient, i = 0, "", 1
  while i <= #s do
    local l = string.match(s, "^&[#%w]+;", i) or string.match(s, "^[^\128-\191][\128-\191]*", i) or string.sub(s, i, i)
    n = n + (string.sub(l, 1, 1) ~= "&" and #l > 2 and 2 or string.match(l, "^[%u@%%]") and 1.4 or 1)
    if n <= LIGNE - 1 then tient = tient .. l end
    i = i + #l
  end
  return n, n <= LIGNE and s or tient .. "…"
end
local function enLignes(message)
  local lignes = {}
  for mot in string.gmatch(message, "%S+") do
    local n = #lignes
    if n > 0 and (n == 2 or mesurer(lignes[n] .. " " .. mot) <= LIGNE) then lignes[n] = lignes[n] .. " " .. mot
    else lignes[n + 1] = mot end
  end
  for i, l in ipairs(lignes) do
    local _, tient = mesurer(l)
    lignes[i] = tient
  end
  return lignes
end

function M.svg(c)
  local k, horloge = c.couleurs, c.reglages.VERROU_HORLOGE
  local papier, encre, accent = k.mSurface or "#fff8f5", k.mOnSurface or "#451d29", k.mPrimary or "#a32f57"
  local rose, filet = k.mSurfaceVariant or "#fde4ec", k.mOutline or "#efc9d4"
  local corps = (horloge == "petite" and 128 or 172) * (c.police and .8 or 1)          -- une autre police peut être plus large
  local date = c.police and 20 or 24
  -- Le message prend place entre l'œuvre et le mot de passe : l'œuvre remonte d'autant. Dessous, le tissu reste libre :
  -- Noctalia y écrit « Verr. Maj. » et « Échec de l'authentification »
  local message = enLignes(c.message)
  local bande = #message > 0 and 13 + 17 * #message or 0
  local haut = #message > 0 and -bande - 12 or 0

  local s = {}
  local function p(modele, ...) table.insert(s, string.format(modele, ...)) end
  local function rect(x, y, l, h, couleur, plus) p('<rect x="%s" y="%s" width="%s" height="%s" fill="%s" %s/>', x, y, l, h, couleur, plus or "") end
  local function texte(x, y, taille, couleur, plus, contenu)
    p('<text x="%s" y="%s" font-size="%s" fill="%s" %s>%s</text>', x, y, taille, couleur, plus, contenu)
  end
  p('<svg xmlns="http://www.w3.org/2000/svg" viewBox="-90 0 520 930" font-weight="600" font-family="%sNC Serif JP, Noto Serif CJK JP, Noto Serif, serif">',
    c.police and "'" .. c.police .. "', " or "")
  -- Motif du tissu : asanoha, la feuille de chanvre
  p('<defs><filter id="o" filterUnits="userSpaceOnUse" x="-90" y="0" width="520" height="930"><feGaussianBlur stdDeviation="21"/></filter>'
    .. '<pattern id="a" width="36" height="20.8" patternUnits="userSpaceOnUse" patternTransform="scale(1.25)"><path fill="none" stroke="%s" d="'
    .. 'M0 0L18 10.4L36 0M0 20.8L18 10.4L36 20.8M18 0V20.8M0 0V20.8M0 0L6 10.4L0 20.8M36 0L30 10.4L36 20.8M18 10.4L6 10.4M18 10.4L30 10.4"/></pattern></defs>',
    meler(accent, rose, .22))
  p('<path filter="url(#o)" fill-opacity=".33" d="M0 80H340V96H336V826H366V855H-26V826H4V96H0Z"/>')

  -- Le cordon, le tissu et ses deux rubans
  p('<path d="M62 62L170 8L278 62" fill="none" stroke="%s" stroke-width="2.5"/><circle cx="170" cy="7" r="5" fill="%s"/>', encre, encre)
  rect(4, 64, 332, 752, rose)
  rect(4, 64, 332, 752, "url(#a)")
  for _, x in ipairs({ 92.5, 231.5 }) do rect(x, 69.5, 16, 112 + haut, papier, 'stroke="' .. filet .. '"') end
  rect(0, 58, 340, 11, meler(encre, papier, .8), 'rx="3"')

  -- L'œuvre : l'heure, la date et le sceau
  rect(36, 195 + haut, 268, 446, papier)
  rect(36, 180 + haut, 268, 15, accent)
  rect(36, 641 + haut, 268, 11, accent)
  local trait = 'text-anchor="middle"' .. (horloge ~= "fine" and "" or c.police and ' font-weight="400"'
    or ' font-weight="400" font-family="NC Serif JP Fin, Noto Serif CJK JP, Noto Serif, serif"')
  for i, x in ipairs({ c.heure, c.minute }) do texte(170, haut + 125.4 + 166 * i + corps * .349, corps, encre, trait, x) end
  texte(58, 577 + haut, date, encre, "", c.jour)
  texte(58, 608 + haut, date, encre, "", c.tr((c.t.day == 1 and "1er" or c.t.day) .. " " .. c.mois, c.mois .. " " .. c.t.day))
  rect(246, 565 + haut, 42, 42, accent, 'rx="6"')
  texte(267, 597 + haut, 29, k.mOnPrimary or "#ffffff", 'text-anchor="middle" style="font-family:\'NC Serif JP\',\'Noto Serif CJK JP\',\'Noto Sans CJK JP\',serif"', "桜")

  -- Ton message : une bande de papier cousue au tissu
  if #message > 0 then
    rect(36.5, 646.5 - bande, 267, bande, papier, string.format('rx="3" stroke="%s"', filet))
    for i, l in ipairs(message) do texte(170, 648.5 - bande + 17 * i, 14, encre, 'text-anchor="middle"', l) end
  end

  -- La place du mot de passe : le cadenas (ou ta photo), le champ de Noctalia, puis son œil. Le champ garde sa taille sur
  -- un petit écran (208 × 38) : d'où cette largeur
  rect(24.5, 716.5, 291, 47, papier, string.format('rx="23.5" stroke="%s"', filet))
  if not c.photo then
    p('<path fill="%s" fill-rule="evenodd" d="M38.5 737.5a2 2 0 0 1 2-2h.5v-2.500a4 4 0 0 1 8 0v2.500h.5a2 2 0 0 1 2 2v8.500a2 2 0 0 1 -2 2h-9a2 2 0 0 1 -2 -2zM43 735.500h4v-2.500a2 2 0 0 0 -4 0zM45 740a1.700 1.700 0 1 0 .01 0z"/>', c.accentTexte or accent)
  end

  -- La baguette du bas
  rect(-8, 808, 356, 21, meler(rose, "#000000", .84), 'rx="4"')
  for _, x in ipairs({ -26, 346 }) do rect(x, 804, 20, 29, meler(encre, papier, .84), 'rx="4"') end
  p("</svg>")
  return table.concat(s)
end
return M
