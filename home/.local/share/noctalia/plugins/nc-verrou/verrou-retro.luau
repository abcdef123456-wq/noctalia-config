-- Écran de verrouillage du thème Rétro terminal : le terminal à tube entier, posé devant le fond d'écran. L'heure est tracée
-- ligne par ligne ; la minute d'avant reste un peu visible derrière, comme sur un vrai phosphore. Rien ne bouge entre deux minutes.
-- Le champ du mot de passe est celui de Noctalia, posé en bas du tube par verrou-retro.json.
local M = { largeur = 1010, hauteur = 850, photo = { x = 275, y = 362, taille = 66 } }

local function mel(a, part, b)                         -- part de a dans b
  local s = "#"
  for i = 2, 6, 2 do
    local x, y = tonumber(string.sub(a, i, i + 1), 16) or 0, tonumber(string.sub(b, i, i + 1), 16) or 0
    s = s .. string.format("%02x", math.floor(x * part + y * (1 - part) + .5))
  end
  return s
end
local function clarte(c)
  return (tonumber(string.sub(c, 2, 3), 16) or 0) * 3 + (tonumber(string.sub(c, 4, 5), 16) or 0) * 6 + (tonumber(string.sub(c, 6, 7), 16) or 0)
end

-- Les chiffres du terminal : neuf lignes de six points ; [début, longueur] de chaque trait
local CHIFFRES = {
  ["0"] = ".####. ##..## ##..## ##..## ##..## ##..## ##..## ##..## .####.", ["1"] = "..##.. .###.. ####.. ..##.. ..##.. ..##.. ..##.. ..##.. ######",
  ["2"] = ".####. ##..## ....## ....## ...##. ..##.. .##... ##.... ######", ["3"] = ".####. ##..## ....## ....## ..###. ....## ....## ##..## .####.",
  ["4"] = "...##. ..###. .####. ##.##. ##.##. ###### ...##. ...##. ...##.", ["5"] = "###### ##.... ##.... #####. ....## ....## ....## ##..## .####.",
  ["6"] = "..###. .##... ##.... ##.... #####. ##..## ##..## ##..## .####.", ["7"] = "###### ....## ....## ...##. ...##. ..##.. ..##.. ..##.. ..##..",
  ["8"] = ".####. ##..## ##..## ##..## .####. ##..## ##..## ##..## .####.", ["9"] = ".####. ##..## ##..## ##..## .##### ....## ....## ...##. .###..",
  [":"] = ".. .. ## ## .. ## ## .. ..",
}
local function traits(signe, x, y, large, haut)        -- trois lignes de balayage par point
  local d, j = {}, 0
  for ligne in string.gmatch(CHIFFRES[signe], "%S+") do
    local i = 1
    while true do
      local a, b = string.find(ligne, "#+", i)
      if not a then break end
      for k = 0, 2 do table.insert(d, string.format("M%.1f %.1fh%.1f", x + (a - 1) * large + 2.7, y + (j + (k + .5) / 3) * haut, (b - a + 1) * large - 5.4)) end
      i = b + 1
    end
    j = j + 1
  end
  return table.concat(d)
end

local function capitales(mot)                          -- « é » et « û » aussi
  return (string.gsub(string.upper(mot), "\195([\160-\190])", function(x) return "\195" .. string.char(string.byte(x) - 32) end))
end

-- Ton message, sur deux lignes au plus. Il arrive déjà échappé : « &amp; » compte pour une lettre
local LIGNE = 50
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

local TUBE = "M506 159Q800 145 1094 159Q1135 160 1136 200Q1147 395 1136 590Q1135 630 1094 631Q800 645 506 631Q465 630 464 590Q453 395 464 200Q465 160 506 159Z"
local COQUE = "M452 96H1148Q1206 96 1212 152L1226 676Q1228 716 1190 716H410Q372 716 374 676L388 152Q394 96 452 96Z"

