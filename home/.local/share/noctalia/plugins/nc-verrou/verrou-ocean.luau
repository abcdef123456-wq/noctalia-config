-- Écran de verrouillage du thème Océan : un hublot de laiton. L'eau monte avec les minutes : en bas des chiffres à l'heure
-- pile, au-dessus juste avant la suivante. Le champ du mot de passe est celui de Noctalia, posé dessus par verrou-ocean.json.
local M = { largeur = 800, hauteur = 830, photo = { x = 367, y = 156, taille = 66 } }
local X, Y = 400, 415                                  -- le milieu du hublot

local function mel(a, part, b)                         -- part de a dans b
  local s = "#"
  for i = 2, 6, 2 do
    local x, y = tonumber(string.sub(a, i, i + 1), 16) or 0, tonumber(string.sub(b, i, i + 1), 16) or 0
    s = s .. string.format("%02x", math.floor(x * part + y * (1 - part) + .5))
  end
  return s
end

-- Ton message, sur deux lignes au plus. Il arrive déjà échappé : « &amp; » compte pour une lettre
local LIGNE = 36
local function enLignes(message)
  local l, n = {}, LIGNE
  for mot in string.gmatch(message, "%S+") do
    local lettres, i = {}, 1
    while i <= #mot do
      local x = string.match(mot, "^&[#%w]+;", i) or string.match(mot, "^[^\128-\191][\128-\191]*", i) or string.sub(mot, i, i)
      table.insert(lettres, x)
      i = i + #x
    end
    if n + 1 + #lettres > LIGNE then
      if #l == 2 then l[2] = l[2] .. "…" break end
      table.insert(l, "")
      n = -1
    end
    l[#l] = l[#l] .. (n >= 0 and " " or "") .. (#lettres > LIGNE and table.concat(lettres, "", 1, LIGNE - 1) .. "…" or mot)
    n = n + 1 + #lettres
  end
  return l
end

function M.svg(c)
  local k = c.couleurs
  local papier, encre = k.mSurface or "#06192e", k.mOnSurface or "#e2f1ff"
  local accent, eau = k.mPrimary or "#58bcff", k.mSecondary or "#48d1c4"
  local base = mel("#f0cd67", .76, k.mError or "#ff8585")          -- le laiton : Noctalia n'a pas de jaune, son rouge le teinte
  local function laiton(p) return mel(base, p / 100, "#000000") end
  local clair, ombre = mel(base, .82, "#ffffff"), laiton(38)
  local mienne = c.police and "'" .. c.police .. "', " or ""       -- entre guillemets : « 0xProto » serait refusé
  local genre = c.reglages.VERROU_HORLOGE
  local corps = (genre == "petite" or c.police) and 156 or 198
  local pied = Y + 64 - (198 - corps) * .35            -- ligne de base des chiffres ; ils font 0,7 fois leur corps
  local niveau = pied + 2 - (corps * .7 + 14) * c.t.min / 60

  local s = {}
  local function p(modele, ...) table.insert(s, string.format(modele, ...)) end
  local function pente(id, axe, ...)                   -- dégradé : place, couleur, place, couleur…
    p('<linearGradient id="%s" %s>', id, axe)
    for i = 1, select("#", ...), 2 do p('<stop offset="%s" stop-color="%s"/>', select(i, ...), (select(i + 1, ...))) end
    p("</linearGradient>")
  end
  local surface = string.format("M%d %.1f", X - 310, niveau)
  for i = 0, 9 do surface = surface .. string.format("q31 %d 62 0", i % 2 == 0 and -10 or 10) end

  p('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 800 830" text-anchor="middle" font-family="%sNC Jost, Jost, sans-serif" font-weight="500"><defs>', mienne)
  pente("br", 'x1=".15" y1="0" x2=".85" y2="1"', 0, clair, .3, laiton(92), .62, laiton(66), 1, laiton(52))
  pente("bi", 'x1=".15" y1="0" x2=".85" y2="1"', 0, laiton(44), .5, laiton(66), 1, laiton(98))
  pente("cy", "", 0, laiton(56), .32, clair, .6, laiton(86), 1, laiton(46))
  pente("ch", 'x2="0" y2="1"', 0, laiton(70), .32, clair, 1, laiton(46))
  pente("ea", string.format('gradientUnits="userSpaceOnUse" x1="0" x2="0" y1="%.0f" y2="740"', niveau), 0, mel(accent, .46, papier),       -- vite sombre : l'avis d'échec de Noctalia s'y lit
    (525 - niveau) / (740 - niveau), mel(accent, .17, papier), 1, mel(accent, .1, papier))
  p('<radialGradient id="om" gradientUnits="userSpaceOnUse" cx="%d" cy="%d" r="398"><stop offset=".86" stop-opacity=".5"/><stop offset=".93" stop-opacity=".22"/><stop offset="1" stop-opacity="0"/></radialGradient>', X, Y + 14)
  p('<clipPath id="vi"><circle cx="%d" cy="%d" r="300"/></clipPath>', X, Y)
  p('<clipPath id="sous"><path d="%sV740H90Z"/></clipPath><clipPath id="sur"><path d="%sV90H90Z"/></clipPath></defs>', surface, surface)

  -- L'anneau de laiton et ses vis
  p('<circle cx="%d" cy="%d" r="398" fill="url(#om)"/>', X, Y + 14)
  p('<circle cx="%d" cy="%d" r="372" fill="url(#br)" stroke="%s" stroke-width="2"/><circle cx="%d" cy="%d" r="366" fill="none" stroke="%s" stroke-opacity=".5" stroke-width="1.5"/>', X, Y, ombre, X, Y, clair)
  for i = 0, 15 do
    if i % 5 ~= 0 then                                 -- la charnière et les oreilles prennent les quatre autres places
      local a = (i + .5) * 22.5
      p('<g transform="translate(%.1f %.1f) rotate(%.0f)"><circle r="8.5" fill="%s" stroke="%s" stroke-width="1.5"/><path d="M-5.500 0H5.500" stroke="%s" stroke-width="2"/></g>',
        X + math.sin(math.rad(a)) * 350, Y - math.cos(math.rad(a)) * 350, a * 3.7, laiton(74), ombre, ombre)
    end
  end
  p('<circle cx="%d" cy="%d" r="328" fill="url(#bi)" stroke="%s" stroke-width="2"/><circle cx="%d" cy="%d" r="309" fill="%s"/>', X, Y, ombre, X, Y, mel("#000000", .45, laiton(38)))
  for _, a in ipairs({ -56, 56 }) do                   -- les deux oreilles qui le ferment
    p('<g transform="translate(%d %d) rotate(%d)" stroke="%s" stroke-width="1.5"><path d="M-25 360V330Q-25 316 -11 316H11Q25 316 25 330V360Q25 371 14 371H-14Q-25 371 -25 360Z" fill="url(#cy)"/>', X, Y, a, ombre)
    p('<rect x="-6" y="330" width="12" height="78" rx="3" fill="url(#cy)"/><path d="M-17 340H17L14 362H-14Z" fill="url(#cy)" stroke-linejoin="round"/>')
    p('<circle cy="424" r="19" fill="none" stroke-width="13"/><circle cy="424" r="19" fill="none" stroke="%s" stroke-width="10"/><path d="M-14 410A19 19 0 0 1 14 410" fill="none" stroke="%s" stroke-width="3" stroke-linecap="round"/></g>', laiton(96), clair)
  end
  for _, x in ipairs({ X - 47, X + 47 }) do            -- la charnière
    p('<path d="M%d 31V79Q%d 87 %d 87H%dQ%d 87 %d 79V31Z" fill="url(#cy)" stroke="%s" stroke-width="1.5"/>', x - 24, x - 24, x - 16, x + 16, x + 24, x + 24, ombre)
    p('<circle cx="%d" cy="66" r="7.5" fill="%s" stroke="%s" stroke-width="1.5"/><path d="M%.1f 63L%.1f 69" stroke="%s" stroke-width="2"/>', x, laiton(74), ombre, x - 4.5, x + 4.5, ombre)
  end
  p('<rect x="%d" y="17" width="184" height="24" rx="8" fill="url(#ch)" stroke="%s" stroke-width="1.5"/><path d="M328 17v24M378 17v24M422 17v24M472 17v24" stroke="%s" stroke-width="1.5"/>', X - 92, ombre, ombre)

  -- Derrière la vitre : la mer jusqu'à la minute, l'heure à moitié dedans
  local heure = string.format('y="%.1f" font-size="%d" font-family="%sNC Jost%s, Jost, sans-serif">%s:%s</text>', pied, corps, mienne, genre == "fine" and " Fin" or "", c.heure, c.minute)
  p('<g clip-path="url(#vi)"><rect x="100" y="115" width="600" height="600" fill="%s"/><path d="%sV740H90Z" fill="url(#ea)"/>', papier, surface)
  p('<g clip-path="url(#sur)"><text x="%d" fill="%s" %s</g><g clip-path="url(#sous)"><text x="%d" fill="%s" %s</g>', X, encre, heure, X + 9, mel(encre, .82, accent), heure)
  p('<path d="%s" fill="none" stroke="%s" stroke-width="4"/>', surface, eau)
  p('<path d="M70 475L460 85H550L70 565ZM70 595L580 85H606L70 621Z" fill="%s" opacity=".05"/></g>', encre)
  p('<circle cx="%d" cy="%d" r="300" fill="none" stroke="#000" stroke-opacity=".35" stroke-width="3"/><g fill="%s">', X, Y, encre)
  if c.photo then p('<circle cx="%d" cy="189" r="36" fill="%s"/>', X, clair) end
  p('<text x="%d" y="%d" font-size="31">%s</text>', X, Y - 142,
    c.tr(c.jour .. " " .. (c.t.day == 1 and "1er" or c.t.day) .. " " .. c.mois, c.jour .. " " .. c.t.day .. " " .. c.mois))
  for i, l in ipairs(enLignes(c.message)) do p('<text x="%d" y="%d" font-size="20">%s</text>', X, Y + 208 + 26 * i, l) end
  p("</g></svg>")
  return table.concat(s)
end
return M
