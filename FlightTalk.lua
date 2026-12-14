-- Storytale : le maitre de vol en conversation (Nearyn 14/12, mode par defaut).
-- Au lieu de la carte, le maitre de vol repond dans la bulle et la roue propose les regions,
-- puis leurs destinations ; « Montrez-moi la carte » rend la carte (celle d'OpenMap Flightmap si
-- installe, avec la liste de Storytale si elle est activee). La carte du jeu reste ouverte, mais
-- invisible et traversable, tant que la roue est la : c'est elle qui tient la session de vol.
local DWE = DWE
if not DWE then return end

-- Active par defaut ; case « Maitre de vol en conversation » dans les options (Commandes).
function DWE.FlightTalkEnabled() return DialogueWheelE_FlightTalkOff ~= true end

-- Etat de la conversation en cours (nil hors carte de vol) :
-- region = region choisie (nil : liste des regions), map = carte demandee, leaving = depart.
DWE.flightTalk = nil
function DWE.FlightTalkOn() return DWE.flightTalk ~= nil and not DWE.flightTalk.map end

local DIRECT_MAX = 6 -- jusqu'a ce nombre de destinations, pas de regions : les destinations tout de suite
local ICON_FLY = "Interface\\GossipFrame\\TaxiGossipIcon"
local ICON_REGION = "Interface\\Icons\\INV_Misc_Map_01"
local ICON_MAP = "Interface\\Icons\\INV_Misc_Map02"
local ICON_BACK = "Interface\\GossipFrame\\GossipGossipIcon"

