-- Écran de verrouillage du thème Pluie verte, « À l'abri » : l'heure en toutes lettres arrête la pluie ; la date et le mot de
-- passe restent au sec dessous. La pluie est un dessin fixe : rien ne tombe, elle ne change qu'avec l'heure, chaque minute.
-- Le dessin déborde du cadre de 1600 × 1000 (GAUCHE, HAUT) : il cache le fond d'écran, en 4:3 comme en 21:9.
local GAUCHE, HAUT, BAS = 400, 150, 1150
local M = { largeur = 2400, hauteur = 1300, photo = { x = GAUCHE + 159, y = HAUT + 786, taille = 56 } }

-- Haut des lettres de JetBrains Mono, là où un filet s'arrête : 16 relevés de deux chiffres par lettre, en centièmes du
-- corps ; « -- » : pas de filet, il longerait un trait
local LETTRES = {
  fin = {
    A = "07----------69737368----------07", B = "73737373737373737372716965----64", C = "63626465707273747473727167615566",
    D = "73737373737373737372706863626061", E = "73737373737373737373737373737373", F = "73737373737373737373737373737373",
    G = "64636566707273747473727067596465", H = "7373737341----4141----7373737373", I = "73737373737373737373737373737373",
    J = "202020150806050505----7373737373", K = "7373737341----41----59667373--73", L = "--7373737306----0606060606060606",
    M = "737373737365--------667373737373", N = "73737373736958----------73737373", O = "64636566707273747473727065646263",
    P = "73737373737373737373727168646362", Q = "64635666707273747473727065--6364", R = "73737373737373737373727067636059",
    S = "------66707273747473727066----64", T = "73737373737373737373737373737373", U = "7373737315----0505----1773737373",
    V = "73737372----------------72737373", W = "737370------61737362------717373", X = "----737366605346465360667373----",
    Y = "7373736961------------6169737373", Z = "73737373737373737373737373--7373", tiret = "--3636363636363636363636363636--",
    apostrophe = "------43------737370686666------",
  },
  moyen = {
    A = "----------627373737361----------", B = "737373737373737373727170676157--", C = "65646066707273747474737168636058",
    D = "73737373737373737372716965595464", E = "73737373737373737373737373737373", F = "73737373737373737373737373737373",
    G = "66576167707273747473727167625956", H = "7373737373----4242----7373737373", I = "73737373737373737373737373737373",
    J = "2121212112090808------7373737373", K = "7373737373----42----637073737373", L = "--7373737373----0909090909090909",
    M = "73737373737360----61737373737373", N = "73737373737364--------7373737373", O = "66566067707273747473727067606465",
    P = "73737373737373737373727169655754", Q = "57596267717273747473727067625856", R = "7373737373737373737372706863--61",
    S = "--57616771727374747372706759----", T = "73737373737373737373737373737373", U = "7373737373----0808----7373737373",
    V = "7373737363------------6473737373", W = "737373------68737370------737373", X = "737373737164--------647173737373",
    Y = "737373736658--------586573737373", Z = "73--7373737373737373737373----73", tiret = "--3737373737373737373737373737--",
    apostrophe = "------46----73737372717070------",
  },
}

-- L'heure en mots
local UN = { "un", "deux", "trois", "quatre", "cinq", "six", "sept", "huit", "neuf", "dix", "onze", "douze", "treize", "quatorze", "quinze", "seize" }
local DIX = { "", "vingt", "trente", "quarante", "cinquante" }
local ONE = { "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve", "thirteen",
  "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen" }
local TEN = { "", "twenty", "thirty", "forty", "fifty" }
local function francais(n)                             -- au féminin : « une heure », « vingt et une (minutes) »
  local d, u = math.floor(n / 10), n % 10
  if n == 1 then return "une" elseif n < 17 then return UN[n] elseif n < 20 then return "dix-" .. UN[u] end
  return DIX[d] .. (u == 0 and "" or u == 1 and " et une" or "-" .. UN[u])
