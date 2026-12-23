-- Storytale - Storytale.lua
-- Logique : evenements PNJ / quetes / livres, construction des choix de la roue, apercu
-- des quetes, raccourcis clavier et compatibilite DialogueUI.

local L = DWE.L

-- Le jeu ne lit que les 1023 premiers caracteres de la ligne SavedVariables du .toc : les
-- reglages au-dela n'etaient jamais sauvegardes. Ceux-ci voyagent donc dans un seul tableau,
-- DialogueWheelE_Extra, recopie dans leurs variables au chargement et rempli a la deconnexion.
-- (Tout nouveau reglage sauvegarde s'ajoute ici, pas dans le .toc.)
do
    local EXTRA = { "BookAutoScroll", "BookHighlight", "BookTurnFX", "BookVoiceTurn", "BookStopOnClose",
        "BookVoiceOff", "RibbonSeen", "GamePad", "PadTipSeen", "PadTips", "DUIPos", "SpokenStyleChosen",
        "SpokenSkin", "SpokenButton", "BookSkin", "PlateSkin", "CustomColors", "CustomPresets", "HideUI", "HideKeep", "NameCVars", "ZoneArt", "ZoneArtPaper", "MinimapHide", "MinimapAngle", "DefaultsV", "SpokenTipSeen", "RoundScale", "RoundPos", "RoundRibbonSeen", "Profiles", "PlateRestore", "BubbleHighlight", "BubbleMode",
        "NumberKeys", "NumberVisible", "NumberBright", "NumberIntensity", "NarratorPos", "LibraryShared", "LibraryAll", "LibraryUnlock", "LibraryStyle", "LibraryBg", "LibraryLayout", "LibraryOff", "LibraryScroll", "LibraryLectern", "RubbingsPos", "RubbingsScale", "RubbingMark", "ExhibitPick", "PadNext", "PadPrev", "PadOptionsBound", "PadHints", "PaperOpaque", "PadHintsKeep", "ModelOffset", "ModelWheel", "BubbleProgress", "WheelWait", "ConvCam", "ConvCamSaved", "ConvCamShoulder", "ConvCamHeight", "ConvCamFocus", "ConvCamFov", "ModelHeights", "NPCSeen", "CamOrig", "CamClean", "CamViews", "CamViewActive", "CamMigrated", "LostOff", "InstOff", "CineTextW", "TextWs", "CamOff", "NpcPlaces", "FlightOff", "FlightFold", "LostOffPad", "InstOffPad", "CineDetailsOff", "ConvCamNpcRel", "CamBackLog", "NarratorW", "NarratorPlace", "NarratorAt", "NarratorSpot", "NarratorCW", "NarratorBig", "NarratorRowsS", "NarratorRowsL", "CineClassic", "NarratorMigrated", "SellCoin", "FramedFollow", "FollowTextPos", "CalibBackup", "WheelShade", "FlightSort", "HideNames", "ThemePos", "ThemePosV", "WheelH", "BookColours", "LibraryKnown", "LibraryRibbonSeen", "PadLookRestore", "FlightTimeHidden", "FlightTalkOff", "FlightListOn" }
    DWE.EXTRA_VARS = EXTRA
    local me = ...

    -- Profils d'options : chaque profil garde une copie des reglages (DialogueWheelE_*). Le jeu
    -- charge les reglages du dernier personnage joue ; a l'arrivee on y met ceux du profil du
    -- personnage, au depart on les range dans son profil. L'historique (livres lus, repliques
    -- entendues, marque-pages) et les couleurs perso restent communs a tous les profils.
    local NOT_IN_PROFILE = { CustomPresets = true, SpokenStyleChosen = true,
        RibbonSeen = true, PadTipSeen = true, SpokenTipSeen = true, RoundRibbonSeen = true, Profiles = true, PlateRestore = true,
        SpokenHeard = true, ReadBooks = true, Bookmarks = true,
        MinimapAngle = true, PadOptionsBound = true, PadLookRestore = true } -- (le bouton de la mini-carte reste a sa place, quel que soit le profil)
    local function ProfileVars()
        local list, seen = {}, {}
        local function Add(k) if not seen[k] and not NOT_IN_PROFILE[k] then seen[k] = true; list[#list + 1] = k end end
        for _, k in ipairs(DWE.OPTION_VARS or {}) do Add(k) end
        for _, k in ipairs({ "GamePad", "PadTips", "PadFreeLook", "DUIPos", "PadNext", "PadPrev" }) do Add(k) end
        return list
    end
    DWE.ProfileVars = ProfileVars
    local function Copy(v)
        if type(v) ~= "table" then return v end
        local t = {}
        for k, x in pairs(v) do t[k] = Copy(x) end
        return t
    end
    local function Snapshot()
        local t = {}
        for _, k in ipairs(ProfileVars()) do
            local v = rawget(_G, "DialogueWheelE_" .. k)
            if v ~= nil then t[k] = Copy(v) end
        end
        return t
    end
    -- (Couleurs du theme Personnalise : propres a chaque profil depuis la 1.11.0. Un profil d'avant,
    -- qui ne les a pas encore, garde celles du moment au lieu de les perdre.)
    local KEEP_IF_MISSING = { CustomColors = true }
    local function Apply(set)
        for _, k in ipairs(ProfileVars()) do
            local v = set and set[k]
            if v == nil and KEEP_IF_MISSING[k] and set and next(set) ~= nil then
                v = rawget(_G, "DialogueWheelE_" .. k)
            end
            _G["DialogueWheelE_" .. k] = Copy(v)
        end
    end
    local function CharKey()
        local name = UnitName and UnitName("player")
        local realm = GetRealmName and GetRealmName()
        if type(name) ~= "string" or name == "" or name == UNKNOWNOBJECT then return nil end
        return name .. "-" .. (realm or "")
    end
    local function Store()
        local P = rawget(_G, "DialogueWheelE_Profiles")
        if type(P) ~= "table" then P = {}; DialogueWheelE_Profiles = P end
        P.sets = type(P.sets) == "table" and P.sets or {}
        P.chars = type(P.chars) == "table" and P.chars or {}
        return P
    end
    -- A l'arrivee : le profil du personnage (ou celui des nouveaux personnages).
    function DWE.ProfileLoad()
        local P = Store()
        if type(P.sets.Default) ~= "table" then P.sets.Default = Snapshot() end
        -- La version des reglages par defaut suit chaque profil : un nouveau profil (vide) recoit
        -- ainsi tous les reglages par defaut, comme une premiere installation. (Profils d'avant :
        -- ils gardent la version du moment.)
        if P.v ~= 2 then
            P.v = 2
            for _, set in pairs(P.sets) do
                if type(set) == "table" and next(set) ~= nil and set.DefaultsV == nil then
                    set.DefaultsV = rawget(_G, "DialogueWheelE_DefaultsV")
                end
            end
        end
        local key = CharKey()
        local name = key and P.chars[key]
        -- (1.7.0 avait un profil fixe "Par defaut" : ceux qui y etaient reviennent a leur profil.)
        if name == "Factory" then
            name = P.back
            if key then P.chars[key] = name end
        end
        P.back = nil
        if not (name and type(P.sets[name]) == "table") then
            name = P.newChar
            if not (name and type(P.sets[name]) == "table") then name = "Default" end
            if key then P.chars[key] = name end
        end
        Apply(P.sets[name])
        DWE.profile = name
        return name
    end
    -- Au depart (et avant tout changement) : les reglages du moment dans le profil en cours.
    function DWE.ProfileSave()
        if not DWE.profile then return end
        Store().sets[DWE.profile] = Snapshot()
    end
    function DWE.ProfileList()
        local list = {}
        for n in pairs(Store().sets) do if n ~= "Default" then list[#list + 1] = n end end
        table.sort(list, function(a, b) return a:lower() < b:lower() end)
        table.insert(list, 1, "Default")
        return list
    end
    function DWE.ProfileLabel(n)
        if n == "Default" then return DWE.L.PROFILE_DEFAULT or n end
        return n
    end
    -- Les reglages du profil s'appliquent tout de suite, sans recharger l'interface.
    local function Reload() if DWE.SettingsChanged then DWE.SettingsChanged() end end
    -- Changer de profil : reglages du profil voulu, puis rechargement de l'interface.
    function DWE.ProfileSwitch(name, noReload)
        local P = Store()
        if type(P.sets[name]) ~= "table" or name == DWE.profile then return false end
        DWE.ProfileSave()
        local key = CharKey()
        if key then P.chars[key] = name end
        Apply(P.sets[name])
        DWE.profile = name
        if not noReload then Reload() end
        return true
    end
    function DWE.ProfileValidName(name)
        name = type(name) == "string" and name:gsub("^%s+", ""):gsub("%s+$", "") or ""
        if name == "" or #name > 32 or Store().sets[name] or name == (DWE.L.PROFILE_DEFAULT or "") then return nil end
        return name
    end
    -- Nouveau (options par defaut) ou copie du profil en cours ; le personnage passe dessus.
    function DWE.ProfileCreate(name, copy, noReload)
        name = DWE.ProfileValidName(name)
        if not name then return false end
        DWE.ProfileSave()
        Store().sets[name] = copy and Snapshot() or {}
        return DWE.ProfileSwitch(name, noReload)
    end
    function DWE.ProfileDelete(name, noReload)
        local P = Store()
        if name == "Default" or type(P.sets[name]) ~= "table" then return false end
        local wasMine = name == DWE.profile
        if wasMine then DWE.profile = nil end
        P.sets[name] = nil
        for k, v in pairs(P.chars) do if v == name then P.chars[k] = nil end end
        if P.newChar == name then P.newChar = nil end
        if wasMine then
            local key = CharKey()
            if key then P.chars[key] = "Default" end
            Apply(P.sets.Default)
            DWE.profile = "Default"
            if not noReload then Reload() end
        end
        return true
    end
    -- Copier les options d'un autre profil dans celui en cours (puis rechargement).
    function DWE.ProfileCopyFrom(name, noReload)
        local P = Store()
        if type(P.sets[name]) ~= "table" or name == DWE.profile or not DWE.profile then return false end
        P.sets[DWE.profile] = Copy(P.sets[name])
        Apply(P.sets[DWE.profile])
        if not noReload then Reload() end
        return true
    end
    -- Profil des nouveaux personnages (comme Spoken : une liste, change tout de suite).
    function DWE.ProfileNewCharName()
        local n = Store().newChar
        return (n and type(Store().sets[n]) == "table") and n or "Default"
    end
    function DWE.ProfileSetForNew(name)
        local P = Store()
        if type(P.sets[name]) ~= "table" then return false end
        P.newChar = name ~= "Default" and name or nil
        return true
    end

    local saver = CreateFrame("Frame")
    saver:RegisterEvent("ADDON_LOADED")
    saver:RegisterEvent("PLAYER_LOGOUT")
    saver:SetScript("OnEvent", function(_, event, name)
        if event == "ADDON_LOADED" then
            if name ~= me then return end
            local t = rawget(_G, "DialogueWheelE_Extra")
            if type(t) == "table" then
                for _, k in ipairs(EXTRA) do
                    if t[k] ~= nil and rawget(_G, "DialogueWheelE_" .. k) == nil then _G["DialogueWheelE_" .. k] = t[k] end
                end
            end
            DWE.ProfileLoad()
        else
            DWE.ProfileSave()
            local t = {}
            for _, k in ipairs(EXTRA) do t[k] = rawget(_G, "DialogueWheelE_" .. k) end
            DialogueWheelE_Extra = t
        end
    end)
end

local f = CreateFrame("Frame")
for _, event in ipairs({
    "PLAYER_LOGIN", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    "GOSSIP_SHOW", "GOSSIP_CLOSED",
    "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "QUEST_FINISHED",
    "ITEM_TEXT_BEGIN", "ITEM_TEXT_READY", "ITEM_TEXT_CLOSED",
    "GET_ITEM_INFO_RECEIVED", "MODIFIER_STATE_CHANGED",
}) do
    f:RegisterEvent(event)
end
-- Maitre de guilde (fenetre a part du jeu, "Services disponibles") : dans la roue aussi. Le jeu
-- l'ouvre par son gestionnaire d'interactions ; on le traduit en GUILD_REGISTRAR_SHOW / _CLOSED.
pcall(f.RegisterEvent, f, "QUEST_DATA_LOAD_RESULT") -- recompenses d'une quete chargees
pcall(f.RegisterEvent, f, "PLAYER_INTERACTION_MANAGER_FRAME_SHOW")
pcall(f.RegisterEvent, f, "PLAYER_INTERACTION_MANAGER_FRAME_HIDE")
-- Maitre de vol en conversation (FlightTalk.lua) : la carte de vol devient TAXI_SHOW / _CLOSED.
pcall(f.RegisterEvent, f, "TAXIMAP_OPENED")
pcall(f.RegisterEvent, f, "TAXIMAP_CLOSED")

local function NotSecret(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

local function NonEmpty(v)
    v = NotSecret(v)
    return (v ~= nil and v ~= "") and v or nil
end

--------------------------------------------------------------------------------
-- Compatibilite DialogueUI
--------------------------------------------------------------------------------
-- DialogueUI ouvre sa propre fenetre de quete pour les PNJ. La roue la remplace : on coupe
-- l'ecoute des evenements PNJ/quetes de DialogueUI, et seulement la sienne. Son module
-- livres reste actif (c'est le grand parchemin que l'on bascule avec "Dialogue").

local function IsAddOnLoadedCompat(name)
    return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(name) or false
end

-- Le cadre d'evenements de DialogueUI (Code/Core.lua) se reconnait a ses methodes.
local function IsDialogueUIListener(frm)
    return type(frm.ListenEvents) == "function"
        and type(frm.ThrottleGossipEvent) == "function"
        and type(frm.NegateLastEvent) == "function"
end

-- L'assombrissement d'ecran partage de DialogueUI (Code/Dialogue/DialogueUI.lua).
local function IsDialogueUIVignette(frm)
    return type(frm.owners) == "table" and type(frm.TryShow) == "function" and type(frm.AddOwner) == "function"
end

-- Theme "DialogueUI" : les conversations sont laissees a la vraie interface de DialogueUI.
DWE.duiListeners = {}
function DWE.ConvToDUI()
    local t = DialogueWheelE_Theme
    return (t == "dui" or t == "dui_brown" or t == "dui_dark") and IsAddOnLoadedCompat("DialogueUI") and true or false
end
-- Rallume / eteint l'ecoute des conversations de DialogueUI selon le theme choisi.
function DWE.ApplyDUIConv()
    local on = DWE.ConvToDUI()
    for _, frm in ipairs(DWE.duiListeners) do
        frm.dweSet = true
        pcall(frm.ListenEvents, frm, on)
        frm.dweSet = nil
    end
end
-- Theme DialogueUI : le parchemin de DialogueUI garde le texte du PNJ, les objectifs et les
-- recompenses ; les choix (sujets, quetes, accepter, terminer...) passent dans la roue.
DWE.DUI_WHEEL_EVENTS = { GOSSIP_SHOW = true, QUEST_GREETING = true, GUILD_REGISTRAR_SHOW = true, TAXI_SHOW = true,
    QUEST_DETAIL = true, QUEST_PROGRESS = true, QUEST_COMPLETE = true }
local DUI_WHEEL_TYPES = { gossip = true, availableQuest = true, activeQuest = true,
    accept = true, decline = true, continue = true, complete = true, cancel = true }
function DWE.DUIKeyboard(q)
    if DWE.duiKC then return DWE.duiKC end
    for _, c in ipairs({ q:GetChildren() }) do
        if type(c.actions) == "table" and type(c.SetParentFrame) == "function" and c.combatFrame then
            DWE.duiKC = c
            return c
        end
    end
end
-- Cache les boutons de choix du parchemin et les retire du clavier / de la manette.
function DWE.DUIStripOptions(q)
    if not (DWE.ConvToDUI() and q and q.optionButtonPool and q.optionButtonPool.ProcessActiveObjects) then return end
    local gone = {}
    q.optionButtonPool:ProcessActiveObjects(function(b)
        if DUI_WHEEL_TYPES[b.type] then b:Hide(); gone[b] = true end
    end)
    -- "Au revoir", "Accepter", "Terminer" : aussi dans la roue.
    for _, b in ipairs({ q.ExitButton, q.AcceptButton }) do
        if type(b) == "table" and b.Hide then b:Hide(); gone[b] = true end
    end
    if type(q.gamepadObjects) == "table" then
        local keep = {}
        for _, o in ipairs(q.gamepadObjects) do
            if not gone[o] then keep[#keep + 1] = o; o.gamepadIndex = #keep end
        end
        q.gamepadObjects, q.gamepadMaxIndex = keep, #keep
        q.gamepadFocusIndex, q.gamepadFocus = nil, nil
    end
    local kc = DWE.DUIKeyboard(q)
    if kc and type(kc.actions) == "table" then
        for k, v in pairs(kc.actions) do
            if type(v) == "table" and gone[v.obj] then kc.actions[k] = nil end
        end
    end
end
function DWE.HookDUIFrame()
    local q = rawget(_G, "DUIQuestFrame")
    if DWE.duiFrameHooked or type(q) ~= "table" or type(q.ShowUI) ~= "function" then return end
    DWE.duiFrameHooked = true
    for _, h in ipairs({ "HandleGossip", "HandleQuestGreeting", "HandleQuestDetail",
        "HandleQuestProgress", "HandleQuestComplete" }) do
        if type(q[h]) == "function" then
            hooksecurefunc(q, h, function(self) pcall(DWE.DUIStripOptions, self) end)
        end
    end
    -- Le parchemin se place a gauche de l'ecran (la roue est a droite), sans toucher au reglage
    -- de DialogueUI. Interface deverrouillee : il se deplace a la souris (place retenue).
    local function ToLeft(self)
        if not DWE.ConvToDUI() or self.dweMoving then return end
        local p = DialogueWheelE_DUIPos
        local x, y = tonumber(self.frameOffsetX), 0
        if type(p) == "table" and tonumber(p.x) and tonumber(p.y) then
            x, y = tonumber(p.x), tonumber(p.y)
        elseif x and x > 0 then
            x = -x
        end
        if not x then return end
        self.frameOffsetX = x -- son animation d'ouverture part aussi de la
        self:ClearAllPoints()
        self:SetPoint("CENTER", nil, "CENTER", x, y)
    end
    DWE.DUIToLeft = function() pcall(ToLeft, q) end
    if type(q.UpdateFrameBaseOffset) == "function" then
        hooksecurefunc(q, "UpdateFrameBaseOffset", function(self) pcall(ToLeft, self) end)
    end
    if q.SetMovable and q.RegisterForDrag and q.HookScript then
        q:SetMovable(true)
        q:RegisterForDrag("LeftButton", "RightButton")
        q:HookScript("OnDragStart", function(self)
            if not DWE.ConvToDUI() or DWE.MoveBlocked() then return end
            self.dweMoving = pcall(self.StartMoving, self)
        end)
        q:HookScript("OnDragStop", function(self)
            if not self.dweMoving then return end
            self.dweMoving = nil
            pcall(self.StopMovingOrSizing, self)
            local okC, cx, cy = pcall(self.GetCenter, self)
            local okU, ux, uy = pcall(UIParent.GetCenter, UIParent)
            if okC and okU and cx and ux then
                local k = UIParent:GetEffectiveScale() / self:GetEffectiveScale()
                DialogueWheelE_DUIPos = { x = cx - ux * k, y = cy - uy * k }
            end
            pcall(ToLeft, self)
        end)
    end
    -- Recompense cliquee sur le parchemin : la roue la retient ("Terminer" devient possible).
    if type(q.SelectRewardChoice) == "function" then
        hooksecurefunc(q, "SelectRewardChoice", function(self, choiceID)
            if not (DWE.ConvToDUI() and choiceID and self.chooseItems) then return end
            if self.AcceptButton and self.AcceptButton.Hide then self.AcceptButton:Hide() end
            if DWE.selectedRewardIndex ~= choiceID then
                DWE.selectedRewardIndex = choiceID
                if DWE.OnRewardSelected then pcall(DWE.OnRewardSelected) end
            end
        end)
    end
    -- Le clavier / la manette de DialogueUI se coupe pendant la roue (elle a ses propres touches)
    -- et revient pour les pages de quete.
    hooksecurefunc(q, "ShowUI", function(self, event)
        pcall(ToLeft, self)
        -- Une animation d'ouverture remet la hauteur a zero : on repasse apres.
        if C_Timer and C_Timer.After then C_Timer.After(0.5, DWE.DUIToLeft) end
        local kc = DWE.DUIKeyboard(self)
        if not kc then return end
        if DWE.ConvToDUI() and DWE.DUI_WHEEL_EVENTS[event] then
            if kc:IsShown() then kc:Hide() end
        elseif self:IsShown() and not kc:IsShown() then
            pcall(kc.SetParentFrame, kc, self)
        end
    end)
end

local function SetupDialogueUI()
    if not IsAddOnLoadedCompat("DialogueUI") then return end

    -- DialogueUI peut cacher toute l'interface du jeu pendant les dialogues, la roue avec.
    -- Ce reglage doit rester desactive pour que la roue soit visible.
    if type(DialogueUI_DB) == "table" then DialogueUI_DB.HideUI = false end
    DWE.HookDUIFrame()

    local frm = EnumerateFrames()
    while frm do
        if frm ~= f and not (frm.IsForbidden and frm:IsForbidden()) and not frm:GetName() then
            local okL, isListener = pcall(IsDialogueUIListener, frm)
            local okV, isVignette = pcall(IsDialogueUIVignette, frm)
            if okL and isListener then
                DWE.duiListeners[#DWE.duiListeners + 1] = frm
                frm.dweSet = true
                frm:ListenEvents(DWE.ConvToDUI())
                frm.dweSet = nil
                -- DialogueUI le reactive en changeant de zone : on le recoupe aussitot (sauf avec
                -- le theme DialogueUI, ou c'est lui qui affiche les conversations).
                hooksecurefunc(frm, "ListenEvents", function(self, state)
                    if self.dweSet then return end
                    if state and not DWE.ConvToDUI() then
                        self.dweSet = true; self:ListenEvents(false); self.dweSet = nil
                    end
                end)
            elseif okV and isVignette then
                hooksecurefunc(frm, "Show", function(s)
                    if DialogueWheelE_ShowText == true and not DWE.ConvToDUI() then s:Hide() end
                end)
            end
        end
        frm = EnumerateFrames(frm)
    end
end

--------------------------------------------------------------------------------
-- Icones
--------------------------------------------------------------------------------

local GOSSIP_ICON_PATH = "Interface\\GossipFrame\\"
local GOSSIP_ICONS = {
    gossip = "GossipGossipIcon", vendor = "VendorGossipIcon", taxi = "TaxiGossipIcon",
    trainer = "TrainerGossipIcon", battlemaster = "BattleMasterGossipIcon", binder = "BinderGossipIcon",
    healer = "HealerGossipIcon", tabard = "TabardGossipIcon", petition = "PetitionGossipIcon",
    banker = "BankerGossipIcon", auctioneer = "AuctioneerGossipIcon", repair = "RepairNPCGossipIcon",
    unlearn = "UnlearnGossipIcon", workorder = "WorkOrderGossipIcon", barber = "BarberGossipIcon",
    transmogrify = "TransmogrifyGossipIcon",
}
for k, v in pairs(GOSSIP_ICONS) do GOSSIP_ICONS[k] = GOSSIP_ICON_PATH .. v end

local ICON_QUEST_AVAIL = GOSSIP_ICON_PATH .. "AvailableQuestIcon"
local ICON_QUEST_REPEATABLE = GOSSIP_ICON_PATH .. "DailyActiveQuestIcon"
local ICON_QUEST_DAILY = GOSSIP_ICON_PATH .. "DailyQuestIcon"
local ICON_QUEST_ACTIVE = GOSSIP_ICON_PATH .. "ActiveQuestIcon"
local ICON_QUEST_INCOMPLETE = GOSSIP_ICON_PATH .. "IncompleteQuestIcon"
local ICON_NEXT_PAGE = "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up"
local ICON_PREV_PAGE = "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Up"
local ICON_GOODBYE = "Interface\\Buttons\\UI-GroupLoot-Pass-Up"

-- Icone d'une option de dialogue : ID de texture, chemin, ou nom de type ("vendor"...).
local function GetGossipIcon(iconData)
    if type(iconData) == "number" then return iconData end
    if type(iconData) == "string" then
        if iconData:find("[\\/]") then return iconData end
        local known = GOSSIP_ICONS[iconData:lower()]
        if known then return known end
    end
    return GOSSIP_ICONS.gossip
end

-- Recopie les icones de quete de la fenetre Blizzard quand elle existe (sans DialogueUI,
-- d'autres addons comme Questie peuvent y mettre leurs propres icones).
local function ScanFrameForQuestIcons(frame, found, depth)
    if not frame or depth > 6 or (frame.IsShown and not frame:IsShown()) then return end
    local name, icon = rawget(frame, "Name"), rawget(frame, "Icon")
    local label = (type(name) == "table" and name.GetText and name) or (frame.GetText and frame)
    if type(icon) == "table" and icon.GetTexture and label then
        local txt, tex = NotSecret(label:GetText()), icon:GetTexture()
        if txt and tex then
            -- Icone tiree d'une planche (atlas) : sans sa decoupe, on afficherait la planche
            -- entiere en miniature, illisible.
            local atlas = icon.GetAtlas and NotSecret(icon:GetAtlas()) or nil
            local c = icon.GetTexCoord and { icon:GetTexCoord() } or nil
            if c and #c == 8 then
                local full = c[1] == 0 and c[2] == 0 and c[3] == 0 and c[4] == 1
                    and c[5] == 1 and c[6] == 0 and c[7] == 1 and c[8] == 1
                if full then c = nil end
            else
                c = nil
            end
            local entry = { tex = tex, atlas = atlas ~= "" and atlas or nil, coords = c }
            -- Bouton de la liste du jeu : on le reconnait par sa quete et son genre (a prendre,
            -- en cours), pas par son titre. Un bouton pas encore remis a jour (quete qu'on vient
            -- d'accepter) ne prete alors pas son ancienne icone.
            local ed = frame.GetElementData and select(2, pcall(frame.GetElementData, frame))
            local qid = type(ed) == "table" and type(ed.info) == "table" and ed.info.questID
            if qid then
                local bt = ed.buttonType
                local kind = (bt ~= nil and bt == rawget(_G, "GOSSIP_BUTTON_TYPE_ACTIVE_QUEST") and "active")
                    or (bt ~= nil and bt == rawget(_G, "GOSSIP_BUTTON_TYPE_AVAILABLE_QUEST") and "avail") or "any"
                found["q:" .. qid .. ":" .. kind] = entry
                found.byQuest = true
            else
                found[txt:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")] = entry
            end
        end
    end
    if frame.GetChildren then
        for _, child in ipairs({ frame:GetChildren() }) do
            ScanFrameForQuestIcons(child, found, depth + 1)
        end
    end
end

local function SyncIconsFromGossipFrame()
    if not GossipFrame then return end
    local found = {}
    ScanFrameForQuestIcons(GossipFrame, found, 0)
    local updated = false
    for _, opt in ipairs(DWE.currentOptions) do
        local f
        if opt.isQuest and found.byQuest and opt.qID then
            f = found["q:" .. opt.qID .. ":" .. (opt.questKind or "any")] or found["q:" .. opt.qID .. ":any"]
        elseif opt.isQuest and not found.byQuest then
            f = found[opt.rawLabel]
        end
        if f and (opt.icon ~= f.tex or opt.iconAtlas ~= f.atlas or opt.iconCoords ~= f.coords) then
            opt.icon, opt.iconAtlas, opt.iconCoords = f.tex, f.atlas, f.coords
            updated = true
        end
    end
    if updated then DWE.UpdateVisuals() end
end

--------------------------------------------------------------------------------
-- Quetes : outils
--------------------------------------------------------------------------------

-- Quetes de la Foire de Sombrelune : tickets et reputation (absents des donnees de quete).
local DARKMOON_QUEST_DATA = {}
for _, row in ipairs({
    { 7894, 1 }, { 7895, 4 }, { 7896, 8 }, { 7897, 12 }, { 7898, 20 },
    { 7889, 1 }, { 7890, 4 }, { 7891, 8 }, { 7892, 12 }, { 7893, 20 },
    { 7899, 1 }, { 7900, 4 }, { 7901, 8 }, { 7902, 12 }, { 7903, 20 },
    { 7881, 1 }, { 7882, 4 }, { 7883, 8 }, { 7884, 12 }, { 7885, 20 },
    { 8222, 20 },
}) do
    DARKMOON_QUEST_DATA[row[1]] = { tickets = row[2], rep = 100 }
end

local function IsKnownRepeatable(q)
    if not q then return false end
    if q.repeatable or q.isRepeatable then return true end
    if q.frequency and q.frequency > 0 then return true end
    return q.questID ~= nil and DARKMOON_QUEST_DATA[q.questID] ~= nil
end

local function IsQuestDone(q)
    if q.isComplete ~= nil then return q.isComplete == true end
    if q.questID and C_QuestLog and C_QuestLog.IsComplete then
        return C_QuestLog.IsComplete(q.questID) == true
    end
    return false
end

local function GetItemSellValue(link)
    if not link then return 0 end
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not getInfo then return 0 end
    return select(11, getInfo(link)) or 0
end

local function GetBagItemCount(link, name)
    local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
    if not fn then return 0 end
    local c = link and fn(link) or 0
    if c > 0 then return c end
    return name and fn(name) or 0
end

-- Qualite d'un objet (0 = gris ... 5 = legendaire). Lue sur l'objet lui-meme : la valeur
-- donnee par le journal de quetes n'est pas fiable sur ce client.
-- Ordre d'essai : le lien de l'objet, puis son numero, puis la valeur du journal.
local function ItemQuality(link, fallback, itemID)
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if link and getInfo then
        local q = select(3, getInfo(link))
        if type(q) == "number" then return q end
    end
    if type(itemID) ~= "number" and type(link) == "string" then
        itemID = tonumber(link:match("item:(%d+)"))
    end
    if type(itemID) == "number" then
        local q = C_Item and C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(itemID)
        if type(q) ~= "number" and getInfo then q = select(3, getInfo(itemID)) end
        if type(q) == "number" then return q end
    end
    if type(fallback) == "number" and fallback >= 0 and fallback <= 8 then return fallback end
    return nil
end

-- Couleurs de rarete standard du jeu (secours si le client ne les fournit pas).
local RARITY_COLORS = {
    [0] = { 0.62, 0.62, 0.62 }, [1] = { 1, 1, 1 }, [2] = { 0.12, 1, 0 }, [3] = { 0, 0.44, 0.87 },
    [4] = { 0.64, 0.21, 0.93 }, [5] = { 1, 0.5, 0 }, [6] = { 0.9, 0.8, 0.5 }, [7] = { 0, 0.8, 1 },
    [8] = { 0, 0.8, 1 },
}

-- Couleur d'une rarete, depuis le jeu si possible (plusieurs fonctions selon les versions).
local function RarityRGB(quality)
    local fns = { C_Item and C_Item.GetItemQualityColor, GetItemQualityColor }
    for _, fn in ipairs(fns) do
        if fn then
            local ok, r, g, b = pcall(fn, quality)
            if ok and type(r) == "number" and type(g) == "number" and type(b) == "number" then return r, g, b end
        end
    end
    local c = type(ITEM_QUALITY_COLORS) == "table" and ITEM_QUALITY_COLORS[quality]
    if type(c) == "table" and type(c.r) == "number" then return c.r, c.g, c.b end
    c = RARITY_COLORS[quality]
    if c then return c[1], c[2], c[3] end
    return 1, 1, 1
end

local function QualityColor(quality)
    -- Sur parchemin clair (option "theme sur la roue") : objets blancs/gris a l'encre, et
    -- couleurs de rarete assombries pour rester lisibles.
    local pal = DWE.WheelPalette()
    local ink = pal.common
    if ink and (quality == nil or quality <= 1) then return ink[1], ink[2], ink[3] end
    if type(quality) ~= "number" then return 1, 1, 1 end
    local r, g, b = RarityRGB(quality)
    local k = pal.qualityDim or 1
    return r * k, g * k, b * k
end

local function AnchorButton(btn, anchorFrame, offsetY)
    btn:ClearAllPoints()
    btn:SetPoint("TOPLEFT", anchorFrame, "BOTTOMLEFT", 0, offsetY or -5)
    btn:SetPoint("TOPRIGHT", anchorFrame, "BOTTOMRIGHT", 0, offsetY or -5)
    btn:Show()
end

local COIN_ICON = " |TInterface\\MoneyFrame\\UI-GoldIcon:13:13:2:-2|t"

-- Remplit un bouton d'objet. info = { name, texture, numItems, quality, link }.
-- Renvoie vrai si les infos de l'objet ne sont pas encore chargees.
-- Nom d'un objet que la quete ne donne pas encore : demande au cache des objets du jeu, et
-- demande son chargement s'il n'y est pas (le jeu previent alors par GET_ITEM_INFO_RECEIVED).
local function ItemIDOf(link, itemID)
    if type(itemID) == "number" and itemID > 0 then return itemID end
    if type(link) == "string" then return tonumber(link:match("item:(%d+)")) end
end

local function ResolveItem(info)
    local id = ItemIDOf(info.link, info.itemID)
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if getInfo and (info.link or id) then
        local ok, name, link, _, _, _, _, _, _, _, tex = pcall(getInfo, info.link or id)
        if ok then
            if (not info.name or info.name == "") and type(name) == "string" and name ~= "" then info.name = name end
            info.link = info.link or link
            info.texture = info.texture or tex
        end
    end
    if (not info.name or info.name == "") and id then
        if C_Item and C_Item.GetItemNameByID then
            local ok, name = pcall(C_Item.GetItemNameByID, id)
            if ok and type(name) == "string" and name ~= "" then info.name = name end
        end
        if (not info.name or info.name == "") and C_Item and C_Item.RequestLoadItemDataByID then
            pcall(C_Item.RequestLoadItemDataByID, id)
        end
    end
end

local function FillItemButton(btn, info, isBestSell, suffix)
    if not info.name or info.name == "" or not info.link then ResolveItem(info) end
    local isPending = not info.name or info.name == ""
    local displayName = (info.name and info.name ~= "") and info.name or L.LOADING
    btn.itemLink = info.link
    btn.itemID = tonumber(info.itemID)
    btn.itemCount = info.numItems or 1
    btn.isDarkmoonTicket = false
    btn.icon:SetTexture(info.texture or "Interface\\Icons\\INV_Misc_QuestionMark")
    btn.count:SetText(info.numItems or 1)
    btn.count:Show()
    local quality = ItemQuality(info.link, info.quality, info.itemID)
    btn.text:SetTextColor(QualityColor(quality))
    -- Rarete pas encore connue (objet pas encore charge par le jeu) : on rafraichira.
    if quality == nil and (info.link or info.itemID) then isPending = true end
    -- Piece d'or : la recompense qui se revend le plus cher au marchand (option, cochee par
    -- defaut) ; son infobulle le dit (prise pour "la meilleure recompense", Meta1337 04/12).
    local coin = isBestSell and DialogueWheelE_SellCoin ~= false
    btn.dweBestSell = coin or nil
    btn.text:SetText(displayName .. (suffix or "") .. (coin and COIN_ICON or ""))
    DWE.MarkUnusable(btn, info.usable == false)
    return isPending
end

-- Objet que le personnage ne peut pas utiliser (armure, arme, classe, niveau) : icone rougie comme
-- dans la fenetre du jeu, et nom pali, pour reperer d'un coup d'oeil ce qui ne sert a rien.
function DWE.MarkUnusable(btn, unusable)
    if unusable then
        btn.icon:SetVertexColor(1, 0.15, 0.15)
        btn.text:SetAlpha(0.55)
    else
        btn.icon:SetVertexColor(1, 1, 1)
        btn.text:SetAlpha(1)
    end
    btn.dweUnusable = unusable or nil
end

-- Objet de la fenetre de quete ouverte ("required", "reward" ou "choice").
local function AddQuestItemButton(btnIndex, itemType, itemIndex, anchorFrame, offsetY, isBestSell, canChoose)
    if not GetQuestItemInfo then return false end
    local name, texture, numItems, quality, isUsable, itemID = GetQuestItemInfo(itemType, itemIndex)
    if not texture and not name then return false end
    local link = GetQuestItemLink and GetQuestItemLink(itemType, itemIndex)

    local btn = DWE.GetRewardButton(btnIndex)
    btn.itemType, btn.itemIndex, btn.canChoose = itemType, itemIndex, canChoose
    btn.selectedBorder:SetShown(canChoose and itemIndex == DWE.selectedRewardIndex)

    local suffix
    if itemType == "required" then
        local need = numItems or 1
        local have = GetBagItemCount(link, name)
        local hex = DWE.WheelPalette().hex
        suffix = " " .. ((have >= need) and hex.ok or hex.bad) .. "(" .. have .. "/" .. need .. ")|r"
    end
    local pending = FillItemButton(btn, { name = name, texture = texture, numItems = numItems, quality = quality, link = link, itemID = tonumber(itemID), usable = isUsable }, isBestSell, suffix)
    AnchorButton(btn, anchorFrame, offsetY)
    return true, pending, btn
end

-- Objet lu dans le journal de quetes (etape "rendre la quete" pas encore validee).
-- choiceIndex : rang de la recompense au choix (selectionnable des l'etape "Continuer").
local function AddLogItemButton(btnIndex, info, anchorFrame, offsetY, isBestSell, choiceIndex)
    local btn = DWE.GetRewardButton(btnIndex)
    btn.itemType, btn.itemIndex, btn.canChoose = nil, choiceIndex, choiceIndex ~= nil
    btn.selectedBorder:SetShown(choiceIndex ~= nil and choiceIndex == DWE.selectedRewardIndex)
    local pending = FillItemButton(btn, info, isBestSell)
    AnchorButton(btn, anchorFrame, offsetY)
    return pending, btn
end

local function AddTicketButton(btnIndex, count, anchorFrame, offsetY)
    local btn = DWE.GetRewardButton(btnIndex)
    btn.itemType, btn.itemIndex, btn.canChoose = nil, nil, false
    btn.itemLink = "currency:515"
    btn.itemCount = count or 1
    btn.isDarkmoonTicket = true
    btn.selectedBorder:Hide()

    local currName, currTex
    if C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
        local info = C_CurrencyInfo.GetCurrencyInfo(515)
        if info then currName, currTex = info.name, info.iconFileID end
    end
    btn.icon:SetTexture(currTex or "Interface\\Icons\\INV_Misc_Ticket_Darkmoon_01")
    btn.count:SetText(count or 1)
    btn.count:Show()
    btn.text:SetTextColor(QualityColor(1))
    btn.text:SetText(NonEmpty(currName) or DarkmoonTicketName())
    DWE.MarkUnusable(btn, false)
    AnchorButton(btn, anchorFrame, offsetY)
    return btn
end

-- Noms de la Foire de Sombrelune dans la langue du jeu (faction 909, ticket 19182).
local function DarkmoonFactionName()
    local name
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local data = C_Reputation.GetFactionDataByID(909)
        name = data and data.name
    elseif GetFactionInfoByID then
        name = GetFactionInfoByID(909)
    end
    return NonEmpty(name) or L.DM_FACTION
end

local function DarkmoonTicketName()
    local name
    if C_Item and C_Item.GetItemNameByID then
        name = C_Item.GetItemNameByID(19182)
    end
    return NonEmpty(name) or L.DM_TICKET
end

local function EscapePattern(s)
    return (s:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"))
end

-- Reputation et tickets de Sombrelune gagnes (cherches dans le texte de la quete).
local function DetectQuestRepAndTickets()
    local qID = GetQuestID and GetQuestID()
    local dm = qID and DARKMOON_QUEST_DATA[qID]
    if dm then
        return "+" .. dm.rep .. " " .. DarkmoonFactionName(), dm.tickets
    end

    local txt = ""
    for _, fn in ipairs({ GetProgressText, GetQuestText, GetRewardText }) do
        local s = fn and NotSecret(fn())
        if s then txt = txt .. " " .. s end
    end
    if txt == "" then return nil, nil end
    local lower = txt:lower()

    local repText
    local rep = EscapePattern(L.REPUTATION:lower())
    local amount = lower:match("(%d+)%s*" .. rep) or lower:match(rep .. "[^%d]*(%d+)")
    if amount then repText = "+" .. amount .. " " .. L.REPUTATION end

    local tickets
    local ticketName = EscapePattern(DarkmoonTicketName():lower())
    local tix = lower:match("(%d+)%s*" .. ticketName)
    if tix then tickets = tonumber(tix) end
    return repText, tickets
end

-- Recompenses lues dans le journal de quetes (QUEST_PROGRESS ne les donne pas).
local function GetQuestLogDataForProgress(qID)
    if not qID or qID <= 0 then return nil end
    local prevSelected
    if C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.SetSelectedQuest then
        local logIdx = C_QuestLog.GetLogIndexForQuestID(qID)
        if not logIdx or logIdx <= 0 then return nil end
        prevSelected = C_QuestLog.GetSelectedQuest and C_QuestLog.GetSelectedQuest()
        C_QuestLog.SetSelectedQuest(qID)
    elseif GetQuestLogIndexByID and SelectQuestLogEntry then
        local logIdx = GetQuestLogIndexByID(qID)
        if not logIdx or logIdx <= 0 then return nil end
        prevSelected = GetQuestLogSelection and GetQuestLogSelection()
        SelectQuestLogEntry(logIdx)
    else
        return nil
    end

    -- Recompenses pas encore chargees par le jeu (une quete pas ouverte dans le journal depuis la
    -- connexion) : les objets au choix manquaient (vu le 30/11). On les demande ; l'apercu est
    -- refait quand elles arrivent.
    local loading = false
    if C_QuestLog and C_QuestLog.HaveQuestRewardData and not C_QuestLog.HaveQuestRewardData(qID) then
        loading = true
        if C_QuestLog.RequestLoadQuestByID then pcall(C_QuestLog.RequestLoadQuestByID, qID) end
    end
    local data = {
        loading = loading,
        xp = GetQuestLogRewardXP and GetQuestLogRewardXP(qID) or 0,
        money = GetQuestLogRewardMoney and GetQuestLogRewardMoney(qID) or 0,
        rewards = {},
        choices = {},
    }
    local function Collect(list, count, infoFn, kind)
        for i = 1, count do
            local name, texture, numItems, quality, isUsable, itemID = infoFn(i, qID)
            if texture or name then
                local link = GetQuestLogItemLink and GetQuestLogItemLink(kind, i, qID)
                table.insert(list, { name = name, texture = texture, numItems = numItems or 1, quality = quality, link = link, itemID = itemID, usable = isUsable })
            end
        end
    end
    if GetQuestLogRewardInfo then
        Collect(data.rewards, GetNumQuestLogRewards and GetNumQuestLogRewards(qID) or 0, GetQuestLogRewardInfo, "reward")
    end
    if GetQuestLogChoiceInfo then
        Collect(data.choices, GetNumQuestLogChoices and GetNumQuestLogChoices(qID) or 0, GetQuestLogChoiceInfo, "choice")
    end

    if prevSelected and prevSelected > 0 then
        if C_QuestLog and C_QuestLog.SetSelectedQuest then
            C_QuestLog.SetSelectedQuest(prevSelected)
        elseif SelectQuestLogEntry then
            SelectQuestLogEntry(prevSelected)
        end
    end
    return data
end

local function MoneyText(m)
    local num = DWE.WheelPalette().hex.num
    local g = math.floor(m / 10000)
    local s = math.floor((m % 10000) / 100)
    local c = m % 100
    local out = ""
    if g > 0 then out = out .. num .. g .. "|r|TInterface\\MoneyFrame\\UI-GoldIcon:13:13:2:-4|t  " end
    if s > 0 then out = out .. num .. s .. "|r|TInterface\\MoneyFrame\\UI-SilverIcon:13:13:2:-4|t  " end
    if c > 0 then out = out .. num .. c .. "|r|TInterface\\MoneyFrame\\UI-CopperIcon:13:13:2:-4|t  " end
    return out
end

--------------------------------------------------------------------------------
-- Apercu de quete sous la roue
--------------------------------------------------------------------------------

local QUEST_EVENTS = { QUEST_DETAIL = true, QUEST_PROGRESS = true, QUEST_COMPLETE = true }

local function UpdatePreview(event)
    DWE.objLine:SetText("")
    DWE.rewLine:SetText("")
    DWE.HideRewardButtons()
    -- Theme DialogueUI : objectifs et recompenses sont deja sur le parchemin.
    if not QUEST_EVENTS[event] or DWE.ConvToDUI() then
        DWE.wheelBottom = DWE.choiceBox
        DWE.PaintWheelTheme()
        return
    end
    DWE.lastQuestEvent = event
    local C = DWE.WheelPalette().hex

    local obj = GetObjectiveText and NonEmpty(GetObjectiveText())
    if obj then DWE.objLine:SetText(C.hdr .. L.OBJ .. "|r " .. C.body .. obj .. "|r") end
    if DWE.SizeQuestInfo then DWE.SizeQuestInfo() end

    local btnCount, needsRefresh = 0, false
    local topAnchor = obj and DWE.objLine or DWE.questTop
    local topOffset = obj and -10 or 1
    local function Inset(anchor, left) return (anchor == DWE.choiceBox) and (left and 6 or -4) or 0 end

    -- Objets a rapporter.
    local numReq = (event == "QUEST_PROGRESS" and GetNumQuestItems) and GetNumQuestItems() or 0
    if numReq > 0 then
        DWE.reqHeader:ClearAllPoints()
        DWE.reqHeader:SetPoint("TOPLEFT", topAnchor, "BOTTOMLEFT", Inset(topAnchor, true), topOffset)
        DWE.reqHeader:SetPoint("TOPRIGHT", topAnchor, "BOTTOMRIGHT", Inset(topAnchor, false), topOffset)
        DWE.reqHeader:SetText(C.hdr .. L.REQ_ITEMS .. "|r")
        DWE.reqHeader:Show()
        local anchor = DWE.reqHeader
        for i = 1, numReq do
            local added, pending, btn = AddQuestItemButton(btnCount + 1, "required", i, anchor, (i == 1) and -6 or -5, false, false)
            if added then
                btnCount = btnCount + 1
                anchor = btn
                needsRefresh = needsRefresh or pending
            end
        end
        topAnchor, topOffset = anchor, -10
    end

    DWE.rewLine:ClearAllPoints()
    DWE.rewLine:SetPoint("TOPLEFT", topAnchor, "BOTTOMLEFT", Inset(topAnchor, true), topOffset)
    DWE.rewLine:SetPoint("TOPRIGHT", topAnchor, "BOTTOMRIGHT", Inset(topAnchor, false), topOffset)

    local logData = (event == "QUEST_PROGRESS" and GetQuestID) and GetQuestLogDataForProgress(GetQuestID()) or nil
    if logData and logData.loading then needsRefresh = true end
    -- Choix arrives apres la construction de la roue : "Terminer" reste grise tant qu'aucun
    -- n'est choisi, comme si on les avait eus des le debut.
    if logData and #logData.choices > 1 and not DWE.selectedRewardIndex and not DWE.ConvToDUI() then
        for _, opt in ipairs(DWE.currentOptions or {}) do
            if opt.isCompleteBtn and not opt.disabled then
                opt.disabled, opt.icon = true, ICON_QUEST_INCOMPLETE
                if DWE.builtAt then DWE.UpdateVisuals() end
            end
        end
    end
    local inWindow = (event == "QUEST_DETAIL" or event == "QUEST_COMPLETE")

    -- Ligne XP / argent / reputation.
    local r = ""
    local xp = logData and logData.xp or (GetRewardXP and GetRewardXP() or 0)
    if xp and xp > 0 then
        r = r .. " |TInterface\\Icons\\XP_Icon:15:15:0:-5:64:64:5:59:5:59|t " .. C.num .. xp .. "|r   "
    end
    local money = logData and logData.money or (GetRewardMoney and GetRewardMoney() or 0)
    if money and money > 0 then r = r .. MoneyText(money) end
    local repText, tickets = DetectQuestRepAndTickets()
    if repText then
        r = r .. " |TInterface\\Icons\\Achievement_Reputation_01:15:15:0:-5:64:64:5:59:5:59|t " .. C.rep .. repText .. "|r"
    end

    -- Recompenses fixes.
    local lastAnchor, rewCount = DWE.rewLine, 0
    if logData then
        for _, info in ipairs(logData.rewards) do
            local pending, btn = AddLogItemButton(btnCount + 1, info, lastAnchor, (rewCount == 0) and -8 or -5, false)
            btnCount, rewCount, lastAnchor = btnCount + 1, rewCount + 1, btn
            needsRefresh = needsRefresh or pending
        end
    elseif inWindow then
        for i = 1, (GetNumQuestRewards and GetNumQuestRewards() or 0) do
            local added, pending, btn = AddQuestItemButton(btnCount + 1, "reward", i, lastAnchor, (rewCount == 0) and -8 or -5, false, false)
            if added then
                btnCount, rewCount, lastAnchor = btnCount + 1, rewCount + 1, btn
                needsRefresh = needsRefresh or pending
            end
        end
    end
    if rewCount == 0 and tickets and tickets > 0 then
        lastAnchor = AddTicketButton(btnCount + 1, tickets, lastAnchor, -8)
        btnCount, rewCount = btnCount + 1, rewCount + 1
    end

    -- Recompenses au choix (l'icone de piece marque celle qui se vend le plus cher).
    -- Comme dans le jeu : "Choisissez votre recompense" seulement quand on peut choisir
    -- maintenant (quete terminee) ; sinon "Vous pourrez choisir une de ces recompenses".
    local function ShowChooseHeader(canChoose)
        DWE.chooseHeader:ClearAllPoints()
        DWE.chooseHeader:SetPoint("TOPLEFT", lastAnchor, "BOTTOMLEFT", 0, -10)
        DWE.chooseHeader:SetPoint("TOPRIGHT", lastAnchor, "BOTTOMRIGHT", 0, -10)
        DWE.chooseHeader:SetText(C.hdr .. (canChoose and L.CHOOSE_HDR or (L.CHOICES_HDR or L.CHOOSE_HDR)) .. "|r")
        DWE.chooseHeader:Show()
        lastAnchor = DWE.chooseHeader
    end
    local function BestIndex(count, priceOf)
        if count < 2 then return nil end
        local best, bestPrice = nil, 0
        for i = 1, count do
            local price = priceOf(i)
            if price > bestPrice then best, bestPrice = i, price end
        end
        return best
    end

    if logData and #logData.choices > 0 then
        local best = BestIndex(#logData.choices, function(i)
            local info = logData.choices[i]
            return GetItemSellValue(info.link) * (info.numItems or 1)
        end)
        -- Rendu de quete : on ne choisit que si la quete est terminee.
        local canChoose = event == "QUEST_PROGRESS" and ((not IsQuestCompletable) or IsQuestCompletable()) and true or false
        ShowChooseHeader(canChoose)
        for i, info in ipairs(logData.choices) do
            local pending, btn = AddLogItemButton(btnCount + 1, info, lastAnchor, (i == 1) and -6 or -5, i == best, canChoose and i or nil)
            btnCount, rewCount, lastAnchor = btnCount + 1, rewCount + 1, btn
            needsRefresh = needsRefresh or pending
        end
    elseif inWindow then
        local numChoices = GetNumQuestChoices and GetNumQuestChoices() or 0
        if numChoices > 0 then
            local best = BestIndex(numChoices, function(i)
                local _, _, numItems = GetQuestItemInfo("choice", i)
                return GetItemSellValue(GetQuestItemLink and GetQuestItemLink("choice", i)) * (numItems or 1)
            end)
            local canChooseNow = (event == "QUEST_COMPLETE")
            ShowChooseHeader(canChooseNow)
            for i = 1, numChoices do
                local added, pending, btn = AddQuestItemButton(btnCount + 1, "choice", i, lastAnchor, (i == 1) and -6 or -5, i == best, canChooseNow)
                if added then
                    btnCount, rewCount, lastAnchor = btnCount + 1, rewCount + 1, btn
                    needsRefresh = needsRefresh or pending
                end
            end
        end
    end

    DWE.needsItemRefresh = needsRefresh
    -- Le jeu ne previent pas toujours quand un objet arrive : on reessaie un peu plus tard.
    if needsRefresh and C_Timer and C_Timer.After and (DWE.itemRetry or 0) < 8 then
        DWE.itemRetry = (DWE.itemRetry or 0) + 1
        local ev = event
        C_Timer.After(0.4, function()
            if DWE.needsItemRefresh and DWE.lastQuestEvent == ev and DWE.choiceBox:IsShown() then
                UpdatePreview(ev)
            end
        end)
    elseif not needsRefresh then
        DWE.itemRetry = 0
    end
    -- Bas de la zone couverte par le theme de la roue : dernier element affiche.
    local bottom = (topAnchor == DWE.questTop) and DWE.choiceBox or topAnchor
    if r ~= "" or rewCount > 0 then
        DWE.rewLine:SetText(C.hdr .. L.REWARDS .. "|r" .. r)
        bottom = lastAnchor
    end
    DWE.wheelBottom = bottom
    if DWE.SizeQuestInfo then DWE.SizeQuestInfo() end
    DWE.PaintWheelTheme()
end

--------------------------------------------------------------------------------
-- Livres, lettres, plaques
--------------------------------------------------------------------------------
-- Les pages sont gardees en memoire au fur et a mesure (DialogueUI, s'il est installe,
-- charge tout le livre d'un coup a l'ouverture). "Page precedente" lit le cache ;
-- "Page suivante" lit le cache, ou demande la page au jeu et attend ITEM_TEXT_READY.

local bookState = {}
local function ResetBook(active, title)
    bookState = { active = active, title = title or "", pages = {}, currentPage = 1, maxPage = 0 }
    DWE.plateTranslated = nil -- (chaque stele a runes s'ouvre sur ses runes)
    DWE.plateAuto = nil
end
ResetBook(false)

local BookHasNext -- defini plus bas

local function ShowBookPage(pageNum)
    if not bookState.active then return end
    local total = #bookState.pages
    if DWE.BookLook() == "note" then
        -- Note : tout le texte d'un coup (les pages deja lues), sans numero de page.
        DWE.bookInfo = { page = 1, total = total, hasNext = false, note = true }
        if not (ItemTextHasNextPage and ItemTextHasNextPage()) then bookState.reachedEnd = true end
        DWE.SetDialogueText(bookState.title, table.concat(bookState.pages, "\n\n"))
        return
    end
    if pageNum < 1 or pageNum > total then return end
    -- Page tournee a la main (le suivi de la voix est en pause) : la voix peut suivre le lecteur.
    if DWE.bookFollowPause and pageNum ~= bookState.currentPage and DWE.VoiceToPage then DWE.VoiceToPage(pageNum) end
    bookState.currentPage = pageNum
    local hasNext = BookHasNext and BookHasNext() or false
    -- Le nombre de pages n'est connu qu'une fois la derniere atteinte (ou tout le livre charge
    -- par DialogueUI) : avant, on n'affiche que le numero de la page ("1", pas "1/1").
    if not hasNext and pageNum == total then bookState.reachedEnd = true end
    if not bookState.reachedEnd and not bookState.pages[total + 1] and total > pageNum then
        local last = total
        if ItemTextGetPage and ItemTextHasNextPage and ItemTextGetPage() == last and not ItemTextHasNextPage() then
            bookState.reachedEnd = true
        end
    end
    local title = bookState.title
    if bookState.reachedEnd then
        if total > 1 then title = title .. " (" .. pageNum .. "/" .. total .. ")" end
    elseif hasNext or pageNum > 1 then
        title = title .. " (" .. pageNum .. "/?)"
    end
    DWE.bookInfo = { page = pageNum, total = total, hasNext = hasNext }
    DWE.SetDialogueText(title, bookState.pages[pageNum] or "")
end

-- Une page suivante existe si elle est deja en memoire, ou si le jeu en annonce une apres la
-- derniere page lue. Le jeu ne parle que de SA page courante : DialogueUI la deplace quand il
-- charge le livre, donc on ne le croit que s'il est bien sur notre derniere page.
function BookHasNext()
    local cur = bookState.currentPage
    if bookState.pages[cur + 1] then return true end
    if cur < bookState.maxPage or not (ItemTextHasNextPage and ItemTextGetPage) then return false end
    return ItemTextGetPage() == cur and ItemTextHasNextPage() and true or false
end

-- Texte ecrit en HTML (certaines plaques et tombes) : la fenetre du jeu le met en forme, nous
-- n'en gardons que le texte, une ligne par paragraphe ou titre.
function DWE.PlainItemText(t)
    if type(t) ~= "string" or (issecretvalue and issecretvalue(t)) then return t end
    if not t:find("<[Hh][Tt][Mm][Ll]") and not t:find("<[Bb][Oo][Dd][Yy]") then return t end
    local centered = t:find('[Aa][Ll][Ii][Gg][Nn]%s*=%s*"?[Cc][Ee][Nn][Tt][Ee][Rr]') ~= nil
    if centered then DWE.htmlCentered = true end
    t = t:gsub("[\r\n]+", " ")
    t = t:gsub("<[Bb][Rr]%s*/?>", "\n")
    t = t:gsub("</[Hh]%d%s*>", "\n"):gsub("</[Pp]%s*>", "\n")
    t = t:gsub("<[^>]*>", "")
    t = t:gsub("&nbsp;", " "):gsub("&lt;", "<"):gsub("&gt;", ">"):gsub("&quot;", '"'):gsub("&amp;", "&")
    t = t:gsub("[ \t]+", " "):gsub(" *\n *", "\n"):gsub("\n\n\n+", "\n\n")
    return (t:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function StoreCurrentBookPage()
    local p = (ItemTextGetPage and ItemTextGetPage()) or (#bookState.pages + 1)
    if p == 1 then DWE.htmlCentered = nil end
    bookState.pages[p] = DWE.PlainItemText((ItemTextGetText and ItemTextGetText()) or "")
    if p > bookState.maxPage then bookState.maxPage = p end
    DWE.bookCentered = DWE.htmlCentered or nil
    -- Connu des la premiere page : plusieurs pages ? (decide livre ouvert / note en automatique)
    local more = ItemTextHasNextPage and ItemTextHasNextPage() and true or false
    DWE.bookInfo = { page = bookState.currentPage or 1, total = #bookState.pages, hasNext = more or nil }
    return p
end

--------------------------------------------------------------------------------
-- Quete partagee par un joueur
--------------------------------------------------------------------------------

-- Pendant une quete partagee, l'unite "questnpc" / "npc" est le joueur qui partage
-- (pour un objet qui commence une quete, c'est nous-meme : ignore).
local function GetQuestSharer()
    for _, unit in ipairs({ "questnpc", "npc" }) do
        local ok, isOther = pcall(function()
            return UnitExists(unit) and UnitIsPlayer(unit) and not UnitIsUnit(unit, "player") and true or false
        end)
        if ok and isOther == true then
            local okN, name = pcall(UnitName, unit)
            if not (okN and type(name) == "string" and name ~= "") then name = nil end
            if name and issecretvalue and issecretvalue(name) then name = nil end
            local okC, _, class = pcall(UnitClass, unit)
            if not okC or type(class) ~= "string" or (issecretvalue and issecretvalue(class)) then class = nil end
            name = name or (QuestFrameNpcNameText and NonEmpty(QuestFrameNpcNameText:GetText()))
            if name then return { unit = unit, name = name, class = class } end
        end
    end
end

--------------------------------------------------------------------------------
-- Texte du popup
--------------------------------------------------------------------------------

-- Spoken est-il en train de lire ce texte ? (meme debut, sans ponctuation ni casse)
function DWE.SpokenReading(body)
    local api = rawget(_G, "Spoken")
    if type(body) ~= "string" or type(api) ~= "table" or type(api.GetNowPlaying) ~= "function" then return false end
    local ok, clip = pcall(api.GetNowPlaying, api)
    if not ok or type(clip) ~= "table" or clip.textOnly then return false end
    local okP, paused = pcall(api.IsPaused, api)
    if okP and paused then return false end
    local present = type(clip.present) == "table" and clip.present or {}
    local said = present.transcript or clip.text
    if type(said) ~= "string" or (issecretvalue and (issecretvalue(said) or issecretvalue(body))) then return false end
    local function norm(x) return (x:lower():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("[%s%p%c]", "")) end
    local a, b = norm(said), norm(body)
    local n = math.min(24, #a, #b)
    if n < 6 then return false end
    -- Spoken lit un long texte de quete paragraphe par paragraphe : la voix peut lire la suite
    -- du texte, pas seulement son debut.
    return b:find(a:sub(1, n), 1, true) ~= nil or a:find(b:sub(1, n), 1, true) ~= nil
end
-- Delai maximal (secondes) entre la fin de la quete et la salutation rouverte par le jeu.
DWE.QUEST_HOLD_REOPEN = 1.5
local function UpdateDialogueText(event)
    DWE.heldWatch = nil -- nouveau texte : on ne surveille plus l'ancien
    local npcName = NonEmpty(UnitName("npc")) or NonEmpty(UnitName("target")) or ""
    local questTitle = GetTitleText and NonEmpty(GetTitleText())
    local header, body = npcName, nil

    if event == "GOSSIP_SHOW" then
        body = C_GossipInfo and C_GossipInfo.GetText and C_GossipInfo.GetText()
        -- (gardee pour la fenetre du maitre de guilde, qui n'a pas de texte a elle)
        DWE.lastGossip = { npc = DWE.NpcGUID(), body = body }
    elseif event == "GUILD_REGISTRAR_SHOW" then
        body = GuildRegistrarText and GuildRegistrarText.GetText and GuildRegistrarText:GetText()
        local last = DWE.lastGossip
        if (body == nil or body == "") and last and last.npc == DWE.NpcGUID() then body = last.body end
        body = body or ""
    elseif event == "TAXI_SHOW" then
        body = DWE.FlightTalkLine and DWE.FlightTalkLine() or ""
    elseif event == "QUEST_GREETING" then
        body = GetGreetingText and GetGreetingText()
    elseif event == "QUEST_DETAIL" then
        header, body = questTitle or npcName, GetQuestText and GetQuestText()
    elseif event == "QUEST_PROGRESS" then
        header, body = questTitle or npcName, GetProgressText and GetProgressText()
    elseif event == "QUEST_COMPLETE" then
        header, body = questTitle or npcName, GetRewardText and GetRewardText()
    end

    if body == nil or body == "" then
        local blizz = (GossipGreetingText and GossipGreetingText:GetText()) or (GreetingText and GreetingText:GetText())
        body = blizz or ""
    end
    -- Le texte d'une quete (dit une seule fois) passe avant la salutation habituelle du PNJ que
    -- le jeu rouvre juste apres : on la saute une fois, le temps de lire la quete.
    local now = GetTime and GetTime() or 0
    local quest = event == "QUEST_DETAIL" or event == "QUEST_PROGRESS" or event == "QUEST_COMPLETE"
    if quest and type(body) == "string" and not (issecretvalue and issecretvalue(body)) and body ~= "" then
        DWE.questHold = { untilT = now + math.min(40, 3 + #body * 0.065), header = header, body = body,
            npc = DWE.NpcGUID() }
    elseif (event == "GOSSIP_SHOW" or event == "QUEST_GREETING") and DWE.questHold then
        local hold = DWE.questHold
        DWE.questHold = nil
        -- Seulement pour le meme PNJ : sinon un autre PNJ "parlait" avec la quete du precedent.
        local npc = DWE.NpcGUID()
        -- (Sans fin de quete notee, on ne garde rien : le jeu ne signale pas toujours qu'on s'est
        -- eloigne de la fenetre de quete.)
        -- (Seulement sans voix : si une voix lisait la quete, c'est elle qui decide, voir plus bas.)
        -- (hold.kept : deja garde sur cet ecran ; le jeu le redessine parfois juste apres, et sans
        -- voix la quete laissait place a l'accueil vide en pleine ecriture, bulle riquiqui, 30/11)
        local quick = not hold.voiced and now < hold.untilT
            and (hold.kept or (hold.closedAt and (now - hold.closedAt) < DWE.QUEST_HOLD_REOPEN))
        -- ... ou la voix lit encore ce texte de quete : on le garde, la bulle suit la voix.
        if hold.npc and npc == hold.npc and (quick or DWE.SpokenReading(hold.body)) then
            -- Quand la voix aura fini ce texte de quete, la bulle passera a la salutation.
            DWE.WatchHeldQuest(hold, header, body)
            header, body = hold.header, hold.body
            -- Gardee pour les retours suivants (on peut repartir et revenir plusieurs fois pendant
            -- que la voix lit) ; ensuite, seule la voix decide (plus de "retour rapide").
            if quick then hold.kept = true end
            hold.closedAt = nil
            DWE.questHold = hold
        end
    end
    DWE.SetDialogueText(header, body)
end

-- Texte de quete garde a la place de la salutation : des que Spoken a fini de le lire (et passe
-- par exemple a la salutation, option "Read NPC Chat After Quests"), la bulle affiche la
-- salutation. Seulement si la voix a bien lu ce texte : sans voix, rien ne change.
DWE.HELD_WATCH_STEP, DWE.HELD_WATCH_MAX = 0.25, 120
function DWE.WatchHeldQuest(hold, header, body)
    DWE.heldWatch = nil
    if type(rawget(_G, "Spoken")) ~= "table" or not (C_Timer and C_Timer.After) then return end
    if type(body) ~= "string" or (issecretvalue and issecretvalue(body)) or body == "" then return end
    local w = { quest = hold.body, header = header, body = body, npc = hold.npc,
        heard = DWE.SpokenReading(hold.body), startT = GetTime and GetTime() or 0 }
    DWE.heldWatch = w
    local function Check()
        if DWE.heldWatch ~= w then return end
        local now = GetTime and GetTime() or 0
        local npc = DWE.NpcGUID()
        if npc ~= w.npc or now - w.startT > DWE.HELD_WATCH_MAX then DWE.heldWatch = nil return end
        local api = rawget(_G, "Spoken")
        local okP, paused = pcall(function() return api.IsPaused(api) end)
        if DWE.SpokenReading(w.quest) then
            w.heard = true
        elseif w.heard and not (okP and paused) then
            DWE.heldWatch = nil
            DWE.SetDialogueText(w.header, w.body)
            return
        end
        C_Timer.After(DWE.HELD_WATCH_STEP, Check)
    end
    C_Timer.After(DWE.HELD_WATCH_STEP, Check)
end

--------------------------------------------------------------------------------
-- Choix de la roue
--------------------------------------------------------------------------------

local function AddOption(opt)
    table.insert(DWE.currentOptions, opt)
end

local function BuildGossipOptions()
    if not C_GossipInfo then return end
    for _, q in ipairs(C_GossipInfo.GetAvailableQuests and C_GossipInfo.GetAvailableQuests() or {}) do
        local qID = q.questID
        AddOption({
            isQuest = true, qID = qID, questKind = "avail",
            icon = IsKnownRepeatable(q) and ICON_QUEST_REPEATABLE or ICON_QUEST_AVAIL,
            rawLabel = q.title or "?",
            action = function() C_GossipInfo.SelectAvailableQuest(qID) end,
        })
    end
    for _, q in ipairs(C_GossipInfo.GetActiveQuests and C_GossipInfo.GetActiveQuests() or {}) do
        local qID = q.questID
        AddOption({
            isQuest = true, qID = qID, questKind = "active",
            icon = IsQuestDone(q) and ICON_QUEST_ACTIVE or ICON_QUEST_INCOMPLETE,
            rawLabel = q.title or "?",
            action = function() C_GossipInfo.SelectActiveQuest(qID) end,
        })
    end
    for idx, info in ipairs(C_GossipInfo.GetOptions and C_GossipInfo.GetOptions() or {}) do
        local optionID = info.gossipOptionID or idx
        AddOption({
            icon = GetGossipIcon(info.icon or info.type),
            rawLabel = info.name or "?",
            action = function() C_GossipInfo.SelectOption(optionID) end,
        })
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0, SyncIconsFromGossipFrame)
        C_Timer.After(0.05, SyncIconsFromGossipFrame)
    end
end

local function BuildGreetingOptions()
    for i = 1, (GetNumAvailableQuests and GetNumAvailableQuests() or 0) do
        local isRep = GetAvailableQuestInfo and select(3, GetAvailableQuestInfo(i))
        AddOption({
            isQuest = true,
            icon = isRep and ICON_QUEST_REPEATABLE or ICON_QUEST_AVAIL,
            rawLabel = (GetAvailableTitle and GetAvailableTitle(i)) or "?",
            action = function() SelectAvailableQuest(i) end,
        })
    end
    for i = 1, (GetNumActiveQuests and GetNumActiveQuests() or 0) do
        local title, isDone = GetActiveTitle(i)
        if isDone == nil and GetActiveQuestID and C_QuestLog and C_QuestLog.IsComplete then
            local qID = GetActiveQuestID(i)
            isDone = qID and C_QuestLog.IsComplete(qID)
        end
        AddOption({
            isQuest = true,
            icon = isDone and ICON_QUEST_ACTIVE or ICON_QUEST_INCOMPLETE,
            rawLabel = title or "?",
            action = function() SelectActiveQuest(i) end,
        })
    end
end

local DisableKeys -- defini plus bas
local BuildOptions

local function BuildBookOptions()
    if not DWE.TextWanted() then return end
    -- Voix, suivi de la voix, surbrillance, animation : dans le menu du marque-page (en haut a
    -- droite du livre). En bas : seulement tourner les pages et fermer.
    if DWE.BookLook() == "note" then return end -- la note defile, pas de pages
    -- Livre reduit : une page du jeu peut s'etaler sur plusieurs doubles pages (sous-pages),
    -- tournees d'abord.
    if bookState.currentPage > 1 or DWE.BookSubCan(-1) then
        AddOption({ icon = ICON_PREV_PAGE, rawLabel = L.PREV_PAGE, action = function()
            bookState.lastBtn = "prev"
            DWE.bookFollowPause = true -- page tournee a la main : on ne suit plus la voix pour cette page
            DWE.bookResumeHold = nil
            if DWE.BookSubStep(-1) then
                -- sous-page precedente
            elseif bookState.currentPage > 1 then
                DWE.BookSubWantLast()
                ShowBookPage(bookState.currentPage - 1)
            end
            BuildOptions("ITEM_TEXT_CACHED", true)
            DWE.UpdateVisuals()
        end })
    end
    if BookHasNext() or DWE.BookSubCan(1) then
        AddOption({ icon = ICON_NEXT_PAGE, rawLabel = L.NEXT_PAGE, action = function()
            bookState.lastBtn = "next"
            DWE.bookFollowPause = true
            DWE.bookResumeHold = nil
            if DWE.BookSubStep(1) then
                BuildOptions("ITEM_TEXT_CACHED", true)
                DWE.UpdateVisuals()
            elseif bookState.pages[bookState.currentPage + 1] then
                ShowBookPage(bookState.currentPage + 1)
                BuildOptions("ITEM_TEXT_CACHED")
            elseif ItemTextNextPage then
                bookState.awaitNext = true
                ItemTextNextPage()
            end
        end })
    end
end

-- Livre ouvert lu par Spoken : il tourne ses pages avec la voix (option "suivre la voix").
-- `text` = la page que Spoken lit, `share` = ou en est la voix dans cette page (0..1).
-- Une page tournee a la main suspend le suivi jusqu'a la page lue suivante.
-- Aller a la page `n` du jeu : en memoire, ou la suivante demandee au jeu (comme "Page suivante").
function DWE.BookGoTo(n)
    if not (n and bookState.active) or n == bookState.currentPage then return false end
    if bookState.pages[n] then
        ShowBookPage(n)
    elseif n == bookState.currentPage + 1 and BookHasNext() and ItemTextNextPage then
        if bookState.awaitNext then return true end
        bookState.awaitNext = true
        ItemTextNextPage()
        return true
    elseif n > bookState.currentPage + 1 and BookHasNext() and ItemTextNextPage then
        -- Page plus loin que celles deja chargees (livre rouvert pendant que la voix le lit) :
        -- on demande les pages au jeu une a une jusqu'a elle, comme pour le marque-page.
        if bookState.awaitNext or bookState.resumeTo then return true end
        bookState.resumeTo = n
        DWE.BookResumeStep()
        return true
    else
        return false
    end
    BuildOptions("ITEM_TEXT_CACHED", true)
    DWE.UpdateVisuals()
    return true
end
local function FollowOn()
    return DialogueWheelE_BookAutoScroll ~= false and not DWE.bookFollowPause and bookState.active
        and DWE.BookLook() == "book"
end
-- `number` = numero de la page lue (Spoken Readables), sinon reconnue a son texte.
function DWE.BookFollow(text, share, number)
    local function BareText(t) return (string.gsub(string.lower(t or ""), "[%s%p\128-\255]", "")) end
    if not (FollowOn() or (DWE.bookResumeHold and bookState.active)) then return end
    local found = number
    if not found and type(text) == "string" then
        local key = BareText(text):sub(1, 40)
        if key ~= "" then
            for p, page in pairs(bookState.pages) do
                if BareText(page):sub(1, 40) == key then found = p break end
            end
        end
    end
    if not found then return end
    -- Livre rouvert au marque-page : tant que la voix n'y est pas, elle ne tire pas le livre ailleurs.
    if DWE.bookResumeHold then
        if found ~= DWE.bookResumeHold then
            -- La voix a demarre ailleurs (souvent page 1) : on la renvoie a la page marquee.
            local now = GetTime and GetTime() or 0
            if now - (DWE.resumeRedirectAt or 0) > 1.5 then
                DWE.resumeRedirectAt = now
                DWE.SpokenGoPage(DWE.bookResumeHold)
            end
            return
        end
        DWE.bookResumeHold = nil
    end
    if not FollowOn() then return end
    if found ~= bookState.currentPage then
        DWE.BookGoTo(found)
        return
    end
    -- Page du jeu etalee sur plusieurs doubles pages : celle ou en est la voix.
    local st = DWE.bookSub
    local n = st and st.spreads and #st.spreads or 0
    if n < 2 or not share then return end
    local total, sizes = 0, {}
    for i, sp in ipairs(st.spreads) do
        sizes[i] = #(sp[1] or "") + #(sp[2] or "") + 1
        total = total + sizes[i]
    end
    local at, acc, want = share * total, 0, n
    for i = 1, n do
        acc = acc + sizes[i]
        if at <= acc then want = i break end
    end
    if want ~= st.index then
        st.index = want
        DWE.UpdateTextPanelVisuals()
        BuildOptions("ITEM_TEXT_CACHED", true)
        DWE.UpdateVisuals()
    end
end
-- La voix a fini la page affichee : on tourne. Si Spoken ne lit qu'une page a la fois, c'est
-- ce qui lui fait lire la suivante (il lit la page que le jeu ouvre).
function DWE.BookPageDone(number)
    if DWE.bookResumeHold or not FollowOn() or not DWE.choiceBox:IsShown() then return end
    if number and number ~= bookState.currentPage then return end
    DWE.BookGoTo(bookState.currentPage + 1)
end

-- Marque-page pose par le joueur (par personnage, un par livre, reconnu a son titre).
-- Renvoie la cle du livre, la page affichee et la page marquee (ou nil).
function DWE.BookmarkInfo()
    if not bookState.active or DWE.BookLook() == "note" then return nil end
    local k = DWE.BookKey(bookState.title)
    if not k then return nil end
    local t = rawget(_G, "DialogueWheelE_Bookmarks")
    return k, bookState.currentPage, type(t) == "table" and t[k] or nil
end
-- Marque la page affichee, ou retire le marque-page s'il y est deja.
function DWE.BookmarkToggle()
    local k, cur, saved = DWE.BookmarkInfo()
    if not k then return end
    if type(DialogueWheelE_Bookmarks) ~= "table" then DialogueWheelE_Bookmarks = {} end
    DialogueWheelE_Bookmarks[k] = (saved ~= cur) and cur or nil
    if DWE.UpdateRibbonMark then DWE.UpdateRibbonMark() end
end
-- A l'ouverture d'un livre marque : on demande au jeu les pages une a une jusqu'a la page
-- marquee (sans les afficher). Renvoie true tant qu'une page est en route.
function DWE.BookResumeStep()
    local want = bookState.resumeTo
    if not want then return false end
    if DWE.BookLook() == "note" then bookState.resumeTo = nil return false end
    if bookState.pages[want] then
        bookState.currentPage = want
        bookState.resumeTo = nil
        DWE.BookResumeVoice()
        return false
    end
    if BookHasNext() and ItemTextNextPage and ItemTextGetPage and ItemTextGetPage() == bookState.currentPage then
        bookState.awaitNext = true
        ItemTextNextPage()
        return true
    end
    bookState.resumeTo = nil -- le livre n'a plus autant de pages : on reste ou on est
    DWE.bookResumeHold = nil
    return false
end
-- Spoken a commence le livre a la page 1 : il reprend a la page marquee. Si la voix demarre
-- plus tard (file d'attente, conversation), BookFollow la renvoie a la page marquee.
function DWE.BookResumeVoice()
    local want = bookState.currentPage
    C_Timer.After(0.1, function()
        if DWE.bookResumeHold == want then DWE.SpokenGoPage(want) end
    end)
end

-- Fait lire a Spoken la page `n` du livre ouvert (s'il lit ce livre). Renvoie true si relance.
function DWE.SpokenGoPage(n)
    -- Spoken avec GetBookPage / ReadBookFrom (#1398) : sans passer par Spoken Readables.
    local sp = rawget(_G, "Spoken")
    -- Livre de la bibliotheque : il n'est pas dans la fenetre du jeu, on nomme le livre.
    local libId = DWE.LibrarySpokenId and DWE.LibrarySpokenId()
    if n and libId and type(sp) == "table" and type(sp.ReadBookFrom) == "function" and type(sp.IsReadingBook) == "function" then
        local focus = DWE.SpokenFocus
        if focus and focus.bookMuted then return false end
        local okR, reading = pcall(sp.IsReadingBook, sp, libId)
        if not (okR and reading) then return false end
        local q = type(sp.GetQueue) == "function" and select(2, pcall(sp.GetQueue, sp))
        local head = type(q) == "table" and q[1]
        if type(head) == "table" and type(head.book) == "table" and head.book.id == libId and head.book.page == n then return false end
        local okP, count = pcall(sp.ReadBookFrom, sp, n, libId)
        return okP and (tonumber(count) or 0) > 0
    end
    if n and type(sp) == "table" and type(sp.GetBookPage) == "function" and type(sp.ReadBookFrom) == "function" then
        local focus = DWE.SpokenFocus
        if focus and focus.bookMuted then return false end
        local ok, open = pcall(sp.GetBookPage, sp)
        if not (ok and type(open) == "table" and open.reading) then return false end -- la voix ne lit pas ce livre
        local q = type(sp.GetQueue) == "function" and select(2, pcall(sp.GetQueue, sp))
        local head = type(q) == "table" and q[1]
        if type(head) == "table" and type(head.book) == "table" and head.book.id == open.book and head.book.page == n then return false end -- deja lue
        local okR, count = pcall(sp.ReadBookFrom, sp, n, open.book)
        return okR and (tonumber(count) or 0) > 0
    end
    local sr = rawget(_G, "SpokenReadables")
    if not n or type(sr) ~= "table" or not (sr.PageOnScreen and sr.PlaceOf and sr.BookOf and sr.IsNarrating
        and sr.StopReading and sr.PlayFrom) then return false end
    local focus = DWE.SpokenFocus
    if focus and focus.bookMuted then return false end
    local ok, id = pcall(sr.PageOnScreen, sr)
    if not ok or not id then return false end
    local ok2, place = pcall(sr.PlaceOf, sr, id)
    if not ok2 or not place then return false end
    local ok3, reading = pcall(sr.IsNarrating, sr, place)
    if not (ok3 and reading) then return false end -- la voix ne lit pas ce livre
    local ok4, book = pcall(sr.BookOf, sr, id)
    local target = ok4 and type(book) == "table" and type(book.pages) == "table" and book.pages[n]
    if not target then return false end
    local sp = rawget(_G, "Spoken")
    local q = type(sp) == "table" and sp.GetQueue and select(2, pcall(sp.GetQueue, sp))
    if type(q) == "table" and q[1] and q[1].pageId == target then return false end -- deja lue
    pcall(sr.StopReading, sr, place)
    pcall(sr.PlayFrom, sr, target, true)
    return true
end

-- Option "la voix suit mes pages" : le joueur a tourne la page d'un livre que Spoken lit ;
-- apres un court instant (plusieurs pages tournees d'affilee : seule la derniere compte),
-- Spoken reprend la lecture a cette page.
function DWE.VoiceToPage(n)
    if DialogueWheelE_BookVoiceTurn ~= true or not n then return end -- option decochee par defaut
    DWE.voiceTurnToken = (DWE.voiceTurnToken or 0) + 1
    local token = DWE.voiceTurnToken
    C_Timer.After(0.35, function()
        if token ~= DWE.voiceTurnToken or not bookState.active or bookState.currentPage ~= n then return end
        DWE.SpokenGoPage(n)
    end)
end

-- Le menu du marque-page a change un reglage : boutons et affichage a jour.
function DWE.RefreshBookOptions()
    BuildOptions("ITEM_TEXT_CACHED", true)
    DWE.UpdateVisuals()
end

local BOOK_EVENTS = { ITEM_TEXT_BEGIN = true, ITEM_TEXT_READY = true, ITEM_TEXT_CACHED = true }

-- Le decoupage en sous-pages a change (livre redimensionne, nouvelle page) : boutons a jour.
function DWE.OnBookSubChanged()
    if bookState.active and DWE.bookMode and DWE.choiceBox:IsShown() and DWE.BookByAddon() then
        BuildOptions("ITEM_TEXT_CACHED", true)
        DWE.UpdateVisuals()
    end
end

-- (Re)construit la roue pour `event`. keepSelection : garder le choix surligne actuel.
function BuildOptions(event, keepSelection)
    local previous = keepSelection and DWE.currentOptions[DWE.selectedIndex]
    local previousLabel = previous and previous.rawLabel

    if not BOOK_EVENTS[event] then UpdateDialogueText(event) end
    DWE.currentOptions = {}

    local isBook = BOOK_EVENTS[event] and DWE.BookByAddon()
    -- Bouton "Spoken" : bascule entre le texte de l'addon et la fenetre de Spoken. Sans Spoken,
    -- pas de bouton (et le texte de l'addon reste affiche).
    -- (1.5.5) Plus de choix "Spoken" dans la roue : un petit bouton dans son coin (option).
    local hasSpoken = DWE.SpokenFocus and DWE.SpokenFocus.Available()
    local spokenButton = hasSpoken and DialogueWheelE_SpokenButton == true
    -- Le dernier choix (bulle ou lecteur Spoken) est garde, meme bouton cache : on peut garder
    -- la roue + le lecteur Spoken en permanence, sans bouton a l'ecran. Sans Spoken, la bulle.
    if not hasSpoken and DialogueWheelE_ShowText ~= true then DialogueWheelE_ShowText = true end
    DWE.spokenToggleWanted = spokenButton and not isBook and not DWE.ConvToDUI() or false
    if DWE.UpdateSpokenToggle then DWE.UpdateSpokenToggle() end

    if event == "GOSSIP_SHOW" then
        BuildGossipOptions()
    elseif event == "GUILD_REGISTRAR_SHOW" then
        DWE.BuildRegistrarOptions(AddOption)
    elseif event == "TAXI_SHOW" then
        if DWE.BuildFlightOptions then DWE.BuildFlightOptions(AddOption) end
    elseif event == "QUEST_GREETING" then
        BuildGreetingOptions()
    elseif event == "QUEST_DETAIL" then
        local isRep = (QuestIsDaily and QuestIsDaily()) or (QuestIsWeekly and QuestIsWeekly())
        AddOption({ icon = isRep and ICON_QUEST_DAILY or ICON_QUEST_AVAIL, rawLabel = L.ACCEPT, action = AcceptQuest })
    elseif event == "QUEST_PROGRESS" then
        if (not IsQuestCompletable) or IsQuestCompletable() then
            -- Plusieurs recompenses au choix : "Continuer" reste grise tant qu'aucune n'est choisie.
            local logData = GetQuestID and GetQuestLogDataForProgress(GetQuestID())
            local needsPick = logData and #logData.choices > 1 and not DWE.selectedRewardIndex
                and not DWE.ConvToDUI() -- theme DialogueUI : le choix se fait sur l'ecran final
            -- Toujours deux temps, comme chez Blizzard : "Continuer" ici, puis l'ecran final avec
            -- le texte de fin de quete, et "Terminer la quete" la (Nearyn 10/12 : sans Spoken, la
            -- quete se rendait d'ici et le texte de fin sautait, signale par schtifu).
            AddOption({
                isCompleteBtn = true,
                icon = needsPick and ICON_QUEST_INCOMPLETE or ICON_QUEST_ACTIVE,
                rawLabel = L.CONTINUE,
                disabled = needsPick,
                action = function()
                    DWE.autoReward = { questID = GetQuestID and GetQuestID() or 0, index = DWE.selectedRewardIndex }
                    CompleteQuest()
                end,
            })
        else
            AddOption({ icon = ICON_QUEST_INCOMPLETE, rawLabel = L.INCOMPLETE, disabled = true })
        end
    elseif event == "QUEST_COMPLETE" then
        -- Recompense choisie a l'etape "Continuer" : on la reprend.
        local memo = DWE.rewardMemory
        if not DWE.selectedRewardIndex and memo and GetQuestID and memo.questID == GetQuestID() then
            DWE.selectedRewardIndex = memo.index
        end
        local numChoices = GetNumQuestChoices and GetNumQuestChoices() or 0
        local needsPick = numChoices > 1 and not DWE.selectedRewardIndex
        -- Theme DialogueUI : les recompenses se choisissent sur le parchemin (souris). A la
        -- manette, le parchemin n'est pas atteignable : elles sont aussi dans la roue.
        if DWE.ConvToDUI() and numChoices > 1 and DWE.GamePadOn and DWE.GamePadOn() then
            for i = 1, numChoices do
                local name, tex = GetQuestItemInfo("choice", i)
                AddOption({
                    icon = tex or ICON_QUEST_ACTIVE,
                    rewardIdx = i, rewardName = name or ("#" .. i),
                    rawLabel = (DWE.selectedRewardIndex == i and "> " or "") .. (name or ("#" .. i)),
                    action = function()
                        DWE.selectedRewardIndex = i
                        local q = rawget(_G, "DUIQuestFrame")
                        if q and q.SelectRewardChoice then pcall(q.SelectRewardChoice, q, i) end
                        if DWE.OnRewardSelected then DWE.OnRewardSelected() end
                    end,
                })
            end
        end
        AddOption({
            isCompleteBtn = true,
            icon = needsPick and ICON_QUEST_INCOMPLETE or ICON_QUEST_ACTIVE,
            rawLabel = L.COMPLETE,
            disabled = needsPick,
            action = function() GetQuestReward(DWE.selectedRewardIndex or 1) end,
        })
    elseif BOOK_EVENTS[event] then
        BuildBookOptions()
    end

    -- Stele gravee de runes : "Traduire" montre le texte, "Original" revient aux runes.
    if isBook and DWE.PlateHasRunes and DWE.PlateHasRunes() and (DWE.PlateRunesShown() or DWE.plateTranslated) and not DWE.plateAuto then
        local shown = DWE.PlateRunesShown()
        AddOption({
            icon = "Interface\\Icons\\INV_Misc_Book_11",
            rawLabel = shown and (L.RUNE_TRANSLATE or "Translate") or (L.RUNE_ORIGINAL or "Original"),
            action = function()
                if DWE.plateAuto then return end -- (Spoken l'a deja traduite)
                DWE.plateTranslated = DWE.PlateRunesShown() or nil
                local o = DWE.currentOptions[DWE.selectedIndex]
                if o then o.rawLabel = DWE.plateTranslated and (L.RUNE_ORIGINAL or "Original") or (L.RUNE_TRANSLATE or "Translate") end
                if DWE.runeFX then if DWE.runeFX.active then DWE.runeFX.Stop(false) end; DWE.runeFX.ClearKept() end
                if DWE.UpdateTextPanelVisuals then DWE.UpdateTextPanelVisuals() end
                if DWE.UpdateVisuals then DWE.UpdateVisuals() end
                -- (les runes s'illuminent puis laissent place au texte)
                if DWE.plateTranslated and DWE.RuneTranslateFX then DWE.RuneTranslateFX() end
            end,
        })
    end
    AddOption({
        isGoodbye = true,
        icon = ICON_GOODBYE,
        rawLabel = isBook and (rawget(_G, "CLOSE") or L.BOOK_CLOSE) or L.GOODBYE,
        action = function()
            DWE.CloseAllDialogue()
            DisableKeys()
        end,
    })

    -- Choix surligne : le precedent si demande, sinon le bouton de page utilise, sinon le
    -- premier choix utile apres "Dialogue".
    DWE.selectedIndex = 1
    DWE.wheelFirst = 1
    DWE.scrollSnap = true
    local want = previousLabel
    if not want and bookState.active and bookState.lastBtn then
        want = (bookState.lastBtn == "prev") and L.PREV_PAGE or L.NEXT_PAGE
    end
    local found = false
    if want then
        for i, opt in ipairs(DWE.currentOptions) do
            if opt.rawLabel == want and not opt.disabled then DWE.selectedIndex, found = i, true break end
        end
    end
    if not found then
        local from = (DWE.currentOptions[1] and DWE.currentOptions[1].isDialogueToggle) and 2 or 1
        for i = from, #DWE.currentOptions do
            if not DWE.currentOptions[i].disabled then DWE.selectedIndex = i break end
        end
    end

    for i = 1, #DWE.currentOptions do DWE.GetRow(i) end
    DWE.wheelWantsPreview = QUEST_EVENTS[event] or false
    DWE.itemRetry = 0
    DWE.UpdateVisuals()
    DWE.SetQuestSharer(event == "QUEST_DETAIL" and GetQuestSharer() or nil)
    UpdatePreview(event)
    -- A l'ouverture, les polices ne sont pas toujours pretes : un choix sur deux lignes peut etre
    -- mesure trop bas (texte qui deborde de sa bulle). Une deuxieme mise en page, a l'image
    -- suivante puis un peu apres, remet les hauteurs justes.
    DWE.builtAt = GetTime and GetTime() or 0
    if C_Timer and C_Timer.After then
        local function again() if DWE.choiceBox:IsShown() then DWE.UpdateVisuals() end end
        C_Timer.After(0, again)
        C_Timer.After(0.15, again)
    end
end

-- Recalcule l'apercu (apres un changement de theme : ses couleurs en dependent).
function DWE.RefreshPreview()
    UpdatePreview(DWE.lastQuestEvent)
end

-- Bascule popup / parchemin DialogueUI pendant un livre : les boutons de page changent.
function DWE.OnToggleBookView()
    if bookState.active then
        BuildOptions("ITEM_TEXT_CACHED")
        DWE.selectedIndex = 1
    end
end

function DWE.OnRewardSelected()
    -- Retenu pour l'ecran final de la meme quete (meme ordre des recompenses).
    DWE.rewardMemory = { questID = GetQuestID and GetQuestID() or 0, index = DWE.selectedRewardIndex }
    DWE.RefreshRewardSelection()
    for _, opt in ipairs(DWE.currentOptions) do
        if opt.rewardIdx then
            opt.rawLabel = (opt.rewardIdx == DWE.selectedRewardIndex and "> " or "") .. opt.rewardName
        end
    end
    for i, opt in ipairs(DWE.currentOptions) do
        if opt.isCompleteBtn then
            opt.disabled = false
            opt.icon = ICON_QUEST_ACTIVE
            DWE.selectedIndex = i
            break
        end
    end
    DWE.UpdateVisuals()
end

--------------------------------------------------------------------------------
-- Raccourcis clavier (actifs seulement pendant un dialogue, jamais en combat)
--------------------------------------------------------------------------------

local btnUp = CreateFrame("Button", "DWE_WheelUpBtn", UIParent)
local btnDown = CreateFrame("Button", "DWE_WheelDownBtn", UIParent)
local btnSelect = CreateFrame("Button", "DWE_SelectBtn", UIParent)
local btnToggleText = CreateFrame("Button", "DWE_ToggleTextKeyBtn", UIParent)

-- Molette : change de choix ; avec un clic de souris maintenu, zoome la camera.
local function MouseHeld()
    return IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton")
end
btnUp:SetScript("OnClick", function()
    if MouseHeld() then CameraZoomIn(1) elseif not DWE.NoteScrollBy(1) then DWE.WheelStep(-1) end
end)
btnDown:SetScript("OnClick", function()
    if MouseHeld() then CameraZoomOut(1) elseif not DWE.NoteScrollBy(-1) then DWE.WheelStep(1) end
end)
btnSelect:SetScript("OnClick", function()
    local opt = DWE.currentOptions[DWE.selectedIndex]
    if opt and not opt.disabled and opt.action then
        if DWE.LagMark then DWE.LagMark(opt.rawLabel or opt.label) end
        opt.action()
    end
end)
btnToggleText:SetScript("OnClick", function() DWE.ToggleDialogueText() end)

-- Touches 1 a 9 (et pave numerique) : choisissent directement le choix de ce rang dans la roue,
-- comme dans DialogueUI. Seulement pendant une conversation (pas dans un livre), jamais en combat.
for i = 1, 9 do
    local b = CreateFrame("Button", "DWE_NumBtn" .. i, UIParent)
    b:SetScript("OnClick", function()
        local idx = DWE.ChoiceForNumber and DWE.ChoiceForNumber(i) or i
        local opt = DWE.currentOptions and DWE.currentOptions[idx]
        if not opt or opt.disabled or not opt.action then return end
        if DWE.ChoiceNumber and DWE.ChoiceNumber(idx) ~= i then return end
        DWE.selectedIndex = idx
        if DWE.LagMark then DWE.LagMark(opt.rawLabel or opt.label) end
        opt.action()
    end)
end

-- Bouton de bascule bulle / lecteur Spoken : toujours au meme endroit, le coin haut droit de la
-- roue (elle reste a l'ecran dans les deux cas). Discret au repos, net au survol.
do
    local b = CreateFrame("Button", "StorytaleSpokenToggle", DWE.choiceBox)
    b:SetSize(22, 22)
    b:SetFrameStrata(DWE.choiceBox:GetFrameStrata())
    DWE.spokenToggleBtn = b
    b:SetFrameLevel(DWE.choiceBox:GetFrameLevel() + 10)
    -- Icone dans le cercle de l'anneau (comme le bouton de file d'attente Spoken), rognee en rond :
    -- une icone d'objet carree deborderait de l'anneau.
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(16, 16)
    b.icon:SetPoint("CENTER", 0, 1)
    if b.CreateMaskTexture then
        local mask = b:CreateMaskTexture()
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(b.icon)
        b.icon:AddMaskTexture(mask)
    end
    b.ring = b:CreateTexture(nil, "OVERLAY")
    b.ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    b.ring:SetSize(40, 40)
    b.ring:SetPoint("TOPLEFT", -2, 2)
    b:Hide()
    local function Paint()
        -- Bulle a l'ecran : un livre (ouvre le lecteur Spoken, comme sa file d'attente) ; lecteur
        -- Spoken : l'icone de la bulle. Pas de haut-parleur : c'est le bouton "couper ce PNJ" de Spoken.
        if DialogueWheelE_ShowText == true then
            b.icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
            b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) -- icone d'objet : on rogne son cadre
        else
            b.icon:SetTexture(GOSSIP_ICONS.gossip)
            b.icon:SetTexCoord(0, 1, 0, 1)
        end
        -- (pas IsMouseOver : la roue suit une plaque de nom, zone protegee du jeu)
        b:SetAlpha(b.dweHover and 1 or 0.6)
    end
    function DWE.UpdateSpokenToggle()
        local want = DWE.spokenToggleWanted and DWE.choiceBox:IsShown()
        if not want then b:Hide() return end
        b:ClearAllPoints()
        b:SetPoint("BOTTOMRIGHT", DWE.choiceBox, "TOPRIGHT", 0, 4)
        Paint()
        b:Show()
    end
    b:SetScript("OnClick", function()
        DWE.ToggleDialogueText()
        Paint()
    end)
    b:SetScript("OnEnter", function(self)
        self.dweHover = true
        self:SetAlpha(1)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.TEXT_BTN)
        local key = DWE.GetToggleKey and DWE.GetToggleKey()
        if key then GameTooltip:AddLine(L.KEY_TOGGLE .. " " .. key, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self) self.dweHover = nil; self:SetAlpha(0.6); GameTooltip:Hide() end)
    DWE.spokenToggle = b
    -- La roue s'affiche apres avoir ete construite : le bouton suit.
    DWE.choiceBox:HookScript("OnShow", function() DWE.UpdateSpokenToggle() end)
    if hooksecurefunc then hooksecurefunc(DWE, "ToggleDialogueText", function() if b:IsShown() then Paint() end end) end
end

-- Manette : boutons dedies (fermer, page precedente/suivante). Croix haut/bas et A
-- reutilisent les boutons de la molette et de la selection ci-dessus.
-- Croix haut/bas : comme la molette, mais au bout de la liste on repart directement a l'autre
-- bout (pas de "butee" : elle sert a la molette, qui a de l'elan).
local function PadStep(d)
    -- Haut/bas reviennent a la roue : la fiche de l'objet vise a gauche/droite se ferme.
    if DWE.PadRewardClear then DWE.PadRewardClear() end
    if DWE.NoteScrollBy(-d) then return end
    DWE.StepSelection(d)
end
CreateFrame("Button", "DWE_PadUpBtn", UIParent):SetScript("OnClick", function() PadStep(-1) end)
CreateFrame("Button", "DWE_PadDownBtn", UIParent):SetScript("OnClick", function() PadStep(1) end)
DWE.padClose = CreateFrame("Button", "DWE_PadCloseBtn", UIParent)
DWE.padClose:SetScript("OnClick", function() DWE.CloseAllDialogue() end)
DWE.padPrev = CreateFrame("Button", "DWE_PadPrevBtn", UIParent)
-- La croix gauche/droite surligne aussi le bouton de page utilise (comme un clic dessus).
function DWE.PadSelectLabel(label)
    for i, opt in ipairs(DWE.currentOptions or {}) do
        if opt.rawLabel == label and not opt.disabled then
            if DWE.selectedIndex ~= i then DWE.selectedIndex = i; DWE.UpdateVisuals() end
            return
        end
    end
end
DWE.padPrev:SetScript("OnClick", function()
    if not (DWE.bookMode and DWE.BookWheelTurn) then return end
    DWE.PadSelectLabel(L.PREV_PAGE)
    DWE.BookWheelTurn(1)
end)
DWE.padNext = CreateFrame("Button", "DWE_PadNextBtn", UIParent)
DWE.padNext:SetScript("OnClick", function()
    if not (DWE.bookMode and DWE.BookWheelTurn) then return end
    DWE.PadSelectLabel(L.NEXT_PAGE)
    DWE.BookWheelTurn(-1)
end)

-- Croix gauche/droite dans une quete : parcourt les objets de l'apercu (requis et recompenses).
-- L'objet vise montre sa fiche, comme au survol ; une recompense au choix est choisie.
function DWE.PadRewardButtons()
    local list = {}
    for _, b in ipairs(DWE.rewardButtonsList or {}) do
        if b:IsShown() and b:IsVisible() then list[#list + 1] = b end
    end
    return list
end
function DWE.PadRewardClear()
    local b = DWE.padRewardBtn
    DWE.padRewardBtn = nil
    if b then
        if b.UnlockHighlight then b:UnlockHighlight() end
        if DWE.padRewardTip then DWE.padRewardTip:Hide() end
        if DWE.hoveredRewardBtn == b then DWE.hoveredRewardBtn = nil end
    end
end
function DWE.PadRewardStep(d)
    local list = DWE.PadRewardButtons()
    if #list == 0 then return false end
    local cur
    for i, b in ipairs(list) do if b == DWE.padRewardBtn then cur = i end end
    if not cur then
        -- Premier appui : la recompense deja choisie, sinon la premiere (ou derniere) au choix,
        -- sinon le premier (ou dernier) objet.
        local first, last
        for i, b in ipairs(list) do
            if b.canChoose then first = first or i; last = i end
            if b.canChoose and b.itemIndex == DWE.selectedRewardIndex then cur = i - d end
        end
        if not cur and first then cur = (d > 0 and first or last) - d end
        cur = cur or (d > 0 and 0 or #list + 1)
    end
    local nxt = ((cur + d - 1) % #list) + 1
    DWE.PadRewardClear()
    local b = list[nxt]
    DWE.padRewardBtn = b
    if b.LockHighlight then b:LockHighlight() end
    DWE.hoveredRewardBtn = b
    DWE.PadRewardFill(b)
    if DWE.CineDetReveal then DWE.CineDetReveal(b) end -- (Cinematique : colonne qui defile)
    -- Les autres addons ajoutent parfois leurs lignes un peu apres (objet pas encore connu).
    if C_Timer and C_Timer.After then
        C_Timer.After(0.3, function() if DWE.padRewardBtn == b then DWE.PadRewardFill(b) end end)
    end
    return true
end
-- A sur l'objet vise : choisit la recompense (comme la manette de Blizzard), sans rendre la
-- quete. La main revient a la roue, ou "Terminer" se valide par un second appui.
function DWE.PadRewardPick()
    local b = DWE.padRewardBtn
    if not b then return false end
    if b.canChoose and b.itemIndex then
        DWE.selectedRewardIndex = b.itemIndex
        if DWE.OnRewardSelected then DWE.OnRewardSelected() end
    end
    DWE.PadRewardClear()
    return true
end
-- Infos d'objet : C_Item.GetItemInfo sur les clients recents, GetItemInfo sinon.
local function ItemInfo(item)
    local fn = (C_Item and C_Item.GetItemInfo) or rawget(_G, "GetItemInfo")
    if not fn or item == nil then return nil end
    local r = { pcall(fn, item) }
    if not r[1] then return nil end
    return select(2, unpack(r))
end
DWE.ItemInfo = ItemInfo
-- Lignes de la fiche du jeu (GameTooltip), avec celles des autres addons (Questie, prix de
-- vente, comparaisons...). Lues aussitot, avant que le jeu ne cache sa fiche. nil si illisibles.
local function TipText(fs)
    if not fs or not fs.GetText then return nil end
    local ok, t = pcall(fs.GetText, fs)
    if not ok or type(t) ~= "string" then return nil end
    local sec = rawget(_G, "issecretvalue")
    if sec and sec(t) then return false end
    return t
end
function DWE.PadRewardCapture(b)
    DWE.ShowRewardTooltip(b, GameTooltip, true)
    local lines, n = {}, (GameTooltip.NumLines and GameTooltip:NumLines()) or 0
    local sell = SELL_PRICE and (SELL_PRICE .. ":")
    for i = 1, n do
        local lf, rf = rawget(_G, "GameTooltipTextLeft" .. i), rawget(_G, "GameTooltipTextRight" .. i)
        local l, r = TipText(lf), TipText(rf)
        if l == false or r == false then lines = nil break end
        if l and l ~= "" then
            local line = { l = l, r = (rf and rf:IsShown() and r ~= "") and r or nil }
            line.lc = { lf:GetTextColor() }
            if line.r then line.rc = { rf:GetTextColor() } end
            -- Prix de vente : la somme est dessinee a part par le jeu, on la remet en texte.
            if sell and l:find(sell, 1, true) == 1 and not l:find("|T", 1, true) and b.itemLink
                and GetCoinTextureString then
                local price = select(11, ItemInfo(b.itemLink))
                if price and price > 0 then line.l = sell .. " " .. GetCoinTextureString(price) end
            end
            lines[#lines + 1] = line
        end
    end
    GameTooltip:Hide()
    return lines and #lines > 0 and lines or nil
end
-- Lien de l'objet affiche dans une fiche : plusieurs moyens selon ce que le jeu fournit, puis,
-- en dernier recours, le nom en tete de fiche (l'objet est alors connu du jeu).
function DWE.PadTipItemLink(tip, lines)
    local function Str(v) return type(v) == "string" and v ~= "" and v or nil end
    if tip.GetItem then
        local ok, _, l = pcall(tip.GetItem, tip)
        if ok and Str(l) then return l end
    end
    local tu = rawget(_G, "TooltipUtil")
    if type(tu) == "table" and type(tu.GetDisplayedItem) == "function" then
        local ok, _, l = pcall(tu.GetDisplayedItem, tip)
        if ok and Str(l) then return l end
    end
    for _, fn in ipairs({ "GetPrimaryTooltipData", "GetTooltipData" }) do
        if type(tip[fn]) == "function" then
            local ok, data = pcall(tip[fn], tip)
            local id = ok and type(data) == "table" and tonumber(data.id)
            if id then
                local _, l = ItemInfo(id)
                if Str(l) then return l end
                return "item:" .. id
            end
        end
    end
    local name = lines and lines[1] and lines[1].l
    if Str(name) then
        name = name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        local _, l = ItemInfo(name)
        if Str(l) then return l end
    end
    return nil
end
function DWE.PadRewardFill(b)
    local lines = DWE.PadRewardCapture(b)
    local tip = DWE.PadRewardTip()
    -- Meme taille que la fiche du jeu (certains joueurs ou addons l'agrandissent).
    local sc = GameTooltip.GetScale and GameTooltip:GetScale()
    if type(sc) == "number" and sc > 0 then
        tip:SetScale(sc)
        if DWE.padCompareTip then DWE.padCompareTip:SetScale(sc) end
    end
    DWE.ShowRewardTooltip(b, tip)
    -- Lien de l'objet : celui du bouton, sinon celui que la fiche vient de recevoir du jeu
    -- (certains objets de quete n'ont pas de lien direct).
    local link = b.itemLink
    if not link and b.itemID then
        link = select(2, ItemInfo(b.itemID)) or ("item:" .. b.itemID)
    end
    link = link or DWE.PadTipItemLink(tip, lines)
    if lines then
        tip:ClearLines()
        for i, line in ipairs(lines) do
            local c = line.lc
            if line.r then
                local d = line.rc
                tip:AddDoubleLine(line.l, line.r, c[1], c[2], c[3], d[1], d[2], d[3])
            else
                tip:AddLine(line.l, c[1], c[2], c[3], i > 1)
            end
        end
        tip:Show()
    end
    DWE.PadRewardCompare(tip, link)
end
if hooksecurefunc then hooksecurefunc(DWE, "HideRewardButtons", function() DWE.PadRewardClear() end) end
-- Fiche a part pour la manette : sans souris dessus, le jeu fait disparaitre GameTooltip
-- presque aussitot. Celle-ci ne depend que de Storytale.
function DWE.PadRewardTip()
    if not DWE.padRewardTip then
        local tip = CreateFrame("GameTooltip", "StorytalePadTooltip", UIParent, "GameTooltipTemplate")
        if tip.SetFrameStrata then tip:SetFrameStrata("TOOLTIP") end
        local cmp = CreateFrame("GameTooltip", "StorytalePadCompare", UIParent, "GameTooltipTemplate")
        if cmp.SetFrameStrata then cmp:SetFrameStrata("TOOLTIP") end
        -- Deuxieme objet porte (deux bagues, deux bijoux, deux armes a une main), comme le jeu.
        local cmp2 = CreateFrame("GameTooltip", "StorytalePadCompare2", UIParent, "GameTooltipTemplate")
        if cmp2.SetFrameStrata then cmp2:SetFrameStrata("TOOLTIP") end
        tip:HookScript("OnHide", function() cmp:Hide(); cmp2:Hide() end)
        DWE.padRewardTip, DWE.padCompareTip, DWE.padCompareTip2 = tip, cmp, cmp2
    end
    return DWE.padRewardTip
end
-- Objet porte a la place de la recompense, a cote de sa fiche (comme la comparaison du jeu,
-- mais sans mesure : la comparaison du jeu echoue quand la roue suit une plaque de nom).
local SLOT_OF = {
    INVTYPE_HEAD = 1, INVTYPE_NECK = 2, INVTYPE_SHOULDER = 3, INVTYPE_BODY = 4, INVTYPE_CHEST = 5,
    INVTYPE_ROBE = 5, INVTYPE_WAIST = 6, INVTYPE_LEGS = 7, INVTYPE_FEET = 8, INVTYPE_WRIST = 9,
    INVTYPE_HAND = 10, INVTYPE_FINGER = 11, INVTYPE_TRINKET = 13, INVTYPE_CLOAK = 15,
    INVTYPE_WEAPON = 16, INVTYPE_2HWEAPON = 16, INVTYPE_WEAPONMAINHAND = 16, INVTYPE_SHIELD = 17,
    INVTYPE_WEAPONOFFHAND = 17, INVTYPE_HOLDABLE = 17, INVTYPE_RANGED = 18, INVTYPE_THROWN = 18,
    INVTYPE_RANGEDRIGHT = 18, INVTYPE_RELIC = 18,
}
-- Onglet "Equipe" au-dessus de la fiche de l'objet porte (comme celui du jeu).
function DWE.PadCompareHeader(cmp)
    local h = cmp.dweHdr
    if not h then
        -- Meme bordure que les fiches du jeu si le modele existe, sinon un cadre simple.
        local ok, f = pcall(CreateFrame, "Frame", nil, cmp, "TooltipBackdropTemplate")
        if not ok or not f then
            f = CreateFrame("Frame", nil, cmp, BackdropTemplateMixin and "BackdropTemplate" or nil)
            if f.SetBackdrop then
                f:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
                    insets = { left = 3, right = 3, top = 3, bottom = 3 } })
                f:SetBackdropColor(0.09, 0.09, 0.19, 0.95)
                f:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
            end
        end
        h = f
        h.text = h:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        h.text:SetPoint("CENTER", 0, 0)
        h.text:SetText(rawget(_G, "EQUIPPED") or rawget(_G, "CURRENTLY_EQUIPPED") or "Equipped")
        h:SetPoint("BOTTOMLEFT", cmp, "TOPLEFT", 0, -1)
        cmp.dweHdr = h
    end
    local w = h.text.GetStringWidth and h.text:GetStringWidth() or 60
    h:SetSize(math.max(60, (tonumber(w) or 60) + 22), 22)
    h:Show()
end
-- Comme la comparaison du jeu : sans la ligne d'apparence ("Transmogrifie en :" et le nom),
-- qui ne change rien aux stats comparees.
function DWE.PadDropTransmog(cmp)
    local hdr = rawget(_G, "TRANSMOGRIFIED_HEADER")
    if type(hdr) ~= "string" or hdr == "" then return end
    local name = cmp.GetName and cmp:GetName()
    if not name then return end
    local n = cmp:NumLines() or 0
    local lines, skip, found = {}, 0, false
    for i = 1, n do
        local lf, rf = rawget(_G, name .. "TextLeft" .. i), rawget(_G, name .. "TextRight" .. i)
        local l = lf and lf:GetText()
        local r = rf and rf:IsShown() and rf:GetText() or nil
        local sec = rawget(_G, "issecretvalue")
        if sec and (sec(l) or sec(r)) then return end
        if skip > 0 then
            skip = skip - 1
        elseif type(l) == "string" and l:find(hdr, 1, true) == 1 then
            found, skip = true, 1
        elseif type(l) == "string" then
            lines[#lines + 1] = { l = l, r = (r ~= "" and r or nil), lc = { lf:GetTextColor() },
                rc = rf and { rf:GetTextColor() } }
        end
    end
    if not found then return end
    cmp:ClearLines()
    for i, line in ipairs(lines) do
        local c = line.lc
        if line.r then
            local d = line.rc
            cmp:AddDoubleLine(line.l, line.r, c[1], c[2], c[3], d[1], d[2], d[3])
        else
            cmp:AddLine(line.l, c[1], c[2], c[3], i > 1)
        end
    end
end
-- Emplacements a comparer pour un objet : les deux bagues, les deux bijoux ; une arme a une main
-- se compare aussi a la main gauche si elle tient une arme (pas un bouclier ni un objet tenu).
local SECOND_SLOT = { [11] = 12, [13] = 14 }
local function SlotsFor(loc, slot)
    local list = { slot }
    local second = SECOND_SLOT[slot]
    if not second and loc == "INVTYPE_WEAPON" then
        local off = GetInventoryItemLink and GetInventoryItemLink("player", 17)
        local offLoc = off and select(9, ItemInfo(off))
        if offLoc == "INVTYPE_WEAPON" or offLoc == "INVTYPE_WEAPONOFFHAND" then second = 17 end
    end
    if second then list[2] = second end
    return list
end
-- Remplit une fiche avec l'objet porte a `slot`, puis les changements de stats. Faux si rien.
local function FillCompare(cmp, anchor, slot, link)
    local worn = GetInventoryItemLink and GetInventoryItemLink("player", slot)
    if not worn then return false end
    cmp:SetOwner(UIParent, "ANCHOR_NONE")
    cmp:ClearAllPoints()
    cmp:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 2, 0)
    -- L'objet porte lui-meme (lie, durabilite, enchantement), sinon sa fiche generique.
    local ok = pcall(cmp.SetInventoryItem, cmp, "player", slot) and (cmp:NumLines() or 0) > 0
    if not ok and not pcall(cmp.SetHyperlink, cmp, worn) then cmp:Hide() return false end
    DWE.PadDropTransmog(cmp)
    -- Changements de stats si l'on remplace l'objet porte (comme la comparaison du jeu).
    local deltaFn = (C_Item and C_Item.GetItemStatDelta) or rawget(_G, "GetItemStatDelta")
    if deltaFn then
        local okD, delta = pcall(deltaFn, link, worn)
        if okD and type(delta) == "table" and next(delta) then
            local rows = {}
            for key, v in pairs(delta) do
                local label = type(key) == "string" and rawget(_G, key)
                if type(v) == "number" and v ~= 0 and type(label) == "string" then
                    rows[#rows + 1] = { label = label, v = v, key = key }
                end
            end
            -- Meme ordre que la comparaison du jeu : degats par seconde, puis stats principales.
            local ORDER = { DAMAGE_PER_SECOND = 1, STRENGTH = 2, AGILITY = 3, INTELLECT = 4, SPIRIT = 5,
                STAMINA = 6, ARMOR = 7 }
            local function Rank(r)
                for k, n in pairs(ORDER) do if r.key:find(k, 1, true) then return n end end
                return 99
            end
            table.sort(rows, function(x, y)
                local a, b = Rank(x), Rank(y)
                if a ~= b then return a < b end
                return x.label < y.label
            end)
            if #rows > 0 then
                cmp:AddLine(" ")
                cmp:AddLine(rawget(_G, "ITEM_DELTA_DESCRIPTION") or "If you replace this item:", 1, 0.82, 0, true)
                for _, r in ipairs(rows) do
                    local num
                    if r.key:find("DAMAGE_PER_SECOND", 1, true) then
                        num = string.format("%+.1f", r.v)
                    else
                        num = string.format("%+d", r.v >= 0 and math.floor(r.v + 0.5) or -math.floor(-r.v + 0.5))
                    end
                    local txt = num .. " " .. r.label
                    if r.v > 0 then cmp:AddLine(txt, 0.1, 1, 0.1) else cmp:AddLine(txt, 1, 0.1, 0.1) end
                end
            end
        end
    end
    cmp:Show()
    DWE.PadCompareHeader(cmp)
    return true
end
function DWE.PadRewardCompare(tip, link)
    local cmp, cmp2 = DWE.padCompareTip, DWE.padCompareTip2
    if not cmp then return end
    cmp:Hide()
    if cmp2 then cmp2:Hide() end
    local function Why(msg) if DWE.padCompareDebug then print("|cff88ccffStorytale compare:|r " .. msg) end end
    if not link then return Why("no link (" .. tostring(tip and tip.GetName and tip:GetName()) .. ")") end
    local loc = select(9, ItemInfo(link))
    local slot = SLOT_OF[loc or ""]
    if not slot then return Why("no slot for " .. tostring(loc)) end
    local anchor, shown = tip, 0
    for _, s in ipairs(SlotsFor(loc, slot)) do
        local target = (shown == 0) and cmp or cmp2
        if target and FillCompare(target, anchor, s, link) then
            anchor, shown = target, shown + 1
        end
    end
    if shown == 0 then return Why("nothing worn in slot " .. slot) end
    Why("shown (" .. shown .. ")")
end

-- Les fenetres du jeu restent ouvertes (invisibles) sous la roue et le livre : la navigation
-- manette du jeu peut alors prendre la croix et A pour elles. Un cadre qui recoit les boutons
-- de la manette en premier les garde pour l'addon ; les autres boutons passent au jeu.
DWE.PAD_ACTIONS = {
    PADDUP = "DWE_PadUpBtn", PADDDOWN = "DWE_PadDownBtn", PAD1 = "DWE_SelectBtn",
    PAD2 = "DWE_PadCloseBtn", PADDLEFT = "DWE_PadPrevBtn", PADDRIGHT = "DWE_PadNextBtn",
    PAD4 = "DWE_PadRibbonBtn",
}
-- Boutons de l'avance manuelle (options > Manette) : RB suite, LB retour par defaut (A reste aux
-- choix de la roue : on peut repondre sans tout lire), "NONE" = aucun.
DWE.PAD_MANUAL_CHOICES = { "NONE", "PAD1", "PAD3", "PADLSHOULDER", "PADRSHOULDER", "PADLTRIGGER", "PADRTRIGGER" }
function DWE.PadManualKeys()
    local function K(v, def)
        if v == nil then return def end
        if v == "NONE" then return nil end
        return v
    end
    return K(DialogueWheelE_PadNext, "PADRSHOULDER"), K(DialogueWheelE_PadPrev, "PADLSHOULDER")
end
-- Menu du ruban ouvert : la croix, A et B servent au menu.
DWE.PAD_RIBBON = { PADDLEFT = -1, PADDUP = -1, PADDRIGHT = 1, PADDDOWN = 1 }
DWE.padCatcher = CreateFrame("Frame", "DWE_PadCatcher", UIParent)
DWE.padCatcher:SetFrameStrata("FULLSCREEN_DIALOG")
DWE.padCatcher:SetSize(1, 1)
DWE.padCatcher:SetPoint("TOPLEFT")
DWE.padCatcher:Hide()
-- (Un cadre cache ne recoit rien : celui-ci peut ecouter la manette des le chargement. L'activer
-- seulement a l'affichage cassait la croix dans la roue.)
if DWE.padCatcher.EnableGamePadButton then
    DWE.padCatcher:EnableGamePadButton(true)
    -- En combat, on ne peut plus choisir quels boutons laisser passer : on se retire.
    DWE.padCatcher:RegisterEvent("PLAYER_REGEN_DISABLED")
    DWE.padCatcher:SetScript("OnEvent", function(self) self:Hide() end)
    DWE.padHeld = {}
    -- Bouton de defilement tenu (croix haut / bas, ou LB / RB dans une note) : apres un court
    -- instant, le texte defile en continu jusqu'au relachement, comme la molette.
    local rep = CreateFrame("Frame")
    rep:Hide()
    DWE.padScrollRep = rep
    function DWE.PadScrollHold(button, dir)
        rep.button, rep.dir, rep.t = button, dir, -0.35
        rep:Show()
    end
    rep:SetScript("OnUpdate", function(self, elapsed)
        if not (DWE.bookMode and DWE.NoteCanScroll and DWE.NoteCanScroll()) or not DWE.padHeld[self.button] then
            self:Hide()
            return
        end
        self.t = self.t + elapsed
        while self.t >= 0.05 do
            self.t = self.t - 0.05
            DWE.NoteScrollBy(-self.dir * 0.5)
        end
    end)
    DWE.padCatcher:SetScript("OnGamePadButtonDown", function(self, button)
        DWE.padHeld[button] = true
        DWE.padUsed, DWE.padUsedAt = true, GetTime and GetTime() or 0
        -- Le lecteur Spoken garde ses boutons pendant une conversation ou un livre : Share (pause,
        -- passer) et, Share tenu ou file ouverte, sa liste (croix, A, Y, B).
        if DWE.PAD_PLAYER_KEYS[button] and DWE.PadPlayerActive() then
            if self.SetPropagateGamePadInput and not InCombatLockdown() then self:SetPropagateGamePadInput(false) end
            DWE.PadShareFire(true)
            return
        end
        local ui = DWE.SpokenQueueUI
        if DWE.padPlayer.downAt or (ui and ui.PadIsOpen and ui.PadIsOpen()) then
            local h = DWE.padList:GetScript("OnGamePadButtonDown")
            local mine = h and h(DWE.padList, button)
            if self.SetPropagateGamePadInput and not InCombatLockdown() then self:SetPropagateGamePadInput(not mine) end
            if mine then return end
        end
        if DWE.RibbonPadOpen and DWE.RibbonPadOpen() then
            local d = DWE.PAD_RIBBON[button]
            local mine = d or button == "PAD1" or button == "PAD2" or button == "PAD4"
            if self.SetPropagateGamePadInput and not InCombatLockdown() then
                self:SetPropagateGamePadInput(not mine)
            end
            if d then DWE.RibbonPadMove(d)
            elseif button == "PAD1" then DWE.RibbonPadClick()
            elseif button == "PAD2" or button == "PAD4" then DWE.RibbonPadToggle() end
            return
        end
        -- Parchemin ou note qui defile : les memes boutons que la bulle (RB descend, LB remonte
        -- par defaut), comme la croix haut / bas. Ailleurs ils restent au jeu.
        if DWE.bookMode and DWE.NoteCanScroll and DWE.NoteCanScroll() then
            local nx, pv = DWE.PadManualKeys()
            local d = (button == nx and 1) or (button == pv and -1) or nil
            local other = button == "PADLSHOULDER" and "PADRSHOULDER" or button == "PADRSHOULDER" and "PADLSHOULDER"
            if d and not (other and DWE.padHeld[other]) then
                DWE.NoteScrollBy(-d)
                DWE.PadScrollHold(button, d)
                DWE.padNoteKey = button
                if self.SetPropagateGamePadInput and not InCombatLockdown() then self:SetPropagateGamePadInput(false) end
                return
            end
        end
        -- Livre a pages : ces memes boutons tournent les pages (comme la croix gauche / droite).
        if DWE.bookMode and DWE.textBox:IsShown() and DWE.BookLook and DWE.BookLook() == "book" then
            local nx, pv = DWE.PadManualKeys()
            local d = (button == nx and 1) or (button == pv and -1) or nil
            local other = button == "PADLSHOULDER" and "PADRSHOULDER" or button == "PADRSHOULDER" and "PADLSHOULDER"
            if d and not (other and DWE.padHeld[other]) then
                local b = d > 0 and DWE.padNext or DWE.padPrev
                local fn = b:GetScript("OnClick")
                if fn then fn(b) end
                DWE.padNoteKey = button
                if self.SetPropagateGamePadInput and not InCombatLockdown() then self:SetPropagateGamePadInput(false) end
                return
            end
        end
        -- Avance manuelle : RB (par defaut) montre la suite du texte, LB revient en arriere. Pris
        -- seulement quand il y a une partie ou aller. Le texte tourne au relachement : LB puis RB
        -- appuyes ensemble (le zoom) ne tournent rien, meme si l'un est presse un peu avant l'autre.
        if DWE.padManual and button ~= DWE.padManual.button then
            local pair = { PADLSHOULDER = true, PADRSHOULDER = true }
            if pair[button] and pair[DWE.padManual.button] then DWE.padManual.cancel = true end
        end
        if not DWE.bookMode and DWE.BubblePadCan then
            local nx, pv = DWE.PadManualKeys()
            local dir = (button == nx and 1) or (button == pv and -1) or nil
            local other = button == "PADLSHOULDER" and "PADRSHOULDER" or button == "PADRSHOULDER" and "PADLSHOULDER"
            if other and DWE.padHeld[other] then dir = nil end
            -- Bouton garde pendant toute la bulle en avance manuelle, meme sans partie ou aller :
            -- sinon le jeu ciblait un autre personnage (L1 / R1) et la roue se decrochait (28/11).
            if dir and DWE.BubblePadActive and DWE.BubblePadActive() then
                DWE.padManual = { button = button, dir = dir }
                if self.SetPropagateGamePadInput and not InCombatLockdown() then self:SetPropagateGamePadInput(false) end
                return
            end
        end
        local isA = button == "PAD1" or (DWE.padInteract and DWE.padInteract[button])
        -- Un objet de la quete est vise : A le choisit, il ne declenche pas la roue.
        if isA and not DWE.bookMode and DWE.padRewardBtn and DWE.PadRewardPick() then
            if self.SetPropagateGamePadInput and not InCombatLockdown() then self:SetPropagateGamePadInput(false) end
            return
        end
        -- Dans la liste des objets de la quete (entree par gauche/droite) : haut/bas les parcourt,
        -- comme la liste est verticale ; B revient a la roue (LoboOokami, CurseForge 21/12).
        if not DWE.bookMode and DWE.padRewardBtn then
            if button == "PADDUP" or button == "PADDDOWN" then
                if DWE.PadRewardStep(button == "PADDUP" and -1 or 1) then
                    if self.SetPropagateGamePadInput and not InCombatLockdown() then self:SetPropagateGamePadInput(false) end
                    return
                end
            elseif button == "PAD2" then
                DWE.PadRewardClear()
                if self.SetPropagateGamePadInput and not InCombatLockdown() then self:SetPropagateGamePadInput(false) end
                return
            end
        end
        local target = (DWE.padInteract and DWE.padInteract[button]) and "DWE_SelectBtn" or DWE.PAD_ACTIONS[button]
        if button == "PAD4" and not DWE.PadMenuAvailable() then target = nil end -- Y reste au jeu
        if (button == "PADDLEFT" or button == "PADDRIGHT") and not DWE.bookMode then
            target = nil
            -- Quete : la croix parcourt les objets de l'apercu (fiche, choix de la recompense).
            if DWE.PadRewardStep(button == "PADDLEFT" and -1 or 1) then
                if self.SetPropagateGamePadInput and not InCombatLockdown() then self:SetPropagateGamePadInput(false) end
                return
            end
        end
        local btn = target and rawget(_G, target)
        if self.SetPropagateGamePadInput and not InCombatLockdown() then
            self:SetPropagateGamePadInput(not btn)
        end
        if btn then
            local fn = btn:GetScript("OnClick")
            if fn then fn(btn) end
            if (button == "PADDUP" or button == "PADDDOWN") and DWE.bookMode and DWE.NoteCanScroll and DWE.NoteCanScroll() then
                DWE.PadScrollHold(button, button == "PADDDOWN" and 1 or -1)
            end
        end
    end)
end

if DWE.padCatcher.EnableGamePadButton then
    DWE.padCatcher:SetScript("OnGamePadButtonUp", function(self, button)
        if DWE.padHeld then DWE.padHeld[button] = nil end
        if DWE.padScrollRep and DWE.padScrollRep.button == button then DWE.padScrollRep:Hide() end
        -- (relachement du bouton de defilement : garde aussi, le jeu cible au relachement)
        if DWE.padNoteKey == button then
            DWE.padNoteKey = nil
            if self.SetPropagateGamePadInput and not InCombatLockdown() then
                self:SetPropagateGamePadInput(false)
                if C_Timer and C_Timer.After then
                    C_Timer.After(0, function()
                        if not InCombatLockdown() then pcall(self.SetPropagateGamePadInput, self, true) end
                    end)
                end
            end
            return
        end
        local pm = DWE.padManual
        if pm and pm.button == button then
            DWE.padManual = nil
            if not pm.cancel and not pm.held and DWE.BubblePadStep then DWE.BubblePadStep(pm.dir) end
            -- Le relachement aussi reste a Storytale : le jeu agit au relachement de L1 / R1
            -- (ciblage "Tap/Hold") et changeait la cible. On rend la manette juste apres.
            if self.SetPropagateGamePadInput and not InCombatLockdown() then
                self:SetPropagateGamePadInput(false)
                if C_Timer and C_Timer.After then
                    C_Timer.After(0, function()
                        if not InCombatLockdown() then pcall(self.SetPropagateGamePadInput, self, true) end
                    end)
                end
            end
            return
        end
        if DWE.PAD_PLAYER_KEYS[button] and DWE.padPlayer.downAt then DWE.PadShareFire(false) end
        -- Un bouton garde pour Storytale coupait la manette au jeu jusqu'au bouton suivant : le
        -- stick droit (camera) restait sans effet dans la conversation ou le livre. Relache, on
        -- rend la manette au jeu.
        if self.SetPropagateGamePadInput and not InCombatLockdown() then self:SetPropagateGamePadInput(true) end
    end)
end
-- Les boutons de Spoken a l'ecran : son lecteur, ou le livre de DialogueUI (Spoken y pose ses
-- boutons Stop / Passer dans l'en-tete du livre).
function DWE.SpokenControlsShown()
    if DWE.SpokenPlayerShown and DWE.SpokenPlayerShown() then return true end
    -- Theme DialogueUI : les boutons de Spoken sont poses sur le parchemin des conversations.
    if DWE.ConvToDUI() and rawget(_G, "SpokenEnv") ~= nil and DWE.PlayerFrameShown
        and DWE.PlayerFrameShown(rawget(_G, "DUIQuestFrame")) then return true end
    local book = rawget(_G, "DUIBookFrame")
    return rawget(_G, "SpokenEnv") ~= nil and DWE.PlayerFrameShown ~= nil and DWE.PlayerFrameShown(book)
end
-- Lecteur Spoken (ou son petit bouton de file) a l'ecran, en mode manette.
function DWE.PadPlayerActive()
    if not (DWE.GamePadOn and DWE.GamePadOn()) then return false end
    local ui = DWE.SpokenQueueUI
    return DWE.SpokenControlsShown() or (ui and ui.NoticeShown and ui.NoticeShown()) or false
end
function DWE.PadShareFire(down)
    local b = rawget(_G, "DWE_PadShare")
    local fn = b and b:GetScript("OnClick")
    if fn then fn(b, "LeftButton", down) end
end

-- Stick droit des fenetres du jeu cachees sous Storytale (texte qui defile au stick).
local stickTaken = {}
local STICK_FRAMES = { "GossipFrame", "QuestFrame", "ItemTextFrame", "GuildRegistrarFrame" }
function DWE.PadStickTake()
    local function Walk(f, depth)
        if depth > 8 or (f.IsForbidden and f:IsForbidden()) then return end
        local on = f.IsGamePadStickEnabled and f:IsGamePadStickEnabled()
        local sec = rawget(_G, "issecretvalue")
        if sec and sec(on) then on = false end
        if on then
            if pcall(f.EnableGamePadStick, f, false) then stickTaken[f] = true end
        end
        if f.GetChildren then
            for _, c in ipairs({ f:GetChildren() }) do pcall(Walk, c, depth + 1) end
        end
    end
    for _, n in ipairs(STICK_FRAMES) do
        local f = rawget(_G, n)
        -- seulement cachees par Storytale (une fenetre du jeu affichee garde son defilement)
        if type(f) == "table" and f.IsShown and f:IsShown() and (f:GetAlpha() or 1) < 0.05 then pcall(Walk, f, 0) end
    end
end
-- Interface manette du jeu : a l'ouverture d'un PNJ ou d'un livre, elle selectionne d'office la
-- fenetre du jeu et donne le stick droit a sa barre de defilement. Cachee sous Storytale, cette
-- fenetre gardait le stick (camera bloquee) : on rend la main au joueur, comme le fait la souris.
function DWE.PadFCM()
    local gm = rawget(_G, "GamepadMode")
    local m = type(gm) == "table" and gm.FrameControlsManager
    return type(m) == "table" and m or nil
end
function DWE.PadActiveFrame()
    local m = DWE.PadFCM()
    if not m or type(m.GetActiveFrame) ~= "function" then return nil end
    local ok, af = pcall(m.GetActiveFrame, m)
    local sec = rawget(_G, "issecretvalue")
    if not ok or type(af) ~= "table" or (sec and sec(af)) then return nil end
    return af
end
function DWE.PadUnfocusHidden()
    local m, af = DWE.PadFCM(), DWE.PadActiveFrame()
    if not (m and af) or InCombatLockdown() then return end
    -- Pendant la conversation, la fenetre du chat restait seule dans la liste manette du jeu une
    -- fois les fenetres cachees retirees : le jeu lui donnait la manette (le PNJ n'etait plus vise,
    -- la roue se decrochait). On la retire aussi de cette liste (le chat reste affiche).
    if DWE.choiceBox and DWE.choiceBox:IsShown() and not DWE.ConvToDUI() then
        local sec = rawget(_G, "issecretvalue")
        local okN, n = pcall(af.GetName, af)
        local focused = rawget(m, "isUIFocused")
        if okN and type(n) == "string" and not (sec and sec(n)) and n:find("^ChatFrame")
            and focused == true and m.FrameHidden then
            local now = GetTime and GetTime() or 0
            DWE.padRate = DWE.padRate or {}
            local r = DWE.padRate[af]
            if not r or now - r.t > 2 then r = { t = now, n = 0 } DWE.padRate[af] = r end
            r.n = r.n + 1
            if r.n <= 3 then
                pcall(m.FrameHidden, m, af)
                DWE.padUnfocusN = (DWE.padUnfocusN or 0) + 1
                DWE.padUnfocusLast = n
                if DWE.FLog then DWE.FLog("chat retire de la liste manette du jeu") end
            end
            return
        end
    end
    -- Conversation ou livre montres par DialogueUI : il pilote lui-meme la manette, on n'y touche pas.
    if DWE.ConvToDUI() and not DWE.BookByAddon() then return end
    -- Fenetre selectionnee par le jeu mais invisible (cachee par Storytale) : on rend la main.
    -- Fenetres de PNJ ou de livre : on la rend des leur ouverture, avant meme que Storytale ne les
    -- cache (sinon un geste du stick commence entre-temps reste a la fenetre tant qu'on le tient).
    local okA, a = pcall(af.GetEffectiveAlpha, af)
    local sec = rawget(_G, "issecretvalue")
    local early = false
    for _, n in ipairs(STICK_FRAMES) do if rawget(_G, n) == af then early = true end end
    -- Seules les fenetres que Storytale cache sont concernees. Les autres fenetres du jeu (le
    -- butin, en fondu a l'ouverture) passent un instant par une transparence presque nulle : on
    -- leur retirait la manette, et le butin ne se ramassait plus.
    if not early then
        local ours = false
        for _, n in ipairs({ "DUIBookFrame", "DUIQuestFrame" }) do if rawget(_G, n) == af then ours = true end end
        local busy = (DWE.choiceBox and DWE.choiceBox:IsShown()) or DWE.bookMode
        if not (ours and busy) then return end
    end
    if early then DWE.padEarly = { f = af, t = GetTime and GetTime() or 0 } end
    if early or (okA and not (sec and sec(a)) and (a or 1) < 0.05) then
        -- On dit au gestionnaire que la fenetre est cachee (il la retire de sa selection), puis on
        -- rend la main au joueur.
        -- On ne retire jamais la fenetre du suivi du jeu (FrameHidden) : a sa vraie fermeture, le jeu
        -- se perdait et la fenetre suivante (un marchand) n'etait plus pilotable a la manette.
        -- On rend seulement la main au joueur, et seulement si l'interface l'a prise.
        local focused = rawget(m, "isUIFocused")
        if sec and sec(focused) then focused = true end
        if focused == false and not (okA and not (sec and sec(a)) and (a or 1) < 0.05) then return end
        -- Fenetre vraiment cachee : on la retire de la liste du jeu (sinon il la reprend et bloque la
        -- camera). A sa vraie fermeture, la fenetre suivante (un marchand) est reselectionnee : voir
        -- DWE.PadRefocusAfterClose.
        local hidden = okA and not (sec and sec(a)) and (a or 1) < 0.05
        -- Une seule fois par ouverture, tant que le jeu ne la reselectionne pas.
        DWE.padCycled = DWE.padCycled or {}
        if hidden and focused == false and DWE.padCycled[af] then return end
        -- Garde-fou : jamais plus de 3 allers-retours en 2 secondes pour une meme fenetre (une
        -- boucle de milliers d'allers-retours avec le jeu finissait par bloquer la manette).
        do
            local now = GetTime and GetTime() or 0
            DWE.padRate = DWE.padRate or {}
            local r = DWE.padRate[af]
            if not r or now - r.t > 2 then r = { t = now, n = 0 } DWE.padRate[af] = r end
            r.n = r.n + 1
            if r.n > 3 then return end
        end
        if hidden then
            DWE.padCycled[af] = true
            DWE.padHideHooked = DWE.padHideHooked or {}
            if not DWE.padHideHooked[af] and af.HookScript then
                DWE.padHideHooked[af] = true
                af:HookScript("OnHide", function(fr) DWE.padCycled[fr] = nil end)
            end
        end
        if hidden and m.FrameHidden then
            pcall(m.FrameHidden, m, af)
            DWE.padUntracked = DWE.padUntracked or {}
            DWE.padUntracked[af] = true
            -- Les autres fenetres du jeu cachees par Storytale (le gossip, encore connu a
            -- l'ouverture d'une quete) recevaient la selection a sa place : la manette restait a
            -- l'interface, ne visait plus le PNJ et la roue se decrochait. On les retire aussi :
            -- sans fenetre restante, le jeu rend lui-meme la main au joueur.
            if DWE.choiceBox and DWE.choiceBox:IsShown() then
                for _, n in ipairs(STICK_FRAMES) do
                    local f = rawget(_G, n)
                    if f and f ~= af then
                        local okE, ea = pcall(f.GetEffectiveAlpha, f)
                        local okV, vis = pcall(f.IsShown, f)
                        if okV and vis and okE and not (sec and sec(ea)) and (ea or 1) < 0.05 then
                            pcall(m.FrameHidden, m, f)
                            DWE.padUntracked[f] = true
                        end
                    end
                end
            end
        end
        -- Puis on la remet dans la liste du jeu, sans la selectionner : il la connait encore a sa
        -- vraie fermeture (le marchand qui suit reste pilotable).
        -- Pendant la conversation, on ne la remet pas dans la liste du jeu : l'y remettre
        -- redonnait la manette a l'interface (le PNJ n'etait plus vise). Elle y revient a la fin
        -- de la conversation si elle est encore ouverte (voir plus bas).
        -- Plus jamais remise dans la liste du jeu : y remettre une fenetre (FrameShown) redonne
        -- d'office la manette a l'interface. Le jeu restait alors sur une autre fenetre (le chat) :
        -- plus moyen de parler aux PNJ, camera bloquee. A sa vraie fermeture, la fenetre
        -- suivante (un marchand) est annoncee par le jeu lui-meme.
        if false then
            C_Timer.After(0, function()
                if InCombatLockdown() then return end
                local okS, shown = pcall(af.IsShown, af)
                if not (okS and shown) then return end
                pcall(m.FrameShown, m, af, false, false)
                if DWE.padUntracked then DWE.padUntracked[af] = nil end
                local now = DWE.PadActiveFrame()
                local f2 = rawget(m, "isUIFocused")
                -- Le jeu peut selectionner une autre fenetre cachee (ex. celle du gossip, encore
                -- connue) : la manette restait alors a l'interface, le PNJ n'etait plus vise et la
                -- roue se decrochait. Fenetre selectionnee invisible pendant la conversation : on
                -- rend aussi la main au joueur.
                local nowHidden = false
                if now and now ~= af and DWE.choiceBox and DWE.choiceBox:IsShown() then
                    local okH, ha = pcall(now.GetEffectiveAlpha, now)
                    nowHidden = okH and not (sec and sec(ha)) and (ha or 1) < 0.05
                end
                -- (ReturnToPlayerControl ne s'appelle pas ainsi : il ne faisait rien.)
            end)
        end
        DWE.padUnfocusN = (DWE.padUnfocusN or 0) + 1
        local okN, n = pcall(af.GetName, af)
        DWE.padUnfocusLast = okN and not (sec and sec(n)) and n or "?"
        local after = DWE.PadActiveFrame()
        local okM, an = pcall(function() return after and after:GetName() end)
        DWE.padUnfocusAfter = after and (okM and not (sec and sec(an)) and an or "?") or "aucune"
    end
end
-- Surveillance independante de la roue : le jeu selectionne la fenetre des l'ouverture du PNJ,
-- avant que la roue (et son capteur manette) ne s'affiche. On reagit aussi tout de suite quand le
-- gestionnaire change de selection.
-- Fin de conversation : les fenetres retirees de la liste du jeu et encore ouvertes y reviennent
-- (sans etre selectionnees), pour que la manette les connaisse a leur vraie fermeture.
if DWE.choiceBox then
    DWE.choiceBox:HookScript("OnHide", function()
        if not (C_Timer and DWE.padReadd) then return end
        C_Timer.After(0.3, function()
            if InCombatLockdown() or (DWE.choiceBox and DWE.choiceBox:IsShown()) then return end
            local m = DWE.PadFCM()
            local list = DWE.padReadd or {}
            DWE.padReadd = nil
            if not (m and m.FrameShown) then return end
            for f in pairs(list) do
                if DWE.padUntracked then DWE.padUntracked[f] = nil end
            end
        end)
    end)
end
DWE.padFocusWatch = CreateFrame("Frame", "DWE_PadFocusWatch")
-- Journal (/storytale followlog) : chaque changement de "qui a la manette" (interface ou joueur).
DWE.padFocusLog = CreateFrame("Frame", "DWE_PadFocusLog")
DWE.padFocusLog:SetScript("OnUpdate", function(self)
    if not (DWE.followLog and DWE.FLog) then return end
    local m = DWE.PadFCM()
    if not m then return end
    local sec = rawget(_G, "issecretvalue")
    local okF, foc = pcall(rawget, m, "isUIFocused")
    local af = DWE.PadActiveFrame()
    local okN, n = pcall(function() return af and af:GetName() end)
    local name = okN and not (sec and sec(n)) and tostring(n) or "?"
    local state = tostring(okF and not (sec and sec(foc)) and foc) .. "/" .. name
    if state ~= self.last then
        self.last = state
        DWE.FLog("manette : interface prise=" .. state)
    end
end)
DWE.padFocusWatch:SetScript("OnUpdate", function(self, el)
    self.t = (self.t or 0) + el
    if self.t < 0.1 then return end
    self.t = 0
    if DWE.GamePadOn and DWE.GamePadOn() then
        DWE.PadUnfocusHidden()
        DWE.PadRefocusAfterClose()
        -- Fenetre du jeu relachee d'avance mais que Storytale n'a finalement pas prise (elle reste
        -- visible, sans roue) : on la rend a la selection du jeu pour la piloter a la manette.
        DWE.PadLogSample()
        local m = DWE.PadFCM()
        if m and not DWE.padFCMHooked then
            DWE.padFCMHooked = true
            -- Jamais pendant le traitement du jeu (il continue avec la fenetre) : a l'image suivante.
            local function Soon()
                if C_Timer then C_Timer.After(0, DWE.PadUnfocusHidden) end
            end
            for _, k in ipairs({ "FocusFrame", "FrameShown", "RefreshFocus", "FocusFirstFrameShown" }) do
                if type(m[k]) == "function" then pcall(hooksecurefunc, m, k, Soon) end
            end
        end
    end
end)
-- Fenetres de service ouvertes depuis la roue (maitre de vol, marchand, maitre) : Storytale avait
-- rendu la manette au joueur pendant la conversation, et le jeu ne la redonnait pas a la fenetre
-- qui s'ouvre (il fallait appuyer deux fois sur Select). On la selectionne nous-memes.
DWE.PAD_SERVICE_FRAMES = { "TaxiFrame", "MerchantFrame", "ClassTrainerFrame" }
local function SvcLog(line)
    if DWE.padLog then DWE.padLog[#DWE.padLog + 1] = { t = GetTime and GetTime() or 0, line = "service: " .. line } end
end
function DWE.PadFocusService(tries)
    if type(tries) ~= "number" then tries = 0 end
    if InCombatLockdown() then SvcLog("combat") return end
    if not (DWE.GamePadOn and DWE.GamePadOn()) then SvcLog("manette coupee") return end
    local m = DWE.PadFCM()
    if not m then SvcLog("pas de gestionnaire") return end
    local sec = rawget(_G, "issecretvalue")
    local target
    for _, n in ipairs(DWE.PAD_SERVICE_FRAMES) do
        local f = rawget(_G, n)
        local okV, vis = pcall(function() return f and f:IsVisible() end)
        if okV and vis and not (sec and sec(vis)) then target = f break end
    end
    if not target then
        local st = {}
        for _, n in ipairs(DWE.PAD_SERVICE_FRAMES) do
            local f = rawget(_G, n)
            st[#st + 1] = n .. "=" .. (f and tostring(f:IsShown()) .. "/" .. tostring(f:IsVisible()) or "absent")
        end
        SvcLog("aucune fenetre : " .. table.concat(st, " "))
        return
    end
    -- La roue encore affichee : la conversation se termine, on reessaie un peu plus tard.
    if DWE.choiceBox and DWE.choiceBox:IsShown() then
        if tries < 10 and C_Timer then C_Timer.After(0.1, function() DWE.PadFocusService(tries + 1) end) end
        return
    end
    -- Camera libre (que Storytale active pendant la conversation) restee allumee : le jeu donne
    -- bien la manette a la carte des vols, mais en camera libre on ne peut rien y choisir
    -- (/storytale padlog : actif=TaxiFrame, interface prise=true, libre=true). On l'eteint.
    local isOn, setOn = rawget(_G, "IsGamePadFreelookEnabled"), rawget(_G, "SetGamePadFreeLook")
    local okL, lib = pcall(function() return isOn and isOn() end)
    if okL and lib == true and not (sec and sec(lib)) and setOn then
        pcall(setOn, false)
        SvcLog("camera libre coupee")
    end
    local okF, foc = pcall(rawget, m, "isUIFocused")
    if okF and sec and sec(foc) then okF = false end
    if DWE.PadActiveFrame() == target and okF and foc == true then SvcLog("deja selectionnee") return end
    if DWE.padUntracked then DWE.padUntracked[target] = nil end
    -- La fenetre n'est meme pas dans la liste du jeu (/storytale pad : seul le chat y etait) : on
    -- l'y ajoute, puis on la selectionne.
    local inList = false
    local okL, list = pcall(rawget, m, "shownFrames")
    if okL and type(list) == "table" then
        for _, f in ipairs(list) do if f == target then inList = true end end
    end
    if not inList and type(m.FrameShown) == "function" then pcall(m.FrameShown, m, target, true, true) end
    if DWE.PadActiveFrame() ~= target and type(m.FocusFrame) == "function" then pcall(m.FocusFrame, m, target) end
    local okF2, foc2 = pcall(rawget, m, "isUIFocused")
    if not (okF2 and foc2 == true) and type(m.SetUIFocusState) == "function" then pcall(m.SetUIFocusState, m, true) end
    do
        local okN, n = pcall(target.GetName, target)
        local okF3, foc3 = pcall(rawget, m, "isUIFocused")
        local okA, an = pcall(function() local a = DWE.PadActiveFrame() return a and a:GetName() end)
        local line = "service " .. tostring(okN and n) .. " essai " .. tries .. " -> actif=" .. tostring(okA and an)
            .. " interface prise=" .. tostring(okF3 and foc3) .. " dansListe=" .. tostring(inList)
        SvcLog(line)
        if DWE.FLog then DWE.FLog(line) end
    end
    if tries < 3 and C_Timer then
        -- Verification : le jeu peut reprendre la main a l'image suivante.
        C_Timer.After(0.2, function()
            local okF4, foc4 = pcall(rawget, m, "isUIFocused")
            if not (DWE.PadActiveFrame() == target and okF4 and foc4 == true) then DWE.PadFocusService(tries + 1) end
        end)
    end
end
do
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "TAXIMAP_OPENED", "MERCHANT_SHOW", "TRAINER_SHOW" }) do pcall(ev.RegisterEvent, ev, e) end
    ev:SetScript("OnEvent", function(_, e)
        SvcLog("evenement " .. tostring(e))
        if C_Timer then C_Timer.After(0.1, function() DWE.PadFocusService(0) end) else DWE.PadFocusService(0) end
    end)
end
-- Journal de l'etat manette (diagnostic du blocage de camera) : une ligne a chaque changement.
DWE.padLog = {}
function DWE.PadLogSample()
    local sec = rawget(_G, "issecretvalue")
    local function nm(o)
        if type(o) ~= "table" or not o.GetName then return tostring(o) end
        local ok, n = pcall(o.GetName, o)
        return (ok and not (sec and sec(n)) and n) or "?"
    end
    local m, af = DWE.PadFCM(), DWE.PadActiveFrame()
    local parts = {}
    if af then
        local okA, a = pcall(af.GetEffectiveAlpha, af)
        parts[#parts + 1] = "actif=" .. nm(af) .. ((okA and not (sec and sec(a))) and string.format("(%.2f)", a or 1) or "")
    else
        parts[#parts + 1] = "actif=nil"
    end
    local cc, fl = rawget(_G, "IsGamePadCursorControlEnabled"), rawget(_G, "IsGamePadFreelookEnabled")
    local okC, c = pcall(function() return cc and cc() end)
    local okF, fv = pcall(function() return fl and fl() end)
    parts[#parts + 1] = "curseur=" .. tostring(okC and not (sec and sec(c)) and c) .. " libre=" .. tostring(okF and not (sec and sec(fv)) and fv)
    if m then
        if m.GetSuspendedFrame then
            local okS, sf = pcall(m.GetSuspendedFrame, m)
            if okS and sf then parts[#parts + 1] = "suspendu=" .. nm(sf) end
        end
        local keys = {}
        for k, v in pairs(m) do
            local tv = type(v)
            if type(k) == "string" and (tv == "boolean" or tv == "number" or tv == "string") and not (sec and sec(v)) then
                keys[#keys + 1] = k .. "=" .. tostring(v)
            elseif type(k) == "string" and tv == "table" and v.GetName and not (sec and sec(v)) then
                keys[#keys + 1] = k .. "=" .. nm(v)
            end
        end
        table.sort(keys)
        parts[#parts + 1] = table.concat(keys, " ")
    end
    -- Indicateur "R" de defilement au stick droit : a qui il est attache.
    local h = rawget(_G, "GamepadScrollBarHint")
    if type(h) == "table" and h.IsShown then
        local okH, hs = pcall(h.IsShown, h)
        local hk = { "hint=" .. tostring(okH and not (sec and sec(hs)) and hs) }
        for k, v in pairs(h) do
            if type(k) == "string" and type(v) == "table" and v.GetName and not (sec and sec(v)) then
                local okE, ea = pcall(v.GetEffectiveAlpha, v)
                hk[#hk + 1] = k .. "=" .. nm(v) .. ((okE and not (sec and sec(ea))) and string.format("(%.2f)", ea or 1) or "")
            elseif type(k) == "string" and (type(v) == "boolean" or type(v) == "number") and not (sec and sec(v)) then
                hk[#hk + 1] = k .. "=" .. tostring(v)
            end
        end
        table.sort(hk)
        parts[#parts + 1] = table.concat(hk, " ")
    end
    parts[#parts + 1] = "roue=" .. tostring(DWE.choiceBox and DWE.choiceBox:IsShown()) .. " capteur=" .. tostring(DWE.padCatcher:IsShown())
        .. " rendus=" .. tostring(DWE.padUnfocusN or 0)
    local line = table.concat(parts, " | ")
    local log = DWE.padLog
    if log[#log] and log[#log].line == line then return end
    log[#log + 1] = { t = GetTime and GetTime() or 0, line = line }
    if #log > 120 then table.remove(log, 1) end
end
-- Une fenetre retiree de la liste du jeu vient de se fermer pour de bon : si une autre fenetre du
-- jeu est ouverte (marchand, banque...) et que Storytale n'affiche rien, on la reselectionne pour
-- qu'elle reste pilotable a la manette.
function DWE.PadRefocusAfterClose()
    local u = DWE.padUntracked
    if not u then return end
    local closed = false
    for f in pairs(u) do
        local ok, shown = pcall(f.IsShown, f)
        if ok and not shown then u[f] = nil; closed = true end
    end
    -- (Plus de reselection : le jeu annonce lui-meme la fenetre suivante, ex. un marchand.)
end
-- Spoken Quests (3.10.1) pose un bouton "Ecouter" et un bouton "Couper ce PNJ" au coin de la
-- fenetre de dialogue ou de quete du jeu. Storytale cache cette fenetre : les deux boutons
-- flotteraient sur rien. On les cache tant que Storytale affiche la conversation.
function DWE.HideSpokenQuestButtons()
    local vo = rawget(_G, "VoiceOver")
    local dp = type(vo) == "table" and rawget(vo, "DialogPlayButton")
    if type(dp) ~= "table" then return end
    if not (DWE.choiceBox and DWE.choiceBox:IsShown()) then return end
    for _, b in ipairs({ rawget(dp, "button"), rawget(dp, "muteButton") }) do
        if type(b) == "table" and b.Hide and not InCombatLockdown() then pcall(b.Hide, b) end
    end
end
function DWE.HookSpokenQuestButtons()
    local vo = rawget(_G, "VoiceOver")
    local dp = type(vo) == "table" and rawget(vo, "DialogPlayButton")
    if type(dp) ~= "table" or DWE.spokenQuestHooked then return end
    DWE.spokenQuestHooked = true
    if DWE.choiceBox and DWE.choiceBox.HookScript then
        DWE.choiceBox:HookScript("OnShow", function()
            DWE.HideSpokenQuestButtons()
            if C_Timer then C_Timer.After(0.25, DWE.HideSpokenQuestButtons) end
        end)
    end
    for _, k in ipairs({ "Refresh", "RefreshMute", "Position", "PositionMute", "Relabel" }) do
        if type(dp[k]) == "function" then pcall(hooksecurefunc, dp, k, DWE.HideSpokenQuestButtons) end
    end
end
function DWE.PadShowText(text)
    local box = DWE.padScanBox
    if not box then
        box = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
        box:SetSize(760, 440); box:SetPoint("CENTER"); box:SetFrameStrata("DIALOG")
        box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" }); box:SetBackdropColor(0, 0, 0, 0.9)
        local sf = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
        sf:SetPoint("TOPLEFT", 10, -10); sf:SetPoint("BOTTOMRIGHT", -30, 36)
        local eb = CreateFrame("EditBox", nil, sf)
        eb:SetMultiLine(true); eb:SetFontObject(ChatFontNormal); eb:SetWidth(710); eb:SetAutoFocus(false)
        eb:SetScript("OnEscapePressed", function() box:Hide() end)
        sf:SetScrollChild(eb)
        local close = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
        close:SetSize(100, 22); close:SetPoint("BOTTOM", 0, 8); close:SetText(CLOSE or "Close")
        close:SetScript("OnClick", function() box:Hide() end)
        box.eb = eb
        DWE.padScanBox = box
    end
    box.eb:SetText(text)
    box:Show(); box.eb:SetFocus(); box.eb:HighlightText()
end
function DWE.PadStickMark(f) stickTaken[f] = true end
function DWE.PadStickRestore()
    if InCombatLockdown() then return end
    for f in pairs(stickTaken) do pcall(f.EnableGamePadStick, f, true) end
    wipe(stickTaken)
end
DWE.padCatcher:HookScript("OnHide", function() DWE.PadStickRestore(); if DWE.PadHoverHold then DWE.PadHoverHold(false) end end)

-- Camera au stick droit : avec une fenetre ouverte, le jeu donne le stick droit au curseur
-- virtuel des que le personnage s'arrete. Conversations et livres se pilotent a la croix,
-- donc on garde la camera libre tant que Storytale tient la manette.
-- Zoom L1 + R1 + stick droit pendant une conversation : le jeu bloque les gachettes hautes
-- tant que sa fenetre (cachee sous la roue) est ouverte. Storytale zoome alors lui-meme, sauf si
-- le jeu zoome deja (on regarde d'abord si la camera bouge seule).
local padZoom = {}
-- (catcher : le cadre qui ecoute le stick ; la carte de vol passe le sien : le jeu y bloque aussi
-- son zoom L1 + R1 + stick droit, meme sans addon. Nearyn 13/12)
function DWE.PadZoomTick(el, catcher)
    catcher = catcher or DWE.padCatcher
    if padZoom.stick and padZoom.catcher ~= catcher then padZoom.stick = nil DWE.PadZoomStick(false, padZoom.catcher) end
    padZoom.catcher = catcher
    local held = DWE.padHeld or {}
    -- IsKeyDown d'abord : un bouton relache pendant que Storytale n'ecoutait pas restait
    -- "tenu" et le stick droit restait pris (camera bloquee).
    local function Down(k)
        local ok, d = pcall(IsKeyDown, k)
        if ok and type(d) == "boolean" then
            if not d then held[k] = nil end
            return d
        end
        return held[k] == true
    end
    local down = Down("PADLSHOULDER") and Down("PADRSHOULDER")
    local gp = rawget(_G, "C_GamePad")
    if not (down and gp and gp.GetDeviceMappedState and GetCameraZoom and CameraZoomIn) then
        padZoom.t, padZoom.drive, padZoom.game, padZoom.evY, padZoom.evSeen, padZoom.base = nil, nil, nil, nil, nil, nil
        if padZoom.stick then
            padZoom.stick = nil
            DWE.PadZoomStick(false, catcher)
        end
        return
    end
    -- Stick lu par evenement (l'etat de la manette donnait 0) : pendant L1 + R1, le stick
    -- droit est pris par Storytale pour zoomer.
    if not padZoom.stick and catcher.EnableGamePadStick and not InCombatLockdown() then
        padZoom.stick = true
        DWE.PadZoomStick(true, catcher)
    end
    local okS, st = pcall(gp.GetDeviceMappedState)
    local y = padZoom.evY or 0
    local found
    if okS and st and st.sticks then
        for i = 1, (st.stickCount or #st.sticks) do
            local okN, name = pcall(gp.StickIndexToConfigName, i - 1)
            if okN and name == "Camera" and st.sticks[i] then y, found = st.sticks[i].y or 0, true end
        end
        -- Pas de nom de configuration : le 2e stick est le droit.
        if not found and st.sticks[2] then y = st.sticks[2].y or 0 end
    end
    -- Valeur du stick perimee (le jeu n'envoie pas toujours le retour au centre) : ignoree,
    -- sinon L1 + R1 seuls continuaient a zoomer sans toucher au stick.
    if padZoom.evY and padZoom.evT and (GetTime and GetTime() or 0) - padZoom.evT > 0.3 then padZoom.evY = nil end
    if not found then y = 0 end -- 2e stick sans nom : peut etre une gachette, pas la camera
    -- Apres la souris, l'etat de la manette garde une vieille valeur du stick (journal du 28/11 :
    -- 0,31 stick lache, tout le long de l'appui) : L1 + R1 seuls zoomaient tout seuls. On mesure
    -- a partir de la valeur du debut de l'appui, et seul un vrai mouvement du stick compte.
    if padZoom.base == nil then padZoom.base = y end
    y = y - padZoom.base

    if padZoom.evY and math.abs(padZoom.evY) > math.abs(y) then y = padZoom.evY end
    padZoom.logT = (padZoom.logT or 0) + el
    if DWE.FLog and padZoom.logT > 0.5 then
        padZoom.logT = 0
        DWE.FLog(("zoom : L1+R1 tenus, stick=%.2f (%s) evenement=%s %s base=%s jeu=%s nous=%s"):format(y, found and "Camera" or "2e",
            tostring(padZoom.evName), tostring(padZoom.evY), tostring(padZoom.base), tostring(padZoom.game), tostring(padZoom.drive)))
    end
    if math.abs(y) < 0.4 then padZoom.t = nil return end
    if padZoom.game then return end
    local okZ, z = pcall(GetCameraZoom)
    if not okZ then return end
    if not padZoom.t then padZoom.t, padZoom.z0 = 0, z return end
    padZoom.t = padZoom.t + el
    if not padZoom.drive then
        if math.abs(z - padZoom.z0) > 0.05 then padZoom.game = true return end -- le jeu zoome
        if padZoom.t < 0.15 then return end
        padZoom.drive = true
    end
    local step = math.abs(y) * el * 15
    local okC, err
    if y > 0 then okC, err = pcall(CameraZoomIn, step) else okC, err = pcall(CameraZoomOut, step) end
    -- (journal : l'appel a-t-il marche, et la camera a-t-elle bouge ; Nearyn 13/12, carte de vol)
    padZoom.logZ = (padZoom.logZ or 0) + el
    if DWE.FLog and padZoom.logZ > 0.5 then
        padZoom.logZ = 0
        local okZ2, z2 = pcall(GetCameraZoom)
        DWE.FLog(("zoom camera : appel %s%s, zoom avant=%.2f apres=%s"):format(okC and "ok" or "ERREUR ", okC and "" or tostring(err),
            z, tostring(okZ2 and z2)))
    end
end

-- Le stick n'est ecoute (script pose) que pendant L1 + R1 : un script de stick pose en
-- permanence prenait le stick droit a la camera pendant toute la conversation.
-- Seul le stick de la camera compte. Les autres (deplacement, curseur de la manette : la souris
-- y laissait une valeur apres usage) zoomaient tout seuls (journal du 28/11 : 0,86 stick lache).
-- ("Look" n'est pas le stick droit : journal du 28/11, valeur 1 en continu stick lache.)
local ZOOM_STICKS = { Camera = true, Right = true }
local function ZoomStick(_, stick, x, y)
    padZoom.evName = tostring(stick)
    if not ZOOM_STICKS[stick] then return end
    padZoom.evY = tonumber(y) or 0
    padZoom.evT = GetTime and GetTime() or 0
    if math.abs(padZoom.evY) > 0.4 then padZoom.evSeen = true end
end
-- Pendant L1 + R1 + stick droit (zoom), la camera ne tourne pas : le stick va aussi au jeu (un
-- addon ne peut pas l'en empecher), donc sa vitesse de rotation au stick passe a 0 le temps de
-- l'appui, puis revient. Valeurs d'origine gardees en sauvegarde : rendues a la connexion si le
-- jeu s'est ferme pendant l'appui (Nearyn 13/12).
local LOOK_CVARS = { "GamePadCameraYawSpeed", "GamePadCameraPitchSpeed" }
function DWE.PadLookFreeze(on)
    if not (GetCVar and SetCVar) or (InCombatLockdown and InCombatLockdown()) then return end
    if on then
        if DialogueWheelE_PadLookRestore then return end
        local saved = {}
        for _, k in ipairs(LOOK_CVARS) do
            local ok, v = pcall(GetCVar, k)
            if ok and v ~= nil then saved[k] = v end
        end
        if not next(saved) then return end
        DialogueWheelE_PadLookRestore = saved
        for k in pairs(saved) do pcall(SetCVar, k, "0") end
    else
        local saved = DialogueWheelE_PadLookRestore
        if type(saved) ~= "table" then DialogueWheelE_PadLookRestore = nil return end
        for k, v in pairs(saved) do pcall(SetCVar, k, v) end
        DialogueWheelE_PadLookRestore = nil
    end
end
function DWE.PadZoomStick(on, c)
    -- (vitesse de rotation a 0 : ne suffisait pas, Nearyn 13/12 ; plus posee, seulement rendue
    -- si une ancienne version l'avait laissee)
    if not on and DialogueWheelE_PadLookRestore then pcall(DWE.PadLookFreeze, false) end
    c = c or DWE.padCatcher
    if not c.EnableGamePadStick or InCombatLockdown() then return end
    if not (c.HasScript and c:HasScript("OnGamePadStick")) then return end -- (client sans ce script)
    if on then
        c:SetScript("OnGamePadStick", ZoomStick)
        pcall(c.EnableGamePadStick, c, true)
    else
        pcall(c.EnableGamePadStick, c, false)
        c:SetScript("OnGamePadStick", nil)
        pcall(c.EnableGamePadStick, c, false)
    end
end
-- (cadre qui se cache : son stick lache, et le zoom remis a zero)
function DWE.PadZoomRelease(catcher)
    if padZoom.stick and padZoom.catcher == catcher then padZoom.stick = nil DWE.PadZoomStick(false, catcher) end
    padZoom.t, padZoom.drive, padZoom.game, padZoom.evY, padZoom.evSeen, padZoom.base = nil, nil, nil, nil, nil, nil
end
DWE.padCatcher:HookScript("OnHide", function()
    if padZoom.stick then padZoom.stick = nil DWE.PadZoomStick(false, padZoom.catcher) end
    padZoom.evY = nil
    if DWE.padHeld then wipe(DWE.padHeld) end
end)

DWE.padCatcher:SetScript("OnUpdate", function(self, el)
    pcall(DWE.PadZoomTick, el)
    self.lookT = (self.lookT or 0) + el
    if self.lookT < 0.1 then return end
    self.lookT = 0
    -- Fenetres de DialogueUI (livre, parchemin) : elles font defiler leur texte au stick droit,
    -- en meme temps que la camera. Avec Storytale, le stick droit reste a la camera partout ; le
    -- texte defile a la croix. Le stick leur est rendu quand Storytale lache la manette.
    if not InCombatLockdown() then
        for _, n in ipairs({ "DUIBookFrame", "DUIQuestFrame" }) do
            local dui = rawget(_G, n)
            if type(dui) == "table" and dui.IsShown and dui:IsShown() and dui.IsGamePadStickEnabled then
                local okS, on = pcall(dui.IsGamePadStickEnabled, dui)
                local sec = rawget(_G, "issecretvalue")
                if okS and not (sec and sec(on)) and on and pcall(dui.EnableGamePadStick, dui, false) then
                    DWE.PadStickMark(dui)
                end
            end
        end
    end
    -- Livre de DialogueUI cache derriere celui de Storytale : le clavier passe au livre de Storytale.
    local duiB = rawget(_G, "DUIBookFrame")
    if type(duiB) == "table" and duiB.IsShown and duiB:IsShown() and not InCombatLockdown()
        and DWE.BookByAddon and DWE.BookByAddon() and duiB.SetPropagateKeyboardInput then
        pcall(duiB.SetPropagateKeyboardInput, duiB, true)
    end
    -- Les fenetres du jeu restent ouvertes (invisibles) sous la roue et le livre : celles qui font
    -- defiler leur texte au stick droit le prenaient a la camera. On le leur retire tant que
    -- Storytale tient la manette, et on le leur rend ensuite (DWE.PadStickRestore).
    if not InCombatLockdown() then DWE.PadStickTake() end
    if DialogueWheelE_PadFreeLook == false then return end
    local isOn, setOn = rawget(_G, "IsGamePadFreelookEnabled"), rawget(_G, "SetGamePadFreeLook")
    if isOn and setOn and not isOn() then pcall(setOn, true) end
end)
-- Rendu au jeu quand Storytale lache la manette (le gestionnaire de fenetres du jeu decide).
function DWE.PadHoverHold(on)
    local gp = rawget(_G, "C_GamePad")
    local set = type(gp) == "table" and gp.SetAllowHoverEventsWithFreeLook
    if not set then return end
    if on then
        pcall(set, true)
        DWE.padHoverHeld = true
    elseif DWE.padHoverHeld then
        DWE.padHoverHeld = nil
        local m = DWE.PadFCM()
        local sec = rawget(_G, "issecretvalue")
        local focused = m and m.isUIFocused
        if sec and sec(focused) then focused = nil end
        pcall(set, not focused)
    end
end

-- Y : le menu du ruban d'un livre (en conversation, Y reste au jeu).
-- Y : le menu du ruban dans un livre ; en conversation, la bascule bulle / lecteur Spoken
-- (son bouton n'est jamais a l'ecran pendant un livre : pas de conflit).
local function SpokenToggleOnScreen()
    local b = DWE.spokenToggle
    return b ~= nil and b:IsVisible() and true or false
end
function DWE.PadMenuAvailable()
    return ((DWE.ribbon and DWE.ribbon:IsVisible()) or SpokenToggleOnScreen()) and true or false
end
function DWE.PadMenuButton()
    if DWE.RibbonPadToggle and DWE.ribbon and DWE.ribbon:IsVisible() then return DWE.RibbonPadToggle() end
    if DWE.RibbonPadOpen and DWE.RibbonPadOpen() then return DWE.RibbonPadToggle() end
    if SpokenToggleOnScreen() then
        DWE.ToggleDialogueText()
        return true
    end
    return false
end

DWE.padRibbon = CreateFrame("Button", "DWE_PadRibbonBtn", UIParent)
DWE.padRibbon:SetScript("OnClick", function() DWE.PadMenuButton() end)

-- Lecteur miniature de Spoken a l'ecran, hors de tout dialogue : le bouton Share (PADSOCIAL :
-- Share PS4/Xbox Series, Create PS5) ou Vue / Back (PADBACK, Xbox One) le pilote.
-- Appui court : pause / reprise ; appui long : passer ; Share maintenu + Y : liste de la file.
-- Par des raccourcis temporaires sur ces seuls boutons (pas de cadre qui ecoute la manette :
-- le jeu garde la main sur tout le reste, interagir avec un livre ou un PNJ compris).
DWE.PAD_HOLD = 0.5
DWE.PAD_DOUBLE = 0.3 -- deux appuis courts sur Share en moins de 0,3 s : ligne precedente
DWE.PAD_PLAYER_KEYS = { PADSOCIAL = true, PADBACK = true }
DWE.padPlayer = CreateFrame("Frame", "DWE_PadPlayer", UIParent) -- proprietaire des raccourcis
DWE.padPlayer:Hide()
local function PadBtn(name, fn)
    local b = CreateFrame("Button", name, UIParent)
    b:RegisterForClicks("AnyDown", "AnyUp")
    b:SetScript("OnClick", fn)
    return b
end
-- Pendant que Share est maintenu ou que la liste est ouverte (et seulement la), un cadre recoit
-- les boutons de la manette avant le jeu : Y (avec Share) ouvre la liste ; liste ouverte, la
-- croix choisit, A fait lire, Y retire, B referme. Tout le reste passe au jeu.
local function ListOpen()
    local ui = DWE.SpokenQueueUI
    return ui and ui.PadIsOpen and ui.PadIsOpen() or false
end
DWE.padList = CreateFrame("Frame", "DWE_PadList", UIParent)
DWE.padList:SetFrameStrata("FULLSCREEN_DIALOG")
DWE.padList:SetSize(1, 1)
DWE.padList:SetPoint("TOPLEFT")
DWE.padList:Hide()
function DWE.PadListRefresh()
    local want = (DWE.padPlayer.downAt or ListOpen()) and not InCombatLockdown()
    if want then DWE.padList:Show() else DWE.padList:Hide() end
end
function DWE.PadListClosed() DWE.PadListRefresh() end
if DWE.padList.EnableGamePadButton then
    DWE.padList:EnableGamePadButton(true)
    -- Relache : la manette retourne au jeu (camera au stick droit), comme pour la roue.
    DWE.padList:HookScript("OnGamePadButtonUp", function(self)
        if self.SetPropagateGamePadInput and not InCombatLockdown() then self:SetPropagateGamePadInput(true) end
    end)
    DWE.padList:SetScript("OnGamePadButtonDown", function(self, button)
        local ui = DWE.SpokenQueueUI
        local mine = false
        if ListOpen() and ui then
            mine = true
            if button == "PADDUP" then ui.PadMove(-1)
            elseif button == "PADDDOWN" then ui.PadMove(1)
            elseif button == "PAD1" then ui.PadPlay()
            elseif button == "PAD4" then ui.PadRemove()
            elseif button == "PAD3" and ui.PadStopAll then ui.PadStopAll()
            elseif button == "PAD2" then ui.PadClose()
            else mine = false end
        elseif DWE.padPlayer.downAt and button == "PAD4" and ui and ui.PadOpen then
            mine = true
            DWE.padPlayer.chord = true
            ui.PadOpen()
        end
        if DWE.PAD_PLAYER_KEYS[button] then mine = false end -- Share reste a son raccourci
        if self.SetPropagateGamePadInput and not InCombatLockdown() then self:SetPropagateGamePadInput(not mine) end
        DWE.PadListRefresh()
        return mine
    end)
end
PadBtn("DWE_PadShare", function(_, _, down)
    local p = DWE.padPlayer
    if down ~= false then
        DWE.padLastButton = "share"
        p.downAt, p.chord = GetTime and GetTime() or 0, nil
        p.listAtDown = ListOpen()
        DWE.PadListRefresh()
        return
    end
    if not p.downAt then return end
    local held = (GetTime and GetTime() or 0) - p.downAt
    local chord, wasOpen = p.chord, p.listAtDown
    p.downAt, p.chord, p.listAtDown = nil, nil, nil
    DWE.PadListRefresh()
    if chord then return end
    if wasOpen then
        if DWE.SpokenQueueUI then DWE.SpokenQueueUI.PadClose() end
        DWE.PadListRefresh()
        return
    end
    -- Plus que des lignes a la demande (petit bouton a la place du lecteur) : Share ouvre la file.
    local ui = DWE.SpokenQueueUI
    if not DWE.SpokenControlsShown() and ui and ui.NoticeShown and ui.NoticeShown() then
        ui.PadOpen()
        DWE.PadListRefresh()
        return
    end
    if not DWE.SpokenPadPress then return end
    -- Long : ligne suivante. Court : pause / reprise, sauf si un 2e appui court suit vite
    -- (double appui) : ligne precedente. La pause attend donc PAD_DOUBLE avant de partir.
    local now = GetTime and GetTime() or 0
    if held >= DWE.PAD_HOLD then
        p.tapAt = nil
        DWE.SpokenPadPress("skip")
        return
    end
    if p.tapAt and now - p.tapAt <= DWE.PAD_DOUBLE then
        p.tapAt = nil
        DWE.SpokenPadPress("prev")
        return
    end
    p.tapAt = now
    local stamp = now
    local function fire()
        if p.tapAt ~= stamp then return end
        p.tapAt = nil
        DWE.SpokenPadPress("play")
    end
    if C_Timer and C_Timer.After then C_Timer.After(DWE.PAD_DOUBLE, fire) else fire() end
end)
do
    local watch = CreateFrame("Frame", "DWE_PadPlayerWatch")
    local acc = 0
    watch:RegisterEvent("PLAYER_REGEN_DISABLED")
    watch:SetScript("OnEvent", function()
        -- Entree en combat : tous les raccourcis du lecteur sont rendus tout de suite.
        ClearOverrideBindings(DWE.padPlayer)
        DWE.padPlayer:Hide()
        DWE.padPlayer.downAt = nil
        DWE.padList:Hide()
    end)
    watch:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if acc < 0.25 then return end
        acc = 0
        if DWE.SpokenPlayersPlace then DWE.SpokenPlayersPlace() end
        if DWE.BookAvoidSpoken then pcall(DWE.BookAvoidSpoken) end
        if InCombatLockdown() then return end
        if DWE.PadTipCheck then DWE.PadTipCheck() end
        local p = DWE.padPlayer
        DWE.PadListRefresh()
        local ui = DWE.SpokenQueueUI
        local want = DWE.GamePadOn and DWE.GamePadOn() and (DWE.SpokenControlsShown()
            or (ui and ui.NoticeShown and ui.NoticeShown()))
        if want and not p:IsShown() then
            p:Show()
            if DWE.flick then DWE.flick.bind = DWE.flick.bind + 1 end
            for key in pairs(DWE.PAD_PLAYER_KEYS) do SetOverrideBindingClick(p, true, key, "DWE_PadShare") end
        elseif not want and p:IsShown() and not ListOpen() then
            if DWE.flick then DWE.flick.bind = DWE.flick.bind + 1 end
            ClearOverrideBindings(p)
            p.downAt = nil
            p:Hide()
        end
    end)
    DWE.padPlayerWatch = watch
end

-- Mode manette du jeu actif (option du jeu ou /console GamePadEnable 1).
function DWE.GamePadOn()
    if DialogueWheelE_GamePad == false then return false end
    -- Aucune manette branchee : pas de mode manette, quel que soit le reglage.
    if C_GamePad and C_GamePad.GetAllDeviceIDs then
        local ok, ids = pcall(C_GamePad.GetAllDeviceIDs)
        if ok and type(ids) == "table" and #ids == 0 then return false end
    end
    local cv0 = GetCVar and GetCVar("GamePadEnable")
    if cv0 ~= nil and tostring(cv0) == "0" then return false end
    if C_GamePad and C_GamePad.IsEnabled then
        local ok, on = pcall(C_GamePad.IsEnabled)
        if ok and on then return true end
    end
    local cv = GetCVar and GetCVar("GamePadEnable")
    return cv ~= nil and tostring(cv) == "1"
end

-- Un bouton de la manette appuye, ou un stick pousse franchement ? (sans l'API : oui)
-- Directions de stick envoyees comme des touches (PADLSTICKUP, PADRSTICKLEFT...) : un stick qui
-- derive un peu au repos en envoie sans qu'on touche la manette.
function DWE.PadStickKey(key)
    return type(key) == "string" and key:find("^PAD[LR]STICK[UDLR]") ~= nil
end
-- strict : sans manette lisible, reponse "non" (pour la veille de chaque image) au lieu de "oui".
function DWE.PadReallyTouched(strict)
    local unknown = not strict
    if not (C_GamePad and C_GamePad.GetActiveDeviceID and C_GamePad.GetDeviceMappedState) then return unknown end
    local okI, id = pcall(C_GamePad.GetActiveDeviceID)
    if not okI or not id then return unknown end
    local okS, st = pcall(C_GamePad.GetDeviceMappedState, id)
    if not okS or type(st) ~= "table" then return unknown end
    for _, b in pairs(st.buttons or {}) do if b == true then return true end end
    for _, a in pairs(st.sticks or {}) do
        if type(a) == "table" and ((tonumber(a.len) or 0) > 0.35 or math.abs(tonumber(a.x) or 0) > 0.35
            or math.abs(tonumber(a.y) or 0) > 0.35) then return true end
    end
    for _, t in pairs(st.axes or {}) do if math.abs(tonumber(t) or 0) > 0.35 then return true end end
    return false
end

-- La manette est-elle ce qui sert en ce moment (et pas seulement le mode manette active) ?
-- Derniere entree vue : un bouton de manette -> oui ; une touche du clavier -> non. Le jeu le
-- signale aussi lui-meme (GAME_PAD_ACTIVE_CHANGED) quand il bascule entre les deux.
DWE.padUsed = false
function DWE.PadInUse()
    -- Un bouton de manette appuye il y a moins de 2 minutes, et rien au clavier ou a la souris depuis.
    if not (DWE.GamePadOn() and DWE.padUsed == true and DWE.padUsedAt) then return false end
    -- Le jeu dit que la manette est l'appareil actif : vrai tant qu'il ne dit pas le contraire.
    if DWE.padActive then return true end
    return not GetTime or (GetTime() - DWE.padUsedAt) < 120
end
do
    local sense = CreateFrame("Frame", "DWE_PadSense", UIParent)
    sense:SetSize(1, 1)
    sense:SetPoint("TOPLEFT")
    -- (Aucun cadre n'ecoute les boutons de la manette en permanence : la navigation manette du
    -- jeu le voyait et se bloquait. Le jeu signale lui-meme le passage clavier <-> manette.)
    if sense.EnableKeyboard then
        sense:EnableKeyboard(true)
        if sense.SetPropagateKeyboardInput then pcall(sense.SetPropagateKeyboardInput, sense, true) end
        sense:SetScript("OnKeyDown", function(_, key)
            -- (un stick qui derive au repos envoie des "touches" de direction : pas un geste ; les
            -- sticks sont lus a part, avec un vrai seuil. Nearyn 13/12)
            if DWE.PadStickKey(key) then return end
            local pad = type(key) == "string" and key:find("^PAD") ~= nil
            DWE.PadModeSet(pad, pad, "touche " .. tostring(key))
        end)
    end
    -- Le jeu dit la manette "active" des qu'un stick bouge un peu (derive, manette posee) : on
    -- attend alors un vrai geste (bouton, stick pousse) en regardant la manette a chaque image,
    -- tant que le jeu la dit active (06/12 : sinon les sticks ne comptaient plus du tout).
    -- Une seule veille a chaque image : (1) attendre un vrai geste a la manette ; (2) en mode
    -- manette, un mouvement de souris repasse au clavier/souris (06/12 : seul le clic comptait).
    local lastX, lastY
    local function Watch(_, el)
        if sense.waiting then
            if DWE.PadReallyTouched() then
                sense.waiting = nil
                DWE.PadModeSet(true, true, "manette touchee (attente)")
            end
            return
        end
        -- Au clavier / souris : n'importe quel geste a la manette (bouton ou stick pousse) repasse
        -- en mode manette, meme quand le jeu ne signale rien (Nearyn 13/12).
        if not DWE.padUsed then
            lastX = nil
            if DWE.GamePadOn() and DWE.PadReallyTouched(true) then
                DWE.PadModeSet(true, true, "manette touchee (bouton ou stick)")
            end
            return
        end
        if not GetCursorPosition then lastX = nil return end
        local x, y = GetCursorPosition()
        -- Curseur deplace par le jeu, pas par la souris : la navigation manette du jeu le pose sur
        -- une fenetre qui s'ouvre (carte de vol). On l'ignore un instant apres l'ouverture, et tant
        -- que le jeu dit piloter le curseur a la manette (Nearyn 13/12 : les numeros de vol
        -- revenaient a l'ouverture de la carte, manette en main).
        local okC, padCursor = pcall(rawget(_G, "IsGamePadCursorControlEnabled") or function() return false end)
        if (okC and padCursor == true) or (GetTime and (DWE.padMouseGraceUntil or 0) > GetTime()) then
            lastX, lastY = x, y
            return
        end
        if lastX and (math.abs(x - lastX) + math.abs(y - lastY)) > 6 and not DWE.PadReallyTouched() then
            local moved = math.floor(math.abs(x - lastX) + math.abs(y - lastY))
            lastX = nil
            DWE.PadModeSet(false, false, "curseur deplace (" .. moved .. " px)")
            return
        end
        lastX, lastY = x, y
    end
    sense:SetScript("OnUpdate", Watch)
    pcall(sense.RegisterEvent, sense, "GAME_PAD_ACTIVE_CHANGED")
    pcall(sense.RegisterEvent, sense, "GAME_PAD_DISCONNECTED")
    pcall(sense.RegisterEvent, sense, "GLOBAL_MOUSE_DOWN")
    pcall(sense.RegisterEvent, sense, "GLOBAL_MOUSE_UP")
    sense:SetScript("OnEvent", function(_, event, active)
        if event == "GAME_PAD_ACTIVE_CHANGED" and active then
            if DWE.PadReallyTouched() then DWE.PadModeSet(true, true, "evenement manette active")
            else sense.waiting = true end
            return
        end
        -- le jeu repasse au clavier/souris, un clic, ou la manette debranchee
        sense.waiting = nil
        DWE.PadModeSet(false, false, "evenement " .. tostring(event) .. " " .. tostring(active))
    end)
end
-- Passage manette <-> clavier/souris : la roue est redessinee tout de suite (numeros 1. 2. 3.),
-- sans attendre le prochain choix (06/12).
function DWE.PadModeSet(used, active, why)
    local was = DWE.PadInUse()
    -- (journal : chaque bascule manette <-> clavier / souris et sa cause, /storytale padlog)
    if DWE.padLog and (DWE.padUsed and true or false) ~= (used and true or false) then
        DWE.padLog[#DWE.padLog + 1] = { t = GetTime and GetTime() or 0, line = "mode " .. (used and "manette" or "clavier/souris") .. " : " .. tostring(why or "?") }
        if #DWE.padLog > 300 then table.remove(DWE.padLog, 1) end
    end
    DWE.padUsed = used and true or false
    DWE.padActive = active and true or nil
    if used then DWE.padUsedAt = GetTime and GetTime() or 0 end
    if was ~= DWE.PadInUse() and DWE.UpdateVisuals and type(DWE.currentOptions) == "table"
        and #DWE.currentOptions > 0 then
        pcall(DWE.UpdateVisuals)
    end
end

-- Touche d'interaction du jeu active : option "Touche d'interaction" activee (CVar
-- SoftTargetInteract) et une touche reglee pour "Interagir avec la cible".
function DWE.BlizzInteractOn()
    -- 0 = desactivee, 1 = manette seulement, 2 = clavier/souris, 3 = toujours.
    local cv = GetCVar and GetCVar("SoftTargetInteract")
    if cv ~= nil and tostring(cv) ~= "2" and tostring(cv) ~= "3" then return false end
    return (GetBindingKey and GetBindingKey("INTERACTTARGET")) ~= nil
end

function DWE.GetEffectiveInteractKey()
    if DialogueWheelE_UseBlizzKey == false then
        return NonEmpty(DialogueWheelE_InteractKey)
    end
    return GetBindingKey and GetBindingKey("INTERACTTARGET") or nil
end

-- Touche "Dialogue" (texte de l'addon <-> fenetre Spoken/DialogueUI) : aucune par defaut.
function DWE.GetToggleKey()
    -- Seulement avec Spoken (bascule bulle de l'addon <-> lecteur de Spoken).
    if not (DWE.SpokenFocus and DWE.SpokenFocus.Available()) then return nil end
    if DialogueWheelE_ToggleKey == nil then return nil end
    return NonEmpty(DialogueWheelE_ToggleKey)
end

local keysEnabled = false

-- Echap ferme la conversation : un cadre invisible, affiche pendant la conversation, recoit
-- les touches avant le jeu ; il ne garde qu'Echap (comme "Au revoir"), tout le reste passe.
-- (Plus dans UISpecialFrames : le jeu y lisait nos cadres et la navigation manette se bloquait.)
-- Hors conversation, Echap marche comme d'habitude.
local escCatcher = CreateFrame("Frame", "DialogueWheelEEscapeCatcher", UIParent)
escCatcher:Hide()
DWE.EscapeKeys(escCatcher, function(self)
    self.silent = true
    self:Hide()
    DWE.CloseAllDialogue()
    DisableKeys()
end)
escCatcher:SetScript("OnHide", function(self) self.silent = nil end)

local function ArmEscape()
    if DialogueWheelE_EscClose ~= false then escCatcher:Show() end
end

local function DisarmEscape()
    if escCatcher:IsShown() then
        escCatcher.silent = true
        escCatcher:Hide()
    end
end

local function EnableKeys()
    if keysEnabled or InCombatLockdown() then return end
    keysEnabled = true
    DWE.needBindingClear = false
    if DialogueWheelE_WheelScroll ~= false then
        SetOverrideBindingClick(f, true, "MOUSEWHEELUP", "DWE_WheelUpBtn")
        SetOverrideBindingClick(f, true, "MOUSEWHEELDOWN", "DWE_WheelDownBtn")
    end
    if DialogueWheelE_NumberKeys ~= false and not DWE.bookMode then
        for i = 1, 9 do
            SetOverrideBindingClick(f, true, tostring(i), "DWE_NumBtn" .. i)
            SetOverrideBindingClick(f, true, "NUMPAD" .. i, "DWE_NumBtn" .. i)
        end
    end
    local toggle = DWE.GetToggleKey()
    if toggle then SetOverrideBindingClick(f, true, toggle, "DWE_ToggleTextKeyBtn") end
    local interact = DWE.GetEffectiveInteractKey()
    if interact then SetOverrideBindingClick(f, true, interact, "DWE_SelectBtn") end
    -- Toutes les touches liees a "Interagir avec la cible" (clavier et manette), pas
    -- seulement la premiere.
    DWE.padInteract = {}
    if interact then DWE.padInteract[interact] = true end
    if DialogueWheelE_UseBlizzKey ~= false and GetBindingKey then
        for _, k in ipairs({ GetBindingKey("INTERACTTARGET") }) do
            if k then DWE.padInteract[k] = true end
            if k and k ~= interact then SetOverrideBindingClick(f, true, k, "DWE_SelectBtn") end
        end
    end
    if DWE.GamePadOn() then
        SetOverrideBindingClick(f, true, "PADDUP", "DWE_PadUpBtn")
        SetOverrideBindingClick(f, true, "PADDDOWN", "DWE_PadDownBtn")
        SetOverrideBindingClick(f, true, "PAD1", "DWE_SelectBtn")
        SetOverrideBindingClick(f, true, "PAD2", "DWE_PadCloseBtn")
        -- Gauche/droite tournent les pages d'un livre ; en conversation, ils restent au jeu.
        if DWE.bookMode then
            SetOverrideBindingClick(f, true, "PADDLEFT", "DWE_PadPrevBtn")
            SetOverrideBindingClick(f, true, "PADDRIGHT", "DWE_PadNextBtn")
        end
        if DWE.padCatcher.EnableGamePadButton then DWE.padCatcher:Show() end
    end
end

-- Astuce manette, montree une seule fois (premiere conversation en mode manette).
-- Astuces manette, chacune montree une seule fois, la premiere fois que l'element sert a la
-- manette : conversation, livre (pages, ruban), lecteur miniature de Spoken (Share).
DWE.PAD_TIPS = { talk = "PAD_TIP", book = "PAD_TIP_BOOK", spoken = "PAD_TIP_SPOKEN", manual = "PAD_TIP_MANUAL", library = "PAD_TIP_LIBRARY", rubbings = "PAD_TIP_RUBBINGS" }
-- Chaque aide revient une fois par session (connexion ou /reload) ; la case "Afficher les aides
-- des boutons" (options > Manette) les coupe toutes.
DWE.padTipsShown = {}
function DWE.PadTipSeen(kind)
    if type(DialogueWheelE_PadTips) ~= "table" then
        DialogueWheelE_PadTips = { talk = DialogueWheelE_PadTipSeen == true or nil }
    end
    return DWE.padTipsShown[kind] == true
end
-- Aide affichee en permanence (option) : celle de ce qui est ouvert, tant que c'est ouvert.
function DWE.PadTipContext()
    local Lib = DWE.Library
    if Lib and Lib.rubFrame and Lib.rubFrame:IsShown() then return "rubbings" end
    if Lib and Lib.frame and Lib.frame:IsShown() and Lib.frame:GetAlpha() > 0 then return "library" end
    if DWE.padCatcher:IsShown() then
        if DWE.bookMode then return "book" end
        if DWE.BubblePadActive and DWE.BubblePadActive() then return "manual" end
        return "talk"
    end
    local ui = DWE.SpokenQueueUI
    if DWE.SpokenControlsShown() or (ui and ui.NoticeShown and ui.NoticeShown()) then return "spoken" end
    return nil
end
function DWE.PadHintsKeepOn() return DialogueWheelE_PadHintsKeep == true and DWE.PadHintsOn() end
function DWE.PadTipCheck()
    if DWE.PadHintsKeepOn() then
        local tip = DWE.padTip
        local kind = DWE.GamePadOn and DWE.GamePadOn() and DWE.PadTipContext() or nil
        if not kind then
            if tip and tip:IsShown() and tip.keep then tip:Hide() end
            return
        end
        if not (tip and tip:IsShown() and tip.kind == kind) then DWE.ShowPadTip(kind) end
        DWE.padTip.keep = true
        return
    end
    if not (DWE.PadInUse and DWE.PadInUse()) then return end
    if DWE.padTip and DWE.padTip:IsShown() then return end
    if DWE.padCatcher:IsShown() then
        local kind = DWE.bookMode and "book" or "talk"
        if not DWE.PadTipSeen(kind) then return DWE.ShowPadTip(kind) end
        -- Avance manuelle : ses boutons (L1 / R1), une fois, a la premiere bulle dans ce mode.
        if kind == "talk" and DWE.BubblePadActive and DWE.BubblePadActive() and not DWE.PadTipSeen("manual") then
            return DWE.ShowPadTip("manual")
        end
    end
    local ui = DWE.SpokenQueueUI
    if (DWE.SpokenControlsShown() or (ui and ui.NoticeShown and ui.NoticeShown()))
        and not DWE.PadTipSeen("spoken") then
        return DWE.ShowPadTip("spoken")
    end
end
function DWE.ShowPadTip(kind)
    if not DWE.PadHintsOn() then return end -- aides des boutons coupees (options > Manette)
    kind = DWE.PAD_TIPS[kind] and kind or "talk"
    DWE.PadTipSeen(kind)
    DialogueWheelE_PadTips[kind] = true
    DWE.padTipsShown[kind] = true
    if kind == "talk" then DialogueWheelE_PadTipSeen = true end
    local tip = DWE.padTip
    if not tip then
        tip = CreateFrame("Frame", "DWE_PadTip", UIParent)
        tip:SetFrameStrata("DIALOG")
        tip:SetSize(700, 30)
        -- En haut de l'ecran : en bas, les barres d'action de la manette prennent la place.
        tip:SetPoint("TOP", UIParent, "TOP", 0, -80)
        tip.bg = tip:CreateTexture(nil, "BACKGROUND")
        tip.bg:SetPoint("TOPLEFT", -40, 0)
        tip.bg:SetPoint("BOTTOMRIGHT", 40, 0)
        tip.bg:SetColorTexture(0, 0, 0, 0.55)
        tip.text = tip:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        tip.text:SetPoint("CENTER")
        tip.text:SetShadowOffset(1, -1)
        tip:SetScript("OnUpdate", function(self, el)
            if self.keep and DWE.PadHintsKeepOn() then self.t = 0; self:SetAlpha(1) return end
            self.t = (self.t or 0) + el
            if self.t > 12 then self:Hide()
            elseif self.t > 10 then self:SetAlpha((12 - self.t) / 2) end
        end)
        DWE.padTip = tip
    end
    -- (au-dessus de la bibliotheque, qui est plus haut que les conversations)
    tip:SetFrameStrata((kind == "library" or kind == "rubbings") and "FULLSCREEN_DIALOG" or "DIALOG")
    tip.kind, tip.keep = kind, nil
    tip.text:SetText(DWE.PadText(DWE.L[DWE.PAD_TIPS[kind]]))
    tip:SetWidth((tip.text:GetStringWidth() or 600) + 40)
    tip.t = 0
    tip:SetAlpha(1)
    tip:Show()
end

-- Applique tout de suite un changement de touche fait dans les options.
function DWE.RefreshBindings()
    if not keysEnabled or InCombatLockdown() then return end
    ClearOverrideBindings(f)
    DWE.padCatcher:Hide()
    keysEnabled = false
    EnableKeys()
end

function DisableKeys()
    DisarmEscape()
    DWE.padCatcher:Hide()
    keysEnabled = false
    DWE.lastQuestEvent = nil
    ResetBook(false)
    DWE.needsItemRefresh = false
    DWE.selectedRewardIndex = nil
    DWE.hasDialogueText = false
    DWE.currentOptions = {}
    DWE.HideRewardButtons()
    DWE.textBox:Hide()
    DWE.choiceBox:Hide()
    GameTooltip:Hide()
    if InCombatLockdown() then
        DWE.needBindingClear = true
        return
    end
    DWE.needBindingClear = false
    ClearOverrideBindings(f)
end
DWE.DisableKeys = DisableKeys
-- Maitre de vol en conversation : une etape de plus (region choisie, retour, depart).
function DWE.FlightTalkRebuild()
    if not (DWE.flightTalk and DWE.choiceBox:IsShown()) then return end
    BuildOptions("TAXI_SHOW")
    if #DWE.currentOptions > 0 then EnableKeys() end
end

--------------------------------------------------------------------------------
-- Commande /dwe npc : diagnostic du suivi du PNJ (a taper pendant une conversation)
--------------------------------------------------------------------------------

local function Out(msg) DEFAULT_CHAT_FRAME:AddMessage("|cff33ccff[Storytale]|r " .. msg) end
local function Safe(fn, ...)
    local ok, a, b = pcall(fn, ...)
    if not ok then return "erreur" end
    return tostring(a) .. (b ~= nil and (" " .. tostring(b)) or "")
end

local function DiagnoseNPC()
    Out("taille du PNJ : " .. tostring(DWE.NPCHeight and DWE.NPCHeight() or "?") .. " (facteur " .. tostring(DWE.NPCSizeFactor and DWE.NPCSizeFactor() or "?") .. ")")
    if DWE.NPCModel then
        local mx, my = DWE.ModelBubbleOffset()
        Out("modele : " .. tostring(DWE.NPCModel()) .. " (decalage de bulle " .. string.format("%.1f, %.1f", mx, my)
            .. ", zoom " .. string.format("%.2f", DWE.FollowZoom() or 1) .. ")")
        for _, p in ipairs(DWE.ModelBubblePoints() or {}) do
            Out(string.format("  reglage : zoom %.2f -> %.1f, %.1f", p.z, p.x, p.y))
        end
        local wt = type(DialogueWheelE_ModelWheel) == "table" and DialogueWheelE_ModelWheel[DWE.NPCModel()]
        for _, p in ipairs(type(wt) == "table" and wt.pts or {}) do
            Out(string.format("  roue : zoom %.2f -> ecart %.1f, hauteur %.1f", p.z, p.x, p.y))
        end
    end
    Out("npc existe=" .. Safe(UnitExists, "npc") .. " nom=" .. Safe(UnitName, "npc")
        .. " | softinteract existe=" .. Safe(UnitExists, "softinteract") .. " =npc:" .. Safe(UnitIsUnit, "softinteract", "npc"))
    local cvars = {}
    for _, k in ipairs({ "SoftTargetInteract", "SoftTargetNameplateInteract", "nameplateShowFriends", "nameplateShowFriendlyNPCs", "nameplateShowAll" }) do
        cvars[#cvars + 1] = k .. "=" .. tostring(GetCVar and GetCVar(k))
    end
    Out("CVars : " .. table.concat(cvars, ", "))
    if not C_NamePlate then Out("C_NamePlate absent") return end
    local soft = C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("softinteract")
    Out("plaque softinteract : " .. (soft and ("trouvee, interdite=" .. Safe(soft.IsForbidden, soft) .. " visible=" .. Safe(soft.IsVisible, soft)) or "aucune"))
    local np = C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("npc")
    Out("plaque npc : " .. (np and ("trouvee, jeton=" .. tostring(np.namePlateUnitToken) .. " interdite=" .. Safe(np.IsForbidden, np) .. " visible=" .. Safe(np.IsVisible, np)) or "aucune")
        .. (soft and (" | jeton softinteract=" .. tostring(soft.namePlateUnitToken) .. " nom=" .. Safe(UnitName, soft.namePlateUnitToken or "")) or ""))
    local plates = C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}
    Out(#plates .. " plaque(s) lisible(s)")
    -- (plaques verrouillees par le jeu : GetNamePlates ne les donne pas sans "true")
    local all = C_NamePlate.GetNamePlates and select(2, pcall(C_NamePlate.GetNamePlates, true))
    local locked = 0
    if type(all) == "table" then for _, pl in ipairs(all) do if pl.IsForbidden and pl:IsForbidden() then locked = locked + 1 end end end
    Out(locked .. " plaque(s) verrouillee(s) par le jeu | en combat=" .. tostring(InCombatLockdown and InCombatLockdown())
        .. " | donjon=" .. tostring(IsInInstance and select(1, IsInInstance())) .. " | zone=" .. tostring(GetSubZoneText and GetSubZoneText()))
    for i, plate in ipairs(plates) do
        local token = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
        Out(("  %d. %s nom=%s =npc:%s visible=%s"):format(i, tostring(token), Safe(UnitName, token), Safe(UnitIsUnit, token, "npc"), Safe(plate.IsVisible, plate)))
    end
    Out("suivi lance=" .. tostring(DWE.FollowerRunning and DWE.FollowerRunning()) .. " relances=" .. tostring(DWE.followRestarts or 0)
        .. " PNJ retenu=" .. tostring(DWE.LastNPCGUID and DWE.LastNPCGUID() ~= nil))
    Out("suivi actif=" .. tostring(DWE.IsFollowingNPC()) .. " option=" .. tostring(DialogueWheelE_AttachNPC ~= false)
        .. (DWE.followError and (" | dernier refus : " .. DWE.followError) or ""))
end

SLASH_DIALOGUEWHEELE1 = "/storytale"
SLASH_DIALOGUEWHEELE2 = "/dwe"
SlashCmdList.DIALOGUEWHEELE = function(msg)
    msg = (msg or ""):lower()
    if msg:match("^%s*restorepos") then
        -- Remet les places reglees a la main d'avant le dernier "Reinitialiser position et taille".
        if DWE.RestoreCalibrations and DWE.RestoreCalibrations() then
            Out("places d'avant la remise a zero restaurees.")
        else
            Out("aucune sauvegarde.")
        end
    elseif msg:match("npc") then
        DiagnoseNPC()
    elseif msg:match("^errors") then
        DWE.ErrorsReport(msg:match("^errors%s+(%S+)"))
    elseif msg:match("^%s*perfui") then
        -- Mesure du temps passe a cacher l'interface (option Cacher l'interface).
        if DWE.hidePerf then
            DWE.PerfReport()
        else
            DWE.StartHidePerf()
            print("|cffd4af37Storytale|r perfui : mesure en cours. Parle a un PNJ, puis retape /storytale perfui.")
        end
    elseif msg:match("^%s*padicons") then
        -- Diagnostic : comment le jeu nomme et dessine les boutons de la manette (icones).
        local function P(t) print("|cffd4af37Storytale|r " .. tostring(t):gsub("|", "||")) end
        for _, k in ipairs({ "PAD1", "PAD2", "PAD3", "PAD4", "PADLSHOULDER", "PADLTRIGGER", "PADSOCIAL", "PADBACK", "PADDUP" }) do
            local a = GetBindingText and GetBindingText(k) or "?"
            local b = GetBindingText and GetBindingText(k, "KEY_ABBR_") or "?"
            local ok, c = pcall(function() return GetBindingText(k, "", true) end)
            P(k .. " = " .. tostring(a) .. " / " .. tostring(b) .. " / " .. tostring(ok and c))
        end
        local gp = rawget(_G, "C_GamePad")
        if type(gp) == "table" then
            local names = {}
            for k in pairs(gp) do names[#names + 1] = k end
            table.sort(names)
            P("C_GamePad: " .. table.concat(names, ", "))
            local okA, id = pcall(function() return gp.GetActiveDeviceID and gp.GetActiveDeviceID() end)
            P("active device=" .. tostring(okA and id))
            if okA and id and gp.GetDeviceRawState then
                local okR, st = pcall(gp.GetDeviceRawState, id)
                if okR and type(st) == "table" then
                    for k, v in pairs(st) do if type(v) ~= "table" then P("raw." .. tostring(k) .. "=" .. tostring(v)) end end
                end
            end
            if okA and id and gp.GetDeviceMappedState then
                local okM, st = pcall(gp.GetDeviceMappedState, id)
                if okM and type(st) == "table" then
                    for k, v in pairs(st) do if type(v) ~= "table" then P("mapped." .. tostring(k) .. "=" .. tostring(v)) end end
                end
            end
        else
            P("C_GamePad: none")
        end
        for _, c in ipairs({ "GamePadIconStyle", "GamePadButtonStyle", "GamePadGlyphStyle", "GamePadType", "GamePadControllerType" }) do
            local ok, v = pcall(GetCVar, c)
            if ok and v ~= nil then P("cvar " .. c .. "=" .. tostring(v)) end
        end
        local atlas = C_Texture and C_Texture.GetAtlasInfo
        local found = {}
        for _, n in ipairs({ "Gamepad_Ltr_A_64", "Gamepad_Ltr_A_32", "Gamepad_Shp_Cross_64", "Gamepad_Shp_Cross_32",
            "Gamepad_Gen_1_64", "Gamepad_Glyphs_Xbox_A", "gamepad_glyphs_xbox_a", "gamepad-glyphs-xbox-a",
            "gamepad-xbox1-buttona-normal", "Gamepad_Xbox1_ButtonA_Normal", "gamepad_xbox1_buttona_normal",
            "gamepad-ps-buttoncross-flat-normal", "gamepad_ps_buttoncross_flat_normal", "Gamepad_PS_ButtonCross_Flat_Normal",
            unpack(DWE.PAD_DPAD_ATLASES or {}) }) do
            if atlas and atlas(n) then found[#found + 1] = n end
        end
        P("atlas: " .. (#found > 0 and table.concat(found, ", ") or "none"))
        local fid = rawget(_G, "GetFileIDFromPath")
        if fid then
            for _, f in ipairs({ "Interface\\Gamepad\\Gamepad_Glyphs_Xbox", "Interface\\Gamepad\\GamepadGlyphs",
                "Interface\\Gamepad\\Xbox1", "Interface\\Gamepad\\PS" }) do
                P(f .. " = " .. tostring(fid(f)))
            end
        end
    elseif msg:match("^%s*libtime") then
        local Lib = DWE.Library
        for _, line in ipairs(Lib and Lib.PerfReport and Lib.PerfReport() or {}) do print("|cffd4af37Storytale|r " .. line) end
    elseif msg:match("^%s*libpose") then
        -- Reglage de la vue des modeles 3D : /storytale libpose shelf|lectern distance lacet tangage roulis
        local which, d, fa, pi, ro = msg:match("^%s*libpose%s+(%a+)%s*([%d%.%-]*)%s*([%d%.%-]*)%s*([%d%.%-]*)%s*([%d%.%-]*)")
        local Lib = DWE.Library
        local pose = Lib and (which == "lectern" and Lib.LECTERN_BOOK_POSE or which == "lecternscroll" and Lib.LECTERN_POSE or which == "shelf" and Lib.SHELF_POSE
            or which == "letter" and Lib.SHELF_POSES and Lib.SHELF_POSES.letter or which == "plate" and Lib.SHELF_POSES and Lib.SHELF_POSES.plate or which == "sheet" and Lib.SHEET_POSE)
        if pose then
            pose.dist = tonumber(d) or pose.dist
            pose.yaw = tonumber(fa) or pose.yaw
            pose.pitch = tonumber(pi) or pose.pitch
            pose.roll = tonumber(ro) or pose.roll
            if Lib.Refresh then Lib.Refresh() end
            Out(string.format("%s : %.2f %d %d %d", which, pose.dist, pose.yaw, pose.pitch, pose.roll))
        end
    elseif msg:match("^%s*librar") or msg:match("^%s*biblio") then
        if DWE.Library and msg:match("rub") then DWE.Library.ToggleRubbings()
        elseif DWE.Library and msg:match("reset") then DWE.Library.ResetLayout()
        elseif DWE.Library and msg:match("scroll") then DWE.Library.ScrollPicker()
        elseif DWE.Library then DWE.Library.Toggle() end
    elseif msg:match("forget") then
        local n = DWE.SpokenFocus and DWE.SpokenFocus.ForgetOpenBook and DWE.SpokenFocus.ForgetOpenBook() or 0
        Out("livre ouvert considere comme jamais ecoute (" .. n .. " ligne(s) oubliee(s)).")
    elseif msg:match("^%s*followlog") then
        DWE.followLog = not DWE.followLog
        Out("journal du suivi du PNJ : " .. (DWE.followLog and "active" or "coupe") .. ".")
    elseif msg:match("^%s*gpsvoir") then
        local on = DWE.GpsSeeToggle and DWE.GpsSeeToggle()
        Out("repere du GPS : " .. (on and "affiche (ligne rose = ou le GPS voit le PNJ)" or "cache") .. ".")
    elseif msg:match("^%s*testcam") then
        -- Fonctions candidates pour lire la camera (05/12) : on affiche ce qu'elles renvoient.
        local function Try(label, fn, ...)
            if type(fn) ~= "function" then Out(label .. " : absente") return end
            local r = { pcall(fn, ...) }
            local parts = {}
            for i = 2, #r do
                local v = r[i]
                if type(v) == "table" then
                    local kv = {}
                    for k, x in pairs(v) do if type(x) ~= "table" and type(x) ~= "function" then kv[#kv + 1] = tostring(k) .. "=" .. tostring(x) end end
                    parts[#parts + 1] = "{" .. table.concat(kv, ", ") .. "}"
                else
                    parts[#parts + 1] = tostring(v)
                end
            end
            Out(label .. " : " .. (r[1] and "" or "ERREUR ") .. table.concat(parts, " | "))
        end
        local cm = rawget(_G, "C_Commentator") or {}
        Try("Commentator.GetCamera", cm.GetCamera)
        Try("Commentator.GetCameraPosition", cm.GetCameraPosition)
        Try("Commentator.GetCameraCollision", cm.GetCameraCollision)
        Try("GetCursorCenterPosition", rawget(_G, "GetCursorCenterPosition"))
        Try("GetUICameraInfo", rawget(_G, "GetUICameraInfo"))
        Try("GetCameraFOVDefaults", rawget(_G, "GetCameraFOVDefaults"))
        local npm = rawget(_G, "C_NamePlateManager") or {}
        Try("IsNamePlateUnitBehindCamera(npc)", npm.IsNamePlateUnitBehindCamera, "npc")
        Try("IsNamePlateUnitBehindCamera(target)", npm.IsNamePlateUnitBehindCamera, "target")
        local tti = rawget(_G, "C_TooltipInfo") or {}
        Try("TooltipInfo.GetWorldCursor", tti.GetWorldCursor)
        local okP, p1, p2 = pcall(UnitPosition, "player")
        local okF, fa = pcall(GetPlayerFacing)
        Out(string.format("joueur %.1f %.1f, face %.0f", okP and p1 or 0, okP and p2 or 0, okF and fa and math.deg(fa) or -1))
    elseif msg:match("^%s*apisouris") then
        -- Toutes les fonctions du jeu liees a la souris, au curseur et a la camera (05/12 : chercher
        -- de quoi mesurer la rotation de la camera au clic gauche).
        local out = {}
        local pats = { "mouse", "cursor", "camera", "mouselook", "yaw", "pitch", "view", "freelook", "turn" }
        local function Hit(k)
            local l = k:lower()
            for _, p in ipairs(pats) do if l:find(p, 1, true) then return true end end
            return false
        end
        for k, v in pairs(_G) do
            if type(k) == "string" and Hit(k) then
                if type(v) == "function" then out[#out + 1] = k .. "()"
                elseif type(v) == "table" and k:find("^C_") then
                    for k2, v2 in pairs(v) do if type(v2) == "function" then out[#out + 1] = k .. "." .. k2 .. "()" end end
                end
            end
        end
        -- Espaces de noms C_ qui ont une fonction au nom parlant (C_Camera..., C_Cursor...)
        for k, v in pairs(_G) do
            if type(k) == "string" and k:find("^C_") and type(v) == "table" and not Hit(k) then
                for k2, v2 in pairs(v) do
                    if type(k2) == "string" and type(v2) == "function" and Hit(k2) then out[#out + 1] = k .. "." .. k2 .. "()" end
                end
            end
        end
        -- CVars de la camera et de la souris lisibles
        local cv = {}
        for _, n in ipairs({ "cameraYawMoveSpeed", "cameraPitchMoveSpeed", "mouseSpeed", "cameraSmoothStyle", "cameraYaw", "cameraPitch",
            "cameraSavedYaw", "cameraSavedPitch", "cameraSavedDistance", "cameraView", "cameraBackDistance", "cameraFov" }) do
            local ok, v = pcall(GetCVar, n)
            cv[#cv + 1] = n .. "=" .. tostring(ok and v)
        end
        table.sort(out)
        DWE.PadShowText(#out .. " fonctions :\n" .. table.concat(out, "\n") .. "\n\nCVars : " .. table.concat(cv, " "))
        Out("fonctions souris/camera : " .. #out .. " (Ctrl+C dans la fenetre).")
    elseif msg:match("^%s*pnj") then
        -- Places des PNJ relevees en jeu (absents des donnees) : une ligne par PNJ, a copier.
        local lines = DWE.NpcPlacesText and DWE.NpcPlacesText() or {}
        DWE.PadShowText(#lines > 0 and table.concat(lines, "\n") or "(aucun PNJ releve pour l'instant)")
        Out("PNJ releves : " .. #lines .. " (Ctrl+C dans la fenetre).")
    elseif msg:match("^%s*camlog") then
        -- Journal de la camera : une premiere fois pour commencer, une seconde pour arreter et
        -- l'afficher (Ctrl+C dans la fenetre).
        local on = DWE.CamLogToggle and DWE.CamLogToggle()
        if on then
            Out("journal de la camera : en route. Retape /storytale camlog pour l'arreter et l'afficher.")
        else
            DWE.PadShowText(table.concat(DWE.camLog or {}, "\n"))
            Out("journal de la camera : arrete (" .. #(DWE.camLog or {}) .. " lignes, Ctrl+C dans la fenetre).")
        end
    elseif msg:match("^%s*fenetres") then
        -- Diagnostic : fenetres ouvertes vues par Storytale (la roue passe dessous), et place de la roue.
        local list = DWE.OpenWindows and DWE.OpenWindows() or {}
        Out("fenetres ouvertes : " .. (#list > 0 and table.concat(list, ", ") or "aucune") .. " | couche roue=" .. tostring(DWE.choiceBox and DWE.choiceBox:GetFrameStrata()))
        -- Fenetres sous la souris : nom, couche, niveau, et l'ancetre direct de UIParent.
        do
            local foci = {}
            local gmf = rawget(_G, "GetMouseFoci")
            if gmf then local ok, t = pcall(gmf) if ok and type(t) == "table" then foci = t end
            else local gm = rawget(_G, "GetMouseFocus") if gm then local ok, f = pcall(gm) if ok and f then foci = { f } end end end
            for _, f in ipairs(foci) do
                local ok, line = pcall(function()
                    local top = f
                    while top:GetParent() and top:GetParent() ~= UIParent and top:GetParent() ~= WorldFrame do top = top:GetParent() end
                    return string.format("souris : %s (%s %d) | fenetre : %s (%s %d) toplevel=%s deplacable=%s souris=%s",
                        tostring(f:GetName()), f:GetFrameStrata(), f:GetFrameLevel(), tostring(top:GetName()),
                        top:GetFrameStrata(), top:GetFrameLevel(), tostring(top:IsToplevel()), tostring(top:IsMovable()),
                        tostring(top:IsMouseEnabled()))
                end)
                Out(ok and line or ("souris : erreur " .. tostring(line)))
            end
            if #foci == 0 then Out("souris : rien sous la souris") end
        end
        -- Place de la roue a l'ecran : lisible, ou cachee par le jeu (valeur secrete) ?
        local cb = DWE.choiceBox
        local sec = rawget(_G, "issecretvalue")
        local function R(f)
            if not f then return "nil" end
            local okL, l = pcall(f.GetLeft, f)
            if not okL then return "erreur(" .. tostring(l) .. ")" end
            if sec and sec(l) then return "secret" end
            if type(l) ~= "number" then return tostring(l) end
            local okM, v = pcall(function() return string.format("%.0f", l * f:GetEffectiveScale()) end)
            return okM and v or ("illisible(" .. tostring(v) .. ")")
        end
        for _, it in ipairs({ { "roue", cb }, { "liste", DWE.listClip }, { "apercu", DWE.previewPanel } }) do
            local ok, txt = pcall(R, it[2])
            Out("place " .. it[1] .. " (gauche) : " .. (ok and txt or ("erreur " .. tostring(txt))))
        end
        do
            local okX, nx, why = pcall(DWE.NPCScreenX or function() return nil, "absent" end)
            Out("GPS 3D : " .. (okX and (nx and string.format("PNJ estime a x=%.2f (-1 gauche, 1 droite), %s", nx, tostring(why)) or ("rien (" .. tostring(why) .. ")")) or ("erreur " .. tostring(nx)))
                .. " | cote de la roue=" .. tostring(DWE.wheelSideNow == -1 and "gauche" or DWE.wheelSideNow == 1 and "droite" or "?")
                .. string.format(" | bulle decalee de %.0f", DWE.bubbleGpsShift or 0))
            Out("GPS brut : " .. tostring(DWE.gpsRaw))
            local okT, tg = pcall(UnitIsUnit, "target", "npc")
            local okM, mo = pcall(UnitIsUnit, "mouseover", "npc")
            Out("clic gauche pris par Storytale : " .. tostring(DWE.dragCatchCaps) .. " actif=" .. tostring(_G.DWE_DragCatch and _G.DWE_DragCatch:IsShown()) .. " utilise=" .. tostring(DWE.dragCatchUsed or 0))
            Out("suivi : " .. (DWE.FollowState and DWE.FollowState() or "?") .. " | cible=PNJ:" .. tostring(okT and tg)
                .. " survol=PNJ:" .. tostring(okM and mo) .. " plaques amies=" .. tostring(GetCVar and GetCVar("nameplateShowFriends")))
        end
        local okA, anc = pcall(function() local _, rel = cb:GetPoint(1) return rel and rel.GetName and rel:GetName() or tostring(rel) end)
        Out(string.format("ecran %.0f, roue accrochee a %s", UIParent:GetWidth() * UIParent:GetEffectiveScale(), okA and tostring(anc) or "?"))
    elseif msg:match("^%s*pixels") then
        -- Diagnostic du scintillement : positions de la roue et du premier choix, en pixels de
        -- l'ecran (des nombres entiers = bien cales sur les pixels).
        local function P(fr, what)
            local u = DWE.PixelSize and DWE.PixelSize(fr)
            local ok, v = pcall(fr[what], fr)
            if not (u and ok and type(v) == "number") then return "?" end
            return string.format("%.2f", v / u)
        end
        local cb = DWE.choiceBox
        local _, ph = GetPhysicalScreenSize()
        Out(string.format("ecran %s px de haut, echelle roue %.3f", tostring(ph), cb:GetEffectiveScale()))
        Out("roue : gauche " .. P(cb, "GetLeft") .. ", haut " .. P(cb, "GetTop"))
        local row = DWE.optionRows and DWE.optionRows[1]
        if row then
            Out("choix 1 : haut " .. P(row, "GetTop") .. ", bas " .. P(row, "GetBottom"))
            local g = row.pill and row.pill.dweGw2
            if g then
                Out("fond GW2 : haut " .. P(g.bg, "GetTop") .. ", bas " .. P(g.bg, "GetBottom")
                    .. " ; filet du bas : haut " .. P(g.bottom, "GetTop") .. ", bas " .. P(g.bottom, "GetBottom"))
                local t = g.bottom
                local okA, snap = pcall(function() return t:IsSnappingToPixelGrid() end)
                local okB, bias = pcall(function() return t:GetTexelSnappingBias() end)
                local okH, h = pcall(t.GetHeight, t)
                Out("filet du bas : accroche " .. tostring(okA and snap) .. ", biais " .. tostring(okB and bias)
                    .. ", hauteur " .. tostring(okH and h) .. " (" .. string.format("%.2f", (okH and h or 0) / (DWE.PixelSize(t) or 1)) .. " px)")
            end
        end
    elseif msg:match("^%s*bubblelog") then
        DWE.bubbleLog = not DWE.bubbleLog
        Out("journal de la bulle : " .. (DWE.bubbleLog and "active" or "coupe") .. ".")
    elseif msg:match("^%s*pause") then
        local v = tonumber((string.gsub(msg:match("^%s*pause%s+([%d%.,]+)") or "", ",", ".")))
        if v then DWE.SYNC_STOP = math.max(0, math.min(40, v)) end
        Out(("pause de la bulle a la fin d'une phrase : %g (/storytale pause 12 pour changer, valable pour le texte suivant)."):format(DWE.SYNC_STOP or 0))
    elseif msg:match("^%s*probe") then
        -- Diagnostic : ce que le jeu propose pour des options en lignes natives.
        local S = rawget(_G, "Settings")
        local function has(t, k) return (type(t) == "table" and type(t[k]) == "function") and "oui" or "non" end
        local okB, ver, build, _, toc = pcall(GetBuildInfo)
        Out(("jeu : %s %s toc=%s"):format(tostring(ver), tostring(build), tostring(toc)))
        for _, k in ipairs({ "RegisterVerticalLayoutCategory", "RegisterVerticalLayoutSubcategory", "RegisterAddOnSetting",
            "RegisterProxySetting", "CreateCheckbox", "CreateCheckBox", "CreateSlider", "CreateDropdown", "CreateDropDown",
            "CreateSliderOptions", "CreateControlTextContainer", "SetOnValueChangedCallback", "OpenToCategory" }) do
            Out("Settings." .. k .. " : " .. has(S, k))
        end
        for _, k in ipairs({ "CreateSettingsListSectionHeaderInitializer", "CreateSettingsButtonInitializer",
            "CreateSettingsCheckboxDropdownInitializer", "CreateSettingsCheckboxSliderInitializer", "CreateColorSwatch" }) do
            Out(k .. " : " .. ((type(rawget(_G, k)) == "function") and "oui" or "non"))
        end
        -- Forme de RegisterAddOnSetting (elle a change selon les versions du jeu) : essai sur une
        -- categorie jamais affichee.
        if has(S, "RegisterVerticalLayoutCategory") == "oui" and has(S, "RegisterAddOnSetting") == "oui" then
            local okC, cat = pcall(S.RegisterVerticalLayoutCategory, "StorytaleProbe")
            DWE.probeTbl = DWE.probeTbl or { v = true }
            local okN = okC and pcall(S.RegisterAddOnSetting, cat, "STORYTALE_PROBE_NEW", "v", DWE.probeTbl, type(true), "Probe", true)
            local okO = okC and not okN and pcall(S.RegisterAddOnSetting, cat, "Probe", "STORYTALE_PROBE_OLD", type(true), true)
            Out(("RegisterAddOnSetting : forme nouvelle=%s ancienne=%s"):format(tostring(okN), tostring(okO)))
        end
    elseif msg:match("^%s*page") then
        local v = tonumber((string.gsub(msg:match("^%s*page%s+([%d%.,]+)") or "", ",", ".")))
        -- En secondes pour l'utilisateur ; en lettres pour la bulle (environ 17,5 lettres/s).
        if v then DWE.SYNC_PAGE = math.max(0, math.min(3, v)) * 17.5 end
        Out(("marge avant une nouvelle page : %.1f s (/storytale page 1.0 pour changer, prochain texte)."):format((DWE.SYNC_PAGE or 0) / 17.5))
    elseif msg:match("^%s*delai") then
        local v = tonumber((string.gsub(msg:match("^%s*delai%s+([%d%.,]+)") or "", ",", ".")))
        if v then DWE.VOICE_LEAD = math.max(0, math.min(3, v)) end
        Out(("delai de la voix : %.1f s (/storytale delai 0.8 pour changer)."):format(DWE.VOICE_LEAD or 0))
    elseif msg:match("^%s*pointe") then
        -- Pointe de la bulle Azeroth : /storytale pointe <hauteur> <taille> [decalage]
        local y, sc, x = msg:match("^%s*pointe%s+([%-%d%.]+)%s*([%d%.]*)%s*([%-%d%.]*)")
        if y then
            DWE.gameTailY = tonumber(y)
            DWE.gameTailScale = tonumber(sc) or DWE.gameTailScale
            DWE.gameTailX = tonumber(x) or DWE.gameTailX
            if DWE.BubbleRestyle then DWE.BubbleRestyle() end
        end
        Out(("pointe : hauteur %s, taille %s, decalage %s (/storytale pointe 6 1.3 0)"):format(
            tostring(DWE.gameTailY or 6), tostring(DWE.gameTailScale or 1.3), tostring(DWE.gameTailX or 0)))
    elseif msg:match("^%s*recul") then
        local v = tonumber((string.gsub(msg:match("^%s*recul%s+([%d%.,]+)") or "", ",", ".")))
        if v then DWE.heightZoomDelay = math.max(0, math.min(3, v)) end
        Out(("camera : recul pour la hauteur apres %.1f s (/storytale recul 0 : avec la vue)."):format(DWE.heightZoomDelay or 0))
    elseif msg:match("^%s*hauteur") then
        DWE.heightDebug = not DWE.heightDebug
        Out("camera : calcul de la hauteur du PNJ " .. (DWE.heightDebug and "affiche a chaque conversation." or "masque."))
    elseif msg:match("^%s*livrelog") then
        local log = DWE.lookLog or {}
        DWE.PadShowText(#log > 0 and table.concat(log, "\n") or "(rien : ouvre un livre et tourne les pages)")
        Out("journal du livre : " .. #log .. " ligne(s). Ctrl+A puis Ctrl+C dans la fenetre.")
    elseif msg:match("^%s*sansfondu") then
        DWE.noGradient = not DWE.noGradient
        Out("bulle : " .. (DWE.noGradient and "ecriture de Storytale (normal)" or "ancien fondu du jeu (pour comparer)") .. ".")
    elseif msg:match("^%s*fondu2") then
        DWE.fadeWiggle = not DWE.fadeWiggle
        Out("essai : fondu qui bouge pendant les pauses : " .. (DWE.fadeWiggle and "oui" or "non") .. ".")
    elseif msg:match("^%s*fondu") then
        DWE.noFadeRepeat = not DWE.noFadeRepeat
        Out("essai : fondu de la bulle " .. (DWE.noFadeRepeat and "pose une seule fois par lettre" or "remis a chaque image (normal)") .. ".")
    elseif msg:match("^%s*fluide%s+voir") then
        local tr = DWE.fluidTrace or {}
        DWE.PadShowText(#tr > 0 and (tostring(tr.who) .. "\n" .. table.concat(tr, "\n")) or "(rien : /storytale fluide puis parle a un PNJ)")
        Out("journal de la bulle : " .. #tr .. " ligne(s). Ctrl+A puis Ctrl+C dans la fenetre.")
    elseif msg:match("^%s*fluide") then
        -- "/storytale fluide" active (relancer ne coupe plus) ; "/storytale fluide off" coupe.
        DWE.fluidLog = not msg:match("off")
        Out("fluidite de la bulle : " .. (DWE.fluidLog and "mesure activee (un resume a la fin de chaque replique ecrite ; /storytale fluide off pour couper)" or "mesure coupee") .. ".")
    elseif msg:match("^%s*images") then
        -- Images de la bulle affichees : fichier, transparence propre, couleur (alpha), transparence
        -- a l'ecran (pointe plus opaque que la bulle, 01/12).
        local n = 0
        local function Scan(f, depth)
            if depth > 3 then return end
            for _, r in ipairs({ f:GetRegions() }) do
                if r.IsShown and r:IsShown() and r.GetTexture then
                    local okT, tex = pcall(r.GetTexture, r)
                    local _, _, _, va = r:GetVertexColor()
                    local okE, ea = pcall(r.GetEffectiveAlpha, r)
                    local w, h = r:GetSize()
                    n = n + 1
                    Out(string.format("%s | alpha %.2f | couleur %.2f | ecran %s | %dx%d | %s", tostring(okT and tex or "?"):match("[^\\/]+$") or "?",
                        r:GetAlpha() or -1, va or -1, okE and ea and string.format("%.2f", ea) or "?", w or 0, h or 0, r.GetDrawLayer and (r:GetDrawLayer()) or ""))
                end
            end
            for _, c in ipairs({ f:GetChildren() }) do Scan(c, depth + 1) end
        end
        if DWE.bubble then Scan(DWE.bubble, 0) end
        Out(n .. " image(s), opacite du reglage " .. tostring(DialogueWheelE_Opacity))
    elseif msg:match("^%s*sync") then
        DWE.bubbleSyncDebug = not DWE.bubbleSyncDebug
        Out("suivi de la voix (bulle) : diagnostic " .. (DWE.bubbleSyncDebug and "active" or "coupe") .. ".")
    elseif msg:match("^%s*compare") then
        DWE.padCompareDebug = not DWE.padCompareDebug
        Out("comparaison manette : diagnostic " .. (DWE.padCompareDebug and "active" or "coupe") .. ".")
    elseif msg:match("^%s*lag") then
        local log = DWE.lagLog or {}
        DWE.PadShowText(#log > 0 and table.concat(log, "\n") or "(aucun clic mesure)")
        Out("lag : " .. #log .. " clic(s) mesure(s). Ctrl+C dans la fenetre.")
    elseif msg:match("^%s*padoff") then
        -- Test : plus aucun cadre de Storytale n'ecoute la manette (jusqu'au /reload).
        for _, fr in ipairs({ rawget(_G, "DWE_PadSense"), DWE.padCatcher, DWE.padList }) do
            if fr and fr.EnableGamePadButton and not InCombatLockdown() then pcall(fr.EnableGamePadButton, fr, false) end
        end
        DWE.padOff = true
        Out("manette : Storytale n'ecoute plus aucun bouton jusqu'au /reload (test).")
    elseif msg:match("^%s*flick") then
        -- (DWE.FlickWho : d'ou vient chaque affichage / masquage de l'infobulle, 2 exemples de chaque.)
        -- Diagnostic du scintillement : pendant 6 s, ce qui change (infobulle, cible manette, raccourcis).
        local fl = { bind = 0, mark = 0, show = 0, hide = 0, soft = 0, cap = 0, fade = 0, who = {}, seen = {} }
        DWE.flick = fl
        local w = DWE.flickWatch or CreateFrame("Frame")
        DWE.flickWatch = w
        pcall(w.RegisterEvent, w, "PLAYER_SOFT_INTERACT_CHANGED")
        local lastCap
        w:SetScript("OnEvent", function() if DWE.flick then DWE.flick.soft = DWE.flick.soft + 1 end end)
        w:SetScript("OnUpdate", function()
            local c = DWE.padCatcher and DWE.padCatcher:IsShown() or false
            if lastCap ~= nil and c ~= lastCap and DWE.flick then DWE.flick.cap = DWE.flick.cap + 1 end
            lastCap = c
        end)
        Out("scintillement : mesure pendant 6 s, vise la stele maintenant...")
        C_Timer.After(6, function()
            w:SetScript("OnUpdate", nil)
            pcall(w.UnregisterAllEvents, w)
            DWE.flick = nil
            for _, w2 in ipairs(fl.who) do Out(w2) end
            Out(string.format("cible=%d infobulle(montre=%d cache=%d ligne=%d estompe=%d) raccourcisShare=%d capteur=%d livre=%s",
                fl.soft, fl.show, fl.hide, fl.mark, fl.fade, fl.bind, fl.cap, tostring(DWE.bookMode)))
        end)
    elseif msg:match("^%s*vols") then
        -- Maitre de vol ouvert : chaque destination et la region que Storytale lui donne.
        if not (DWE.FlightTalkData and NumTaxiNodes and NumTaxiNodes() > 0) then Out("vols : parle d'abord a un maitre de vol.") return end
        local dests = DWE.FlightTalkData()
        local out = {}
        for _, d in ipairs(dests) do out[#out + 1] = d.name .. "  ->  " .. d.region end
        DWE.PadShowText(table.concat(out, "\n"))
        Out("vols : " .. #dests .. " destinations dans la fenetre (Ctrl+C).")
    elseif msg:match("^%s*padlog") then
        local out, t0 = {}, GetTime and GetTime() or 0
        for _, e in ipairs(DWE.padLog) do out[#out + 1] = string.format("%.1f ", e.t - t0) .. e.line end
        DWE.PadShowText(table.concat(out, "\n"))
        Out("padlog : Ctrl+C dans la fenetre (" .. #out .. " lignes).")
    elseif msg:match("^%s*pad") then
        -- Diagnostic manette : ce que Storytale voit (a taper avec le lecteur Spoken affiche).
        local fl = rawget(_G, "IsGamePadFreelookEnabled")
        local cc = rawget(_G, "IsGamePadCursorControlEnabled")
        Out("cameraLibre=" .. tostring(fl and fl()) .. " curseur=" .. tostring(cc and cc()))
        Out("manette=" .. tostring(DWE.GamePadOn and DWE.GamePadOn()) .. " lecteurSpoken=" .. tostring(DWE.SpokenPlayerShown and DWE.SpokenPlayerShown())
            .. " ecoute=" .. tostring(DWE.padPlayer and DWE.padPlayer:IsShown()) .. " dernierBouton=" .. tostring(DWE.padLastButton))
        -- Lecteur Spoken pendant un livre : ce qui joue, le livre ouvert, et pourquoi c'est cache.
        local F = DWE.SpokenFocus
        local env = rawget(_G, "SpokenEnv")
        local q = type(env) == "table" and env.SoundQueue
        local api = DWE.SpokenAPI and DWE.SpokenAPI()
        local now = (api and api:GetNowPlaying()) or (q and q.GetNowPlaying and q:GetNowPlaying())
        local mini = rawget(_G, "SpokenMinimalPlayerFrame")
        local function fa(f) return f and (tostring(f:IsShown()) .. "/" .. string.format("%.2f", f:GetAlpha() or 0)) or "nil" end
        Out("joue=" .. tostring(now and F and F.GroupKey and F.GroupKey(now)) .. " livreOuvert=" .. tostring(ItemTextGetItem and ItemTextGetItem())
            .. " livreMode=" .. tostring(DWE.bookMode) .. " etranger=" .. tostring(F and F.ForeignSpeaking and F.ForeignSpeaking())
            .. " pause=" .. tostring(DWE.SpokenAPI and DWE.SpokenAPI() and DWE.SpokenAPI():IsPaused()))
        Out("mini=" .. fa(mini) .. " dui=" .. fa(rawget(_G, "SpokenDialogueUIPlayerFrame")) .. " roue=" .. tostring(DWE.choiceBox and DWE.choiceBox:IsShown())
            .. " cacheEnAttente=" .. tostring(DWE.spokenHeldHide) .. " attente=" .. tostring(F and F.HeldOnly and F.HeldOnly()))
        local kc, dq = DWE.duiKC, rawget(_G, "DUIQuestFrame")
        Out("controles=" .. tostring(DWE.SpokenControlsShown and DWE.SpokenControlsShown()) .. " shareActif=" .. tostring(DWE.PadPlayerActive and DWE.PadPlayerActive())
            .. " capteur=" .. tostring(DWE.padCatcher and DWE.padCatcher:IsShown()) .. " parchemin=" .. fa(dq)
            .. " clavierDUI=" .. tostring(kc and kc:IsShown()) .. " share=" .. tostring(GetBindingAction and GetBindingAction("PADSOCIAL", true))
            .. "/" .. tostring(GetBindingAction and GetBindingAction("PADBACK", true)))
        -- Qui tient le stick ou les boutons de la manette (cadres affiches).
        local f, n, list = EnumerateFrames and EnumerateFrames(), 0, {}
        while f and n < 20000 do
            n = n + 1
            local okS, st = pcall(function() return f.IsGamePadStickEnabled and f:IsGamePadStickEnabled() end)
            local okB, bt = pcall(function() return f.IsGamePadButtonEnabled and f:IsGamePadButtonEnabled() end)
            local sec = rawget(_G, "issecretvalue")
            if sec and (sec(st) or sec(bt)) then
                okS, okB = false, false -- cadres proteges : on note leur nom seulement s'ils sont affiches
                local okV, vis = pcall(f.IsVisible, f)
                if okV and not sec(vis) and vis then list[#list + 1] = tostring(f:GetName() or "?") .. "[secret]" end
            end
            if ((okS and st) or (okB and bt)) and f:IsVisible() then
                local okP, pr = pcall(function() return f.GetPropagateGamePadInput and f:GetPropagateGamePadInput() end)
                if sec and sec(pr) then okP = false end
                list[#list + 1] = tostring(f:GetName() or "?") .. (st and "[stick]" or "") .. (bt and "[btn]" or "")
                    .. (okP and pr ~= nil and ("p=" .. tostring(pr)) or "") .. string.format("a%.1f", f:GetEffectiveAlpha() or 1)
            end
            f = EnumerateFrames(f)
        end
        Out("manette tenue par: " .. (#list > 0 and table.concat(list, " ") or "aucun"))
        local cv = {}
        for _, k in ipairs({ "GamePadCursorAutoEnable", "GamePadCursorAutoDisableSticks", "GamePadCameraYawSpeed", "GamePadCameraPitchSpeed", "GamePadEnable" }) do
            cv[#cv + 1] = k:gsub("GamePad", "") .. "=" .. tostring(GetCVar and GetCVar(k))
        end
        Out("cvars: " .. table.concat(cv, " "))
        local af = DWE.PadActiveFrame()
        Out("fenetreActive=" .. tostring(af and (af.GetName and af:GetName() or "?") or "nil")
            .. (af and string.format(" alpha=%.2f", af:GetEffectiveAlpha() or 1) or "")
            .. " gestionnaire=" .. tostring(DWE.PadFCM() ~= nil) .. " rendus=" .. tostring(DWE.padUnfocusN or 0)
            .. " derniere=" .. tostring(DWE.padUnfocusLast) .. " apres=" .. tostring(DWE.padUnfocusAfter))
        do
            local m = DWE.PadFCM()
            local names = {}
            local okL, list = pcall(rawget, m or {}, "shownFrames")
            local secf = rawget(_G, "issecretvalue")
            if okL and type(list) == "table" then
                for _, f in ipairs(list) do
                    local okN, n = pcall(f.GetName, f)
                    local okA, a = pcall(f.GetEffectiveAlpha, f)
                    names[#names + 1] = tostring(okN and not (secf and secf(n)) and n or "?")
                        .. ((okA and not (secf and secf(a))) and string.format("(%.2f)", a or 1) or "")
                end
            end
            local okF, foc = pcall(rawget, m or {}, "isUIFocused")
            Out("liste du jeu: " .. (#names > 0 and table.concat(names, " ") or "vide")
                .. " | interface prise=" .. tostring(okF and not (secf and secf(foc)) and foc))
        end
        -- Systeme de selection de panneau a la manette du jeu : ses fonctions.
        do
            local m = DWE.PadFCM()
            local fn, seen = {}, {}
            local t = m
            for _ = 1, 4 do
                if type(t) ~= "table" then break end
                for k, v in pairs(t) do
                    if type(k) == "string" and type(v) == "function" and not seen[k] then seen[k] = true; fn[#fn + 1] = k end
                end
                local mt = getmetatable(t)
                t = mt and type(mt.__index) == "table" and mt.__index or nil
            end
            table.sort(fn)
            DWE.PadShowText("gestionnaire manette, fonctions : " .. table.concat(fn, " "))
        end
        local api = {}
        for k, v in pairs(_G) do
            if type(k) == "string" and (k:find("GamePad") or k:find("Gamepad")) and (k:find("Focus") or k:find("Nav") or k:find("Panel") or k:find("Select") or k:find("Scroll")) then
                api[#api + 1] = k .. ":" .. type(v)
            end
        end
        local cg = rawget(_G, "C_GamePad")
        if type(cg) == "table" then for k in pairs(cg) do api[#api + 1] = "C_GamePad." .. k end end
        table.sort(api)
        Out("api: " .. table.concat(api, " "))
    elseif msg:match("spoken") then
        if DWE.SpokenFocus then DWE.SpokenFocus.Install(); DWE.SpokenFocus.Report() end
    elseif msg:match("^%s*plate") then
        -- Test : force une matiere de plaque sur le texte ouvert (et les suivants) jusqu'a "off".
        local arg = (msg:match("plate%s+(%a+)") or ""):lower()
        local names = { stone = "Stone", marble = "Marble", bronze = "Bronze", silver = "Silver", troll = "Troll", tablet = "Tablet", dalaran = "Dalaran", elven = "Elven" }
        DWE.testPlate = names[arg]
        if DWE.testPlate then
            Out("plaque de test : " .. DWE.testPlate .. " (/storytale plate off pour arreter)")
        else
            Out("plaque de test arretee. Usage : /storytale plate stone | marble | bronze | silver | troll | tablet | dalaran | elven | off")
        end
        if DWE.bookMode and DWE.UpdateTextPanelVisuals then DWE.UpdateTextPanelVisuals() end
        if DWE.RefreshSpoken then DWE.RefreshSpoken() end
    elseif msg:match("^%s*runesound") then
        -- Test : ecouter un son pour "Traduire" (/storytale runesound 123), ou la liste des sons
        -- du jeu dont le nom evoque la magie (/storytale runesound list).
        local arg = msg:match("runesound%s+(%S+)")
        if arg == "list" then
            local found = {}
            for k, v in pairs(SOUNDKIT or {}) do
                if type(k) == "string" and (k:find("ENCHANT") or k:find("ARCANE") or k:find("MAGIC") or k:find("SPELL") or k:find("GLYPH") or k:find("RUNE") or k:find("SPARKLE") or k:find("SHIMMER")) then
                    found[#found + 1] = k .. "=" .. tostring(v)
                end
            end
            table.sort(found)
            Out(#found > 0 and table.concat(found, "  ") or "aucun")
        elseif tonumber(arg) then
            DWE.RUNE_SOUND = tonumber(arg)
            local ok, will = pcall(PlaySound, DWE.RUNE_SOUND)
            Out("son " .. arg .. (ok and will and " joue (garde pour Traduire jusqu'au /reload)" or " : rien (inconnu ou son coupe)"))
        else
            Out("Usage : /storytale runesound list | <numero>")
        end
    elseif msg:match("material") then
        local m = ItemTextGetMaterial and ItemTextGetMaterial()
        Out("matiere du texte ouvert : " .. tostring(m) .. (m and DWE.PLATES[m] and " (plaque)" or ""))
    elseif msg:match("reset") then
        DWE.AskResetAll()
    elseif msg:match("perf%s+now") then
        -- Mesure tout de suite, 8 s (ex. ouvrir un livre juste apres).
        Out("Mesure pendant 8 s : ouvre le livre maintenant.")
        DWE.StartPerf(Out, 8, nil, true)
    elseif msg:match("perf") then
        Out("Pret : parle a un PNJ, la mesure demarre quand le texte commence a s'ecrire.")
        DWE.ArmPerf(Out)
    elseif msg:match("^%s*$") and DWE.OpenOptions then
        -- /storytale seul : ouvre les options (comme le bouton de la mini-carte).
        if InCombatLockdown() then Out("options : pas en combat.") else DWE.OpenOptions() end
    else
        Out("/dwe npc : diagnostic du suivi du PNJ")
        Out("/dwe perf : mesure ce que l'addon coute en images/s")
        Out("/storytale reset : remet toutes les options par defaut")
    end
end

--------------------------------------------------------------------------------
-- Evenements
--------------------------------------------------------------------------------

local CLOSE_EVENTS = { GOSSIP_CLOSED = true, QUEST_FINISHED = true, ITEM_TEXT_CLOSED = true, GUILD_REGISTRAR_CLOSED = true,
    TAXI_CLOSED = true }

local function OnBookReady()
    local p = StoreCurrentBookPage()
    -- Note : on demande les pages suivantes au jeu jusqu'a la derniere.
    if DWE.BookLook() == "note" and ItemTextHasNextPage and ItemTextHasNextPage() and ItemTextNextPage
        and ItemTextGetPage and ItemTextGetPage() == p then
        bookState.fetchingAll = true
        ItemTextNextPage()
        return
    end
    bookState.fetchingAll = nil
    if bookState.title == "" then
        bookState.title = NonEmpty(ItemTextGetItem and ItemTextGetItem()) or ""
    end
    -- Page demandee par "Page suivante" : on l'affiche.
    if bookState.awaitNext and p == bookState.currentPage + 1 then
        bookState.awaitNext = nil
        bookState.currentPage = p
        if DWE.bookFollowPause and DWE.VoiceToPage then DWE.VoiceToPage(p) end -- page tournee a la main
    end
    if DWE.BookResumeStep() then return end
    if not DWE.choiceBox:IsShown() then return end
    ShowBookPage(bookState.currentPage)
    BuildOptions("ITEM_TEXT_CACHED", true)
end

-- Reglages par defaut d'une installation (et changements de defaut des anciennes versions,
-- appliques une fois). A la connexion, et quand un profil vide ou remis a zero arrive.
function DWE.ApplyInstallDefaults()
    -- Premiere installation : bulle d'Azeroth, texte affiche par l'addon.
    if DialogueWheelE_Theme == nil then DialogueWheelE_Theme = "bubble" end
    if DialogueWheelE_ShowText == nil then DialogueWheelE_ShowText = true end
    -- Nouveaux reglages par defaut (1.2), appliques une fois a tout le monde.
    if (tonumber(DialogueWheelE_DefaultsV) or 0) < 2 then
        DialogueWheelE_DefaultsV = 2
        DialogueWheelE_WheelTheme = true
        if DialogueWheelE_FontSize == nil or tonumber(DialogueWheelE_FontSize) == 13 then DialogueWheelE_FontSize = 14 end
        if DialogueWheelE_ToggleKey == "T" then DialogueWheelE_ToggleKey = nil end
    end
    -- Touche de choix : celle du jeu ("Interagir avec la cible") si le joueur en a une,
    -- sinon une touche de l'addon, E par defaut.
    -- (1.2) Une fois : coche "touche du jeu" sans touche reglee dans le jeu -> touche E.
    if (tonumber(DialogueWheelE_DefaultsV) or 0) < 5 then
        DialogueWheelE_DefaultsV = 5
        if DialogueWheelE_UseBlizzKey == true and not DWE.BlizzInteractOn() then
            DialogueWheelE_UseBlizzKey = nil
        end
    end
    -- (1.3.6) Une fois : infobulle des livres a la souris, activee aussi pour les joueurs
    -- qui mettent a jour (ils peuvent la decocher ensuite : false reste false).
    if (tonumber(DialogueWheelE_DefaultsV) or 0) < 6 then
        DialogueWheelE_DefaultsV = 6
        if DialogueWheelE_BookTipCursor == nil then DialogueWheelE_BookTipCursor = true end
    end
    if DialogueWheelE_UseBlizzKey == nil then
        local on = DWE.BlizzInteractOn()
        DialogueWheelE_UseBlizzKey = on and true or false
        if not on and DialogueWheelE_InteractKey == nil then DialogueWheelE_InteractKey = "E" end
    end
    -- Lecteur Spoken habille du theme des que Spoken est la (meme installe plus tard),
    -- sauf si le joueur a decoche l'option (false).
    if DialogueWheelE_SpokenTheme == nil then
        local isLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
        if isLoaded and isLoaded("Spoken") then DialogueWheelE_SpokenTheme = true end
    end
end

f:SetScript("OnEvent", function(_, event, arg1)
    if event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" or event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" then
        local reg = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.Registrar
        if reg == nil or arg1 ~= reg then return end
        event = event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" and "GUILD_REGISTRAR_SHOW" or "GUILD_REGISTRAR_CLOSED"
    end
    -- Carte de vol : en conversation si l'option le veut (sinon la carte du jeu, rien a faire).
    if event == "TAXIMAP_OPENED" then
        if not (DWE.FlightTalkStart and DWE.FlightTalkStart()) then return end
        event = "TAXI_SHOW"
    elseif event == "TAXIMAP_CLOSED" then
        if not (DWE.FlightTalkEnd and DWE.FlightTalkEnd()) then return end
        event = "TAXI_CLOSED"
    end
    if event == "PLAYER_LOGIN" then
        if DWE.RestoreLeftoverPlates then pcall(DWE.RestoreLeftoverPlates) end
        if DialogueWheelE_PadLookRestore and DWE.PadLookFreeze then pcall(DWE.PadLookFreeze, false) end
        -- L'ancien dossier DialogueWheelE (avant le nom Storytale) ne doit plus etre installe.
        local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
        if loaded and loaded("DialogueWheelE") then
            print("|cff33ff99Storytale|r: " .. (GetLocale() == "frFR"
                and "supprime l'ancien dossier |cffffd200Interface\\AddOns\\DialogueWheelE|r (l'addon s'appelle maintenant Storytale)."
                or "please delete the old |cffffd200Interface\\AddOns\\DialogueWheelE|r folder (the addon is now called Storytale)."))
        end
        DWE.ApplyInstallDefaults()
        -- Immersion remplace aussi la fenetre de dialogue : les deux ensemble s'affichent l'un sur
        -- l'autre. Un mot dans le chat a chaque connexion, tant que les deux sont actives.
        if loaded and loaded("Immersion") then
            local function warn()
                if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99Storytale|r: " .. L.IMMERSION_WARN) end
            end
            if C_Timer and C_Timer.After then C_Timer.After(6, warn) else warn() end
        end
        -- (1.6.8) Une seule fois par compte : sans Spoken, une ligne dans le chat le fait connaitre.
        if not DialogueWheelE_SpokenTipSeen then
            local isLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
            local hasSpoken = (isLoaded and isLoaded("Spoken")) or (DWE.SpokenAPI and DWE.SpokenAPI() ~= nil) or rawget(_G, "SpokenEnv") ~= nil
            if not hasSpoken then
                DialogueWheelE_SpokenTipSeen = true
                local function say()
                    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99Storytale|r: " .. L.SPOKEN_TIP) end
                end
                DWE.spokenTipSay = say
                if C_Timer and C_Timer.After then C_Timer.After(8, say) else say() end
            end
        end
        -- (1.5.3) Les deux themes "parchemin DialogueUI" deviennent le theme DialogueUI (sa vraie interface).
        if DialogueWheelE_Theme == "dui_brown" or DialogueWheelE_Theme == "dui_dark" then DialogueWheelE_Theme = "dui" end
        if DWE.CustomRefresh then DWE.CustomRefresh() end -- couleurs du theme Personnalise sauvegardees
        DWE.HookSpokenQuestButtons()
        SetupDialogueUI()
        DWE.HookSpoken()
        DWE.RestorePosition()
        DWE.RestoreTextPosition()
        DWE.InitOptionsPanel()
        DWE.ApplyFont()
        DWE.ApplyScale()
        DWE.ApplyTextTheme()
        DWE.ApplyLock()
        return
    elseif event == "MODIFIER_STATE_CHANGED" then
        local btn = DWE.hoveredRewardBtn
        if btn and btn:IsShown() then DWE.ShowRewardTooltip(btn) end
        return
    elseif event == "GET_ITEM_INFO_RECEIVED" or event == "QUEST_DATA_LOAD_RESULT" then
        if DWE.needsItemRefresh and DWE.lastQuestEvent and DWE.choiceBox:IsShown() then
            UpdatePreview(DWE.lastQuestEvent)
        end
        return
    elseif event == "PLAYER_REGEN_DISABLED" then
        -- Livre ou plaque ouvert quand le combat commence : on le ferme. Sinon la roue s'efface
        -- et la fenetre du jeu, restee ouverte derriere, reapparait en plein combat.
        if DWE.bookMode and CloseItemText then pcall(CloseItemText) end
        DisableKeys()
        return
    elseif event == "PLAYER_REGEN_ENABLED" then
        if DWE.needBindingClear then
            ClearOverrideBindings(f)
            DWE.needBindingClear = false
        end
        DWE.RestoreNameplateCVar()
        return
    elseif CLOSE_EVENTS[event] then
        -- Fin de la fenetre de quete : on note l'heure. Le texte de quete garde pour la salutation
        -- ne sert que si le jeu rouvre le PNJ tout de suite (quete acceptee / rendue) ; si le joueur
        -- s'en va puis revient lui parler, c'est sa salutation normale.
        if event == "QUEST_FINISHED" and DWE.questHold and not DWE.questHold.closedAt then
            local hold = DWE.questHold
            hold.closedAt = GetTime and GetTime() or 0
            -- Une voix lisait-elle ce texte de quete ? Alors c'est elle qui decidera au retour
            -- (arretee par Spoken : la salutation), pas le "retour rapide".
            local vb = DWE.Bubble and DWE.Bubble.VoicedText and DWE.Bubble.VoicedText()
            local body = type(hold.body) == "string" and hold.body:gsub("^%s+", ""):gsub("%s+$", "") or nil
            hold.voiced = (vb ~= nil and vb == body) or DWE.SpokenReading(hold.body) or nil
        end
        -- Conversation fermee : on ne passe plus a la salutation (QUEST_FINISHED peut arriver
        -- juste apres la salutation rouverte par le jeu : on ne s'y fie pas).
        if event ~= "ITEM_TEXT_CLOSED" and event ~= "QUEST_FINISHED" then DWE.heldWatch = nil end
        if event == "GUILD_REGISTRAR_CLOSED" and DWE.CloseRegistrarAsk then DWE.CloseRegistrarAsk() end
        if event == "ITEM_TEXT_CLOSED" then
            DWE.bookLookHold = nil
            -- Le jeu ferme et rouvre parfois le meme livre aussitot : on se souvient de son allure.
            DWE.closedBook = { title = bookState.title, look = DWE.lastLook, t = GetTime and GetTime() or 0 }
            DWE.ForceBlizzBook(event)
            if bookState.reachedEnd then DWE.MarkBook(bookState.title, true) end
            DWE.bookResumeHold = nil
            -- Option : fermer le livre coupe sa lecture par Spoken (le reste de la file continue).
            if DialogueWheelE_BookStopOnClose == true then
                local sr = rawget(_G, "SpokenReadables")
                local sp = rawget(_G, "Spoken")
                if type(sp) == "table" and type(sp.StopBook) == "function" and DWE.spokenOpenBook then
                    pcall(sp.StopBook, sp, DWE.spokenOpenBook)
                elseif type(sr) == "table" and sr.lastPage and sr.PlaceOf and sr.StopReading then
                    local ok, place = pcall(sr.PlaceOf, sr, sr.lastPage)
                    if ok and place then pcall(sr.StopReading, sr, place) end
                end
                if DWE.SpokenFocus and DWE.SpokenFocus.StopBooks then DWE.SpokenFocus.StopBooks() end
            end
        end
        if event ~= "ITEM_TEXT_CLOSED" and DWE.SpokenFocus then
            DWE.SpokenFocus.SetNPC(false)
            DWE.SpokenFocus.gossipPage = 0
        end
        if event == "ITEM_TEXT_CLOSED" and DWE.SpokenFocus then DWE.SpokenFocus.OnBookClosed() end
        DisableKeys()
        return
    end

    -- Livres : selon l'option, la roue de l'addon (avec un theme parchemin, jamais en bulle),
    -- ou on laisse faire le livre de DialogueUI / la fenetre du jeu.
    if event == "ITEM_TEXT_BEGIN" and DWE.libraryBook then
        -- Livre du monde ouvert par-dessus un livre de la bibliotheque : la lecture de la
        -- bibliotheque s'arrete la (sinon le livre du monde etait pris pour elle : "Fermer" rouvrait
        -- la bibliotheque et laissait la fenetre du jeu ouverte).
        DWE.libraryBook = nil
        DWE.bookResumeHold = nil
        if DWE.Library and DWE.Library.ForgetReopen then DWE.Library.ForgetReopen() end
    end
    if event == "ITEM_TEXT_BEGIN" then
        DWE.lastBookStyle = DWE.BookStyleNow()
        DWE.MarkBook(ItemTextGetItem and ItemTextGetItem(), false)
    end
    if BOOK_EVENTS[event] and DWE.BookStyleNow() ~= "addon" then
        if DWE.BookStyleNow() == "blizzard" then DWE.ForceBlizzBook(event) end
        return
    end
    -- Theme DialogueUI : la conversation est affichee par DialogueUI lui-meme. Spoken suit
    -- quand meme le PNJ (file de lecture, salutations) ; la roue de l'addon ne s'ouvre pas.
    if not BOOK_EVENTS[event] and DWE.ConvToDUI() and not DWE.DUI_WHEEL_EVENTS[event] then
        if DWE.SpokenFocus then
            DWE.SpokenFocus.Install()
            DWE.SpokenFocus.SetNPC(true)
            if event == "GOSSIP_SHOW" then
                DWE.SpokenFocus.gossipPage = (DWE.SpokenFocus.gossipPage or 0) + 1
                if DWE.SpokenFocus.WatchPage then DWE.SpokenFocus.WatchPage() end
            elseif QUEST_EVENTS and QUEST_EVENTS[event] then
                DWE.SpokenFocus.gossipPage = 0
                if DWE.SpokenFocus.WatchPage then DWE.SpokenFocus.WatchPage(event) end
            elseif event == "QUEST_GREETING" then
                if DWE.SpokenFocus.WatchPage then DWE.SpokenFocus.WatchPage(event) end
            end
        end
        if DWE.choiceBox:IsShown() then DWE.choiceBox:Hide() end
        return
    end
    DWE.SetBookMode(BOOK_EVENTS[event] and true or false)
    -- Conversation avec un PNJ : un livre lu par Spoken s'efface devant elle.
    if DWE.SpokenFocus then
        DWE.SpokenFocus.Install()
        if not BOOK_EVENTS[event] then DWE.SpokenFocus.SetNPC(true) end
        -- Pages de dialogue : la 1re est la salutation ; les suivantes (on a choisi un sujet,
        -- ex. "parlez-moi de cet endroit") sont des repliques demandees. Une quete repart a zero.
        if event == "GOSSIP_SHOW" then
            DWE.SpokenFocus.gossipPage = (DWE.SpokenFocus.gossipPage or 0) + 1
            if DWE.SpokenFocus.WatchPage then DWE.SpokenFocus.WatchPage() end
        elseif QUEST_EVENTS and QUEST_EVENTS[event] then
            DWE.SpokenFocus.gossipPage = 0
            if DWE.SpokenFocus.WatchPage then DWE.SpokenFocus.WatchPage(event) end
        elseif event == "QUEST_GREETING" then
            if DWE.SpokenFocus.WatchPage then DWE.SpokenFocus.WatchPage(event) end
        end
    end

    if (event == "ITEM_TEXT_BEGIN" or event == "ITEM_TEXT_READY") and DWE.ForgetOpenText then DWE.ForgetOpenText() end
    if event == "ITEM_TEXT_BEGIN" then
        DWE.bookSpokenView = false
        -- Le jeu renvoie parfois ITEM_TEXT_BEGIN en pleine lecture (certaines pages tournees) :
        -- le livre deja ouvert garde son allure jusqu'a la page suivante, sinon il s'affiche une
        -- image en page seule a la mauvaise taille (le "livre en double").
        -- (la fenetre peut etre deja cachee a ce moment : on se fie a la derniere allure affichee)
        local nowTitle = NonEmpty(ItemTextGetItem and ItemTextGetItem()) or ""
        local cb = DWE.closedBook
        local same = DWE.bookMode and nowTitle ~= "" and DWE.lastLook == "book" and (bookState.title == nowTitle
            or (cb and cb.title == nowTitle and cb.look == "book" and (GetTime and GetTime() or 0) - cb.t < 1.5))
        DWE.bookLookHold = same and "book" or nil
        if same and DWE.LookLog then DWE.LookLog("reouverture du meme livre : on garde le livre") end
        DWE.bookInfo = nil
        ResetBook(true, NonEmpty(ItemTextGetItem and ItemTextGetItem()) or NonEmpty(UnitName("npc")) or "")
        do
            -- "Lecture a voix haute" coupee par le joueur : le livre s'ouvre muet (reglage retenu).
            if DialogueWheelE_BookVoiceOff == true and DWE.SpokenFocus then DWE.SpokenFocus.bookMuted = true end
            local marks, key = rawget(_G, "DialogueWheelE_Bookmarks"), DWE.BookKey(bookState.title)
            local page = key and type(marks) == "table" and tonumber(marks[key])
            DWE.bookResumeHold = nil
            if page and page > 1 then bookState.resumeTo = page; DWE.bookResumeHold = page end
        end
        DWE.SetDialogueText(bookState.title, "")
    elseif event == "ITEM_TEXT_READY" then
        if not bookState.active then ResetBook(true, "") end
        if DWE.choiceBox:IsShown() then
            OnBookReady()
            return
        end
        local sp = StoreCurrentBookPage()
        -- Note : on charge aussi les pages suivantes, pour tout montrer d'un coup.
        if DWE.BookLook() == "note" and ItemTextHasNextPage and ItemTextHasNextPage() and ItemTextNextPage
            and ItemTextGetPage and ItemTextGetPage() == sp then
            ItemTextNextPage()
        end
        if bookState.title == "" then
            bookState.title = NonEmpty(ItemTextGetItem and ItemTextGetItem()) or ""
        end
        if bookState.resumeTo then
            if bookState.awaitNext and sp == bookState.currentPage + 1 then
                bookState.awaitNext = nil
                bookState.currentPage = sp
            end
            if DWE.BookResumeStep() then return end
        end
        ShowBookPage(bookState.currentPage)
    end

    -- Ecran final apres "Continuer" : la recompense choisie a l'etape precedente est reprise.
    if event == "QUEST_COMPLETE" and DWE.autoReward then
        local ar = DWE.autoReward
        DWE.autoReward = nil
        local qid = GetQuestID and GetQuestID() or 0
        local n = GetNumQuestChoices and GetNumQuestChoices() or 0
        -- L'ecran final reste toujours ouvert, avec son texte de fin (comme chez Blizzard) ; la
        -- recompense deja choisie est gardee ; "Terminer la quete" valide.
        if ar.questID == qid and ar.index and ar.index <= n then
            DWE.selectedRewardIndex = ar.index
        end
    elseif event ~= "QUEST_FINISHED" and event ~= "QUEST_PROGRESS" then
        DWE.autoReward = nil
    end

    BuildOptions(event)
    if #DWE.currentOptions > 0 then
        EnableKeys()
        ArmEscape()
    else
        DisableKeys()
    end
end)

-- Ecrit relu depuis la bibliotheque : le livre habituel de Storytale (theme, marque-page, pages,
-- voix, deplacement...), rempli avec les pages gardees au lieu de celles du jeu. Fermer le livre
-- rouvre la bibliotheque.
function DWE.OpenLibraryBook(title, pages, material, centered)
    if InCombatLockdown and InCombatLockdown() then return false end
    if type(pages) ~= "table" or #pages == 0 then return false end
    if DWE.bookMode and bookState.active and not DWE.libraryBook and CloseItemText then pcall(CloseItemText) end
    DWE.libraryBook = { title = title or "", material = material }
    DWE.bookSpokenView = false
    DWE.bookInfo = nil
    DWE.bookLookHold = nil
    DWE.SetBookMode(true)
    ResetBook(true, title or "")
    for i, t in ipairs(pages) do bookState.pages[i] = DWE.PlainItemText(t or "") end
    -- (gravure mise en page comme un estampage : centree, une phrase par ligne)
    DWE.bookCentered = centered and true or nil
    bookState.maxPage = #bookState.pages
    bookState.reachedEnd = true
    local marks, key = rawget(_G, "DialogueWheelE_Bookmarks"), DWE.BookKey(bookState.title)
    local page = key and type(marks) == "table" and tonumber(marks[key])
    DWE.bookResumeHold = nil
    if page and page > 1 and page <= #bookState.pages then bookState.currentPage = page end
    DWE.bookInfo = { page = bookState.currentPage, total = #bookState.pages, hasNext = bookState.currentPage < #bookState.pages or nil }
    -- Spoken connait ce livre (FindBook, #1398) : la bibliotheque le lit comme un livre ouvert dans
    -- le monde (voix, pages qui suivent, surbrillance, arret a la fermeture).
    local sp = rawget(_G, "Spoken")
    if type(sp) == "table" and type(sp.FindBook) == "function" then
        local okF, id = pcall(sp.FindBook, sp, title or "", pages[1])
        DWE.libraryBook.spokenId = okF and type(id) == "number" and id or nil
    end
    ShowBookPage(bookState.currentPage)
    BuildOptions("ITEM_TEXT_CACHED")
    EnableKeys()
    ArmEscape()
    DWE.LibraryVoiceStart()
    -- Ouverture : un bruit de papier (celui du grimoire), le livre place tout de suite, puis en fondu (il apparaissait une image ailleurs).
    if PlaySound then
        pcall(PlaySound, SOUNDKIT and SOUNDKIT.IG_SPELLBOOK_OPEN or 829)
    end
    if DWE.UpdateVisuals then pcall(DWE.UpdateVisuals) end
    -- (la barre sous le livre aussi : elle apparaissait une image a cote de sa place)
    DWE.FadeInFrames({ DWE.textBox, DWE.choiceBox, DWE.bookBar }, 0.3, 2)
    return true
end
-- Fondu d'apparition (sans toucher a ce que Storytale regle ensuite : on ne fait que monter
-- l'alpha jusqu'a sa valeur d'arrivee).
-- Chaque cadre a son propre fondu : un nouveau fondu ne fait plus oublier ceux en cours (un
-- cadre restait alors invisible pour de bon : la bibliotheque ne se rouvrait plus).
local fades = {}
function DWE.FadeInFrames(list, dur, holdFrames)
    local fr = DWE.fadeInFrame or CreateFrame("Frame")
    DWE.fadeInFrame = fr
    for _, f in ipairs(list) do
        -- (meme cache pour l'instant : il peut s'afficher juste apres, il est deja invisible)
        if f and f.SetAlpha then
            local cur = fades[f]
            local a = cur and cur.a or (f:GetAlpha() or 1)
            fades[f] = { a = (a > 0) and a or 1, t = 0, dur = dur, hold = holdFrames or 0 }
            f:SetAlpha(0)
        end
    end
    fr:SetScript("OnUpdate", function(self, el)
        local any = false
        for f, st in pairs(fades) do
            -- (quelques images invisibles d'abord : le temps que tout soit a sa place)
            if st.hold > 0 then
                st.hold = st.hold - 1
                any = true
            else
                st.t = st.t + (el or 0)
                local k = math.min(1, st.t / st.dur)
                f:SetAlpha(st.a * k)
                if k >= 1 then fades[f] = nil else any = true end
            end
        end
        if not any then self:SetScript("OnUpdate", nil) end
    end)
end
-- Livre de la bibliotheque connu de Spoken : la voix le lit depuis la page affichee, sauf voix
-- coupee (« Lire a voix haute » decoche) ou deja en train de le lire.
function DWE.LibrarySpokenId()
    return DWE.libraryBook and DWE.libraryBook.spokenId or nil
end
function DWE.LibraryVoiceStart()
    local id = DWE.LibrarySpokenId()
    local sp = rawget(_G, "Spoken")
    if not id or type(sp) ~= "table" or type(sp.ReadBookFrom) ~= "function" then return false end
    local focus = DWE.SpokenFocus
    if focus and focus.bookMuted then return false end
    if type(sp.IsReadingBook) == "function" then
        local okR, reading = pcall(sp.IsReadingBook, sp, id)
        if okR and reading then return false end
    end
    local okP, n = pcall(sp.ReadBookFrom, sp, bookState.currentPage or 1, id)
    return okP and (tonumber(n) or 0) > 0
end

function DWE.CloseLibraryBook()
    if not DWE.libraryBook then return end
    -- Option : fermer le livre coupe sa lecture (comme un livre ouvert dans le monde).
    local id = DWE.LibrarySpokenId()
    local sp = rawget(_G, "Spoken")
    if id and DialogueWheelE_BookStopOnClose == true and type(sp) == "table" and type(sp.StopBook) == "function" then
        pcall(sp.StopBook, sp, id)
    end
    DWE.closedBook = { title = bookState.title, look = DWE.lastLook, t = GetTime and GetTime() or 0 }
    DWE.libraryBook = nil
    DWE.bookResumeHold = nil
    DisableKeys()
    DWE.SetBookMode(false)
    if PlaySound then pcall(PlaySound, SOUNDKIT and SOUNDKIT.IG_SPELLBOOK_CLOSE or 830) end
    if DWE.Library and DWE.Library.OnBookClosed then DWE.Library.OnBookClosed() end
end

-- Diagnostic de latence (/storytale lag) : pour chaque choix clique, le temps jusqu'a la
-- reponse du jeu (evenement suivant), le temps passe dans Storytale, et la duree de l'image
-- suivante (tous les addons compris). Rien n'est mesure tant que personne ne clique.
do
    local clock = rawget(_G, "debugprofilestop")
    local log, pending = {}, nil
    DWE.lagLog = log
    local function Now() return clock and clock() or ((GetTime and GetTime() or 0) * 1000) end
    local function Add(line)
        log[#log + 1] = line
        if #log > 40 then table.remove(log, 1) end
    end
    function DWE.LagMark(label)
        local l = type(label) == "string" and not (issecretvalue and issecretvalue(label)) and label or "?"
        pending = { t = Now(), label = (l:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")):sub(1, 40) }
    end
    local watch = CreateFrame("Frame", nil, UIParent)
    watch:Hide()
    local orig = f:GetScript("OnEvent")
    f:SetScript("OnEvent", function(self, event, ...)
        local p = pending
        if not p then return orig(self, event, ...) end
        local t0 = Now()
        orig(self, event, ...)
        local t1 = Now()
        if not p.event then
            p.event, p.reply, p.ours = event, t0 - p.t, t1 - t0
            p.frameFrom = t1
            watch:Show()
        else
            p.ours = p.ours + (t1 - t0)
            p.more = (p.more or 0) + 1
        end
    end)
    watch:SetScript("OnUpdate", function(self)
        self:Hide()
        local p = pending
        if not p or not p.event then return end
        pending = nil
        Add(string.format("[%s] %s -> %s : jeu %d ms | Storytale %d ms | image %d ms%s",
            date and date("%H:%M:%S") or "", p.label, p.event, p.reply, p.ours, Now() - p.frameFrom,
            p.more and (" (+" .. p.more .. " evt)") or ""))
    end)
end

-- "Fenetre du jeu" alors que DialogueUI remplace les livres : on coupe son module de livre le
-- temps de ce texte, la fenetre du jeu reprend ses evenements, puis on le rallume.
function DWE.ForceBlizzBook(event)
    local itf = rawget(_G, "ItemTextFrame")
    if not itf then return end
    if event == "ITEM_TEXT_BEGIN" then
        if DWE.blizzForced or not GetFramesRegisteredForEvent then return end
        for _, fr in ipairs({ GetFramesRegisteredForEvent("ITEM_TEXT_BEGIN") }) do
            if type(fr) == "table" and type(fr.EnableModule) == "function" and fr.enabled and fr ~= itf then
                if pcall(fr.EnableModule, fr, false) then DWE.blizzForced = fr end
                break
            end
        end
        if DWE.blizzForced then
            local h = itf:GetScript("OnEvent")
            if h then pcall(h, itf, event) end
            -- Comme avec les autres styles : le petit lecteur Spoken attend la fermeture du texte.
            local fr = DWE.SpokenMiniFrame()
            if fr then
                if not fr.dweBlizzHook then
                    fr.dweBlizzHook = true
                    hooksecurefunc(fr, "SetAlpha", function(f2, a)
                        if a > 0 and DWE.blizzForced then f2:SetAlpha(0) end
                    end)
                end
                fr:SetAlpha(0)
            end
        end
    elseif event == "ITEM_TEXT_CLOSED" and DWE.blizzForced then
        local fr = DWE.blizzForced
        DWE.blizzForced = nil
        C_Timer.After(0, function()
            if not fr.enabled then pcall(fr.EnableModule, fr, true) end
            local mini = DWE.SpokenMiniFrame()
            if mini and not DWE.blizzForced then mini:SetAlpha(1) end
        end)
    end
end

function DWE.SpokenMiniFrame()
    local env = rawget(_G, "SpokenEnv")
    local sk = type(env) == "table" and rawget(env, "DialogueUIPlayer")
    local fr = type(sk) == "table" and sk.frame
    return type(fr) == "table" and fr.SetAlpha and fr or nil
end

-- Livres lus / pas encore finis (par personnage), reconnus a leur titre.
-- 1 = commence, 2 = lu jusqu'au bout (derniere page atteinte, ou narre en entier par Spoken).
function DWE.BookKey(title)
    if type(title) ~= "string" or (issecretvalue and issecretvalue(title)) then return nil end
    local k = title:gsub("%s*%(%d+%s*/%s*%d+%)%s*$", ""):gsub("^%s+", ""):gsub("%s+$", ""):lower()
    return k ~= "" and k or nil
end
function DWE.MarkBook(title, done)
    local k = DWE.BookKey(title)
    if not k then return end
    if type(DialogueWheelE_ReadBooks) ~= "table" then DialogueWheelE_ReadBooks = {} end
    local cur = DialogueWheelE_ReadBooks[k] or 0
    DialogueWheelE_ReadBooks[k] = math.max(cur, done and 2 or 1)
end
function DWE.BookState(title)
    local k = DWE.BookKey(title)
    local t = rawget(_G, "DialogueWheelE_ReadBooks")
    return k and type(t) == "table" and t[k] or nil
end
DWE.READ_ICON = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t"
-- Infobulle d'un objet du monde (livre, plaque) : deja lu, ou commence sans etre fini.
function DWE.FlickWho(kind)
    local fl = DWE.flick
    if not (fl and debugstack) then return end
    local st = debugstack(3, 4, 0) or ""
    st = st:gsub("Interface[/\\]AddOns[/\\]", ""):gsub("\n", " < ")
    st = st:sub(1, 220)
    local key = kind .. st
    if fl.seen[key] or #fl.who >= 6 then return end
    fl.seen[key] = true
    fl.who[#fl.who + 1] = kind .. ": " .. (st ~= "" and st or "(le jeu)")
end
if GameTooltip and GameTooltip.HookScript then
    -- Infobulle d'un livre a la souris (option) : elle suit le curseur, donc l'objet survole.
    local function AtCursor(tt)
        local x, y = GetCursorPosition()
        local s = UIParent:GetEffectiveScale()
        tt.dweAnchoring = true
        tt:ClearAllPoints()
        tt:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / s + 18, y / s + 12)
        tt.dweAnchoring = nil
        tt.dweCursorPoint = true
    end
    -- Plus un livre (autre objet, ou cache) : on retire notre point a la souris. Sans ca, le jeu
    -- ajoutait le sien a cote (infobulle etiree sur l'ecran) ou l'infobulle suivante restait a
    -- la souris.
    local function DropCursorPoint(tt)
        if not tt.dweCursorPoint then return end
        tt.dweCursorPoint = nil
        local keep, mine = {}, false
        for i = 1, (tt:GetNumPoints() or 0) do
            local p, rel, rp, x, y = tt:GetPoint(i)
            if p == "BOTTOMLEFT" and rel == UIParent and rp == "BOTTOMLEFT" then mine = true
            else keep[#keep + 1] = { p, rel, rp, x, y } end
        end
        -- Notre point n'y est plus (le jeu a deja replace l'infobulle) : on n'y touche pas. La
        -- replacer nous-memes la faisait apparaitre un instant a gauche de l'ecran.
        if not mine then return end
        tt.dweAnchoring = true
        tt:ClearAllPoints()
        if #keep > 0 then
            for _, k in ipairs(keep) do tt:SetPoint(k[1], k[2], k[3], k[4], k[5]) end
        else
            local box = rawget(_G, "GameTooltipDefaultContainer")
            if box then tt:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
            else tt:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -(CONTAINER_OFFSET_X or 0) - 13, CONTAINER_OFFSET_Y or 0) end
        end
        tt.dweAnchoring = nil
    end
    -- Le jeu reecrit l'infobulle d'un objet du monde en continu (elle perdait notre ligne :
    -- clignotement) : on la remet a chaque fois qu'elle manque.
    local function Mark(tt, text, r, g, b)
        if DWE.flick then DWE.flick.mark = DWE.flick.mark + 1 end
        tt.dweMark = { text, r, g, b }
        DWE.tipBusy = true
        tt:AddLine(text, r, g, b)
        pcall(tt.Show, tt)
        DWE.tipBusy = nil
    end
    DWE.TipMark = Mark
    -- Ligne voulue pour ce titre, selon l'etat du moment (lecture en cours, lu, commence, jamais).
    -- Tombe ou monument (donnees de Spoken Readables) ? Souvent l'hommage a une vraie personne.
    local function IsGrave(title)
        local data, places = rawget(_G, "SpokenReadablesData"), rawget(_G, "SpokenReadablesPlaces")
        local e = type(data) == "table" and type(data.index) == "table" and data.index[title]
        if type(e) ~= "table" or type(places) ~= "table" or type(places.books) ~= "table" then return false end
        for _, pg in pairs(e) do
            for _, id in pairs(type(pg) == "table" and pg or {}) do
                local page = type(data.pages) == "table" and data.pages[id]
                local b = type(page) == "table" and places.books[page.book]
                if type(b) == "table" then return b.type == "grave" end
            end
        end
        return false
    end
    DWE.IsGraveTitle = IsGrave
    local function Desired(title)
        if DialogueWheelE_ReadMarks == false then return nil end
        -- Avec Spoken : tant que le livre est dans sa file (lu, en pause ou en attente), on le lit.
        local f = DWE.SpokenFocus
        if f and f.BookQueued and f.BookQueued(DWE.BookKey(title)) then
            return IsGrave(title) and DWE.L.GRAVE_READING or DWE.L.BOOK_READING, 0.55, 0.8, 1
        end
        local st = DWE.BookState(title)
        if not st then
            local data = rawget(_G, "SpokenReadablesData")
            local idx = type(data) == "table" and data.index
            if type(idx) == "table" and idx[title] then
                return IsGrave(title) and DWE.L.GRAVE_NEW or DWE.L.BOOK_NEW, 1, 0.82, 0
            end
            return nil
        end
        if st >= 2 then
            return DWE.READ_ICON .. " " .. (IsGrave(title) and DWE.L.GRAVE_READ or DWE.L.BOOK_READ), 0.6, 0.6, 0.6
        end
        return IsGrave(title) and DWE.L.GRAVE_NEW or DWE.L.BOOK_UNFINISHED, 1, 0.82, 0
    end
    GameTooltip:HookScript("OnUpdate", function(tt, elapsed)
        if tt.dweAtCursor then AtCursor(tt) end
        -- Titre rempli par le jeu apres l'affichage (sans OnShow ni Show) : on re-evalue.
        if not DWE.tipBusy and DWE.TipEvaluate then
            local line = rawget(_G, "GameTooltipTextLeft1")
            local okT, t = pcall(line and line.GetText or function() end, line)
            if okT and not (issecretvalue and issecretvalue(t)) and t ~= tt.dweSeen then
                DWE.TipEvaluate(tt)
                tt.dweSeen = t
            end
        end
        local m = tt.dweMark
        if m and not DWE.tipBusy and tt:NumLines() < 2 then Mark(tt, m[1], m[2], m[3], m[4]) end
        -- Etiquette en temps reel (ex. la lecture commence ou se termine pendant le survol).
        if tt.dweTitle then
            tt.dweTick = (tt.dweTick or 0) + (elapsed or 0)
            if tt.dweTick >= 0.2 then
                tt.dweTick = 0
                local text, r, g, b = Desired(tt.dweTitle)
                local line2 = rawget(_G, "GameTooltipTextLeft2")
                if text and m and text ~= m[1] and line2 then
                    tt.dweMark = { text, r, g, b }
                    line2:SetText(text)
                    line2:SetTextColor(r, g, b)
                    DWE.tipBusy = true
                    pcall(tt.Show, tt)
                    DWE.tipBusy = nil
                end
            end
        end
    end)
    GameTooltip:HookScript("OnHide", function(tt)
        -- (Notre point a la souris reste note : la prochaine infobulle le retire quand le jeu
        -- pose le sien. Le retirer ici laissait l'infobulle suivante sans place une image :
        -- elle apparaissait a gauche de l'ecran.)
        if DWE.flick then
            DWE.flick.hide = DWE.flick.hide + 1
            DWE.FlickWho("cache")
        end
        tt.dweAtCursor, tt.dweMark, tt.dweTitle, tt.dweSeen = nil, nil, nil, nil
    end)
    -- Souris partie du livre : le jeu fait s'estomper l'infobulle (et notre Show relance
    -- l'estompage, d'ou une infobulle qui trainait). Pour un livre : disparition immediate.
    if hooksecurefunc and GameTooltip.FadeOut then
        hooksecurefunc(GameTooltip, "FadeOut", function(tt)
            if DWE.flick then DWE.flick.fade = DWE.flick.fade + 1 end
            -- Cible a la manette (pas de souris) : le jeu rappelle FadeOut puis Show en continu ;
            -- la cacher net faisait scintiller l'infobulle. On le laisse faire.
            -- (Estompages a la chaine, meme fenetre du jeu en arriere-plan : c'est aussi la manette.)
            local now = GetTime and GetTime() or 0
            local again = tt.dweFadeAt and (now - tt.dweFadeAt) < 0.5
            tt.dweFadeAt = now
            if tt.dweTitle and not again and not (DWE.PadInUse and DWE.PadInUse()) then tt:Hide() end
        end)
    end
    -- Meme image que la reecriture du jeu (il rappelle Show apres SetText) : la ligne et la place
    -- sont remises avant l'affichage, sans une image de titre seul.
    if hooksecurefunc then
        hooksecurefunc(GameTooltip, "Show", function(tt)
            if DWE.tipBusy then return end
            -- Infobulle deja ouverte qui passe a un autre objet (pas de OnShow) : on re-evalue.
            local line = rawget(_G, "GameTooltipTextLeft1")
            local okT, t = pcall(line and line.GetText or function() end, line)
            -- Texte "secret" du jeu (sorts en combat) : ni lu ni compare, l'infobulle n'est pas un livre.
            if okT and issecretvalue and issecretvalue(t) then return end
            if okT and t ~= tt.dweSeen and DWE.TipEvaluate then
                DWE.tipBusy = nil
                DWE.TipEvaluate(tt)
                return
            end
            if tt.dweAtCursor then AtCursor(tt) end
            local m = tt.dweMark
            if m and tt:NumLines() < 2 then Mark(tt, m[1], m[2], m[3], m[4]) end
        end)
    end
    -- Le jeu re-place l'infobulle (coin de l'ecran) quand il la reecrit : sans ca elle avait deux
    -- ancres a la fois (coin + souris) et s'etirait sur tout l'ecran un instant.
    if hooksecurefunc and rawget(_G, "GameTooltip_SetDefaultAnchor") then
        hooksecurefunc("GameTooltip_SetDefaultAnchor", function(tt)
            if tt == GameTooltip and tt.dweAtCursor then AtCursor(tt) end
        end)
    end
    if hooksecurefunc then
        hooksecurefunc(GameTooltip, "SetPoint", function(tt)
            if tt.dweAnchoring then return end
            if tt.dweAtCursor then
                if (tt:GetNumPoints() or 0) > 1 then AtCursor(tt) end
            elseif tt.dweCursorPoint and (tt:GetNumPoints() or 0) > 1 then
                DropCursorPoint(tt)
            end
        end)
    end
    local function Evaluate(tt)
        tt.dweMark, tt.dweTitle = nil, nil
        -- Une autre infobulle (personnage, objet, autre chose qu'un livre) : plus a la souris.
        local function NotBook() tt.dweAtCursor = nil; DropCursorPoint(tt) end
        if tt.GetUnit and tt:GetUnit() then return NotBook() end
        if tt.GetItem and tt:GetItem() then return NotBook() end
        local line = rawget(_G, "GameTooltipTextLeft1")
        local ok, title = pcall(line and line.GetText or function() end, line)
        if not ok or type(title) ~= "string" or (issecretvalue and issecretvalue(title)) then return NotBook() end
        local data = rawget(_G, "SpokenReadablesData")
        local known = DWE.BookState(title) or (type(data) == "table" and type(data.index) == "table" and data.index[title])
        if known and DialogueWheelE_BookTipCursor == true and tt:GetOwner() == UIParent then
            tt.dweAtCursor = true
            AtCursor(tt)
        else
            tt.dweAtCursor = nil
            DropCursorPoint(tt)
        end
        tt.dweSeen = title
        if known then tt.dweTitle = title end
        local text, r, g, b = Desired(title)
        if text then Mark(tt, text, r, g, b) end
    end
    DWE.TipEvaluate = Evaluate
    GameTooltip:HookScript("OnShow", function(tt)
        if DWE.flick then
            DWE.flick.show = DWE.flick.show + 1
            DWE.FlickWho("montre")
        end
        if DWE.tipBusy then return end
        Evaluate(tt)
    end)
end

-- Evenements surveilles (voir DWE.Guard) : une erreur est notee, jamais coupee.
if DWE.GuardScripts then DWE.GuardScripts(f, "events") end

-- Share (manette) ouvre et ferme les options de Storytale par defaut : une seule fois, et
-- seulement si le joueur n'a rien mis sur ce bouton (on n'ecrase jamais ses raccourcis). Pendant
-- une conversation ou un livre, Share reste au lecteur de Spoken comme avant.
-- DaylightUI a sa propre fenetre de PNJ, qui laisse les dialogues et les quetes aux addons de sa
-- liste (Immersion, DialogueUI) : Storytale s'y ajoute, sinon sa fenetre s'ouvrait en meme temps
-- (signale par un joueur le 30/11). Il ne la lit qu'a la connexion : on s'y ajoute des qu'il est
-- charge, avant ou apres nous. Ses marchands et entraineurs restent a lui.
function DWE.JoinDaylightTalk()
    local d = rawget(_G, "DaylightUI")
    local npc = type(d) == "table" and d.Npc
    local list = type(npc) == "table" and npc.TALK_ADDONS
    if type(list) ~= "table" then return false end
    for _, n in ipairs(list) do if n == "Storytale" then return true end end
    list[#list + 1] = "Storytale"
    return true
end
if not DWE.JoinDaylightTalk() then
    local f = CreateFrame("Frame")
    f:RegisterEvent("ADDON_LOADED")
    f:RegisterEvent("PLAYER_LOGIN")
    f:SetScript("OnEvent", function(self, event)
        if DWE.JoinDaylightTalk() or event == "PLAYER_LOGIN" then self:UnregisterAllEvents() end
    end)
end
function DWE.BindShareToOptions()
    if DialogueWheelE_PadOptionsBound or (InCombatLockdown and InCombatLockdown()) then return end
    if not (SetBinding and GetBindingAction) then return end
    local done = false
    for _, key in ipairs({ "PADSOCIAL", "PADBACK" }) do
        local cur = GetBindingAction(key)
        if cur == nil or cur == "" then
            if pcall(SetBinding, key, "STORYTALE_OPTIONS") then done = true end
        end
    end
    if done and SaveBindings and GetCurrentBindingSet then pcall(SaveBindings, GetCurrentBindingSet()) end
    DialogueWheelE_PadOptionsBound = true
end
do
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:SetScript("OnEvent", function(self)
        self:UnregisterAllEvents()
        -- (un peu apres l'arrivee : les raccourcis du joueur sont charges)
        if C_Timer and C_Timer.After then C_Timer.After(1, DWE.BindShareToOptions) else DWE.BindShareToOptions() end
    end)
end