function M.svg(c)
  local k = c.couleurs
  local verre, encre, accent = k.mSurface or "#0a0f0a", k.mOnSurface or "#b8ffc8", k.mPrimary or "#33ff66"
  local sombre = clarte(verre) < clarte(encre)         -- palette claire : un tube « papier blanc », il y en a eu aussi
  local nuit, jour = sombre and verre or encre, sombre and encre or verre
  local pl = mel(mel(mel(mel(jour, .45, "#ffffff"), .95, accent), .84, nuit), .66, nuit)     -- le plastique de la coque
  local vif = mel(encre, .5, accent)
  local mienne = c.police and "'" .. c.police .. "', " or ""       -- entre guillemets : « 0xProto » serait refusé
  local genre = c.reglages.VERROU_HORLOGE
  local mots = enLignes(c.message)

  local s = {}
  local function p(modele, ...) table.insert(s, string.format(modele, ...)) end
  local function pente(id, axe, ...)                   -- dégradé : place, couleur, opacité, place…
    p('<linearGradient id="%s" %s>', id, axe)
    for i = 1, select("#", ...), 3 do p('<stop offset="%s" stop-color="%s" stop-opacity="%s"/>', select(i, ...), (select(i + 1, ...)), (select(i + 2, ...))) end
    p("</linearGradient>")
  end

  p('<svg xmlns="http://www.w3.org/2000/svg" viewBox="295 82 1010 850" text-anchor="middle" font-family="%sJetBrains Mono, DejaVu Sans Mono, monospace" font-weight="600"><defs>', mienne)
  p('<filter id="flou" x="-10%%" y="-10%%" width="120%%" height="125%%"><feGaussianBlur stdDeviation="16"/></filter><filter id="halo" x="-20%%" y="-30%%" width="140%%" height="160%%"><feGaussianBlur stdDeviation="8"/></filter>')
  pente("co", 'x2="0" y2="1"', 0, mel(pl, .72, "#ffffff"), 1, .08, mel(pl, .93, "#ffffff"), 1, .72, pl, 1, 1, mel(pl, .8, nuit), 1)
  pente("ct", "", 0, "#000", .34, .05, "#000", 0, .95, "#000", 0, 1, "#000", .34)
  pente("cl", 'x2="0" y2="1"', 0, mel(pl, .52, nuit), 1, .3, mel(pl, .8, nuit), 1, 1, pl, 1)
  pente("re", 'x2=".55" y2="1"', 0, "#fff", .11, .55, "#fff", .02, 1, "#fff", 0)
  p('<radialGradient id="tu" gradientUnits="userSpaceOnUse" cx="800" cy="372" r="410"><stop stop-color="%s"/><stop offset=".55" stop-color="%s"/><stop offset="1" stop-color="%s"/></radialGradient>',
    mel(accent, .18, verre), mel(accent, .08, verre), mel(verre, sombre and .6 or .84, "#000000"))
  p('<radialGradient id="lu" gradientUnits="userSpaceOnUse" cx="0" cy="0" r="1" gradientTransform="translate(800 706) scale(470 128)"><stop stop-color="%s" stop-opacity=".34"/><stop offset=".5" stop-color="%s" stop-opacity=".17"/><stop offset="1" stop-color="%s" stop-opacity="0"/></radialGradient>', accent, accent, accent)
  p('<pattern id="ba" width="4" height="4" patternUnits="userSpaceOnUse"><rect y="2.7" width="4" height="1.3" fill="#000" opacity="%s"/></pattern><clipPath id="ec"><path d="%s"/></clipPath></defs>', sombre and .34 or .08, TUBE)

  -- La coque, et le cadre rentrant : quatre pans, celui du haut dans l'ombre
  p('<ellipse cx="800" cy="884" rx="470" ry="20" opacity=".7" filter="url(#flou)"/><path d="%s" transform="translate(0 12)" opacity=".5" filter="url(#flou)"/>', COQUE)
  p('<path d="%s" fill="url(#co)"/><path d="%s" fill="url(#ct)"/><path d="M450 97H1150" stroke="#fff" stroke-opacity=".5" stroke-width="1.6" stroke-linecap="round"/>', COQUE, COQUE)
  p('<path d="M436 134Q448 122 464 122H1136Q1152 122 1164 134L1126 168H474Z" fill="%s"/><path d="M436 656Q448 668 464 668H1136Q1152 668 1164 656L1126 622H474Z" fill="%s"/>', mel(pl, .2, "#000000"), mel(pl, .66, nuit))
  p('<path d="M436 134Q424 146 424 162V628Q424 644 436 656L474 622V168Z" fill="%s"/><path d="M1164 134Q1176 146 1176 162V628Q1176 644 1164 656L1126 622V168Z" fill="%s"/>', mel(pl, .36, "#000000"), mel(pl, .42, "#000000"))
  p('<rect x="424.5" y="122.5" width="751" height="545" rx="39.5" fill="none" stroke="%s"/><path d="M454 669H1146" stroke="#fff" stroke-opacity=".4"/>', mel(pl, .5, "#000000"))

  -- Le tube : la minute d'avant qui s'efface, puis l'heure et sa lueur
  p('<path d="%s" fill="url(#tu)" stroke="#000" stroke-width="9"/><g clip-path="url(#ec)">', TUBE)
  local haut = 214 + (#mots > 0 and 8 + 18 * (#mots - 1) or 0)     -- le message prend le haut du tube
  local petite = genre == "petite" and .8 or 1
  local h9 = (430 - haut) * petite                     -- hauteur des neuf lignes
  haut = 430 - h9
  if c.police then
    local lueur = string.format('<text x="800" y="%.0f" font-size="%.0f" fill="%%s" %%s>%s:%s</text>', 430 - (216 - h9) * .3, 1.02 * h9, c.heure, c.minute)
    p("%s", string.format(lueur, accent, sombre and 'filter="url(#halo)" opacity=".7"' or 'opacity="0"') .. string.format(lueur, vif, ""))
  else
    local large, ecart = 16.5 * petite, 26 * petite
    local avant = (c.t.hour * 60 + c.t.min + 1439) % 1440
    local heure, reste = c.heure .. ":" .. c.minute, string.format("%02d:%02d", math.floor(avant / 60), avant % 60)
    local x, net, efface = 800 - (26 * large + 4 * ecart) / 2, "", ""
    for i = 1, 5 do
      local signe = string.sub(heure, i, i)
      net = net .. traits(signe, x, haut, large, h9 / 9)
      if string.sub(reste, i, i) ~= signe then efface = efface .. traits(string.sub(reste, i, i), x, haut, large, h9 / 9) end
      x = x + (i == 3 and 2 or 6) * large + ecart
    end
    p('<g fill="none" stroke-linecap="round" stroke-width="%.1f"><path d="%s" stroke="%s"/>', (genre == "fine" and 2.6 or 5.4) * h9 / 216, efface, mel(accent, .27, verre))
    if sombre then p('<path d="%s" stroke="%s" stroke-width="9" filter="url(#halo)" opacity=".8"/>', net, accent) end
    p('<path d="%s" stroke="%s"/></g>', net, vif)
  end
  local date = string.format('<text x="%d" y="488" font-size="24" letter-spacing="2" text-anchor="%s"', c.photo and 656 or 800, c.photo and "start" or "middle")
  p('%s fill="%s">%s</text><g fill="%s">', date, encre, capitales(c.tr(c.jour .. " " .. (c.t.day == 1 and "1er" or c.t.day) .. " " .. c.mois, c.jour .. " " .. c.t.day .. " " .. c.mois)), encre)
  for i, l in ipairs(mots) do p('<text x="800" y="%d" font-size="18">%s</text>', 176 + 23 * i, l) end
  p('</g><rect x="450" y="145" width="700" height="500" fill="url(#ba)" opacity=".8"/>')
  if c.photo then p('<circle cx="603" cy="477" r="35" fill="none" stroke="%s" stroke-width="2"/>', accent) end
  p('<path d="M462 156H980Q700 260 560 634H462Z" fill="url(#re)"/></g><path d="%s" fill="none" stroke="%s" stroke-width="1.2"/>', TUBE, mel(accent, .35, verre))

  -- Les ouïes, puis le clavier : un plan incliné vers soi, des touches vierges
  local ouies = ""
  for i = 0, 25 do ouies = ouies .. string.format("M%d 685v14M%d 685v14", 710 - 9 * i, 890 + 9 * i) end
  p('<path d="%s" stroke="%s" stroke-width="3.6" stroke-linecap="round"/>', ouies, mel(pl, .45, "#000000"))
  local function bord(y) return 388 - (y - 716) * .44 end
  p('<path d="M388 716H1212L1284.200 870Q1286 894 1262 894H338Q314 894 315.800 870Z" fill="url(#cl)"/><path d="M388 716.500H1212" stroke="#000" stroke-opacity=".5" stroke-width="2"/><path d="M322 881H1278" stroke="#fff" stroke-opacity=".25"/>')
  p('<path d="M416.700 728H1183.300L1243.100 864H356.900Z" opacity=".42"/>')
  local cotes, dessus, reflets = {}, {}, {}
  local function touche(a, b, y, h)
    table.insert(cotes, string.format("M%.1f %dH%.1fl1.400 %dH%.1fz", a + 2.6, y, b - 2.6, h, a + 1.2))
    table.insert(dessus, string.format("M%.1f %.1fH%.1fq3 0 3 3v%.1fq0 3 -3 3H%.1fq-3 0 -3 -3v%.1fq0 -3 3 -3z", a + 7.2, y + .8, b - 7.2, h * .72 - 6, a + 7.2, 6 - h * .72))
    table.insert(reflets, string.format("M%.1f %.1fH%.1f", a + 7, y + 2.6, b - 7))
  end
  for _, r in ipairs({ { 734, 24, 15 }, { 764, 27, 14 }, { 797, 29, 13 } }) do
    local g = bord(r[1]) + 42
    local pas = (1600 - 2 * g) / r[3]
    for i = 0, r[3] - 1 do touche(g + i * pas, g + (i + 1) * pas, r[1], r[2]) end
  end
  local g, places = bord(832) + 42, { 0, .09, .18, .76, .88, 1 }
  for i = 1, 5 do touche(g + places[i] * (1600 - 2 * g), g + places[i + 1] * (1600 - 2 * g), 832, 29) end
  local cote = mel(pl, .3, nuit)
  p('<path d="%s" fill="%s"/><path d="%s" fill="%s"/>', table.concat(cotes), mel(cote, .55, "#000000"), table.concat(dessus), mel(pl, .52, nuit))
  p('<path d="%s" stroke="#fff" stroke-opacity=".28" stroke-width="1.2" stroke-linecap="round"/>', table.concat(reflets))
  p('<path d="M388 716H1212L1284.200 870H315.800Z" fill="url(#lu)"/></svg>')      -- la lueur du tube tombe sur le clavier
  return table.concat(s)
end
return M
