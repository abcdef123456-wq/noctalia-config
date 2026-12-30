-- Écran de verrouillage du thème Dracula : une rosace de vitrail qui donne l'heure. Douze verrières pour les heures, celle de
-- maintenant est éclairée ; soixante petits jours ronds pour les minutes, allumés quand elles sont passées. Le mot de passe se
-- tape dans le socle. L'image commence à 52, 24 de la maquette.
local M = { largeur = 800, hauteur = 966, photo = { x = 370, y = 264, taille = 60 } }

local function part(c, i) return tonumber(string.sub(c, 2 * i, 2 * i + 1), 16) end
local function melange(a, dose, b)
  local c = "#"
  for i = 1, 3 do c = c .. string.format("%02x", math.floor(part(a, i) * dose + part(b, i) * (1 - dose) + .5)) end
  return c
end
local function clair(c) return .3 * part(c, 1) + .59 * part(c, 2) + .11 * part(c, 3) end
local function polaire(angle, r) return math.cos(math.rad(angle)) * r, math.sin(math.rad(angle)) * r end

-- La lumière : le jaune du thème ou, quand les couleurs suivent le fond d'écran, l'orange et le jaune de l'île
local function lumieres(r)
  if r.ILE_COULEURS ~= "fond" then return "#f1fa8c", "#f1fa8c" end
  local lu, json = pcall(function() return noctalia.readFile(noctalia.expandPath("~/.config/nc/palette-ile.json")) end)
  json = lu and type(json) == "string" and json or ""
  return string.match(json, '"orange"%s*:%s*"(#%x%x%x%x%x%x)"') or "#f1fa8c", string.match(json, '"jaune"%s*:%s*"(#%x%x%x%x%x%x)"') or "#f1fa8c"
end

