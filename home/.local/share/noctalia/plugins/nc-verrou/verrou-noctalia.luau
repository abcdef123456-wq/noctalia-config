-- Écran de verrouillage du thème Noctalia : la pilule en grand. À la place de son disque, la vraie lune de cette nuit.
-- Repère : celui de l'écran de 1600 × 1000 de verrou-noctalia.json, dont l'image ne couvre que le milieu.
local M = { largeur = 1280, hauteur = 720, photo = { x = 412, y = 494, taille = 56 } }

-- Phase, de 0 à 360 : 0 nouvelle lune, 90 premier quartier, 180 pleine, 270 dernier quartier (Meeus, chapitre 48)
local function phase(quand)
  local T = (quand / 86400 + 2440587.5 - 2451545) / 36525
  local function sin(degres) return math.sin(math.rad(degres)) end
  local D, S, L = 297.8501921 + 445267.1114034 * T, 357.5291092 + 35999.0502909 * T, 134.9633964 + 477198.8675055 * T
  return (D + 6.289 * sin(L) - 2.1 * sin(S) + 1.274 * sin(2 * D - L) + .658 * sin(2 * D) + .214 * sin(2 * L) + .11 * sin(D)) % 360
end
local NOMS = {
  { "nouvelle lune", "new moon" }, { "premier croissant", "waxing crescent" }, { "premier quartier", "first quarter" },
  { "lune gibbeuse croissante", "waxing gibbous" }, { "pleine lune", "full moon" },
  { "lune gibbeuse décroissante", "waning gibbous" }, { "dernier quartier", "last quarter" }, { "dernier croissant", "waning crescent" },
}
local function nom(a)                                  -- les quatre grandes phases durent un jour de chaque côté
  local quart = math.floor(a / 90 + .5)
  return NOMS[math.abs(a - quart * 90) <= 12 and quart % 4 * 2 + 1 or math.floor(a / 90) * 2 + 2]
end

local function meler(a, part, b)                       -- une part de a, le reste de b
  local c = "#"
  for i = 2, 6, 2 do
    c = c .. string.format("%02x", math.floor(tonumber(string.sub(a, i, i + 1), 16) * part + tonumber(string.sub(b, i, i + 1), 16) * (1 - part) + .5))
  end
  return c
end

-- Ton message, sur deux lignes au plus. Il arrive déjà échappé : « &amp; » compte pour une lettre
local LIGNE, LIGNES = 62, 2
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

-- Les mers à leur place : centre et rayons, en rayons de lune
local MERS = { { -.36, -.42, .30, .25 }, { .16, -.36, .17, .15 }, { .34, -.10, .21, .17 }, { .70, -.25, .10, .12 }, { .58, .14, .12, .18 },
  { .42, .30, .10, .10 }, { -.62, -.02, .24, .42 }, { -.20, .32, .22, .18 }, { -.52, .38, .11, .11 }, { -.02, -.72, .40, .05 } }