local function L() return DWE.L or {} end
local function Pick(t, seed)
    if type(t) ~= "table" then return t end
    if #t == 0 then return nil end
    return t[(seed % #t) + 1]
end

-- Capitales : leur propre carte dans le jeu, mais elles font partie de leur zone (Hurlevent dans
-- la foret d'Elwynn, Forgefer dans Dun Morogh ; Nearyn 14/12). Carte de la ville -> carte de la zone.
local CITY_ZONE = {
    [1453] = 1429, [1455] = 1426, [1457] = 1438, -- Hurlevent, Forgefer, Darnassus
    [1454] = 1411, [1456] = 1412, [1458] = 1420, -- Orgrimmar, Les Pitons-du-Tonnerre, Fossoyeuse
    [1954] = 1941, [1947] = 1943, [1955] = 1952, -- Lune-d'argent, L'Exodar, Shattrath
}
DWE.FLIGHT_CITY_ZONE = CITY_ZONE
-- Region d'une destination : la zone de la carte du jeu sous son point, sinon la fin de son nom
-- (« Refuge Pointe, Arathi »), sinon « Ailleurs ».
local function RegionOf(slot, name)
    local cm = rawget(_G, "C_Map")
    local cont = DWE.FlightContinentMap and DWE.FlightContinentMap()
    if cont and cm and cm.GetMapInfoAtPosition and TaxiNodePosition then
        local okP, x, y = pcall(TaxiNodePosition, slot)
        if okP and x and y then
            local okI, info = pcall(cm.GetMapInfoAtPosition, cont, x, y)
            if okI and type(info) == "table" and type(info.name) == "string" and info.name ~= ""
                and info.mapID ~= cont then
                local zone = CITY_ZONE[info.mapID]
                if zone and cm.GetMapInfo then
                    local okZ, zi = pcall(cm.GetMapInfo, zone)
                    if okZ and type(zi) == "table" and type(zi.name) == "string" and zi.name ~= "" then return zi.name end
                end
                return info.name
            end
        end
    end
    local tail = type(name) == "string" and name:match(",%s*(.-)%s*$")
    if tail and tail ~= "" then return tail end
    return L().FT_ELSEWHERE or "Elsewhere"
end

-- Destinations atteignables, avec region, distance et prix ; regions triees par la destination la
-- plus proche, destinations par distance.
function DWE.FlightTalkData()
    local dests, byRegion, regions = {}, {}, {}
    local n = (NumTaxiNodes and NumTaxiNodes()) or 0
    for i = 1, n do
        local okT, t = pcall(TaxiNodeGetType, i)
        if okT and t == "REACHABLE" then
            local okN, name = pcall(TaxiNodeName, i)
            name = okN and type(name) == "string" and name or "?"
            local okC, cost = pcall(TaxiNodeCost, i)
            local yd = DWE.FlightRouteYd and select(1, DWE.FlightRouteYd(i)) or nil
            local d = { slot = i, name = name, short = name:match("^[^,]+") or name, cost = okC and tonumber(cost) or 0,
                yd = yd, region = RegionOf(i, name) }
            dests[#dests + 1] = d
        end
    end
    local function Near(a, b)
        if a.yd and b.yd and a.yd ~= b.yd then return a.yd < b.yd end
        if (a.yd ~= nil) ~= (b.yd ~= nil) then return a.yd ~= nil end
        return a.name < b.name
    end
    table.sort(dests, Near)
    for _, d in ipairs(dests) do
        local r = byRegion[d.region]
        if not r then
            r = { name = d.region, dests = {} }
            byRegion[d.region] = r
            regions[#regions + 1] = r -- (dans l'ordre de la plus proche destination)
        end
        r.dests[#r.dests + 1] = d
    end
    return dests, regions
end

local function Money(cost)
    if DWE.FlightMoney then return DWE.FlightMoney(cost) end
    return tostring(cost)
end
-- Prix en toutes lettres pour la bulle (les icones ne s'ecrivent pas lettre a lettre).
local function MoneyWords(cost)
    local f = rawget(_G, "GetCoinText")
    if f then
        local ok, s = pcall(f, cost, " ")
        if ok and type(s) == "string" and s ~= "" then return s end
    end
    local g, s, c = math.floor(cost / 10000), math.floor(cost / 100) % 100, cost % 100
    local parts = {}
    if g > 0 then parts[#parts + 1] = g .. " " .. (rawget(_G, "GOLD") or "Gold") end
    if s > 0 then parts[#parts + 1] = s .. " " .. (rawget(_G, "SILVER") or "Silver") end
    if c > 0 or #parts == 0 then parts[#parts + 1] = c .. " " .. (rawget(_G, "COPPER") or "Copper") end
    return table.concat(parts, " ")
end

-- La replique du maitre de vol, selon l'etape.
function DWE.FlightTalkLine()
    local st = DWE.flightTalk
    if not st then return "" end
    return st.line or ""
end

local function Rebuild()
    if DWE.FlightTalkRebuild then DWE.FlightTalkRebuild() end
end

-- Choix de la roue (appele par Storytale a l'ouverture et a chaque etape).
function DWE.BuildFlightOptions(AddOption)
    local st = DWE.flightTalk
    if not st then return end
    if st.leaving then return end -- (depart en cours : plus de choix, la bulle parle)
    local dests, regions = DWE.FlightTalkData()
    local money = (GetMoney and GetMoney()) or math.huge
    local function AddDest(d, withRegion)
        local label = (withRegion and d.region ~= d.short) and (d.short .. " (" .. d.region .. ")") or d.short
        if (d.cost or 0) > 0 then label = label .. "   " .. Money(d.cost) end
        AddOption({
            icon = ICON_FLY, rawLabel = label, disabled = (d.cost or 0) > money, flightSlot = d.slot,
            action = function() DWE.FlightTalkGo(d) end,
        })
    end
    if st.region then
        local r
        for _, x in ipairs(regions) do if x.name == st.region then r = x end end
        for _, d in ipairs(r and r.dests or {}) do AddDest(d, false) end
        AddOption({ icon = ICON_BACK, rawLabel = rawget(_G, "BACK") or "Back", flightBack = true, action = function()
            st.region = nil
            st.line = st.greet
            Rebuild()
        end })
    elseif #dests <= DIRECT_MAX or #regions <= 1 then
        for _, d in ipairs(dests) do AddDest(d, #regions > 1) end
    else
        for _, r in ipairs(regions) do
            if #r.dests == 1 then
                AddDest(r.dests[1], true)
            else
                local name = r.name
                AddOption({ icon = ICON_REGION, rawLabel = name .. "  (" .. #r.dests .. ")", flightRegion = name, action = function()
                    st.region = name
                    st.line = string.format(L().FT_REGION or "%s, then. Where exactly?", name)
                    Rebuild()
                end })
            end
        end
    end
    AddOption({ icon = ICON_MAP, rawLabel = L().FT_MAP or "Show me the map", flightMap = true, action = function()
        DWE.FlightTalkShowMap()
    end })
end

-- Depart : le maitre de vol le dit, puis on s'envole (le temps de lire la replique).
DWE.FLIGHT_TALK_GO_DELAY = 1.8
function DWE.FlightTalkGo(d)
    local st = DWE.flightTalk
    if not (st and d and d.slot) then return end
    st.leaving = d.slot
    local price = (d.cost or 0) > 0 and MoneyWords(d.cost) or nil
    st.line = price and string.format(L().FT_GO or "To %s it is. That'll be %s. Hold on tight!", d.short, price)
        or string.format(L().FT_GO_FREE or "To %s it is. Hold on tight!", d.short)
    Rebuild()
    local function Fly()
        local now = DWE.flightTalk
        if not (now and now.leaving == d.slot) then return end
        if TakeTaxiNode then pcall(TakeTaxiNode, d.slot) end
    end
    if C_Timer and C_Timer.After then C_Timer.After(DWE.FLIGHT_TALK_GO_DELAY, Fly) else Fly() end
end

-- « Montrez-moi la carte » : la roue s'en va, la carte (et la liste de Storytale si activee) revient.
function DWE.FlightTalkShowMap()
    local st = DWE.flightTalk
    if not st then return end
    st.map = true
    if DWE.DisableKeys then DWE.DisableKeys() end
    if DWE.RefreshHiddenFrames then pcall(DWE.RefreshHiddenFrames) end
    if DWE.FlightKeysOpen then pcall(DWE.FlightKeysOpen) end
end

-- La carte qui s'ouvre sera-t-elle prise en conversation ? (la liste de Storytale ne s'ouvre pas
-- alors ; l'ordre des deux evenements n'est pas garanti)
function DWE.FlightTalkWanted()
    local st = DWE.flightTalk
    if st and st.map then return false end
    if not DWE.FlightTalkEnabled() or (InCombatLockdown and InCombatLockdown()) then return false end
    return #(DWE.FlightTalkData()) > 0
end
-- Ouverture de la carte de vol : vrai si Storytale la prend en conversation.
function DWE.FlightTalkStart()
    DWE.flightTalk = nil
    if not DWE.FlightTalkEnabled() or (InCombatLockdown and InCombatLockdown()) then return false end
    local dests = DWE.FlightTalkData()
    if #dests == 0 then return false end -- (aucune destination connue : la carte du jeu)
    local seed = math.floor((GetTime and GetTime() or 0) * 10)
    local greet = Pick(L().FT_GREET, seed) or "Where are you headed, friend?"
    DWE.flightTalk = { line = greet, greet = greet }
    return true
end
-- Fermeture de la carte de vol : vrai si la conversation etait la notre.
function DWE.FlightTalkEnd()
    local st = DWE.flightTalk
    DWE.flightTalk = nil
    return st ~= nil and not st.map
end
