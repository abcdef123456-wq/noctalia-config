-- Écran de verrouillage du thème Clair neutre : une feuille debout, pliée au milieu. Les heures sont à gauche, à la lumière, les
-- minutes à droite, à l'ombre : le pli remplace les deux-points. Le champ de Noctalia se pose dans un creux du papier.
local M = { largeur = 940, hauteur = 660, photo = { x = 441, y = 68, taille = 58 } }

local function mix(a, b, part)                          -- « part » de a, le reste de b
  local c = "#"
  for i = 2, 6, 2 do
    c = c .. string.format("%02x", math.floor(tonumber(string.sub(a, i, i + 1), 16) * part + tonumber(string.sub(b, i, i + 1), 16) * (1 - part) + .5))
  end
  return c
end
local function clarte(c)
  return tonumber(string.sub(c, 2, 3), 16) + tonumber(string.sub(c, 4, 5), 16) + tonumber(string.sub(c, 6, 7), 16)
end

-- Ton message, sur deux lignes au plus. Il arrive déjà échappé : « &amp; » compte pour une lettre
local LIGNE = 72
local function mesurer(s)                               -- largeur en lettres moyennes ; et ce qui tient sur une ligne, avec « … »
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
    if essai and (#l == 2 or mesurer(essai) <= LIGNE) then l[#l] = essai else table.insert(l, mot) end
  end
  for i, x in ipairs(l) do
    local _, tient = mesurer(x)
    l[i] = tient
  end
  return l
end

function M.svg(c)
  local k, r = c.couleurs, c.reglages
  local papier, encre = k.mSurface or "#f4f5f7", k.mOnSurface or "#1f2933"
  local jour = clarte(papier) > clarte(encre)
  local teinte = jour and mix(encre, k.mPrimary or "#3b6ea8", .85) or "#000000"      -- celle des ombres
  local function lumiere(force) return mix("#ffffff", papier, jour and force or force * .1) end
  local function ombre(force) return mix(teinte, papier, jour and force or math.min(.6, force * 2)) end
  local police = (c.police and "'" .. c.police .. "', " or "") .. "Inter, Noto Sans, sans-serif"      -- entre guillemets : « 0xProto » serait refusé
  local message = enLignes(c.message)
  local bas = 716 + 22 * math.max(0, #message - 1)      -- la feuille s'allonge pour une deuxième ligne

  local s = {}
  local function p(modele, ...) table.insert(s, string.format(modele, ...)) end
  local function degrade(nom, attributs, ...)           -- place, couleur, place, couleur…
    p('<linearGradient id="%s" %s>', nom, attributs)
    local l = { ... }
    for i = 1, #l, 2 do p('<stop offset="%s" stop-color="%s"/>', l[i], l[i + 1]) end
    p('</linearGradient>')
  end
  p('<svg xmlns="http://www.w3.org/2000/svg" viewBox="330 180 940 660" font-family="%s">', police)
  for i, flou in ipairs({ 2.5, 7, 24, 34 }) do
    p('<filter id="f%d" filterUnits="userSpaceOnUse" x="330" y="180" width="940" height="660"><feGaussianBlur stdDeviation="%s"/></filter>', i, flou)
  end
  local COUCHE = 'x1="0" y1="0" x2="1" y2="0"'
  degrade("g", COUCHE, 0, ombre(.035), .6, lumiere(.5), 1, lumiere(1))
  degrade("d", COUCHE, 0, ombre(.19), .05, ombre(.145), .3, ombre(.075), 1, ombre(.03))
  degrade("c", 'x1="0" y1="0" x2="0" y2="1"', 0, ombre(.30), .22, ombre(.13), 1, ombre(.08))
  p('<linearGradient id="b" x1="0" y1="0" x2="0" y2="1"><stop offset=".45" stop-color="%s" stop-opacity="0"/><stop offset=".7" stop-color="%s" stop-opacity=".6"/></linearGradient>', lumiere(1), lumiere(1))

  -- Les ombres portées, puis les deux pages
  local gauche = string.format("M800 236L446 246.5Q430 247 430 263V%dQ430 %d 446 %.1fL800 %dZ", bas - 27, bas - 11, bas - 10.5, bas)
  local droite = string.format("M800 236L1154 246.5Q1170 247 1170 263V%dQ1170 %d 1154 %.1fL800 %dZ", bas - 27, bas - 11, bas - 10.5, bas)
  for _, o in ipairs({ { 4, 14, 34, .26 }, { 3, 6, 20, .24 }, { 2, 3, 8, .13 }, { 1, .5, 1.5, .30 } }) do
    p('<path d="%s%s" transform="translate(%s %s)" fill="%s" fill-opacity="%s" filter="url(#f%d)"/>', gauche, droite, o[2], o[3], teinte, o[4], o[1])
  end
  p('<path d="%s" fill="url(#g)"/><path d="%s" fill="url(#d)"/><path d="%s" fill="url(#b)"/>', gauche, droite, droite)

  -- L'heure et la date, de part et d'autre du pli
  local petite = r.VERROU_HORLOGE == "petite"
  local corps, graisse = petite and 160 or c.police and 190 or 222, r.VERROU_HORLOGE == "fine" and 300 or 500
  local serre = c.police and 0 or -.04 * corps
  local ligne = petite and 460 or 480
  p('<g fill="%s"><text x="%d" y="%d" font-size="%d" font-weight="%d" letter-spacing="%.1f" text-anchor="end">%s</text>', encre, 767, ligne, corps, graisse, serre, c.heure)
  p('<text x="830" y="%d" font-size="%d" font-weight="%d" letter-spacing="%.1f">%s</text>', ligne, corps, graisse, serre, c.minute)
  p('<text x="756" y="538" font-size="24" font-weight="600" text-anchor="end">%s</text>', c.jour)
  p('<text x="844" y="538" font-size="24" font-weight="600">%s</text>', c.tr((c.t.day == 1 and "1er" or c.t.day) .. " " .. c.mois, c.mois .. " " .. c.t.day))
  for i, l in ipairs(message) do p('<text x="800" y="%d" font-size="16" font-weight="500" text-anchor="middle">%s</text>', 668 + 22 * i, l) end

  -- Le creux du champ : l'ombre est en haut, à l'intérieur. « Échec de l'authentification » s'écrit entre la date et lui
  p('</g><rect x="636" y="621" width="328" height="38" rx="19" fill="url(#c)"/></svg>')
  return table.concat(s)
end
return M