function M.svg(c)
  local k, r = c.couleurs, c.reglages
  local papier, encre, sec = k.mSurface or "#1a1e24", k.mOnSurface or "#f2f2f3", k.mOnSurfaceVariant or "#afb2b6"
  local accent = k.mPrimary or "#6798e4"
  local jour = tonumber(string.sub(papier, 4, 5), 16) > 127
  local lumiere = jour and "#ffffff" or encre          -- la lumière est claire, même quand l'encre est noire
  local corps = r.VERROU_HORLOGE == "petite" and 140 or c.police and 176 or 196      -- une autre police peut être plus large
  local famille = (c.police and "'" .. c.police .. "', " or "") .. "Inter, sans-serif"

  local s = {}
  local function p(modele, ...) table.insert(s, string.format(modele, ...)) end
  local function texte(x, y, taille, couleur, plus, contenu)
    p('<text x="%s" y="%s" font-size="%d" fill="%s" %s>%s</text>', x, y, taille, couleur, plus, contenu)
  end
  p('<svg xmlns="http://www.w3.org/2000/svg" viewBox="160 120 1280 720" font-family="%s">', famille)

  -- La nuit autour, pour que le texte se lise sur tous les fonds
  p('<radialGradient id="n"><stop offset="0" stop-color="%s" stop-opacity=".72"/><stop offset=".55" stop-color="%s" stop-opacity="%s"/><stop offset="1" stop-color="%s" stop-opacity="0"/></radialGradient>', papier, papier, c.message ~= "" and .6 or .46, papier)
  p('<ellipse cx="800" cy="480" rx="640" ry="360" fill="url(#n)"/>')

  -- La lune, haute comme les chiffres : son halo, son ombre, sa part éclairée
  local a = phase(c.maintenant)
  if math.abs(a - 180) < 12 then a = 180 end           -- pleine toute la journée : un filet d'ombre ferait une tache
  local R = corps * .3637
  local x, y, plein = 602 - R, 452 - R, (1 - math.cos(math.rad(a))) / 2
  p('<radialGradient id="h"><stop offset="0" stop-color="%s" stop-opacity=".34"/><stop offset=".36" stop-color="%s" stop-opacity=".20"/><stop offset=".62" stop-color="%s" stop-opacity=".07"/><stop offset="1" stop-color="%s" stop-opacity="0"/></radialGradient>',
    meler(lumiere, .4, accent), accent, accent, accent)
  p('<linearGradient id="j" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>',
    meler(lumiere, .96, accent), meler(lumiere, jour and .9 or .76, accent))
  p('<filter id="t"><feGaussianBlur stdDeviation="%.2f"/></filter><filter id="m" x="-.3" y="-.3" width="1.6" height="1.6"><feGaussianBlur stdDeviation="%.2f"/></filter>', R * .022, R * .05)
  -- Le demi-disque éclairé, puis la limite de l'ombre, en demi-ellipse
  local g, droite, trace = R * 1.12, a < 180 and 1 or 0, nil
  if a == 180 then
    trace = string.format("M%.2f %.2fa%.2f %.2f 0 1 0 %.2f 0a%.2f %.2f 0 1 0 %.2f 0Z", x - g, y, g, g, 2 * g, g, g, -2 * g)
  else
    trace = string.format("M%.2f %.2fA%.2f %.2f 0 0 %d %.2f %.2fL%.2f %.2fA%.2f %.2f 0 0 %d %.2f %.2fZ",
      x, y - g, g, g, droite, x, y + g, x, y + R, R * math.abs(1 - 2 * plein), R, plein > .5 and droite or 1 - droite, x, y - R)
  end
  p('<clipPath id="d"><circle cx="%.2f" cy="%.2f" r="%.2f"/></clipPath><clipPath id="e"><path d="%s"/></clipPath>', x, y, R, trace)
  p('<circle cx="%.2f" cy="%.2f" r="%.2f" fill="url(#h)" opacity="%.2f"/>', x, y, R * 2.6, .35 + .65 * plein)
  p('<circle cx="%.2f" cy="%.2f" r="%.2f" fill="%s" opacity=".92"/>', x, y, R, meler(accent, jour and .22 or .09, papier))
  p('<circle cx="%.2f" cy="%.2f" r="%.2f" fill="none" stroke="%s" opacity=".22"/>', x, y, R - .5, sec)
  local mers = {}
  for _, l in ipairs(MERS) do
    table.insert(mers, string.format('<ellipse cx="%.2f" cy="%.2f" rx="%.2f" ry="%.2f"/>', x + l[1] * R, y + l[2] * R, l[3] * R, l[4] * R))
  end
  p('<g clip-path="url(#d)"><path d="%s" fill="url(#j)" filter="url(#t)"/><g fill="%s"><g clip-path="url(#e)"><g filter="url(#m)" opacity=".28">%s</g></g><g filter="url(#m)" opacity=".07">%s</g></g></g>',
    trace, meler(accent, .6, papier), table.concat(mers), table.concat(mers))

  -- L'heure, chaque chiffre dans sa case : les minutes passent sans rien décaler
  local e, couleur = corps / 196, r.VERROU_COULEUR == "accent" and c.accentTexte or encre
  local style = string.format('text-anchor="middle" font-weight="%d"', r.VERROU_HORLOGE == "fine" and 200 or 300)
  for i, z in ipairs({ string.sub(c.heure, 1, 1), string.sub(c.heure, 2, 2), ":", string.sub(c.minute, 1, 1), string.sub(c.minute, 2, 2) }) do
    texte(640 + ({ 50.5, 168.5, 252, 334, 452 })[i] * e, 452, corps, couleur, style, z)
  end
  texte(644, 510, 24, encre, 'font-weight="600"', c.tr(c.jour .. " " .. (c.t.day == 1 and "1er" or c.t.day) .. " " .. c.mois, c.jour .. ", " .. c.mois .. " " .. c.t.day))
  local n = nom(a)
  texte(644, 540, 17, meler(encre, .35, sec), 'font-weight="450"', c.tr(n[1], n[2]))
  -- Entre 560 et 670, la place du mot de passe et de « Échec de l'authentification »
  if c.photo then p('<circle cx="600" cy="642" r="28.5" fill="none" stroke="%s" opacity=".5"/>', sec) end
  for i, l in ipairs(enLignes(c.message)) do texte(644, 674 + 25 * i, 17, encre, 'font-weight="450"', l) end
  p('</svg>')
  return table.concat(s)
end
return M