end
local function anglais(n)
  if n < 20 then return ONE[n] or "zero" end
  return TEN[math.floor(n / 10)] .. (n % 10 > 0 and "-" .. ONE[n % 10] or "")
end
local function enMots(h, m, tr)
  local minutes = tr(m == 0 and "pile" or francais(m), m == 0 and "o’clock" or (m < 10 and "oh " or "") .. anglais(m))
  if tr("fr", "en") == "fr" then
    if h == 0 then return { "minuit", minutes } end
    return { francais(h), h == 1 and "heure" or "heures", minutes }
  end
  return { anglais(h), minutes }
end

-- Ton message, sur deux lignes au plus. Il arrive déjà échappé : « &amp; » compte pour une lettre
local LIGNE = 48
local function longueur(s)                             -- en lettres ; et ce qui tient sur une ligne, avec « … »
  local n, tient, i = 0, "", 1
  while i <= #s do
    local l = string.match(s, "^&[#%w]+;", i) or string.match(s, "^[^\128-\191][\128-\191]*", i) or string.sub(s, i, i)
    n = n + ((#l > 2 and string.sub(l, 1, 1) ~= "&") and 2 or 1)
    if n <= LIGNE - 1 then tient = tient .. l end
    i = i + #l
  end
  return n, n <= LIGNE and s or tient .. "…"
end
local function enLignes(message)
  local l = {}
  for mot in string.gmatch(message, "%S+") do
    local essai = l[#l] and l[#l] .. " " .. mot
    if essai and (#l == 2 or longueur(essai) <= LIGNE) then l[#l] = essai else table.insert(l, mot) end
  end
  for i, x in ipairs(l) do
    local _, tient = longueur(x)
    l[i] = tient
  end
  return l
end

local function moitie(a, b)                            -- couleur entre a et b
  local c = "#"
  for i = 2, 6, 2 do c = c .. string.format("%02x", (tonumber(string.sub(a, i, i + 1), 16) + tonumber(string.sub(b, i, i + 1), 16)) // 2) end
  return c
end

function M.svg(c)
  local k, r = c.couleurs, c.reglages
  local papier, encre, accent = k.mSurface or "#04100d", k.mOnSurface or "#a8d8c0", c.accentTexte or "#5fd4a0"
  local vif, sarcelle = k.mPrimary or "#5fd4a0", k.mSecondary or "#3a9d8a"
  local corps = r.VERROU_HORLOGE == "petite" and 84 or 118
  local pas, chasse = corps * 1.068, corps * .6

  -- Ce qui arrête la pluie, de haut en bas : { gauche, largeur, ligne de base, haut des lettres (nombre, ou mot et table) }
  local mots, abris = enMots(c.t.hour, c.t.min, c.tr), {}
  for i, mot in ipairs(mots) do
    mots[i] = string.upper(mot)
    local dernier = i == #mots
    local _, lettres = string.gsub(mots[i], "[^\128-\191]", "")
    table.insert(abris, { x = 150, l = lettres * chasse * (c.police and 1.15 or 1), y = 560 - (#mots - i) * pas, mot = not c.police and string.gsub(mots[i], "’", "'"),
      haut = .76 * corps, graisse = dernier and r.VERROU_HORLOGE ~= "fine" and 500 or 200, table = dernier and r.VERROU_HORLOGE ~= "fine" and LETTRES.moyen or LETTRES.fin })
  end
  local jour = c.tr(c.jour .. " " .. (c.t.day == 1 and "1er" or c.t.day) .. " " .. c.mois, c.jour .. " " .. c.t.day .. " " .. c.mois)
  table.insert(abris, { x = 150, l = (longueur(jour) + 7) * 14.4 + 18, y = 626, haut = 20 })
  table.insert(abris, { x = 150, l = 300, y = 736, haut = 36 })                                  -- le mot de passe
  local message, marge = enLignes(c.message), c.photo and 72 or 0
  for i, l in ipairs(message) do table.insert(abris, { x = 150, l = longueur(l) * 12 + 18 + marge, y = 793 + 28 * i, haut = 18 }) end

  local s = {}
  local function p(modele, ...) table.insert(s, string.format(modele, ...)) end
  p('<svg xmlns="http://www.w3.org/2000/svg" viewBox="-%d -%d 2400 1300" font-family="%sJetBrains Mono, JetBrainsMono Nerd Font Mono, DejaVu Sans Mono, monospace"><defs>',
    GAUCHE, HAUT, c.police and "'" .. c.police .. "', " or "")                                   -- entre guillemets : « 0xProto » serait refusé
  for i, couleur in ipairs({ moitie(sarcelle, k.mOutline or "#17463a"), sarcelle, vif }) do
    p('<linearGradient id="%d" x2="0" y2="1"><stop stop-color="%s" stop-opacity="0"/><stop offset="1" stop-color="%s"/></linearGradient>', i, couleur, couleur)
  end
  p('</defs><rect x="-%d" y="-%d" width="2400" height="1300" fill="%s"/>', GAUCHE, HAUT, papier)

  -- La pluie : huit filets par lettre, faits de traits de plus en plus nets vers le bas ; le dernier touche la lettre.
  -- Un tirage par filet : les autres ne bougent pas quand un mot change
  local sortes = { {}, {}, {}, {}, {}, {} }            -- trois couleurs, deux forces
  for i = -62, 208 do
    local tirage = (i + 100) * 48271 % 2147483647
    local function hasard()
      tirage = tirage * 16807 % 2147483647
      return tirage / 2147483647
    end
    hasard()
    local x = 150 + 8.85 * (i + .5) + (hasard() - .5) * 2.4
    local sorte, fin = hasard(), BAS - 90 * hasard()
    local arrete = false
    if sorte < .13 or x > 134 and x < 157 then fin = nil end
    for _, a in ipairs(abris) do
      local d = x - a.x
      if fin and not arrete and d >= 0 and d < a.l then
        arrete = true
        local haut = a.haut
        if a.mot then
          local rang = math.floor(d / chasse)
          local l = string.sub(a.mot, rang + 1, rang + 1)
          local releves = a.table[l == "-" and "tiret" or l == "'" and "apostrophe" or l]
          local n = math.floor((d / chasse - rang) * 16)
          haut = releves and tonumber(string.sub(releves, 2 * n + 1, 2 * n + 2))
          haut = haut and haut * corps / 100
        end
        fin = haut and a.y - haut - 7
      end
    end
    if fin then
      local rang, y, premier = sorte > .88 and 3 or sorte > .5 and 2 or 1, math.floor(fin), arrete
      while y > -HAUT do
        local long = (premier and 150 or 110) + math.floor(hasard() * 210)
        local fort = hasard()
        table.insert(sortes[rang * 2 - ((premier or fort > .5) and 0 or 1)],
          string.format('<path d="M%.1f %dh%sv%dh-%sz"/>', x, y - long, rang == 3 and "1.6" or "1.2", long, rang == 3 and "1.6" or "1.2"))
        y, premier = y - long - 14 - math.floor(hasard() * 70), false
      end
    end
  end
  for i, traits in ipairs(sortes) do
    p('<g fill="url(#%d)" opacity="%s">', (i + 1) // 2, i % 2 == 0 and "1" or ".7")
    table.insert(s, table.concat(traits))
    table.insert(s, "</g>")
  end

  for i, mot in ipairs(mots) do
    p('<text x="150" y="%.1f" font-size="%d" font-weight="%d" fill="%s">%s</text>', abris[i].y, corps, abris[i].graisse, i == #mots and accent or encre, mot)
  end
  p('<g fill="%s" font-size="24"><text x="159" y="626">%s:%s<tspan dx="28.8">%s</tspan></text>', encre, c.heure, c.minute, jour)
  for i, l in ipairs(message) do p('<text x="%d" y="%d" font-size="20">%s</text>', 159 + marge, 793 + 28 * i, l) end
  table.insert(s, "</g></svg>")
  return table.concat(s)
end
return M
