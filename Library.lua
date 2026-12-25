-- Storytale : la bibliotheque. Chaque ecrit ouvert (livre, lettre, note, plaque) y est range en
-- entier, pour etre relu de A a Z : un grand livre, la liste a gauche, l'ecrit a droite.
-- Par personnage ; option : commune a tous les personnages. Avec Spoken Readables, le livre
-- entier vient de ses donnees (texte de chaque page) des l'ouverture, et l'option "Tous les
-- livres" montre aussi ceux pas encore trouves. Sans lui, les pages s'ajoutent au fil de la
-- lecture : tourner les pages en coulisse derangeait la lecture du livre ouvert (pages
-- sautees, marque-page, allure du livre).

local L = DWE.L or {}
local Lib = {}
DWE.Library = Lib

--------------------------------------------------------------------------------
-- Collection
--------------------------------------------------------------------------------
-- DialogueWheelE_Library (par personnage) et DialogueWheelE_LibraryShared (commune) :
-- [cle du titre] = { t = titre, p = { pages }, z = zone, m = matiere, d = date de la premiere lecture }
local function Store(shared)
    if shared then
        if type(DialogueWheelE_LibraryShared) ~= "table" then DialogueWheelE_LibraryShared = {} end
        return DialogueWheelE_LibraryShared
    end
    if type(DialogueWheelE_Library) ~= "table" then DialogueWheelE_Library = {} end
    return DialogueWheelE_Library
end
Lib.Store = Store
function Lib.Shared() return DialogueWheelE_LibraryAll == true end

local function Clean(s)
    if type(s) ~= "string" or (issecretvalue and issecretvalue(s)) then return nil end
    return s
end
local function Norm(s)
    return (s or ""):lower():gsub("[%s%p]+", " "):gsub("^ ", ""):sub(1, 60)
end

-- Tous les ecrits du jeu (titre et texte de chaque page) : la base de Storytale (Data\Readables,
-- traduite dans la langue du jeu quand la traduction existe), sinon celle de Spoken Readables
-- (en anglais seulement). Meme forme que celle de Spoken : books[n] = { title, pages = { id } },
-- pages[id] = { text }, plus le numero de chaque ecrit (n), sa matiere (m) et ses objets.
local readCache
local function SpokenData()
    local R = rawget(_G, "StorytaleReadables")
    if type(R) == "table" and type(R.books) == "table" and type(R.pages) == "table" then
        if readCache and readCache.src == R then return readCache.d end
        local loc = rawget(_G, "StorytaleReadablesLocale")
        local lt = type(loc) == "table" and type(loc.titles) == "table" and loc.titles or {}
        local lp = type(loc) == "table" and type(loc.pages) == "table" and loc.pages or {}
        local d = { books = {}, pages = {}, own = true, byItem = R.items or {}, byObject = R.objects or {}, objOf = {} }
        for n, b in pairs(R.books) do
            d.books[n] = { title = lt[n] or b.t, pages = b.p, m = b.m, n = n }
        end
        for o, n in pairs(d.byObject) do if not d.objOf[n] or o < d.objOf[n] then d.objOf[n] = o end end
        -- (le texte d'une page n'est prepare que quand on le lit)
        setmetatable(d.pages, { __index = function(t, id)
            local txt = lp[id] or R.pages[id]
            if type(txt) ~= "string" then return nil end
            local v = { text = txt }
            rawset(t, id, v)
            return v
        end })
        readCache = { src = R, d = d }
        return d
    end
    local loc = GetLocale and GetLocale() or "enUS"
    if type(loc) ~= "string" or loc:sub(1, 2) ~= "en" then return nil end
    local d = rawget(_G, "SpokenReadablesData")
    if type(d) == "table" and type(d.books) == "table" and type(d.pages) == "table" then return d end
    return nil
end
Lib.SpokenData = SpokenData
-- Titres connus de Spoken (cle -> livre), calcules une seule fois : la liste est relue a chaque
-- rafraichissement de la bibliotheque.
local spokenTitles
local function SpokenTitles()
    local d = SpokenData()
    if not d then return nil end
    if spokenTitles and spokenTitles.d == d then return spokenTitles.map end
    local map = {}
    for _, b in pairs(d.books) do
        local k = type(b) == "table" and DWE.BookKey(b.title)
        if k and not map[k] then map[k] = b end
    end
    spokenTitles = { d = d, map = map }
    return map
end
Lib.SpokenTitles = SpokenTitles

-- Le livre `title` dans les donnees de Spoken : la liste de ses pages. Plusieurs editions sous le
-- meme titre : celle dont la premiere page ressemble a `first` (le texte vu en jeu).
function Lib.SpokenPages(title, first)
    local d = SpokenData()
    if not d or type(title) ~= "string" then return nil end
    local best, bestScore
    for _, b in pairs(d.books) do
        if type(b) == "table" and b.title == title and type(b.pages) == "table" and #b.pages > 0 then
            local p1 = d.pages[b.pages[1]]
            local score = 0
            if first and p1 and type(p1.text) == "string" then
                local a, c = Norm(first), Norm(p1.text)
                score = (a ~= "" and a:sub(1, 30) == c:sub(1, 30)) and 2 or 0
            end
            if not best or score > bestScore then best, bestScore = b, score end
        end
    end
    if not best then return nil end
    local out = {}
    for i, id in ipairs(best.pages) do
        local pg = d.pages[id]
        out[i] = pg and type(pg.text) == "string" and pg.text or ""
    end
    return out
end