-- Ton message, gravé sur une plaque accrochée sous le socle, en une ou deux lignes. Il arrive déjà échappé : « &amp; » compte
-- pour une lettre
local LIGNE = 58
local function mesurer(s)                              -- largeur en lettres (chinois, emoji : 2,5) ; et ce qui tient, avec « … »
  local n, tient, i = 0, "", 1
  while i <= #s do
    local l = string.match(s, "^&[#%w]+;", i) or string.match(s, "^[^\128-\191][\128-\191]*", i) or string.sub(s, i, i)
    n = n + ((#l > 2 and string.sub(l, 1, 1) ~= "&") and 2.5 or string.match(l, "^[%u@%%]") and 1.5 or 1)
    if n <= LIGNE - 1 then tient = tient .. l end
    i = i + #l
  end
  return n, n <= LIGNE and s or tient .. "…"
end
local function enLignes(message)
  local l, large, total = {}, 0, mesurer(message)
  local limite = total > LIGNE and math.min(LIGNE, total / 2 + 6) or LIGNE      -- deux lignes à peu près égales
  for mot in string.gmatch(message, "%S+") do
    local essai = l[#l] and l[#l] .. " " .. mot
    if essai and (#l == 2 or mesurer(essai) <= limite) then l[#l] = essai else table.insert(l, mot) end
  end
  for i, x in ipairs(l) do
    local n, tient = mesurer(x)
    l[i], large = tient, math.max(large, math.min(n, LIGNE))
  end
  return l, large
end

function M.svg(c)
  local k, r = c.couleurs, c.reglages
  local papier, encre, sec = k.mSurface or "#282a36", k.mOnSurface or "#f8f8f2", k.mOnSurfaceVariant or "#d6d8e0"
  local bois, ecrit = papier, encre                     -- le socle garde le papier du thème : le mot de passe s'écrit à son encre
  if clair(papier) > clair(encre) then                  -- un vitrail se voit de nuit : pierre toujours sombre
    bois = melange(papier, .2, "#ffffff")               -- et socle plus clair : l'échec s'y écrit dans le rouge de Noctalia
    papier, encre, sec = encre, papier, melange(papier, .8, encre)
  end
  local filet = melange(k.mOutline or "#5a5e77", .8, papier)
  local v0, v1, v2 = k.mPrimary or "#bd93f9", k.mSecondary or "#ff79c6", k.mTertiary or "#8be9fd"
  local lueur, v5 = lumieres(r)
  local function noir(couleur, dose) return melange(couleur, dose, "#000000") end
  local pierre, bord, creux = melange(filet, .62, papier), melange(sec, .50, papier), noir(papier, .42)
  local function eteint(couleur, dose) return melange(couleur, dose, creux) end
  local police = c.police and "'" .. c.police .. "', " or ""       -- entre guillemets : « 0xProto » serait refusé
  local message, large = enLignes(c.message)

  local s = {}
  local function p(modele, ...) table.insert(s, string.format(modele, ...)) end
  p('<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="52 24 800 966" text-anchor="middle" font-family="%sNC Grenze, Noto Serif, serif">', police)
  p('<defs><filter id="o" x="-20%%" y="-20%%" width="140%%" height="140%%"><feGaussianBlur stdDeviation="16"/></filter><filter id="l" x="-60%%" y="-60%%" width="220%%" height="220%%"><feGaussianBlur stdDeviation="13"/></filter>')
  p('<radialGradient id="n"><stop stop-color="%s"/><stop offset="1" stop-color="%s"/></radialGradient>', noir(papier, .86), noir(papier, .55))
  p('<path id="v" d="M-29 -156L-54 -243C-53 -264 -26 -278 0 -297C26 -278 53 -264 54 -243L29 -156Q0 -164 -29 -156Z"/><clipPath id="d"><use xlink:href="#v"/></clipPath></defs>')

  -- La pierre
  p('<g transform="translate(452 408)"><circle r="342" cy="14" fill="#000" fill-opacity=".55" filter="url(#o)"/><circle r="344" fill="%s"/><circle r="343" fill="none" stroke="%s" stroke-width="2"/>', pierre, bord)
  p('<circle r="337" fill="none" stroke="%s" stroke-width="1.5" stroke-opacity=".7"/><circle r="306" fill="none" stroke="%s" stroke-width="2" stroke-opacity=".8"/><circle r="303.6" fill="none" stroke="%s" stroke-width="1.2" stroke-opacity=".7"/>', creux, creux, bord)

  -- Les minutes
  for i = 0, 59 do
    local x, y = polaire(i * 6 - 90, 321.5)
    local grand = i % 5 == 0 and 2 or 0
    p('<circle cx="%.1f" cy="%.1f" r="%d" fill="%s"/><circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s"/>', x, y, 10 + grand, creux, x, y, 7.4 + grand,
      i == c.t.min and lueur or i < c.t.min and eteint(v0, .80) or eteint(v0, .17))
  end

  -- Une verrière, et ce qui sépare les verres : le plomb
  local plomb = string.format('stroke="%s" stroke-width="3" stroke-linejoin="round"', creux)
  local function verriere(i, allumee)
    local a, b, f = i % 2 == 1 and v2 or v0, v1, i % 2 == 1 and v0 or v2
    local function verre(couleur, dose) return allumee and melange(couleur, dose or .86, encre) or eteint(couleur, dose and dose * .56 or .48) end
    p('<g transform="rotate(%d)">', i * 30)
    if allumee then p('<use xlink:href="#v" fill="%s" fill-opacity=".85" filter="url(#l)"/>', lueur) end
    p('<use xlink:href="#v" fill="none" stroke="%s" stroke-width="12" stroke-linejoin="round"/><use xlink:href="#v" fill="%s" stroke="%s" stroke-width="7" stroke-linejoin="round"/>', melange(bord, .62, pierre), creux, creux)
    p('<g clip-path="url(#d)"><rect x="-60" y="-300" width="120" height="150" fill="%s"/><path d="M-60 -150L0 -196L60 -150Z" fill="%s" %s/><path d="M-70 -262L0 -240L70 -262V-310H-70Z" fill="%s" %s/>', verre(a), verre(b, .72), plomb, verre(f, .8), plomb)
    p('<path d="M0 -240L-20 -300H20Z" fill="%s" %s/><path d="M-60 -205L-24 -218M60 -205L24 -218M0 -196V-150" fill="none" %s/>', allumee and lueur or eteint(v5, .34), plomb, plomb)
    p('<circle cy="-218" r="24" fill="%s" %s/><circle cy="-218" r="15.5" fill="%s" %s/>', allumee and lueur or eteint(v5, .36), plomb, verre(b, .92), plomb)
    for _, d in ipairs({ 45, 135, 225, 315 }) do
      local x, y = polaire(d, 15.5)
      p('<path d="M%.1f %.1fL%.1f %.1f" %s/>', x, y - 218, x * 1.55, y * 1.55 - 218, plomb)
    end
    p('</g></g>')
  end
  local heure = c.t.hour % 12
  for i = 0, 11 do
    if i ~= heure then verriere(i, false) end
  end
  for i = 0, 11 do                                       -- les petits jours en quatre-feuilles, entre les verrières
    local x, y = polaire(i * 30 - 75, 281)
    local d = ""
    for quart = 0, 3 do
      local a, b = polaire(quart * 90 + i * 30, 6.6)
      d = d .. string.format("M%.1f %.1fa7 7 0 1 0 14 0a7 7 0 1 0 -14 0Z", x + a - 7, y + b)
    end
    p('<path d="%s" fill="%s" stroke="%s" stroke-width="5"/><path d="%s" fill="%s"/><circle cx="%.1f" cy="%.1f" r="4.4" fill="%s" stroke="%s" stroke-width="2"/>', d, creux, creux, d, eteint(v1, .5), x, y, eteint(v5, .6), creux)
  end
  verriere(heure, true)

  -- L'œil de la rosace : l'heure et la date
  p('<circle r="149" fill="%s"/><circle r="148" fill="none" stroke="%s" stroke-width="1.6"/><circle r="137" fill="url(#n)"/>', pierre, bord)
  for i = 0, 23 do
    local x, y = polaire(i * 15, 133)
    p('<circle cx="%.1f" cy="%.1f" r="2.6" fill="%s"/>', x, y, bord)
  end
  p('<circle r="126" fill="none" stroke="%s" stroke-width="1.2"/>', melange(filet, .7, papier))
  local haut = c.photo and 18 or 0
  local taille = (r.VERROU_HORLOGE == "petite" and 78 or c.police and 82 or c.photo and 92 or 108)
  p('<text y="%.1f" font-size="%d" fill="%s" font-family="%sNC Gotique%s, NC Grenze, Noto Serif, serif">%s:%s</text>',
    haut + 20 - (108 - taille) * .3, taille, encre, police, r.VERROU_HORLOGE == "fine" and " Fine" or "", c.heure, c.minute)
  p('<text y="%d" font-size="24" font-weight="600" fill="%s">%s</text><text y="%d" font-size="24" fill="%s">%s</text>', haut + 60, encre, c.jour, haut + 87, sec, c.t.day == 1 and c.tr("1er ", "1 ") .. c.mois or c.t.day .. " " .. c.mois)
  p('</g>')

  -- Le socle, à l'arc de la pilule : la place du mot de passe
  local function arc(x, y, l, h, coin, retombee)
    local d, b, haut = x + l, y + h, y + .5 - retombee / 3
    return string.format("M%.1f %.1fC%.1f %.1f %.1f %.1f %.1f %.1fV%.1fQ%.1f %.1f %.1f %.1fH%.1fQ%.1f %.1f %.1f %.1fZ", x, y + retombee, x, haut, d, haut, d, y + retombee, b - coin, d, b, d - coin, b, x + coin, x, b, x, b - coin)
  end
  local moulure = melange(k.mOutline or "#5a5e77", .75, bois)
  p('<path d="%s" fill="#000" fill-opacity=".5" filter="url(#o)"/><path d="%s" fill="%s" stroke="%s"/><path d="%s" fill="none" stroke="%s" stroke-width="1.5"/>',
    arc(250.5, 778, 403, 135, 16, 46), arc(250.5, 768.5, 403, 135, 16, 46), bois, moulure, arc(257.5, 774.5, 389, 122, 11, 41), moulure)
  p('<rect x="293" y="840.5" width="270" height="39" rx="9" fill="%s"/>', melange(bois, bois == papier and .72 or .93, "#000000"))
  if #message > 0 then
    local l, h = math.max(200, math.min(700, large * (c.police and 11 or 7.8) + 56)), 14 + 23 * #message
    p('<g transform="translate(452 911)"><path d="M%.1f 0H%.1fq3 %.1f 11 %.1fq-8 %.1f -11 %.1fH%.1fq-3 %.1f -11 %.1fq8 %.1f 11 %.1fZ" fill="%s" stroke="%s"/>', 11 - l / 2, l / 2 - 11,
      h * .34, h / 2, h * .16, h / 2, 11 - l / 2, -h * .34, -h / 2, -h * .16, -h / 2, bois, moulure)
    for i, x in ipairs(message) do p('<text y="%d" font-size="20" fill="%s">%s</text>', 23 * i, ecrit, x) end
    p('</g>')
  end
  p('</svg>')
  return table.concat(s)
end
return M
