-- Camera de conversation : PNJ plus haut ou plus bas que le joueur.
-- Le jeu ne donne aux addons ni l'altitude du joueur (toujours 0) ni la position des PNJ. L'addon
-- Storytale Data donne l'altitude des PNJ qui parlent et des points au sol connus (trajets de
-- patrouille, creatures qui se deplacent) ; le sol mesure vient de Storytale Heights. Le sol du
-- joueur est estime d'apres sa position (lue, elle) ; l'ecart avec le PNJ fait reculer la camera.
-- Sans ces deux addons, rien ne change.
local DWE = DWE
if not DWE then return end

DWE.heightMode = DWE.heightMode or "zoom" -- "zoom" (recul), "fov" (champ de vision), "off"
DWE.heightDebug = DWE.heightDebug == true -- (/storytale hauteur : le calcul est ecrit dans la discussion)
local MIN_DIFF, MAX_DIFF = 1.0, 6.0 -- en dessous : rien ; au-dessus : sans doute un autre etage
local ZOOM_PER_M, ZOOM_MAX = 1.5, 6
local FOV_PER_M, FOV_MAX = 8, 90

local parsed = {} -- [map][cle] = { x, y, z, x, y, z, ... }
local function Cell(map, key)
    local hd = StorytaleHeightsData
    if not (hd and hd.g[map]) then return nil end
    parsed[map] = parsed[map] or {}
    local c = parsed[map][key]
    if c == nil then
        c = {}
        local s = hd.g[map][key]
        if s then
            for x, y, z in s:gmatch("(-?%d+) (-?%d+) (-?%d+)") do
                c[#c + 1] = tonumber(x); c[#c + 1] = tonumber(y); c[#c + 1] = tonumber(z) / 5
            end
        end
        parsed[map][key] = c
    end
    return c
end
-- Niveaux du sol a une position (geometrie du jeu, addon Storytale Heights) : liste d'altitudes.
local geoCache = {}
-- Bloc de g.block x g.block cases : cases separees par ",", niveaux codes en ecart avec le
-- precedent (un caractere de l'alphabet g.a), ou "~" + deux caracteres pour une valeur entiere.
local function GeoBlock(map, key)
    local g = StorytaleHeightsGeo and StorytaleHeightsGeo[map]
    local s = g and g.b[key]
    if not s then return nil end
    geoCache[map] = geoCache[map] or {}
    local c = geoCache[map][key]
    if c then return c end
    if not g.idx then
        g.idx = {}
        for k = 1, #g.a do g.idx[g.a:byte(k)] = k - 1 end
    end
    local N = #g.a
    local H = math.floor(N / 2)
    c = {}
    local i, prev, pos = 1, nil, 1
    local len = #s
    while pos <= len + 1 do
        local t
        local first
        while pos <= len do
            local b = s:byte(pos)
            if b == 44 then break end -- ","
            local v
            if b == 126 then -- "~"
                v = g.idx[s:byte(pos + 1)] * N + g.idx[s:byte(pos + 2)] - math.floor(N * N / 2) + (g.o or 0)
                pos = pos + 3
            else
                v = prev + g.idx[b] - H
                pos = pos + 1
            end
            prev = v
            t = t or {}
            t[#t + 1] = v * g.q
            first = first or v
        end
        if t then c[i] = t; prev = first end
        i = i + 1
        pos = pos + 1
    end
    geoCache[map][key] = c
    return c
end
function DWE.GeoLevels(map, x, y)
    local g = StorytaleHeightsGeo and StorytaleHeightsGeo[map]
    if not g then return nil end
    local function At(cx, cy)
        local bx, by = math.floor(cx / g.block), math.floor(cy / g.block)
        local blk = GeoBlock(map, (bx + 5000) * 10000 + (by + 5000))
        return blk and blk[(cx - bx * g.block) * g.block + (cy - by * g.block) + 1]
    end
    local cx, cy = math.floor(x / g.cell), math.floor(y / g.cell)
    local l = At(cx, cy)
    if l then return l end
    -- (case vide, au bord d'un mur : les cases voisines)
    local all = {}
    for dx = -1, 1 do for dy = -1, 1 do
        local n = At(cx + dx, cy + dy)
        if n then for _, z in ipairs(n) do all[#all + 1] = z end end
    end end
    return #all > 0 and all or nil
end
local function NpcId()
    local g = UnitGUID and UnitGUID("npc")
    if type(g) ~= "string" then return nil end
    local kind, _, _, _, _, id = strsplit("-", g)
    if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
    return tonumber(id)
end
-- Ecart d'altitude PNJ - sol du joueur (metres du jeu), ou nil si inconnu ; et une raison.
function DWE.NPCHeightDiff()
    local hd = StorytaleHeightsData
    if not hd then return nil, "pas de table" end
    local id = NpcId()
    if not id then return nil, "pas un PNJ" end
    local ok, px, py, _, map = pcall(UnitPosition, "player")
    if not (ok and type(px) == "number" and map) then return nil, "position illisible" end
    local s = hd.n[id]
    if not s then return nil, "PNJ " .. id .. " absent de la table" end
    local nz, nd, nx, ny
    for m, x, y, z in s:gmatch("(%d+) (-?%d+) (-?%d+) (-?%d+)") do
        if tonumber(m) == map then
            local d = math.sqrt((x - px) ^ 2 + (y - py) ^ 2)
            if not nd or d < nd then nd, nz, nx, ny = d, tonumber(z) / 5, tonumber(x), tonumber(y) end
        end
    end
    if not nz or nd > 12 then return nil, "PNJ " .. id .. " loin de sa place connue" end
    -- Sol releve dans la geometrie du jeu (si la zone est couverte) : niveaux de la case du joueur ;
    -- on garde celui le plus proche du PNJ (en cas de doute, la camera ne bouge pas).
    local lv = DWE.GeoLevels and DWE.GeoLevels(map, px, py)
    if lv and #lv > 0 then
        local best
        for _, z in ipairs(lv) do
            if not best or math.abs(z - nz) < math.abs(best - nz) then best = z end
        end
        local diff = nz - best
        if math.abs(diff) > MAX_DIFF then return nil, string.format("geo : ecart %.1f, sans doute un autre etage", diff) end
        return diff, string.format("geo : PNJ %.1f, sol %.1f (%d niveau%s)", nz, best, #lv, #lv > 1 and "x" or "")
    end
    local size = hd.cell
    local cx, cy = math.floor(px / size), math.floor(py / size)
    local near = {}
    for dx = -1, 1 do
        for dy = -1, 1 do
            local c = Cell(map, (cx + dx + 2000) * 4000 + (cy + dy + 2000))
            if c then
                for i = 1, #c, 3 do
                    local d = math.sqrt((c[i] - px) ^ 2 + (c[i + 1] - py) ^ 2)
                    -- (le PNJ lui-meme n'est pas un point au sol)
                    local self = math.abs(c[i] - nx) <= 1 and math.abs(c[i + 1] - ny) <= 1 and math.abs(c[i + 2] - nz) <= 0.3
                    if d <= 15 and not self then near[#near + 1] = { d, c[i + 2] } end
                end
            end
        end
    end
    table.sort(near, function(a, b) return a[1] < b[1] end)
    for _, p in ipairs(near) do
        -- un point au niveau du PNJ tout pres : le joueur est sans doute a ce niveau aussi
        if p[1] <= 8 and math.abs(p[2] - nz) <= 0.8 then return 0, "meme niveau" end
    end
    local zs = {}
    for i = 1, math.min(9, #near) do zs[#zs + 1] = near[i][2] end
    if #zs < 3 then return nil, "trop peu de points au sol (" .. #zs .. ")" end
    table.sort(zs)
    local ground = zs[math.floor((#zs + 1) / 2)]
    local diff = nz - ground
    if math.abs(diff) > MAX_DIFF then return nil, string.format("ecart %.1f : sans doute un autre etage", diff) end
    return diff, string.format("PNJ %.1f, sol %.1f (%d points)", nz, ground, #zs)
end
-- Compensation : { zoom = recul en plus } ou { fov = champ de vision en plus }, ou nil.
function DWE.HeightCompensation()
    if DWE.heightMode == "off" then return nil end
    local ok, diff, why = pcall(DWE.NPCHeightDiff)
    if not ok then diff, why = nil, tostring(diff) end
    local a = diff and math.abs(diff) or 0
    local r
    if diff and a >= MIN_DIFF then
        if DWE.heightMode == "fov" then r = { fov = math.min(FOV_MAX, FOV_PER_M * a) }
        else r = { zoom = math.min(ZOOM_MAX, ZOOM_PER_M * a) } end
    end
    if DWE.heightDebug and print then
        print(string.format("|cff33ff99Storytale|r hauteur : %s%s -> %s", diff and string.format("%+.1f m, ", diff) or "",
            why or "", r and (r.zoom and string.format("recul +%.1f", r.zoom) or string.format("champ +%d", r.fov)) or "rien"))
    end
    return r
end