local function Entry(title)
    local key = DWE.BookKey and DWE.BookKey(title)
    if not key then return nil end
    local now = time and time() or 0
    for _, shared in ipairs({ false, true }) do
        local s = Store(shared)
        local e = s[key]
        if type(e) ~= "table" then
            e = { t = title, p = {}, d = now }
            s[key] = e
        end
        -- (repris d'avant la bibliotheque, sans date : relu en jeu, il prend celle-ci)
        if (e.d or 0) == 0 then e.d = now end
        e.t = title
    end
    return key
end

-- Range la page `n` (texte `text`) du livre `title` dans les deux bibliotheques.
function Lib.AddPage(title, n, text)
    text = Clean(text)
    local key = Entry(title)
    if not key or not text or not tonumber(n) then return end
    for _, shared in ipairs({ false, true }) do
        local e = Store(shared)[key]
        e.p[tonumber(n)] = text
    end
end
-- Livre entier connu d'avance (Spoken) : toutes ses pages d'un coup, sans ecraser celles vues en jeu.
function Lib.AddBook(title, pages, zone, mat)
    local key = Entry(title)
    if not key then return end
    for _, shared in ipairs({ false, true }) do
        local e = Store(shared)[key]
        for i, t in ipairs(pages or {}) do
            if not e.p[i] and type(t) == "string" and t ~= "" then e.p[i] = t end
        end
        if zone and not e.z then e.z = zone end
        if mat and not e.m then e.m = mat end
    end
end
-- Stele que le jeu donne pour du parchemin (Khadgar a Dalaran, tablettes trolles...) : la
-- matiere que Storytale lui met a l'ecran, pour qu'elle entre au carnet d'estampages.
function Lib.FixMaterial(title)
    -- (sans le cache du texte ouvert : on peut passer avant que Storytale ne l'ait remis a zero)
    local m = DWE.OpenTrollTabletRaw and DWE.OpenTrollTabletRaw()
    if type(m) ~= "string" or not (DWE.PLATES and DWE.PLATES[m]) then return end
    for _, shared in ipairs({ false, true }) do
        local e = Lib.Get(title, shared)
        if e and not (e.m and DWE.PLATES[e.m]) then e.m = m end
    end
end
function Lib.Get(title, shared)
    local key = DWE.BookKey and DWE.BookKey(title)
    return key and Store(shared == nil and Lib.Shared() or shared)[key] or nil
end

-- Ecrit ouvert : son titre, sa zone, sa matiere ; les pages au fil de ITEM_TEXT_READY.
local open -- { title, spoken = donnees de Spoken deja cherchees }
local function Zone()
    local z = GetZoneText and Clean(GetZoneText()) or nil
    return z ~= "" and z or nil
end
-- Livres lus avant la bibliotheque : Storytale retenait deja leur titre (marque "deja lu",
-- DialogueWheelE_ReadBooks, en minuscules). Ils entrent dans la bibliotheque une fois par
-- personnage : le titre tel qu'ecrit et le texte entier quand Spoken connait le livre, sinon le
-- titre seul (le texte se garde a la prochaine ouverture en jeu).
-- Nettoyage (une fois) : les titres importes sans aucun texte (lus avant la bibliotheque, dans
-- une autre langue que celle de Spoken) sont retires ; relus en jeu, ils reviennent entiers.
function Lib.CleanEmpty()
    local n = 0
    for _, shared in ipairs({ false, true }) do
        local lib = Store(shared)
        if not lib["\0cleaned"] then
            lib["\0cleaned"] = true
            for key, e in pairs(lib) do
                if type(e) == "table" and e.d == 0 then
                    local any = false
                    for _, t in pairs(e.p or {}) do if type(t) == "string" and t ~= "" then any = true end end
                    if not any then lib[key] = nil; n = n + 1 end
                end
            end
        end
    end
    return n
end
function Lib.ImportRead()
    local lib = Store(false)
    if lib["\0imported"] then return 0 end
    lib["\0imported"] = true
    local read = rawget(_G, "DialogueWheelE_ReadBooks")
    if type(read) ~= "table" then return 0 end
    local titles = {}
    local d = SpokenData()
    if d then
        for _, b in pairs(d.books) do
            local k = type(b) == "table" and DWE.BookKey(b.title)
            if k and not titles[k] then titles[k] = b.title end
        end
    end
    local n = 0
    -- Seulement les ecrits dont on a le texte (Spoken) : un titre sans texte ne se relit pas,
    -- et un livre lu jadis dans une autre langue n'a que son titre dans cette langue.
    for key, state in pairs(read) do
        if type(key) == "string" and not lib[key] and titles[key] then
            local title = titles[key] or (key:gsub("^%l", string.upper))
            local pages = titles[key] and Lib.SpokenPages(title) or nil
            Lib.AddBook(title, pages)
            for _, shared in ipairs({ false, true }) do
                local e = Store(shared)[key]
                if e then
                    e.d = 0 -- (date de lecture inconnue)
                    if state == 2 then e.done = true end
                end
            end
            n = n + 1
        end
    end
    return n
end

-- Numero de l'objet du monde (GUID "GameObject-0-1-2-3-<numero>-<apparition>") ou de l'objet
-- du sac qui a ouvert l'ecrit : l'unite "npc" (le jeu la donne pour une note du sac), sinon
-- l'objet vise par la touche d'interaction ou sous la souris.
function Lib.Source()
    local obj, item
    for _, unit in ipairs({ "npc", "softinteract", "mouseover" }) do
        local ok, guid = pcall(UnitGUID or function() end, unit)
        guid = ok and Clean(guid) or nil
        if guid then
            local entry = guid:match("^GameObject%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
            if entry and not obj then obj = tonumber(entry) end
            if guid:match("^Item%-") and not item then
                local getID = (C_Item and C_Item.GetItemIDByGUID) or rawget(_G, "GetItemIDByGUID")
                if getID then
                    local okI, id = pcall(getID, guid)
                    if okI and type(id) == "number" then item = id end
                end
            end
        end
    end
    return obj, item
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("ITEM_TEXT_BEGIN")
ev:RegisterEvent("ITEM_TEXT_READY")
ev:RegisterEvent("ITEM_TEXT_CLOSED")
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        pcall(Lib.CleanEmpty); pcall(Lib.ImportRead)
        -- Preparee en coulisse peu apres la connexion (fenetre, liste, modeles des etageres
        -- charges un par un) : la premiere ouverture ne fige plus le jeu.
        if C_Timer and C_Timer.After then C_Timer.After(4, function() pcall(Lib.Warm) end) end
        return
    end
    if event == "ITEM_TEXT_CLOSED" then open = nil return end
    local title = ItemTextGetItem and Clean(ItemTextGetItem())
    if not title or title == "" then return end
    if event == "ITEM_TEXT_BEGIN" or not open or open.title ~= title then
        open = { title = title }
        local mat = ItemTextGetMaterial and Clean(ItemTextGetMaterial()) or nil
        Lib.AddBook(title, nil, Zone(), mat)
        Lib.FixMaterial(title)
        -- D'ou vient l'ecrit : l'objet du monde (son numero, pour montrer son vrai modele en 3D)
        -- ou l'objet du sac (pour son icone).
        local obj, item = Lib.Source()
        for _, shared in ipairs({ false, true }) do
            local e = Lib.Get(title, shared)
            if e then e.o, e.i = obj or e.o, item or e.i end
        end
    end
    if event ~= "ITEM_TEXT_READY" then return end
    local n = ItemTextGetPage and ItemTextGetPage() or 1
    local text = ItemTextGetText and ItemTextGetText()
    if DWE.PlainItemText then text = DWE.PlainItemText(text) end
    Lib.AddPage(title, n, text)
    if n == 1 then Lib.FixMaterial(title) end
    -- Livre entier depuis Spoken, des la premiere page (l'edition se reconnait a son texte).
    if n == 1 and not open.spoken then
        open.spoken = true
        local pages = Lib.SpokenPages(title, Clean(text))
        if pages then Lib.AddBook(title, pages) end
    end
    -- Derniere page atteinte : le livre est complet (sinon la bibliotheque le dit).
    if not (ItemTextHasNextPage and ItemTextHasNextPage()) then
        for _, shared in ipairs({ false, true }) do
            local e = Lib.Get(title, shared)
            if e then e.done = true end
        end
    end
end)

--------------------------------------------------------------------------------
-- Liste
--------------------------------------------------------------------------------
-- Genre d'un ecrit : plaque (matiere gravee), lettre (une seule page) ou livre.
local OBJ_KIND_OF -- (table des objets du monde, plus bas)
-- Objets graves qu'on porte sur soi (le jeu les affiche sur du parchemin) : tablettes, runes,
-- legendes trolles sur pierre. Ils vont au carnet d'estampages, pas sur les etageres.
Lib.ENGRAVED_ITEMS = {
    [2005] = "The First Troll Legend", [2006] = "The Second Troll Legend", [2007] = "The Third Troll Legend",
    [2008] = "The Fourth Troll Legend", [6488] = "Simple Tablet", [9242] = "Ancient Tablet",
    [9554] = "Encrypted Tablet", [9561] = "Hallowed Tablet", [9562] = "Rune-Inscribed Tablet",
    [9564] = "Etched Tablet", [9575] = "Glyphic Tablet", [9543] = "Simple Rune", [9550] = "Encrypted Rune",
    [9556] = "Hallowed Rune", [9563] = "Consecrated Rune", [9566] = "Etched Rune",
}
Lib.ENGRAVED_TITLES = {}
for _, t in pairs(Lib.ENGRAVED_ITEMS) do Lib.ENGRAVED_TITLES[t] = true end
local function Engraved(item, title)
    return (item and Lib.ENGRAVED_ITEMS[item] ~= nil) or (title and Lib.ENGRAVED_TITLES[title]) or false
end
local function Kind(e)
    local n = 0
    for _ in pairs(e.p or {}) do n = n + 1 end
    -- (une matiere de plaque sur un texte de plusieurs pages, c'est un livre relie de metal,
    -- comme le manuel d'ingenierie de Forgefer ou les librams : sur les etageres, pas au carnet)
    if e.m and DWE.PLATES and DWE.PLATES[e.m] and n <= 1 then return "plate" end
    if Engraved(e.i, e.t) then return "plate" end
    -- Objet du monde connu : plaque, stele, statue, tombe... ou affiche, ou livre.
    local k = OBJ_KIND_OF and OBJ_KIND_OF(e.o, e.t)
    if k then return k end
    if n <= 1 then return "letter" end
    return "book"
end
Lib.Kind = Kind

-- Les ecrits a montrer : ceux trouves ; avec "Tous les livres" (et Spoken), aussi les autres.
-- Chaque ligne : { key, title, entry (nil si pas encore trouve), kind }.
function Lib.List(filter, search, sort)
    local s = Store(Lib.Shared())
    local rows, seen = {}, {}
    for key, e in pairs(s) do
        if type(e) == "table" and type(e.t) == "string" then
            rows[#rows + 1] = { key = key, title = e.t, entry = e, kind = Kind(e) }
            seen[key] = true
        end
    end
    local found = #rows
    local total = found
    local titles = SpokenTitles()
    if titles then
        -- (un ecrit trouve se reconnait aussi a son objet : sans traduction, la base garde le titre
        -- anglais, alors que le jeu l'a montre dans sa langue)
        local d = SpokenData()
        local foundN = {}
        if d and d.own then
            for _, r in ipairs(rows) do
                local e = r.entry
                local n = (e.o and d.byObject[e.o]) or (e.i and d.byItem[e.i])
                if n then foundN[n] = true end
            end
        end
        total = 0
        for k, b in pairs(titles) do
            if not (b.n and foundN[b.n] and not seen[k]) then total = total + 1 end
            -- (pas encore trouves : seulement comptes, pas ranges ; l'option "Tous les livres"
            -- les met sur les etageres, lisibles)
            if not seen[k] and not (b.n and foundN[b.n]) and DialogueWheelE_LibraryUnlock == true then
                local obj = d and d.objOf and b.n and d.objOf[b.n]
                local kind = (b.m and #b.pages <= 1 and "plate") or (obj and Lib.OBJ_KIND and Lib.OBJ_KIND[obj]) or OBJ_KIND_OF(nil, b.title)
                    or (Engraved(nil, b.title) and "plate") or (#b.pages > 1 and "book" or "letter")
                rows[#rows + 1] = { key = k, title = b.title, kind = kind, n = b.n, locked = DialogueWheelE_LibraryUnlock ~= true }
                if DialogueWheelE_LibraryUnlock == true then rows[#rows].spoken = b end
            end
        end
        -- (des ecrits trouves en jeu que Spoken ne connait pas s'ajoutent au total)
        for k in pairs(seen) do if not titles[k] then total = total + 1 end end
    end
    local q = type(search) == "string" and search:lower() or ""
    local out = {}
    for _, r in ipairs(rows) do
        -- (plaques, steles, monuments, tombes : pas sur les etageres, ils auront leur propre vue)
        local okKind = (not filter or filter == "all") and r.kind ~= "plate" or filter == r.kind
        local okSearch = q == "" or r.title:lower():find(q, 1, true)
        if okKind and okSearch then out[#out + 1] = r end
    end
    table.sort(out, function(a, b)
        if (a.locked or false) ~= (b.locked or false) then return not a.locked end
        if sort == "found" and (a.entry ~= nil) ~= (b.entry ~= nil) then return a.entry ~= nil end
        if sort == "recent" and a.entry and b.entry and (a.entry.d or 0) ~= (b.entry.d or 0) then
            return (a.entry.d or 0) > (b.entry.d or 0)
        end
        return a.title:lower() < b.title:lower()
    end)
    return out, found, total
end

-- Pages d'une ligne, dans l'ordre (trous bouches avec les donnees de Spoken).
-- Second resultat : le livre est-il complet (derniere page atteinte en jeu, ou connu de Spoken) ?
-- Codes du jeu dans un texte ($N le nom du joueur, $C sa classe, $R sa race, $G il:elle;) :
-- remplaces comme le jeu le fait.
function Lib.FillCodes(t)
    if type(t) ~= "string" or not t:find("$", 1, true) then return t end
    local name = UnitName and UnitName("player") or "?"
    local class = UnitClass and UnitClass("player") or "?"
    local race = UnitRace and UnitRace("player") or "?"
    local female = UnitSex and UnitSex("player") == 3
    t = t:gsub("%$[Gg]%s*([^:;]*):([^;]*);", function(m, f) return female and f or m end)
    t = t:gsub("%$[Nn]", name):gsub("%$[Cc]", class):gsub("%$[Rr]", race)
    return t
end
function Lib.Pages(row)
    local pages, whole = Lib.PagesRaw(row)
    for i, t in ipairs(pages) do pages[i] = Lib.FillCodes(t) end
    return pages, whole
end
function Lib.PagesRaw(row)
    local pages = {}
    if row.entry then
        local max = 0
        for i in pairs(row.entry.p or {}) do if i > max then max = i end end
        local fill = Lib.SpokenPages(row.title, row.entry.p[1])
        for i = 1, math.max(max, fill and #fill or 0) do
            pages[i] = row.entry.p[i] or (fill and fill[i]) or ""
        end
        return pages, (row.entry.done or fill ~= nil) and true or false
    elseif row.spoken then
        pages = Lib.SpokenPages(row.title) or {}
    end
    return pages, true
end


--------------------------------------------------------------------------------
-- Fenetre : une piece de bibliotheque. A gauche deux bibliotheques (LibraryBookcase.png),
-- un dos de livre par ecrit ; a droite, sur le mur, le titre, la recherche et les filtres, et le
-- pupitre (LibraryLectern.png) ou le livre choisi (par defaut le dernier lu) est presente. Un
-- clic sur lui l'ouvre dans le grand livre peint (BookSpread.png), deux pages a la fois.
--------------------------------------------------------------------------------
local ADDON = "Interface\\AddOns\\Storytale\\"
local W, H = 1000, 600
local INK = { 0.17, 0.10, 0.04 }
local HEAD = { 0.40, 0.16, 0.04 }
local GOLD = { 1, 0.86, 0.55 }
local PALE = { 0.92, 0.84, 0.68 }

-- Bibliotheque (texture 512x1024) : etageres, en pixels de la texture : bord gauche et droit de
-- l'interieur, et pour chaque etagere le haut et le plancher.
local CASE = { left = 127, right = 384, contentL = 71, contentR = 440,
    tops = { 161, 255, 350, 444, 554, 657, 767, 874 },
    floors = { 240, 329, 427, 526, 628, 735, 841, 964 } }
local CASE_H = 540
local CS = CASE_H / 1024
-- Pupitre (texture 1024x1024) : son plateau (x gauche, x droit, haut, bas).
local LECTERN = { size = 360, top = { 187, 861, 18, 215 } } -- (plateau mesure sur l'image)

local room, reader, ui
local state = { filter = "all", search = "", sort = "az", shelf = 1, page = 1 }
Lib.state = state
-- Tri par defaut : "trouves d'abord" quand "Tous les livres" est coche, A-Z sinon, tant que le
-- joueur n'a pas choisi lui-meme (son choix est garde ; recocher l'option revient au defaut).
local sortUnlock
function Lib.SyncSort()
    local on = DialogueWheelE_LibraryUnlock == true
    if on ~= sortUnlock then state.sortChosen = nil; sortUnlock = on; state.shelf = 1 end
    if not on and state.sort == "found" then state.sort = "az" end
    if not state.sortChosen then state.sort = on and "found" or "az" end
end
Lib.state = state

local function Font(fs, size, color)
    local face = DWE.FontPath and DWE.ThemeFontId and DWE.FontPath(DWE.ThemeFontId()) or STANDARD_TEXT_FONT
    if DWE.SafeSetFont then DWE.SafeSetFont(fs, face, size) else fs:SetFont(face, size) end
    fs:SetTextColor(color[1], color[2], color[3])
end

local Refresh, RefreshReader

local function TextButton(parent, text, onClick, color)
    color = color or PALE
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(18)
    local fs = b:CreateFontString(nil, "OVERLAY")
    fs:SetPoint("CENTER")
    b.text, b.color = fs, color
    b:SetFontString(fs)
    Font(fs, 13, color)
    fs:SetShadowOffset(1, -1)
    b:SetText(text)
    b:SetWidth(math.max(20, (fs:GetStringWidth() or 30) + 10))
    b:SetScript("OnClick", onClick)
    b:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 0.95, 0.7) end)
    b:SetScript("OnLeave", function(self) local c = self.color; self.text:SetTextColor(c[1], c[2], c[3]); if self.id then Refresh() end end)
    return b
end

-- Couleur et allure du dos d'un ecrit : un cuir par livre (tire de son titre), le parchemin
-- pour une lettre, la pierre ou le metal pour une plaque.
local LEATHER = { { 0.45, 0.12, 0.10 }, { 0.15, 0.24, 0.40 }, { 0.18, 0.32, 0.18 }, { 0.42, 0.28, 0.12 },
    { 0.32, 0.15, 0.30 }, { 0.52, 0.38, 0.16 }, { 0.25, 0.20, 0.16 }, { 0.12, 0.30, 0.32 } }
local METAL = { Stone = { 0.50, 0.49, 0.46 }, Marble = { 0.78, 0.76, 0.72 }, Bronze = { 0.55, 0.38, 0.18 },
    Silver = { 0.70, 0.72, 0.76 }, Dalaran = { 0.45, 0.30, 0.62 } }
local function Hash(s)
    local h = 7
    for i = 1, #s do h = (h * 31 + s:byte(i)) % 1000003 end
    return h
end
function Lib.Spine(row)
    local h = Hash(row.title or "")
    local e = row.entry
    local n = 0
    for _ in pairs(e and e.p or {}) do n = n + 1 end
    if row.kind == "plate" then
        return METAL[e and e.m] or METAL.Stone, 12, 0.62 + (h % 10) / 100
    elseif row.kind == "letter" then
        return { 0.82, 0.74, 0.56 }, 5, 0.55 + (h % 15) / 100
    end
    return LEATHER[h % #LEATHER + 1], math.min(15, 7 + math.max(n, 2)), 0.70 + (h % 20) / 100
end

-- Emplacements des etageres pour le style choisi : { x, y (plancher), largeur, hauteur },
-- dans l'ordre ou elles se remplissent. "room" : les deux bibliotheques entieres ; "simple" :
-- une seule grande etagere, faite des rangees decoupees dans la bibliotheque et elargies
-- (le bord gauche et le bord droit gardes tels quels, le milieu etire en largeur), sans fond.
local SIMPLE = { rows = { 2, 3, 4, 5, 6, 7 }, scale = 0.7, wide = 2.2, gap = 0, top = 150, left = 14 }
-- (haut et bas du meuble dans l'image : corniche, et socle avec ses pieds)
local CAP_TOP, CAP_BOT = { 104, 161 }, { 964, 1014 }
function Lib.Style() return DialogueWheelE_LibraryStyle == "simple" and "simple" or "room" end
local function SimpleRow(i, y)
    local k = SIMPLE.scale
    local edgeL = (CASE.left - CASE.contentL) * k
    local mid = (CASE.right - CASE.left) * k * SIMPLE.wide
    local edgeR = (CASE.contentR - CASE.right) * k
    local h = (CASE.floors[i] - CASE.tops[i] + 18) * k
    return { x = SIMPLE.left, top = y, edgeL = edgeL, mid = mid, edgeR = edgeR, h = h, i = i,
        w = edgeL + mid + edgeR, floor = y + (CASE.floors[i] - CASE.tops[i]) * k, inner = (CASE.floors[i] - CASE.tops[i]) * k }
end
local function SlotsOf(style)
    local slots = {}
    if style == "simple" then
        local y = SIMPLE.top
        for _, i in ipairs(SIMPLE.rows) do
            local r = SimpleRow(i, y)
            slots[#slots + 1] = { x = r.x + r.edgeL, fromTop = r.floor, w = r.mid, h = r.inner, strip = r }
            y = y + r.h + SIMPLE.gap
        end
        return slots
    end
    local caseW = (CASE.contentR - CASE.contentL) * CS
    for c = 1, 2 do
        local caseX = 24 + (c - 1) * (caseW + 6)
        for i = 1, #CASE.tops do
            slots[#slots + 1] = { x = caseX + (CASE.left - CASE.contentL) * CS, y = 20 + (1024 - CASE.floors[i]) * CS,
                w = (CASE.right - CASE.left) * CS, h = (CASE.floors[i] - CASE.tops[i]) * CS, box = "case" .. c }
        end
    end
    return slots
end
Lib.SlotsOf = SlotsOf
local function SimpleSize()
    local y = SIMPLE.top
    local w = 0
    for _, i in ipairs(SIMPLE.rows) do
        local r = SimpleRow(i, y)
        y = y + r.h + SIMPLE.gap
        w = r.w
    end
    return math.floor(w + 2 * SIMPLE.left), math.floor(y + 24)
end

-- Modeles 3D du jeu (fichiers .m2 du client) pour chaque sorte d'ecrit. Les livres prennent la
-- couleur la plus proche de leur dos ; les lettres un parchemin ; les plaques une tablette.
local MODELS = {
    book = { { 200903, .45, .28, .16 }, { 200905, .55, .12, .10 }, { 200902, .14, .22, .45 },
             { 200904, .14, .36, .18 }, { 200901, .12, .12, .12 } },
    letter = 201113, -- world/goober/g_scroll01.m2 (ouvert)
    rolled = 198453, -- world/generic/human/passive doodads/scrolls/scrollb01.m2 (enroule)
    plate = 201080,  -- world/goober/g_netablet.m2
}
Lib.MODELS = MODELS
-- Modele d'une plaque dont l'objet n'est pas dans la table, selon sa matiere.
-- (Dalaran : la plaque de la statue d'Antonidas, meme texture que la stele de Khadgar)
Lib.MAT_MODEL = { Bronze = 199983, Dalaran = 243188 }
-- Le vrai modele de chaque ecrit pose dans le monde : objet du jeu (entree) -> fichier du modele.
-- Les livres du monde sont ouverts : on prend la meme reliure, fermee (meme couleur, meme
-- forme). Plaques, steles, statues, tombes : leur propre modele. Titres anglais -> objet, pour
-- les ecrits gardes avant que l'objet soit note. (Table tiree des donnees du jeu Classic.)
local OBJ_MODEL = {
    [37] = 189534, -- Eliza\'s Tombstone
    [1726] = 198409, -- Missing: Corporal Keeshan
    [2082] = 204142, -- Uther the Lightbringer
    [19025] = 201080, -- Ancient Inscription
    [21004] = 199349, -- Monument to Grom Hellscream
    [21581] = 200902, -- Aftermath of the Second War
    [21582] = 200904, -- Beyond the Dark Portal
    [21583] = 200903, -- The Kaldorei and the Well of Eternity
    [24777] = 189534, -- Yuriv\'s Tombstone
    [25329] = 199983, -- Kurdran Wildhammer
    [25330] = 199983, -- General Turalyon
    [25331] = 199983, -- Ranger Captain Alleria Windrunner
    [25332] = 199983, -- Danath Trollbane
    [25333] = 199983, -- Archmage Khadgar of the Kirin Tor
    [123463] = 200904, -- Baelog\'s Journal
    [124374] = 190929, -- Horatio Montgomery, M.D.
    [164820] = 203051, -- Dark Keeper Nameplate
    [164821] = 203051, -- Dark Keeper Nameplate
    [164822] = 203051, -- Dark Keeper Nameplate
    [164823] = 203051, -- Dark Keeper Nameplate
    [164824] = 203051, -- Dark Keeper Nameplate
    [164825] = 203051, -- Dark Keeper Nameplate
    [174746] = 199985, -- Etched Note
    [175658] = 199983, -- The Armor of Mannoroth
    [175659] = 199985, -- Here Lies King Terenas Menethil II
    [175679] = 199983, -- The Skull of Tyrannistrasz
    [175680] = 199983, -- Fossilized Egg
    [175681] = 199983, -- Roc Talon
    [175682] = 199983, -- Geru Strider
    [175683] = 199983, -- Toothgnasher\'s Skeleton
    [175684] = 199983, -- Saurial Egg
    [175685] = 199983, -- Pteradon Skeleton
    [175686] = 199983, -- Highborne Astrolabe
    [175687] = 199983, -- Uldaman Relics
    [175688] = 199983, -- Horde Catapult
    [175689] = 199983, -- Uldaman Reliefs
    [175724] = 200901, -- Sargeras and the Betrayal
    [175725] = 200902, -- The Old Gods and the Ordering of Azeroth
    [175726] = 200903, -- Charge of the Dragonflights
    [175727] = 200904, -- The War of the Ancients
    [175729] = 200904, -- Mount Hyjal and Illidan\'s Gift
    [175730] = 200904, -- The World Tree and the Emerald Dream
    [175731] = 200902, -- Exile of the High Elves
    [175732] = 200903, -- The Sentinels and the Long Vigil
    [175733] = 200905, -- The Founding of Quel\'Thalas
    [175734] = 200904, -- Arathor and the Troll Wars
    [175735] = 200901, -- The Guardians of Tirisfal
    [175736] = 200902, -- Ironforge - the Awakening of the Dwarves
    [175737] = 200903, -- The Seven Kingdoms
    [175738] = 200905, -- Aegwynn and the Dragon Hunt
    [175739] = 200903, -- War of the Three Hammers
    [175740] = 200904, -- The Last Guardian
    [175741] = 200901, -- Kil\'jaeden and the Shadow Pact
    [175742] = 200903, -- Rise of the Horde
    [175745] = 200902, -- The Dark Portal and the Fall of Stormwin
    [175746] = 200902, -- The Alliance of Lordaeron
    [175747] = 200905, -- The Invasion of Draenor
    [175748] = 200901, -- The Birth of the Lich King
    [175749] = 200904, -- Icecrown and the Frozen Throne
    [175750] = 200903, -- The Battle of Grim Batol
    [175751] = 200905, -- Lethargy of the Orcs
    [175752] = 200904, -- The New Horde
    [175753] = 200902, -- War of the Spider
    [175754] = 200901, -- Kel\'Thuzad and the Forming of the Scour
    [175756] = 200901, -- The Scourge of Lordaeron
    [175757] = 200904, -- Sunwell - The Fall of Quel\'Thalas
    [175758] = 200903, -- Archimonde\'s Return and the Flight to K
    [175759] = 200901, -- The Betrayer Ascendant
    [175760] = 200905, -- Rise of the Blood Elves
    [175761] = 200904, -- Civil War in the Plaguelands
    [175762] = 200903, -- The Lich King Triumphant
    [175763] = 200903, -- Old Hatreds - The Colonization of Kalimd
    [175771] = 199983, -- Arellas Fireleaf
    [175772] = 199983, -- Admiral Barean Westwind
    [175773] = 199983, -- Dorgar Stoenbrow
    [175774] = 199983, -- Fellari Swiftarrow
    [175775] = 199983, -- Ferren Marcus
    [175776] = 199983, -- Harthal Truesight
    [175777] = 199983, -- Holia Sunshield
    [175778] = 199983, -- Invar One-Arm
    [175779] = 199983, -- Orman of Stromgarde
    [175780] = 199983, -- Valea Twinblades
    [175781] = 199983, -- Yana Bloodspear
    [175854] = 200904, -- The Twin Empires
    [175855] = 200902, -- Empires\' Fall
    [175856] = 200905, -- Wrath of Soulflayer
    [175933] = 190635, -- Decorated Headstone
    [177199] = 199983, -- Archbishop Alonsus Faol
    [177200] = 199983, -- King Llane I of the House of Wrynn
    [177201] = 199983, -- Grand Admiral Daelin Proudmoore
    [177202] = 199983, -- Lady Mara Fordragon
    [177204] = 200552, -- Sorrow of the Earthmother
    [177205] = 200552, -- Forestlord and the first Druids
    [177207] = 200554, -- Mists of Dawn
    [177208] = 200554, -- The White Stag and the Moon
    [177209] = 200554, -- Hatred of the Centaur
    [177222] = 199983, -- Pteradon Skeleton
    [179706] = 200902, -- A Treatise on Military Ranks (bleu, comme son modele du monde mal cadre sur le pupitre)
    [179707] = 198026, -- Military Ranks of the Horde & Alliance
    [179735] = 199981, -- Alliance Military Ranks
    [179741] = 199983, -- Horde Military Ranks
    [179909] = 199989, -- Rock of Durotan
    [180367] = 200640, -- Altar of Zanza
    [181062] = 189536, -- In Loving Memory
    [181475] = 199983, -- Monument of Remembrance
    [181573] = 189817, -- Jar of ashes
    [181895] = 198023, -- Trans-dimensional Ship Repair for Simple
    [182203] = 200904, -- The Green Hills of Stranglethorn
}
local OBJ_KIND = {
    [37] = "plate",
    [1726] = "letter",
    [2082] = "plate",
    [19025] = "plate",
    [21004] = "plate",
    [21581] = "book",
    [21582] = "book",
    [21583] = "book",
    [24777] = "plate",
    [25329] = "plate",
    [25330] = "plate",
    [25331] = "plate",
    [25332] = "plate",
    [25333] = "plate",
    [123463] = "book",
    [124374] = "plate",
    [164820] = "plate",
    [164821] = "plate",
    [164822] = "plate",
    [164823] = "plate",
    [164824] = "plate",
    [164825] = "plate",
    [174746] = "plate",
    [175658] = "plate",
    [175659] = "plate",
    [175679] = "plate",
    [175680] = "plate",
    [175681] = "plate",
    [175682] = "plate",
    [175683] = "plate",
    [175684] = "plate",
    [175685] = "plate",
    [175686] = "plate",
    [175687] = "plate",
    [175688] = "plate",
    [175689] = "plate",
    [175724] = "book",
    [175725] = "book",
    [175726] = "book",
    [175727] = "book",
    [175729] = "book",
    [175730] = "book",
    [175731] = "book",
    [175732] = "book",
    [175733] = "book",
    [175734] = "book",
    [175735] = "book",
    [175736] = "book",
    [175737] = "book",
    [175738] = "book",
    [175739] = "book",
    [175740] = "book",
    [175741] = "book",
    [175742] = "book",
    [175745] = "book",
    [175746] = "book",
    [175747] = "book",
    [175748] = "book",
    [175749] = "book",
    [175750] = "book",
    [175751] = "book",
    [175752] = "book",
    [175753] = "book",
    [175754] = "book",
    [175756] = "book",
    [175757] = "book",
    [175758] = "book",
    [175759] = "book",
    [175760] = "book",
    [175761] = "book",
    [175762] = "book",
    [175763] = "book",
    [175771] = "plate",
    [175772] = "plate",
    [175773] = "plate",
    [175774] = "plate",
    [175775] = "plate",
    [175776] = "plate",
    [175777] = "plate",
    [175778] = "plate",
    [175779] = "plate",
    [175780] = "plate",
    [175781] = "plate",
    [175854] = "book",
    [175855] = "book",
    [175856] = "book",
    [175933] = "plate",
    [177199] = "plate",
    [177200] = "plate",
    [177201] = "plate",
    [177202] = "plate",
    [177204] = "letter",
    [177205] = "letter",
    [177207] = "letter",
    [177208] = "letter",
    [177209] = "letter",
    [177222] = "plate",
    [179706] = "book",
    [179707] = "book",
    [179735] = "plate",
    [179741] = "plate",
    [179909] = "plate",
    [180367] = "plate",
    [181062] = "plate",
    [181475] = "plate",
    [181573] = "plate",
    [181895] = "book",
    [182203] = "book",
}
local TITLE_OBJ = {
    ["Eliza's Tombstone"] = 37,
    ["Missing: Corporal Keeshan"] = 1726,
    ["Uther the Lightbringer"] = 2082,
    ["Ancient Inscription"] = 19025,
    ["Monument to Grom Hellscream"] = 21004,
    ["Aftermath of the Second War"] = 21581,
    ["Beyond the Dark Portal"] = 21582,
    ["The Kaldorei and the Well of Eternity"] = 21583,
    ["Yuriv's Tombstone"] = 24777,
    ["Kurdran Wildhammer"] = 25329,
    ["General Turalyon"] = 25330,
    ["Ranger Captain Alleria Windrunner"] = 25331,
    ["Danath Trollbane"] = 25332,
    ["Archmage Khadgar of the Kirin Tor"] = 25333,
    ["Baelog's Journal"] = 123463,
    ["Horatio Montgomery, M.D."] = 124374,
    ["Dark Keeper Nameplate"] = 164820,
    ["Dark Keeper Nameplate"] = 164821,
    ["Dark Keeper Nameplate"] = 164822,
    ["Dark Keeper Nameplate"] = 164823,
    ["Dark Keeper Nameplate"] = 164824,
    ["Dark Keeper Nameplate"] = 164825,
    ["Etched Note"] = 174746,
    ["The Armor of Mannoroth"] = 175658,
    ["Here Lies King Terenas Menethil II"] = 175659,
    ["The Skull of Tyrannistrasz"] = 175679,
    ["Fossilized Egg"] = 175680,
    ["Roc Talon"] = 175681,
    ["Geru Strider"] = 175682,
    ["Toothgnasher's Skeleton"] = 175683,
    ["Saurial Egg"] = 175684,
    ["Pteradon Skeleton"] = 175685,
    ["Highborne Astrolabe"] = 175686,
    ["Uldaman Relics"] = 175687,
    ["Horde Catapult"] = 175688,
    ["Uldaman Reliefs"] = 175689,
    ["Sargeras and the Betrayal"] = 175724,
    ["The Old Gods and the Ordering of Azeroth"] = 175725,
    ["Charge of the Dragonflights"] = 175726,
    ["The War of the Ancients"] = 175727,
    ["Mount Hyjal and Illidan's Gift"] = 175729,
    ["The World Tree and the Emerald Dream"] = 175730,
    ["Exile of the High Elves"] = 175731,
    ["The Sentinels and the Long Vigil"] = 175732,
    ["The Founding of Quel'Thalas"] = 175733,
    ["Arathor and the Troll Wars"] = 175734,
    ["The Guardians of Tirisfal"] = 175735,
    ["Ironforge - the Awakening of the Dwarves"] = 175736,
    ["The Seven Kingdoms"] = 175737,
    ["Aegwynn and the Dragon Hunt"] = 175738,
    ["War of the Three Hammers"] = 175739,
    ["The Last Guardian"] = 175740,
    ["Kil'jaeden and the Shadow Pact"] = 175741,
    ["Rise of the Horde"] = 175742,
    ["The Dark Portal and the Fall of Stormwind"] = 175745,
    ["The Alliance of Lordaeron"] = 175746,
    ["The Invasion of Draenor"] = 175747,
    ["The Birth of the Lich King"] = 175748,
    ["Icecrown and the Frozen Throne"] = 175749,
    ["The Battle of Grim Batol"] = 175750,
    ["Lethargy of the Orcs"] = 175751,
    ["The New Horde"] = 175752,
    ["War of the Spider"] = 175753,
    ["Kel'Thuzad and the Forming of the Scourge"] = 175754,
    ["The Scourge of Lordaeron"] = 175756,
    ["Sunwell - The Fall of Quel'Thalas"] = 175757,
    ["Archimonde's Return and the Flight to Kalimdor"] = 175758,
    ["The Betrayer Ascendant"] = 175759,
    ["Rise of the Blood Elves"] = 175760,
    ["Civil War in the Plaguelands"] = 175761,
    ["The Lich King Triumphant"] = 175762,
    ["Old Hatreds - The Colonization of Kalimdor"] = 175763,
    ["Arellas Fireleaf"] = 175771,
    ["Admiral Barean Westwind"] = 175772,
    ["Dorgar Stoenbrow"] = 175773,
    ["Fellari Swiftarrow"] = 175774,
    ["Ferren Marcus"] = 175775,
    ["Harthal Truesight"] = 175776,
    ["Holia Sunshield"] = 175777,
    ["Invar One-Arm"] = 175778,
    ["Orman of Stromgarde"] = 175779,
    ["Valea Twinblades"] = 175780,
    ["Yana Bloodspear"] = 175781,
    ["The Twin Empires"] = 175854,
    ["Empires' Fall"] = 175855,
    ["Wrath of Soulflayer"] = 175856,
    ["Decorated Headstone"] = 175933,
    ["Archbishop Alonsus Faol"] = 177199,
    ["King Llane I of the House of Wrynn"] = 177200,
    ["Grand Admiral Daelin Proudmoore"] = 177201,
    ["Lady Mara Fordragon"] = 177202,
    ["Sorrow of the Earthmother"] = 177204,
    ["Forestlord and the first Druids"] = 177205,
    ["Mists of Dawn"] = 177207,
    ["The White Stag and the Moon"] = 177208,
    ["Hatred of the Centaur"] = 177209,
    ["Pteradon Skeleton"] = 177222,
    ["A Treatise on Military Ranks"] = 179706,
    ["Military Ranks of the Horde & Alliance"] = 179707,
    ["Alliance Military Ranks"] = 179735,
    ["Horde Military Ranks"] = 179741,
    ["Rock of Durotan"] = 179909,
    ["Altar of Zanza"] = 180367,
    ["In Loving Memory"] = 181062,
}
Lib.OBJ_MODEL, Lib.TITLE_OBJ, Lib.OBJ_KIND = OBJ_MODEL, TITLE_OBJ, OBJ_KIND
function OBJ_KIND_OF(o, title)
    o = o or TITLE_OBJ[title or ""]
    return o and OBJ_KIND[o] or nil
end
-- `where` : "shelf" (etageres : lettres et parchemins enroules) ou "lectern" (pupitre : ouverts).
-- Parchemins : sur les etageres, ceux d'Uldaman (feuillet plie, debout ; paire de rouleaux,
-- couchee) ; sur le pupitre, le vrai modele s'il est connu, sinon un parchemin ouvert du jeu.
-- Le meme parchemin garde toujours le meme (choisi par son titre).
-- Parchemin couche vu par le bout (paire de rouleaux d'Uldaman) : largeur et hauteur visibles,
-- en part de la hauteur du rayon (mesurees en jeu a cette distance).
Lib.BOOK_THICK = 0.23 -- (epaisseur d'un livre debout, en part de sa hauteur)
-- (le modele est un parchemin a deux rouleaux : vu par le bout, deux cercles ; on n'en montre
-- qu'un, le cadre etant juste assez large et la camera decalee sur lui : un cercle = un ecrit)
Lib.SCROLL_PILE = { dist = 0.9, w = 0.171, dia = 0.171 }
Lib.SHELF_BOOK_OK = { [200900] = true, [200901] = true, [200902] = true, [200903] = true, [200904] = true, [200905] = true }
Lib.SCROLL_SHELF = { 203430 } -- (Uldaman scroll 2, vu par le bout : un rouleau)
Lib.SCROLL_POSED = { [203430] = true } -- (modeles dont la vue sur le rayon est reglee)
-- Rouleaux qui se tiennent debout sur le rayon (et leur vue : /storytale libpose sheet ...).
Lib.SHEET_MODELS = {}
Lib.SHEET_POSE = { dist = 1.0, yaw = 0, pitch = 0, roll = 0, vfrac = 0.55, across = 1.0 }
Lib.SCROLL_OPEN = { 198451, 198452, 198454, 198455, 201113 }
local function TitleHash(t)
    local h = 0
    for k = 1, #(t or "") do h = (h * 31 + t:byte(k)) % 100003 end
    return h
end
function Lib.ModelFor(row, where)
    local o = (row.entry and row.entry.o) or TITLE_OBJ[row.title or ""]
    -- (carnet d'estampages : la piece exposee du musee plutot que sa plaque, quand elle est connue)
    if where == "rub" then
        local ex = o and Lib.ExhibitModel and Lib.ExhibitModel(o)
        if ex then return ex end
        where = "lectern"
    end
    if row.kind == "letter" and where == "shelf" then
        -- (le choix fait dans la fenetre d'essai ne vaut que pour un modele dont la vue sur le
        -- rayon est reglee : les autres, vus par le bout, ne ressemblent a rien)
        local pick = tonumber(DialogueWheelE_LibraryScroll)
        if pick and Lib.SCROLL_POSED[pick] then return pick end
        return Lib.SCROLL_SHELF[TitleHash(row.title) % #Lib.SCROLL_SHELF + 1]
    end
    -- (sur les etageres, seuls les livres g_book01 se tiennent debout de profil ; les autres
    -- reliures du jeu montraient leur couverture de face : on prend la g_book01 la plus proche)
    if o and OBJ_MODEL[o] and not (where == "shelf" and row.kind == "book" and not Lib.SHELF_BOOK_OK[OBJ_MODEL[o]]) then
        return OBJ_MODEL[o]
    end
    if row.kind == "letter" then return Lib.SCROLL_OPEN[TitleHash(row.title) % #Lib.SCROLL_OPEN + 1] end
    if row.kind == "plate" then
        -- (objet inconnu de la table, ajoute par le serveur : le modele de sa matiere, sinon
        -- celui du meme titre)
        local e = row.entry
        if e and e.m and Lib.MAT_MODEL[e.m] then return Lib.MAT_MODEL[e.m] end
        local t = TITLE_OBJ[row.title or ""]
        if t and OBJ_MODEL[t] then return OBJ_MODEL[t] end
        return MODELS.plate
    end
    local c = Lib.Spine(row)
    local best, bd = MODELS.book[1][1], math.huge
    for _, b in ipairs(MODELS.book) do
        local d = (b[2] - c[1]) ^ 2 + (b[3] - c[2]) ^ 2 + (b[4] - c[3]) ^ 2
        if d < bd then best, bd = b[1], d end
    end
    return best
end
-- Scene 3D (ModelScene) : un seul acteur, centre sur lui-meme, mis a l'echelle pour que sa
-- plus grande dimension tienne dans le cadre, tourne selon la pose (lacet, tangage, roulis en
-- degres), camera fixe face a lui. `dist` : 1 = le modele remplit le cadre ; plus = plus petit.
local function NewScene(parent)
    local ok, sc = pcall(CreateFrame, "ModelScene", nil, parent)
    if not (ok and sc and sc.CreateActor) then return nil end
    sc:EnableMouse(false)
    local okA, actor = pcall(sc.CreateActor, sc)
    if not (okA and actor) then return nil end
    sc.actor = actor
    return sc
end
Lib.NewScene = NewScene
-- Taille connue des modeles (plus grande dimension), si le jeu ne donne pas leur boite.
Lib.KNOWN_SIZE = {}
local FOV = math.rad(30)
local function Frame(sc, pose)
    local a = sc.actor
    -- Taille mesuree une seule fois par modele, a l'echelle 1 (la boite mesuree ensuite est
    -- deja mise a l'echelle : la remesurer annulait le cadrage, livres trop petits).
    local size = sc.size
    if not size and a.GetMaxBoundingBox then
        local ok, x1, y1, z1, x2, y2, z2 = pcall(a.GetMaxBoundingBox, a)
        if ok and type(x1) == "table" then
            x1, y1, z1, x2, y2, z2 = x1.x, x1.y, x1.z, y1.x, y1.y, y1.z
        end
        if ok and type(x1) == "number" and type(z2) == "number" then
            local m = math.max(x2 - x1, y2 - y1, z2 - z1)
            if m > 0.001 then size = m; sc.size = m end
        end
    end
    if not size or size <= 0 then size = Lib.KNOWN_SIZE[sc.fileID or 0] or 1 end
    if a.SetScale then pcall(a.SetScale, a, 1 / size) end
    -- (champ etroit possible : camera lointaine, presque sans perspective, pour un objet vu par
    -- le bout qui s'etire vers nous)
    local fov = pose.fov or FOV
    local d = (0.55 / math.tan(fov / 2)) * (pose.dist or 1)
    if sc.SetCameraFieldOfView then pcall(sc.SetCameraFieldOfView, sc, fov) end
    if sc.SetCameraNearClip then pcall(sc.SetCameraNearClip, sc, 0.01) end
    if sc.SetCameraFarClip then pcall(sc.SetCameraFarClip, sc, 100) end
    if sc.SetCameraPosition then pcall(sc.SetCameraPosition, sc, d, pose.camY or 0, 0) end
    if sc.SetCameraOrientationByYawPitchRoll then pcall(sc.SetCameraOrientationByYawPitchRoll, sc, math.pi, 0, math.rad(pose.lean or 0)) end
end
-- Rotation et cadrage (repris une fois le modele charge : sa boite n'est connue qu'alors).
function Lib.Pose(sc)
    local a, pose = sc.actor, sc.pose
    if not (a and pose) then return end
    if a.SetYaw then pcall(a.SetYaw, a, math.rad(pose.yaw or 0)) end
    if a.SetPitch then pcall(a.SetPitch, a, math.rad(pose.pitch or 0)) end
    if a.SetRoll then pcall(a.SetRoll, a, math.rad(pose.roll or 0)) end
    Frame(sc, pose)
end
local function LoadModel(sc, id, pose)
    local a = sc and sc.actor
    if not (a and a.SetModelByFileID) then Lib.modelErr = "no model scene"; return false end
    -- (meme modele, meme pose : rien a recharger ; tourner les pages ne recharge que ce qui change)
    local key = id .. ":" .. (pose.dist or 1) .. ":" .. (pose.yaw or 0) .. ":" .. (pose.pitch or 0) .. ":" .. (pose.roll or 0) .. ":" .. (pose.lean or 0) .. ":" .. (pose.camY or 0)
    if sc.loadedKey == key and sc.loaded then return true end
    sc.loadedKey = key
    sc.loaded = false
    if a.ClearModel then pcall(a.ClearModel, a) end
    if sc.fileID ~= id then sc.size = nil end
    sc.fileID = id
    -- (pret a l'ecran une fois le fichier charge par le jeu, pas a l'appel)
    sc.ready = false
    sc.readyAt = (GetTime and GetTime() or 0) + 0.25
    if a.SetScale then pcall(a.SetScale, a, 1) end
    local ok, res = pcall(a.SetModelByFileID, a, id)
    if not ok or res == false then Lib.modelErr = ok and ("no model " .. tostring(id)) or tostring(res); return false end
    if a.SetUseCenterForOrigin then pcall(a.SetUseCenterForOrigin, a, true, true, true) end
    if a.SetPosition then pcall(a.SetPosition, a, 0, 0, 0) end
    if a.SetYaw then pcall(a.SetYaw, a, math.rad(pose.yaw or 0)) end
    if a.SetPitch then pcall(a.SetPitch, a, math.rad(pose.pitch or 0)) end
    if a.SetRoll then pcall(a.SetRoll, a, math.rad(pose.roll or 0)) end
    Frame(sc, pose)
    -- (la boite du modele n'est connue qu'une fois charge)
    if a.SetScript and not sc.hooked then
        sc.hooked = true
        pcall(a.SetScript, a, "OnModelLoaded", function() sc.ready = true; if sc.pose then Lib.Pose(sc) end end)
    end
    -- (et au cas ou le jeu ne previent pas : on recadre un peu plus tard)
    if C_Timer and C_Timer.After then
        sc.token = (sc.token or 0) + 1
        local tk = sc.token
        for _, t in ipairs({ 0.05, 0.3, 1 }) do
            C_Timer.After(t, function() if sc.token == tk and sc.pose then Lib.Pose(sc) end end)
        end
    end
    sc.pose = pose
    sc.loaded = true
    Lib.Glow(sc, sc.glow)
    return true
end
-- Surbrillance au survol, comme les objets du monde sous la souris : lumiere plus vive.
function Lib.Glow(sc, on)
    if not (sc and sc.SetLightAmbientColor) then return end
    sc.glow = on and true or nil
    if on then
        pcall(sc.SetLightAmbientColor, sc, 1.0, 0.95, 0.8)
        if sc.SetLightDiffuseColor then pcall(sc.SetLightDiffuseColor, sc, 1.6, 1.5, 1.3) end
    elseif sc.ghost then
        -- (pas encore trouve : eclairage terne, le modele reste lisible mais efface)
        pcall(sc.SetLightAmbientColor, sc, 0.42, 0.42, 0.42)
        if sc.SetLightDiffuseColor then pcall(sc.SetLightDiffuseColor, sc, 0.45, 0.45, 0.45) end
    else
        pcall(sc.SetLightAmbientColor, sc, 0.7, 0.7, 0.7)
        if sc.SetLightDiffuseColor then pcall(sc.SetLightDiffuseColor, sc, 0.8, 0.8, 0.8) end
    end
end
-- Ecrit pas encore trouve (option "tous les livres") : gris decolore et assombri, plein (plus
-- transparent). Modele 3D : decoloration de l'acteur et lumiere terne ; dos peint : gris.
function Lib.ApplyGhost(b)
    local on = b.ghost and true or false
    local m = b.model
    if m then
        if m.actor and m.actor.SetDesaturation then pcall(m.actor.SetDesaturation, m.actor, on and 1 or 0) end
        if m.ghost ~= on or on then
            m.ghost = on or nil
            if not m.glow then Lib.Glow(m, false) end
        end
    end
    if on and b.tex and b.tex.GetVertexColor then
        local r, g, bl = b.tex:GetVertexColor()
        local l = ((r or 0.5) * 0.3 + (g or 0.5) * 0.59 + (bl or 0.5) * 0.11) * 0.6
        b.tex:SetVertexColor(l, l, l, 1)
    end
end
-- Poses : livre fermé pose a plat et incline vers nous (pupitre), debout tranche face a nous
-- (etageres). Reglables en jeu : /storytale libpose shelf|lectern distance lacet tangage roulis.
Lib.LECTERN_POSE = { dist = 1.52, yaw = 0, pitch = 30, roll = 0 }
Lib.LECTERN_BOOK_POSE = { dist = 0.94, yaw = 0, pitch = 30, roll = 0 }
-- (la boite donnee par le jeu est plus grande que le modele visible : part reellement occupee)
Lib.BBOX_FILL = 0.68
Lib.SHELF_POSES = {
    book = { dist = 0.6, yaw = 90, pitch = 90, roll = 0, vfrac = 1 },
    letter = { dist = 1.15, yaw = 90, pitch = 0, roll = 0, vfrac = 0.3 },
    -- (couche, le bloc de pages vers nous : moins large que de profil)
    flat = { yaw = 0, pitch = 0, roll = 0, vfrac = 0.22, across = 0.75 },
    plate = { dist = 1.0, yaw = 90, pitch = 0, roll = 0, vfrac = 1 },
}
Lib.SHELF_POSE = Lib.SHELF_POSES.book
function Lib.ShowModel(cover, row)
    local m = cover.model
    local id = Lib.ModelFor(row, "lectern")
    -- (livre plus grand sur le pupitre ; parchemins et plaques gardent leur taille)
    local pose = row.kind == "book" and Lib.LECTERN_BOOK_POSE or Lib.LECTERN_POSE
    local shown = LoadModel(m, id, pose)
    if m then m.fileID = shown and id or nil; m:SetShown(shown) end
    cover.open:SetShown(not shown)
end

-- Etageres en 3D : peu de livres par rangee (chaque modele coute), le reste va sur les pages
-- suivantes. Pose : le livre debout, le dos face a nous.
Lib.PER_ROW_3D = 13
-- Rangement naturel : chaque livre (selon son titre, toujours pareil) a sa taille, et certains
-- penchent, appuyes sur leur voisin. Lettres : parchemins enroules couches sur le rayon.
function Lib.ShelfPose(row, i)
    local base = Lib.SHELF_POSES[row.kind] or Lib.SHELF_POSES.book
    local h = 0
    for k = 1, #(row.title or "") do h = (h * 31 + (row.title or ""):byte(k)) % 100003 end
    local p = { yaw = base.yaw, pitch = base.pitch, roll = base.roll, vfrac = base.vfrac }
    local size = (row.kind == "book") and (0.84 + (h % 13) / 100) or (0.9 + (h % 8) / 100)
    p.size = size
    p.dist = base.dist / size
    -- Penche (vu de face, la camera tourne) : appuye sur son voisin de gauche.
    -- (penche vers la droite, appuye sur son voisin : seulement s'il y en a un, voir Refresh)
    local every = row.kind == "letter" and 4 or 5
    if h % every == 0 and not row.noLean then p.lean = 12 + (h % 9) end
    -- Parchemins : couches, empiles. Quelques livres couches aussi, par deux ou trois.
    if row.kind == "letter" and Lib.SHEET_MODELS[Lib.ModelFor(row, "shelf") or 0] then
        -- Rouleau a fermoir (Uldaman scroll 1) : debout, vu de cote, le fermoir au milieu,
        -- comme un livre sur le rayon (pas de piles : un rouleau debout se tient seul).
        -- (exactement la vue de la fenetre de choix : couche, vu de cote, dans un cadre presque
        -- carre comme ses cases ; ils s'empilent a deux ou trois, comme des rouleaux)
        local sp = Lib.SHEET_POSE
        p.lean = nil
        p.yaw, p.pitch, p.roll, p.flat = sp.yaw, sp.pitch, sp.roll, true
        p.vfrac, p.across, p.fill = sp.vfrac, sp.across, Lib.BBOX_FILL
        p.dist = sp.dist / size
    elseif row.kind == "letter" then
        -- Couches, vus par le bout (on voit les rouleaux de face, jamais leur longueur), ranges
        -- par trois en pyramide : deux cote a cote, le troisieme pose entre les deux (Refresh).
        p.lean = nil
        if row.standScroll then
            -- (debout, cale contre le livre d'a cote)
            p.yaw, p.pitch, p.roll, p.vfrac, p.fill = 90, 90, 0, 1, 1.77
            p.dist = 1.75 / size
        else
            p.yaw, p.pitch, p.roll, p.flat, p.scroll = 0, 0, 0, true, true
            local sc = Lib.SCROLL_PILE
            p.dist, p.fov, p.fill = sc.dist, math.rad(8), 1.77
            p.vfrac = nil
            p.camY = 0.55 * sc.dia * 1.1 * sc.dist -- (un rouleau au centre)
            p.wfrac = sc.dia * 1.15
        end
    elseif row.kind == "book" and not row.noFlat and (row.forceFlat or (not p.lean and h % 6 == 1)) then
        p.lean = nil
        local fp = Lib.SHELF_POSES.flat
        p.yaw, p.pitch, p.roll, p.vfrac, p.flat = fp.yaw, fp.pitch, fp.roll, fp.vfrac, true
    end
    -- Petit espace de temps en temps entre deux groupes de livres.
    p.gap = nil -- (plus d'espaces : les livres se touchent)
    return p
end
-- Chargement etale : quelques modeles par image (ouvrir la bibliotheque ou tourner une page
-- pleine ne fige pas le jeu). Le livre apparait des que son modele est charge.
Lib.LOADS_PER_FRAME = 2
local loadQueue, loader = {}, nil
local function RunQueue()
    local n = 0
    while loadQueue[1] and n < Lib.LOADS_PER_FRAME do
        local job = table.remove(loadQueue, 1)
        local b = job.b
        if b.job == job and b:IsShown() and not b.model then
            b.model = NewScene(b)
            if Lib.PlaceModel then Lib.PlaceModel(b) end
        end
        if b.job == job and b:IsShown() then
            local ok = LoadModel(b.model, job.id, job.pose)
            if b.model then b.model:SetShown(ok); b.model.fileID = ok and job.id or nil end
            b.tex:SetShown(not ok); b.shade:SetShown(not ok)
            b.job = nil
            Lib.ApplyGhost(b)
            n = n + 1
        end
    end
    if not loadQueue[1] and loader then loader:SetScript("OnUpdate", nil) end
end
Lib.RunQueue = RunQueue
function Lib.PlaceModel(b, grow)
    if not (b.model and b.mF) then return end
    local k = grow or 1
    b.model:ClearAllPoints()
    b.model:SetSize(b.mF * k * (b.pose and b.pose.wfrac or 1), b.mF * k)
    b.model:SetPoint("BOTTOM", b, "BOTTOM", 0, b.mY * k)
    b.model:SetFrameLevel((b:GetFrameLevel() or 1) + (grow and 4 or 1))
end
function Lib.ShowShelfModel(b, row)
    local m = b.model
    local id = Lib.ModelFor(row, "shelf")
    local pose = Lib.ShelfPose(row)
    b.pose = pose
    if m and not m.actor then b.tex:Show(); b.shade:Show(); return false end
    local key = id .. ":" .. (pose.dist or 1) .. ":" .. (pose.yaw or 0) .. ":" .. (pose.pitch or 0) .. ":" .. (pose.roll or 0) .. ":" .. (pose.lean or 0) .. ":" .. (pose.camY or 0)
    if m and m.loadedKey == key and m.loaded then
        b.job = nil
        m:Show(); b.tex:Hide(); b.shade:Hide()
        return true
    end
    -- (en attente : ni dos peint ni ancien modele)
    if m then m:Hide() end
    b.tex:Hide(); b.shade:Hide()
    local job = { b = b, id = id, pose = pose }
    b.job = job
    loadQueue[#loadQueue + 1] = job
    if not loader then loader = CreateFrame("Frame") end
    loader:SetScript("OnUpdate", RunQueue)
    if Lib.syncLoads then RunQueue() end
    return true
end
function Lib.Use3D() return DialogueWheelE_Library3D ~= false end

local MakeHandles
local function Build()
    if room then return end
    room = CreateFrame("Frame", "StorytaleLibraryFrame", UIParent, "BackdropTemplate")
    room:SetSize(W, H)
    room:SetPoint("CENTER")
    -- (au-dessus de la fenetre d'options, en FULLSCREEN : le bouton "Ouvrir la bibliotheque"
    -- l'ouvrait dessous, vu en jeu le 27/11)
    room:SetFrameStrata("FULLSCREEN")
    room:SetToplevel(true)
    room:SetMovable(true)
    room:SetClampedToScreen(true)
    -- (la fenetre elle-meme est invisible et laisse passer la souris : le fond est un cadre a
    -- part, ajuste autour des elements, qu'on tire pour tout deplacer)
    room:EnableMouse(false)
    local bgf = CreateFrame("Frame", nil, room, "BackdropTemplate")
    bgf:SetFrameLevel(room:GetFrameLevel())
    bgf:EnableMouse(true)
    bgf:RegisterForDrag("LeftButton")
    bgf:SetScript("OnDragStart", function() if not DWE.MoveBlocked() then room:StartMoving() end end)
    bgf:SetScript("OnDragStop", function() if Lib.RoomMoved then Lib.RoomMoved() end end)
    bgf:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
    Lib.bgFrame = bgf
    function Lib.ApplyBg()
        if not room then return end
        local a = math.max(0, math.min(1, tonumber(DialogueWheelE_LibraryBg) or 0))
        if Lib.Style() == "simple" then a = 0 end -- (etagere seule : jamais de fond)
        Lib.bgAlpha = a
        bgf:SetBackdropColor(0.07, 0.045, 0.03, 0.97 * a)
        bgf:SetBackdropBorderColor(0.55, 0.38, 0.2, a)
        bgf:SetShown(a > 0)
        if ui and ui.boxes and Lib.ApplyLayout then Lib.ApplyLayout() end
    end
    Lib.ApplyBg()
    room:Hide()
    -- Echap ferme la bibliotheque sans UISpecialFrames : le jeu lit cette liste dans du code
    -- protege, et notre nom y "contaminait" la fermeture des fenetres (Echap -> erreur
    -- SetPreferredGamepadInteractTarget des barres manette, BugSack de Nearyn 17/12).
    if DWE.EscapeKeys then DWE.EscapeKeys(room, function(f) f:Hide() end) end
    Lib.frame = room
    ui = {}
    Lib.ui = ui
    -- Trois blocs, deplacables et redimensionnables chacun (Verrouiller les fenetres decoche) :
    -- les bibliotheques, le pupitre, l'en-tete. Chacun couvre toute la fenetre ; son contenu
    -- garde les memes coordonnees, le bloc est seulement decale et mis a l'echelle.
    ui.boxes = {}
    local function Box(id)
        local b = CreateFrame("Frame", nil, room)
        b:SetSize(W, H)
        b:SetPoint("BOTTOMLEFT", room, "BOTTOMLEFT", 0, 0)
        b.id = id
        b:SetFrameLevel(room:GetFrameLevel() + 2)
        ui.boxes[id] = b
        return b
    end
    -- (piece entiere : une bibliotheque = un bloc ; style simple : la grande etagere)
    local cases, lect, head = Box("cases"), Box("lectern"), Box("header")
    local caseBox = { Box("case1"), Box("case2") }
    local close = CreateFrame("Button", nil, room, "UIPanelCloseButton")
    -- (ferme toute la bibliotheque, meme posee sur l'en-tete sans fond)
    close:SetScript("OnClick", function() room:Hide() end)
    close:SetPoint("TOPRIGHT", room, "TOPRIGHT", -2, -2)

    -- Deux bibliotheques, cote a cote.
    ui.cases = {}
    local caseW = (CASE.contentR - CASE.contentL) * CS
    -- Chaque bibliotheque se dessine en morceaux (couronne, rangees, planches, socle) : on n'y
    -- met que les rangees utiles, elle est coupee a la bonne hauteur.
    for c = 1, 2 do
        ui.cases[c] = { pieces = {}, x = 24 + (c - 1) * (caseW + 6) - CASE.contentL * CS }
    end
    -- Style simple : une grande etagere. Chaque rangee en trois morceaux de la bibliotheque :
    -- bord gauche, milieu etire, bord droit.
    ui.strips = {}
    for _, sl in ipairs(SlotsOf("simple")) do
        local r = sl.strip
        local v0, v1 = CASE.tops[r.i] / 1024, (CASE.floors[r.i] + 18) / 1024
        local parts = {
            { CASE.contentL, CASE.left, r.x, r.edgeL },
            { CASE.left, CASE.right, r.x + r.edgeL, r.mid },
            { CASE.right, CASE.contentR, r.x + r.edgeL + r.mid, r.edgeR },
        }
        for _, pt in ipairs(parts) do
            local t = cases:CreateTexture(nil, "ARTWORK")
            t:SetTexture(ADDON .. "LibraryBookcase.png")
            t:SetTexCoord(pt[1] / 512, pt[2] / 512, v0, v1)
            t:SetSize(pt[4], r.h)
            t:SetPoint("TOPLEFT", cases, "TOPLEFT", pt[3], -r.top)
            t:Hide()
            ui.strips[#ui.strips + 1] = t
        end
    end
    -- Corniche en haut et socle en bas, etires comme les rangees : un vrai meuble, pas une
    -- image coupee. Le socle se place sous la derniere rangee affichee.
    do
        local r = SlotsOf("simple")[1].strip
        local k = SIMPLE.scale
        local function Cap(v)
            local list = {}
            for _, pt in ipairs({ { CASE.contentL, CASE.left, 0, r.edgeL }, { CASE.left, CASE.right, r.edgeL, r.mid },
                { CASE.right, CASE.contentR, r.edgeL + r.mid, r.edgeR } }) do
                local t = cases:CreateTexture(nil, "ARTWORK")
                t:SetTexture(ADDON .. "LibraryBookcase.png")
                t:SetTexCoord(pt[1] / 512, pt[2] / 512, v[1] / 1024, v[2] / 1024)
                t:SetSize(pt[4], (v[2] - v[1]) * k)
                t.dx = r.x + pt[3]
                t:Hide()
                list[#list + 1] = t
            end
            return list
        end
        ui.capTop, ui.capBot = Cap(CAP_TOP), Cap(CAP_BOT)
        for _, t in ipairs(ui.capTop) do
            t:SetPoint("BOTTOMLEFT", cases, "TOPLEFT", t.dx, -SIMPLE.top)
        end
    end
    -- Dos des livres (boutons), pris dans une reserve.
    ui.spines = {}
    function ui.Spine(i)
        local b = ui.spines[i]
        if b then return b end
        b = CreateFrame("Button", nil, cases)
        b:SetFrameLevel(room:GetFrameLevel() + 6)
        local t = b:CreateTexture(nil, "ARTWORK")
        t:SetAllPoints()
        t:SetTexture("Interface\\Buttons\\WHITE8X8")
        b.tex = t
        local band = b:CreateTexture(nil, "OVERLAY")
        band:SetTexture("Interface\\Buttons\\WHITE8X8")
        band:SetPoint("LEFT"); band:SetPoint("RIGHT")
        band:SetHeight(2)
        band:SetPoint("TOP", b, "TOP", 0, -5)
        band:SetVertexColor(0.9, 0.75, 0.4, 0.55)
        b.band = band
        local band2 = b:CreateTexture(nil, "OVERLAY")
        band2:SetTexture("Interface\\Buttons\\WHITE8X8")
        band2:SetPoint("LEFT"); band2:SetPoint("RIGHT")
        band2:SetHeight(2)
        band2:SetPoint("BOTTOM", b, "BOTTOM", 0, 5)
        band2:SetVertexColor(0.9, 0.75, 0.4, 0.55)
        b.band2 = band2
        local shade = b:CreateTexture(nil, "OVERLAY")
        shade:SetTexture("Interface\\Buttons\\WHITE8X8")
        shade:SetPoint("TOPRIGHT"); shade:SetPoint("BOTTOMRIGHT")
        shade:SetWidth(2)
        shade:SetVertexColor(0, 0, 0, 0.35)
        b.shade = shade
        -- (le vrai modele 3D du livre, debout sur l'etagere ; le dos peint reste si le modele manque)
        -- (sa scene 3D est creee plus tard, au moment de charger son modele : ouvrir la
        -- bibliotheque ne cree pas cent scenes d'un coup)
        b:SetScript("OnEnter", function(self)
            local r = self.row
            if not r then return end
            Lib.Glow(self.model, true)
            -- (un livre debout se souleve un peu ; couche dans une pile, il reste en place ; un
            -- parchemin grossit, pour qu'on voie lequel on va prendre)
            if not self.flat then self:SetPoint("BOTTOMLEFT", self:GetParent(), "BOTTOMLEFT", self.x, self.y + 4) end
            -- (couche dans une pile : il grossit un peu et passe devant ses voisins)
            if self.pose and self.pose.scroll then Lib.PlaceModel(self, 1.45)
            elseif self.flat then Lib.PlaceModel(self, 1.2) end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(r.title, 1, 0.86, 0.55, 1, true)
            if r.locked then
                GameTooltip:AddLine(L.LIB_NOT_FOUND or "not found yet", 0.7, 0.7, 0.7)
            elseif r.entry and r.entry.z then
                GameTooltip:AddLine(r.entry.z, 0.85, 0.85, 0.85)
            end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function(self)
            Lib.Glow(self.model, false)
            self:SetPoint("BOTTOMLEFT", self:GetParent(), "BOTTOMLEFT", self.x, self.y)
            if self.pose and (self.pose.scroll or self.flat) then Lib.PlaceModel(self) end
            if GameTooltip then GameTooltip:Hide() end
        end)
        b:SetScript("OnClick", function(self)
            if not self.row or self.row.locked then return end
            if Lib.Style() == "simple" then
                Lib.Read(self.row.key)
            else
                -- le livre quitte l'etagere et vient s'ouvrir sur le pupitre
                state.key = self.row.key
                DialogueWheelE_LibraryLectern = self.row.key
                if GameTooltip then GameTooltip:Hide() end
                Refresh()
                if ui.cover.appear then ui.cover.appear:Stop(); ui.cover.appear:Play() end
            end
        end)
        ui.spines[i] = b
        return b
    end
    bgf:EnableMouseWheel(true)
    bgf:SetScript("OnMouseWheel", function(_, delta)
        state.shelf = state.shelf - delta
        Refresh()
    end)

    -- Mur de droite : titre, compteur, recherche, filtres, tri, etageres precedentes / suivantes.
    local right = 24 + 2 * (caseW + 6) + 30
    ui.right = right
    local title = head:CreateFontString(nil, "OVERLAY")
    title:SetPoint("TOPLEFT", head, "TOPLEFT", right, -22)
    Font(title, 22, GOLD)
    title:SetShadowOffset(1, -1)
    title:SetText(L.LIBRARY or "Library")
    ui.title = title
    local count = head:CreateFontString(nil, "OVERLAY")
    count:SetPoint("LEFT", title, "RIGHT", 12, -2)
    Font(count, 13, PALE)
    ui.count = count
    local search = CreateFrame("EditBox", nil, head, "SearchBoxTemplate")
    search:SetSize(W - right - 40, 20)
    search:SetPoint("TOPLEFT", head, "TOPLEFT", right + 6, -56)
    search:SetAutoFocus(false)
    search:HookScript("OnTextChanged", function(self)
        state.search = self:GetText() or ""
        state.shelf = 1
        Refresh()
    end)
    ui.search = search
    local x = right
    ui.filters = {}
    for _, f in ipairs({ { "all", L.LIB_ALL or "All" }, { "book", L.LIB_BOOKS or "Books" },
        { "letter", L.LIB_LETTERS or "Scrolls" } }) do
        local b = TextButton(head, f[2], function() state.filter = f[1]; state.shelf = 1; Refresh() end)
        b:SetPoint("TOPLEFT", head, "TOPLEFT", x, -84)
        b.id = f[1]
        x = x + b:GetWidth() + 6
        ui.filters[#ui.filters + 1] = b
    end
    local sort = TextButton(head, L.LIB_SORT_AZ or "A-Z", function()
        -- (A-Z, recents ; avec "Tous les livres", aussi les trouves d'abord, choisi par defaut)
        if DialogueWheelE_LibraryUnlock == true then
            state.sort = (state.sort == "found" and "az") or (state.sort == "az" and "recent") or "found"
        else
            state.sort = state.sort == "az" and "recent" or "az"
        end
        state.sortChosen = true
        state.shelf = 1
        Refresh()
    end)
    sort:SetPoint("TOPRIGHT", head, "TOPRIGHT", -30, -84)
    ui.sort = sort
    -- Le carnet d'estampages (plaques, monuments, tombes), a part des etageres : un vrai bouton
    -- encadre avec son icone, a cote du titre (pas un filtre de plus, qui laisserait croire que
    -- "Tous" les montre).
    local rubBtn = CreateFrame("Button", nil, head, "BackdropTemplate")
    rubBtn:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 10, insets = { left = 2, right = 2, top = 2, bottom = 2 } })
    rubBtn:SetBackdropColor(0.10, 0.07, 0.04, 0.85)
    rubBtn:SetBackdropBorderColor(0.75, 0.6, 0.3, 0.9)
    local ic = rubBtn:CreateTexture(nil, "ARTWORK")
    ic:SetTexture("Interface\\Icons\\INV_Misc_Note_02")
    ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    ic:SetSize(16, 16)
    ic:SetPoint("LEFT", 6, 0)
    local rt = rubBtn:CreateFontString(nil, "OVERLAY")
    rt:SetPoint("LEFT", ic, "RIGHT", 5, 0)
    Font(rt, 13, GOLD)
    rt:SetText(L.RUB_TITLE or "Rubbings")
    rubBtn:SetSize((rt:GetStringWidth() or 60) + 36, 24)
    rubBtn:SetPoint("LEFT", ui.count, "RIGHT", 18, 0)
    rubBtn:SetScript("OnClick", function() if Lib.ToggleRubbings then Lib.ToggleRubbings() end end)
    rubBtn:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(1, 0.85, 0.45, 1); rt:SetTextColor(1, 0.95, 0.7) end)
    rubBtn:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(0.75, 0.6, 0.3, 0.9); rt:SetTextColor(GOLD[1], GOLD[2], GOLD[3]) end)
    ui.rubBtn = rubBtn
    -- Etageres suivantes / precedentes (sous les bibliotheques).
    local up = TextButton(head, "<", function() state.shelf = state.shelf - 1; Refresh() end)
    local down = TextButton(head, ">", function() state.shelf = state.shelf + 1; Refresh() end)
    local shelfNum = head:CreateFontString(nil, "OVERLAY")
    shelfNum:SetPoint("RIGHT", sort, "LEFT", -40, 0)
    Font(shelfNum, 12, PALE)
    up:SetPoint("RIGHT", shelfNum, "LEFT", -6, 0)
    down:SetPoint("LEFT", shelfNum, "RIGHT", 6, 0)
    ui.up, ui.down, ui.shelfNum = up, down, shelfNum
    ui.close = close
    MakeHandles()
    -- (evitement verifie quelques fois par seconde tant que la bibliotheque est ouverte)
    local tick = 0
    room:HookScript("OnUpdate", function(_, el)
        tick = tick + (el or 0)
        if tick < 0.25 then return end
        tick = 0
        pcall(Lib.PushAll)
    end)

    -- Le pupitre, et le livre presente dessus.
    local lec = lect:CreateTexture(nil, "ARTWORK")
    lec:SetTexture(ADDON .. "LibraryLectern.png")
    lec:SetSize(LECTERN.size, LECTERN.size)
    local lx = right + (W - right - 30 - LECTERN.size) / 2
    lec:SetPoint("BOTTOMLEFT", lect, "BOTTOMLEFT", lx, 12)
    ui.lectern = lec
    local k = LECTERN.size / 1024
    local tp = LECTERN.top
    local cover = CreateFrame("Button", nil, lect)
    cover:SetFrameLevel(room:GetFrameLevel() + 6)
    cover:SetSize((tp[2] - tp[1]) * k * 0.62, (tp[4] - tp[3]) * k * 0.95)
    cover:SetPoint("CENTER", lect, "BOTTOMLEFT", lx + (tp[1] + tp[2]) / 2 * k, 12 + LECTERN.size - (tp[3] + tp[4]) / 2 * k + 6)
    local ct = cover:CreateTexture(nil, "ARTWORK")
    ct:SetAllPoints()
    ct:SetTexture("Interface\\Buttons\\WHITE8X8")
    cover.tex = ct
    ct:Hide() -- (couleur du livre : gardee pour plus tard, la double page la remplace)
    local icon = cover:CreateTexture(nil, "OVERLAY", nil, 2)
    icon:SetSize(22, 22)
    icon:SetPoint("BOTTOMRIGHT", cover, "BOTTOMRIGHT", 4, -2)
    cover.icon = icon
    -- Le livre presente est le vrai modele 3D du jeu, ferme, pose sur le pupitre. Un clic l'ouvre
    -- dans le grand livre peint. Si le modele ne peut pas etre charge, la double page peinte reste.
    local open = cover:CreateTexture(nil, "OVERLAY", nil, 1)
    open:SetPoint("TOPLEFT", -10, 8); open:SetPoint("BOTTOMRIGHT", 10, -6)
    open:SetTexture(ADDON .. "BookSpread.png")
    open:SetTexCoord(0, 1, 0, 576 / 1024)
    open:Hide()
    cover.open = open
    local m = NewScene(cover)
    if m then
        -- (cadre carre centre sur le plateau : le livre couche, vu de biais comme le plateau)
        m:SetPoint("CENTER", cover, "CENTER", 0, 4)
        m:SetSize(200, 200) -- (grand cadre : un parchemin incline n'est plus coupe ; la distance compense)
        cover.model = m
    end
    local ag = cover.CreateAnimationGroup and cover:CreateAnimationGroup()
    if ag then
        local fade = ag:CreateAnimation("Alpha")
        fade:SetFromAlpha(0); fade:SetToAlpha(1); fade:SetDuration(0.35)
        cover.appear = ag
    end
    cover:SetScript("OnClick", function() if state.key then Lib.Read(state.key) end end)
    cover:SetScript("OnEnter", function(self)
        Lib.Glow(self.model, true)
        -- (a cote du pupitre, pas au milieu du livre)
        GameTooltip:SetOwner(self, "ANCHOR_NONE")
        GameTooltip:SetPoint("LEFT", self, "RIGHT", 60, 0)
        GameTooltip:SetText(L.LIB_READ or "Read", 1, 1, 1)
        GameTooltip:Show()
    end)
    cover:SetScript("OnLeave", function(self) Lib.Glow(self.model, false); if GameTooltip then GameTooltip:Hide() end end)
    ui.cover = cover
    local ft = lect:CreateFontString(nil, "OVERLAY")
    ft:SetPoint("BOTTOM", lect, "BOTTOMLEFT", lx + LECTERN.size / 2, 12 + LECTERN.size + 34)
    ft:SetWidth(W - right - 40)
    Font(ft, 16, GOLD)
    ft:SetShadowOffset(1, -1)
    ui.featured = ft
    local fm = lect:CreateFontString(nil, "OVERLAY")
    fm:SetPoint("TOP", ft, "BOTTOM", 0, -4)
    fm:SetWidth(W - right - 40)
    Font(fm, 12, PALE)
    ui.featuredMeta = fm
    local empty = room:CreateFontString(nil, "OVERLAY")
    empty:SetPoint("CENTER", room, "BOTTOMLEFT", lx + LECTERN.size / 2, 12 + LECTERN.size + 40)
    empty:SetWidth(W - right - 40)
    Font(empty, 13, PALE)
    ui.empty = empty

    -- Le livre ouvert pour la lecture : deux pages du grand livre peint.
    local RW, RH = 900, 506
    local RS = RW / 1024
    reader = CreateFrame("Frame", "StorytaleLibraryReader", room)
    reader:SetSize(RW, RH)
    reader:SetPoint("CENTER", UIParent, "CENTER")
    reader:SetFrameLevel(room:GetFrameLevel() + 20)
    reader:EnableMouse(true)
    reader:Hide()
    Lib.reader = reader
    local rb = reader:CreateTexture(nil, "BACKGROUND")
    rb:SetAllPoints()
    rb:SetTexture(ADDON .. "BookSpread.png")
    rb:SetTexCoord(0, 1, 0, 576 / 1024)
    ui.leather = rb -- (meme image, prise dans la couleur du livre)
    local PAGES = { { 120 * RS + 22, 512 * RS - 24 }, { 516 * RS + 26, 930 * RS - 28 } }
    local TOP, BOTTOM = 40 * RS + 24, 490 * RS - 22
    local bt = reader:CreateFontString(nil, "OVERLAY")
    bt:SetPoint("TOPLEFT", reader, "TOPLEFT", PAGES[1][1], -TOP)
    bt:SetWidth(PAGES[1][2] - PAGES[1][1])
    bt:SetJustifyH("LEFT")
    Font(bt, 16, HEAD)
    ui.bookTitle = bt
    local meta = reader:CreateFontString(nil, "OVERLAY")
    meta:SetPoint("TOPLEFT", bt, "BOTTOMLEFT", 0, -2)
    meta:SetWidth(PAGES[1][2] - PAGES[1][1])
    meta:SetJustifyH("LEFT")
    Font(meta, 11, INK)
    meta:SetAlpha(0.75)
    ui.meta = meta
    ui.bodies = {}
    for p = 1, 2 do
        local w = PAGES[p][2] - PAGES[p][1]
        local top = TOP + (p == 1 and 48 or 0)
        local sc = CreateFrame("ScrollFrame", nil, reader)
        sc:SetPoint("TOPLEFT", reader, "TOPLEFT", PAGES[p][1], -top)
        sc:SetSize(w, BOTTOM - top - 24)
        local child = CreateFrame("Frame", nil, sc)
        child:SetSize(w, 10)
        sc:SetScrollChild(child)
        sc:EnableMouseWheel(true)
        sc:SetScript("OnMouseWheel", function(self, d)
            self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScrollRange() or 0, (self:GetVerticalScroll() or 0) - d * 30)))
        end)
        local body = child:CreateFontString(nil, "OVERLAY")
        body:SetPoint("TOPLEFT")
        body:SetWidth(w)
        body:SetJustifyH("LEFT")
        body:SetJustifyV("TOP")
        body:SetSpacing(3)
        Font(body, 14, INK)
        ui.bodies[p] = { scroll = sc, child = child, body = body }
    end
    ui.body, ui.body2 = ui.bodies[1].body, ui.bodies[2].body
    local function Turn(d)
        state.page = state.page + d * 2
        for _, b in ipairs(ui.bodies) do b.scroll:SetVerticalScroll(0) end
        RefreshReader()
    end
    local prev = TextButton(reader, "<", function() Turn(-1) end, INK)
    local nextB = TextButton(reader, ">", function() Turn(1) end, INK)
    local num = reader:CreateFontString(nil, "OVERLAY")
    num:SetPoint("BOTTOM", reader, "BOTTOM", 0, RH - BOTTOM)
    Font(num, 12, INK)
    prev:SetPoint("RIGHT", num, "LEFT", -10, 0)
    nextB:SetPoint("LEFT", num, "RIGHT", 10, 0)
    ui.prev, ui.next, ui.num = prev, nextB, num
    local back = CreateFrame("Button", nil, reader, "UIPanelCloseButton")
    back:SetPoint("TOPRIGHT", reader, "TOPLEFT", 930 * RS + 14, -TOP + 18)
    back:SetScript("OnClick", function() reader:Hide() end)
    ui.back = back
end

-- Bibliotheque coupee a `n` rangees (1 = celle du haut). Renvoie, pour chaque rangee, la hauteur
-- de son plancher au-dessus du pied du meuble, et la hauteur totale du meuble.
function Lib.CutCase(n)
    local floors, cur = {}, (1024 - CASE.floors[#CASE.floors]) * CS
    for i = n, 1, -1 do
        floors[i] = cur
        cur = cur + (CASE.floors[i] - CASE.tops[i]) * CS
        if i > 1 then cur = cur + (CASE.tops[i] - CASE.floors[i - 1]) * CS end
    end
    return floors, cur + CASE.tops[1] * CS
end
local function Piece(cs, k, box, v0, v1, y)
    local t = cs.pieces[k]
    if not t then
        t = box:CreateTexture(nil, "ARTWORK")
        t:SetTexture(ADDON .. "LibraryBookcase.png")
        cs.pieces[k] = t
    end
    t:SetTexCoord(0, 1, v0 / 1024, v1 / 1024)
    t:SetSize(512 * CS, (v1 - v0) * CS)
    t:ClearAllPoints()
    t:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", cs.x, 20 + y)
    t:Show()
end
function Lib.DrawCase(c, n)
    local cs, box = ui.cases[c], ui.boxes["case" .. c]
    cs.n = n
    for _, t in pairs(cs.pieces) do t:Hide() end
    if n <= 0 then return end
    local floors, total = Lib.CutCase(n)
    local last = #CASE.floors
    Piece(cs, "base", box, CASE.floors[last], 1024, 0)
    for i = 1, n do
        Piece(cs, "row" .. i, box, CASE.tops[i], CASE.floors[i], floors[i])
        if i > 1 then Piece(cs, "plank" .. i, box, CASE.floors[i - 1], CASE.tops[i], floors[i] + (CASE.floors[i] - CASE.tops[i]) * CS) end
    end
    Piece(cs, "top", box, 0, CASE.tops[1], total - CASE.tops[1] * CS)
    cs.height = total
end

-- Disposition libre (Verrouiller les fenetres decoche) : la fenetre se deplace en tirant son
-- fond et grandit par sa poignee ; chaque bloc (bibliotheques, pupitre, en-tete) se deplace en
-- le tirant et grandit par sa propre poignee. Garde par style dans DialogueWheelE_LibraryLayout.
local function Layout()
    if type(DialogueWheelE_LibraryLayout) ~= "table" then DialogueWheelE_LibraryLayout = {} end
    local t = DialogueWheelE_LibraryLayout
    -- (une disposition par facon d'afficher : piece ou simple, et avec ou sans tous les livres)
    -- (v2 : les bibliotheques grandissent depuis leur pied ; l'ancienne disposition, faite avant,
    -- est devenue celle par defaut : on repart d'elle)
    if t.v ~= 2 then
        for k in pairs(t) do t[k] = nil end
        t.v = 2
    end
    local st = Lib.Style() .. (DialogueWheelE_LibraryUnlock == true and "_all" or "")
    t[st] = type(t[st]) == "table" and t[st] or {}
    return t, t[st]
end
-- Zone de chaque bloc (coordonnees de la fenetre, depuis le bas-gauche), selon le style.
local function Areas()
    local w, h = room:GetWidth(), room:GetHeight()
    if Lib.Style() == "simple" then
        return { cases = { 8, 0, w - 16, h - 112 }, header = { 8, h - 110, w - 16, 100 } }
    end
    local k = LECTERN.size
    local lx = ui.right + (W - ui.right - 30 - k) / 2
    local caseW = (CASE.contentR - CASE.contentL) * CS
    return {
        case1 = (ui.cases[1].n or 8) > 0 and { 12, 0, caseW + 24, 20 + (ui.cases[1].height or CASE_H) } or nil,
        case2 = (ui.cases[2].n or 8) > 0 and { 12 + caseW + 6, 0, caseW + 24, 20 + (ui.cases[2].height or CASE_H) } or nil,
        lectern = { lx - 10, 8, k + 20, k + 70 },
        header = { ui.right - 12, H - 112, W - ui.right - 24, 100 },
    }
end
Lib.Areas = Areas
-- Deux facons : avec un fond (opacite > 0), la fenetre se deplace et s'agrandit d'un bloc ;
-- sans fond (opacite 0, ou style simple), plus de fenetre : chaque element se deplace seul.
function Lib.Free() return (Lib.bgAlpha or 1) <= 0 end
function Lib.ApplyLayout()
    if not room then return end
    local _, lay = Layout()
    local all = lay -- (place et taille de la fenetre : par facon d'afficher aussi)
    local free = Lib.Free()
    -- Disposition par defaut (celle choisie par Nearyn) ; avec fond, toujours elle ; sans fond,
    -- chaque element garde la place ou le joueur l'a mis.
    local modeKey = Lib.Style() .. (DialogueWheelE_LibraryUnlock == true and "_all" or "")
    local def = Lib.DEFAULT_LAYOUT[modeKey] or Lib.DEFAULT_LAYOUT[Lib.Style()] or {}
    -- Bibliotheques par defaut : sous l'en-tete, aussi grandes que la place le permet (plus de
    -- rangees = plus petites), la seconde collee a droite de la premiere.
    local areas0 = Areas()
    -- (seconde bibliotheque sans place par defaut : collee a droite de la premiere, meme taille)
    local dyn = {}
    if def.case1 and not def.case2 and areas0.case1 and areas0.case2 then
        local a1, a2, c1 = areas0.case1, areas0.case2, def.case1
        local sc = c1.s or 1
        local right1 = (c1.x or 0) + (a1[1] + a1[3] / 2) * (1 - sc) + (a1[1] + a1[3]) * sc
        dyn.case2 = { x = right1 + 6 - (a2[1] + a2[3] / 2) * (1 - sc) - a2[1] * sc, y = c1.y, s = sc }
    end
    local function Of(id)
        if free and type(lay[id]) == "table" and (lay[id].x or lay[id].y or lay[id].s) then return lay[id] end
        return dyn[id] or def[id] or {}
    end
    local bgf = Lib.bgFrame
    bgf.dweNoGrip = free or nil
    if DWE.SetGripCorner and bgf.dweGrip then DWE.SetGripCorner(bgf, "CENTER") end
    -- La croix : coin de la fenetre, ou sans fond, sur l'en-tete "Bibliotheque".
    if ui.close then
        ui.close:ClearAllPoints()
        if free then
            ui.close:SetParent(ui.boxes.header)
            ui.close:SetPoint("BOTTOMRIGHT", ui.search, "TOPRIGHT", 2, 8)
        else
            ui.close:SetParent(room)
            ui.close:SetPoint("TOPRIGHT", bgf, "TOPRIGHT", -2, -2)
        end
        ui.close:SetFrameLevel(room:GetFrameLevel() + 8)
    end
    local s0 = tonumber(all.scale) or 1
    room:SetScale(math.max(0.5, math.min(2, s0)))
    local av = Lib.avoid
    local ra = (not free) and av.room or nil
    local areas = Areas()
    local x1, y1, x2, y2
    for id, box in pairs(ui.boxes) do
        local a = areas[id]
        local L2 = Of(id)
        local sc = math.max(0.4, math.min(2.5, tonumber(L2.s) or 1))
        local dx, dy = tonumber(L2.x) or 0, tonumber(L2.y) or 0
        local ba = free and av[id]
        if ba then dx, dy = dx + ba[1], dy + ba[2] end
        box:SetSize(room:GetWidth(), room:GetHeight())
        box:SetScale(sc)
        box:SetShown(a ~= nil)
        if a then
            -- (grandit autour de son centre ; les bibliotheques, autour de leur pied : couper ou
            -- ajouter des rangees ne les deplace pas)
            local cx, cy = a[1] + a[3] / 2, a[2] + a[4] / 2
            if id == "case1" or id == "case2" or id == "cases" then cy = a[2] end
            local ox, oy = dx + cx * (1 - sc), dy + cy * (1 - sc)
            box:ClearAllPoints()
            box:SetPoint("BOTTOMLEFT", room, "BOTTOMLEFT", ox / sc, oy / sc)
            local hd = ui.handles and ui.handles[id]
            if hd then
                hd:ClearAllPoints()
                hd:SetPoint("BOTTOMLEFT", room, "BOTTOMLEFT", ox + a[1] * sc, oy + a[2] * sc)
                hd:SetSize(a[3] * sc, a[4] * sc)
                hd:SetShown(free)
            end
            do
                local l, b = ox + a[1] * sc, oy + a[2] * sc
                local r, t = l + a[3] * sc, b + a[4] * sc
                x1, y1 = math.min(x1 or l, l), math.min(y1 or b, b)
                x2, y2 = math.max(x2 or r, r), math.max(y2 or t, t)
                if DWE.SetGripCorner then DWE.SetGripCorner(hd, "CENTER") end
            end
        end
    end
    for id, hd in pairs(ui.handles or {}) do if not areas[id] then hd:Hide() end end
    -- Le fond entoure les elements ; la fenetre est centree sur eux tant qu'on ne l'a pas bougee.
    local pad = 14
    if x1 then
        bgf:ClearAllPoints()
        bgf:SetPoint("BOTTOMLEFT", room, "BOTTOMLEFT", x1 - pad, y1 - pad)
        bgf:SetSize(x2 - x1 + 2 * pad, y2 - y1 + 2 * pad)
    end
    local pos = (type(all.pos) == "table" and all.pos[1]) and all.pos
    if not pos then
        -- (place par defaut : celle de Nearyn, a droite de l'ecran ; style simple : centree)
        if Lib.Style() == "room" then
            pos = Lib.DEFAULT_POS
        else
            local cx = x1 and ((x1 + x2) / 2 - room:GetWidth() / 2) or 0
            local cy = y1 and ((y1 + y2) / 2 - room:GetHeight() / 2) or 0
            pos = { "CENTER", -cx, -cy }
            -- (calculee une fois puis gardee : bouger un element ne recentre plus les autres,
            -- ce qui les faisait bouger en miroir)
            lay.pos = pos
        end
    end
    room:ClearAllPoints()
    room:SetPoint(pos[1], UIParent, pos[1], (pos[2] or 0) + (ra and ra[1] or 0), (pos[3] or 0) + (ra and ra[2] or 0))
end
-- Disposition par defaut de la piece entiere : l'en-tete en haut, le pupitre a gauche, la
-- bibliotheque a droite (la seconde a cote quand elle se remplit).
Lib.DEFAULT_POS = { "CENTER", 638, 70 }
Lib.DEFAULT_LAYOUT = {
    -- (dispositions choisies par Nearyn, pour chaque facon d'afficher)
    room = {
        header = { x = -1, y = -14 },
        lectern = { x = -169, y = 32, s = 0.8333 },
        case1 = { x = 722, y = 54, s = 1.4499 },
    },
    room_all = {
        header = { x = 16, y = 146 },
        lectern = { x = -386, y = -105 },
        case1 = { x = 508, y = -121, s = 1.366 },
        case2 = { x = 570, y = -121, s = 1.366 },
    },
    simple = {
        header = { x = 3, y = 0 },
        cases = { x = 0, y = 0, s = 0.9691 },
    },
    simple_all = {
        header = { x = 6, y = 14 },
        cases = { x = 0, y = 0 },
    },
}
-- Poignees de deplacement des blocs, et redimensionnement des blocs et de la fenetre.
function MakeHandles()
    ui.handles = {}
    local function Cursor()
        local x, y = GetCursorPosition()
        local es = room:GetEffectiveScale()
        return x / es, y / es
    end
    for _, id in ipairs({ "cases", "case1", "case2", "lectern", "header" }) do
        local hd = CreateFrame("Frame", nil, room)
        hd:SetFrameLevel(room:GetFrameLevel() + 1)
        hd:EnableMouse(true)
        hd:RegisterForDrag("LeftButton")
        hd:SetScript("OnDragStart", function(self)
            if DWE.IsLocked and DWE.IsLocked() then return end
            local _, lay = Layout()
            lay[id] = type(lay[id]) == "table" and lay[id] or {}
            -- (l'ecart d'evitement devient la position choisie)
            local a = Lib.avoid[id]
            if a then
                lay[id].x, lay[id].y = (tonumber(lay[id].x) or 0) + a[1], (tonumber(lay[id].y) or 0) + a[2]
                Lib.avoid[id] = nil
            end
            local cx, cy = Cursor()
            self.drag = { x = cx, y = cy, dx = tonumber(lay[id].x) or 0, dy = tonumber(lay[id].y) or 0 }
            self:SetScript("OnUpdate", function(me)
                local d = me.drag
                if not d then return end
                local nx, ny = Cursor()
                lay[id].x, lay[id].y = math.floor(d.dx + nx - d.x + 0.5), math.floor(d.dy + ny - d.y + 0.5)
                Lib.ApplyLayout()
            end)
        end)
        hd:SetScript("OnDragStop", function(self)
            self.drag = nil
            self:SetScript("OnUpdate", nil)
            -- Pose a la main par-dessus un livre ou le narrateur : il y reste (plus d'evitement).
            local _, lay = Layout()
            if lay[id] then lay[id].pinned = Lib.Overlaps(self) or nil end
        end)
        -- (la molette tourne les etageres, comme sur le fond)
        hd:EnableMouseWheel(true)
        hd:SetScript("OnMouseWheel", function(_, delta) state.shelf = state.shelf - delta; Refresh() end)
        ui.handles[id] = hd
        if DWE.MakeResizeGrip then
            DWE.MakeResizeGrip(hd, {
                get = function()
                    local _, lay = Layout()
                    local a = Areas()[id]
                    local sc = lay[id] and tonumber(lay[id].s) or 1
                    return (a and a[3] or 100) * sc * room:GetScale(), 0
                end,
                set = function(w)
                    local _, lay = Layout()
                    local a = Areas()[id]
                    if not a then return end
                    lay[id] = type(lay[id]) == "table" and lay[id] or {}
                    lay[id].s = math.max(0.4, math.min(2.5, w / room:GetScale() / a[3]))
                    Lib.ApplyLayout()
                end,
            })
        end
    end
    -- La fenetre entiere : tirer le fond la deplace, sa poignee l'agrandit.
    function Lib.RoomMoved()
        local self = room
        self:StopMovingOrSizing()
        local _, all = Layout()
        Lib.avoid.room = nil
        all.roomPinned = Lib.Overlaps(Lib.bgFrame) or nil
        local x, y = self:GetCenter()
        local ux, uy = UIParent:GetCenter()
        if x and ux then
            local sc = self:GetScale()
            all.pos = { "CENTER", math.floor(x * sc - ux + 0.5) / sc, math.floor(y * sc - uy + 0.5) / sc }
        end
    end
    if DWE.MakeResizeGrip then
        local bgf = Lib.bgFrame
        bgf.dweGripX, bgf.dweGripY = 14, 14
        DWE.MakeResizeGrip(bgf, {
            get = function() return room:GetWidth() * room:GetScale(), 0 end,
            set = function(w)
                local _, all = Layout()
                all.scale = math.max(0.5, math.min(2, w / room:GetWidth()))
                Lib.ApplyLayout()
            end,
        })
    end
end
-- Evitement : un livre de Storytale, la roue ou le narrateur de Spoken s'ouvre la ou se trouve
-- un element de la bibliotheque : l'element s'ecarte (le plus court chemin qui reste a l'ecran),
-- puis revient a sa place quand l'autre se ferme. Un element pose a la main par-dessus reste.
Lib.avoid = {}
local MARGIN = 10
local function Rect(f)
    if not (f and f.IsShown and f:IsShown()) then return nil end
    local ok, l, b, w, h = pcall(f.GetRect, f)
    if not (ok and l and w and w > 0 and h > 0) then return nil end
    local sc = f:GetEffectiveScale() or 1
    return { l * sc, b * sc, (l + w) * sc, (b + h) * sc }
end
local function Obstacles()
    local list = {}
    for _, f in ipairs({ DWE.textBox, DWE.choiceBox, rawget(_G, "StorytaleNarratorFrame") }) do
        local r = Rect(f)
        if r then list[#list + 1] = r end
    end
    return list
end
local function Hit(a, b)
    return a[1] < b[3] + MARGIN and a[3] > b[1] - MARGIN and a[2] < b[4] + MARGIN and a[4] > b[2] - MARGIN
end
function Lib.Overlaps(f)
    local r = Rect(f)
    if not r then return false end
    for _, o in ipairs(Obstacles()) do if Hit(r, o) then return true end end
    return false
end
-- Plus petit deplacement (en pixels d'ecran) qui sort `r` de tous les obstacles.
local function Escape(r, obs)
    local any = false
    for _, o in ipairs(obs) do if Hit(r, o) then any = true end end
    if not any then return 0, 0 end
    local sw = (GetScreenWidth and GetScreenWidth() or 1920) * (UIParent:GetEffectiveScale() or 1)
    local sh = (GetScreenHeight and GetScreenHeight() or 1080) * (UIParent:GetEffectiveScale() or 1)
    local cands = {}
    for _, o in ipairs(obs) do
        cands[#cands + 1] = { o[1] - MARGIN - r[3] - 1, 0 }
        cands[#cands + 1] = { o[3] + MARGIN - r[1] + 1, 0 }
        cands[#cands + 1] = { 0, o[4] + MARGIN - r[2] + 1 }
        cands[#cands + 1] = { 0, o[2] - MARGIN - r[4] - 1 }
    end
    -- (de cote plutot qu'en haut ou en bas : un livre reste a hauteur des yeux)
    table.sort(cands, function(a, b) return math.abs(a[1]) + 3 * math.abs(a[2]) < math.abs(b[1]) + 3 * math.abs(b[2]) end)
    for _, c in ipairs(cands) do
        local m = { r[1] + c[1], r[2] + c[2], r[3] + c[1], r[4] + c[2] }
        if m[1] >= 0 and m[2] >= 0 and m[3] <= sw and m[4] <= sh then
            local clear = true
            for _, o in ipairs(obs) do if Hit(m, o) then clear = false break end end
            if clear then return c[1], c[2] end
        end
    end
    return 0, 0 -- (nulle part ou aller : il reste)
end
Lib.Escape = Escape
-- La bibliotheque ne bouge pas : ce sont le livre de Storytale et le narrateur de Spoken qui
-- s'ouvrent a cote d'elle, aussitot (pas de glissement a l'ecran). Repris a chaque fois qu'ils
-- sont replaces, tant que la bibliotheque est ouverte.
local function LibraryRects()
    local list = {}
    if not (room and room:IsShown()) then return list end
    if Lib.Free() then
        for _, hd in pairs(ui.handles or {}) do
            local r = hd:IsShown() and Rect(hd)
            if r then list[#list + 1] = r end
        end
    else
        local r = Rect(Lib.bgFrame)
        if r then list[#list + 1] = r end
    end
    return list
end
local pushing = false
function Lib.Push(f)
    if pushing or not (f and f.IsShown and f:IsShown()) then return end
    if f.dweMoving then return end -- (deplace a la main : il va ou on le pose)
    if f == DWE.textBox and not DWE.bookMode then return end
    local libs = LibraryRects()
    if #libs == 0 then return end
    local r = Rect(f)
    if not r then return end
    local dx, dy = Escape(r, libs)
    if dx == 0 and dy == 0 then return end
    local sc = f:GetEffectiveScale() or 1
    pushing = true
    if f.AdjustPointsOffset then
        pcall(f.AdjustPointsOffset, f, dx / sc, dy / sc)
    else
        local n = f:GetNumPoints() or 0
        local pts = {}
        for i = 1, n do pts[i] = { f:GetPoint(i) } end
        f:ClearAllPoints()
        for _, p in ipairs(pts) do f:SetPoint(p[1], p[2], p[3], (p[4] or 0) + dx / sc, (p[5] or 0) + dy / sc) end
    end
    pushing = false
end
local hooked = {}
function Lib.PushAll()
    for _, f in ipairs({ DWE.textBox, rawget(_G, "StorytaleNarratorFrame"), rawget(_G, "SpokenSubtitleFrame") }) do
        if f and not hooked[f] and hooksecurefunc then
            hooked[f] = true
            hooksecurefunc(f, "SetPoint", function(self) if not pushing then Lib.Push(self) end end)
            if f.HookScript then f:HookScript("OnShow", function(self) Lib.Push(self) end) end
        end
        if f then Lib.Push(f) end
    end
end
function Lib.Avoid()
    if not (room and room:IsShown()) then return end
    local obs = Obstacles()
    local es = room:GetEffectiveScale() or 1
    local changed = false
    local function Set(id, dx, dy)
        local old = Lib.avoid[id]
        local new = (dx ~= 0 or dy ~= 0) and { dx, dy } or nil
        if (old and new and (math.abs(old[1] - dx) > 1 or math.abs(old[2] - dy) > 1)) or (old == nil) ~= (new == nil) then
            Lib.avoid[id] = new
            changed = true
        end
    end
    local function Check(id, f, pinned)
        local r = Rect(f)
        if not r or pinned or #obs == 0 then Set(id, 0, 0) return end
        -- (depuis sa vraie place, sans l'ecart actuel)
        local a = Lib.avoid[id]
        if a then r = { r[1] - a[1] * es, r[2] - a[2] * es, r[3] - a[1] * es, r[4] - a[2] * es } end
        local dx, dy = Escape(r, obs)
        Set(id, dx / es, dy / es)
    end
    if Lib.Free() then
        local _, lay = Layout()
        for id, hd in pairs(ui.handles or {}) do
            if hd:IsShown() then Check(id, hd, lay[id] and lay[id].pinned) else Lib.avoid[id] = nil end
        end
        Lib.avoid.room = nil
    else
        local _, all = Layout()
        Check("room", Lib.bgFrame, all.roomPinned)
    end
    if changed then Lib.ApplyLayout() end
end

-- Choix du parchemin des etageres : les parchemins du jeu, cote a cote, qui tournent sur
-- eux-memes ; un clic choisit celui des etageres (/storytale libscrolls).
Lib.SCROLLS = {
    { 198451, "Scroll A2" }, { 198452, "Scroll A3" }, { 198453, "Scroll B1" }, { 198454, "Scroll B2" },
    { 198455, "Scroll B3" }, { 198457, "Map scroll" }, { 203429, "Uldaman scroll 1" },
    { 203430, "Uldaman scroll 2" }, { 203431, "Uldaman scroll 3" }, { 201113, "Open scroll" },
    { 203432, "Uldaman clasp" }, { 199424, "Wanted scroll" }, { 200551, "Tauren scroll" },
    { 512439, "Held scroll" }, { 615450, "Floating scroll" },
}
function Lib.ScrollPicker()
    local f = Lib.picker
    if f then f:SetShown(not f:IsShown()) return end
    f = CreateFrame("Frame", "StorytaleScrollPicker", UIParent, "BackdropTemplate")
    Lib.picker = f
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetSize(5 * 150 + 30, 3 * 170 + 60)
    f:SetPoint("CENTER")
    f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) if not DWE.BlizzMoveShift() then self:StartMoving() end end); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
    f:SetBackdropColor(0.07, 0.045, 0.03, 0.95)
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    local t = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    t:SetPoint("TOP", 0, -14)
    t:SetText("Storytale : click the scroll for the shelves")
    f.cells = {}
    local pose = { dist = 1.0, yaw = 0, pitch = 0, roll = 0 }
    for i, c in ipairs(Lib.SCROLLS) do
        local cell = CreateFrame("Button", nil, f, "BackdropTemplate")
        cell:SetSize(140, 160)
        cell:SetPoint("TOPLEFT", 15 + ((i - 1) % 5) * 150, -44 - math.floor((i - 1) / 5) * 170)
        cell:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12 })
        local sc = NewScene(cell)
        if sc then
            sc:SetPoint("TOPLEFT", 6, -6); sc:SetPoint("BOTTOMRIGHT", -6, 24)
            LoadModel(sc, c[1], pose)
        end
        local lab = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lab:SetPoint("BOTTOM", 0, 8)
        lab:SetText(i .. ". " .. c[2])
        cell:SetScript("OnClick", function()
            DialogueWheelE_LibraryScroll = c[1]
            for _, o in ipairs(f.cells) do o:SetBackdropBorderColor(1, 1, 1, 0.4) end
            cell:SetBackdropBorderColor(1, 0.82, 0, 1)
            if Refresh then Refresh() end
        end)
        cell:SetBackdropBorderColor(DialogueWheelE_LibraryScroll == c[1] and 1 or 1, DialogueWheelE_LibraryScroll == c[1] and 0.82 or 1, DialogueWheelE_LibraryScroll == c[1] and 0 or 1, DialogueWheelE_LibraryScroll == c[1] and 1 or 0.4)
        cell.sc = sc
        f.cells[i] = cell
    end
    -- (ils tournent lentement, pour voir leur forme)
    local yaw = 0
    f:SetScript("OnUpdate", function(_, el)
        yaw = yaw + (el or 0) * 0.8
        for _, cell in ipairs(f.cells) do
            local a = cell.sc and cell.sc.actor
            if a and a.SetYaw then pcall(a.SetYaw, a, yaw) end
        end
    end)
end

-- Pieces du musee (Hall des explorateurs, Forgefer) : le carnet montre l'objet expose plutot
-- que la plaque. Le jeu ne relie pas la plaque a son objet (c'est un decor du batiment) : le
-- modele est choisi a la main. Sans choix, la plaque reste.
Lib.EXHIBIT = {}
Lib.EXHIBIT_CANDIDATES = {
    { 175679, "The Skull of Tyrannistrasz", { { 198370, "Dragon skull" }, { 198369, "Dragon skeleton" },
        { 199050, "Carnosaur skull" }, { 190439, "Great skull 1" }, { 190440, "Great skull 2" } } },
    { 175680, "Fossilized Egg", { { 203089, "Dragonkin egg" }, { 200964, "Black dragon egg" },
        { 200966, "Chromatic egg" }, { 199222, "Raptor eggs" }, { 197456, "Fossil" } } },
    { 175681, "Roc Talon", { { 203196, "Claw exhibit" }, { 200669, "Great claw" } } },
    { 175682, "Geru Strider", { { 199052, "Strider skull" }, { 197847, "Stuffed strider" }, { 197456, "Fossil" } } },
    { 175683, "Toothgnasher's Skeleton", { { 197456, "Fossil" }, { 203523, "Raptor bones" },
        { 199050, "Carnosaur skull" }, { 201363, "Beast bones" } } },
    { 175684, "Saurial Egg", { { 199222, "Raptor eggs 1" }, { 199223, "Raptor eggs 2" }, { 199224, "Raptor eggs 3" },
        { 199225, "Raptor eggs 4" }, { 203089, "Dragonkin egg" } } },
    { 175685, "Pteradon Skeleton", { { 198369, "Hanging skeleton" }, { 197456, "Fossil" }, { 199640, "Winged bones" } } },
    { 175686, "Highborne Astrolabe", { { 203194, "Museum globe" }, { 198254, "Globe" } } },
    { 175687, "Uldaman Relics", { { 203420, "Platinum disc" }, { 201133, "Uldaman map" }, { 203327, "Titan head" },
        { 203385, "Uldaman book" } } },
    { 175688, "Horde Catapult", { { 189709, "Catapult" }, { 189840, "Ruined catapult" }, { 124003, "Forsaken catapult" },
        { 196933, "Catapult (doodad)" }, { 341891, "Blackrock catapult" } } },
    { 175689, "Uldaman Reliefs", { { 203333, "Titan wall 1" }, { 203334, "Titan wall 2" }, { 203335, "Titan wall 3" },
        { 203415, "Uldaman painting 1" }, { 203417, "Uldaman painting 2" } } },
}
function Lib.ExhibitModel(o)
    local p = type(DialogueWheelE_ExhibitPick) == "table" and DialogueWheelE_ExhibitPick[o]
    if p == 0 then return nil end
    return tonumber(p) or Lib.EXHIBIT[o]
end
-- /storytale library exhibits : une piece par page, ses modeles candidats cote a cote ; un clic
-- choisit (le carnet le montre aussitot), "Plaque" garde la plaque.
function Lib.ExhibitPicker()
    local f = Lib.exPicker
    if f then f:SetShown(not f:IsShown()) return end
    f = CreateFrame("Frame", "StorytaleExhibitPicker", UIParent, "BackdropTemplate")
    Lib.exPicker = f
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetSize(6 * 150 + 30, 170 + 100)
    f:SetPoint("CENTER")
    f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) if not DWE.BlizzMoveShift() then self:StartMoving() end end); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
    f:SetBackdropColor(0.07, 0.045, 0.03, 0.95)
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    local t = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    t:SetPoint("TOP", 0, -14)
    local pose = { dist = 1.0, yaw = 0, pitch = 10, roll = 0 }
    f.cells = {}
    for i = 1, 6 do
        local cell = CreateFrame("Button", nil, f, "BackdropTemplate")
        cell:SetSize(140, 160)
        cell:SetPoint("TOPLEFT", 15 + (i - 1) * 150, -44)
        cell:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12 })
        cell.sc = NewScene(cell)
        if cell.sc then cell.sc:SetPoint("TOPLEFT", 6, -6); cell.sc:SetPoint("BOTTOMRIGHT", -6, 24) end
        cell.lab = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cell.lab:SetPoint("BOTTOM", 0, 8)
        f.cells[i] = cell
    end
    local page = 1
    local Show
    function Show()
        local ex = Lib.EXHIBIT_CANDIDATES[page]
        t:SetText(page .. "/" .. #Lib.EXHIBIT_CANDIDATES .. " : " .. ex[2])
        DialogueWheelE_ExhibitPick = type(DialogueWheelE_ExhibitPick) == "table" and DialogueWheelE_ExhibitPick or {}
        local cur = DialogueWheelE_ExhibitPick[ex[1]]
        local list = { { 0, "Plaque", MODELS.plate } }
        for _, c in ipairs(ex[3]) do list[#list + 1] = { c[1], c[2], c[1] } end
        for i, cell in ipairs(f.cells) do
            local c = list[i]
            cell:SetShown(c ~= nil)
            if c then
                if cell.sc then LoadModel(cell.sc, c[3], pose) end
                cell.lab:SetText(c[2])
                local on = (cur or 0) == c[1]
                cell:SetBackdropBorderColor(1, on and 0.82 or 1, on and 0 or 1, on and 1 or 0.4)
                cell:SetScript("OnClick", function()
                    DialogueWheelE_ExhibitPick[ex[1]] = c[1]
                    Show()
                    if Lib.RubRefresh and Lib.rubFrame and Lib.rubFrame:IsShown() then Lib.RubRefresh() end
                end)
            end
        end
    end
    local function Arrow(dir, x)
        local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        b:SetSize(110, 24)
        b:SetPoint("BOTTOM", x, 16)
        b:SetText(dir < 0 and "< Previous" or "Next >")
        b:SetScript("OnClick", function()
            page = (page - 1 + dir) % #Lib.EXHIBIT_CANDIDATES + 1
            Show()
        end)
    end
    Arrow(-1, -70); Arrow(1, 70)
    Show()
    local yaw = 0
    f:SetScript("OnUpdate", function(_, el)
        yaw = yaw + (el or 0) * 0.8
        for _, cell in ipairs(f.cells) do
            local a = cell.sc and cell.sc.actor
            if a and a.SetYaw then pcall(a.SetYaw, a, yaw) end
        end
    end)
end

-- Revenir a la disposition d'origine (style en cours).
function Lib.ResetLayout()
    local all, _ = Layout()
    all[Lib.Style() .. (DialogueWheelE_LibraryUnlock == true and "_all" or "")] = {}
    if room then room:ClearAllPoints(); room:SetPoint("CENTER") end
    Lib.ApplyLayout()
end

-- Met la fenetre au style choisi : la piece entiere, ou les rangees seules (plus petite).
local function ApplyStyle()
    local style = Lib.Style()
    if ui.style == style then return end
    ui.style = style
    local full = style == "room"
    for _, cs in ipairs(ui.cases) do if not full then for _, t in pairs(cs.pieces) do t:Hide() end end end
    for _, t in ipairs(ui.strips) do t:SetShown(not full) end
    for _, t in ipairs(ui.capTop or {}) do t:SetShown(not full) end
    for _, t in ipairs(ui.capBot or {}) do t:SetShown(not full) end
    for _, f in ipairs({ ui.lectern, ui.cover, ui.featured, ui.featuredMeta }) do f:SetShown(full) end
    local w, h
    if full then
        w, h = W, H
    else
        w, h = SimpleSize()
    end
    room:SetSize(w, h)
    Lib.ApplyBg()
    Lib.ApplyLayout()
    local left = full and ui.right or 22
    ui.title:ClearAllPoints()
    ui.title:SetPoint("TOPLEFT", ui.boxes.header, "TOPLEFT", left, -22)
    ui.search:ClearAllPoints()
    ui.search:SetPoint("TOPLEFT", ui.boxes.header, "TOPLEFT", left + 6, -56)
    -- (meme en-tete dans les deux styles : recherche sous le titre, filtres et tri dessous)
    ui.search:SetWidth(full and (W - ui.right - 40) or (w - left - 40))
    local x = left
    for _, b in ipairs(ui.filters) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", ui.boxes.header, "TOPLEFT", x, -84)
        x = x + b:GetWidth() + 6
    end
    ui.sort:ClearAllPoints()
    ui.sort:SetPoint("TOPRIGHT", ui.boxes.header, "TOPLEFT", full and (W - 30) or (w - 30), -84)
    ui.shelfNum:ClearAllPoints()
    ui.shelfNum:SetPoint("RIGHT", ui.sort, "LEFT", -40, 0)
    ui.empty:ClearAllPoints()
    if full then
        ui.empty:SetPoint("CENTER", ui.lectern, "TOP", 0, 40)
    else
        ui.empty:SetPoint("CENTER", room, "CENTER", 0, -20)
    end
end
Lib.ApplyStyle = ApplyStyle

-- Le livre ouvert : pages state.page et state.page + 1.
function RefreshReader()
    if not reader or not reader:IsShown() then return end
    local row
    for _, r in ipairs((Lib.List("all", "", "az"))) do if r.key == state.readKey then row = r end end
    if not row then reader:Hide() return end
    local pages, complete = Lib.Pages(row)
    local n = #pages
    state.page = math.max(1, math.min(state.page, math.max(1, n)))
    if state.page % 2 == 0 then state.page = state.page - 1 end
    ui.bookTitle:SetText(row.title)
    if ui.leather and DWE.TintBookLeather then
        DWE.TintBookLeather(ui.leather, row.kind == "book" and Lib.ModelFor(row, "lectern") or nil)
    end
    local e = row.entry
    local meta = {}
    if e and e.z then meta[#meta + 1] = e.z end
    if e and e.d and date and e.d > 0 then meta[#meta + 1] = date("%d/%m/%Y", e.d) end
    if not complete then meta[#meta + 1] = L.LIB_PARTIAL or "unfinished: read it further in game to keep the next pages" end
    ui.meta:SetText(table.concat(meta, " - "))
    local size = tonumber(DialogueWheelE_FontSize) or 14
    for p = 1, 2 do
        local b = ui.bodies[p]
        Font(b.body, size, INK)
        local text = pages[state.page + p - 1] or ""
        if n == 0 and p == 1 then text = L.LIB_NO_TEXT or "Read before the library existed: open it again in game to keep its text." end
        b.body:SetText(text)
        b.child:SetHeight(math.max(10, (b.body:GetStringHeight() or 10) + 6))
    end
    ui.num:SetText(n > 2 and (state.page .. "-" .. math.min(n, state.page + 1) .. " / " .. n .. (complete and "" or "+")) or "")
    ui.prev:SetShown(state.page > 1)
    ui.next:SetShown(state.page + 1 < n)
end

-- Le dernier ecrit lu (pour le pupitre, a l'ouverture).
local function Latest(rows)
    local best
    for _, r in ipairs(rows) do
        if r.entry and not r.locked and (not best or (r.entry.d or 0) > (best.entry.d or 0)) then best = r end
    end
    return best
end

function Refresh()
    if not room then return end
    ApplyStyle()
    Lib.SyncSort()
    local rows, found, total = Lib.List(state.filter, state.search, state.sort)
    ui.count:SetText(found .. " / " .. total)
    for _, b in ipairs(ui.filters) do
        local on = b.id == state.filter
        b.color = on and GOLD or PALE
        b.text:SetTextColor(b.color[1], b.color[2], b.color[3])
    end
    ui.sort:SetText((state.sort == "found" and (L.LIB_SORT_FOUND or "Found first"))
        or (state.sort == "az" and (L.LIB_SORT_AZ or "A-Z")) or (L.LIB_SORT_RECENT or "Recent"))
    ui.sort:SetWidth((ui.sort.text:GetStringWidth() or 30) + 10)

    -- Dos des livres, etagere apres etagere ; une "vue" = les deux bibliotheques pleines.
    -- Pupitre : le livre choisi, sinon le dernier lu (connu avant de ranger les etageres : il
    -- n'y est pas).
    local all = Lib.List("all", "", "az")
    local cur2
    for _, r in ipairs(all) do if r.key == state.key and not r.locked then cur2 = r end end
    -- (le livre pose sur le pupitre est garde : changer de vue ou recharger ne le remplace plus)
    -- Seul un clic du joueur change ce choix : un livre absent de la vue en cours (option
    -- changee) cede sa place un moment, puis revient.
    local wanted = DialogueWheelE_LibraryLectern
    if wanted then
        cur2 = nil
        for _, r in ipairs(all) do if r.key == wanted and not r.locked then cur2 = r end end
        state.key = cur2 and wanted or nil
    end
    if not cur2 then cur2 = Latest(all); state.key = cur2 and cur2.key or nil end
    local style = Lib.Style()
    local slots = SlotsOf(style)
    local winH = room:GetHeight()
    local views, cur = { 1 }, { slot = 1, x = 0 }
    local placed = {}
    local use3d = Lib.Use3D()
    cur.n = 0
    -- Largeur d'un livre sur le rayon : debout, son epaisseur ; penche, un peu plus ; couche,
    -- sa longueur (et les suivants couches s'empilent dessus, trois au plus).
    local function Width(row, sl)
        if not use3d then local _, w = Lib.Spine(row); return w end
        local p = Lib.ShelfPose(row)
        if p.scroll then return math.floor(Lib.SCROLL_PILE.w * sl.h) end
        if p.flat then return math.floor((p.fill or Lib.BBOX_FILL) * sl.h / (1.1 * p.dist) * (p.across or (row.kind == "book" and Lib.SHELF_POSES.flat.across) or 1)) end
        -- Debout : l'epaisseur reelle du livre (les livres se touchent) ; penche, en plus, ce que
        -- son haut avance sur le voisin.
        local hm = (p.fill or Lib.BBOX_FILL) * sl.h / (1.1 * p.dist)
        local w = hm * (p.thick or (p.fill and 0.14) or Lib.BOOK_THICK)
        if p.lean then w = w + hm * math.sin(math.rad(p.lean)) end
        return math.max(4, math.floor(w + 0.5))
    end
    -- Livres couches par deux au moins : un livre couche seul prend le suivant sur lui, ou se
    -- releve s'il n'y en a pas.
    if use3d then
        local i = 1
        while i <= #rows do
            local r = rows[i]
            r.forceFlat, r.noFlat = nil, nil
            if r.kind == "book" and Lib.ShelfPose(r).flat then
                local nxt = rows[i + 1]
                if nxt and nxt.kind == "book" then
                    nxt.noFlat = nil
                    nxt.forceFlat = true
                    i = i + 2
                else
                    r.noFlat = true
                    i = i + 1
                end
            else
                i = i + 1
            end
        end
    end
    local stack
    local last -- (dernier element pose sur le rayon en cours : un livre penche s'y appuie)
    local books -- (derniere pile de livres couches du rayon : des parchemins peuvent s'y poser)
    local function Here(t) return t and t.slot == cur.slot and t.view == #views end
    for idx, row in ipairs(rows) do
        row.noLean, row.standScroll = nil, nil
        local p = use3d and Lib.ShelfPose(row) or {}
        local sl = slots[cur.slot]
        -- Parchemins, pour varier : debout contre un livre, deux poses sur une pile de livres,
        -- une paire, ou une pyramide de trois (choisi par le titre du premier du groupe).
        local join = use3d and p.scroll and stack and stack.scroll and Here(stack) and stack.n < stack.max
        local group
        if use3d and p.scroll and not join then
            local t = TitleHash(row.title) % 6
            if t == 0 and last and Here(last) and last.upright and last.book then
                row.standScroll = true
                p = Lib.ShelfPose(row)
            elseif t <= 2 and Here(books) and not books.topped then
                group = "onbooks"
            elseif t == 3 then
                group = "pair"
            else
                group = "pyramid"
            end
        end
        if use3d and p.lean then
            local fits = cur.x + Width(row, sl) <= sl.w - 2
            if not (fits and last and Here(last) and last.upright) then
                row.noLean = true
                p = Lib.ShelfPose(row)
            end
        end
        local w = Width(row, slots[cur.slot])
        -- Le livre pose sur le pupitre : debout, sa place reste vide sur le rayon ; couche dans
        -- une pile, ou parchemin, il n'y prend pas de place (sinon ce qui etait pose dessus
        -- flottait dans le vide).
        local away = style == "room" and row.key == state.key and (p.flat or p.scroll)
        if away then
            placed[idx] = { view = #views, slot = cur.slot, x = cur.x, w = 0, level = 0 }
        elseif join then
            stack.n = stack.n + 1
            local dia = Lib.SCROLL_PILE.dia * sl.h
            if stack.onbooks then
                placed[idx] = { view = #views, slot = cur.slot, x = stack.x + stack.w, w = stack.w, level = 0, lift = stack.lift, on = stack.base }
            elseif stack.n == 2 then
                placed[idx] = { view = #views, slot = cur.slot, x = stack.x + stack.w, w = stack.w, level = 0, g = stack, pos = 2 }
            else
                placed[idx] = { view = #views, slot = cur.slot, x = stack.x + stack.w / 2, w = stack.w, level = 0, lift = dia * 0.87, g = stack, pos = 3 }
            end
        elseif group == "onbooks" then
            -- (pose sur la pile de livres couches, au milieu)
            books.topped = true
            local x = books.x + math.max(0, (books.w - 2 * w) / 2)
            placed[idx] = { view = #views, slot = cur.slot, x = x, w = w, level = 0, lift = books.lift, on = books }
            stack = { slot = cur.slot, view = #views, x = x, w = w, n = 1, scroll = true, max = 2, onbooks = true, lift = books.lift, base = books }
        elseif p.flat and not p.scroll and stack and stack.kind == row.kind and Here(stack) and stack.n < 3 then
            -- (sur la pile d'a cote)
            stack.n = stack.n + 1
            placed[idx] = { view = #views, slot = cur.slot, x = stack.x, w = stack.w, level = stack.n - 1, g = stack }
            if books == stack then
                books.lift = books.lift + Lib.BBOX_FILL * sl.h / (1.1 * p.dist) * (p.vfrac or 1)
            end
        else
            if p.gap and cur.x > 0 then cur.x = cur.x + 5 end
            local need = p.scroll and 2 * w or w
            if cur.x + need > slots[cur.slot].w - 2 then
                cur.slot, cur.x, cur.n = cur.slot + 1, 0, 0
                if cur.slot > #slots then
                    views[#views + 1] = idx
                    cur.slot = 1
                end
                w = Width(row, slots[cur.slot])
            end
            placed[idx] = { view = #views, slot = cur.slot, x = cur.x, w = w, level = 0 }
            if p.flat then placed[idx].pos = 1 end
            stack = p.flat and { slot = cur.slot, view = #views, x = cur.x, w = w, n = 1, kind = row.kind, scroll = p.scroll,
                max = (group == "pair") and 2 or 3 } or nil
            if p.scroll then placed[idx].g = stack end
            if p.flat and not p.scroll then
                books = stack
                placed[idx].g = books
                books.lift = Lib.BBOX_FILL * slots[cur.slot].h / (1.1 * p.dist) * (p.vfrac or 1)
            end
            last = { slot = cur.slot, view = #views, upright = not p.flat and not p.lean, book = row.kind == "book" }
            cur.x = cur.x + (p.scroll and 2 * w or w) + 2
            cur.n = cur.n + 1
        end
    end
    state.shelf = math.max(1, math.min(state.shelf, #views))
    -- Rangees utiles dans la vue : on coupe la bibliotheque juste en dessous (une rangee vide
    -- de plus au plus) ; une bibliotheque vide disparait. Aucun ecrit : un petit meuble.
    local maxSlot = 0
    for idx in ipairs(rows) do
        if placed[idx].view == state.shelf and placed[idx].slot > maxSlot then maxSlot = placed[idx].slot end
    end
    if style == "room" then
        local per = #CASE.tops
        local n1 = (maxSlot == 0) and 2 or math.min(per, maxSlot + 1)
        local n2 = (maxSlot <= per) and 0 or math.min(per, maxSlot - per + 1)
        Lib.DrawCase(1, n1)
        Lib.DrawCase(2, n2)
        for c, n in ipairs({ n1, n2 }) do
            local floors = Lib.CutCase(math.max(1, n))
            for i = 1, per do
                local sl = slots[(c - 1) * per + i]
                if floors[i] then sl.y = 20 + floors[i] end
            end
        end
        Lib.ApplyLayout()
    else
        -- (grande etagere : les rangees utiles, une vide de plus, deux au moins)
        local n = math.max(2, math.min(#slots, maxSlot + 1))
        for k, t in ipairs(ui.strips) do t:SetShown(math.ceil(k / 3) <= n) end
        local last = slots[n].strip
        for _, t in ipairs(ui.capBot) do
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", ui.boxes.cases, "TOPLEFT", t.dx, -(last.top + last.h))
            t:Show()
        end
        for _, t in ipairs(ui.capTop) do t:Show() end
    end
    -- Le livre pose sur le pupitre a quitte une pile : ce qui etait pose dessus descend (rien ne
    -- flotte), et dans une pyramide de parchemins, celui du haut prend la place vide.
    local fix = {}
    if style == "room" and use3d then
        for idx, row in ipairs(rows) do
            local lp = placed[idx]
            if row.key == state.key and lp and lp.g then
                local sl = slots[lp.slot]
                local p = Lib.ShelfPose(row)
                if not p.scroll then
                    local drop = Lib.BBOX_FILL * sl.h / (1.1 * p.dist) * (p.vfrac or 1)
                    for j, q in ipairs(placed) do
                        if q.g == lp.g and (q.level or 0) > (lp.level or 0) then fix[j] = { level = q.level - 1 } end
                        if q.on == lp.g then fix[j] = { lift = (q.lift or 0) - drop } end
                    end
                elseif (lp.pos or 1) < 3 then
                    for j, q in ipairs(placed) do
                        if q.g == lp.g and q.pos == 3 then fix[j] = { x = lp.x, lift = 0 } end
                    end
                end
            end
        end
    end
    local used = 0
    for idx, row in ipairs(rows) do
        local pl = placed[idx]
        if fix[idx] then
            local c = {}
            for k, v in pairs(pl) do c[k] = v end
            for k, v in pairs(fix[idx]) do c[k] = v end
            pl = c
        end
        -- (style complet : le livre pose sur le pupitre a quitte sa place, qui reste vide)
        local onLectern = style == "room" and row.key == state.key
        -- (le livre du pupitre garde son emplacement, vide : les autres ne changent pas de
        -- bouton, donc ne rechargent pas leur modele quand on choisit un livre)
        if pl.view == state.shelf and onLectern then
            used = used + 1
            local b = ui.Spine(used)
            b:Hide()
            if b.model then b.model:Hide() end
            b.row = nil
        elseif pl.view == state.shelf then
            used = used + 1
            local b = ui.Spine(used)
            local color, w, hf = Lib.Spine(row)
            local sl = slots[pl.slot]
            if use3d then w, hf = pl.w, 1 end
            local h = math.floor(sl.h * hf)
            b.x = math.floor(sl.x + pl.x)
            b.y = math.floor(sl.y or (winH - sl.fromTop))
            b:ClearAllPoints()
            b:SetSize(w, h)
            local box = ui.boxes[sl.box or "cases"]
            if b:GetParent() ~= box then b:SetParent(box); b:SetFrameLevel(room:GetFrameLevel() + 6) end
            b:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", b.x, b.y)
            b.tex:SetVertexColor(color[1], color[2], color[3], 1)
            -- (pas encore trouve : en mode "Tous les livres", la liste vient de la base de Spoken)
            b.ghost = (row.locked or (row.spoken and not row.entry)) and true or nil
            local is3d = use3d and Lib.ShowShelfModel(b, row)
            if b.pose then
                -- Pose sur le plancher du rayon : le modele, centre dans son cadre, en occupe
                -- 1 / (1,1 x dist) en hauteur (fois vfrac, couche) ; on descend le cadre d'autant.
                local F = sl.h
                local hm = (b.pose.fill or Lib.BBOX_FILL) * F / (1.1 * b.pose.dist) * (b.pose.vfrac or 1)
                if b.pose.scroll then hm = Lib.SCROLL_PILE.dia * F end
                b.mF, b.mY = F, -(F - hm) / 2 - 2
                if pl.lift then
                    b.y = b.y + pl.lift
                    b:ClearAllPoints()
                    b:SetPoint("BOTTOMLEFT", b:GetParent(), "BOTTOMLEFT", b.x, b.y)
                end
                if b.pose.flat then
                    -- Couche : le bouton n'est que sa tranche de pile (sinon les livres empiles se
                    -- recouvraient et la souris passait de l'un a l'autre sans fin).
                    b.y = b.y + (pl.level or 0) * hm
                    b:SetHeight(math.max(4, hm))
                    b:ClearAllPoints()
                    b:SetPoint("BOTTOMLEFT", b:GetParent(), "BOTTOMLEFT", b.x, b.y)
                end
                b.flat = b.pose.flat
                Lib.PlaceModel(b)
            end
            if not use3d and b.model then b.model:Hide(); b.tex:Show(); b.shade:Show() end
            b.band:SetShown(row.kind == "book" and not is3d)
            b.band2:SetShown(row.kind == "book" and not is3d)
            -- (pas encore trouve en jeu : gris, voir Lib.ApplyGhost)
            b.found = not (row.spoken and not row.entry) and true or false
            b:SetAlpha(1)
            Lib.ApplyGhost(b)
            b.row, b.slot = row, pl.slot -- (rangee : la manette passe de l'une a l'autre)
            b:Show()
        end
    end
    for i = used + 1, #ui.spines do ui.spines[i]:Hide(); ui.spines[i].row = nil end
    ui.shelfNum:SetText(#views > 1 and (state.shelf .. " / " .. #views) or "")
    ui.up:SetShown(state.shelf > 1)
    ui.down:SetShown(state.shelf < #views)

    if Lib.Style() == "simple" then
        ui.empty:SetText(found == 0 and (L.LIB_EMPTY or "Every book, letter or plaque you open is kept here, whole, to read again.") or "")
    elseif cur2 then
        local color = Lib.Spine(cur2)
        ui.cover.tex:SetVertexColor(color[1], color[2], color[3], 1)
        -- (icone de l'objet du sac d'ou vient l'ecrit, s'il y en a un)
        local icon = cur2.entry and cur2.entry.i and GetItemIcon and GetItemIcon(cur2.entry.i)
        ui.cover.icon:SetTexture(icon)
        ui.cover.icon:SetShown(icon ~= nil)
        Lib.ShowModel(ui.cover, cur2)
        ui.cover:Show()
        ui.featured:SetText(cur2.title)
        local e = cur2.entry
        local meta = {}
        if e and e.z then meta[#meta + 1] = e.z end
        if e and e.d and date and e.d > 0 then meta[#meta + 1] = date("%d/%m/%Y", e.d) end
        ui.featuredMeta:SetText(table.concat(meta, " - "))
        ui.empty:SetText("")
    else
        ui.cover:Hide()
        ui.featured:SetText("")
        ui.featuredMeta:SetText("")
        ui.empty:SetText(found == 0 and (L.LIB_EMPTY or "Every book, letter or plaque you open is kept here, whole, to read again.") or "")
    end
    RefreshReader()
end
Lib.Refresh = Refresh

-- Ouvre l'ecrit `key` dans le grand livre.
-- Lire : le livre habituel de Storytale, la bibliotheque cachee le temps de la lecture et
-- rouverte quand on le ferme. (Le petit lecteur peint ne sert que si ce livre n'est pas la.)
function Lib.Read(key)
    Build()
    local row
    for _, r in ipairs((Lib.List("all", "", "az"))) do if r.key == key then row = r end end
    if row and not row.locked and DWE.OpenLibraryBook then
        local pages = Lib.Pages(row)
        if #pages > 0 then
            local back = room:IsShown()
            if DWE.OpenLibraryBook(row.title, pages, row.entry and row.entry.m) then
                -- (reliure du livre ouvert : la couleur du modele pose sur le pupitre)
                if DWE.libraryBook then
                    DWE.libraryBook.model = row.kind == "book" and Lib.ModelFor(row, "lectern") or nil
                    if DWE.RefreshBookLeather then DWE.RefreshBookLeather() end
                end
                state.reopen = back
                state.key = key
                if back then room:Hide() end
                return
            end
        end
    end
    state.readKey, state.page = key, 1
    reader:Show()
    RefreshReader()
end
-- Un livre du monde s'ouvre pendant la lecture d'un livre de la bibliotheque : il prend sa
-- place ; a sa fermeture, ni la bibliotheque ni le carnet ne se rouvrent.
function Lib.ForgetReopen()
    state.reopen = nil
    if Lib.rubState then Lib.rubState.reopen = nil end
end
function Lib.OnBookClosed()
    if state.reopen then
        state.reopen = nil
        Lib.Open()
        if DWE.FadeInFrames then DWE.FadeInFrames({ room }, 0.3) end
    end
    if Lib.rubState and Lib.rubState.reopen then
        Lib.rubState.reopen = nil
        if Lib.OpenRubbings then Lib.OpenRubbings(true) end
        if DWE.FadeInFrames and Lib.rubFrame then DWE.FadeInFrames({ Lib.rubFrame }, 0.3) end
    end
end

-- Bibliotheque desactivee dans les options : rien ne l'ouvre (clic droit sur le bouton de la
-- mini-carte, raccourci, commande). Les ecrits lus restent gardes, pour le jour ou on la remet.
function Lib.Enabled() return DialogueWheelE_LibraryOff ~= true end
-- Mesures (/storytale libtime) : ce que coute la preparation, puis la premiere ouverture.
Lib.perf = {}
local function Now() return debugprofilestop and debugprofilestop() or 0 end
function Lib.Warm()
    if not Lib.Enabled() or (InCombatLockdown and InCombatLockdown()) then return end
    if room and room:IsShown() then return end
    local t0 = Now()
    Build()
    local t1 = Now()
    Lib.SpokenTitles()
    local t2 = Now()
    Refresh()
    local t3 = Now()
    Lib.perf.warm = { build = t1 - t0, titles = t2 - t1, refresh = t3 - t2, queue = #loadQueue }
    -- Le jeu ne charge vraiment les modeles 3D que la premiere fois qu'ils sont visibles : a la
    -- premiere ouverture, tous d'un coup (une image de 300 ms mesuree le 29/11). On les montre
    -- donc une fois en coulisse, bibliotheque invisible et minuscule, quelques-uns par image.
    if C_Timer and C_Timer.After then C_Timer.After(1, function() pcall(Lib.WarmShow) end) end
end
Lib.WARM_PER_FRAME = 6
function Lib.WarmShow()
    if Lib.warmShow or Lib.warmed or not room or room:IsShown() then return end
    if InCombatLockdown and InCombatLockdown() then return end
    -- (les modeles en attente de chargement d'abord)
    if loadQueue[1] then
        if C_Timer and C_Timer.After then C_Timer.After(0.5, function() pcall(Lib.WarmShow) end) end
        return
    end
    local models = {}
    for _, b in ipairs(ui and ui.spines or {}) do
        local m = b.model
        if b:IsShown() and m and m:IsShown() then models[#models + 1] = m; m:Hide() end
    end
    if ui and ui.cover and ui.cover.model and ui.cover.model:IsShown() then
        models[#models + 1] = ui.cover.model; ui.cover.model:Hide()
    end
    if #models == 0 then Lib.warmed = true return end
    local scale, alpha = room:GetScale(), room:GetAlpha()
    local t0 = Now()
    Lib.warmShow = true
    room:SetAlpha(0)
    room:SetScale(0.05)
    room:Show()
    local i, f = 0, CreateFrame("Frame")
    local function Done()
        f:SetScript("OnUpdate", nil)
        room:Hide()
        room:SetScale(scale)
        room:SetAlpha(alpha)
        for k = i + 1, #models do models[k]:Show() end
        Lib.warmShow, Lib.warmed = nil, true
        Lib.perf.warmShow = { models = #models, ms = Now() - t0 }
    end
    f:SetScript("OnUpdate", function()
        -- (le joueur ouvre la bibliotheque, ou entre en combat : on s'arrete la)
        if not Lib.warmShow or (InCombatLockdown and InCombatLockdown()) then return Done() end
        if i >= #models then return Done() end
        for _ = 1, Lib.WARM_PER_FRAME do
            i = i + 1
            if models[i] then models[i]:Show() end
        end
    end)
    Lib.warmStop = Done
end
-- Premiere ouverture : la duree de l'ouverture elle-meme, puis les images lentes des 5 s
-- suivantes (et combien de modeles restaient a charger).
local function WatchOpen(openMs)
    if Lib.perf.open then return end
    local w = { open = openMs, queue = #loadQueue, frames = 0, slow = 0, worst = 0, t = 0 }
    Lib.perf.open = w
    local f = CreateFrame("Frame")
    f:SetScript("OnUpdate", function(self, el)
        w.t = w.t + el
        w.frames = w.frames + 1
        local ms = el * 1000
        if ms > w.worst then w.worst = ms end
        if ms > 50 then w.slow = w.slow + 1 end
        if w.t > 5 then
            w.left = #loadQueue
            self:SetScript("OnUpdate", nil)
        end
    end)
end
function Lib.PerfReport()
    local p = Lib.perf
    local out = {}
    if p.warm then
        out[#out + 1] = string.format("prep: window %.0f ms, list %.0f ms, shelves %.0f ms, models queued %d",
            p.warm.build, p.warm.titles, p.warm.refresh, p.warm.queue)
    else
        out[#out + 1] = "prep: not done yet (4 s after login)"
    end
    if p.warmShow then
        out[#out + 1] = string.format("models shown once in advance: %d in %.0f ms", p.warmShow.models, p.warmShow.ms)
    end
    if p.open then
        local o = p.open
        out[#out + 1] = string.format("first open: %.0f ms, models waiting %d, then %d slow frames (> 50 ms) out of %d, worst %.0f ms, still waiting %s",
            o.open, o.queue, o.slow, o.frames, o.worst, tostring(o.left or "..."))
    else
        out[#out + 1] = "first open: library not opened yet since the reload"
    end
    return out
end
function Lib.Open()
    if not Lib.Enabled() then return end
    if Lib.warmShow and Lib.warmStop then Lib.warmStop() end
    local t0 = Now()
    Build()
    room:SetAlpha(1) -- (jamais rouverte invisible)
    room:Show()
    room:Raise()
    pcall(Lib.PushAll)
    Refresh()
    WatchOpen(Now() - t0)
end
-- `via` : "key" (raccourci) ou "minimap" (clic droit sur le bouton) : le joueur connait alors un
-- chemin rapide, l'entree Bibliotheque du ruban des livres peut partir (a la souris).
function Lib.Toggle(via)
    if not Lib.Enabled() then if room then room:Hide() end return end
    Build()
    if room:IsShown() and not Lib.warmShow then room:Hide() else
        if via == "key" or via == "minimap" then DialogueWheelE_LibraryKnown = true end
        Lib.Open()
    end
end
-- Ouvre la bibliotheque sur l'ecrit `title`, ouvert pour la lecture.
function Lib.Show(title)
    if not Lib.Enabled() then return end
    local key = DWE.BookKey and DWE.BookKey(title)
    Lib.Open()
    state.key = key
    Refresh()
    if key then Lib.Read(key) end
end

--------------------------------------------------------------------------------
-- Carnet d'estampages : plaques, steles, monuments et tombes, a part des etageres. Un carnet
-- de cuir gris (RubbingBook.png) ouvert : a gauche le vrai modele 3D du monument, qui tourne
-- lentement, son nom, le lieu et la date ; a droite l'estampage, le texte grave qui ressort en
-- clair sur le fusain (RubbingCharcoal.png). Un monument par double page.
--------------------------------------------------------------------------------
-- (couverture resserree : 924 pixels de large dans une image de 1024)
local RB = { w = 924, h = 627, tex = 1024, scale = 0.8,
    left = { 72, 39, 465, 590 }, right = { 473, 39, 860, 590 } }
local rub, rui
local rstate = { index = 1, search = "" }
Lib.rubState = rstate

-- (pas les hommages a de vraies personnes disparues : on va les lire sur leur tombe)
-- Hommages a de vraies personnes : laisses sur leur pierre, jamais recopies. Reconnus a leur
-- titre anglais, ou a leur objet (le titre traduit change avec la langue du jeu).
Lib.MEMORIAL_OBJECTS = { [181062] = true, [175933] = true }
function Lib.IsMemorial(r)
    if DWE.MEMORIALS and DWE.MEMORIALS[r.title or ""] then return true end
    local e = r.entry
    if e and e.o and Lib.MEMORIAL_OBJECTS[e.o] then return true end
    local d = r.n and Lib.SpokenData()
    if d and d.objOf and d.objOf[r.n] and Lib.MEMORIAL_OBJECTS[d.objOf[r.n]] then return true end
    if d and d.byObject then
        for o in pairs(Lib.MEMORIAL_OBJECTS) do if d.byObject[o] == r.n then return true end end
    end
    return false
end
local function RubRows()
    local rows = {}
    for _, r in ipairs(Lib.List("plate", rstate.search, "az")) do
        if not Lib.IsMemorial(r) then rows[#rows + 1] = r end
    end
    return rows
end
Lib.RubRows = RubRows

-- Texte grave : ajuste a la zone de fusain (police reduite jusqu'a ce qu'il tienne).
local function FitText(fs, text, maxW, maxH)
    for size = 17, 11, -1 do
        Font(fs, size, { 0.90, 0.87, 0.80 })
        fs:SetWidth(maxW)
        fs:SetText(text)
        local h = fs:GetStringHeight() or 0
        if h <= maxH then return size, text end
    end
    -- (texte trop long pour la page, comme un manuel entier : on n'estampe que le debut, coupe
    -- a la fin d'un mot, suivi de points de suspension ; sinon il debordait hors du carnet)
    local lo, hi, best = 1, #text, nil
    while lo <= hi do
        local mid = math.floor((lo + hi) / 2)
        local cut = text:sub(1, mid):gsub("[\128-\255]+$", "")
        cut = cut:match("^(.*%S)%s+%S*$") or cut
        fs:SetText(cut .. " ...")
        if (fs:GetStringHeight() or 0) <= maxH then best = cut; lo = mid + 1 else hi = mid - 1 end
    end
    local shown = (best or "") .. " ..."
    fs:SetText(shown)
    return 11, shown
end
Lib.FitRubText = FitText

-- Page de gauche : modele 3D, nom, lieu et date.
local function RubDrawLeft(row, w)
    w = w or rui
    w.name:SetText(row.title)
    local e = row.entry
    local meta = {}
    if e and e.z then meta[#meta + 1] = e.z end
    if e and e.d and date and e.d > 0 then meta[#meta + 1] = date("%d/%m/%Y", e.d) end
    if not e then meta[#meta + 1] = L.LIB_NOT_FOUND or "not found yet" end
    w.meta:SetText(table.concat(meta, " - "))
    -- (pas encore trouve : pale)
    local a = e and 1 or 0.45
    if w.model then
        local id = Lib.ModelFor(row, "rub")
        -- (chaque page : le monument de face, quelle que soit la facon dont on l'avait tourne)
        w.model.yaw, w.model.pitch, w.model.dragX = 0, nil, nil
        local ok = LoadModel(w.model, id, Lib.RUB_POSE)
        local act = w.model.actor
        if ok and act then
            if act.SetYaw then pcall(act.SetYaw, act, 0) end
            if act.SetPitch then pcall(act.SetPitch, act, math.rad(Lib.RUB_POSE.pitch)) end
        end
        w.model:SetShown(ok)
        w.model:SetAlpha(a)
        -- (pas encore charge par le jeu : invisible, puis apparait d'un coup, deja a sa taille ;
        -- sinon on le voyait un instant ecrase ou geant)
        if w == rui and ok and not Lib.ModelReady(w.model) then
            w.model:SetAlpha(0)
            rui.modelWait = a
        elseif w == rui then
            rui.modelWait = nil
        end
    end
end
-- Page de droite : l'estampage, le fusain a la taille du texte.
local function RubDrawRight(row, w)
    w = w or rui
    local e = row.entry
    local pages = Lib.Pages(row)
    local text = DWE.PlainItemText and DWE.PlainItemText(table.concat(pages, "\n\n")) or table.concat(pages, "\n\n")
    text = Lib.Inscription(row.title, text)
    local _, shown = FitText(w.text, text, rui.textW, rui.textH)
    text = shown or text
    -- (un texte court, un petit frottis : on ne frotte que la ou c'est grave)
    do
        local fs = w.text
        local longest = 0
        for line in (text .. "\n"):gmatch("(.-)\n") do
            fs:SetWidth(0); fs:SetText(line)
            longest = math.max(longest, fs:GetStringWidth() or 0)
        end
        local tw = math.min(rui.textW, math.max(60, longest + 4))
        fs:SetWidth(tw); fs:SetText(text)
        local h = fs:GetStringHeight() or rui.textH
        local cw = math.min(rui.chMaxW, math.max(rui.chMinW, tw + 70))
        local chh = math.min(rui.chMaxH, math.max(rui.chMinH, h + 80))
        w.charcoal:ClearAllPoints()
        w.charcoal:SetPoint("CENTER", rub, "TOPLEFT", rui.chCX, rui.chCY)
        w.charcoal:SetSize(cw, chh)
    end
    local a = e and 1 or 0.45
    w.charcoal:SetAlpha(a); w.text:SetAlpha(a)
    -- (le numero est imprime sur cette page : il part et revient avec elle)
    if w.count then
        local n = ""
        for i, r in ipairs(RubRows()) do if r.key == row.key then n = tostring(i) end end
        w.count:SetText(n)
    end
end
-- Modele affiche pour de bon (charge par le jeu, ou on n'attend plus).
function Lib.ModelReady(sc)
    if not sc or sc.ready ~= false then return true end
    -- (le jeu ne previent pas toujours, modele deja en memoire : on lui demande directement,
    -- et on cale alors sa taille, qui n'etait pas encore connue)
    local a = sc.actor
    if a and a.IsLoaded then
        local ok, loaded = pcall(a.IsLoaded, a)
        if ok and loaded then
            sc.ready = true
            if not sc.size then Lib.Pose(sc) end
            return true
        end
    end
    return (GetTime and GetTime() or 0) >= (sc.readyAt or 0)
end
-- Pendant qu'une feuille tourne, la page qu'elle va recouvrir garde son ancien contenu
-- (rstate.holdLeft / holdRight) jusqu'a ce que la feuille s'y pose.
local function RubRefresh()
    if not rub then return end
    local rows = RubRows()
    local n = #rows
    rstate.index = math.max(1, math.min(rstate.index, math.max(1, n)))
    local row = rows[rstate.index]
    if n == 0 then rui.count:SetText("") end
    Lib.RubBarRefresh(n)
    if rui.menu and rui.menu:IsShown() and not rui.menu.closing then Lib.RubMenuRefresh() end
    if not row then
        rstate.holdLeft, rstate.holdRight = nil, nil
        rui.name:SetText("")
        rui.meta:SetText("")
        rui.text:SetText("")
        rui.charcoal:Hide()
        if rui.model then rui.model:Hide() end
        rui.empty:SetText(L.RUB_EMPTY or "Every plaque, monument or tombstone you read is copied here.")
        rui.empty:Show()
        return
    end
    rui.empty:Hide()
    rui.charcoal:Show()
    RubDrawLeft(rstate.holdLeft or row)
    RubDrawRight(rstate.holdRight or row)
    -- (la feuille, au repos et invisible, tient deja la page de gauche : si on la tourne en
    -- arriere, elle l'emporte sans attendre que son modele 3D se charge)
    if rui.sheetW and not (rui.flipper and rui.flipper:IsShown()) then
        RubDrawLeft(rstate.holdLeft or row, rui.sheetW)
        rui.sheetW.baseA = (rstate.holdLeft or row).entry and 1 or 0.45
    end
    -- (les monuments des pages voisines se chargent en avance, invisibles : tourner la page
    -- les montre tout de suite)
    for i, sc in ipairs(rui.preload or {}) do
        local r = rows[rstate.index + (i == 1 and 1 or -1)]
        if r then LoadModel(sc, Lib.ModelFor(r, "rub"), Lib.RUB_POSE) end
    end
end
Lib.RubRefresh = RubRefresh
-- Mise en page d'une inscription (le jeu a perdu ses retours a la ligne) : le nom en titre, une
-- phrase par ligne, et la signature (" - Antonidas - ") seule en bas, avec ce qui la suit.
function Lib.Inscription(title, text)
    if type(text) ~= "string" or text:find("\n") then return text end
    local t = text:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    local head = ""
    if type(title) == "string" and title ~= "" and t:sub(1, #title) == title and #t > #title + 1 then
        head = title .. "\n\n"
        t = t:sub(#title + 1):gsub("^[%s:,%.%-]+", "")
    end
    local sig = ""
    local before, name, after = t:match("^(.-)%s+%-%s+([^%-]+)%s+%-%s*(.*)$")
    if before and name and #name < 40 then
        t = before
        sig = "\n\n\226\128\148 " .. name .. " \226\128\148" .. ((after ~= "" and ("\n" .. after)) or "")
    end
    -- (fin de phrase suivie d'une majuscule : nouvelle ligne)
    t = t:gsub("([%.!%?])%s+(%u)", "%1\n%2")
    return head .. t .. sig
end
-- Marque-page : bien visible sur la page marquee, pale ailleurs.
function Lib.RubRibbon()
    if not (rui and rui.ribbon) then return end
    local row = RubRows()[rstate.index]
    local on = row and DialogueWheelE_RubbingMark == row.key
    if not rui.ribbon.fadeK then rui.ribbon.tex:SetAlpha(1) end
    rui.ribbon.Glow(on and 0.35 or 0)
    rui.ribbon:SetShown(row ~= nil)
end
-- Contenu des pages (modele 3D, nom, estampage...) : a part, pour le cacher pendant que la page
-- tourne (sinon la feuille passait derriere le modele 3D).
function Lib.RubContentAlpha(a)
    for _, f in ipairs(rui.fadeList or {}) do f:SetAlpha(a) end
end
function Lib.RubTurn(dir)
    local n = #RubRows()
    local to = math.max(1, math.min(n, rstate.index + dir))
    if to == rstate.index then return end
    local fx = DialogueWheelE_BookTurnFX ~= false and rui.flipper
    -- (une feuille encore en train de tourner : elle se pose d'un coup)
    if rui.flipper and rui.flipper:IsShown() then rui.flipper:Hide(); Lib.RubSheetIdle(); rui.flipShadow:Hide() end
    rstate.holdLeft, rstate.holdRight = nil, nil
    local old = RubRows()[rstate.index]
    if fx and old then
        -- En avant, la feuille se pose sur la page de gauche ; en arriere, sur celle de droite.
        if dir > 0 then rstate.holdLeft = old else rstate.holdRight = old end
    end
    rstate.index = to
    rstate.turnOld, rstate.turnNew = old, RubRows()[to]
    if fx then
        rui.flipper.phase, rui.flipper.settle = nil, nil
        -- (la feuille couvre deja la page qui se souleve avant que la nouvelle soit dessinee)
        if PlaySound then pcall(PlaySound, SOUNDKIT and (SOUNDKIT.IG_ABILITY_PAGE_TURN or SOUNDKIT.IG_SPELLBOOK_PAGE_TURN) or 836) end
        rui.flipper.t, rui.flipper.dir = 0, dir
        -- (la page decouverte par la feuille qui se souleve reste vide le temps qu'elle passe,
        -- puis son contenu apparait : un monument identique, deja la, donnait l'impression que
        -- la feuille glissait au travers)
        if rui.revealed then rui.revealed:SetAlpha(1) end
        rui.revealed = dir > 0 and rui.right or rui.content
        rui.revealed:SetAlpha(0)
        rui.flipper:Show()
        rui.flipper:GetScript("OnUpdate")(rui.flipper, 0)
    end
    RubRefresh()
    Lib.RubRibbon()
    if fx then
        -- Comme dans le livre : le marque-page disparait pendant qu'on feuillette et revient en
        -- fondu une fois la page posee, sa lueur avec lui (pas avant).
        local rib = rui.ribbon
        if rib then
            rib.tex:SetAlpha(0)
            rib.glow:SetAlpha(0)
            rib.fadeK = 0
            rib.fader = rib.fader or CreateFrame("Frame", nil, rub)
            rib.fader.t = 0
            rib.fader:SetScript("OnUpdate", function(self, el)
                self.t = self.t + (el or 0)
                local a = (self.t - 0.36 - 0.35) / 0.35
                if a <= 0 then return end
                if a >= 1 then a = 1; self:SetScript("OnUpdate", nil) end
                rib.tex:SetAlpha(a)
                rib.glow:SetAlpha((rib.glowTarget or 0) * a)
                rib.fadeK = a < 1 and a or nil
            end)
        end
    end
end
Lib.RUB_POSE = { dist = 1.47, yaw = 0, pitch = 8, roll = 0 }

local function RubBuild()
    if rub then return end
    local s = RB.scale
    rub = CreateFrame("Frame", "StorytaleRubbingsFrame", UIParent)
    rub:SetSize(RB.w * s, RB.h * s)
    rub:SetPoint("CENTER")
    rub:SetFrameStrata("FULLSCREEN")
    rub:SetToplevel(true)
    rub:SetMovable(true)
    rub:SetClampedToScreen(true)
    rub:EnableMouse(true)
    rub:RegisterForDrag("LeftButton")
    rub:SetScript("OnDragStart", function(self) if not DWE.MoveBlocked() then self:StartMoving() end end)
    rub:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local x, y = self:GetCenter()
        local ux, uy = UIParent:GetCenter()
        if x and ux then
            local sc = self:GetScale()
            DialogueWheelE_RubbingsPos = { math.floor(x * sc - ux + 0.5) / sc, math.floor(y * sc - uy + 0.5) / sc }
        end
    end)
    rub:Hide()
    if DWE.EscapeKeys then DWE.EscapeKeys(rub, function(f) f:Hide() end) end -- (voir la bibliotheque)
    Lib.rubFrame = rub
    rui = {}
    Lib.rui = rui
    local function P(x, y) return x * s, -y * s end
    local bg = rub:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture(ADDON .. "RubbingBook.png")
    -- (tout ce qui est ecrit ou pose sur les pages : dans un cadre a part, qu'on peut estomper)
    -- Page de gauche (modele, nom, lieu, apercu) : estompee pendant que la feuille tourne, comme
    -- dans le livre de Storytale ; la page de droite (l'estampage) apparait tout de suite.
    local content = CreateFrame("Frame", nil, rub)
    content:SetAllPoints()
    content:SetFrameLevel(rub:GetFrameLevel() + 1)
    local right = CreateFrame("Frame", nil, rub)
    right:SetAllPoints()
    right:SetFrameLevel(rub:GetFrameLevel() + 1)
    rui.content, rui.right = content, right
    rui.fadeList = { content }
    bg:SetTexCoord(0, RB.w / RB.tex, 0, RB.h / RB.tex)
    bg:SetAllPoints()
    -- Page de gauche : modele 3D, nom, lieu et date.
    local L1 = RB.left
    local m = NewScene(content)
    if m then
        -- (cadre large et camera reculee d'autant : meme taille a l'ecran, mais de la marge pour
        -- les modeles qui depassent de leur boite, ou tournes a la souris)
        m:SetSize(320 * s, 320 * s)
        m:SetPoint("TOP", rub, "TOPLEFT", (L1[1] + L1[3]) / 2 * s, -(L1[2] + 5) * s)
        rui.model = m
        -- (de face ; on le tourne en le tirant a la souris, il ne tourne pas seul : de dos, une
        -- plaque ne montre rien)
        m:EnableMouse(true)
        -- (dans tous les sens : gauche-droite le fait pivoter, haut-bas le bascule)
        m:SetScript("OnMouseDown", function(self)
            self.dragX, self.dragY = GetCursorPosition()
            self.yaw0, self.pitch0 = self.yaw or 0, self.pitch or math.rad(Lib.RUB_POSE.pitch)
        end)
        m:SetScript("OnMouseUp", function(self) self.dragX = nil end)
        m:SetScript("OnUpdate", function(self)
            if not self.dragX then return end
            local x, y = GetCursorPosition()
            self.yaw = self.yaw0 + (x - self.dragX) * 0.012
            self.pitch = self.pitch0 - (y - self.dragY) * 0.012
            local a = self.actor
            if a and a.SetYaw then pcall(a.SetYaw, a, self.yaw) end
            if a and a.SetPitch then pcall(a.SetPitch, a, self.pitch) end
        end)
    end
    rui.preload = {}
    for i = 1, 2 do
        local pre = NewScene(rub)
        if pre then
            pre:SetSize(48, 48)
            pre:SetPoint("CENTER", rub, "CENTER", 0, 0)
            pre:SetAlpha(0)
            rui.preload[i] = pre
        end
    end
    -- (le modele de la page attend d'etre charge, puis apparait en un instant)
    local waiter = CreateFrame("Frame", nil, rub)
    waiter:SetScript("OnUpdate", function()
        local want = rui.modelWait
        if want and rui.model and Lib.ModelReady(rui.model) then
            rui.modelWait = nil
            rui.model:SetAlpha(want)
        end
    end)
    local name = content:CreateFontString(nil, "OVERLAY")
    name:SetPoint("TOP", rub, "TOPLEFT", (L1[1] + L1[3]) / 2 * s, -(L1[2] + 320) * s)
    name:SetWidth((L1[3] - L1[1] - 50) * s)
    Font(name, 18, { 0.24, 0.17, 0.11 })
    name:SetJustifyH("CENTER")
    rui.name = name
    local meta = content:CreateFontString(nil, "OVERLAY")
    meta:SetPoint("TOP", name, "BOTTOM", 0, -6)
    meta:SetWidth((L1[3] - L1[1] - 50) * s)
    Font(meta, 12, { 0.40, 0.32, 0.24 })
    meta:SetJustifyH("CENTER")
    rui.meta = meta
    -- Page de droite : l'estampage.
    local R1 = RB.right
    local ch = right:CreateTexture(nil, "ARTWORK")
    ch:SetTexture(ADDON .. "RubbingCharcoal.png")
    ch:SetPoint("TOPLEFT", rub, "TOPLEFT", (R1[1] + 16) * s, -(R1[2] + 26) * s)
    ch:SetPoint("BOTTOMRIGHT", rub, "TOPLEFT", (R1[3] - 14) * s, -(R1[4] - 30) * s)
    rui.charcoal = ch
    rui.chMaxW, rui.chMaxH = (R1[3] - R1[1] - 30) * s, (R1[4] - R1[2] - 56) * s
    rui.chMinW, rui.chMinH = 150 * s, 120 * s
    rui.chCX, rui.chCY = (R1[1] + R1[3]) / 2 * s, -((R1[2] + R1[4]) / 2 - 2) * s
    local text = right:CreateFontString(nil, "OVERLAY")
    text:SetPoint("CENTER", ch, "CENTER", 0, 0)
    text:SetJustifyH("CENTER")
    text:SetJustifyV("MIDDLE")
    text:SetShadowOffset(0, 0)
    rui.text = text
    rui.textW = (R1[3] - R1[1] - 110) * s
    rui.textH = (R1[4] - R1[2] - 130) * s
    Font(text, 15, { 0.90, 0.87, 0.80 })
    local empty = rub:CreateFontString(nil, "OVERLAY")
    empty:SetPoint("CENTER", rub, "TOPLEFT", (R1[1] + R1[3]) / 2 * s, -(R1[2] + R1[4]) / 2 * s)
    empty:SetWidth((R1[3] - R1[1] - 60) * s)
    Font(empty, 14, { 0.35, 0.28, 0.20 })
    rui.empty = empty
    -- En haut : titre, recherche ; en bas : pages ; la croix.
    local title = rub:CreateFontString(nil, "OVERLAY")
    title:SetPoint("BOTTOMLEFT", rub, "TOPLEFT", 20 * s, 8)
    Font(title, 22, GOLD)
    title:SetShadowOffset(1, -1)
    title:SetText(L.RUB_TITLE or "Rubbings")
    rui.title = title
    local search = CreateFrame("EditBox", nil, rub, "SearchBoxTemplate")
    search:SetSize(Lib.RUB_SEARCH_W or 220, 20)
    search:SetPoint("LEFT", title, "RIGHT", 20, -2)
    search:SetAutoFocus(false)
    search:HookScript("OnTextChanged", function(self)
        rstate.search = self:GetText() or ""
        rstate.index = 1
        RubRefresh()
    end)
    rui.search = search
    local close = CreateFrame("Button", nil, rub, "UIPanelCloseButton")
    close:SetPoint("BOTTOMRIGHT", rub, "TOPRIGHT", -4, 0)
    close:SetScript("OnClick", function() rub:Hide() end)
    rui.close = close
    -- Boutons sous le carnet, comme ceux du livre de Storytale : icone et nom, sans cadre.
    local bar = CreateFrame("Frame", nil, rub)
    bar:SetSize(10, 30)
    bar:SetPoint("TOP", rub, "BOTTOM", 0, 2)
    bar:EnableMouseWheel(true)
    bar:SetScript("OnMouseWheel", function(_, delta) Lib.RubTurn(-delta) end)
    bar.buttons = {}
    rui.bar = bar
    -- Numero de page comme dans le livre de Storytale : en bas de la page de droite, a l'encre.
    local count = right:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    count:SetPoint("BOTTOM", rub, "TOPLEFT", (R1[1] + R1[3]) / 2 * s, -(R1[4] - 14) * s)
    count:SetTextColor(0.40, 0.22, 0.08)
    count:SetShadowOffset(0, 0)
    rui.count = count
    -- Apercu : la plaque telle que Storytale l'affiche, avec son vrai texte.
    -- (une loupe a l'encre, plutot qu'un mot : on regarde la plaque de pres)
    local pv = CreateFrame("Button", nil, content)
    pv:SetSize(30, 30)
    pv:SetPoint("TOP", meta, "BOTTOM", 0, -10)
    pv.icon = pv:CreateTexture(nil, "ARTWORK")
    pv.icon:SetAllPoints()
    pv.icon:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
    pv.icon:SetVertexColor(0.30, 0.22, 0.15)
    pv:SetScript("OnClick", function() Lib.PreviewRubbing() end)
    pv:SetScript("OnEnter", function(self)
        self.icon:SetVertexColor(0.55, 0.38, 0.12)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L.RUB_PREVIEW or "Preview", 1, 0.82, 0)
        GameTooltip:Show()
    end)
    pv:SetScript("OnLeave", function(self) self.icon:SetVertexColor(0.30, 0.22, 0.15); GameTooltip:Hide() end)
    rui.preview = pv
    rub:EnableMouseWheel(true)
    rub:SetScript("OnMouseWheel", function(_, delta) Lib.RubTurn(-delta) end)
    -- Page qui tourne (option "Animation et son des pages", comme le livre de Storytale) : une
    -- feuille part du bord de la page et se replie vers la reliure, puis se deplie de l'autre cote.
    -- (la feuille passe au-dessus de tout ce qui est sur les pages)
    local flipLayer = CreateFrame("Frame", nil, rub)
    flipLayer:SetAllPoints()
    flipLayer:SetFrameLevel(rub:GetFrameLevel() + 6)
    -- La feuille qui tourne porte son contenu : en se soulevant, l'ancienne page (le recto qui
    -- part) ; en se posant, la nouvelle (son verso). Un cadre qui coupe ce qui depasse, a la
    -- taille de la feuille, avec une copie des pages dedans, placee comme les vraies.
    local sheet = CreateFrame("Frame", nil, flipLayer)
    sheet:SetFrameLevel(flipLayer:GetFrameLevel() + 1)
    if sheet.SetClipsChildren then sheet:SetClipsChildren(true) end
    rui.sheet = sheet
    local flip = sheet:CreateTexture(nil, "BACKGROUND")
    flip:SetTexture(ADDON .. "RubbingBook.png")
    rui.flip = flip
    local sw = { }
    rui.sheetW = sw
    sw.left = CreateFrame("Frame", nil, sheet)
    sw.left:SetAllPoints(rub)
    sw.right = CreateFrame("Frame", nil, sheet)
    sw.right:SetAllPoints(rub)
    do
        local L1, R1 = RB.left, RB.right
        local m2 = NewScene(sw.left)
        if m2 then
            m2:SetSize(320 * s, 320 * s)
            m2:SetPoint("TOP", rub, "TOPLEFT", (L1[1] + L1[3]) / 2 * s, -(L1[2] + 5) * s)
            sw.model = m2
        end
        sw.name = sw.left:CreateFontString(nil, "OVERLAY")
        sw.name:SetPoint("TOP", rub, "TOPLEFT", (L1[1] + L1[3]) / 2 * s, -(L1[2] + 320) * s)
        sw.name:SetWidth((L1[3] - L1[1] - 50) * s)
        Font(sw.name, 18, { 0.24, 0.17, 0.11 })
        sw.name:SetJustifyH("CENTER")
        sw.meta = sw.left:CreateFontString(nil, "OVERLAY")
        sw.meta:SetPoint("TOP", sw.name, "BOTTOM", 0, -6)
        sw.meta:SetWidth((L1[3] - L1[1] - 50) * s)
        Font(sw.meta, 12, { 0.40, 0.32, 0.24 })
        sw.meta:SetJustifyH("CENTER")
        sw.preview = sw.left:CreateTexture(nil, "ARTWORK")
        sw.preview:SetSize(30, 30)
        sw.preview:SetPoint("TOP", sw.meta, "BOTTOM", 0, -10)
        sw.preview:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
        sw.preview:SetVertexColor(0.30, 0.22, 0.15)
        sw.charcoal = sw.right:CreateTexture(nil, "ARTWORK")
        sw.charcoal:SetTexture(ADDON .. "RubbingCharcoal.png")
        sw.count = sw.right:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        sw.count:SetPoint("BOTTOM", rub, "TOPLEFT", (R1[1] + R1[3]) / 2 * s, -(R1[4] - 14) * s)
        sw.count:SetTextColor(0.40, 0.22, 0.08)
        sw.count:SetShadowOffset(0, 0)
        sw.text = sw.right:CreateFontString(nil, "OVERLAY")
        sw.text:SetPoint("CENTER", sw.charcoal, "CENTER", 0, 0)
        sw.text:SetJustifyH("CENTER")
        sw.text:SetJustifyV("MIDDLE")
        sw.text:SetShadowOffset(0, 0)
        Font(sw.text, 15, { 0.90, 0.87, 0.80 })
    end
    -- (la feuille s'assombrit en se levant, contenu compris)
    local shadeF = CreateFrame("Frame", nil, sheet)
    shadeF:SetAllPoints(sheet)
    shadeF:SetFrameLevel(sheet:GetFrameLevel() + 4)
    local shadeT = shadeF:CreateTexture(nil, "OVERLAY")
    shadeT:SetAllPoints()
    shadeT:SetColorTexture(0.12, 0.08, 0.04, 1)
    rui.sheetShade = shadeT
    -- Au repos : invisible, sur la page de gauche (son modele 3D reste charge, pret a partir).
    function Lib.RubSheetIdle()
        if rui.revealed then rui.revealed:SetAlpha(1); rui.revealed = nil end
        sheet:ClearAllPoints()
        sheet:SetPoint("TOPLEFT", rub, "TOPLEFT", RB.left[1] * s, -RB.left[2] * s)
        sheet:SetSize((RB.left[3] - RB.left[1]) * s, (RB.left[4] - RB.left[2]) * s)
        sheet:SetAlpha(0)
        sw.left:Show(); sw.right:Hide()
        sw.left:SetAlpha(1)
        if sw.model then sw.model:SetAlpha(sw.baseA or 1) end
        if rui.flipper then rui.flipper.phase, rui.flipper.settle = nil, nil end
    end
    -- Ombre de la feuille soulevee sur la page qu'elle va couvrir (ou qu'elle quitte) : c'est ce
    -- qui montre qu'elle passe au-dessus du contenu, pas au travers.
    local shadow = flipLayer:CreateTexture(nil, "OVERLAY", nil, 5)
    shadow:SetTexture("Interface\\Buttons\\WHITE8X8")
    shadow:Hide()
    rui.flipShadow = shadow
    local function ShadowFade(side, a)
        -- (sombre contre le bord de la feuille, rien a l'autre bout)
        if shadow.SetGradient and CreateColor then
            local dark, clear = CreateColor(0, 0, 0, a), CreateColor(0, 0, 0, 0)
            if pcall(shadow.SetGradient, shadow, "HORIZONTAL", side == "right" and dark or clear, side == "right" and clear or dark) then return end
        end
        shadow:SetVertexColor(0, 0, 0, a * 0.5)
    end
    local fl = CreateFrame("Frame", nil, rub)
    fl:Hide()
    rui.flipper = fl
    Lib.RubSheetIdle()
    -- (carnet ferme en plein tour : la feuille se pose, plus rien n'est retenu)
    rub:HookScript("OnHide", function()
        fl:Hide(); Lib.RubSheetIdle(); if rui.flipShadow then rui.flipShadow:Hide() end
        rstate.holdLeft, rstate.holdRight = nil, nil
    end)
    local spineX = (RB.left[3] + RB.right[1]) / 2
    fl:SetScript("OnUpdate", function(self, el)
        self.t = self.t + (el or 0)
        -- (feuille posee, on attend que le nouveau modele 3D de la page soit a l'ecran : la
        -- feuille, qui montre deja ce monument, reste par-dessus jusque-la)
        if self.settle then
            if Lib.ModelReady(rui.model) or self.t > self.settle then
                self:Hide()
                Lib.RubSheetIdle()
                Lib.RubRefresh()
            end
            return
        end
        local k = math.min(1, self.t / 0.36)
        local first = k < 0.5
        local fromRight = (self.dir > 0) == first
        local pg = fromRight and RB.right or RB.left
        local f = first and (1 - k * 2) or ((k - 0.5) * 2)
        f = math.max(0.001, first and (f * f) or (1 - (1 - f) * (1 - f)))
        local pw, ph = (pg[3] - pg[1]) * s, (pg[4] - pg[2]) * s
        -- (contenu porte par la feuille : l'ancien cote qui se souleve, puis le nouveau qui se pose)
        local phase = first and "lift" or "land"
        if self.phase ~= phase then
            self.phase = phase
            if phase == "land" and rui.revealed then
                local rv = rui.revealed
                rui.revealed = nil
                if DWE.FadeInFrames then DWE.FadeInFrames({ rv }, 0.15) else rv:SetAlpha(1) end
            end
            local row = first and rstate.turnOld or rstate.turnNew
            sw.left:SetShown(not fromRight and row ~= nil)
            sw.right:SetShown(fromRight and row ~= nil)
            if row then
                if fromRight then RubDrawRight(row, sw) else RubDrawLeft(row, sw) end
                sw.baseA = row.entry and 1 or 0.45
            end
            -- (le papier se comprime avec la feuille, comme dans le livre : on la voit se lever)
            flip:ClearAllPoints()
            flip:SetAllPoints(sheet)
            flip:SetTexCoord(pg[1] / RB.tex, pg[3] / RB.tex, pg[2] / RB.tex, pg[4] / RB.tex)
        end
        local w = math.max(0.5, pw * f)
        sheet:ClearAllPoints()
        if fromRight then
            sheet:SetPoint("TOPLEFT", rub, "TOPLEFT", spineX * s, -pg[2] * s)
        else
            sheet:SetPoint("TOPRIGHT", rub, "TOPLEFT", spineX * s, -pg[2] * s)
        end
        sheet:SetSize(w, ph)
        sheet:SetAlpha(1)
        rui.sheetShade:SetAlpha(0.38 * (1 - f))
        -- (vue de biais, la feuille ne laisse plus lire ce qu'elle porte : son contenu s'efface
        -- quand elle se dresse et revient quand elle se couche)
        -- (en se posant, la feuille reste blanche, comme dans le livre : la nouvelle page apparait
        -- une fois posee. Un monument fantome qui se dessinait dessus, a la place exacte de
        -- l'ancien, donnait l'impression que la feuille passait au travers.)
        local ca = first and math.max(0, math.min(1, (f - 0.6) / 0.4)) or 0
        sw.left:SetAlpha(ca); sw.right:SetAlpha(ca)
        -- (le modele 3D de la feuille s'efface quand le bord de la feuille l'atteint : un rendu
        -- 3D ne se laisse pas toujours couper)
        if sw.model and not fromRight then
            local mc = (RB.left[1] + RB.left[3]) / 2 * s
            local half = 0.36 * 320 * s
            local x0 = spineX * s - w
            local covered = math.max(0, math.min(1, ((mc + half) - math.max(x0, mc - half)) / (2 * half)))
            local rdy = Lib.ModelReady(sw.model) and 1 or 0
            sw.model:SetAlpha(rdy * (sw.baseA or 1) * math.max(0, math.min(1, (covered - 0.8) / 0.2)))
        end
        local flip = sheet
        -- (ombre devant le bord libre de la feuille, d'autant plus large et sombre qu'elle est
        -- haute ; jamais au-dela du bord de la page)
        local lift = 1 - f
        local room = pw * (1 - f)
        local shW = math.min(room, (14 + 46 * lift) * s)
        shadow:ClearAllPoints()
        if shW > 1 and lift > 0.02 then
            if fromRight then
                shadow:SetPoint("TOPLEFT", flip, "TOPRIGHT", 0, 0)
                ShadowFade("right", 0.55 * lift)
            else
                shadow:SetPoint("TOPRIGHT", flip, "TOPLEFT", 0, 0)
                ShadowFade("left", 0.55 * lift)
            end
            shadow:SetSize(shW, ph)
            shadow:Show()
        else
            shadow:Hide()
        end
        -- (la feuille posee : la page qu'elle recouvrait montre enfin le nouveau monument)
        if k >= 1 then
            shadow:Hide()
            local wasLeft = rstate.holdLeft ~= nil
            rstate.holdLeft, rstate.holdRight = nil, nil
            RubRefresh()
            if wasLeft and not Lib.ModelReady(rui.model) then
                self.settle = self.t + 0.4
            else
                self:Hide()
                Lib.RubSheetIdle()
                RubRefresh()
            end
        end
    end)
    -- Marque-page (vert, celui du livre est rouge) : marque le monument affiche ; le carnet se
    -- rouvre a cette page.
    local rib = CreateFrame("Button", nil, rub)
    -- (comme celui du livre de Storytale : il sort du haut des pages, dans le pli, pose sur la
    -- page de gauche ; le ruban visible va de 13 a 39 pixels de son image de 55)
    rib:SetSize(55 * s, 96 * s)
    rib:SetPoint("TOPLEFT", rub, "TOPLEFT", (Lib.RUB_FOLD - 39) * s, -Lib.RUB_PAGE_TOP * s)
    rib:SetFrameLevel(rub:GetFrameLevel() + 8)
    -- Lueur doree comme celle du livre : douce quand la page est marquee, plus forte au survol.
    local glow = rib:CreateTexture(nil, "BACKGROUND")
    glow:SetTexture(ADDON .. "RibbonGlow.png")
    glow:SetBlendMode("ADD")
    glow:SetPoint("CENTER")
    glow:SetSize(55 * s * 1.9, 96 * s * 1.5)
    glow:SetAlpha(0)
    rib.glow = glow
    local rt = rib:CreateTexture(nil, "ARTWORK")
    rt:SetAllPoints()
    rt:SetTexture(ADDON .. "RibbonGreen.png")
    rib.tex = rt
    function rib.Glow(target)
        rib.glowTarget = target
        rib:SetScript("OnUpdate", function(self, el)
            if self.fadeK then return end -- (ruban en train de revenir : sa lueur suit son fondu)
            local a = self.glow:GetAlpha() or 0
            local t = self.glowTarget or 0
            a = a + (t - a) * math.min(1, (el or 0) * 10)
            if math.abs(t - a) < 0.02 then a = t; self:SetScript("OnUpdate", nil) end
            self.glow:SetAlpha(a)
        end)
    end
    -- Un clic deroule au-dessus du carnet ses reglages de lecture, comme le ruban du livre.
    rib:SetScript("OnClick", function() Lib.RubMenuToggle() end)
    rib:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L.RIBBON_TIP or "Reading options", 1, 0.82, 0)
        GameTooltip:Show()
        self.Glow(0.55)
    end)
    rib:SetScript("OnLeave", function() GameTooltip:Hide(); Lib.RubRibbon() end)
    rui.ribbon = rib
    local p = DialogueWheelE_RubbingsPos
    if type(p) == "table" and p[1] then
        rub:ClearAllPoints()
        rub:SetPoint("CENTER", UIParent, "CENTER", p[1], p[2] or 0)
    end
    if DWE.MakeResizeGrip then
        DWE.MakeResizeGrip(rub, {
            get = function() return rub:GetWidth() * rub:GetScale(), 0 end,
            set = function(w)
                DialogueWheelE_RubbingsScale = math.max(0.6, math.min(1.8, w / rub:GetWidth()))
                rub:SetScale(DialogueWheelE_RubbingsScale)
            end,
        })
    end
    rub:SetScale(math.max(0.6, math.min(1.8, tonumber(DialogueWheelE_RubbingsScale) or 1)))
end

-- Pli du carnet et haut de ses pages, en pixels de RubbingBook.png (mesures sur l'image).
Lib.RUB_FOLD, Lib.RUB_PAGE_TOP = 471, 38
-- Bouton du carnet (barre du bas, menu du ruban) : icone, nom, couleurs du livre de Storytale.
local function BarButton(parent, size)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(26)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(16, 16)
    b.icon:SetPoint("LEFT", b, "LEFT", 0, 0)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    b.text:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
    b.text:SetShadowColor(0, 0, 0, 1)
    b.text:SetShadowOffset(1, -1)
    return b
end
local function BarColor(b)
    if b.hover then b.text:SetTextColor(b.goodbye and 1 or 1, b.goodbye and 0.35 or 0.85, b.goodbye and 0.3 or 0.2)
    elseif b.goodbye then b.text:SetTextColor(0.75, 0.75, 0.75)
    else b.text:SetTextColor(0.95, 0.92, 0.85) end
end
-- Page precedente / suivante / Fermer, sous le carnet (comme sous le livre ouvert).
function Lib.RubBarRefresh(n)
    local bar = rui and rui.bar
    if not bar then return end
    local list = {}
    if rstate.index > 1 then
        list[#list + 1] = { "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Up", L.PREV_PAGE or "Previous Page", function() Lib.RubTurn(-1) end }
    end
    if rstate.index < (n or 0) then
        list[#list + 1] = { "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up", L.NEXT_PAGE or "Next Page", function() Lib.RubTurn(1) end }
    end
    list[#list + 1] = { "Interface\\Buttons\\UI-GroupLoot-Pass-Up", rawget(_G, "CLOSE") or L.BOOK_CLOSE or "Close",
        function() rub:Hide() end, true }
    local x = 0
    for i, it in ipairs(list) do
        local b = bar.buttons[i]
        if not b then
            b = BarButton(bar)
            b:EnableMouseWheel(true)
            b:SetScript("OnMouseWheel", function(_, delta) Lib.RubTurn(-delta) end)
            b:SetScript("OnEnter", function(self) self.hover = true; BarColor(self) end)
            b:SetScript("OnLeave", function(self) self.hover = nil; BarColor(self) end)
            b:SetScript("OnClick", function(self) if self.action then self.action() end end)
            bar.buttons[i] = b
        end
        b.icon:SetTexture(it[1])
        b.text:SetText(it[2])
        b.action, b.goodbye = it[3], it[4]
        BarColor(b)
        local w = (b.text:GetStringWidth() or 90) + 26
        b:SetWidth(w)
        b:ClearAllPoints()
        b:SetPoint("LEFT", bar, "LEFT", x, 0)
        b:Show()
        x = x + w + 28
    end
    for i = #list + 1, #bar.buttons do bar.buttons[i]:Hide() end
    bar:SetWidth(math.max(10, x - 28))
end
-- Menu du ruban : marquer la page, animation des pages. Il se deroule au-dessus du carnet,
-- chaque reglage apparaissant l'un apres l'autre, comme celui du livre.
local function RubMenuItems()
    local row = RubRows()[rstate.index]
    local list = {}
    if row then
        list[#list + 1] = { label = L.MENU_MARK or "Bookmark this page", icon = "Interface\\Icons\\INV_Misc_Note_02",
            on = DialogueWheelE_RubbingMark == row.key,
            click = function()
                DialogueWheelE_RubbingMark = (DialogueWheelE_RubbingMark ~= row.key) and row.key or nil
                Lib.RubRibbon()
            end }
    end
    list[#list + 1] = { label = L.MENU_TURN_FX or "Page animation", icon = "Interface\\Icons\\INV_Misc_Book_09",
        on = DialogueWheelE_BookTurnFX ~= false,
        click = function() DialogueWheelE_BookTurnFX = DialogueWheelE_BookTurnFX == false end }
    return list
end
local function MenuPaint(b)
    local it = b.item
    b.icon:SetTexture(it.icon)
    if b.icon.SetDesaturated then b.icon:SetDesaturated(not it.on) end
    b.text:SetText(it.label)
    if it.on then
        b.text:SetTextColor(b.hover and 1 or 0.95, b.hover and 0.85 or 0.92, b.hover and 0.2 or 0.85)
    else
        b.text:SetTextColor(0.6, 0.58, 0.55)
    end
    b.line:SetShown(it.on)
end
function Lib.RubMenuRefresh()
    local menu = rui and rui.menu
    if not menu then return 0 end
    local list = RubMenuItems()
    local x = 0
    for i, it in ipairs(list) do
        local b = menu.items[i]
        if not b then
            b = BarButton(menu)
            b.text:SetPoint("LEFT", b, "LEFT", 22, 0)
            b.icon:ClearAllPoints()
            b.icon:SetPoint("CENTER", b, "LEFT", 8, 0)
            b.line = b:CreateTexture(nil, "ARTWORK")
            b.line:SetColorTexture(0.85, 0.68, 0.30, 0.8)
            b.line:SetHeight(1)
            b.line:SetPoint("BOTTOMLEFT", b.text, "BOTTOMLEFT", 0, -3)
            b.line:SetPoint("BOTTOMRIGHT", b.text, "BOTTOMRIGHT", 0, -3)
            b:SetScript("OnEnter", function(self) self.hover = true; MenuPaint(self) end)
            b:SetScript("OnLeave", function(self) self.hover = nil; MenuPaint(self) end)
            b:SetScript("OnClick", function(self) self.item.click(); Lib.RubMenuRefresh() end)
            menu.items[i] = b
        end
        b.item = it
        MenuPaint(b)
        local w = (b.text:GetStringWidth() or 90) + 26
        b:SetWidth(w)
        b.x = x
        b:ClearAllPoints()
        b:SetPoint("LEFT", menu, "LEFT", x, 0)
        b:Show()
        x = x + w + 24
    end
    for i = #list + 1, #menu.items do menu.items[i]:Hide() end
    menu.count = #list
    menu:SetWidth(math.max(10, x - 24))
    return #list
end
-- Le menu du ruban s'ouvre vers la gauche depuis la croix : la recherche se raccourcit pour ne
-- pas passer dessous (« Marquer cette page » chevauchait la recherche, 29/11).
Lib.RUB_SEARCH_W = 220
function Lib.RubSearchFit()
    local search, menu = rui and rui.search, rui and rui.menu
    if not search then return end
    local w = Lib.RUB_SEARCH_W
    if menu and menu:IsShown() and not menu.closing then
        local sl = search.GetLeft and search:GetLeft()
        local cl = rui.close and rui.close.GetLeft and rui.close:GetLeft()
        local function Sc(f) return f.GetEffectiveScale and f:GetEffectiveScale() or 1 end
        local ms, ss = Sc(menu), Sc(search)
        if sl and cl then
            -- (bord gauche du menu, en coordonnees de la recherche ; 14 de marge)
            local menuLeft = (cl * Sc(rui.close) - 16 * ms - (menu:GetWidth() or 0) * ms) / ss
            w = math.max(90, math.min(w, menuLeft - 14 - sl))
        end
    end
    search:SetWidth(w)
end
function Lib.RubMenuToggle(close)
    local menu = rui.menu
    if not menu then
        menu = CreateFrame("Frame", nil, rub)
        menu:SetSize(10, 28)
        menu.items = {}
        menu:Hide()
        rui.menu = menu
        -- (au-dessus du carnet, entre la recherche et la croix)
        menu:SetPoint("BOTTOMRIGHT", rui.close, "BOTTOMLEFT", -16, 4)
        local STAGGER, FADE = 0.06, 0.18
        menu:SetScript("OnUpdate", function(self, el)
            if self.idle then return end
            self.t = (self.t or 0) + (el or 0) * (self.closing and -1.6 or 1)
            local done = true
            for i = 1, self.count or 0 do
                local b = self.items[i]
                local k = math.max(0, math.min(1, (self.t - (i - 1) * STAGGER * (self.closing and 0.4 or 1)) / FADE))
                local e = 1 - (1 - k) * (1 - k)
                b:SetAlpha(e)
                b:ClearAllPoints()
                b:SetPoint("LEFT", self, "LEFT", b.x or 0, 8 * (1 - e))
                if (self.closing and k > 0) or (not self.closing and k < 1) then done = false end
            end
            if done then
                if self.closing then self:Hide() end
                self.closing, self.idle = nil, true
            end
        end)
        rub:HookScript("OnHide", function() menu:Hide(); menu.closing = nil end)
        -- (menu ferme : la recherche reprend toute sa largeur)
        menu:HookScript("OnHide", function() Lib.RubSearchFit() end)
    end
    if close or (menu:IsShown() and not menu.closing) then
        if not menu:IsShown() then return end
        menu.closing, menu.idle = true, nil
        menu.t = math.max(menu.t or 0, 0.18 + (menu.count or 1) * 0.06 * 0.4)
        return
    end
    if Lib.RubMenuRefresh() == 0 then return end
    menu:SetFrameLevel(rub:GetFrameLevel() + 10)
    menu.closing, menu.t, menu.idle = nil, 0, nil
    for i = 1, menu.count do menu.items[i]:SetAlpha(0) end
    menu:Show()
    Lib.RubSearchFit()
end

-- Matiere d'une plaque d'apres son modele, quand elle n'a pas ete notee a la lecture.
Lib.PLATE_MAT = { [189534] = "Stone", [189536] = "Stone", [190635] = "Stone", [190929] = "Marble", [199349] = "Bronze",
    [199981] = "Bronze", [199983] = "Bronze", [199985] = "Silver", [199989] = "Stone", [200640] = "Troll",
    [201080] = "Stone", [203051] = "Bronze", [204142] = "Marble" }
-- Matiere d'un estampage, dans l'ordre : celle vue en jeu ; un support propre a Storytale (stele
-- elfique, trolle, Dalaran) ; celle que le jeu donne pour ce titre (base des ecrits) ; puis ce
-- que Storytale devine du titre ou du modele. (Les plaques du hall des Explorateurs sont en
-- bronze dans le jeu : la tablette ne servait qu'a defaut, vu le 28/11.)
local SPECIAL = { Elven = true, Troll = true, Dalaran = true }
local dbMat
function Lib.RubbingMaterial(row)
    local title = row.title or ""
    if row.entry and row.entry.m then return row.entry.m end
    local guess = DWE.STONE_TEXTS and DWE.STONE_TEXTS[title]
    if guess and SPECIAL[guess] then return guess end
    if not dbMat then
        dbMat = {}
        local R = rawget(_G, "StorytaleReadables")
        for _, b in pairs(type(R) == "table" and R.books or {}) do
            if type(b) == "table" and b.t and b.m and not dbMat[b.t] then dbMat[b.t] = b.m end
        end
    end
    if dbMat[title] and DWE.PLATES[dbMat[title]] then return dbMat[title] end
    return guess or (title:find("Troll Legend", 1, true) and "Troll")
        or Lib.PLATE_MAT[Lib.ModelFor(row, "lectern") or 0] or "Stone"
end
function Lib.PreviewRubbing()
    local row = RubRows()[rstate.index]
    if not (row and DWE.OpenLibraryBook) then return end
    local pages = Lib.Pages(row)
    if #pages == 0 then return end
    local mat = Lib.RubbingMaterial(row)
    local libBack = room and room:IsShown()
    -- (le texte en paragraphes, comme sur la plaque en jeu : repris de la base quand le jeu les a
    -- perdus ; centre comme une epitaphe s'il est signe, sinon comme un texte de musee)
    local plain = DWE.PlainItemText and DWE.PlainItemText(table.concat(pages, "\n\n")) or table.concat(pages, "\n\n")
    if DWE.PlateParagraphs then plain = DWE.PlateParagraphs(plain) end
    local laid = plain
    local centered = true
    if DWE.PlateSplit then
        local _, sig = DWE.PlateSplit(row.title, plain)
        centered = sig ~= nil
    end
    if DWE.OpenLibraryBook(row.title, { laid }, mat, centered) then
        rstate.reopen = true
        state.reopen = libBack or nil
        rub:Hide()
        if libBack then room:Hide() end
    end
end
function Lib.OpenRubbings(keepPage)
    if not Lib.Enabled() then return end
    RubBuild()
    rub:SetAlpha(1)
    Lib.RubContentAlpha(1)
    rub:Show()
    rub:Raise()
    -- (s'ouvre a la page marquee, sinon au debut ; retour d'un apercu : la meme page)
    if not keepPage then
        rstate.index = 1
        if DialogueWheelE_RubbingMark then
            for i, r in ipairs(RubRows()) do if r.key == DialogueWheelE_RubbingMark then rstate.index = i end end
        end
    end
    RubRefresh()
    Lib.RubRibbon()
end
function Lib.ToggleRubbings()
    if not Lib.Enabled() then if rub then rub:Hide() end return end
    RubBuild()
    if rub:IsShown() then rub:Hide() else Lib.OpenRubbings() end
end

----------------------------------------------------------------------------- Manette
-- Bibliotheque : la croix passe d'un livre a l'autre (gauche / droite) et d'une rangee a
-- l'autre (haut / bas) ; le livre vise se souleve et brille comme au survol, avec sa bulle.
-- A pose le livre sur le pupitre, puis A l'ouvre (comme les deux clics a la souris) ; la croix
-- gauche depuis le premier livre revient au pupitre. LB / RB : vue d'etageres precedente /
-- suivante ; LT / RT : filtre ; X : tri ; Y : carnet d'estampages ; B : fermer.
-- Carnet : la croix (ou LB / RB) tourne les pages, A montre la plaque, Y le menu du ruban, B ferme.
-- (Seulement en mode manette ; tout le reste de la manette va au jeu.)
local pad = CreateFrame("Frame", "StorytaleLibraryPad", UIParent)
pad:SetFrameStrata("FULLSCREEN_DIALOG")
pad:SetFrameLevel(200)
pad:SetSize(1, 1)
pad:SetPoint("TOPLEFT")
pad:Hide()
Lib.pad = pad
local padState = { focus = nil } -- index du dos de livre vise, ou "cover" (le pupitre)
Lib.padState = padState
local function Propagate(on)
    if pad.SetPropagateGamePadInput and not (InCombatLockdown and InCombatLockdown()) then
        pcall(pad.SetPropagateGamePadInput, pad, on)
    end
end
local function Visible(f) return f and f:IsShown() and (not f.IsVisible or f:IsVisible()) end
local function PadOn() return DWE.GamePadOn and DWE.GamePadOn() or false end

-- Dos de livres visibles, dans l'ordre des etageres (rangee apres rangee, de gauche a droite).
local function Spines()
    local list = {}
    if not ui then return list end
    for i, b in ipairs(ui.spines or {}) do
        if b:IsShown() and b.row and not b.row.locked then list[#list + 1] = i end
    end
    return list
end
local function FocusTarget(f)
    if f == "cover" then return ui and ui.cover end
    return f and ui and ui.spines[f]
end
local function Hover(f, on)
    local t = FocusTarget(f)
    if not (t and t:IsShown()) then return end
    local fn = t:GetScript(on and "OnEnter" or "OnLeave")
    if fn then pcall(fn, t) end
end
local function SetFocus(f)
    if padState.focus ~= nil then Hover(padState.focus, false) end
    padState.focus = f
    if f ~= nil then Hover(f, true) end
end
Lib.PadSetFocus = SetFocus
-- Le pupitre ne sert qu'en piece complete, quand un livre y est pose.
local function CoverOn() return Lib.Style() == "room" and ui and ui.cover and ui.cover:IsShown() and state.key ~= nil end
-- Apres un rafraichissement : le livre vise existe-t-il encore ? sinon le premier de la vue.
local function Refocus(prefer)
    local list = Spines()
    local f = prefer
    if f == nil then f = padState.focus end
    if f == "cover" and not CoverOn() then f = nil end
    if type(f) == "number" then
        local ok = false
        for _, i in ipairs(list) do if i == f then ok = true end end
        if not ok then f = nil end
    end
    if f == nil then f = list[1] or (CoverOn() and "cover" or nil) end
    padState.focus = nil
    SetFocus(f)
end
Lib.PadRefocus = Refocus

local function Step(d)
    local list = Spines()
    local f = padState.focus
    if f == "cover" then
        if d > 0 and list[1] then SetFocus(list[1]) end
        return
    end
    local at
    for k, i in ipairs(list) do if i == f then at = k end end
    if not at then return Refocus() end
    if d < 0 and at == 1 then
        if CoverOn() then SetFocus("cover") end
        return
    end
    local to = list[math.max(1, math.min(#list, at + d))]
    if to ~= f then SetFocus(to) end
end
-- Rangee du dessus / du dessous : le livre le plus proche en largeur.
local function Row(d)
    local list = Spines()
    local f = padState.focus
    if type(f) ~= "number" then
        if d > 0 and list[1] then SetFocus(list[1]) end
        return
    end
    local cur = ui.spines[f]
    local slot = cur.slot or 1
    local cx = (cur.x or 0) + (cur:GetWidth() or 0) / 2
    -- (la rangee la plus proche dans ce sens qui a des livres)
    local best, bestSlot
    for _, i in ipairs(list) do
        local b = ui.spines[i]
        local s = b.slot or 1
        if (d > 0 and s > slot) or (d < 0 and s < slot) then
            if not bestSlot or math.abs(s - slot) < math.abs(bestSlot - slot) then bestSlot = s end
        end
    end
    if not bestSlot then return end
    local bestDx
    for _, i in ipairs(list) do
        local b = ui.spines[i]
        if b.slot == bestSlot then
            local dx = math.abs((b.x or 0) + (b:GetWidth() or 0) / 2 - cx)
            if not bestDx or dx < bestDx then best, bestDx = i, dx end
        end
    end
    if best then SetFocus(best) end
end
local function Click(b)
    local fn = b and b:GetScript("OnClick")
    if fn then fn(b, "LeftButton") end
end

local function RoomButton(button)
    if reader and reader:IsShown() then
        if button == "PADDLEFT" or button == "PADLSHOULDER" then Click(ui.prev) return true end
        if button == "PADDRIGHT" or button == "PADRSHOULDER" then Click(ui.next) return true end
        if button == "PAD2" then Click(ui.back) return true end
        return button == "PAD1"
    end
    if button == "PADDLEFT" then Step(-1) return true end
    if button == "PADDRIGHT" then Step(1) return true end
    if button == "PADDUP" then Row(-1) return true end
    if button == "PADDDOWN" then Row(1) return true end
    if button == "PAD1" then
        local f = padState.focus
        if f == "cover" then
            Hover("cover", false)
            padState.focus = nil
            if state.key then Lib.Read(state.key) end
        elseif type(f) == "number" then
            local b = ui.spines[f]
            Hover(f, false)
            padState.focus = nil
            local simple = Lib.Style() == "simple"
            Click(b)
            -- (pose sur le pupitre : A suivant l'ouvre)
            if not simple and room:IsShown() then Refocus("cover") end
        else
            Refocus()
        end
        return true
    end
    if button == "PADLSHOULDER" or button == "PADRSHOULDER" then
        local d = button == "PADLSHOULDER" and -1 or 1
        local before, prev = state.shelf, padState.focus
        Hover(prev, false)
        padState.focus = nil
        state.shelf = math.max(1, state.shelf + d)
        Refresh()
        -- (autre vue : son premier livre ; deja au bout : on garde le livre vise)
        if state.shelf ~= before then prev = nil end
        Refocus(prev)
        return true
    end
    if button == "PADLTRIGGER" or button == "PADRTRIGGER" then
        local fl = ui.filters or {}
        local at = 1
        for k, b in ipairs(fl) do if b.id == state.filter then at = k end end
        local to = fl[(at - 1 + (button == "PADLTRIGGER" and -1 or 1)) % math.max(1, #fl) + 1]
        if to then
            Hover(padState.focus, false)
            padState.focus = nil
            state.filter, state.shelf = to.id, 1
            Refresh()
            Refocus()
        end
        return true
    end
    if button == "PAD3" then
        Hover(padState.focus, false)
        padState.focus = nil
        Click(ui.sort)
        Refocus()
        return true
    end
    if button == "PAD4" then
        Hover(padState.focus, false)
        if Lib.ToggleRubbings then Lib.ToggleRubbings() end
        return true
    end
    if button == "PAD2" then
        SetFocus(nil)
        room:Hide()
        return true
    end
    return false
end

-- Menu du ruban du carnet : la croix choisit (surligne comme au survol), A active, B ou Y ferme.
local function RubMenuOpen()
    local m = rui and rui.menu
    return m and m:IsShown() and not m.closing and (m.count or 0) > 0
end
local function RubMenuPaint()
    local m = rui.menu
    for i = 1, m.count or 0 do
        local b = m.items[i]
        local on = i == m.padIdx
        if b.hover ~= on then
            b.hover = on or nil
            local fn = b:GetScript(on and "OnEnter" or "OnLeave")
            if fn then pcall(fn, b) end
        end
    end
end
local function RubButton(button)
    if RubMenuOpen() then
        local m = rui.menu
        if button == "PADDLEFT" or button == "PADDUP" or button == "PADDRIGHT" or button == "PADDDOWN" then
            local d = (button == "PADDLEFT" or button == "PADDUP") and -1 or 1
            m.padIdx = ((m.padIdx or 1) - 1 + d) % m.count + 1
            RubMenuPaint()
            return true
        end
        if button == "PAD1" then
            Click(m.items[m.padIdx or 1])
            RubMenuPaint()
            return true
        end
        if button == "PAD2" or button == "PAD4" then
            m.padIdx = nil
            RubMenuPaint()
            Lib.RubMenuToggle(true)
            return true
        end
        return true
    end
    if button == "PADDLEFT" or button == "PADLSHOULDER" then Lib.RubTurn(-1) return true end
    if button == "PADDRIGHT" or button == "PADRSHOULDER" then Lib.RubTurn(1) return true end
    if button == "PAD1" then Lib.PreviewRubbing() return true end
    if button == "PAD4" then
        Lib.RubMenuToggle()
        if RubMenuOpen() then rui.menu.padIdx = 1; RubMenuPaint() end
        return true
    end
    if button == "PAD2" then
        rub:Hide()
        if Visible(room) then Refocus() end
        return true
    end
    return button == "PADDUP" or button == "PADDDOWN"
end

function Lib.PadButton(button)
    if not PadOn() then return false end
    -- (un livre de Storytale ouvert par-dessus : la manette est a lui ; bookMode seul reste vrai
    -- apres un livre du jeu, jusqu'a la conversation suivante)
    if DWE.bookMode and DWE.textBox and DWE.textBox:IsShown() then return false end
    -- Petite fenetre de choix par-dessus : elle prend la manette elle-meme.
    if Visible(DWE.askFrame) then return false end
    -- Options de Storytale par-dessus : on leur passe le bouton directement (leurs raccourcis
    -- ne recevaient rien tant que la bibliotheque ecoutait la manette, 29/11) ; B les ferme, un
    -- second B ferme la bibliotheque.
    local share = DWE.PAD_PLAYER_KEYS and DWE.PAD_PLAYER_KEYS[button]
    -- (Share pendant que Spoken lit : il reste au lecteur de Spoken, comme ailleurs)
    if share and DWE.PadPlayerActive and DWE.PadPlayerActive() then return false end
    local ow = rawget(_G, "StorytaleOptionsWindow")
    if Visible(ow) then
        -- Share ferme les options comme il les ouvre (son raccourci ne passait plus).
        if share then
            if DWE.ToggleOptionsWindow then DWE.ToggleOptionsWindow() end
        elseif ow.Pad then
            ow.Pad(button)
        end
        return true
    end
    -- Menus du jeu ouverts (menu principal, options du jeu) : B les ferme d'abord, un par un ; les
    -- autres boutons leur restent. Ensuite seulement, B ferme la bibliotheque.
    for _, name in ipairs({ "SettingsPanel", "InterfaceOptionsFrame", "VideoOptionsFrame", "GameMenuFrame" }) do
        local w = rawget(_G, name)
        if Visible(w) then
            if button == "PAD2" and not (InCombatLockdown and InCombatLockdown()) then
                if HideUIPanel then pcall(HideUIPanel, w) end
                if w:IsShown() then pcall(w.Hide, w) end
                return true
            end
            return false
        end
    end
    -- Share ferme la bibliotheque (et le carnet), comme B / Rond et comme pour les options.
    if share and (Visible(rub) or Visible(room)) then
        if Visible(rub) then rub:Hide() end
        if Visible(room) then
            SetFocus(nil)
            room:Hide()
        end
        return true
    end
    if Visible(rub) then return RubButton(button) end
    if Visible(room) then return RoomButton(button) end
    return false
end
if pad.EnableGamePadButton then
    pad:EnableGamePadButton(true)
    pad:SetScript("OnGamePadButtonDown", function(self, button)
        DWE.padUsed, DWE.padUsedAt = true, GetTime and GetTime() or 0
        -- (premiere fois a la manette dans la bibliotheque : ses boutons, une seule fois)
        Lib.PadTipCheck(true)
        local mine = Lib.PadButton(button) and true or false
        Propagate(not mine)
    end)
    -- (relache : la manette revient au jeu, pour le stick droit et la camera)
    pad:SetScript("OnGamePadButtonUp", function() Propagate(true) end)
end

-- Aide des boutons (une fois par session) : celle du carnet s'il est ouvert, sinon celle de la
-- bibliotheque.
function Lib.PadTipCheck(used)
    if not (used or (DWE.PadInUse and DWE.PadInUse())) or not (DWE.PadTipSeen and DWE.ShowPadTip) then return end
    local kind = (rub and rub:IsShown()) and "rubbings" or ((room and room:IsShown()) and "library" or nil)
    if kind and not DWE.PadTipSeen(kind) then DWE.ShowPadTip(kind) end
end
-- Le cadre n'ecoute que bibliotheque ou carnet ouvert, en mode manette, hors combat.
local hooked = {}
function Lib.PadSync()
    for _, f in ipairs({ room, rub }) do
        if f and not hooked[f] then
            hooked[f] = true
            f:HookScript("OnShow", function() Lib.PadSync() end)
            f:HookScript("OnHide", function() Lib.PadSync() end)
        end
    end
    local want = PadOn() and not (InCombatLockdown and InCombatLockdown()) and not Lib.warmShow
        and ((room and room:IsShown()) or (rub and rub:IsShown())) and true or false
    if want and not pad:IsShown() then
        pad:Show()
        Propagate(true)
        if room and room:IsShown() and not (rub and rub:IsShown()) then Refocus() end
    elseif not want and pad:IsShown() then
        if padState.focus ~= nil then SetFocus(nil) end
        Propagate(true)
        pad:Hide()
    elseif want and room and room:IsShown() and padState.focus == nil and not (rub and rub:IsShown()) then
        Refocus()
    end
    if want then Lib.PadTipCheck() end
end
pad:RegisterEvent("PLAYER_REGEN_DISABLED")
pad:RegisterEvent("PLAYER_REGEN_ENABLED")
pad:SetScript("OnEvent", function(self, event)
    if event == "PLAYER_REGEN_DISABLED" then
        if padState.focus ~= nil then SetFocus(nil) end
        self:Hide()
    else
        Lib.PadSync()
    end
end)
do
    local open, openRub = Lib.Open, Lib.OpenRubbings
    function Lib.Open(...)
        local r = open(...)
        pcall(Lib.PadSync)
        return r
    end
    function Lib.OpenRubbings(...)
        local r = openRub(...)
        pcall(Lib.PadSync)
        return r
    end
end
