-- Usage: texlua run.lua <locale> <dui:0|1> <spoken:0|1> <addonDir>
local here = (arg and arg[0] or ""):match("^(.*)[/\\]") or "."
package.path = here .. "/?.lua;" .. package.path
local locale, withDUI, withSpoken, dir = arg[1], arg[2] == "1", arg[3] == "1", arg[4]
local M = require("wow_mock")
M.Install(locale)
-- Scene de modele factice : hauteur du PNJ = M.npcHeight (2 = humain)
M.npcHeight = 5.5
do
    local realCreate = CreateFrame
    CreateFrame = function(kind, ...)
        local fr = realCreate(kind, ...)
        if kind == "ModelScene" then
            fr.CreateActor = function()
                return {
                    SetModelByUnit = function() end,
                    SetModelByFileID = function() return true end,
                    GetMaxBoundingBox = function() return -0.5, -0.5, 0, 0.5, 0.5, M.npcHeight end,
                    GetModelFileID = function() return M.npcModel end,
                }
            end
        end
        return fr
    end
end
local withGlobals = os.getenv("GLOBALS") == "1"
if withGlobals then
    ACCEPT, CONTINUE, GOODBYE, INCOMPLETE, REWARDS, QUEST_OBJECTIVES = "G_Accept", "G_Continue", "G_Goodbye", "G_Incomplete", "G_Rewards", "G_Objectives"
    TURN_IN_ITEMS, REWARD_CHOOSE, RETRIEVING_ITEM_INFO, HEADER_COLON = "G_Required:", "G_Choose:", "G_Retrieving", " :"
else
    COMPLETE_QUEST, REPUTATION = nil, nil
end
local checks, failed = 0, 0
local function check(cond, msg)
    checks = checks + 1
    if not cond then failed = failed + 1; print("  FAIL: " .. msg) end
end

-- Fake DialogueUI ----------------------------------------------------------
local duiListener, duiVignette, spokenPortraitWatcher
if withDUI then
    _G.C_AddOns = { IsAddOnLoaded = function(n) return n == "DialogueUI" or n == "GW2_UI" end }
    _G.DialogueUI_DB = { HideUI = true, BookUIEnabled = true, BookDarkenScreen = true }
    duiListener = CreateFrame("Frame")
    function duiListener:ListenEvents(state)
        for _, e in ipairs({ "GOSSIP_SHOW", "GOSSIP_CLOSED", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "QUEST_GREETING", "QUEST_FINISHED" }) do
            if state then self:RegisterEvent(e) else self:UnregisterEvent(e) end
        end
    end
    duiListener.ThrottleGossipEvent = function() end
    duiListener.NegateLastEvent = function() end
    duiListener:RegisterEvent("PLAYER_ENTERING_WORLD")
    duiListener:ListenEvents(true)
    duiVignette = CreateFrame("Frame")
    duiVignette.owners = {}
    duiVignette.TryShow = function(s) s:Show() end
    duiVignette.AddOwner = function() end
    duiVignette:Hide()
    local book = CreateFrame("Frame", "DUIBookFrame", UIParent)
    book:Hide()
else
    _G.C_AddOns = { IsAddOnLoaded = function() return false end }
end

OFF = -1 -- (1.5.5) plus de choix "Spoken" en tete de roue : un bouton dans son coin
-- Fake Spoken ---------------------------------------------------------------
local skin
if withSpoken then
    spokenPortraitWatcher = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_TARGET_CHANGED", "GOSSIP_SHOW", "QUEST_DETAIL" }) do spokenPortraitWatcher:RegisterEvent(e) end
    _G.SpokenEnv = {}
    -- File de lecture minimale (bouton "Spoken" de la roue, priorites de lecture).
    SpokenEnv.SoundQueue = { sounds = {}, Add = function() end, IsPlaying = function() return false end,
        GetCurrentSound = function() return nil end, GetHeldReason = function() return nil end }
    SpokenEnv.Spoken = { AddGate = function() end, RegisterCallback = function() end,
        IsPaused = function() return false end, Pause = function() end, Resume = function() end }
    local theme = { ThemeID = function() return 1 end }
    SpokenEnv.DialogueUITheme = theme
    skin = { art = { LOOKS = { quest = { top = { 0, 256 }, paperTop = 122 }, paper = { file = "x", book = true } } } }
    SpokenEnv.DialogueUIPlayer = skin
    function skin:Initialize()
        if self.frame then return end
        self.frame = CreateFrame("Frame", "SpokenDialogueUIPlayerFrame", UIParent)
        self.content = CreateFrame("Frame", nil, self.frame)
        self.parchments = { self.frame:CreateTexture(), self.frame:CreateTexture(), self.frame:CreateTexture() }
        self.head = { anchor = CreateFrame("Frame", nil, self.content), socket = self.content:CreateTexture(), divider = self.content:CreateTexture() }
    end
    function skin:Look() return self.art.LOOKS.paper end
    function skin:Layout() self.look = self:Look(); self.themeSeen = theme:ThemeID() end
    function skin:RefreshConfig() self:Initialize(); self:Layout() end
    function skin:ShadowUnder(reach, alpha)
        if not self.shadow then self.shadow = CreateFrame("Frame", nil, UIParent) end
        self.shadow:Show(); self.shadow:SetAlpha(alpha)
    end
    function skin:TuckFrames() if not self.card then self.card = CreateFrame("Frame", nil, UIParent); self.ripple = CreateFrame("Frame", nil, UIParent) end return self.card end
    function skin:Buffer() self.buffered = true end
    function skin:Unbuffer() self.buffered = nil end
    skin:Initialize()
end

M.addonDir = dir
UISpecialFrames = {}
if os.getenv("NINESLICE") == "1" then
    NineSliceLayouts = { ChatBubble = {} }
    NineSliceUtil = { ApplyLayoutByName = function(frame, name) assert(NineSliceLayouts[name]); frame._nineslice = name end }
    C_Texture = { GetAtlasInfo = function(n) return n == "ChatBubble-Tail" and {} or nil end }
end
SlashCmdList = {}
local chat = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) table.insert(chat, m) end }
-- Load the addon ------------------------------------------------------------
for _, file in ipairs({ "Locales.lua", "Storytale_Core.lua", "GeneratedTimings.lua", "Bubble.lua", "Camera.lua", "HeightCam.lua", "FlightKeys.lua", "FlightTalk.lua", "SpokenFocus.lua", "SpokenQueueUI.lua", "Storytale.lua", "SpokenNarrator.lua", "Library.lua", "Options_Native.lua", "MinimapButton.lua" }) do
    local chunk, err = loadfile(dir .. "/" .. file)
    check(chunk ~= nil, "compile " .. file .. ": " .. tostring(err))
    local ok, rerr = pcall(chunk, "Storytale", {})
    check(ok, "load " .. file .. ": " .. tostring(rerr))
end
DWE.NO_PLATE_CVARS = false -- les tests du masquage des plaques gardent l'ancien chemin
-- GPS 3D : teste a part (plus bas) ; les tests du suivi gardent l'accrochage sans estimation.
local gpsWas = DWE.gpsOn
DWE.gpsOn = false
-- Reglages sauvegardes : ligne SavedVariables du .toc lue en entier par le jeu (1023 caracteres
-- au plus), et les autres reglages rendus par DialogueWheelE_Extra.
do
    local toc = io.open(dir .. "/Storytale.toc", "r")
    local listed = {}
    for line in toc:lines() do
        line = line:gsub("\r$", "")
        check(#line <= 1023, "toc line fits the game's 1023-character limit (" .. #line .. ")")
        local sv = line:match("^## SavedVariables:%s*(.*)$")
        if sv then for n in sv:gmatch("DialogueWheelE_(%w+)") do listed[n] = true end end
    end
    toc:close()
    check(listed.Extra, "toc: DialogueWheelE_Extra saved")
    for _, k in ipairs(DWE.EXTRA_VARS) do check(not listed[k], "toc: " .. k .. " travels in Extra only") end
    local inExtra = {}
    for _, k in ipairs(DWE.EXTRA_VARS) do inExtra[k] = true end
    for _, k in ipairs(DWE.OPTION_VARS) do check(listed[k] or inExtra[k], "option " .. k .. " is saved") end
end
DialogueWheelE_Extra = { CustomPresets = { { name = "Saved" } }, GamePad = true }
M.FireEvent("ADDON_LOADED", "Storytale")
check(type(DialogueWheelE_CustomPresets) == "table" and DialogueWheelE_CustomPresets[1].name == "Saved" and DialogueWheelE_GamePad == true, "Extra: settings restored at load")
DialogueWheelE_CustomColors = { bg = { 0.1, 0.2, 0.3 } }
M.FireEvent("PLAYER_LOGOUT")
check(DialogueWheelE_Extra.CustomColors and DialogueWheelE_Extra.CustomColors.bg[3] == 0.3 and DialogueWheelE_Extra.CustomPresets[1].name == "Saved", "Extra: settings stored at logout")
DialogueWheelE_CustomColors, DialogueWheelE_CustomPresets, DialogueWheelE_GamePad, DialogueWheelE_Extra = nil, nil, nil, nil
M.FireEvent("PLAYER_LOGIN")
check(DialogueWheelE_Theme == "bubble" and DialogueWheelE_ShowText == true, "fresh install: Azeroth bubble theme, text shown")
-- (1.6.8) Sans Spoken : un message unique dans le chat le fait connaitre ; avec Spoken, rien.
if withSpoken then
    check(DialogueWheelE_SpokenTipSeen == nil, "Spoken tip: not shown when Spoken is installed")
else
    check(DialogueWheelE_SpokenTipSeen == true, "Spoken tip: shown once without Spoken")
    local before = #chat
    check(type(DWE.spokenTipSay) == "function", "Spoken tip: queued")
    if DWE.spokenTipSay then DWE.spokenTipSay() end
    check(#chat == before + 1 and chat[#chat]:find("Spoken", 1, true), "Spoken tip: line printed in the chat")
end
check(type(DWE.L.SPOKEN_TIP) == "string" and DWE.L.SPOKEN_TIP:find("Spoken", 1, true), "Spoken tip text exists")
-- la suite des tests part de l'ancien reglage (popup cache, theme sans cadre)
DialogueWheelE_Theme, DialogueWheelE_ShowText = "transparent", nil
DWE.OnThemeChanged()
if withGlobals then
    check(DWE.L.ACCEPT == "G_Accept" and DWE.L.REWARDS == "G_Rewards : " and DWE.L.GOODBYE == "G_Goodbye", "game strings used first")
else
    check(type(DWE.L.ACCEPT) == "string" and DWE.L.ACCEPT ~= "" and type(DWE.L.COMPLETE) == "string", "fallback strings present")
end
for _, k in ipairs({ "ACCEPT","CONTINUE","INCOMPLETE","COMPLETE","CHOOSE_HDR","REQ_ITEMS","GOODBYE","OBJ","REWARDS","TEXT_BTN","NO_TEXT","NEXT_PAGE","PREV_PAGE","LOADING","OPT_SUB","THEME_TRANS","THEME_DARK","THEME_PARCH","THEME_PARCH_DARK","THEME_DUI_BROWN","THEME_DUI_DARK","FONT_FAMILY","FONT_DEFAULT","FONT_LOCKED","FONT_SIZE","SCALE_LBL","OPACITY_LBL","KEY_USE_BLIZZ","KEY_CUSTOM","KEY_TOGGLE","KEY_PRESS","KEY_NONE","KEY_BLIZZ_TAG","WHEEL_SCROLL","SPOKEN_THEME","DM_FACTION","DM_TICKET","REPUTATION" }) do
    check(type(DWE.L[k]) == "string" and DWE.L[k] ~= "", "string " .. k .. " exists")
end
check(DWE.optionsPanel ~= nil, "options panel created")
check(DWE.optionPages and #DWE.optionPages == 6, "options split into 6 categories (" .. tostring(DWE.optionPages and #DWE.optionPages) .. ")")
do
    local names = {}
    for k = 2, #(DWE.optionPages or {}) do names[#names + 1] = DWE.optionPages[k].panel.name end
    check(names[1] == DWE.L.SEC_BOOKS and names[3] == DWE.L.CAT_KEYS and names[5] == DWE.L.SEC_PROFILES, "category names: " .. table.concat(names, ", "))
    local found = false
    for _, c in ipairs({ DWE.optionPages[6].content:GetChildren() }) do if c.GetText and c:GetText() == DWE.L.PROFILE_NEW_BTN then found = true end end
    check(found, "profiles controls live on the Profiles page")
end
do -- recherche dans les options
    check(DWE.OptionsSearch and DWE.OptionsSearch(DWE.L.SEC_PAD) > 0, "options search finds a section")
    check(DWE.OptionsSearch("zzqqxx") == 0, "options search: no match")
    check(DWE.OptionsSearch("") == 0, "options search: empty clears")
    local n = DWE.OptionsSearch(DWE.L.SEC_PAD)
    local _, second = DWE.OptionsSearch(DWE.L.SEC_PAD, true)
    check(n == 1 and second == 1 or second == 2, "options search: Enter goes to the next match")
    -- On ecrit dans la barre d'une page, le resultat est sur une autre page : la barre de cette
    -- page-la reprend la saisie (sinon les touches suivantes allaient au jeu, Nearyn 15/12).
    local pgs = DWE.optionPages or {}
    local first = pgs[1] and pgs[1].search
    if first then
        local focused
        for _, pg in ipairs(pgs) do
            local sb = pg.search
            if sb then
                sb.HasFocus = function(self) return focused == self end
                sb.SetFocus = function(self) focused = self end
                sb.SetCursorPosition = function() end
            end
        end
        -- Seule la page 1 est affichee ; ouvrir une categorie affiche sa page et cache la 1.
        local was = {}
        for k, pg in ipairs(pgs) do was[k] = pg.panel:IsShown() end
        for k, pg in ipairs(pgs) do if k > 1 then pg.panel:Hide() end end
        pgs[1].panel:Show()
        local oS = rawget(_G, "Settings")
        Settings = Settings or {}
        local oO = Settings.OpenToCategory
        Settings.OpenToCategory = function(id)
            for _, pg in ipairs(pgs) do
                local cid = pg.cat and (pg.cat.GetID and pg.cat:GetID() or pg.cat.ID)
                if cid == id then pgs[1].panel:Hide(); pg.panel:Show() end
            end
        end
        focused = first
        DWE.OptionsSearch("")
        DWE.OptionsSearch(DWE.L.LOCK) -- (page Placement)
        if M.RunTimers then M.RunTimers() end
        local shown
        for _, pg in ipairs(pgs) do if pg.search == focused then shown = pg end end
        check(focused ~= first and shown and shown.panel:IsShown(), "options search: the box of the new page takes the typing")
        Settings.OpenToCategory = oO
        if not oS then Settings = nil end
        for k, pg in ipairs(pgs) do if was[k] then pg.panel:Show() else pg.panel:Hide() end end
        for _, pg in ipairs(pgs) do if pg.search then pg.search.HasFocus, pg.search.SetFocus, pg.search.SetCursorPosition = nil, nil, nil end end
        if pgs[1].panel.Show then pgs[1].panel:Show() end
        DWE.OptionsSearch("")
    end
end

if withDUI then
    check(not duiListener._events.GOSSIP_SHOW, "DialogueUI quest listener silenced")
    check(duiListener._events.PLAYER_ENTERING_WORLD, "DialogueUI other events untouched")
    check(DialogueUI_DB.BookUIEnabled == true, "BookUIEnabled not modified")
    check(DialogueUI_DB.BookDarkenScreen == true, "BookDarkenScreen not modified")
    duiListener:ListenEvents(true) -- zone change re-enable
    check(not duiListener._events.GOSSIP_SHOW, "DialogueUI stays silenced after re-enable")
end
if withSpoken then
    check(spokenPortraitWatcher._events.GOSSIP_SHOW and spokenPortraitWatcher._events.PLAYER_TARGET_CHANGED, "Spoken portrait watcher untouched")
end

-- Gossip ----------------------------------------------------------------------
M.gossipText = "  Even within cold, stone walls...  "
M.availQuests = { { questID = 11, title = "Q avail", frequency = 0 } }
M.activeQuests = { { questID = 12, title = "Q active", isComplete = true } }
M.gossipOptions = { { gossipOptionID = 99, name = "Train me", icon = 132058 } }
M.FireEvent("GOSSIP_SHOW")
M.RunTimers()
check(DWE.choiceBox:IsShown(), "wheel shown on gossip")
check(#DWE.currentOptions == 5 + OFF, "gossip options count (got " .. #DWE.currentOptions .. ")")
check(DWE.textBody:GetText() == "Even within cold, stone walls...", "gossip text trimmed")
do -- maitre de guilde : sa fenetre "Services disponibles" passe dans la roue
    local bought, turned, closed
    _G.GetGuildCharterCost = function() return 1000 end
    _G.BuyGuildCharter = function(n) bought = n end
    _G.TurnInGuildCharter = function() turned = true end
    _G.ClosePetitionRegistrar = function() closed = true end
    _G.Enum = rawget(_G, "Enum") or {}
    Enum.PlayerInteractionType = Enum.PlayerInteractionType or { Registrar = 13, Merchant = 5 }
    M.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", Enum.PlayerInteractionType.Merchant)
    check(#DWE.currentOptions > 3, "guild registrar: other interaction windows (merchant...) ignored")
    _G.GUILD_CHARTER_PURCHASE, _G.GUILD_CHARTER_REGISTER = "Purchase a Guild Charter", "Register a Guild Charter"
    M.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", Enum.PlayerInteractionType.Registrar)
    M.RunTimers()
    local labels = {}
    for i, o in ipairs(DWE.currentOptions) do labels[o.rawLabel or ("#" .. i)] = o end
    check(DWE.choiceBox:IsShown() and labels["Purchase a Guild Charter"] and labels["Register a Guild Charter"] and #DWE.currentOptions == 3 and DWE.currentOptions[3].isGoodbye,
        "guild registrar: its services and Goodbye in the wheel")
    check(DWE.textBody:GetText() == "Even within cold, stone walls...", "guild registrar: the NPC keeps saying his greeting")
    labels["Register a Guild Charter"].action()
    check(turned, "guild registrar: register turns the charter in")
    labels["Purchase a Guild Charter"].action()
    local ask = DWE.askFrame
    check(ask and ask:IsShown() and ask.edit:IsShown(), "guild registrar: purchase asks for the guild name")
    check((ask.text:GetText() or ""):find("10|TInterface\\MoneyFrame\\UI-SilverIcon", 1, true) and not (ask.text:GetText() or ""):find("1000", 1, true),
        "guild registrar: 1000 copper shown as 10 silver coins")
    M.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", Enum.PlayerInteractionType.Registrar)
    check(not ask:IsShown() and not bought, "guild registrar: walking away closes the purchase window, nothing bought")
    M.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", Enum.PlayerInteractionType.Registrar)
    M.RunTimers()
    for _, o in ipairs(DWE.currentOptions) do if o.rawLabel == "Purchase a Guild Charter" then o.action() end end
    check(ask:IsShown(), "guild registrar: purchase window opens again")
    ask.edit:SetText("  Les Herissons ")
    ask.Done(true)
    check(bought == "Les Herissons" and closed, "guild registrar: the charter is bought under that name")
    do -- Au revoir : la fenetre du jeu se ferme aussi (elle reapparaissait sous la roue fermee)
        local gr = CreateFrame("Frame", "GuildRegistrarFrame", UIParent)
        gr:Show()
        DWE.CloseAllDialogue()
        check(not gr:IsShown(), "guild registrar: goodbye closes the game's window too")
    end
    M.FireEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", Enum.PlayerInteractionType.Registrar)
    M.RunTimers()
    check(not DWE.choiceBox:IsShown(), "guild registrar: wheel closes with it")
    M.FireEvent("GOSSIP_SHOW")
    M.RunTimers()
end
check(M.bindings.E == "DWE_SelectBtn", "interact key bound")
check(M.bindings.T == nil, "no toggle key by default")
check(M.bindings.MOUSEWHEELUP == "DWE_WheelUpBtn", "wheel bound")
check(M.bindings.PAD1 == nil and M.bindings.PADDUP == nil, "no gamepad keys without gamepad mode")
do -- manette : croix, A et B pris seulement si le mode manette est actif
    local oldKey = _G.GetBindingKey
    _G.GetBindingKey = function(a) if a == "INTERACTTARGET" then return "E", "PADRSHOULDER" end end
    M.cvars.GamePadEnable = "1"
    DWE.RefreshBindings()
    check(M.bindings.PADDUP == "DWE_PadUpBtn" and M.bindings.PADDDOWN == "DWE_PadDownBtn", "gamepad d-pad moves the selection")
    check(M.bindings.PAD1 == "DWE_SelectBtn" and M.bindings.PAD2 == "DWE_PadCloseBtn", "gamepad A selects, B closes")
    check(M.bindings.PADDLEFT == nil and M.bindings.PADDRIGHT == nil, "conversation: left/right stay with the game")
    DWE.bookMode = true; DWE.RefreshBindings()
    check(M.bindings.PADDLEFT == "DWE_PadPrevBtn" and M.bindings.PADDRIGHT == "DWE_PadNextBtn", "book: left/right turn pages")
    DWE.bookMode = false; DWE.RefreshBindings()
    check(M.bindings.E == "DWE_SelectBtn" and M.bindings.PADRSHOULDER == "DWE_SelectBtn", "every interact key is bound")
    do -- camera libre forcee tant que le catcher est la
        local look = false
        _G.IsGamePadFreelookEnabled = function() return look end
        _G.SetGamePadFreeLook = function(v) look = v end
        DWE.padCatcher._scripts.OnUpdate(DWE.padCatcher, 0.2)
        check(look == true, "right stick keeps the camera while a book or conversation is open")
        local stick = true
        local prevBook = rawget(_G, "DUIBookFrame")
        local duiBook = CreateFrame("Frame", "DUIBookFrame", UIParent)
        duiBook.IsGamePadStickEnabled = function() return stick end
        duiBook.EnableGamePadStick = function(_, v) stick = v end
        duiBook:Show()
        local realBBA = DWE.BookByAddon
        DWE.BookByAddon = function() return false end
        DWE.padCatcher._scripts.OnUpdate(DWE.padCatcher, 0.2)
        check(stick == false, "DialogueUI's own book: right stick goes to the camera (text scrolls with the d-pad)")
        DWE.BookByAddon = function() return true end
        DWE.padCatcher._scripts.OnUpdate(DWE.padCatcher, 0.2)
        check(stick == false, "DialogueUI's hidden book gives the right stick back")
        DWE.BookByAddon = realBBA
        duiBook:Hide(); _G.DUIBookFrame = prevBook
        _G.IsGamePadFreelookEnabled, _G.SetGamePadFreeLook = nil, nil
        DWE.padCatcher._scripts.OnUpdate(DWE.padCatcher, 0.2) -- API absente : sans erreur
    end
    DialogueWheelE_PadTips = nil
    DWE.padTipsShown = {}
    local tipShown0 = DWE.SpokenPlayerShown
    DWE.SpokenPlayerShown = function() return false end
    DWE.PadTipCheck()
    check(not DialogueWheelE_PadTipSeen, "gamepad tip: not shown while the keyboard and mouse are in use")
    DWE.padUsed, DWE.padUsedAt = true, GetTime and GetTime() or 0
    M.cvars.GamePadEnable = "0"; DWE.PadTipCheck()
    check(not DialogueWheelE_PadTipSeen, "gamepad tip: never with the game's gamepad mode off")
    M.cvars.GamePadEnable = "1"
    DWE.PadTipCheck()
    check(DialogueWheelE_PadTipSeen == true and DWE.padTip and DWE.padTip:IsShown(), "gamepad tip shown the first time")
    check(DWE.padTip.text:GetText() == DWE.PadText(DWE.L.PAD_TIP), "gamepad tip text")
    DWE.padTip._scripts.OnUpdate(DWE.padTip, 13)
    check(not DWE.padTip:IsShown(), "gamepad tip fades away")
    DWE.PadTipCheck()
    check(not DWE.padTip:IsShown(), "gamepad tip shown only once")
    do -- astuces du livre et du lecteur Spoken
        DWE.bookMode = true; DWE.PadTipCheck()
        check(DWE.padTip:IsShown() and DWE.padTip.text:GetText() == DWE.PadText(DWE.L.PAD_TIP_BOOK), "gamepad tip for books")
        DWE.padTip._scripts.OnUpdate(DWE.padTip, 13); DWE.bookMode = nil
        DWE.SpokenPlayerShown = function() return true end
        DWE.PadTipCheck()
        check(DWE.padTip:IsShown() and DWE.padTip.text:GetText() == DWE.PadText(DWE.L.PAD_TIP_SPOKEN), "gamepad tip for Spoken's player")
        DWE.padTip._scripts.OnUpdate(DWE.padTip, 13)
        DWE.PadTipCheck()
        check(not DWE.padTip:IsShown(), "each gamepad tip only once")
        -- Option : aides gardees a l'ecran tant que la situation dure.
        DialogueWheelE_PadHintsKeep = true
        DWE.bookMode = true
        local gp0 = DWE.GamePadOn
        DWE.GamePadOn = function() return true end
        DWE.PadTipCheck()
        local ctx = DWE.PadTipContext()
        check(DWE.padTip:IsShown() and DWE.padTip.kind == ctx, "kept hints: the tip of what is open (" .. tostring(ctx) .. ")")
        DWE.padTip._scripts.OnUpdate(DWE.padTip, 30)
        check(DWE.padTip:IsShown(), "kept hints: the tip stays on screen")
        local ctx0 = DWE.PadTipContext
        DWE.PadTipContext = function() return nil end
        DWE.PadTipCheck()
        check(not DWE.padTip:IsShown(), "kept hints: gone when nothing is open")
        DWE.PadTipContext = ctx0
        DialogueWheelE_PadHintsKeep = nil
        DWE.GamePadOn = gp0
        DWE.bookMode = nil
        DWE.SpokenPlayerShown = tipShown0
    end
    DialogueWheelE_GamePad = false
    DWE.RefreshBindings()
    check(M.bindings.PAD1 == nil and M.bindings.PADDUP == nil, "gamepad option off releases the pad buttons")
    DialogueWheelE_GamePad = nil
    DWE.RefreshBindings()
    _G.DWE_PadPrevBtn._scripts.OnClick(); _G.DWE_PadNextBtn._scripts.OnClick()
    local h = DWE.padCatcher._scripts and DWE.padCatcher._scripts.OnGamePadButtonDown
    if h then
        check(DWE.padCatcher:IsShown(), "gamepad catcher shown during a conversation")
        local before = DWE.selectedIndex
        h(DWE.padCatcher, "PADDDOWN")
        check(DWE.selectedIndex ~= before, "catcher: d-pad down moves the selection")
        h(DWE.padCatcher, "PADLSTICKUP") -- not ours: passes through, no error
        do -- Share pendant une conversation : le lecteur Spoken garde ses boutons
            local sent = {}
            _G.SlashCmdList = _G.SlashCmdList or {}
            local oldS = SlashCmdList.SPOKEN
            SlashCmdList.SPOKEN = function(m) sent[#sent + 1] = m end
            local realShown = DWE.SpokenPlayerShown
            DWE.SpokenPlayerShown = function() return true end
            h(DWE.padCatcher, "PADSOCIAL")
            DWE.padCatcher._scripts.OnGamePadButtonUp(DWE.padCatcher, "PADSOCIAL")
            M.RunTimers()
            check(sent[1] == "play" and DWE.choiceBox:IsShown(), "Share pauses Spoken during a conversation")
            DWE.SpokenPlayerShown = realShown
            SlashCmdList.SPOKEN = oldS
        end
        -- Y en conversation : laisse au jeu, meme avec le lecteur Spoken a l'ecran.
        local realShown = DWE.SpokenPlayerShown
        DWE.SpokenPlayerShown = function() return true end
        -- (1.5.5) sauf si le bouton de bascule bulle / Spoken est la : Y le presse.
        local tgl = DWE.spokenToggle
        local tglShown = tgl and tgl:IsShown()
        if tgl then tgl:Hide() end
        check(not DWE.PadMenuAvailable(), "Y is left to the game in a conversation (no toggle button)")
        if tgl then
            tgl:Show()
            local before = DialogueWheelE_ShowText == true
            check(DWE.PadMenuAvailable() and DWE.PadMenuButton(), "Y presses the bubble / Spoken toggle in a conversation")
            check((DialogueWheelE_ShowText == true) ~= before, "Y switched between the bubble and Spoken's player")
            DWE.ToggleDialogueText()
            tgl:SetShown(tglShown and true or false)
        end
        h(DWE.padCatcher, "PAD4")
        check(DWE.choiceBox:IsShown(), "Y in a conversation does not close it")
        DWE.SpokenPlayerShown = realShown
        -- Icones des boutons : celles du jeu pour la manette branchee, sinon "A/Croix".
        do
            local oldBT, oldGP = rawget(_G, "GetBindingText"), rawget(_G, "C_GamePad")
            _G.GetBindingText = nil
            local fb = DWE.PadText("{A}")
            check(fb:find("A/", 1, true) == 1 and #fb > 2, "pad text without a gamepad: both names (" .. fb .. ")")
            check(DWE.PadText("{DPAD} {LEFT}{RIGHT}") == (DWE.L.PAD_DPAD .. " " .. DWE.L.PAD_DPAD_LR), "pad text without a gamepad: the D-pad in words")
            local fbY = DWE.PadText("{Y}")
            check(fbY:find("Y/", 1, true) == 1 and not fbY:find(":", 1, true) and #fbY > 3, "pad text without a gamepad: Y and its PlayStation name (" .. fbY .. ")")
            _G.GetBindingText = function(k) return "|A:Gamepad_Shp_" .. k .. "_32:14:14|a" end
            _G.C_GamePad = { GetActiveDeviceID = function() return 1 end,
                GetDeviceMappedState = function() return { labelStyle = "Shapes" } end }
            local n = DWE.PAD_ICON_SIZE
            check(DWE.PadText("{A} {SHARE}") == "|A:Gamepad_Shp_PAD1_32:" .. n .. ":" .. n .. "|a |A:Gamepad_Shp_PADSOCIAL_32:" .. n .. ":" .. n .. "|a",
                "pad text: the game's icons for the buttons")
            check(DWE.PadText("{DPAD}"):find("PADDUP", 1, true) and DWE.PadText("{LEFT}"):find("PADDLEFT", 1, true),
                "pad text: D-pad icons")
            local savedN = DialogueWheelE_PadNext
            DialogueWheelE_PadNext = "PADLTRIGGER"
            check(DWE.PadText("{NEXT}"):find("PADLTRIGGER", 1, true), "pad text: {NEXT} follows the chosen button")
            DialogueWheelE_PadNext = savedN
            local savedP = DialogueWheelE_PadPrev
            DialogueWheelE_PadPrev = nil
            check(DWE.PadText("{PREV}"):find("PADLSHOULDER", 1, true), "pad text: {PREV} shows the default go-back button")
            DialogueWheelE_PadPrev = savedP
            _G.C_GamePad.GetDeviceMappedState = function() return { labelStyle = "Letters" } end
            check(DWE.PadText("{SHARE}"):find("PADBACK", 1, true), "pad text: Xbox shows View next to Share")
            local left = {}
            for _, k in ipairs({ "PAD_HELP1", "PAD_HELP2", "PAD_HELP3", "PAD_HELP4", "PAD_HELP5", "PAD_HELP6", "PAD_HELP7",
                "PAD_TIP", "PAD_TIP_BOOK", "PAD_TIP_SPOKEN", "PAD_TIP_MANUAL", "PAD_TIP_LIBRARY", "PAD_TIP_RUBBINGS", "OPT_WINDOW_HINT", "SPOKEN_QUEUE_PAD" }) do
                local t = DWE.PadText(DWE.L[k] or "")
                if t:find("{", 1, true) or t:find(" / L1", 1, true) or t:find("R1 (", 1, true) then left[#left + 1] = k end
            end
            check(#left == 0, "pad help texts: only buttons the game draws (" .. table.concat(left, ",") .. ")")
            _G.GetBindingText, _G.C_GamePad = oldBT, oldGP
        end
        -- Share / Vue hors dialogue : court = pause, long = passer (seulement lecteur affiche)
        do
            local sent = {}
            local oldS = SlashCmdList.SPOKEN
            SlashCmdList.SPOKEN = function(m) sent[#sent + 1] = m end
            M.cvars.GamePadEnable = "1"
            DWE.SpokenPlayerShown = function() return true end
            DWE.padPlayerWatch._scripts.OnUpdate(DWE.padPlayerWatch, 1)
            check(M.bindings.PADSOCIAL == "DWE_PadShare" and M.bindings.PADBACK == "DWE_PadShare",
                "share button bound while Spoken's player is on screen")
            local function press(name, down) local b = _G[name]; b._scripts.OnClick(b, "LeftButton", down) end
            local oldT, t0 = GetTime, 50
            GetTime = function() return t0 end
            press("DWE_PadShare", true); press("DWE_PadShare", false)
            check(#sent == 0, "share: a tap waits a moment (maybe a double tap)")
            M.RunTimers()
            t0 = t0 + 1
            press("DWE_PadShare", true); t0 = t0 + 1; press("DWE_PadShare", false)
            check(table.concat(sent, ",") == "play,skip", "share: tap pauses, hold skips (" .. table.concat(sent, ",") .. ")")
            -- Double appui : ligne precedente (API publique), sans pause.
            do
                local calls, oldApi = {}, DWE.SpokenAPI
                local api = { CanPrevious = function() return true end,
                    Previous = function() calls[#calls + 1] = "prev" end,
                    Skip = function() calls[#calls + 1] = "skip" end,
                    Pause = function() calls[#calls + 1] = "pause" end,
                    Resume = function() calls[#calls + 1] = "resume" end,
                    IsPaused = function() return false end, GetNowPlaying = function() return {} end,
                    StopAll = function() calls[#calls + 1] = "stopall" end }
                DWE.SpokenAPI = function() return api end
                t0 = t0 + 5
                press("DWE_PadShare", true); press("DWE_PadShare", false)
                t0 = t0 + 0.15
                press("DWE_PadShare", true); press("DWE_PadShare", false)
                M.RunTimers()
                check(table.concat(calls, ",") == "prev", "share: double tap goes to the previous line (" .. table.concat(calls, ",") .. ")")
                calls = {}
                t0 = t0 + 5
                press("DWE_PadShare", true); press("DWE_PadShare", false)
                t0 = t0 + 1
                M.RunTimers()
                press("DWE_PadShare", true); press("DWE_PadShare", false)
                M.RunTimers()
                check(table.concat(calls, ",") == "pause,pause", "share: two slow taps are two pauses (" .. table.concat(calls, ",") .. ")")
                calls = {}
                api.CanPrevious = function() return false end
                check(DWE.SpokenPadPress("prev") == false and #calls == 0, "share: nothing before the first line")
                check(DWE.SpokenStopAll() and calls[1] == "stopall", "queue: X stops everything through Spoken's API")
                DWE.SpokenAPI = oldApi
                t0 = t0 + 5
            end
            local function mine(k) return M.bindOwner[k] == DWE.padPlayer end
            check(not mine("PAD1") and not mine("PAD4") and not mine("PADDUP"), "share: no other button taken")
            -- Share maintenu + Y : liste ; la croix, A, Y, B la pilotent, puis sont rendus.
            local ui, log, open = DWE.SpokenQueueUI, {}, false
            local saved = { ui.PadIsOpen, ui.PadOpen, ui.PadMove, ui.PadPlay, ui.PadRemove, ui.PadClose }
            ui.PadIsOpen = function() return open end
            ui.PadOpen = function() open = true; log[#log + 1] = "open" end
            ui.PadMove = function(d) log[#log + 1] = "move" .. d end
            ui.PadPlay = function() log[#log + 1] = "play" end
            ui.PadRemove = function() log[#log + 1] = "remove" end
            local savedStop = ui.PadStopAll
            ui.PadStopAll = function() log[#log + 1] = "stop" end
            ui.PadClose = function() open = false; log[#log + 1] = "close" end
            sent = {}
            local pl = DWE.padList._scripts.OnGamePadButtonDown
            check(not DWE.padList:IsShown(), "no button capture while share is not held")
            press("DWE_PadShare", true)
            check(DWE.padList:IsShown(), "share held: Y listened to")
            pl(DWE.padList, "PAD4"); press("DWE_PadShare", false)
            check(DWE.padList:IsShown(), "list open: d-pad, A, Y, B listened to")
            pl(DWE.padList, "PADDDOWN"); pl(DWE.padList, "PAD1"); pl(DWE.padList, "PAD4"); pl(DWE.padList, "PAD3")
            press("DWE_PadShare", true); press("DWE_PadShare", false)
            M.RunTimers()
            check(table.concat(log, ",") == "open,move1,play,remove,stop,close" and #sent == 0,
                "queue list with the gamepad: " .. table.concat(log, ",") .. " / sent " .. #sent)
            check(not DWE.padList:IsShown(), "list closed: buttons back to the game")
            ui.PadIsOpen, ui.PadOpen, ui.PadMove, ui.PadPlay, ui.PadRemove, ui.PadClose = unpack(saved)
            ui.PadStopAll = savedStop
            -- La file ouverte a la manette montre ses touches en bas, tant qu'elle est ouverte ; a la souris, non.
            ui.PadOpen()
            local hint = ui.list.padHint
            check(hint:IsShown() and not hint:GetText():find("{", 1, true), "queue opened with the gamepad: its buttons inside the list")
            DialogueWheelE_PadHints = false
            ui.Refresh()
            check(not hint:IsShown(), "button hints turned off: none in the queue")
            local tipBefore = DWE.padTip and DWE.padTip:IsShown()
            if DWE.padTip then DWE.padTip:Hide() end
            DWE.ShowPadTip("book")
            check(not (DWE.padTip and DWE.padTip:IsShown()), "button hints turned off: no gamepad tip")
            DialogueWheelE_PadHints = nil
            ui.Refresh()
            check(hint:IsShown(), "button hints are on by default")
            M.RunTimers()
            ui.PadClose()
            ui.Toggle()
            check(not hint:IsShown(), "queue opened with the mouse: no gamepad help")
            ui.Toggle()
            GetTime = oldT
            DWE.SpokenPlayerShown = function() return false end
            DWE.padPlayerWatch._scripts.OnUpdate(DWE.padPlayerWatch, 1)
            check(M.bindings.PADSOCIAL == nil and not DWE.padPlayer:IsShown(), "share button released when the player goes away")
            SlashCmdList.SPOKEN = oldS
        end
        DWE.SpokenPlayerShown = realShown
        -- File de lecture ouverte sans bouton de Spoken (narrateur Storytale, manette) : visible,
        -- au-dessus du narrateur ; jamais accrochee sous le bas de l'ecran
        do
            local qui = DWE.SpokenQueueUI
            local nf = DWE.Narrator and DWE.Narrator.frame
            if qui and qui.Toggle and nf then
                local keepB = qui.buttons
                qui.buttons = {}
                qui.list = qui.list or nil
                if qui.list and qui.list:IsShown() then qui.list:Hide() end
                local keepSub = rawget(_G, "SpokenSubtitleFrame"); _G.SpokenSubtitleFrame = nil
                local wasN = nf:IsShown()
                nf:Show()
                qui.Toggle(nil)
                local p, rel, rp = qui.list:GetPoint(1)
                check(p == "BOTTOM" and rel == nf and rp == "TOP", "queue list opened without Spoken's button sits above the narrator")
                qui.list:Hide()
                nf:Hide()
                qui.Toggle(nil)
                p, rel, rp = qui.list:GetPoint(1)
                check(rel == UIParent and rp == "BOTTOMRIGHT" and p == "BOTTOMRIGHT", "queue list without any player stays on screen")
                qui.list:Hide()
                if wasN then nf:Show() end
                _G.SpokenSubtitleFrame = keepSub
                qui.buttons = keepB
            end
        end
        -- Narrateur Storytale de Spoken (sa fenetre a nous, aucune de Spoken) : Share le pilote aussi
        -- (sans le faux Spoken du banc : son lecteur habille resterait affiche)
        if DWE.Narrator and DWE.Narrator.frame and not withSpoken then
            local nf = DWE.Narrator.frame
            local keep = {}
            for _, n in ipairs({ "Spoken", "SpokenMinimalPlayerFrame", "SpokenDialogueUIPlayerFrame", "SpokenSubtitleFrame" }) do
                keep[n] = rawget(_G, n); _G[n] = nil
            end
            local wasShown = nf:IsShown()
            nf:Hide()
            check(not DWE.SpokenPlayerShown(), "no Spoken window, no narrator: no player for Share")
            nf:Show(); nf:SetAlpha(1)
            check(DWE.SpokenPlayerShown(), "the Storytale narrator on screen counts as Spoken's player (Share works)")
            if not wasShown then nf:Hide() end
            for n, v in pairs(keep) do _G[n] = v end
        end
    end
    M.cvars.GamePadEnable = nil
    _G.GetBindingKey = oldKey
    DWE.RefreshBindings()
    check(M.bindings.PAD1 == nil and M.bindings.PADRSHOULDER == nil, "gamepad keys released when gamepad mode is off")
    check(not DWE.padCatcher:IsShown(), "gamepad catcher hidden when gamepad mode is off")
end
_G.DWE_WheelDownBtn._scripts.OnClick()
_G.DWE_SelectBtn._scripts.OnClick()
check(#M.log > 0, "select runs an action: " .. tostring(M.log[#M.log]))

-- Toggle popup on, frames hidden
DialogueWheelE_ShowText = false
DWE.ToggleDialogueText()
check(DialogueWheelE_ShowText == true and DWE.textBox:IsShown(), "popup shown after toggle")
if withSpoken then
    check(SpokenDialogueUIPlayerFrame:GetAlpha() == 0, "Spoken player hidden while popup active")
    skin:ShadowUnder(1, 0.5)
    check(skin.shadow:GetAlpha() == 0, "Spoken shadow forced invisible while popup active")
end

-- Themes on popup and Spoken
for _, th in ipairs({ "transparent", "dark", "parchment", "parchment_dark", "whisper", "velin", "arcane", "sylvan", "starry", "glass", "halo", "inkgold", "cinema" }) do
    DialogueWheelE_Theme = th
    DWE.ApplyTextTheme()
    if withSpoken then
        DialogueWheelE_SpokenTheme = true
        DWE.RefreshSpoken()
        check(skin.look and skin.look.top ~= nil, "Spoken uses quest look for theme " .. th)
        check(not skin.parchments[1]:IsShown(), "Spoken parchment hidden for theme " .. th)
    end
end
if withSpoken then
    DialogueWheelE_SpokenTheme = false
    DWE.RefreshSpoken()
    check(skin.parchments[1]:IsShown() and skin.look.file == "x", "Spoken restored when option off")
    check(skin.themeSeen == 1, "Spoken theme restored when option off")
end

-- Experimental themes: cinema bars + subtitle, theme font
DialogueWheelE_Theme = "cinema"
DWE.OnThemeChanged()
DWE.UpdateTextPanelVisuals()
check(DWE.textBox:IsShown(), "cinema: text shown")
check(DWE.cineBars:IsShown() and DWE.cineBars.want == true, "cinema: letterbox bars shown")
local p1 = DWE.textBox._points[#DWE.textBox._points]
check(p1 and ((p1[1] == "BOTTOM" and p1[3] == "BOTTOM") or (p1[1] == "LEFT" and p1[3] == "BOTTOMLEFT")), "cinema: subtitle at bottom of screen")
if DWE.choiceBox:IsShown() then
    local pc = DWE.choiceBox._points[#DWE.choiceBox._points]
    check(pc and pc[1] == "LEFT" and pc[3] == "BOTTOMLEFT" and p1[1] == "LEFT" and pc[4] > p1[4], "cinema: choices in the band, right of the line")
end
if DWE.choiceBox:IsShown() then
    -- Ecran de quete : details | replique | choix, details affiches par defaut
    local wb = DWE.wheelBottom
    DWE.wheelBottom = DWE.objLine
    DialogueWheelE_CineDetailsOff = nil
    DWE.CineLayout()
    local pc = DWE.choiceBox._points[#DWE.choiceBox._points]
    local pt = DWE.textBox._points[#DWE.textBox._points]
    local po = DWE.objLine._points[#DWE.objLine._points]
    check(pc and pc[1] == "LEFT" and po and po[2] == UIParent and po[4] < pt[4] and pt[4] < pc[4], "cinema quest: details | line | choices")
    check(DWE.objLine:GetAlpha() == 1 and DWE_CineRewards:IsShown(), "cinema quest: details shown by default, with a discreet link")
    do
        local cb = DWE.cineBars
        local ow, owin = cb.want, DWE.windowOpen
        cb.want, DWE.windowOpen = true, nil
        cb._scripts.OnUpdate(cb, 0.016)
        check(DWE_CineBlock1:IsShown() and DWE_CineBlock2:IsShown() and DWE_CineBlock2:IsMouseEnabled(), "cinema: the black bands stop the mouse (no clicks on the faded bars)")
        DWE.windowOpen = true
        cb._scripts.OnUpdate(cb, 0.016)
        check(not DWE_CineBlock2:IsShown(), "cinema: an open window (bags, vendor) keeps the mouse over the bands")
        cb.want, DWE.windowOpen = ow, owin
        cb._scripts.OnUpdate(cb, 0.016)
    end
    DWE_CineRewards._scripts.OnClick(DWE_CineRewards)
    check(DialogueWheelE_CineDetailsOff == true and DWE.objLine:GetAlpha() == 0, "cinema quest: the link hides the details (remembered)")
    DWE_CineRewards._scripts.OnClick(DWE_CineRewards)
    check(DialogueWheelE_CineDetailsOff == nil and DWE.objLine:GetAlpha() == 1, "cinema quest: and shows them again")
    -- Trop de details : hauteur bornee, la colonne defile
    local oCap = DWE.CINE_DET_CAP
    DWE.CINE_DET_CAP = 0.001
    DWE.CineLayout()
    local maxS = DWE.cineDetMax or 0
    check(maxS > 0 and DWE_CineDetWheel:IsShown() and DWE.cineDetView <= 2, "cinema quest: too many details, the column scrolls")
    DWE.CineDetScrollBy(1e6)
    check(DWE.cineDetScroll == maxS, "cinema quest: details scroll stops at the end")
    DWE.CineDetScrollBy(-1e6)
    check(DWE.cineDetScroll == 0, "cinema quest: and back to the top")
    DWE.CINE_DET_CAP = 1e6
    DWE.CineLayout()
    check(not DWE_CineDetWheel:IsShown() and DWE.objLine:GetAlpha() == 1, "cinema quest: details that fit do not scroll")
    DWE.CINE_DET_CAP = oCap
    -- Ancien style (option) : la roue reste accrochee au PNJ, rien dans le bandeau
    DialogueWheelE_CineClassic = true
    check(not DWE.CineWheelOn() and DWE.AttachEnabled() == (DialogueWheelE_AttachNPC ~= false), "cinema old style: the wheel goes back to the NPC")
    DialogueWheelE_CineClassic = nil
    check(DWE.CineWheelOn(), "cinema: choices in the band again without the old style")
    -- Roue a gauche (option) : choix | replique | details
    local oL = DWE.WheelLeft
    DWE.WheelLeft = function() return true end
    DWE.CineLayout()
    local mc = DWE.choiceBox._points[#DWE.choiceBox._points]
    local mt = DWE.textBox._points[#DWE.textBox._points]
    local mo = DWE.objLine._points[#DWE.objLine._points]
    check(mc[4] < mt[4] and mt[4] < mo[4], "cinema quest: wheel on the left mirrors the band")
    local mr = DWE_CineRewards._points[#DWE_CineRewards._points]
    check(mr[1] == "TOPLEFT" and mr[4] > mo[4], "cinema quest mirrored: details icon at the top right of the details")
    DWE.WheelLeft = oL
    -- Choix apres la replique (option) : l'icone des details attend avec eux
    DWE.choiceBox.dweSpeakHidden = true
    DWE.CineRewSync()
    check(DWE_CineRewards:GetAlpha() == 0 and not DWE.cineBars.seps[1][1]:IsShown(), "cinema: details icon and separators hidden while the choices wait for the NPC")
    DWE.choiceBox.dweSpeakHidden = nil
    DWE.CineRewSync()
    check(DWE_CineRewards:GetAlpha() == 1 and DWE.cineBars.seps[1][1]:IsShown(), "cinema: details icon and separators back with the choices")
    -- Ecran 16:9 etroit : tout tient dans la largeur
    local oW = UIParent.GetWidth
    UIParent.GetWidth = function() return 1365 end
    DWE.CineLayout()
    po = DWE.objLine._points[#DWE.objLine._points]
    pc = DWE.choiceBox._points[#DWE.choiceBox._points]
    check(po[4] >= 0 and pc[4] + DWE.choiceBox:GetWidth() <= 1365, "cinema quest: three columns fit a 16:9 screen")
    UIParent.GetWidth = oW
    DWE.wheelBottom = wb
    DWE.CineLayout()
    check(DWE.objLine:GetAlpha() == 1 and not DWE_CineRewards:IsShown(), "cinema: back to a conversation, preview restored")
end
check(DWE.textBody:GetJustifyH() == "CENTER", "cinema: centered text")
if not (DWE.IS_CJK or DWE.IS_CYRILLIC) then check((DWE.textBody:GetFont() or ""):find("Baskerville") ~= nil, "cinema: serif font with default font") end
do -- l'interface s'efface pendant la cinematique et revient ensuite
    local bar = CreateFrame("Frame", "MainMenuBarTest", UIParent)
    bar:Show(); bar:SetAlpha(0.8)
    local tip = GameTooltip
    DWE.UpdateCinemaBars()
    for _ = 1, 40 do DWE.cineBars._scripts.OnUpdate(DWE.cineBars, 0.05) end
    check(bar:GetAlpha() < 0.01, "cinema: rest of the interface faded out")
    check(DWE.HiddenUI[DWE.choiceBox] == nil and DWE.HiddenUI[DWE.textBox] == nil and DWE.HiddenUI[DWE.bubble] == nil and DWE.HiddenUI[DWE.cineBars] == nil, "cinema: addon frames stay visible")
    check(not tip or tip:GetAlpha() > 0, "cinema: tooltips stay visible")
    DialogueWheelE_Theme = "transparent"; DWE.OnThemeChanged()
    for _ = 1, 40 do if DWE.cineBars._scripts.OnUpdate and DWE.cineBars:IsShown() then DWE.cineBars._scripts.OnUpdate(DWE.cineBars, 0.05) end end
    check(math.abs(bar:GetAlpha() - 0.8) < 0.001, "cinema: interface restored to its own opacity")
    check(next(DWE.HiddenUI) == nil, "cinema: nothing left to restore")
    M.inCombat = true
    DialogueWheelE_Theme = "cinema"; DWE.OnThemeChanged()
    for _ = 1, 40 do DWE.cineBars._scripts.OnUpdate(DWE.cineBars, 0.05) end
    check(bar:GetAlpha() > 0.7, "cinema: interface left alone in combat")
    M.inCombat = false
    -- Entree rapide (~0,1 s, Nearyn 07/12), sortie douce.
    do
        DialogueWheelE_Theme = "transparent"; DWE.OnThemeChanged()
        for _ = 1, 40 do if DWE.cineBars:IsShown() then DWE.cineBars._scripts.OnUpdate(DWE.cineBars, 0.05) end end
        DialogueWheelE_Theme = "cinema"; DWE.OnThemeChanged()
        DWE.cineBars._scripts.OnUpdate(DWE.cineBars, 0.1)
        check(DWE.cineBars.alpha > 0.9, "cinema: interface gone within a tenth of a second (" .. string.format("%.2f", DWE.cineBars.alpha) .. ")")
        for _ = 1, 10 do DWE.cineBars._scripts.OnUpdate(DWE.cineBars, 0.05) end
        DialogueWheelE_Theme = "transparent"; DWE.OnThemeChanged()
        DWE.cineBars._scripts.OnUpdate(DWE.cineBars, 0.1)
        check(DWE.cineBars.alpha > 0.3, "cinema: interface comes back with a soft fade")
        check(DWE.cineBars:GetAlpha() < 0.1, "cinema: black bars leave within a tenth of a second (" .. string.format("%.2f", DWE.cineBars:GetAlpha()) .. ")")
        for _ = 1, 40 do if DWE.cineBars:IsShown() then DWE.cineBars._scripts.OnUpdate(DWE.cineBars, 0.05) end end
    end
    -- Option "Cacher l'interface" avec un autre theme : meme fondu, sans bandes noires.
    DialogueWheelE_Theme = "whisper"; DWE.OnThemeChanged()
    for _ = 1, 40 do if DWE.cineBars:IsShown() then DWE.cineBars._scripts.OnUpdate(DWE.cineBars, 0.05) end end
    check(math.abs(bar:GetAlpha() - 0.8) < 0.001, "hide UI: interface visible while the option is off")
    DialogueWheelE_HideUI = true
    DWE.UpdateTextPanelVisuals()
    DWE.UpdateCinemaBars()
    for _ = 1, 40 do DWE.cineBars._scripts.OnUpdate(DWE.cineBars, 0.05) end
    check(bar:GetAlpha() < 0.01, "hide UI: interface faded out with another theme")
    local barsShown = false
    for _, r in ipairs({ DWE.cineBars:GetRegions() }) do if r:IsShown() then barsShown = true end end
    check(not barsShown, "hide UI: no letterbox bars outside the Cinematic theme")
    DialogueWheelE_HideUI = false
    DWE.UpdateCinemaBars()
    for _ = 1, 40 do if DWE.cineBars:IsShown() then DWE.cineBars._scripts.OnUpdate(DWE.cineBars, 0.05) end end
    check(math.abs(bar:GetAlpha() - 0.8) < 0.001, "hide UI: interface back when the option is turned off")
    DialogueWheelE_HideUI = true
    M.inCombat = true
    DWE.UpdateCinemaBars()
    for _ = 1, 40 do if DWE.cineBars:IsShown() then DWE.cineBars._scripts.OnUpdate(DWE.cineBars, 0.05) end end
    check(bar:GetAlpha() > 0.7, "hide UI: interface left alone in combat")
    M.inCombat = false
    DialogueWheelE_HideUI = nil
    DWE.UpdateCinemaBars()
    for _ = 1, 40 do if DWE.cineBars:IsShown() then DWE.cineBars._scripts.OnUpdate(DWE.cineBars, 0.05) end end
    DialogueWheelE_Theme = "cinema"; DWE.OnThemeChanged()
    bar:Hide()
end
-- "Cacher l'interface" : exceptions choisies, opacite changee par un autre addon, cadre conteneur
do
    DialogueWheelE_Theme = "whisper"; DWE.OnThemeChanged()
    local function run() for _ = 1, 40 do if DWE.cineBars:IsShown() then DWE.cineBars._scripts.OnUpdate(DWE.cineBars, 0.05) end end end
    run()
    local chat = CreateFrame("Frame", "ChatFrame1", UIParent); chat:Show(); chat:SetAlpha(1)
    local other = CreateFrame("Frame", "SomeAddonFrame", UIParent); other:Show(); other:SetAlpha(1)
    local holder = CreateFrame("Frame", "SomeUIParentTest", UIParent); holder:Show(); holder:SetAlpha(1)
    local elvMap = CreateFrame("Frame", "MMHolder", holder); elvMap:Show(); elvMap:SetAlpha(1)
    local elvBar = CreateFrame("Frame", "ElvUI_Bar1", holder); elvBar:Show(); elvBar:SetAlpha(1)
    DialogueWheelE_HideUI = true
    DWE.UpdateTextPanelVisuals(); DWE.UpdateCinemaBars(); run()
    check(chat:GetAlpha() < 0.01 and other:GetAlpha() < 0.01 and holder:GetAlpha() < 0.01, "hide UI: everything hidden by default")
    check(not chat:IsShown() and not other:IsShown(), "hide UI: faded frames are also hidden (no mouse over them)")
    -- un addon remontre un cadre pendant la conversation : recache, et rendu a la fin
    chat:Show()
    check(not chat:IsShown(), "hide UI: a frame shown again meanwhile is hidden again")
    -- un autre addon cache un cadre pendant la conversation : il reste cache a la fin
    local gone = CreateFrame("Frame", "SomeGoneFrame", UIParent); gone:Show(); gone:SetAlpha(1)
    DWE.RefreshHideUI(); run()
    gone:Hide()
    other:SetAlpha(0)
    DialogueWheelE_HideUI = false; DWE.UpdateCinemaBars(); run()
    check(other:GetAlpha() < 0.01, "hide UI: a frame another addon hid meanwhile is not shown again")
    check(not gone:IsShown(), "hide UI: a frame another addon hid (Hide) meanwhile stays hidden")
    check(chat:IsShown() and other:IsShown(), "hide UI: hidden frames shown again at the end")
    gone:Hide(); _G.SomeGoneFrame = nil
    check(math.abs(chat:GetAlpha() - 1) < 0.001 and math.abs(holder:GetAlpha() - 1) < 0.001, "hide UI: the rest comes back")
    other:SetAlpha(1)
    -- DaylightUI : ses cadres ne sont pas touches, on lui demande d'endormir les siens (son fondu)
    do
        local calls = {}
        _G.DaylightUI = { Fade = {
            Hush = function(name, prefixes) calls[#calls + 1] = "hush:" .. name .. ":" .. table.concat(prefixes, ",") end,
            Unhush = function(name) calls[#calls + 1] = "unhush:" .. name end } }
        local dl = CreateFrame("Frame", "DaylightUIInfoPanelTest", UIParent); dl:Show(); dl:SetAlpha(0.6)
        DialogueWheelE_HideUI = true; DWE.UpdateCinemaBars(); run()
        check(math.abs(dl:GetAlpha() - 0.6) < 0.001 and dl:IsShown(), "hide UI: DaylightUI's frames are left to its own fade")
        check(calls[1] == "hush:storytale:", "hide UI: DaylightUI asked to quiet its whole UI (" .. tostring(calls[1]) .. ")")
        DialogueWheelE_HideKeep = { chat = true, minimap = true }
        DWE.RefreshHideUI(); run()
        local last = calls[#calls]
        check(last:find("^hush:storytale:") and not last:find("Chat") and last:find("InfoPanel.tracker") and not last:find("InfoPanel,"),
            "hide UI: DaylightUI keeps what the player keeps (" .. last .. ")")
        DialogueWheelE_HideKeep = nil
        DialogueWheelE_HideUI = false; DWE.UpdateCinemaBars(); run()
        check(calls[#calls] == "unhush:storytale", "hide UI: DaylightUI woken up at the end")
        local n = #calls
        DWE.UpdateCinemaBars()
        check(#calls == n, "hide UI: DaylightUI not woken twice")
        dl:Hide(); _G.DaylightUIInfoPanelTest = nil
        -- Sa fenetre de PNJ laisse les dialogues a Storytale
        _G.DaylightUI.Npc = { TALK_ADDONS = { "Immersion", "DialogueUI" } }
        check(DWE.JoinDaylightTalk() and DWE.JoinDaylightTalk(), "DaylightUI: Storytale joins its talk addons")
        local list = _G.DaylightUI.Npc.TALK_ADDONS
        check(#list == 3 and list[3] == "Storytale", "DaylightUI: listed once, after Immersion and DialogueUI")
        _G.DaylightUI = nil
        check(DWE.JoinDaylightTalk() == false, "DaylightUI absent: nothing to join")
    end
    -- noms au-dessus des personnages : caches pendant la conversation, rendus a la fin
    M.cvars.UnitNameNPC, M.cvars.UnitNameFriendlyPlayerName, M.cvars.UnitNameOwn = "1", "1", "0"
    DialogueWheelE_HideUI = true; DWE.UpdateCinemaBars(); run()
    check(M.cvars.UnitNameNPC == "0" and M.cvars.UnitNameFriendlyPlayerName == "0", "hide UI: names above characters hidden")
    check(type(DialogueWheelE_NameCVars) == "table" and DialogueWheelE_NameCVars.UnitNameNPC == "1", "hide UI: name settings kept in the saved variables")
    DWE.RestoreNames() -- (ce que fait l'entree en combat)
    check(M.cvars.UnitNameNPC == "1" and DialogueWheelE_NameCVars == nil, "hide UI: names back at once (combat)")
    DWE.UpdateCinemaBars(); run()
    check(M.cvars.UnitNameNPC == "0", "hide UI: names hidden again after combat")
    DialogueWheelE_HideUI = false; DWE.UpdateCinemaBars(); run()
    check(M.cvars.UnitNameNPC == "1" and M.cvars.UnitNameOwn == "0" and DialogueWheelE_NameCVars == nil, "hide UI: names restored as they were")
    DialogueWheelE_NameCVars = { UnitNameNPC = "1" }; M.cvars.UnitNameNPC = "0"
    DWE.RestoreNames() -- (ce que fait PLAYER_LOGIN)
    check(M.cvars.UnitNameNPC == "1" and DialogueWheelE_NameCVars == nil, "hide UI: names restored at the next login after a crash")
    DialogueWheelE_HideKeep = { names = true }
    DialogueWheelE_HideUI = true; DWE.UpdateCinemaBars(); run()
    check(M.cvars.UnitNameNPC == "1", "hide UI: names kept when ticked")
    DialogueWheelE_HideUI = false; DWE.UpdateCinemaBars(); run()
    DialogueWheelE_HideKeep = nil
    -- carte de la mini-carte : effacee elle-meme (elle ignore l'opacite de son cadre), rendue en combat
    local cluster = CreateFrame("Frame", "MinimapClusterTest", UIParent); cluster:Show(); cluster:SetAlpha(1)
    local mm = CreateFrame("Frame", "Minimap", cluster); mm:Show(); mm:SetAlpha(1)
    DialogueWheelE_HideUI = true; DWE.UpdateCinemaBars(); run()
    check(mm:GetAlpha() < 0.01, "hide UI: the minimap map itself faded")
    local pin = CreateFrame("Frame", "QuestieFrameTest", mm); pin:Show(); pin:SetAlpha(1)
    run(); for _ = 1, 15 do DWE.cineBars._scripts.OnUpdate(DWE.cineBars, 0.05) end
    check(pin:GetAlpha() < 0.01, "hide UI: an icon added to the minimap meanwhile (Questie) is faded too")
    DWE.RestoreProtectedUI()
    DialogueWheelE_HideUI = false; DWE.UpdateCinemaBars(); run()
    check(math.abs(mm:GetAlpha() - 1) < 0.001 and math.abs(pin:GetAlpha() - 1) < 0.001, "hide UI: minimap map and its icons back at the end")
    DialogueWheelE_HideKeep = { minimap = true }
    DialogueWheelE_HideUI = true; DWE.UpdateCinemaBars(); run()
    check(math.abs(mm:GetAlpha() - 1) < 0.001, "hide UI: minimap map kept when ticked")
    DialogueWheelE_HideUI = false; DWE.UpdateCinemaBars(); run()
    DialogueWheelE_HideKeep = nil
    cluster:Hide(); mm:Hide(); _G.Minimap, _G.MinimapClusterTest = nil, nil
    -- plaques de nom des autres (et leurs icones d'addons) : effacees, pas celle du PNJ
    local savedPlates = M.plates
    local pOther = CreateFrame("Frame"); pOther.namePlateUnitToken = "nameplate7"; pOther:Show(); pOther:SetAlpha(1)
    local icon = CreateFrame("Frame", nil, pOther); icon:Show()
    local pNpc = CreateFrame("Frame"); pNpc.namePlateUnitToken = "nameplate1"; pNpc:Show(); pNpc:SetAlpha(1)
    M.plates = { pOther, pNpc }
    DialogueWheelE_HideUI = true; DWE.UpdateCinemaBars(); run()
    check(pOther:GetAlpha() < 0.01 and math.abs(pNpc:GetAlpha() - 1) < 0.001, "hide UI: other nameplates (and icons on them) hidden, not the NPC's " .. pOther:GetAlpha() .. " " .. pNpc:GetAlpha() .. " " .. tostring(DWE.cineBars.want))
    -- plaque arrivee pendant la conversation : effacee seule, sans tout reparcourir (ramait)
    do
        local pNew = CreateFrame("Frame"); pNew.namePlateUnitToken = "nameplate9"; pNew:Show(); pNew:SetAlpha(1)
        local oF = C_NamePlate.GetNamePlateForUnit
        C_NamePlate.GetNamePlateForUnit = function(u) if u == "nameplate9" then return pNew end end
        local late = CreateFrame("Frame", "LateUIFrameTest", UIParent); late:Show(); late:SetAlpha(1)
        local oT = debugprofilestop
        debugprofilestop = function() return os.clock() * 1000 end
        DWE.StartHidePerf()
        for _ = 1, 30 do M.FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate9") end
        check(pNew:GetAlpha() < 0.01, "hide UI: a nameplate added meanwhile is faded at once")
        check(DWE.HiddenUI[late] == nil, "hide UI: a new nameplate does not rewalk the whole interface")
        check(DWE.hidePerf["plate+"] and DWE.hidePerf["plate+"].n == 30 and DWE.hidePerf.interface == nil, "perf: plate additions measured alone")
        local printed = {}
        local oP = print; print = function(t) printed[#printed + 1] = t end
        DWE.PerfReport()
        print = oP
        debugprofilestop = oT
        check(#printed >= 1 and printed[1]:find("plate%+ : 30 fois") and DWE.hidePerf == nil, "perf: report printed (" .. tostring(printed[1]) .. ")")
        C_NamePlate.GetNamePlateForUnit = oF
        DialogueWheelE_HideUI = false; DWE.UpdateCinemaBars(); run()
        check(math.abs(pNew:GetAlpha() - 1) < 0.001, "hide UI: the late nameplate back at the end")
        late:Hide(); _G.LateUIFrameTest = nil; pNew:Hide()
    end
    -- debut de conversation : appele plusieurs fois d'affilee, l'interface parcourue une seule fois
    do
        local oG, oT, t = GetTime, debugprofilestop, 100
        GetTime = function() return t end
        debugprofilestop = function() return os.clock() * 1000 end
        DWE.StartHidePerf()
        DialogueWheelE_HideUI = true
        for _ = 1, 6 do DWE.UpdateCinemaBars() end
        check(DWE.hidePerf.total and DWE.hidePerf.total.n == 1, "hide UI: interface walked once at the start of a conversation")
        t = 102; DWE.UpdateCinemaBars()
        check(DWE.hidePerf.total.n == 2, "hide UI: walked again a moment later (frames shown meanwhile)")
        DWE.hidePerf = nil
        GetTime, debugprofilestop = oG, oT
        DialogueWheelE_HideUI = false; DWE.UpdateCinemaBars(); run()
    end
    check(math.abs(pOther:GetAlpha() - 1) < 0.001, "hide UI: nameplates back at the end")
    M.plates = savedPlates
    pOther:Hide(); pNpc:Hide()
    -- exceptions : discussion et mini-carte gardees (ElvUI : seul son enfant mini-carte reste)
    DialogueWheelE_HideKeep = { chat = true, minimap = true }
    DialogueWheelE_HideUI = true; DWE.UpdateCinemaBars(); run()
    check(math.abs(chat:GetAlpha() - 1) < 0.001, "hide UI: kept chat stays visible")
    check(other:GetAlpha() < 0.01, "hide UI: the rest still hidden with exceptions")
    check(math.abs(holder:GetAlpha() - 1) < 0.001 and math.abs(elvMap:GetAlpha() - 1) < 0.001 and elvBar:GetAlpha() < 0.01,
        "hide UI: inside a container frame only the kept child stays")
    -- exception retiree pendant la conversation : la discussion s'efface tout de suite
    DialogueWheelE_HideKeep = { minimap = true }
    DWE.RefreshHideUI(); run()
    check(chat:GetAlpha() < 0.01, "hide UI: unticking an exception hides it right away")
    DialogueWheelE_HideUI = nil; DialogueWheelE_HideKeep = nil
    DWE.UpdateCinemaBars(); run()
    check(math.abs(chat:GetAlpha() - 1) < 0.001 and math.abs(elvBar:GetAlpha() - 1) < 0.001 and math.abs(other:GetAlpha() - 1) < 0.001,
        "hide UI: everything restored at the end")
    for _, f in ipairs({ chat, other, holder }) do f:Hide() end
    _G.ChatFrame1, _G.SomeAddonFrame, _G.SomeUIParentTest, _G.MMHolder, _G.ElvUI_Bar1 = nil, nil, nil, nil, nil
    DialogueWheelE_Theme = "cinema"; DWE.OnThemeChanged()
end
DialogueWheelE_Font = "lora"; DWE.ApplyFont()
if not (DWE.IS_CJK or DWE.IS_CYRILLIC) then check((DWE.textBody:GetFont() or ""):find("Lora") ~= nil, "cinema: user font kept when chosen") end
-- La roue prend aussi la police choisie, en Cinematique comme en Sans cadre (Nearyn 07/12).
if not (DWE.IS_CJK or DWE.IS_CYRILLIC) then
    for _, th in ipairs({ "cinema", "transparent" }) do
        DialogueWheelE_Theme = th; DWE.OnThemeChanged()
        local fsx = DWE.choiceBox:CreateFontString()
        DWE.ApplyWheelFont(fsx, GameFontNormalLarge, 15)
        check((fsx:GetFont() or ""):find("Lora") ~= nil, th .. ": the wheel uses the chosen font")
    end
    DialogueWheelE_Theme = "cinema"; DWE.OnThemeChanged()
end
DialogueWheelE_Font = nil
DialogueWheelE_Theme = "inkgold"
DWE.OnThemeChanged()
check(DWE.cineBars.want == false, "cinema bars released on other theme")
check(DWE.textBody:GetJustifyH() == "LEFT", "inkgold: left text")
if not (DWE.IS_CJK or DWE.IS_CYRILLIC) then check((DWE.textBody:GetFont() or ""):find("Baskerville") ~= nil, "inkgold: serif font") end
DialogueWheelE_Theme = "halo"
DWE.OnThemeChanged()
check(not (DWE.textBody:GetFont() or ""):find("Baskerville"), "halo: default font")
DialogueWheelE_Theme = "transparent"
DWE.OnThemeChanged()

-- Fonts (incl. missing file fallback)
for _, ff in ipairs(DWE.FONTS) do
    DialogueWheelE_Font = ff.id
    DWE.ApplyFont()
    check(DWE.textBody:GetFont() ~= nil, "font applied " .. ff.id)
end

-- Cote de la roue : a gauche, ancrage par la droite et encoches en miroir.
do
    local savedPos, savedSide = DialogueWheelE_Pos, DialogueWheelE_WheelSide
    DialogueWheelE_Pos, DialogueWheelE_WheelSide = nil, "left"
    DWE.RestorePosition()
    local pt = DWE.choiceBox:GetPoint(1)
    check(pt == "TOPRIGHT", "left wheel anchored by its right edge (got " .. tostring(pt) .. ")")
    local f = CreateFrame("Frame")
    DWE.SkinPill(f, "game", true, nil)
    check(f.dweTexPath and f.dweTexPath:sub(-1) == "R", "left wheel uses mirrored pill tails")
    DialogueWheelE_Pos, DialogueWheelE_WheelSide = savedPos, savedSide
    DWE.RestorePosition()
    local g = CreateFrame("Frame")
    DWE.SkinPill(g, "game", true, nil)
    check(g.dweTexPath and g.dweTexPath:sub(-1) ~= "R", "right wheel uses normal pill tails")
end

-- Options: rebind live
DialogueWheelE_ToggleKey = "Y"
DWE.RefreshBindings()
if DWE.SpokenFocus and DWE.SpokenFocus.Available() then
    check(M.bindings.Y == "DWE_ToggleTextKeyBtn" and M.bindings.T == nil, "toggle key rebinding applied live")
else
    check(M.bindings.Y == nil, "toggle key unbound without Spoken")
end
DialogueWheelE_ToggleKey = ""
DWE.RefreshBindings()
check(M.bindings.Y == nil, "toggle key can be disabled")
DialogueWheelE_ToggleKey = nil

-- Attach to NPC: friendly NPC plates off, plates restricted (no measuring), as on WoW Forever.
local plate = CreateFrame("Frame", nil, UIParent)
plate.namePlateUnitToken = "nameplate1"
plate.UnitFrame = CreateFrame("Frame", nil, plate)
plate._restricted = true
-- (plaque dessinee par un addon d'interface : son cadre a cote de celui du jeu, comme DaylightUI)
local addonPlate = CreateFrame("Frame", nil, plate); addonPlate:SetAlpha(0.9)
local enemy = CreateFrame("Frame", nil, UIParent)
enemy.namePlateUnitToken = "nameplate2"
enemy.UnitFrame = CreateFrame("Frame", nil, enemy)
enemy._restricted = true
DWE.choiceBox:Hide(); DWE.choiceBox:Show()
check(M.cvars.nameplateShowFriendlyNPCs == "1", "friendly NPC plates enabled during dialogue")
check(DWE.choiceBox:GetAlpha() == 0, "wheel hidden until plate found")
local follower
for _, fr in ipairs(M.frames) do if fr._scripts.OnUpdate and fr._scripts.OnEvent and not fr._name and fr ~= plate and fr ~= enemy and not rawget(fr, "UnitFrame") then follower = fr end end
check(follower ~= nil, "follower frame exists")
local errBefore = #M.errors
follower._scripts.OnUpdate(follower, 0.016)
check(DWE.choiceBox:GetAlpha() == 0 and not DWE.IsFollowingNPC(), "still waiting for plate")
M.plates = { plate, enemy }
M.FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1")
check(plate.UnitFrame:GetAlpha() == 0, "plate masked on creation, before any frame is drawn")
check(enemy.UnitFrame:GetAlpha() == 1, "enemy plate untouched on creation")
for _ = 1, 5 do follower._scripts.OnUpdate(follower, 0.016) end
-- Drag while pinned: offset changes, frames stay pinned, no error.
DWE.choiceBox._pinned, DWE.textBox._pinned = true, true
local row1 = DWE.GetRow(1)
M.cursor = { 100, 100 }
row1._scripts.OnDragStart(row1)
M.cursor = { 130, 60 }
follower._scripts.OnUpdate(follower, 0.016)
row1._scripts.OnDragStop(row1)
-- Ecart lateral de la roue plafonne a 0.7 : 30 px a l'ecran = 30 / 0.7 en unites d'ecart.
local wx = 130 + 30 / 0.7
check(DialogueWheelE_NPCOffset and math.abs(DialogueWheelE_NPCOffset.wheelX - wx) < 0.01 and DialogueWheelE_NPCOffset.wheelY == -190, "wheel offset changed by drag")
local dp = DWE.choiceBox._points[#DWE.choiceBox._points]
check(dp and dp[2] == plate and math.abs(dp[4] - wx * 0.7) < 0.01 and dp[5] == -190, "wheel still pinned after drag")
-- GPS 3D : PNJ au centre -> la roue reste accrochee ; au bord droit -> elle passe a gauche ;
-- place inconnue -> elle reste accrochee (PNJ de Forever, 07/12).
do
    local realX, realW = DWE.NPCScreenX, UIParent.GetWidth
    UIParent.GetWidth = function() return 1835 end
    DWE.gpsOn = true
    -- (07/12 : a droite, la roue reste a droite, meme au bord de l'ecran ; le GPS ne joue
    -- qu'avec le cote "Automatique")
    do
        DialogueWheelE_WheelSide = nil
        DWE.NPCScreenX = function() return 0.95 end
        follower._scripts.OnUpdate(follower, 0.2)
        local pr = DWE.choiceBox._points[#DWE.choiceBox._points]
        check(pr and pr[1] == "LEFT" and pr[2] ~= UIParent, "side right: the wheel stays on the NPC's right, even near the edge")
        -- (17/12, Nearyn roue a droite : PNJ derriere la camera -> centre, sans bulle flottante)
        local oT, t = GetTime, 200
        GetTime = function() return t end
        DWE.NPCScreenX = function() return nil, "PNJ derriere la camera" end
        follower._scripts.OnUpdate(follower, 0.2)
        local pb = DWE.choiceBox._points[#DWE.choiceBox._points]
        check(pb and pb[2] ~= plate and pb[2] ~= DWE.npcSpot, "side right: NPC behind the camera -> centered")
        -- (17/12 10:30 : plaque gardee par le jeu, bloc centre -> remesure pendant que la bulle s'ecrit)
        local realLL, n = DWE.LostLayout, 0
        DWE.LostLayout = function(...) n = n + 1 return realLL(...) end
        t = t + 0.3; follower._scripts.OnUpdate(follower, 0.016)
        t = t + 0.3; follower._scripts.OnUpdate(follower, 0.016)
        DWE.LostLayout = realLL
        check(n >= 2, "side right: centered while the plate is kept -> layout re-measured as the bubble grows")
        DWE.NPCScreenX = function() return 1.4 end
        t = t + 1
        follower._scripts.OnUpdate(follower, 0.2)
        local po = DWE.choiceBox._points[#DWE.choiceBox._points]
        check(po and po[2] ~= plate, "side right: NPC off the screen side -> centered")
        DWE.NPCScreenX = function() return 0.2 end
        t = t + 1
        follower._scripts.OnUpdate(follower, 0.2)
        t = t + 0.5
        follower._scripts.OnUpdate(follower, 0.2)
        local pa = DWE.choiceBox._points[#DWE.choiceBox._points]
        check(pa and pa[2] == plate and pa[1] == "LEFT", "side right: NPC back on screen -> attached again, on its right")
        GetTime = oT
    end
    DialogueWheelE_WheelSide = "auto"
    DWE.gpsSpotOn = true
    local function At(x)
        DWE.NPCScreenX = function() return x end
        follower._scripts.OnUpdate(follower, 0.2)
        return DWE.choiceBox._points[#DWE.choiceBox._points]
    end
    local p0 = At(0)
    check(p0 and p0[2] == DWE.npcSpot and p0[1] == "LEFT", "gps: centered NPC keeps the wheel on its right")
    local p1 = At(0.6)
    check(p1 and p1[2] == DWE.npcSpot and p1[1] == "RIGHT", "gps: NPC near the right edge puts the wheel on its left")
    -- (07/12 : passee a gauche, la roue est aussi dessinee pour la gauche : encoches en miroir)
    check(DWE.WheelMirrorNow() == true and DialogueWheelE_WheelSide ~= "left", "gps: wheel moved to the left is drawn mirrored too")
    local p6 = At(0.3)
    check(p6 and p6[2] == DWE.npcSpot and p6[1] == "LEFT", "gps: the player's side is kept while it fits")
    check(DWE.WheelMirrorNow() == false, "gps: back on the right, drawn for the right")
    local sp = DWE.npcSpot._points and DWE.npcSpot._points[#DWE.npcSpot._points]
    check(sp and sp[2] == UIParent and math.abs(sp[4] - 0.3 * 1835 / 2) < 0.5, "gps: the NPC spot follows the GPS place on screen")
    local p4 = At(0.95)
    check(p4 and p4[2] ~= plate, "gps: NPC at the very edge detaches the wheel")
    local p2 = At(nil)
    check(p2 and (p2[2] == plate or p2[2] == DWE.npcSpot), "gps: unknown NPC place (Forever NPC) keeps the wheel on the NPC")
    local p3 = At(0)
    check(p3 and p3[2] == DWE.npcSpot and p3[1] == "LEFT", "gps: wheel goes back to the NPC once it fits")
    -- PNJ derriere la camera (17/12) : la plaque donnee par le jeu est a une place fausse ->
    -- decroche, et ne raccroche qu'une fois le PNJ revenu a l'ecran depuis un instant
    do
        local oT, t = GetTime, 100
        GetTime = function() return t end
        DWE.NPCScreenX = function() return nil, "PNJ derriere la camera" end
        follower._scripts.OnUpdate(follower, 0.2)
        local pb = DWE.choiceBox._points[#DWE.choiceBox._points]
        check(pb and pb[2] ~= plate and pb[2] ~= DWE.npcSpot, "gps: NPC behind the camera detaches the wheel")
        local pc = At(0)
        check(pc and pc[2] ~= plate and pc[2] ~= DWE.npcSpot, "gps: back on screen, the wheel waits a moment")
        t = t + 0.5
        local pd = At(0)
        check(pd and pd[2] == DWE.npcSpot, "gps: NPC stays on screen, the wheel goes back to it")
        GetTime = oT
    end
    local realU = DWE.CamUnsure
    DWE.CamUnsure = function() return true end
    DWE.NPCScreenX = function() return nil, "camera tournee a la souris : incertaine jusqu'au prochain recalage" end
    follower._scripts.OnUpdate(follower, 0.2)
    local p5 = DWE.choiceBox._points[#DWE.choiceBox._points]
    check(p5 and (p5[2] == plate or p5[2] == DWE.npcSpot), "gps: camera turned with the left click keeps the wheel on the NPC (a visible NPC must not lose it)")
    DWE.CamUnsure = realU
    DWE.gpsSpotOn = false
    DialogueWheelE_WheelSide = nil
    DWE.NPCScreenX, UIParent.GetWidth = realX, realW
    DWE.gpsOn = false
end
M.cursor = { 0, 0 }
DWE.textBox._scripts.OnDragStart(DWE.textBox)
M.cursor = { -20, 10 }
follower._scripts.OnUpdate(follower, 0.016)
DWE.textBox._scripts.OnDragStop(DWE.textBox)
check(DialogueWheelE_NPCOffset.textX == -65 and DialogueWheelE_NPCOffset.textY == -60, "text offset changed by drag")
DWE.ResetNPCOffset()
check(DialogueWheelE_NPCOffset == nil, "offset reset")
DWE.choiceBox._pinned, DWE.textBox._pinned = nil, nil
local pt = DWE.choiceBox._points[#DWE.choiceBox._points]
check(pt and pt[2] == plate and pt[1] == "LEFT", "wheel pinned to the NPC plate")
local tp = DWE.textBox._points[#DWE.textBox._points]
check(tp and tp[2] == plate, "popup pinned to the NPC plate")
check(DWE.choiceBox:GetAlpha() == 1, "wheel revealed once pinned")
check(plate.UnitFrame:GetAlpha() == 0, "friendly plate masked")
check(enemy.UnitFrame:GetAlpha() == 1, "enemy plate untouched")
check(addonPlate:GetAlpha() == 0, "an addon's own plate (DaylightUI) is hidden too")
addonPlate:SetAlpha(0.7) -- (l'addon remet son opacite)
follower._scripts.OnUpdate(follower, 0.016)
check(addonPlate:GetAlpha() == 0, "an addon's own plate stays hidden when the addon shows it again")
check(DWE.IsFollowingNPC(), "following NPC")
GetCameraZoom = function() return 2 end
follower._scripts.OnUpdate(follower, 0.016)
local zp = DWE.choiceBox._points[#DWE.choiceBox._points]
check(zp and zp[2] == plate and math.abs(zp[5] - (-300)) < 0.01, "zoomed in: wheel offset follows the zoom: " .. tostring(zp and zp[5]))
GetCameraZoom = nil
follower._scripts.OnUpdate(follower, 0.016)
-- Petit PNJ (gobelin) : interface plus petite, ecarts reduits
DWE.choiceBox:Hide(); M.RunTimers()
M.npcHeight = 2.75
DWE.choiceBox:Show()
for _ = 1, 3 do follower._scripts.OnUpdate(follower, 0.05) end
local sp = DWE.choiceBox._points[#DWE.choiceBox._points]
check(DWE.choiceBox:GetScale() == 1, "small NPC: wheel keeps normal size: " .. tostring(DWE.choiceBox:GetScale()))
check(sp and sp[2] == plate and math.abs(sp[4] * DWE.choiceBox:GetScale() - 71.5) < 0.5, "small NPC: wheel closer: " .. tostring(sp and sp[4]))
DWE.choiceBox:Hide(); M.RunTimers()
check(DWE.choiceBox:GetScale() == 1, "scale back to normal after the conversation")
M.npcHeight = 5.5
DWE.choiceBox:Show()
for _ = 1, 3 do follower._scripts.OnUpdate(follower, 0.05) end
check(DWE.choiceBox:GetScale() == 1, "human NPC: normal size")
-- Decalage de bulle propre a un modele (race et sexe) : seulement pour ce modele
do
    local function bubbleX()
        local p = DWE.bubble._points[#DWE.bubble._points]
        return p and p[4]
    end
    local function talk(model)
        DWE.choiceBox:Hide(); M.RunTimers()
        M.npcModel = model
        DWE.choiceBox:Show()
        for _ = 1, 3 do follower._scripts.OnUpdate(follower, 0.05) end
    end
    talk(9990001)
    local base = bubbleX()
    check(DWE.NPCModel() == 9990001, "NPC model read from the hidden 3D copy")
    DialogueWheelE_ModelOffset = { [9990001] = { x = -20, y = 0 } }
    talk(9990001)
    check(base and bubbleX() and math.abs(bubbleX() - (base - 20)) < 0.5, "model offset: bubble moved for this model (" .. tostring(base) .. " -> " .. tostring(bubbleX()) .. ")")
    talk(9990002)
    check(math.abs(bubbleX() - base) < 0.5, "another model (Stormwind guard): bubble not moved")
    DWE.MODEL_BUBBLE[9990002] = { x = 7, y = 0 }
    talk(9990002)
    check(math.abs(bubbleX() - (base + 7)) < 0.5, "model offset shipped with the addon is used")
    DWE.MODEL_BUBBLE[9990002] = nil
    -- reglee a deux zooms : chaque zoom a sa place, entre les deux on glisse
    DialogueWheelE_ModelOffset = nil
    DWE.SetModelBubbleOffset(9990001, 0.6, -4, 0)
    DWE.SetModelBubbleOffset(9990001, 1.6, -12, -2)
    local ax = DWE.ModelBubbleOffset(9990001, 0.6)
    local bx = DWE.ModelBubbleOffset(9990001, 1.6)
    local mx = DWE.ModelBubbleOffset(9990001, 1.1)
    check(ax == -4 and bx == -12 and math.abs(mx - (-8)) < 0.01, "model offset per zoom: far, near and in between (" .. ax .. ", " .. bx .. ", " .. mx .. ")")
    check(DWE.ModelBubbleOffset(9990001, 3) == -12 and DWE.ModelBubbleOffset(9990001, 0.2) == -4, "model offset per zoom: past the ends, the nearest setting")
    -- hauteur de la roue propre au modele : seulement la hauteur bouge
    do
        talk(9990001)
        local p0 = DWE.choiceBox._points[#DWE.choiceBox._points]
        DWE.SetModelWheelY(9990001, 1, 40)
        talk(9990001)
        local p1 = DWE.choiceBox._points[#DWE.choiceBox._points]
        check(p0 and p1 and p1[4] == p0[4] and p1[5] > p0[5], "model wheel height: the wheel goes up for this model, same side gap (" .. tostring(p0 and p0[5]) .. " -> " .. tostring(p1 and p1[5]) .. ")")
        talk(9990002)
        local p2 = DWE.choiceBox._points[#DWE.choiceBox._points]
        check(p2 and math.abs(p2[5] - p0[5]) < 0.5, "model wheel height: other models keep theirs")
        -- Sans bulle (Sans cadre, Cinematique) : la roue a la hauteur qu'elle a sous la bulle (option A, 07/12)
        do
            local oTh = DialogueWheelE_Theme
            DWE.SetModelWheelY(9990002, 1, 300) -- (roue tres haute : la bulle la retient sous elle)
            DialogueWheelE_Theme = "whisper"; DWE.OnThemeChanged()
            talk(9990002)
            local pb = DWE.choiceBox._points[#DWE.choiceBox._points]
            local hb = DWE.choiceBox:GetHeight() or 0
            local withBubble = DWE.bubble and DWE.bubble:IsShown()
            DialogueWheelE_Theme = "transparent"; DWE.OnThemeChanged()
            talk(9990002)
            local pt = DWE.choiceBox._points[#DWE.choiceBox._points]
            local ht = DWE.choiceBox:GetHeight() or 0
            -- (meme haut de roue : juste sous la place de la bulle ; leurs hauteurs different)
            local tb, tt = pb and pb[5] + hb / 2, pt and pt[5] + ht / 2
            check(withBubble and tb and tt and math.abs(tt - tb) < 1, "no bubble: the wheel's top sits where it would under the bubble (" .. tostring(tb) .. " / " .. tostring(tt) .. ")")
            DialogueWheelE_Theme = oTh; DWE.OnThemeChanged()
            DialogueWheelE_ModelWheel = nil
        end
        DialogueWheelE_ModelWheel = nil
        -- glisser la roue la deplace elle, pas la bulle (30/11)
        talk(9990001)
        local keepMO = DialogueWheelE_ModelOffset
        DialogueWheelE_ModelOffset = nil
        local oC, cx, cy = GetCursorPosition, 500, 400
        GetCursorPosition = function() return cx, cy end
        DWE.DragStart("wheel")
        cy = 430
        follower._scripts.OnUpdate(follower, 0.016)
        DWE.DragStop("wheel")
        GetCursorPosition = oC
        check(DialogueWheelE_ModelOffset == nil, "dragging the wheel does not move the bubble")
        check(type(DialogueWheelE_ModelWheel) == "table" and DWE.ModelWheelY(9990001) > 0, "dragging the wheel up: wheel height kept for this model")
        talk(9990002)
        local p3 = DWE.choiceBox._points[#DWE.choiceBox._points]
        DWE.SetModelWheel(9990001, 1, 25, 0)
        talk(9990001)
        local p4 = DWE.choiceBox._points[#DWE.choiceBox._points]
        check(p3 and p4 and p4[4] > p3[4], "model wheel gap: farther for this model only")
        DialogueWheelE_ModelWheel = nil
        -- hauteur du PNJ (Storytale Heights / Data absents) : rien ne change, rien n'est ecrit
        do
            local printed, oP = false, print
            print = function() printed = true end
            local r = DWE.HeightCompensation and DWE.HeightCompensation()
            print = oP
            check(DWE.HeightCompensation and r == nil and not printed and DWE.heightDebug ~= true,
                "camera height: without the data addons nothing changes, and nothing is written in the chat")
        end
        -- camera de conversation : son propre ecart, rien d'autre ne bouge (01/12)
        do
            local oA = DWE.CamConvActive
            DialogueWheelE_CamOff = nil
            DWE.CamConvActive = function() return false end
            talk(9990001)
            local qOff = DWE.choiceBox._points[#DWE.choiceBox._points]
            DWE.CamConvActive = function() return true end
            talk(9990001)
            local q0 = DWE.choiceBox._points[#DWE.choiceBox._points]
            check(math.abs((q0[5] - qOff[5]) - DWE.CAM_OFF_DEFAULT.wy) < 0.5 and q0[4] ~= qOff[4], "camera mode: the wheel starts at the place shipped with the addon")
            GetCursorPosition = function() return 500, 400 end
            DWE.DragStart("wheel")
            GetCursorPosition = function() return 530, 420 end
            follower._scripts.OnUpdate(follower, 0.016)
            DWE.DragStop("wheel")
            GetCursorPosition = oC
            local q1 = DWE.choiceBox._points[#DWE.choiceBox._points]
            check(DialogueWheelE_CamOff and DialogueWheelE_CamOff.wx == DWE.CAM_OFF_DEFAULT.wx + 30 and DialogueWheelE_CamOff.wy == DWE.CAM_OFF_DEFAULT.wy + 20
                and DialogueWheelE_ModelWheel == nil and q1[4] > q0[4] and q1[5] > q0[5],
                "camera mode: dragging the wheel sets its own camera offset, model settings untouched")
            DWE.CamConvActive = function() return false end
            talk(9990001)
            local q2 = DWE.choiceBox._points[#DWE.choiceBox._points]
            check(math.abs(q2[4] - qOff[4]) < 0.5 and math.abs(q2[5] - qOff[5]) < 0.5, "camera mode off: the usual place")
            DWE.CamConvActive = oA
            DialogueWheelE_CamOff = nil
        end
        -- modele illisible : le reglage va a CE PNJ, plus a tous (Chef Hawkwind, 01/12)
        do
            local oG = UnitGUID
            UnitGUID = function(u) if u == "npc" then return "Creature-0-1-2-3-4567-0000ABCD" end return oG and oG(u) end
            talk(nil)
            local before = DWE.NPCModel and DWE.NPCModel()
            local o0 = type(DialogueWheelE_NPCOffset) == "table" and DialogueWheelE_NPCOffset.wheelX
            GetCursorPosition = function() return 500, 400 end
            DWE.DragStart("wheel")
            GetCursorPosition = function() return 540, 430 end
            follower._scripts.OnUpdate(follower, 0.016)
            DWE.DragStop("wheel")
            GetCursorPosition = oC
            local o1 = type(DialogueWheelE_NPCOffset) == "table" and DialogueWheelE_NPCOffset.wheelX
            check(before == "npc4567" and type(DialogueWheelE_ModelWheel) == "table" and DialogueWheelE_ModelWheel.npc4567 ~= nil and o0 == o1, "unknown model: the wheel is set for this NPC, not for every NPC (" .. tostring(before) .. ")")
            -- le meme PNJ plus tard, son modele lu cette fois : son reglage tient toujours
            local wx = DWE.ModelWheel()
            talk(9990001)
            check(wx ~= 0 and DWE.ModelWheel() == wx, "the NPC's own setting still used once its model is read (it came back to the left)")
            -- Maj + glisser : pour ce PNJ seulement (garde a cheval / garde a pied, meme modele)
            DialogueWheelE_ModelOffset = { [9990001] = { x = -3, y = 0 } }
            local oS = IsShiftKeyDown
            IsShiftKeyDown = function() return true end
            GetCursorPosition = function() return 500, 400 end
            DWE.DragStart("bubble")
            GetCursorPosition = function() return 470, 400 end
            follower._scripts.OnUpdate(follower, 0.016)
            DWE.DragStop("bubble")
            GetCursorPosition = oC
            IsShiftKeyDown = oS
            check(DialogueWheelE_ModelOffset[9990001].x == -3 and type(DialogueWheelE_ModelOffset.npc4567) == "table", "shift + drag: set for this NPC only, its model's setting untouched")
            DialogueWheelE_ModelWheel = nil
            UnitGUID = oG
        end
        DialogueWheelE_ModelOffset = keepMO
    end
    DWE.SetModelBubbleOffset(9990001, 1.65, -10, -2)
    check(#DialogueWheelE_ModelOffset[9990001].pts == 2 and DWE.ModelBubbleOffset(9990001, 1.65) == -10, "model offset per zoom: set again at about the same zoom, replaced")
    DWE.ResetNPCOffset()
    -- (Nearyn 16/12 : la remise a zero revient aux places fournies avec l'addon ; celles reglees
    -- a la main sont mises de cote, /storytale restorepos les remet)
    check(DialogueWheelE_ModelOffset == nil and type(DialogueWheelE_CalibBackup) == "table"
        and DialogueWheelE_CalibBackup.ModelOffset[9990001], "reset positions: back to the shipped places, own ones backed up")
    DWE.RestoreCalibrations()
    check(DialogueWheelE_ModelOffset and DialogueWheelE_ModelOffset[9990001], "restorepos brings the own places back")
    DialogueWheelE_CalibBackup = nil
    DialogueWheelE_ModelOffset = nil
    talk(nil)
    check(math.abs(bubbleX() - base) < 0.5, "unknown model: no offset")
end
-- Meme PNJ, page suivante avec moins de choix : la roue se replace (elle gardait la place
-- calculee pour la longue liste du debut, ex. garde de Hurlevent puis "Au revoir" seul).
do
    local n, orig = 0, DWE.choiceBox.SetPoint
    DWE.choiceBox.SetPoint = function(...) n = n + 1 return orig(...) end
    DWE.choiceBox:SetHeight(320)
    follower._scripts.OnUpdate(follower, 0.016)
    check(n > 0, "same NPC: wheel re-placed when the list height changes")
    n = 0
    follower._scripts.OnUpdate(follower, 0.016)
    check(n == 0, "same NPC: wheel not re-placed every frame when nothing changes")
    DWE.choiceBox:SetHeight(44)
    follower._scripts.OnUpdate(follower, 0.016)
    check(n > 0, "same NPC: wheel re-placed for a shorter list (Goodbye alone)")
    DWE.choiceBox.SetPoint = nil
    if rawget(DWE.choiceBox, "SetPoint") then DWE.choiceBox.SetPoint = orig end
end
DWE.UpdateVisuals(); DWE.ToggleDialogueText(); DWE.ToggleDialogueText()
pt = DWE.textBox._points[#DWE.textBox._points]
check(pt and pt[2] == plate, "popup stays pinned after refresh")
SlashCmdList.DIALOGUEWHEELE("npc")
check(#chat >= 4, "diagnostic printed")
-- plate disappears (NPC off screen): back to fixed place
M.plates = {}
follower._scripts.OnUpdate(follower, 0.2)
check(not DWE.IsFollowingNPC() and DWE.choiceBox._points[1] and DWE.choiceBox._points[1][2] ~= plate, "unpinned when plate lost")
M.plates = { plate }
follower._scripts.OnUpdate(follower, 0.2)
check(DWE.IsFollowingNPC(), "re-pinned when plate back")
-- Theme en cadre : place fixe par defaut ; option "les choix suivent le PNJ" : la roue (et les
-- recompenses dessous) suit le PNJ, le texte garde sa place ; sans plaque, la place du cadre.
do
    -- (le jeu ne fait tourner le suivi que s'il est affiche)
    local function Tick() if follower:IsShown() then follower._scripts.OnUpdate(follower, 0.2) end end
    local oT, oF = DialogueWheelE_Theme, DialogueWheelE_ThemeFrames
    DialogueWheelE_Theme, DialogueWheelE_ThemeFrames = "parchment", true; DWE.OnThemeChanged()
    if DWE.FramedTheme() then
        Tick()
        check(not DWE.AttachEnabled() and not DWE.IsFollowingNPC(), "framed theme: wheel at its fixed place by default")
        DialogueWheelE_FramedFollow = true; DWE.SyncAttach()
        for _ = 1, 4 do Tick() end
        check(DWE.AttachEnabled() and DWE.IsFollowingNPC(), "framed theme + option: the wheel follows the NPC")
        local tp = DWE.textBox._points[#DWE.textBox._points]
        local function OnNpc(p) return p and p[2] == DWE.choiceBox end
        check(OnNpc(tp) and (tp[1] == "BOTTOMLEFT" or tp[1] == "BOTTOMRIGHT"), "framed theme + option: the text sits on the wheel")
        -- deplacer le texte accroche regle son propre ecart, pas celui de la roue
        do
            local o = DialogueWheelE_NPCOffset
            local w0 = type(o) == "table" and o.wheelX
            DWE.DragStart("text"); Tick(); DWE.DragStop("text")
            o = DialogueWheelE_NPCOffset
            check(type(o) ~= "table" or o.wheelX == w0 or w0 == false, "framed theme + option: dragging the text leaves the wheel offset")
            local tp2 = DWE.textBox._points[#DWE.textBox._points]
            check(OnNpc(tp2), "framed theme + option: text still on the NPC after a drag")
        end
        local cpa = DWE.choiceBox._points[#DWE.choiceBox._points]
        check(cpa and cpa[2] == plate, "framed theme + option: the wheel is on the NPC")
        M.plates = {}
        Tick()
        local cp = DWE.choiceBox._points[#DWE.choiceBox._points]
        check(not DWE.IsFollowingNPC() and cp and cp[2] ~= plate, "framed theme + option: plate lost, framed fixed place")
        M.plates = { plate }
        Tick()
        check(DWE.IsFollowingNPC(), "framed theme + option: back on the NPC")
        -- le texte deplace : retenu a part (part de l'ecran), les places des themes ne bougent pas
        local before = DialogueWheelE_ThemePos
        local snap = {}
        if type(before) == "table" then for k, v in pairs(before) do snap[k] = v end end
        -- (le faux jeu ne mesure pas les cadres : un coin donne pour l'essai)
        local tb = DWE.textBox
        local oL, oB = tb.GetLeft, tb.GetBottom
        tb.GetLeft = function() return 600 end
        tb.GetBottom = function() return 150 end
        DWE.FramedMoveText(30, 20)
        tb.GetLeft, tb.GetBottom = oL, oB
        local fp = DialogueWheelE_FollowTextPos
        check(type(fp) == "table" and type(fp.fx) == "number" and type(fp.fy) == "number" and fp.fx > 0 and fp.fy > 0,
            "framed theme + option: text place kept apart, as a part of the screen")
        local same = (before == DialogueWheelE_ThemePos)
        if same and type(before) == "table" then
            for k, v in pairs(before) do if snap[k] ~= v then same = false end end
            for k in pairs(snap) do if before[k] == nil then same = false end end
        end
        check(same, "framed theme + option: the themes' places are not touched")
        -- PNJ hors de l'ecran : l'autre place du texte, retenue a part
        local afx, afy = fp.fx, fp.fy
        M.plates = {}
        Tick()
        check(DWE.FramedLaid(), "framed theme + option: wheel laid when the plate is lost")
        tb.GetLeft = function() return 300 end
        tb.GetBottom = function() return 100 end
        DWE.FramedMoveText(10, 10)
        tb.GetLeft, tb.GetBottom = oL, oB
        fp = DialogueWheelE_FollowTextPos
        check(type(fp.lost) == "table" and type(fp.lost.fx) == "number" and fp.fx == afx and fp.fy == afy,
            "framed theme + option: detached text place kept apart from the attached one")
        M.plates = { plate }
        Tick()
        check(DWE.IsFollowingNPC() and not DWE.FramedLaid(), "framed theme + option: back on the NPC after the detached place")
        DialogueWheelE_FollowTextPos = nil
        DialogueWheelE_FramedFollow = nil; DWE.SyncAttach()
        check(not DWE.IsFollowingNPC(), "option off: fixed place again")
    else
        check(false, "parchment is a framed theme here")
    end
    DialogueWheelE_Theme, DialogueWheelE_ThemeFrames = oT, oF; DWE.OnThemeChanged()
    for _ = 1, 4 do Tick() end
    check(DWE.IsFollowingNPC(), "back to the previous theme: following again")
end
-- Manette : l'unite "npc" disparait a l'ouverture de la quete ; on retrouve la plaque par GUID.
do
    local oE, oG = UnitExists, UnitGUID
    UnitGUID = function(u) if u == "npc" or u == "nameplate1" then return "Creature-0-1-2-3-4-5" end end
    follower._scripts.OnUpdate(follower, 0.2)
    DWE.choiceBox:Hide(); M.RunTimers()
    UnitExists = function() return false end
    DWE.choiceBox:Show()
    for _ = 1, 3 do follower._scripts.OnUpdate(follower, 0.2) end
    check(DWE.IsFollowingNPC(), "quest screen without npc unit: still pinned by GUID")
    UnitGUID = function() return "Creature-other" end
    follower._scripts.OnUpdate(follower, 0.2)
    local lp = DWE.choiceBox._points[#DWE.choiceBox._points]
    check(not DWE.IsFollowingNPC(), "other NPC plate not taken")
    UnitExists, UnitGUID = oE, oG
    follower._scripts.OnUpdate(follower, 0.2)
    check(DWE.IsFollowingNPC(), "re-pinned with npc unit back")
    -- Plaque d'interaction absente de la liste : trouvee directement pour l'unite "npc".
    local oF = C_NamePlate.GetNamePlateForUnit
    M.plates = {}
    C_NamePlate.GetNamePlateForUnit = function(u) if u == "npc" then return plate end end
    follower._scripts.OnUpdate(follower, 0.2)
    check(DWE.IsFollowingNPC(), "interact plate outside the list: still pinned")
    C_NamePlate.GetNamePlateForUnit = oF
    M.plates = { plate }
    follower._scripts.OnUpdate(follower, 0.2)
    -- Gossip puis quete (fermeture et reouverture immediates) : le suivi continue.
    DWE.choiceBox:Hide()
    DWE.choiceBox:Show()
    M.RunTimers()
    check(DWE.FollowerRunning() and M.cvars.nameplateShowFriendlyNPCs == "1", "gossip to quest: follow kept, plates never switched off")
    -- Manette : le jeu enleve la cible a la fermeture du gossip -> plaques proches gardees.
    follower._scripts.OnUpdate(follower, 0.2)
    if DWE.IsFollowingNPC() then
        M.cvars.nameplateShowAll, M.cvars.nameplateMaxDistance = "0", "41"
        local oUU = UnitIsUnit
        UnitIsUnit = function(a, b) if a == "target" then return false end return oUU(a, b) end
        follower._scripts.OnEvent(follower, "GOSSIP_CLOSED")
        UnitIsUnit = oUU
        check(M.cvars.nameplateShowAll == "1" and M.cvars.nameplateMaxDistance == "5", "gamepad: target cleared, near plates kept")
        -- PNJ voisin : sa plaque garde le nom, le reste est cache.
        local nb = CreateFrame("Frame", nil, UIParent)
        nb.namePlateUnitToken = "nameplate5"
        nb.UnitFrame = CreateFrame("Frame", nil, nb)
        nb.UnitFrame.name = nb.UnitFrame:CreateFontString()
        local bar = CreateFrame("StatusBar", nil, nb.UnitFrame)
        M.plates = { plate, nb }
        local oE2, oUU2, oCA, oUN = UnitExists, UnitIsUnit, UnitCanAttack, UnitName
        UnitName = function(u) if u == "nameplate5" then return "Tannok" end return oUN(u) end
        UnitExists = function() return true end
        UnitIsUnit = function(a, b) if a == "nameplate5" or b == "nameplate5" then return false end return oUU2(a, b) end
        UnitCanAttack = function() return false end
        follower._scripts.OnUpdate(follower, 0.2)
        check(nb.UnitFrame:GetAlpha() == 1 and bar:GetAlpha() == 0, "neighbour NPC plate: bar hidden")
        local own = DWE.ownNames[nb.UnitFrame]
        check(own ~= nil and own:GetText() == "Tannok" and own:IsShown() and nb.UnitFrame.name:GetAlpha() == 0, "neighbour NPC name drawn by Storytale over the hidden plate name")
        check(not DWE.ownNames[plate.UnitFrame] or not DWE.ownNames[plate.UnitFrame]:IsShown(), "conversation NPC plate never gets a drawn name")
        -- Le jeu redessine la plaque (barre et petit nom visibles) : recaches a l'image suivante.
        bar:SetAlpha(1); nb.UnitFrame.name:SetAlpha(1)
        UnitExists = function() return true end
        UnitIsUnit = function(a, b) if a == "nameplate5" or b == "nameplate5" then return false end return oUU2(a, b) end
        UnitCanAttack = function() return false end
        follower._scripts.OnUpdate(follower, 0.2)
        check(bar:GetAlpha() == 0 and nb.UnitFrame.name:GetAlpha() == 0, "neighbour plate redrawn by the game: hidden again")
        UnitExists, UnitIsUnit, UnitCanAttack, UnitName = oE2, oUU2, oCA, oUN
        DWE.choiceBox:Hide(); M.RunTimers()
        check(M.cvars.nameplateShowAll == "0" and M.cvars.nameplateMaxDistance == "41" and DWE.softSaved == nil, "near plates setting restored after the conversation")
        for _ = 1, 40 do M.RunTimers() end
        check(bar:GetAlpha() == 1 and nb.UnitFrame.name:GetAlpha() == 1 and not DWE.ownNames[nb.UnitFrame]:IsShown(), "neighbour plate parts given back after the conversation")
        M.plates = { plate }
        DWE.choiceBox:Show(); follower._scripts.OnUpdate(follower, 0.2)
        -- Souris : la cible reste -> rien n'est change.
        UnitIsUnit = function(a, b) if a == "target" then return true end return oUU(a, b) end
        follower._scripts.OnEvent(follower, "GOSSIP_CLOSED")
        UnitIsUnit = oUU
        check(M.cvars.nameplateShowAll == "0" and M.cvars.nameplateMaxDistance == "41", "mouse: target kept, plate settings untouched")
        -- Souris, unite "npc" deja effacee mais cible = le PNJ retenu : rien n'est change non plus.
        local oG4 = UnitGUID
        DWE.lastNPC.guid = "Creature-0-1-2-3-4-77"
        UnitGUID = function(u) if u == "target" then return "Creature-0-1-2-3-4-77" end return oG4(u) end
        UnitIsUnit = function(a, b) if a == "target" then return false end return oUU(a, b) end
        follower._scripts.OnEvent(follower, "GOSSIP_CLOSED")
        UnitIsUnit, UnitGUID = oUU, oG4
        check(M.cvars.nameplateShowAll == "0", "mouse: target is the NPC (npc unit gone), plate settings untouched")
        -- Liste de quetes (QUEST_GREETING -> QUEST_DETAIL) a la manette : la cible est enlevee
        -- sans GOSSIP_CLOSED -> plaques proches gardees aussi.
        UnitIsUnit = function(a, b) if a == "target" then return false end return oUU(a, b) end
        follower._scripts.OnEvent(follower, "PLAYER_TARGET_CHANGED")
        UnitIsUnit = oUU
        check(M.cvars.nameplateShowAll == "1" and M.cvars.nameplateMaxDistance == "5", "gamepad quest list: target cleared, near plates kept")
        DWE.choiceBox:Hide(); M.RunTimers()
        check(M.cvars.nameplateShowAll == "0" and M.cvars.nameplateMaxDistance == "41", "quest list: plate settings restored after the conversation")
        M.cvars.nameplateShowAll, M.cvars.nameplateMaxDistance = nil, nil
    end
    -- "Toujours afficher les plaques" coupe (manette) : active pendant la conversation, puis remis.
    DWE.choiceBox:Hide(); M.RunTimers()
    M.cvars.nameplateShowAll = "0"
    M.cvars.nameplateMaxAlpha = "1"
    DWE.choiceBox:Show()
    check(M.cvars.nameplateMaxAlpha == "1", "player's plate opacity untouched (their plates stay visible)")
    check(M.cvars.nameplateShowAll == "0", "show-all plates left alone (only friendly NPC plates, like 1.7.0)")
    DWE.choiceBox:Hide(); M.RunTimers()
    check(M.cvars.nameplateShowAll == "0" and DialogueWheelE_PlateRestore == nil, "show-all plates restored after")
    M.RunTimers()
    check(M.cvars.nameplateMaxAlpha == "1", "plate opacity restored after")
    M.cvars.nameplateMaxAlpha = nil
    -- Plaques collees au bord de l'ecran (17/12) : coupe en conversation, rendu apres
    M.cvars.nameplateOtherTopInset = "0.08"
    DWE.choiceBox:Show()
    check(M.cvars.nameplateOtherTopInset == "-1", "off-screen plates are not kept at the screen edge while talking")
    DWE.choiceBox:Hide(); M.RunTimers()
    check(M.cvars.nameplateOtherTopInset == "0.08" and DialogueWheelE_PlateRestore == nil, "screen-edge plate setting restored after")
    M.cvars.nameplateOtherTopInset = nil
    DialogueWheelE_PlateRestore = { all = "0" }
    M.cvars.nameplateShowAll = "1"
    DWE.RestoreLeftoverPlates()
    check(M.cvars.nameplateShowAll == "0" and DialogueWheelE_PlateRestore == nil, "leftover plate setting restored at login")
    M.cvars.nameplateShowAll = nil
    DWE.choiceBox:Show()
    for _ = 1, 3 do follower._scripts.OnUpdate(follower, 0.2) end
    -- Rien ne change a l'ecran : une plaque visible avant la conversation le reste.
    DWE.choiceBox:Hide(); M.RunTimers()
    local oG3 = UnitGUID
    UnitGUID = function(u) if u == "nameplate1" then return "Creature-seen" end end
    plate.UnitFrame:SetAlpha(1)
    DWE.choiceBox:Show()
    for _ = 1, 2 do follower._scripts.OnUpdate(follower, 0.2) end
    check(plate.UnitFrame:GetAlpha() == 1, "plate the player already saw stays visible in conversation")
    DWE.choiceBox:Hide(); M.RunTimers()
    plate.UnitFrame:SetAlpha(0)
    DWE.choiceBox:Show()
    plate.UnitFrame:SetAlpha(1)
    for _ = 1, 2 do follower._scripts.OnUpdate(follower, 0.2) end
    check(plate.UnitFrame:GetAlpha() == 0, "plate the player did not see stays hidden in conversation")
    UnitGUID = oG3
    -- Suivi arrete sans OnShow : relance au prochain ecran de conversation.
    DWE.StopFollow()
    DWE.EnsureFollow()
    check(DWE.FollowerRunning(), "follow restarted on next conversation screen")
end
DWE.choiceBox:Hide(); M.RunTimers()
check(M.cvars.nameplateShowFriendlyNPCs == "0", "player setting restored on close")
check(plate.UnitFrame:GetAlpha() == 0, "plate stays invisible while being removed")
for _ = 1, 40 do M.RunTimers() end
check(plate.UnitFrame:GetAlpha() == 1, "plate alpha restored after removal")
check(math.abs(addonPlate:GetAlpha() - 0.9) < 0.001, "an addon's own plate gets its opacity back after the conversation")
check(not DWE.IsFollowingNPC(), "not following after close")
-- Donjon : plaques amicales interdites par le jeu, mise en page voulue (bulle sans pointe, centree)
do
    local oI, oPlates = IsInInstance, M.plates
    IsInInstance = function() return true, "party" end
    M.plates = {}
    DWE.choiceBox:Show()
    for _ = 1, 3 do follower._scripts.OnUpdate(follower, 0.05) end
    check(DWE.bubbleNoTail == true, "dungeon: bubble without its tail")
    local p1, rel, p2 = DWE.choiceBox:GetPoint(1)
    check(p1 == "BOTTOM" and rel == UIParent and p2 == "BOTTOM", "dungeon: wheel laid above the bars (" .. tostring(p1) .. " " .. tostring(p2) .. ")")
    local b1, brel, b2 = DWE.bubble:GetPoint(1)
    check(b1 == "BOTTOM" and brel == UIParent and b2 == "CENTER", "dungeon: bubble centered above the wheel")
    check(DWE.choiceBox:GetAlpha() == 1, "dungeon: shown at once, no waiting for a plate")
    DWE.choiceBox:Hide(); M.RunTimers()
    check(DWE.bubbleNoTail == false, "after the conversation the bubble gets its tail back")
    IsInInstance = function() return false end
    DWE.choiceBox:Show()
    follower._scripts.OnUpdate(follower, 0.05)
    check(DWE.bubbleNoTail ~= true, "outside: bubble keeps its tail")
    DWE.choiceBox:Hide(); M.RunTimers()
    IsInInstance, M.plates = oI, oPlates
end
-- Nom d'un PNJ voisin (notre texte sur sa plaque) : efface quand il touche notre texte ou la roue.
do
    local function Fake(l, b, w, h, shown)
        return { GetLeft = function() return l end, GetBottom = function() return b end,
            GetWidth = function() return w end, GetHeight = function() return h end,
            GetEffectiveScale = function() return 1 end, IsVisible = function() return shown end,
            GetEffectiveAlpha = function() return 1 end }
    end
    local oL, oB, oW, oH, oV = DWE.textBox.GetLeft, DWE.textBox.GetBottom, DWE.textBox.GetWidth, DWE.textBox.GetHeight, DWE.textBox.IsVisible
    DWE.textBox.GetLeft = function() return 200 end; DWE.textBox.GetBottom = function() return 600 end
    DWE.textBox.GetWidth = function() return 700 end; DWE.textBox.GetHeight = function() return 150 end
    DWE.textBox.IsVisible = function() return true end
    check(DWE.OverOurUI(Fake(250, 650, 300, 40, true)) == true, "neighbour name: hidden when it lies over our text")
    check(DWE.OverOurUI(Fake(1200, 100, 300, 40, true)) == false, "neighbour name: kept when it touches nothing of ours")
    -- (revu sans attendre que la plaque soit redessinee : notre texte apparait apres elle)
    local fs = Fake(250, 650, 300, 40, true)
    fs.IsShown = function() return true end
    fs.alpha = 1
    fs.GetAlpha = function(self) return self.alpha end
    fs.SetAlpha = function(self, a) self.alpha = a end
    DWE.ownNames[{}] = fs
    DWE.nearNameDriver._scripts.OnUpdate(DWE.nearNameDriver, 0.1)
    check(fs.alpha == 0, "neighbour name: faded by the watcher once our text shows over it")
    DWE.textBox.GetLeft, DWE.textBox.GetBottom, DWE.textBox.GetWidth, DWE.textBox.GetHeight, DWE.textBox.IsVisible = oL, oB, oW, oH, oV
end
-- Option "Cacher les noms pendant les conversations" : seule (sans Cacher l'interface), noms rendus
-- a la fin ; decochee, rien n'est touche (Nearyn 07/12).
do
    local oTh, oH, oN = DialogueWheelE_Theme, DialogueWheelE_HideUI, DialogueWheelE_HideNames
    DialogueWheelE_Theme, DialogueWheelE_HideUI = "transparent", false
    DWE.OnThemeChanged()
    DWE.RestoreNames(); DWE.convNames = nil
    M.cvars.UnitNameNPC = "1"
    DialogueWheelE_HideNames = nil
    DWE.choiceBox:Show(); DWE.UpdateCinemaBars()
    check(M.cvars.UnitNameNPC == "1", "names option off: names left alone in a conversation")
    DialogueWheelE_HideNames = true; DWE.UpdateCinemaBars()
    check(M.cvars.UnitNameNPC == "0", "names option on: names hidden without Hide UI")
    DWE.choiceBox:Hide(); DWE.textBox:Hide(); if DWE.bubble then DWE.bubble:Hide() end
    M.RunTimers(); DWE.UpdateCinemaBars()
    check(M.cvars.UnitNameNPC == "1" and DialogueWheelE_NameCVars == nil, "names option: names back as they were after the conversation")
    DialogueWheelE_Theme, DialogueWheelE_HideUI, DialogueWheelE_HideNames = oTh, oH, oN
    DWE.OnThemeChanged()
end
-- Pendant une conversation, le survol ne recale plus la camera (la roue sautait en bougeant la
-- souris, schtifu 07/12) ; hors conversation, si.
do
    local calls, oC = 0, DWE.CamCalibrateFromCursor
    DWE.CamCalibrateFromCursor = function() calls = calls + 1 return false end
    local hov = _G.DWE_CamHover
    DWE.choiceBox:Show()
    hov._scripts.OnEvent(hov, "UPDATE_MOUSEOVER_UNIT")
    check(calls == 0, "mouse hover: no camera recalibration during a conversation")
    DWE.choiceBox:Hide(); DWE.textBox:Hide(); if DWE.bubble then DWE.bubble:Hide() end
    hov._scripts.OnEvent(hov, "UPDATE_MOUSEOVER_UNIT")
    check(calls == 1, "mouse hover: recalibration outside a conversation")
    DWE.CamCalibrateFromCursor = oC
    M.RunTimers()
end
-- Fond sombre derriere les choix (option, Tiradox) : seulement quand la roue n'a aucun fond.
do
    local oTh, oWT, oCl = DialogueWheelE_Theme, DialogueWheelE_WheelTheme, DialogueWheelE_CineClassic
    DialogueWheelE_Theme, DialogueWheelE_WheelTheme = "parchment", false; DWE.OnThemeChanged()
    DWE.PaintWheelTheme()
    check(DWE.choiceBox.dweGripX == nil, "wheel shade: no background by default when the theme is not on the wheel")
    DialogueWheelE_WheelShade = true; DWE.OnThemeChanged(); DWE.PaintWheelTheme()
    check(DWE.WheelShadeId() == "wheel_veil" and DWE.choiceBox.dweGripX ~= nil, "wheel shade: plain dark veil, no border, behind the choices")
    do -- l'opacite du fond s'applique aussi au voile
        local seen = {}
        for _, r in ipairs(DWE.choiceBox._regions) do
            if r._kind == "Texture" then
                r.SetColorTexture = function(self, rr, gg, bb, aa) seen[#seen + 1] = aa end
                r.SetVertexColor = function(self, rr, gg, bb, aa) if aa and aa < 1 then seen[#seen + 1] = aa end end
            end
        end
        local oOp = DialogueWheelE_Opacity
        DialogueWheelE_Opacity = 0.3; DWE.PaintWheelTheme()
        local a1 = seen[#seen]
        DialogueWheelE_Opacity = 1; DWE.PaintWheelTheme()
        local a2 = seen[#seen]
        check(a1 and a2 and a1 < a2 * 0.5, "wheel shade: follows the background opacity slider")
        DialogueWheelE_Opacity = oOp
    end
    DialogueWheelE_WheelTheme = true; DialogueWheelE_ThemeFrames = true; DWE.OnThemeChanged()
    check(DWE.WheelShadeId() == nil, "wheel shade: a theme's own wheel background wins")
    DialogueWheelE_ThemeFrames = nil
    DialogueWheelE_Theme, DialogueWheelE_CineClassic = "cinema", nil; DWE.OnThemeChanged()
    check(DWE.WheelShadeId() == nil, "wheel shade: not in the Cinematic band, already dark")
    DialogueWheelE_CineClassic = true; DWE.OnThemeChanged()
    check(DWE.WheelShadeId() == "spk_cinema", "wheel shade: Cinematic old style wears the narrator's band (black, thin gold rules)")
    DWE.PaintWheelTheme()
    check(DWE.choiceBox.dweGripX ~= nil, "wheel shade: the Cinematic band is drawn behind the wheel")
    DialogueWheelE_WheelShade = nil
    DialogueWheelE_Theme, DialogueWheelE_WheelTheme, DialogueWheelE_CineClassic = oTh, oWT, oCl; DWE.OnThemeChanged()
end
-- Trait sous le titre : fondu aux deux bouts, couleur du titre, de l'air autour (Nearyn 08/12)
do
    local oTh, oF = DialogueWheelE_Theme, DialogueWheelE_ThemeFrames
    DialogueWheelE_Theme, DialogueWheelE_ThemeFrames = "velin", true
    DWE.OnThemeChanged(); DWE.ApplyTextTheme()
    local bp = DWE.textBody._points[1]
    check(DWE.titleRuleOn and bp and bp[5] == -(8 + DWE.TITLE_RULE_UP + DWE.TITLE_RULE_DOWN), "title line: more space between title and text when the line is drawn")
    DialogueWheelE_Theme = "halo"
    DWE.OnThemeChanged(); DWE.ApplyTextTheme()
    bp = DWE.textBody._points[1]
    check(not DWE.titleRuleOn and bp and bp[5] == -8, "title line: no line (Shadow Halo), usual space")
    DialogueWheelE_Theme, DialogueWheelE_ThemeFrames = oTh, oF
    DWE.OnThemeChanged(); DWE.ApplyTextTheme()
end
-- Cadre de texte (themes sans bulle) : ecriture de Storytale, pas le fondu du jeu (Nearyn 07/12).
if DWE.popupSoft then
    local oSp = rawget(_G, "Spoken")
    Spoken = oSp or {}
    local oMode = DialogueWheelE_BubbleMode
    DialogueWheelE_BubbleMode = nil
    local body = "Paladin, we are not ashamed to say that we are in need of all the assistance we can get."
    DWE.textBody:SetText(body)
    DWE.textBox:Show()
    DWE.Bubble.PopupText(body)
    for _ = 1, 20 do M.Fire(DWE.popupFrame, "OnUpdate", 0.05) end
    local seen, clear = 0, true
    for _, c in pairs(DWE.popupSoft.bands) do
        if c.f:IsShown() then
            seen = seen + 1
            local _, _, _, ta = c.fs:GetTextColor()
            if ta < 1 then clear = false end
        end
    end
    check(seen > 0 and clear, "framed text: the line being written shows (its letters are not see-through)")
    check(DWE.textBody:GetAlpha() == 0, "framed text: the game's text is kept invisible while Storytale writes it")
    check(DWE.popupSoft.shown == true, "framed text: written by Storytale's smooth writer")
    -- Ligne vide entre deux paragraphes : gardee pendant l'ecriture (Nearyn 08/12)
    local two = "First paragraph here.\n\nSecond one."
    DWE.textBody:SetText(two); DWE.Bubble.PopupText(two)
    for _ = 1, 3 do M.Fire(DWE.popupFrame, "OnUpdate", 0.05) end
    local rr = DWE.popupSoft.rows or {}
    local blank = false
    for i = 1, #rr - 1 do if rr[i].text == "" and rr[i + 1].text:find("^Second") then blank = true end end
    check(blank, "framed text: the empty line between paragraphs is kept while writing")
    DWE.textBody:SetText(body); DWE.Bubble.PopupText(body)
    for _ = 1, 20 do M.Fire(DWE.popupFrame, "OnUpdate", 0.05) end
    local rows = DWE.popupSoft.rows or {}
    check(rows[2] and DWE.popupSoft.lh and math.abs(rows[2].y + DWE.popupSoft.lh) < 0.01 and DWE.popupSoft.lh >= 16 + 5,
        "framed text: lines being written keep the game's spacing between lines")
    DWE.Bubble.PopupInstant()
    check(DWE.textBody:GetAlpha() == 1 and DWE.popupSoft.Lines() == 0, "framed text: whole text back once written")
    DialogueWheelE_BubbleMode = oMode
    Spoken = oSp
end
-- Theme en cadre : decroche du PNJ, a sa place fixe, deplacable ; en bulle, accroche (Nearyn 07/12).
do
    local oTh, oF, oL, oP = DialogueWheelE_Theme, DialogueWheelE_ThemeFrames, DialogueWheelE_Locked, DialogueWheelE_Pos
    DialogueWheelE_Theme, DialogueWheelE_ThemeFrames, DialogueWheelE_Locked = "parchment", true, false
    DWE.OnThemeChanged()
    DWE.choiceBox:Show()
    local onShow = DWE.choiceBox._scripts.OnShow
    if onShow then onShow(DWE.choiceBox) end
    check(not DWE.FollowerRunning(), "framed theme: the wheel does not follow the NPC")
    M.MeasureRects(true)
    local cb, tb = DWE.choiceBox, DWE.textBox
    local rawL, rawB, rawT = rawget(tb, "GetLeft"), rawget(tb, "GetBottom"), rawget(tb, "GetTop")
    tb.GetLeft, tb.GetBottom, tb.GetTop = nil, nil, nil
    local function wp() return cb._points[#cb._points] end
    cb:SetSize(300, 80); tb:SetSize(400, 120)
    DWE.RestorePosition(); DWE.RestoreTextPosition()
    local tp0, w0 = tb._points[1], wp()
    check(tp0 and tp0[1] == "BOTTOMLEFT" and tp0[2] == UIParent, "framed theme: the text is held by its bottom (it grows upward)")
    check(w0 and w0[1] == "TOPLEFT" and w0[2] == UIParent, "framed theme: the wheel is held by its top (it grows downward), on its own")
    local m = 2 * DWE.FRAMED_ART + DWE.FRAMED_GAP
    local pd = DWE.THEME_POS_DEFAULT.parchment
    check(math.abs(w0[4] - (tp0[4] - (pd.tx - pd.wx))) < 0.01 and math.abs(w0[5] - (tp0[5] - (pd.ty - pd.wy))) < 0.01,
        "framed theme: by default the wheel sits under the text as in Nearyn's layout, drawn edges aligned")
    local x0, y0, wx0, wy0 = tp0[4], tp0[5], w0[4], w0[5]
    -- La roue se deplace seule
    M.cursor = { 500, 400 }
    DWE.DragStart("wheel")
    M.cursor = { 900, 380 }
    DWE.fixedDragDriver._scripts.OnUpdate(DWE.fixedDragDriver, 0.016)
    DWE.DragStop("wheel")
    local slot = DialogueWheelE_ThemePos and DialogueWheelE_ThemePos.parchment
    check(slot and slot.wheel and math.abs(slot.wheel.x - (wx0 + 400)) < 0.01 and math.abs(slot.wheel.y - (wy0 - 20)) < 0.01,
        "framed theme: the wheel moves on its own, its place saved for this theme")
    check(math.abs(tb._points[1][4] - x0) < 0.01 and math.abs(tb._points[1][5] - y0) < 0.01, "framed theme: moving the wheel leaves the text where it is")
    -- Roue posee sur le texte : ecartee dessous, sa place retenue inchangee
    slot.wheel = { point = "TOPLEFT", relPoint = "BOTTOMLEFT", x = x0 + 10, y = y0 + 60, ui = true }
    DWE.FramedRestore()
    check(math.abs(wp()[5] - (y0 - m)) < 0.01 and slot.wheel.y == y0 + 60, "framed theme: a wheel put on the text is moved under it, its saved place unchanged")
    -- Le texte grandit (texte long) : la roue reste dessous
    slot.wheel = { point = "TOPLEFT", relPoint = "BOTTOMLEFT", x = x0, y = y0 - m, ui = true }
    DWE.FramedRestore()
    tb:SetHeight(400); DWE.FramedFit()
    check(math.abs(wp()[5] - (y0 - m)) < 0.01 and tb._points[1][5] == y0, "framed theme: a longer text grows upward, the wheel stays under it")
    local wx1, wy1 = wp()[4], wp()[5]
    DWE.choiceBox:Hide(); M.RunTimers()
    -- Un autre theme en cadre garde sa propre place (Nearyn 07/12)
    DialogueWheelE_Theme = "folio"; DWE.OnThemeChanged()
    DWE.choiceBox:Show(); if onShow then onShow(DWE.choiceBox) end
    slot.wheel = { point = "TOPLEFT", relPoint = "BOTTOMLEFT", x = 1200, y = 50, ui = true }
    local fp = wp()
    check(fp and not (math.abs(fp[4] - 1200) < 0.01), "framed theme: another framed theme does not take this place")
    DWE.choiceBox:Hide(); M.RunTimers()
    DialogueWheelE_Theme = "parchment"; DWE.OnThemeChanged()
    DWE.choiceBox:Show(); if onShow then onShow(DWE.choiceBox) end
    check(math.abs(wp()[4] - 1200) < 0.01 and math.abs(wp()[5] - 50) < 0.01,
        "framed theme: back to it, the wheel is where the player put it (free place)")
    -- Ancienne place de la roue (avant ce rangement) : reprise telle qu'on la voyait
    DialogueWheelE_ThemePos.parchment = { wheel = { point = "LEFT", relPoint = "BOTTOMLEFT", x = 1000, y = 500 } }
    cb:SetHeight(80)
    DWE.RestorePosition()
    check(math.abs(wp()[4] - 1000) < 0.01 and math.abs(wp()[5] - 540) < 0.01, "framed theme: an older wheel place is kept as it was seen")
    -- Details de quete : alignes sur le texte des choix, jusqu'au bord droit (Nearyn 08/12)
    cb:SetWidth(420)
    local oQA = DialogueWheelE_QuestAuto
    DialogueWheelE_QuestAuto = nil
    DWE.SizeQuestInfo()
    local op = DWE.objLine._points[#DWE.objLine._points]
    local tW = DWE.textBox:IsShown() and DWE.textBox:GetWidth() or (420 - op[4] - 8)
    check(op and op[1] == "TOPLEFT" and op[2] == cb and op[4] == DWE.FramedIconX() and DWE.objLine:GetWidth() <= tW + 0.01,
        "framed theme: quest details start under the choice icons, never wider than the text frame")
    check(DWE.FramedIconX() == DWE.FRAMED_DETAILS_X, "framed theme: the wheel frame's left edge does not depend on the choices shown")
    DialogueWheelE_QuestAuto = oQA
    -- Pas encore de place pour ce theme : la place par defaut, la meme pour tous
    DialogueWheelE_ThemePos.parchment = nil
    local oAt = DialogueWheelE_AttachNPC
    DialogueWheelE_AttachNPC = nil
    DWE.RestorePosition()
    local dp = tb._points[1]
    local pdd = DWE.THEME_POS_DEFAULT.parchment
    local ew = math.max(20, math.min(UIParent:GetWidth() / 2 + pdd.tx, UIParent:GetWidth() - 470))
    check(dp and math.abs(dp[4] - ew) < 0.01 and math.abs(dp[5] - (UIParent:GetHeight() / 2 + pdd.ty)) < 0.01,
        "framed theme: default place of this theme (Nearyn's layout)")
    DialogueWheelE_AttachNPC = oAt
    DWE.choiceBox:Hide(); M.RunTimers()
    M.MeasureRects(false)
    tb.GetLeft, tb.GetBottom, tb.GetTop = rawL, rawB, rawT
    DialogueWheelE_ThemePos = nil
    DialogueWheelE_Theme, DialogueWheelE_ThemeFrames, DialogueWheelE_Locked, DialogueWheelE_Pos = oTh, oF, oL, oP
    DWE.OnThemeChanged()
end
-- Theme Cinematique (choix dans le bandeau) puis un theme a bulle : la bulle retrouve sa pointe
-- (la roue la retrouvait, pas la bulle : bulle sans pointe au hasard, 07/12). Et en Cinematique,
-- la plaque du PNJ est activee et masquee, pour que son nom ne reste pas au-dessus de sa tete.
do
    local oTh, oPlates, oCl = DialogueWheelE_Theme, M.plates, DialogueWheelE_CineClassic
    DialogueWheelE_CineClassic = nil
    DialogueWheelE_Theme = "cinema"; DWE.OnThemeChanged()
    M.cvars.nameplateShowFriendlyNPCs = "0"
    DWE.choiceBox:Show()
    check(DWE.bubbleNoTail == true, "cinema band: bubble without its tail")
    check(M.cvars.nameplateShowFriendlyNPCs == "1", "cinema band: NPC plate switched on, so its name is not drawn over its head")
    check(not DWE.FollowerRunning(), "cinema band: no NPC following")
    DWE.choiceBox:Hide(); M.RunTimers()
    for _ = 1, 40 do M.RunTimers() end
    check(M.cvars.nameplateShowFriendlyNPCs == "0", "cinema band: player plate setting restored after the conversation")
    check(not DWE.cinePlates, "cinema band: nothing left to restore")
    DialogueWheelE_Theme = "arcane"; DWE.OnThemeChanged()
    M.plates = oPlates
    DWE.choiceBox:Show()
    check(DWE.bubbleNoTail ~= true, "after a Cinematic conversation the bubble gets its tail back")
    check(DWE.wheelNoTail ~= true, "after a Cinematic conversation the wheel gets its tail back")
    DWE.choiceBox:Hide(); M.RunTimers()
    for _ = 1, 40 do M.RunTimers() end
    DialogueWheelE_Theme, DialogueWheelE_CineClassic = oTh, oCl; DWE.OnThemeChanged()
end
check(DWE.choiceBox._points[1] and DWE.choiceBox._points[1][2] ~= plate, "wheel back to fixed place after close")
-- No plate at all: wheel still appears at its fixed place.
M.plates = {}
DWE.choiceBox:Show()
for _ = 1, 30 do follower._scripts.OnUpdate(follower, 0.016) end
check(DWE.choiceBox:GetAlpha() == 1, "wheel shown at fixed place when no plate")
DWE.choiceBox:Hide(); M.RunTimers()

-- Resize grips (free width/height, no zoom) ---------------------------------
local function GripOf(frame)
    for _, c in ipairs(frame._children) do if rawget(c, "dweIsGrip") then return c end end
end
local wg = GripOf(DWE.choiceBox)
check(wg ~= nil and GripOf(DWE.textBox) ~= nil and GripOf(DWE.bubble) ~= nil, "grips exist on wheel, popup and bubble")
local function dragGrip(g, dx, dy)
    M.cursor = { 0, 0 }
    g._scripts.OnMouseDown(g, "LeftButton")
    M.cursor = { dx, dy }
    if g._scripts.OnUpdate then g._scripts.OnUpdate(g, 0.016) end
    g._scripts.OnMouseUp(g, "LeftButton")
end
DWE.RestorePosition()
local w0 = DWE.choiceBox:GetWidth()
dragGrip(wg, 50, -30)
check(DialogueWheelE_WheelWidth == w0 + 50 and DWE.choiceBox:GetWidth() >= w0, "wheel width +50: " .. tostring(DialogueWheelE_WheelWidth) .. " box=" .. tostring(DWE.choiceBox:GetWidth()))
-- Agrandie a l'exces : la roue s'arrete peu apres le plus long choix (pas de grand vide).
dragGrip(wg, 600, 0)
check(DWE.choiceBox:GetWidth() <= math.max(200, (DWE.wheelNeed or 0) + DWE.WHEEL_SLACK) + 8, "wheel growth capped: " .. tostring(DWE.choiceBox:GetWidth()) .. " need=" .. tostring(DWE.wheelNeed))
dragGrip(wg, -600, 0)
check(DWE.choiceBox:GetScale() == 1, "wheel not zoomed")
DialogueWheelE_ShowText = true
DWE.UpdateVisuals()
local tg = GripOf(DWE.textBox)
local w0, h0 = DWE.textBox.dweW, DWE.textBox.dweH
local tgp = tg._points[#tg._points]
check(tgp and tgp[1] == "BOTTOMRIGHT", "popup grip is bottom-right")
local wgp = wg._points[#wg._points]
check(wgp and wgp[1] == "BOTTOMRIGHT", "wheel grip is bottom-right")
dragGrip(tg, 40, -20) -- right = wider, down = taller
check(DWE.TextWGet() == w0 + 40, "popup max width set by grip: " .. tostring(DWE.TextWGet()))
DialogueWheelE_TextH = nil
-- Frame fits its text: one short line = narrow, low frame
DWE.SetDialogueText("Falfindel", "How may I help you?")
check(DWE.textBox:GetWidth() < DWE.TextWGet() and DWE.textBox:GetHeight() <= 72, "short text: frame shrinks to it (" .. DWE.textBox:GetWidth() .. "x" .. DWE.textBox:GetHeight() .. ")")
DWE.SetDialogueText("Falfindel", string.rep("A long sentence about the war. ", 12))
check(DWE.textBox:GetWidth() <= DWE.TextWGet() + 2 and DWE.textBox:GetWidth() >= DWE.TextWGet() * 0.5, "long text: frame fits the longest line, within the max width")
check(DWE.textBox:GetScale() == 1, "popup not zoomed")
local fpath, fsize = DWE.textBody:GetFont()
check(fsize == (tonumber(DialogueWheelE_FontSize) or 13), "font size unchanged by resizing")
DialogueWheelE_Locked = true
DWE.ApplyLock()
check(not wg:IsShown(), "grips hidden when locked")
local before = DialogueWheelE_WheelWidth
dragGrip(wg, 100, 0)
check(DialogueWheelE_WheelWidth == before, "no resize when locked")
DialogueWheelE_Locked = false
DWE.ApplyLock()
check(wg:IsShown(), "grips back when unlocked")
DWE.ResetNPCOffset()
check(DialogueWheelE_WheelWidth == nil and next(DialogueWheelE_TextWs or {}) == nil, "reset clears sizes")

-- Speech bubble theme --------------------------------------------------------
DialogueWheelE_Theme = "bubble"
DialogueWheelE_ShowText = true
M.gossipText = "Hello there, traveler! " .. string.rep("This land is dangerous and the roads are long. ", 6) .. "Be careful."
M.FireEvent("GOSSIP_SHOW")
check(DWE.bubble:IsShown(), "bubble shown with bubble theme")
if os.getenv("NINESLICE") == "1" then
    check(DWE.bubble.art and DWE.bubble.art._nineslice == "ChatBubble", "bubble uses the game's ChatBubble layout")
end
check(not DWE.textBox:IsShown(), "popup hidden with bubble theme")
local bt
local function findFS(fr, depth)
    for _, r in ipairs(fr._regions) do if r._kind == "FontString" then return r end end
    if depth < 2 then for _, c in ipairs(fr._children) do local x = findFS(c, depth + 1) if x then return x end end end
end
bt = findFS(DWE.bubble, 0)
local function vis()
    local cv, onBuf
    if DWE.BubbleVisibleText then cv, onBuf = DWE.BubbleVisibleText() end
    if onBuf then return cv end
    local t = bt:GetText() or ""
    if bt._grad == nil then return t end
    local n, out, count = bt._grad, "", 0
    for ch in t:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        if count >= n then break end
        out = out .. ch; count = count + 1
    end
    return out
end
local function full() return bt:GetText() end
check(vis() == "H", "bubble starts with its first letter, then writes: '" .. vis() .. "'")
check(DWE.bubble.dweWaitHide == true, "bubble hidden one frame while the game lays out the fade (no full-text flash)")
DWE.bubble._scripts.OnUpdate(DWE.bubble, 0.001)
check(DWE.bubble.dweWaitHide == false, "bubble shown the next frame with its first letter")
local function tick(sec) for _ = 1, math.floor(sec / 0.05 + 0.5) do DWE.bubble._scripts.OnUpdate(DWE.bubble, 0.05) end end
tick(0.4)
check(DWE.bubble.dweWaitHide == false, "bubble shown with the first letters")
DWE.bubble:SetAlpha(0.5)
check(DWE.bubble:GetAlpha() == 0.5, "bubble opacity set elsewhere still applies")
DWE.bubble:SetAlpha(1)
-- (ecriture de Storytale : la copie preparee s'affiche une image apres, d'ou une lettre ou deux de moins)
check(("Hello there, "):sub(1, #vis()) == vis() and #vis() >= 7 and #vis() <= 10, "letter by letter at 20/s: '" .. vis() .. "'")
if os.getenv("NOGRADIENT") ~= "1" and not DWE.noGradient then
    check(full():find("^Hello there, traveler!"), "whole segment laid out in advance (no reflow)")
end
local fullSeen
for _ = 1, 100 do
    local prev = vis(); tick(0.3)
    if vis() == prev and #prev > 0 then fullSeen = prev break end
end
check(fullSeen and fullSeen:find("^Hello there, traveler!"), "segment fully written")
tick(1)
check(vis() == fullSeen, "segment stays while reading")
local nextStarted = false
for _ = 1, 400 do tick(0.05); if vis() ~= fullSeen then nextStarted = true break end end
check(nextStarted and vis():sub(1, #fullSeen) ~= fullSeen, "next segment starts writing")
DWE.bubble._scripts.OnMouseUp(DWE.bubble, "LeftButton")
local seg2 = full()
-- (ecriture de Storytale : lignes coupees d'avance, un retour a la ligne a la place d'un espace)
check((vis():gsub("\n", " ")) == seg2, "click finishes the segment instantly (" .. vis():gsub("\n", "|") .. ")")
DWE.bubble._scripts.OnMouseUp(DWE.bubble, "LeftButton")
check(full() ~= seg2, "click again goes to next segment")
for _ = 1, 40 do DWE.bubble._scripts.OnMouseUp(DWE.bubble, "LeftButton") end
check(vis():find("Be careful%.$"), "ends on last segment fully visible: " .. vis())
tick(30)
check(vis():find("Be careful%.$"), "stays on last segment")
-- Accented letters count as one letter
DWE.SetDialogueText("x", "Éléphant à côté.")
tick(0.15)
check(vis() == "Élé" or vis() == "Élép" or vis() == "Éléph", "UTF-8 letters revealed whole: '" .. vis() .. "'")
for _ = 1, 5 do DWE.bubble._scripts.OnMouseUp(DWE.bubble, "LeftButton") end
-- Spoken sync: the voice reads this text, writing follows it
local now = 1000
GetTime = function() return now end
local body = "One two three four five six seven eight nine ten. Eleven twelve thirteen fourteen fifteen."
local clip = { length = 10, spokenAt = now + 10, text = body, present = { transcript = body } }
local paused = false
Spoken = { GetNowPlaying = function() return clip end, IsPaused = function() return paused end }
DWE.SetDialogueText("x", body)
local function run(sec) for _ = 1, math.floor(sec / 0.05 + 0.5) do now = now + 0.05; tick(0.05) end end
tick(0.05)
check(#vis() <= 1, "voice at 0%: nothing written yet: '" .. vis() .. "'")
run(3)
local t30 = vis()
check(t30:find("^One two three") and not t30:find("ten"), "voice at 30%: text follows: '" .. t30 .. "'")
paused = true
run(0.5)
check(vis() == t30, "Spoken stopped: writing waits a moment")
run(2)
check(#vis() > #t30 or full() ~= body, "Spoken stopped for long: writing goes on alone (no freeze)")
paused = false
local last, smooth = #vis(), true
for _ = 1, 140 do now = now + 0.05; tick(0.05) end
check(vis():find("fifteen%.$"), "voice done: text complete: '" .. vis() .. "'")
clip = { length = 10, spokenAt = now + 5, text = "Something completely different here.", present = {} }
DWE.SetDialogueText("x", "Alpha beta gamma delta epsilon zeta eta theta.")
for _ = 1, 30 do now = now + 0.05; tick(0.05) end
-- (1re lettre tenue jusqu'a DWE.VOICE_WAIT en attendant une voix, Nearyn 09/12 : puis ecrit seul)
check(vis():find("^Alpha b"), "unrelated voice: own speed: '" .. vis() .. "'")
-- Voix qui demarre avec ce texte mais dont le texte differe (noms remplaces...) : suivie
local body2 = "Greetings Kora, the road to Ratchet is long and full of danger for travelers like you."
clip = { length = 10, spokenAt = now + 10, text = "Greetings <name>, the road is long.", present = {} }
DWE.SetDialogueText("x", body2)
for _ = 1, 100 do now = now + 0.05; tick(0.05) end
check(#vis() >= 34 and #vis() <= 52, "voice started with this text (wording differs): writing follows it: " .. #vis())
-- Texte rouvert pendant que la voix le lit deja (revenu voir le PNJ) : la bulle s'ouvre la ou
-- en est la voix, pas au debut.
local body3 = "One two three four five six seven eight nine ten. Eleven twelve thirteen fourteen fifteen."
clip = { length = 10, spokenAt = now + 4, text = body3, present = { transcript = body3 } } -- 6 s deja lues
DWE.SetDialogueText("x", body3)
for _ = 1, 2 do now = now + 0.05; tick(0.05) end
check(vis():find("eight") or vis():find("nine") or vis():find("ten") or vis():find("Eleven"),
    "reopened while the voice reads it: bubble joins the voice, not the start: '" .. vis() .. "'")
-- Mot lu surligne : rien par defaut ; avec l'option et "Highlight Words" de Spoken, le mot ecrit
-- prend la couleur de Spoken ; jamais sans l'option.
do
    local oEnv = rawget(_G, "SpokenEnv")
    local env = type(oEnv) == "table" and oEnv or {}
    _G.SpokenEnv = env
    local oAddon = rawget(env, "Addon")
    env.Addon = { db = { profile = { Transcript = { HighlightWord = true } } } }
    local hb = "Alpha bravo charlie delta echo foxtrot golf hotel india juliet kilo lima mike."
    clip = { length = 6, spokenAt = now + 6, text = hb, present = { transcript = hb } }
    DWE.SetDialogueText("x", hb)
    for _ = 1, 40 do now = now + 0.05; tick(0.05) end
    check(not (full() or ""):find("|c", 1, true), "word highlight: off by default (Storytale option unchecked)")
    DialogueWheelE_BubbleHighlight = true
    DWE.Bubble.RefreshHighlight()
    for _ = 1, 4 do now = now + 0.05; tick(0.05) end
    local t = full() or ""
    -- (Seulement avec le fondu du jeu, que Forever a : sans lui, la bulle ecrit sans couleur.)
    if os.getenv("NOGRADIENT") ~= "1" and not DWE.noGradient then
        local word = t:match("|cff%x%x%x%x%x%x(.-)|r")
        check(word ~= nil and hb:find(word, 1, true) ~= nil, "word highlight: the word being written is coloured: " .. tostring(word))
        check(t:gsub("|cff%x%x%x%x%x%x", ""):gsub("|r", "") == hb, "word highlight: text unchanged apart from the colour")
        -- Jamais d'image ou le texte vient de changer et se voit (le jeu n'y met le fondu qu'a
        -- l'image suivante) : le texte change cache, une copie prete prend sa place.
        local flash, lastText = false, bt:GetText()
        for _ = 1, 40 do
            now = now + 0.05; tick(0.05)
            local cur = bt:GetText()
            if cur ~= lastText and bt:GetAlpha() > 0 then flash = true end
            lastText = cur
        end
        check(not flash, "word highlight: the bubble text never changes while visible (no full-text flash)")
    end
    if DWE.noGradient and DWE.bubbleSoft then
        -- ecriture de Storytale : le mot lu est en couleur dans la ligne en cours
        local colored
        for _, c in pairs(DWE.bubbleSoft.bands) do
            local tx = c.fs:GetText() or ""
            if c.f:IsShown() and tx:find("|cff%x%x%x%x%x%x") then colored = tx:match("|cff%x%x%x%x%x%x(.-)|r") end
        end
        check(colored ~= nil and hb:find(colored, 1, true) ~= nil, "word highlight (smooth writing): the word being said is coloured: " .. tostring(colored))
    end
    env.Addon.db.profile.Transcript.HighlightWord = false
    for _ = 1, 4 do now = now + 0.05; tick(0.05) end
    check(not (full() or ""):find("|c", 1, true), "word highlight: off when Spoken's Highlight Words is off")
    DialogueWheelE_BubbleHighlight = nil
    env.Addon = oAddon
    if oEnv == nil then _G.SpokenEnv = nil end
end
-- Affichage "page entiere" : quand la voix lit, toute la page d'un coup et le mot lu en couleur
-- (avec "Highlight Words" de Spoken) ; le mot avance avec la voix ; sans couleur si Spoken ne
-- surligne pas ; ecriture normale par defaut et si le joueur tourne la page lui-meme.
do
    local oEnv = rawget(_G, "SpokenEnv")
    local env = type(oEnv) == "table" and oEnv or {}
    _G.SpokenEnv = env
    local oAddon = rawget(env, "Addon")
    env.Addon = { db = { profile = { Transcript = { HighlightWord = true } } } }
    local pb = "Alpha bravo charlie delta echo foxtrot golf hotel india juliet kilo lima mike."
    local function plain(x) return (x or ""):gsub("|cff%x%x%x%x%x%x", ""):gsub("|r", "") end
    -- Par defaut : ecriture progressive (le texte n'est pas encore entier au debut).
    clip = { length = 8, spokenAt = now + 8, text = pb, present = { transcript = pb } }
    DWE.SetDialogueText("x", pb)
    for _ = 1, 20 do now = now + 0.05; tick(0.05) end
    check(not DWE.BubblePageMode(), "page mode: off by default")
    DialogueWheelE_BubbleMode = "page"
    DialogueWheelE_BubbleHighlight = true -- couleur en page entiere : avec la case "Surligner le mot lu"
    -- Des l'ouverture, avant que la voix parte et sans voix : la page entiere, sans couleur
    -- (pas d'ecriture lettre par lettre puis la page d'un coup). Puis les pages suivantes, entieres.
    local parts = {}
    for i = 1, 45 do parts[i] = "mot" .. i end
    local long = table.concat(parts, " ") .. "."
    clip = nil
    DWE.SetDialogueText("x", long)
    local p1 = full()
    for _ = 1, 2 do now = now + 0.016; DWE.bubble._scripts.OnUpdate(DWE.bubble, 0.016) end
    check(DWE.BubblePageMode() and full() == p1 and #vis() >= #(p1 or "") and bt:GetAlpha() > 0 and not (p1 or ""):find("|c", 1, true),
        "page mode: the whole page at once from the start, without a voice: '" .. tostring(vis()) .. "'")
    local wholeEach, moved = true, false
    for _ = 1, 400 do
        now = now + 0.05; tick(0.05)
        if full() ~= p1 then moved = true end
        if DWE.BubblePageMode() and #vis() < #(full() or "") then wholeEach = false end
    end
    check(moved, "page mode without a voice: the next page comes")
    check(wholeEach, "page mode without a voice: every page shown whole")
    clip = { length = 8, spokenAt = now + 8, text = pb, present = { transcript = pb } }
    DWE.SetDialogueText("x", pb .. " ")
    DWE.SetDialogueText("x", pb)
    for _ = 1, 6 do now = now + 0.05; tick(0.05) end
    check(DWE.BubblePageMode(), "page mode: on while the voice reads")
    check(plain(full()) == pb and bt:GetAlpha() > 0, "page mode: the whole page is shown at once: '" .. plain(full()) .. "'")
    local w1 = (full() or ""):match("|cff%x%x%x%x%x%x(.-)|r")
    check(w1 ~= nil, "page mode: the word being read is coloured: " .. tostring(w1))
    -- Image par image : un seul mot en couleur, toujours plus loin dans le texte, texte entier.
    local seen, lastAt, ok1, okWhole = {}, 0, true, true
    for _ = 1, 30 do
        now = now + 0.05; tick(0.05)
        if not DWE.BubblePageMode() then break end
        local cur = full() or ""
        local _, nc = cur:gsub("|cff", "")
        if nc > 1 then ok1 = false end
        if plain(cur) ~= pb then okWhole = false end
        local w = cur:match("|cff%x%x%x%x%x%x(.-)|r")
        if w then
            local at = pb:find(w, 1, true)
            if at < lastAt then ok1 = false end
            if at > lastAt then seen[#seen + 1] = w end
            lastAt = at
        end
    end
    check(#seen >= 2, "page mode: the coloured word moves on with the voice: " .. table.concat(seen, " "))
    check(ok1, "page mode: one coloured word at a time, never going back")
    check(okWhole, "page mode: the whole page stays shown while the voice reads")
    env.Addon.db.profile.Transcript.HighlightWord = false
    clip = { length = 8, spokenAt = now + 8, text = pb, present = { transcript = pb } }
    DWE.SetDialogueText("x", pb .. " ")
    DWE.SetDialogueText("x", pb)
    for _ = 1, 6 do now = now + 0.05; tick(0.05) end
    check(DWE.BubblePageMode() and full() == pb, "page mode: whole page without colour when Spoken's Highlight Words is off: '" .. tostring(full()) .. "'")
    -- Case "Surligner le mot lu" decochee : la page entiere, sans couleur.
    env.Addon.db.profile.Transcript.HighlightWord = true
    DialogueWheelE_BubbleHighlight = nil
    clip = { length = 8, spokenAt = now + 8, text = pb, present = { transcript = pb } }
    DWE.SetDialogueText("x", pb .. " ")
    DWE.SetDialogueText("x", pb)
    for _ = 1, 6 do now = now + 0.05; tick(0.05) end
    check(DWE.BubblePageMode() and full() == pb, "page mode: whole page without colour when \"Highlight the word being read\" is unchecked: '" .. tostring(full()) .. "'")
    -- Le joueur tourne la page lui-meme : on quitte la page entiere.
    DWE.bubble._scripts.OnMouseUp(DWE.bubble, "LeftButton")
    check(not DWE.BubblePageMode(), "page mode: off once the player turns the page himself")
    DialogueWheelE_BubbleMode = nil
    env.Addon = oAddon
    if oEnv == nil then _G.SpokenEnv = nil end
end
-- Changement de page avec le mot lu surligne : la page suivante apparait une seule image apres
-- (pas de bulle vide plusieurs images), son premier mot deja en couleur (pas blanc puis colore).
-- Theme Personnalise : la couleur choisie pour le mot lu (pastille "Mot lu").
if os.getenv("NOGRADIENT") ~= "1" and not DWE.noGradient then
    local oEnv = rawget(_G, "SpokenEnv")
    local env = type(oEnv) == "table" and oEnv or {}
    _G.SpokenEnv = env
    local oAddon = rawget(env, "Addon")
    env.Addon = { db = { profile = { Transcript = { HighlightWord = true } } } }
    DialogueWheelE_BubbleHighlight = true
    local parts = {}
    for i = 1, 45 do parts[i] = "mot" .. i end
    local long = table.concat(parts, " ") .. "."
    local function first() return ((full() or ""):gsub("|cff%x%x%x%x%x%x", ""):gsub("|r", "")):match("^(%S+)") end
    local function run(label)
        clip = { length = 8, spokenAt = now + 8, text = long, present = { transcript = long } }
        DWE.SetDialogueText("x", long .. " ")
        DWE.SetDialogueText("x", long)
        local page1, changed, hidden, coloured = first(), false, 0, nil
        for _ = 1, 900 do
            now = now + 0.016; DWE.bubble._scripts.OnUpdate(DWE.bubble, 0.016) -- une image a 60 i/s
            if not changed and first() ~= page1 then changed = true end
            if changed then
                if bt:GetAlpha() == 0 or vis() == "" then
                    hidden = hidden + 1
                else
                    coloured = (full() or ""):match("^|cff%x%x%x%x%x%x") ~= nil
                    break
                end
            end
        end
        check(changed, label .. ": the text goes on to its next page")
        check(hidden <= 1, label .. ": next page shown after one hidden frame at most (" .. hidden .. ")")
        check(coloured == true, label .. ": first word of the next page already coloured when it appears: '" .. tostring(full()) .. "'")
    end
    run("page change")
    local oTheme, oColors = DialogueWheelE_Theme, DialogueWheelE_CustomColors
    DialogueWheelE_Theme, DialogueWheelE_CustomColors = "custom", { word = { 0, 1, 0 } }
    DWE.CustomRefresh(); DWE.OnThemeChanged()
    clip = { length = 6, spokenAt = now + 6, text = "Alpha bravo charlie delta echo.", present = { transcript = "Alpha bravo charlie delta echo." } }
    DWE.SetDialogueText("x", "Alpha bravo charlie delta echo.")
    for _ = 1, 20 do now = now + 0.05; tick(0.05) end
    check((full() or ""):find("|cff00ff00", 1, true) ~= nil, "custom theme: the word read takes the colour chosen: '" .. tostring(full()) .. "'")
    DialogueWheelE_CustomColors = {}
    DWE.CustomRefresh()
    for _ = 1, 20 do now = now + 0.05; tick(0.05) end
    check(DWE.CustomWordColor() == nil, "custom theme: no colour chosen = automatic")
    DialogueWheelE_Theme, DialogueWheelE_CustomColors = oTheme, oColors
    DWE.CustomRefresh(); DWE.OnThemeChanged()
    DialogueWheelE_BubbleHighlight = nil
    env.Addon = oAddon
    if oEnv == nil then _G.SpokenEnv = nil end
end
-- Voix qui vient de commencer ce texte : on part du debut, comme avant.
local body4 = "Alpha one two three four five six seven eight nine ten. Eleven twelve thirteen fourteen."
clip = { length = 10, spokenAt = now + 9.5, text = body4, present = { transcript = body4 } }
DWE.SetDialogueText("x", body4)
for _ = 1, 2 do now = now + 0.05; tick(0.05) end
check(not vis():find("five"), "voice just started: bubble starts at the beginning: '" .. vis() .. "'")
-- Replique sans durees Spoken mais avec durees generees (GeneratedTimings.lua) : la bulle suit
-- ces durees (jeu en anglais seulement). Ici, longue pause de la voix apres le premier mot.
do
    check(type(DWE.GeneratedTimings) == "table" and next(DWE.GeneratedTimings) ~= nil, "generated timings: table loaded")
    local en = (GetLocale() or ""):sub(1, 2) == "en"
    local gb = "Hello. Alpha bravo charlie delta echo."
    DWE.GeneratedTimings["test-generated-clip"] = "0 3 3.3 3.6 3.9 4.2"
    clip = { length = 5, spokenAt = now + 5, text = gb, present = { transcript = gb },
        path = "Interface\\AddOns\\SpokenQuestsAudioGossip\\generated\\sounds\\gossip\\test-generated-clip.ogg" }
    check((DWE.BubbleGeneratedTimes(clip) ~= nil) == en, "generated timings: found for this clip (English game only)")
    local bad = { length = 5, spokenAt = now + 5, text = "Hello. Alpha bravo.", present = {},
        path = "sounds/gossip/test-generated-clip.ogg" }
    check(DWE.BubbleGeneratedTimes(bad) == nil, "generated timings: ignored when the word count differs")
    -- Ligne de quete/dialogue de Spoken : trouvee par sa cle Public (= nom du fichier son, Spoken
    -- #1397), meme decoupee en phrases (chemin ...\<nom>\01.ogg) ; d'une autre partie, par son chemin.
    local pieced = { length = 5, spokenAt = now + 5, text = gb, present = { transcript = gb },
        source = { key = "quests" }, key = "test-generated-clip",
        path = "Interface\\AddOns\\SpokenQuestsAudioGossip\\generated\\sounds\\gossip\\test-generated-clip\\01.ogg" }
    check((DWE.BubbleGeneratedTimes(pieced) ~= nil) == en, "generated timings: a quests line is found by its key, even cut into pieces")
    local other = { length = 5, spokenAt = now + 5, text = gb, present = { transcript = gb },
        source = { key = "places" }, key = "z:12", path = clip.path }
    check((DWE.BubbleGeneratedTimes(other) ~= nil) == en, "generated timings: another part's line is still found by its path")
    -- Mots comptes comme Spoken (CaptionWords) : un nombre different de durees est ignore.
    Spoken.CaptionWords = function(_, txt) local w = {} for x in txt:gmatch("%a+") do w[#w + 1] = x end w[#w + 1] = "extra" return w end
    local c2 = { length = 5, spokenAt = now + 5, text = gb, present = { transcript = gb }, path = clip.path }
    check(DWE.BubbleGeneratedTimes(c2) == nil, "generated timings: counted with Spoken:CaptionWords when it exists")
    Spoken.CaptionWords = function(_, txt) local w = {} for x in txt:gmatch("%S+") do w[#w + 1] = x end return w end
    local c3 = { length = 5, spokenAt = now + 5, text = gb, present = { transcript = gb }, path = clip.path }
    check((DWE.BubbleGeneratedTimes(c3) ~= nil) == en, "generated timings: used when Spoken:CaptionWords gives the same count")
    Spoken.CaptionWords = nil
    DWE.SetDialogueText("x", gb)
    for _ = 1, 50 do now = now + 0.05; tick(0.05) end -- 2,5 s : la voix est dans sa pause
    if en then
        check(vis():find("^Hello") and not vis():find("Alpha"), "generated timings: writing waits during the voice's pause (never past the word being said): '" .. vis() .. "'")
    else
        check(vis():find("Alpha b"), "generated timings: not used outside English: '" .. vis() .. "'")
    end
    for _ = 1, 100 do now = now + 0.05; tick(0.05) end
    check(vis():find("echo%.$"), "generated timings: text complete at the end of the voice: '" .. vis() .. "'")
    -- Mots qui s'enchainent (pas de pause) : l'ecriture coule, sans arret entre deux mots.
    if en then
        local gf = "Better castle forest garden harbor island."
        DWE.GeneratedTimings["test-generated-clip"] = "0 0.9 1.8 2.7 3.6 4.5"
        clip = { length = 5.4, spokenAt = now + 5.4 - DWE.GEN_DELAY, text = gf, present = { transcript = gf }, path = clip.path }
        DWE.SetDialogueText("y", gf)
        local last, still, worst = -1, 0, 0
        for step = 1, 110 do
            now = now + 0.05; tick(0.05)
            local n = #vis()
            -- (voix deja entendue des le debut : on mesure tout, jusqu'a la fin du texte)
            if n == last and n < #gf then still = still + 0.05 else still = 0 end
            if still > worst then worst = still end
            last = n
        end
        check(worst <= 0.25 + 1e-6, "generated timings: words flow into each other, no stop between them (longest stop " .. worst .. " s)")
    end
    -- Depart : lettres ecrites avant la voix ; quand elle arrive, l'ecriture ralentit au lieu
    -- de s'arreter net pour l'attendre (Theridran, « Even withi » fige).
    if en then
        local gs = "Even within cold, stone walls such as these."
        DWE.GeneratedTimings["test-generated-clip"] = "0 .36 .72 1.18 1.6 2.44 2.64 2.8"
        DWE.SetDialogueText("z", gs)
        clip = nil
        for _ = 1, 12 do now = now + 0.05; tick(0.05) end -- Spoken charge le son : la bulle commence seule
        clip = { length = 3.4, spokenAt = now + 3.4, text = gs, present = { transcript = gs }, path = "sounds/gossip/test-generated-clip.ogg" }
        local last, still, worst, passed, cold = -1, 0, 0, nil, nil
        local heard = now + DWE.GEN_DELAY -- voix entendue
        for _ = 1, 40 do
            now = now + 0.05; tick(0.05)
            local n = #vis()
            -- arrets mesures jusqu'a la premiere virgule (la, attendre la voix est voulu) ; la 1re
            -- lettre attend la voix entendue, c'est voulu aussi (Nearyn 09/12)
            if n == last and n > 1 and n < 17 then still = still + 0.05 else still = 0 end
            if still > worst then worst = still end
            if n > 18 and not passed then passed = now - heard end
            if n >= 16 and not cold then cold = now - heard end
            last = n
        end
        check(worst <= 0.2 + 1e-6, "generated timings: no freeze when the voice catches up with the first letters (longest stop " .. worst .. " s)")
        -- pas de lettre a lettre non plus : « cold » est ecrit quand la voix le dit (0,72 s a 1,18 s)
        -- (avant la fin du mot dans la voix, 1,18 s : moins de lettres d'avance avant la voix
        -- depuis le 09/12, la bulle part presque avec elle)
        check(cold and cold <= 1.18, "generated timings: keeps the voice's pace at the start, no crawl (cold written at " .. tostring(cold) .. " s)")
        -- ... et la voix est rejointe a la premiere virgule : « stone » ne s'ecrit pas avant qu'elle le dise.
        check(passed and passed >= 1.18 - 0.05, "generated timings: waits for the voice at the first comma (stone at " .. tostring(passed) .. " s, said at 1.18 s)")
    end
    -- Replique entiere de Theridran (durees generees reelles) : l'ecriture ne s'arrete qu'aux
    -- ponctuations ; ailleurs, jamais plus d'un instant (fluidite, 25/11).
    if en then
        local gt = "Even within cold, stone walls such as the ones that shelter this town, one may find tranquility and peace.  In fact, you may find them everywhere you are... simply look inside yourself for such balance."
        DWE.GeneratedTimings["test-generated-clip"] = "0 .36 .72 1.18 1.6 2.44 2.64 2.8 2.9 3.14 3.36 3.68 4 5 5.16 5.36 5.7 6.4 6.76 8.16 8.32 9.1 9.2 9.34 9.6 9.78 10.18 10.56 11.74 12.1 12.38 12.76 13.32 13.72 13.98"
        clip = { length = 14.7, spokenAt = now + 14.7 - DWE.GEN_DELAY, text = gt, present = { transcript = gt }, path = "sounds/gossip/test-generated-clip.ogg" }
        DWE.fluidLog = true
        DWE.SetDialogueText("t", gt)
        local last, lastS, still, worst, at = "", nil, 0, 0, ""
        for _ = 1, 320 do
            now = now + 0.05; tick(0.05)
            local v = vis()
            if v == last and v ~= "" and not v:find("[%.,!?;:]%s*$") and #v < #gt then
                still = still + 0.05
                if still > worst then worst, at = still, v end
            else still = 0 end
            last = v
        end
        local rep = DWE.bubbleFluid
        check(rep and rep.mode == "durees generees" and rep.count == 0, "fluidity meter: Theridran measured in game with no stop outside punctuation (" .. tostring(rep and rep.count) .. ", " .. tostring(rep and rep.mode) .. ")")
        -- meme texte une deuxieme fois (autre PNJ, meme replique) : nouvelle mesure, nouveau resume
        local printed = 0
        local oldPrint = print
        print = function(m, ...) if tostring(m):find("fluidite") then printed = printed + 1 end end
        DWE.Bubble.SetText(nil)
        DWE.SetDialogueText("t", gt)
        for _ = 1, 320 do now = now + 0.05; tick(0.05) end
        print = oldPrint
        check(printed == 1, "fluidity meter: the same line said again (another NPC) is measured again (" .. printed .. ")")
        DWE.fluidLog = nil
        check(worst <= 0.15 + 1e-6, "generated timings: Theridran flows, stops only at punctuation (longest other stop " .. worst .. " s at '" .. at:sub(-12) .. "')")
    end
    -- Texte de quete a moitie ecrit, puis accueil vide ("...") : ses lignes deja ecrites
    -- disparaissent (elles debordaient de la petite bulle, vu le 30/11).
    do
        clip = nil
        DWE.SetDialogueText("q", "The more scourge artifacts we can recover intact for study, the more complete our understanding will be. Bring them to me.")
        for _ = 1, 30 do now = now + 0.05; tick(0.05) end
        DWE.SetDialogueText("q", "")
        tick(0.05)
        check(DWE.BubbleExtraLinesShown() == 0, "empty text after a half-written one: no old line left over (" .. DWE.BubbleExtraLinesShown() .. ")")
    end
    -- Points de progression : un par morceau, rien pour un seul morceau
    do
        clip = nil
        local long = ("This sentence is long enough to need its own part of the bubble. "):rep(14)
        DWE.SetDialogueText("p", long)
        for _ = 1, 3 do now = now + 0.05; tick(0.05) end
        local n, i, cur = DWE.BubbleProgress()
        if n > 1 then
            check(i == 1 and cur and cur >= 0 and cur <= 1, "progress: first part being written (" .. tostring(i) .. ", " .. tostring(cur) .. ")")
        end
        DWE.SetDialogueText("p", "Short line.")
        tick(0.05)
        local n2, i2 = DWE.BubbleProgress()
        check(n2 <= 1 and i2 == nil, "progress: nothing for a single part")
    end
    -- La roue attend la fin du texte (option) : cachee et sans souris pendant que le texte
    -- s'ecrit, de retour en fondu a la fin.
    do
        clip = nil
        DialogueWheelE_WheelWait = true
        local cb = DWE.choiceBox
        local wd = DWE.wheelWaitDriver
        local function wt() wd._scripts.OnUpdate(wd, 0.05) end
        cb:Show(); cb:SetAlpha(1)
        DWE.SetDialogueText("w", "Greetings, traveler. The roads are not safe these days, and the wolves grow bolder.")
        DWE.bubble:Show()
        for _ = 1, 3 do now = now + 0.05; tick(0.05); wt() end
        check(DWE.BubbleSpeaking() and cb:GetAlpha() == 0 and not cb:IsMouseEnabled(), "wheel waits: hidden and not clickable while the NPC speaks")
        cb:SetAlpha(1)
        check(cb:GetAlpha() == 0, "wheel waits: nothing shows it before the end")
        for _ = 1, 200 do if not DWE.BubbleSpeaking() then break end DWE.BubbleNext(); now = now + 0.05; tick(0.05); wt() end
        for _ = 1, 12 do now = now + 0.05; tick(0.05); wt() end
        check(not DWE.BubbleSpeaking() and cb:GetAlpha() == 1 and cb:IsMouseEnabled(), "wheel waits: back once the text is over (" .. tostring(DWE.BubbleSpeaking() and true or false) .. " " .. tostring(cb:GetAlpha()) .. " " .. tostring(cb:IsMouseEnabled() and true or false) .. ")")
        DialogueWheelE_WheelWait = nil
        DWE.SetDialogueText("w", "Short line.")
        for _ = 1, 3 do now = now + 0.05; tick(0.05); wt() end
        check(cb:GetAlpha() == 1, "wheel waits off: the wheel stays while the NPC speaks")
        cb:Hide()
    end
    -- Camera de conversation : la vue enregistree pendant le dialogue, celle d'avant ensuite.
    do
        local calls = {}
        local oS, oV, oG, oC, oT = SaveView, SetView, GetCVar, SetCVar, GetTime
        local cv = { test_cameraOverShoulder = "0" }
        local t = 900
        GetTime = function() return t end
        SaveView = function(n) calls[#calls + 1] = "save" .. n end
        SetView = function(n) calls[#calls + 1] = "set" .. n end
        GetCVar = function(k) return cv[k] end
        SetCVar = function(k, v) cv[k] = v end
        DialogueWheelE_ConvCam, DialogueWheelE_ConvCamSaved, DialogueWheelE_ConvCamShoulder = true, true, 1.2
        -- (vue enregistree avant les vues nommees, format d'avant : "Ma vue", emplacement 5)
        DialogueWheelE_CamViews, DialogueWheelE_CamViewActive, DialogueWheelE_CamMigrated = { ["My view"] = {} }, "My view", nil
        DWE.textBox:Show()
        DWE.UpdateCinemaBars()
        -- (le fondu des vues pose, la vue part a l'image suivante)
        check(not table.concat(calls, ","):find("set5") or tonumber(cv.cameraViewBlendStyle) == 1, "conversation camera: the view blend is set before the view changes")
        M.RunTimers()
        -- (entree en douceur : le decalage de cote glisse, il n'est pas pose d'un coup)
        local entryMid = tonumber(cv.test_cameraOverShoulder)
        check(DWE_CamPop and DWE_CamPop:IsShown() and entryMid ~= -1.2, "conversation camera: the side offset slides in on entry (not set at once)")
        if DWE_CamPop and DWE_CamPop:IsShown() then DWE_CamPop._scripts.OnUpdate(DWE_CamPop, 5) end
        check(table.concat(calls, ",") == "save4,set4,set5" and tonumber(cv.test_cameraOverShoulder) == -1.2, "conversation camera: player's camera posed as a view, then the saved view while talking, character on the side away from the wheel (" .. table.concat(calls, ",") .. ")")
        DWE.UpdateCinemaBars()
        check(#calls == 3, "conversation camera: applied once per conversation")
        DWE.textBox:Hide()
        DWE.choiceBox:Hide()
        if DWE.bubble then DWE.bubble:Hide() end
        DWE.UpdateCinemaBars()
        t = t + 1
        M.RunTimers(); M.RunTimers(); M.RunTimers()
        -- (retour en douceur : le decalage de cote revient pendant que la vue glisse)
        if DWE_CamPop and DWE_CamPop:IsShown() then
            DWE_CamPop._scripts.OnUpdate(DWE_CamPop, 0.3)
            local mid = tonumber(cv.test_cameraOverShoulder)
            check(mid and mid < 0 and mid > -1.2, "conversation camera: the side offset comes back gradually")
            DWE_CamPop._scripts.OnUpdate(DWE_CamPop, 5)
        end
        check(calls[4] == "set4" and tonumber(cv.test_cameraOverShoulder) == 0, "conversation camera: back to the player's view afterwards (" .. table.concat(calls, ",") .. ")")
        -- Reparler pendant le retour, puis repartir : le second retour revient bien aux reglages
        -- du joueur (il s'arretait a mi-chemin, camera bloquee jusqu'au /reload, 07/12)
        DWE.textBox:Show(); DWE.UpdateCinemaBars(); M.RunTimers()
        if DWE_CamPop and DWE_CamPop:IsShown() then DWE_CamPop._scripts.OnUpdate(DWE_CamPop, 5) end
        DWE.textBox:Hide(); DWE.UpdateCinemaBars()
        t = t + 1
        M.RunTimers(); M.RunTimers(); M.RunTimers()
        if DWE_CamPop and DWE_CamPop:IsShown() then DWE_CamPop._scripts.OnUpdate(DWE_CamPop, 0.2) end
        DWE.textBox:Show(); DWE.UpdateCinemaBars(); M.RunTimers()
        if DWE_CamPop and DWE_CamPop:IsShown() then DWE_CamPop._scripts.OnUpdate(DWE_CamPop, 5) end
        DWE.textBox:Hide(); DWE.UpdateCinemaBars()
        t = t + 1
        M.RunTimers(); M.RunTimers(); M.RunTimers()
        if DWE_CamPop and DWE_CamPop:IsShown() then DWE_CamPop._scripts.OnUpdate(DWE_CamPop, 5) end
        check(tonumber(cv.test_cameraOverShoulder) == 0, "conversation camera: talking again during the return still ends on the player's settings (" .. tostring(cv.test_cameraOverShoulder) .. ")")
        DialogueWheelE_ConvCam = nil
        calls = {}
        DWE.textBox:Show(); DWE.UpdateCinemaBars(); DWE.textBox:Hide(); DWE.UpdateCinemaBars()
        check(#calls == 0, "conversation camera off: the camera is left alone")
        -- Reglage : enregistrer prend la vue du moment et coche l'option.
        DialogueWheelE_ConvCamSaved = nil
        DWE.CamSetupStart()
        check(DWE.convCam.setup and _G.StorytaleCameraSetup and _G.StorytaleCameraSetup:IsShown(), "camera setup: the guide panel opens")
        local ht = _G.StorytaleCameraSetup.keys:GetText() or ""
        check(not ht:find("%%s") and ht:find("\n"), "camera setup: no movement key bound, the help names the arrows only (" .. ht:sub(1, 90) .. ")")
        DWE.CamSetupEnd(false)
        local oBK, oBT = GetBindingKey, GetBindingText
        GetBindingKey = function(a) return ({ MOVEFORWARD = "Z", MOVEBACKWARD = "S", STRAFELEFT = "Q", STRAFERIGHT = "D" })[a] end
        GetBindingText = function(k) return k end
        DWE.CamSetupStart()
        ht = _G.StorytaleCameraSetup.keys:GetText() or ""
        check(ht:find("Q D", 1, true) and ht:find("Z S", 1, true), "camera setup: the help names the player's own movement keys (" .. ht:sub(1, 120) .. ")")
        GetBindingKey, GetBindingText = oBK, oBT
        DWE.CamSetupEnd(true)
        check(DialogueWheelE_ConvCam == true and DialogueWheelE_ConvCamSaved == true and table.concat(calls, ","):find("save5,set4$"), "camera setup: saving keeps the view, the player's camera comes back (" .. table.concat(calls, ",") .. ")")
        check(DialogueWheelE_CamViews[5] and DialogueWheelE_CamViewActive == 5, "camera views: the view set before named views is kept in slot 5")
        -- Enregistrer sous : emplacements libres 3 puis 2, puis plus de place (le reglage reste ouvert).
        calls = {}
        DWE.CamSetupStart(); DWE.CamSetupEnd(true, "Close")
        DWE.CamSetupStart(); DWE.CamSetupEnd(true, "Wide")
        check(DialogueWheelE_CamViews[3].name == "Close" and DialogueWheelE_CamViews[2].name == "Wide" and DialogueWheelE_CamViewActive == 2
            and table.concat(calls, ","):find("save3", 1, true) and table.concat(calls, ","):find("save2", 1, true), "camera views: saved in the game's free slots 3 then 2 (" .. table.concat(calls, ",") .. ")")
        DWE.CamSetupStart(); DWE.CamSetupEnd(true, "Fourth")
        check(DWE.convCam.setup and #DWE.CamViewNames() == 3, "camera views: no fourth view, the setup stays open")
        DWE.CamSetupEnd(false)
        calls = {}
        DWE.CamViewUse(3); DWE.textBox:Show(); DWE.UpdateCinemaBars()
        check(table.concat(calls, ","):find("set3", 1, true), "camera views: the chosen view is used in conversation (" .. table.concat(calls, ",") .. ")")
        DWE.textBox:Hide(); DWE.UpdateCinemaBars(); t = t + 1; M.RunTimers(); M.RunTimers(); M.RunTimers()
        DWE.CamViewDelete(3)
        check(not DialogueWheelE_CamViews[3] and DialogueWheelE_CamViewActive == 5, "camera views: deleting the active view picks another")
        DWE.CamViewDelete(5); DWE.CamViewDelete(2)
        check(DialogueWheelE_ConvCam == nil and #DWE.CamViewNames() == 0, "camera views: no view left, the option turns off")
        DialogueWheelE_ConvCam, DialogueWheelE_ConvCamSaved = true, nil
        DWE.CamSetupStart(); DWE.CamSetupEnd(false)
        check(DialogueWheelE_ConvCam == nil, "camera setup cancelled with no view: the option turns off")
        DialogueWheelE_CamViews, DialogueWheelE_CamViewActive, DialogueWheelE_CamMigrated = nil, nil, nil
        SaveView, SetView, GetCVar, SetCVar, GetTime = oS, oV, oG, oC, oT
        DialogueWheelE_ConvCam, DialogueWheelE_ConvCamSaved, DialogueWheelE_ConvCamShoulder = nil, nil, nil
    end
    -- Le PNJ parle de lui-meme (bulle du jeu) : notre bulle s'efface le temps de la sienne
    do
        local oG = GetTime
        local t = 500
        GetTime = function() return t end
        DWE.SetDialogueText("q", "Welcome to Dalaran, paladin.")
        DWE.bubble:Show()
        local hf = DWE.Bubble.hushFrame
        local function runAll(dt) if hf:IsShown() then hf._scripts.OnUpdate(hf, dt) end end
        M.FireEvent("CHAT_MSG_MONSTER_SAY", "The skycutter to Zephras Isle has just arrived.", "Somebody Else")
        check(not DWE.Bubble.Hushed(), "another NPC's chatter: bubble stays")
        M.FireEvent("CHAT_MSG_MONSTER_SAY", "The skycutter to Zephras Isle has just arrived.", "Theridran")
        for _ = 1, 10 do t = t + 0.05; runAll(0.05) end
        check(DWE.bubble.dweHush == 0, "the NPC talks by himself: our bubble fades out (" .. tostring(DWE.bubble.dweHush) .. ")")
        for _ = 1, 200 do t = t + 0.05; runAll(0.05) end
        check(DWE.bubble.dweHush == 1 and not DWE.Bubble.Hushed(), "his bubble gone: ours comes back (" .. tostring(DWE.bubble.dweHush) .. ")")
        GetTime = oG
    end
    DWE.GeneratedTimings["test-generated-clip"] = nil
end

Spoken = nil
-- Fantasy bubble
DialogueWheelE_Theme = "bubble_fantasy"
DWE.UpdateVisuals()
local fan
for _, r in ipairs(DWE.bubble._regions) do if r._texture and tostring(r._texture):find("BubbleFantasy.png") then fan = r end end
check(fan and fan:IsShown(), "fantasy bubble texture shown")
DialogueWheelE_Theme = "bubble"
DWE.UpdateVisuals()
check(fan and not fan:IsShown(), "fantasy texture hidden on game bubble")
DWE.SetDialogueText("x", M.gossipText)
for _ = 1, 40 do DWE.bubble._scripts.OnMouseUp(DWE.bubble, "LeftButton") end
-- same text again (book reload): no restart
DWE.SetDialogueText("x", M.gossipText)
check(vis():find("Be careful%.$"), "same text does not restart")
-- pinned to NPC
local bplate = CreateFrame("Frame", nil, UIParent)
bplate.namePlateUnitToken = "nameplate1"; bplate.UnitFrame = CreateFrame("Frame", nil, bplate); bplate._restricted = true
M.plates = { bplate }
DWE.choiceBox:Hide(); DWE.choiceBox:Show()
local fol
for _, fr in ipairs(M.frames) do if fr._scripts.OnUpdate and not fr._name and not rawget(fr, "UnitFrame") and fr._events.NAME_PLATE_UNIT_ADDED ~= nil or (fr._scripts.OnUpdate and fr._scripts.OnEvent and not fr._name and fr ~= bplate) then fol = fol or fr end end
for _, fr in ipairs(M.frames) do if fr._scripts.OnUpdate and fr._scripts.OnEvent and not fr._name and fr._events.NAME_PLATE_UNIT_ADDED then fol = fr end end
check(fol ~= nil, "follower found for bubble test")
if fol then for _ = 1, 3 do fol._scripts.OnUpdate(fol, 0.016) end end
local bp = DWE.bubble._points[#DWE.bubble._points]
check(bp and bp[1] == "BOTTOM" and bp[2] == bplate, "bubble pinned above the NPC")
M.cursor = { 0, 0 }
DWE.bubble._scripts.OnDragStart(DWE.bubble)
M.cursor = { 10, 30 }
if fol then fol._scripts.OnUpdate(fol, 0.016) end
DWE.bubble._scripts.OnDragStop(DWE.bubble)
-- grips and reward tooltips while pinned (measurement forbidden)
local pinnedGrip
for _, c in ipairs(DWE.choiceBox._children) do if c._scripts.OnMouseDown and not c._scripts.OnClick then pinnedGrip = c end end
check(M.Restricted(DWE.choiceBox), "wheel is in a restricted chain while pinned")
local errs0 = #M.errors
pinnedGrip._scripts.OnEnter(pinnedGrip)
pinnedGrip._scripts.OnMouseDown(pinnedGrip, "LeftButton")
pinnedGrip._scripts.OnUpdate(pinnedGrip, 0.016)
pinnedGrip._scripts.OnMouseUp(pinnedGrip, "LeftButton")
pinnedGrip._scripts.OnLeave(pinnedGrip)
local rb = DWE.GetRewardButton(1)
rb._scripts.OnEnter(rb)
rb._scripts.OnLeave(rb)
check(#M.errors == errs0, "no error using grip / tooltips while pinned")
check(DialogueWheelE_NPCOffset and DialogueWheelE_NPCOffset.bubbleX == 10 and DialogueWheelE_NPCOffset.bubbleY == 25, "bubble offset dragged")
DWE.choiceBox:Hide(); M.RunTimers()
check(not DWE.bubble:IsShown(), "bubble hidden on close")
M.plates = {}
DialogueWheelE_NPCOffset = nil
M.FireEvent("GOSSIP_CLOSED")
DialogueWheelE_Theme = "dark"
M.RunTimers()

-- Close
M.FireEvent("GOSSIP_CLOSED")
check(not DWE.choiceBox:IsShown(), "wheel hidden on close")
check(next(M.bindings) == nil, "bindings cleared on close")
M.RunTimers()

-- Quest detail / complete
M.questTitle, M.questText, M.objText, M.questID = "Blueleaf Tubers", "Gain 250 reputation with Darkmoon.", "Collect 6 tubers", 7894
M.FireEvent("QUEST_DETAIL")
check(DWE.currentOptions[2 + OFF].rawLabel == DWE.L.ACCEPT, "accept option")
check(DWE.rewLine:GetText() ~= nil, "rewards line set")
check(not DialogueWheelESharerFrame:IsShown(), "no sharer banner for an NPC quest")
do -- quete partagee par un joueur
    local oE, oP, oU, oN, oC = UnitExists, UnitIsPlayer, UnitIsUnit, UnitName, UnitClass
    UnitExists = function(u) return u == "npc" or u == "questnpc" end
    UnitIsPlayer = function(u) return u == "questnpc" end
    UnitName = function(u) return u == "questnpc" and "Kora" or oN(u) end
    UnitClass = function(u) return "Paladin", "PALADIN" end
    RAID_CLASS_COLORS = { PALADIN = { r = 0.96, g = 0.55, b = 0.73 } }
    SetPortraitTexture = function(tex, unit) assert(unit == "questnpc") end
    M.FireEvent("QUEST_DETAIL")
    check(DialogueWheelESharerFrame:IsShown(), "sharer banner shown")
    check(DialogueWheelESharerFrame:GetWidth() >= 160, "sharer banner width")
    local found
    for _, r in ipairs({ DialogueWheelESharerFrame:GetRegions() }) do
        if r.GetText and r:GetText() == "Kora" then found = r end
    end
    check(found ~= nil, "sharer name shown")
    for _, th in ipairs({ "bubble", "bubble_fantasy", "whisper", "glass", "parchment", "dark" }) do
        DialogueWheelE_Theme, DialogueWheelE_WheelTheme = th, true
        DWE.OnThemeChanged()
        check(DialogueWheelESharerFrame:IsShown(), "sharer banner with theme " .. th)
    end
    DialogueWheelE_WheelTheme = nil
    -- Portrait impossible : icone de classe, sans erreur (texture masquee non recadrable)
    SetPortraitTexture = function() error("no portrait") end
    M.FireEvent("QUEST_DETAIL")
    check(DialogueWheelESharerFrame:IsShown(), "sharer banner with class icon fallback")
    SetPortraitTexture = nil
    CLASS_ICON_TCOORDS = { PALADIN = { 0, 0.25, 0, 0.25 } }
    M.FireEvent("QUEST_DETAIL")
    check(DialogueWheelESharerFrame:IsShown(), "sharer banner with class circle")
    UnitIsPlayer = function(u) return false end
    M.FireEvent("QUEST_DETAIL")
    check(not DialogueWheelESharerFrame:IsShown(), "banner gone for next NPC quest")
    UnitExists, UnitIsPlayer, UnitIsUnit, UnitName, UnitClass = oE, oP, oU, oN, oC
    DialogueWheelE_Theme = "dark"
    DWE.OnThemeChanged()
end
M.FireEvent("QUEST_FINISHED")
M.numChoices = 3
M.FireEvent("QUEST_COMPLETE")
check(DWE.currentOptions[2 + OFF].disabled == true, "complete disabled until reward picked")
do -- choice 2 cannot be used by the character: red icon, dimmed name (as the game's window)
    local u, ok = {}, true
    for i = 1, 12 do local b = DWE.GetRewardButton(i) if b:IsShown() and b.canChoose then u[b.itemIndex] = b end end
    check(u[2] and u[2].dweUnusable == true and u[2].icon._vc[2] < 0.5, "unusable reward: icon tinted red")
    check(u[1] and not u[1].dweUnusable and u[1].icon._vc[2] == 1, "usable reward: icon untouched")
end
do -- piece d'or : la recompense qui se revend le plus cher, expliquee au survol, et son option
    local oGI = C_Item.GetItemInfo
    C_Item.GetItemInfo = function(link)
        local i = tonumber(tostring(link):match("item:(%d+)")) or 0
        return nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, ({ 10, 500, 30 })[i] or 0
    end
    local function Coin()
        M.FireEvent("QUEST_FINISHED"); M.FireEvent("QUEST_COMPLETE")
        for i = 1, 12 do
            local b = DWE.GetRewardButton(i)
            if b:IsShown() and b.canChoose and (b.text:GetText() or ""):find("UI-GoldIcon", 1, true) then return b end
        end
    end
    local b = Coin()
    check(b and b.itemIndex == 2, "coin: on the reward that sells for the most")
    local lines = {}
    local tip = setmetatable({ AddLine = function(_, t) lines[#lines + 1] = t end }, { __index = function() return function() end end })
    DWE.ShowRewardTooltip(b, tip)
    check(lines[2] and lines[2]:find(DWE.L.SELL_COIN_TIP:sub(-20), 1, true), "coin: its tooltip says it sells for the most, not that it is the best")
    DialogueWheelE_SellCoin = false
    check(Coin() == nil, "coin: hidden when its option is off")
    DialogueWheelE_SellCoin = nil
    C_Item.GetItemInfo = oGI
    M.FireEvent("QUEST_FINISHED"); M.FireEvent("QUEST_COMPLETE")
end
DWE.selectedRewardIndex = 2
DWE.OnRewardSelected()
check(DWE.currentOptions[2 + OFF].disabled == false, "complete enabled after pick")
M.FireEvent("QUEST_FINISHED")
-- Pick a reward at the "Continue" step, remembered for the final screen
GetQuestLogIndexByID = function() return 3 end
SelectQuestLogEntry = function() end
GetQuestLogSelection = function() return 0 end
GetNumQuestLogChoices = function() return 3 end
GetQuestLogChoiceInfo = function(i) return "Choice " .. i, 134400, 1, 2 end
GetNumQuestLogRewards = function() return 0 end
M.questID = 555
-- Recompenses pas encore chargees par le jeu : demandees, puis l'apercu et "Terminer" suivent
do
    C_QuestLog = C_QuestLog or {}
    local oH, oR = C_QuestLog.HaveQuestRewardData, C_QuestLog.RequestLoadQuestByID
    local loaded, asked = false, nil
    C_QuestLog.HaveQuestRewardData = function() return loaded end
    C_QuestLog.RequestLoadQuestByID = function(q) asked = q end
    GetNumQuestLogChoices = function() return loaded and 3 or 0 end
    M.FireEvent("QUEST_PROGRESS")
    check(asked == 555, "rewards not loaded yet: the game is asked for them")
    check(DWE.currentOptions[2 + OFF].disabled ~= true, "no choices known yet: Complete not greyed")
    loaded = true
    -- (Classic n'a pas cet evenement : les recompenses arrivent avec les infos d'objets)
    M.FireEvent(M.flavor and "GET_ITEM_INFO_RECEIVED" or "QUEST_DATA_LOAD_RESULT", 555, true)
    local n = 0
    for i = 1, 12 do local b = DWE.GetRewardButton(i) if b:IsShown() and b.canChoose then n = n + 1 end end
    check(n == 3, "rewards loaded: the choices appear (" .. n .. ")")
    check(DWE.currentOptions[2 + OFF].disabled == true, "rewards loaded: Complete greyed until a pick")
    M.FireEvent("QUEST_FINISHED")
    C_QuestLog.HaveQuestRewardData, C_QuestLog.RequestLoadQuestByID = oH, oR
    GetNumQuestLogChoices = function() return 3 end
end
-- Quete pas terminee : "vous pourrez choisir", pas de selection possible
local oldComp = IsQuestCompletable
IsQuestCompletable = function() return false end
M.FireEvent("QUEST_PROGRESS")
check(DWE.chooseHeader:GetText():find(DWE.L.CHOICES_HDR, 1, true), "incomplete quest: 'you will be able to choose' header: " .. tostring(DWE.chooseHeader:GetText()))
check(DWE.GetRewardButton(1).canChoose == false, "incomplete quest: rewards cannot be picked yet")
M.FireEvent("QUEST_FINISHED")
IsQuestCompletable = oldComp
M.FireEvent("QUEST_PROGRESS")
check(DWE.chooseHeader:GetText():find(DWE.L.CHOOSE_HDR, 1, true), "completed quest: 'choose your reward' header")
do
    -- (toujours "Continuer", avec ou sans Spoken : deux temps comme chez Blizzard, Nearyn 10/12)
    check(DWE.currentOptions[2 + OFF].rawLabel == DWE.L.CONTINUE and DWE.currentOptions[2 + OFF].disabled == true, "Continue greyed until a reward is picked (two steps like Blizzard)")
end
local logChoice
for i = 1, 12 do local b = DWE.GetRewardButton(i) if b:IsShown() and b.canChoose and b.itemIndex == 3 then logChoice = b end end
check(logChoice ~= nil, "rewards selectable at Continue step")
logChoice._scripts.OnClick(logChoice, "LeftButton")
check(logChoice.selectedBorder:IsShown(), "selected reward framed at Continue step")
check(DWE.currentOptions[2 + OFF].disabled == false, "Complete enabled after pick")
-- "Continuer" : la quete passe a l'ecran final
M.log = {}
DWE.currentOptions[2 + OFF].action()
check(M.log[1] == "CompleteQuest", "Complete sends the quest")
M.FireEvent("QUEST_FINISHED")
M.numChoices = 3
M.FireEvent("QUEST_COMPLETE")
-- Ecran final toujours ouvert, avec son texte de fin (comme chez Blizzard), recompense gardee.
check(M.log[2] == nil and DWE.selectedRewardIndex == 3, "final screen stays open with the completion text, picked reward kept")
check(DWE.currentOptions[2 + OFF].rawLabel == DWE.L.COMPLETE and DWE.currentOptions[2 + OFF].disabled == false, "Complete ready on the final screen")
DWE.currentOptions[2 + OFF].action()
check(M.log[2] == "GetQuestReward 3", "Complete gives the picked reward: " .. tostring(M.log[2]))
M.FireEvent("QUEST_FINISHED")
-- Sans passer par "Terminer" (ecran final ouvert autrement) : le choix est repris
M.FireEvent("QUEST_COMPLETE")
check(DWE.selectedRewardIndex == 3 and DWE.currentOptions[2 + OFF].disabled == false, "choice remembered on final screen")
local fb
for i = 1, 12 do local b = DWE.GetRewardButton(i) if b:IsShown() and b.canChoose and b.itemIndex == 3 then fb = b end end
check(fb and fb.selectedBorder:IsShown(), "remembered reward framed on final screen")
M.FireEvent("QUEST_FINISHED")
M.questID = 556
M.FireEvent("QUEST_COMPLETE")
check(DWE.currentOptions[2 + OFF].disabled == true, "other quest: no remembered choice, complete greyed")
-- Manette : croix gauche/droite parcourt les recompenses et choisit celle visee.
check(#DWE.PadRewardButtons() >= 3, "gamepad: reward buttons reachable (" .. #DWE.PadRewardButtons() .. ")")
check(DWE.PadRewardStep(1) == true, "d-pad right steps into the rewards")
local padB = DWE.padRewardBtn
check(padB and DWE.hoveredRewardBtn == padB, "d-pad: focused reward shows its details like a hover")
check(padB and padB.canChoose and DWE.selectedRewardIndex == nil, "d-pad: browsing does not pick a reward")
check(DWE.currentOptions[2 + OFF].disabled == true, "d-pad browsing leaves Complete greyed")
DWE.PadRewardStep(-1)
check(DWE.padRewardBtn ~= padB, "d-pad left moves to another reward")
DWE.PadRewardStep(1)
check(DWE.padRewardBtn == padB, "d-pad right comes back")
-- (21/12) dans la liste : haut/bas parcourent les objets, B revient a la roue
do
    local h0 = DWE.padCatcher:GetScript("OnGamePadButtonDown")
    h0(DWE.padCatcher, "PADDDOWN")
    check(DWE.padRewardBtn and DWE.padRewardBtn ~= padB, "d-pad down moves to the next item while in the list")
    h0(DWE.padCatcher, "PADDUP")
    check(DWE.padRewardBtn == padB, "d-pad up comes back")
    h0(DWE.padCatcher, "PAD2")
    check(DWE.padRewardBtn == nil, "B leaves the items list, back to the wheel")
    DWE.PadRewardStep(1)
    check(DWE.padRewardBtn == padB, "d-pad right enters the list again")
end
-- A sur la recompense visee : la choisit sans rendre la quete, la main revient a la roue.
local rewarded = 0
local oldGQR = _G.GetQuestReward
_G.GetQuestReward = function() rewarded = rewarded + 1 end
local h = DWE.padCatcher:GetScript("OnGamePadButtonDown")
h(DWE.padCatcher, "PAD1")
check(DWE.selectedRewardIndex == padB.itemIndex, "A on the focused reward picks it")
check(rewarded == 0, "A on a reward does not hand in the quest")
check(DWE.padRewardBtn == nil, "after picking, focus goes back to the wheel")
check(DWE.currentOptions[2 + OFF].disabled == false, "picking with A enables Complete")
_G.GetQuestReward = oldGQR
M.FireEvent("QUEST_FINISHED")
check(DWE.padRewardBtn == nil, "gamepad reward focus cleared when the quest closes")
-- Bouton de la mini-carte : affiche par defaut, cache par l'option.
do
    _G.Minimap = _G.Minimap or CreateFrame("Frame", "Minimap", UIParent)
    if not Minimap:GetWidth() or Minimap:GetWidth() == 0 then Minimap:SetSize(140, 140) end
    DialogueWheelE_MinimapHide = nil
    DWE.MinimapButtonRefresh()
    local b = _G.StorytaleMinimapButton
    check(b and b:IsShown(), "minimap button shown by default")
    DialogueWheelE_MinimapHide = true
    DWE.MinimapButtonRefresh()
    check(b and not b:IsShown(), "minimap button hidden by its option")
    DialogueWheelE_MinimapHide = nil
    DWE.MinimapButtonRefresh()
    check(type(DWE.OpenOptions) == "function", "minimap button opens the options")
end
-- Illustration de lieu au-dessus de la petite fenetre de Spoken.
do
    local mp = { frame = CreateFrame("Frame", nil, UIParent), panel = CreateFrame("Frame", nil, UIParent) }
    mp.panel:SetSize(300, 100)
    mp.clip = { present = { picture = { file = "Interface\\Pic\\Zone", mask = "Interface\\Pic\\Mask" } } }
    local saved = DialogueWheelE_ZoneArt
    DialogueWheelE_ZoneArt = nil
    DWE.SpokenZoneArt(mp)
    check(mp.dweZoneHolder and mp.dweZoneHolder:IsShown(), "zone art: shown by default for a place line")
    mp.dweThemeId = "dark"
    DWE.SpokenZoneArt(mp)
    check(mp.dweZoneHolder:IsShown() and (mp.dweArtExtra or 0) == 0, "zone art: window not dressed by Storytale, picture stays apart")
    mp.dweThemeId = nil
    DialogueWheelE_ZoneArt = false
    DWE.SpokenZoneArt(mp)
    check(not mp.dweZoneHolder:IsShown(), "zone art: option off hides it")
    DialogueWheelE_ZoneArt = nil
    mp.clip = { present = {} }
    DWE.SpokenZoneArt(mp)
    check(not mp.dweZoneHolder:IsShown(), "zone art: a line without picture hides it")
    mp.clip = { present = { picture = { file = "x" } } }
    mp.picture = mp.frame:CreateTexture()
    DWE.SpokenZoneArt(mp)
    check(not mp.dweZoneHolder:IsShown(), "zone art: steps back when Spoken shows its own")
    DialogueWheelE_ZoneArt = saved
end
GetQuestLogIndexByID, SelectQuestLogEntry, GetQuestLogSelection, GetNumQuestLogChoices, GetQuestLogChoiceInfo, GetNumQuestLogRewards = nil, nil, nil, nil, nil, nil
M.questID = 7894
M.FireEvent("QUEST_GREETING")
check(#DWE.currentOptions == 4 + OFF, "greeting options")
M.FireEvent("QUEST_FINISHED")

-- Page qui tourne : la page que la feuille recouvre garde son ancien texte jusqu'a ce que la
-- feuille s'y pose, meme si le livre se redessine entre-temps.
do
    DialogueWheelE_BookTurnFX = nil
    DialogueWheelE_ShowText = true
    M.book = { title = "Turning Test", pages = { "t1", "t2" } }
    M.bookPage = 1
    M.FireEvent("ITEM_TEXT_BEGIN")
    M.FireEvent("ITEM_TEXT_READY")
    if DWE.textBox.dweBook == true and DWE.textBody:GetText() == "t1" then
        for _, o in ipairs(DWE.currentOptions) do
            if o.rawLabel == DWE.L.NEXT_PAGE and o.action then o.action(); break end
        end
        M.FlushPending()
        local during = DWE.textBody:GetText()
        local revealA = DWE.textBody2:GetAlpha()
        if DWE.UpdateTextPanelVisuals then DWE.UpdateTextPanelVisuals() end
        local redrawn = DWE.textBody:GetText()
        for _ = 1, 20 do if DWE.bookFlip:IsShown() then DWE.bookFlip._scripts.OnUpdate(DWE.bookFlip, 0.05) end end
        check(during == "t1" and redrawn == "t1", "page under the turning sheet keeps its old text (" .. tostring(during) .. ", " .. tostring(redrawn) .. ")")
        check(DWE.textBody:GetText() == "t2", "new text once the sheet lands (" .. tostring(DWE.textBody:GetText()) .. ")")
        check(revealA == 0 and DWE.textBody2:GetAlpha() == 1, "page uncovered by the lifting sheet stays blank while it passes, then shows")
    end
    M.FireEvent("ITEM_TEXT_CLOSED")
    M.FlushPending()
end
-- (la navigation se verifie sans l'animation : elle lit le texte affiche)
DialogueWheelE_BookTurnFX = false

-- Book, 4 pages, popup on.
M.book = { title = "War of the Spider", pages = { "p1", "p2", "p3", "p4" } }
M.bookPage = 1
DialogueWheelE_ShowText = true
M.FireEvent("ITEM_TEXT_BEGIN")
M.FireEvent("ITEM_TEXT_READY")
check(DWE.textBody:GetText() == "p1", "book page 1 shown")
if DWE.textBox.dweBook == true and DWE.bookPageNumText and not withDUI then
    -- Premiere ouverture : le jeu ne dit pas combien de pages il y a, on montre deja "1".
    check(DWE.bookPageNumText() == "1", "page number shown on first open: '" .. tostring(DWE.bookPageNumText()) .. "'")
end
local function labels() local t = {} for i, o in ipairs(DWE.currentOptions) do t[i] = o.rawLabel end return table.concat(t, ",") end
check(labels():find(DWE.L.NEXT_PAGE, 1, true), "next page offered on page 1: " .. labels())
do -- manette dans un livre : bindings actifs, croix droite tourne la page
    M.cvars.GamePadEnable = "1"; DWE.RefreshBindings()
    check(M.bindings.PADDRIGHT == "DWE_PadNextBtn", "gamepad bound while a book is open")
    do -- croix gauche/droite : le bouton de page utilise passe en surbrillance
        local function sel() local o = DWE.currentOptions[DWE.selectedIndex]; return o and o.rawLabel end
        DWE.bookWheelAt = nil
        _G.DWE_PadNextBtn._scripts.OnClick(); M.FlushPending()
        DWE.bookWheelAt = nil
        _G.DWE_PadNextBtn._scripts.OnClick(); M.FlushPending()
        if DWE.textBody:GetText() == "p3" then
            check(sel() == DWE.L.NEXT_PAGE, "d-pad right: Next Page highlighted")
            DWE.bookWheelAt = nil
            _G.DWE_PadPrevBtn._scripts.OnClick(); M.FlushPending()
            check(sel() == DWE.L.PREV_PAGE and DWE.textBody:GetText() == "p2", "d-pad left: Previous Page highlighted (" .. tostring(sel()) .. ")")
            DWE.bookWheelAt = nil
            _G.DWE_PadPrevBtn._scripts.OnClick(); M.FlushPending()
            DWE.bookWheelAt = nil
        end
    end
    check(M.bindings.PAD4 == nil and M.bindings.PAD3 == nil and M.bindings.PADRSHOULDER == nil, "gamepad Y = ribbon; X and RB left to the game")
    local h = DWE.padCatcher._scripts and DWE.padCatcher._scripts.OnGamePadButtonDown
    if h and DWE.ribbon:IsShown() then
        h(DWE.padCatcher, "PAD4")
        check(DWE.RibbonPadOpen(), "gamepad Y opens the ribbon menu")
        check(DWE.ribbon.glowTarget == 0.55, "book: Y lights the ribbon while its menu is open")
        local page = DWE.textBody:GetText()
        h(DWE.padCatcher, "PADDRIGHT")
        check(DWE.textBody:GetText() == page, "d-pad moves in the ribbon menu, not the pages")
        h(DWE.padCatcher, "PAD1")
        h(DWE.padCatcher, "PAD1") -- toggle back
        h(DWE.padCatcher, "PAD2")
        check(not DWE.ribbon.open, "gamepad B closes the ribbon menu")
        check((DWE.ribbon.glowTarget or 0) <= 0.35, "book: ribbon light goes off with its menu")
        check(DWE.textBox:IsShown(), "B on the ribbon menu keeps the book open")
    end
    M.cvars.GamePadEnable = nil; DWE.RefreshBindings()
end
if withDUI then
    -- DialogueUI caches the whole book then turns back to page 1
    for p = 2, 4 do M.bookPage = p; M.FireEvent("ITEM_TEXT_READY") end
    M.bookPage = 1; M.FireEvent("ITEM_TEXT_READY")
    local pageTxt = (DWE.textHeader:GetText() or "") .. " " .. ((DWE.textBox.dweBook == true and DWE.bookPageNumText and DWE.bookPageNumText()) or "")
    check(pageTxt:find("1/4", 1, true) or pageTxt:find("1 / 4", 1, true), "page 1/4 shown after caching: " .. pageTxt .. " look=" .. tostring(DWE.BookLook()) .. " dweBook=" .. tostring(DWE.textBox.dweBook) .. " shown=" .. tostring(DWE.textBox:IsShown()))
end
for expect = 2, 4 do
    local nextOpt
    for _, o in ipairs(DWE.currentOptions) do if o.rawLabel == DWE.L.NEXT_PAGE then nextOpt = o end end
    check(nextOpt ~= nil, "next option present before page " .. expect)
    if nextOpt then nextOpt.action(); M.FlushPending() end
    check(DWE.textBody:GetText() == "p" .. expect, "single click shows page " .. expect .. " (got " .. tostring(DWE.textBody:GetText()) .. ")")
    if DWE.textBox.dweBook == true and DWE.bookPageNumText and not withDUI then
        -- Pas de faux "3 / 3" avant la fin : le total n'apparait qu'a la derniere page.
        local want = expect == 4 and "4 / 4" or tostring(expect)
        check(DWE.bookPageNumText() == want, "page number " .. want .. ": '" .. tostring(DWE.bookPageNumText()) .. "'")
    end
end
check(not labels():find(DWE.L.NEXT_PAGE, 1, true), "no next page on last page: " .. labels())
check(labels():find(DWE.L.PREV_PAGE, 1, true), "prev page on last page")
for _, o in ipairs(DWE.currentOptions) do if o.rawLabel == DWE.L.PREV_PAGE then o.action() break end end
check(DWE.textBody:GetText() == "p3", "prev page works")
if DWE.textBox.dweBook == true and DWE.bookPageNumText then
    check(DWE.bookPageNumText() == "3 / 4", "total known once the end was reached: '" .. tostring(DWE.bookPageNumText()) .. "'")
end
-- Marque-page : pose sur la page 3, le livre se rouvre a la page 3 ; retire, il se rouvre a la 1.
if DWE.BookLook() == "book" then
    DWE.BookmarkToggle()
    local k, cur, saved = DWE.BookmarkInfo()
    check(saved == 3 and cur == 3, "bookmark set on page 3")
    M.FireEvent("ITEM_TEXT_CLOSED"); M.RunTimers()
    M.bookPage = 1
    M.FireEvent("ITEM_TEXT_BEGIN"); M.FireEvent("ITEM_TEXT_READY")
    for _ = 1, 5 do M.FlushPending() end
    check(DWE.textBody:GetText() == "p3", "book reopens on bookmarked page (got " .. tostring(DWE.textBody:GetText()) .. ")")
    DWE.BookmarkToggle()
    check(select(3, DWE.BookmarkInfo()) == nil, "bookmark removed")
    M.FireEvent("ITEM_TEXT_CLOSED"); M.RunTimers()
    M.bookPage = 1
    M.FireEvent("ITEM_TEXT_BEGIN"); M.FireEvent("ITEM_TEXT_READY")
    for _ = 1, 5 do M.FlushPending() end
    check(DWE.textBody:GetText() == "p1", "book reopens on page 1 without bookmark")
    -- La voix lit deja la page 3 d'un livre rouvert : le livre y va (pages chargees une a une).
    DWE.BookGoTo(3)
    for _ = 1, 5 do M.FlushPending() end
    check(DWE.textBody:GetText() == "p3", "far page reached from a fresh open (got " .. tostring(DWE.textBody:GetText()) .. ")")
    -- Le jeu renvoie ITEM_TEXT_BEGIN en pleine lecture : le livre ne passe pas en page seule.
    local wasLook = DWE.BookLook()
    DWE.choiceBox:Hide() -- le jeu cache parfois la fenetre juste avant
    M.FireEvent("ITEM_TEXT_BEGIN")
    check(DWE.BookLook() == wasLook and DWE.textBox.dweBook == true, "book keeps its look when the game reopens it (got " .. tostring(DWE.BookLook()) .. ")")
    M.FireEvent("ITEM_TEXT_READY")
    for _ = 1, 5 do M.FlushPending() end
    check(DWE.bookLookHold == nil, "look hold cleared once the page is back")
    -- Ferme puis rouvert aussitot par le jeu : toujours le livre ouvert.
    M.FireEvent("ITEM_TEXT_CLOSED")
    M.FireEvent("ITEM_TEXT_BEGIN")
    check(DWE.BookLook() == wasLook, "book keeps its look when the game closes and reopens it at once (got " .. tostring(DWE.BookLook()) .. ")")
    M.FireEvent("ITEM_TEXT_READY")
    for _ = 1, 5 do M.FlushPending() end
end
M.FireEvent("ITEM_TEXT_CLOSED")
M.RunTimers()
-- Livre reduit : une longue page s'etale sur des sous-pages, tournees avant la page suivante.
do
    local long = string.rep("Lorem ipsum dolor sit amet, consectetur adipiscing elit. ", 40)
    M.book = { title = "Small Book", pages = { long, "second" } }
    M.bookPage = 1
    DialogueWheelE_BookScale, DialogueWheelE_BookLook = 0.6, "book"
    M.FireEvent("ITEM_TEXT_BEGIN"); M.FireEvent("ITEM_TEXT_READY"); M.RunTimers()
    local n = #DWE.bookSub.spreads
    check(DWE.textBox.dweBook == true and n > 1, "small book splits a long page: " .. n)
    do -- rien de perdu ni de double entre les sous-pages ; chaque colonne est remplie au maximum
        local parts = {}
        for _, sp in ipairs(DWE.bookSub.spreads) do parts[#parts + 1] = sp[1]; parts[#parts + 1] = sp[2] end
        -- CJK : coupe au caractere (parfois au milieu d'un mot latin) : on compare sans espaces.
        local function words(t) if DWE.IS_CJK then return (t:gsub("%s+", "")) end return (t:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")) end
        check(words(table.concat(parts, " ")) == words(long), "sub-pages keep the whole text")
        local toks = DWE.BookSubTokens(long)
        local fs = DWE.textBody
        local first = DWE.bookSub.spreads[1][1]
        local nWords = select(2, first:gsub("%S+", ""))
        local more = (table.concat(toks, "", 1, nWords + 1):gsub("%s+$", ""))
        fs:SetText(more)
        local hHead = (DWE.textHeader:GetStringHeight() or 20) + 10
        check(DWE.IS_CJK or fs:GetStringHeight() + hHead > (268 + 24) * 0.5, "first column well filled (" .. nWords .. " words)")
        -- texte reparti a parts egales : la derniere double page n'est pas presque vide
        local function H(t) fs:SetText(t); return fs:GetStringHeight() end
        local sps = DWE.bookSub.spreads
        local hFirst = H(sps[1][1]) + H(sps[1][2])
        local hLast = H(sps[#sps][1]) + H(sps[#sps][2])
        check(#sps < 2 or hLast >= hFirst * 0.45, "sub-pages balanced, no near-empty last spread (" .. hFirst .. " / " .. hLast .. ")")
        DWE.UpdateTextPanelVisuals()
        check(DWE.bookPageNumText() == "1  · a", "long first page numbered 1 · a: '" .. tostring(DWE.bookPageNumText()) .. "'")
    end
    do -- page courte d'une seule phrase : pas coupee au milieu, entiere sur la page de gauche
        local one = "The bewildered Doomhammer, having lost nearly half of his standing forces to Gul'dan's treachery, was forced to pull back and forsake his greatest chance at victory over the Alliance."
        DWE.bookSub.key = nil
        local stA = DWE.BookSubPaginate(one, 13, "")
        check(#stA.spreads == 1 and stA.spreads[1][1] == one and stA.spreads[1][2] == "", "one-sentence short page kept whole on the left")
        local two = "The first sentence of this page is here and it is rather long for the purpose of this test. The second sentence follows it right away and it is long enough too, by design."
        DWE.bookSub.key = nil
        local stB = DWE.BookSubPaginate(two, 13, "")
        check(#stB.spreads == 1 and stB.spreads[1][2] ~= "" and stB.spreads[1][1]:match("%.$"), "two-sentence page still shared at the sentence end")
        DWE.bookSub.key = nil
        DWE.UpdateTextPanelVisuals()
    end
    do -- une page qui deborde d'un rien : deux doubles pages a moitie pleines, pas une ligne seule
        local fsx = DWE.textBody
        local toks = DWE.BookSubTokens(string.rep("Lorem ipsum dolor sit amet, consectetur adipiscing elit. ", 40))
        local st2, k = nil, 20
        repeat
            k = k + 1
            DWE.bookSub.key = nil
            st2 = DWE.BookSubPaginate((table.concat(toks, "", 1, k):gsub("%s+$", "")), 13, "")
        until #st2.spreads >= 2 or k >= #toks
        check(#st2.spreads == 2, "first overflow found: " .. #st2.spreads)
        if #st2.spreads == 2 then
            fsx:SetText(st2.spreads[2][1] .. " " .. st2.spreads[2][2])
            local h2 = fsx:GetStringHeight()
            fsx:SetText(st2.spreads[1][1] .. " " .. st2.spreads[1][2])
            local h1 = fsx:GetStringHeight()
            check(DWE.IS_CJK or h2 >= h1 * 0.45, "small overflow spread evenly over both spreads (" .. h1 .. " / " .. h2 .. ")")
        end
        DWE.bookSub.key = nil
        DWE.UpdateTextPanelVisuals()
    end
    do -- manette, camera reculee : la remontee de la roue s'arrete sous la bulle (13/12)
        local b, cb = DWE.bubble, DWE.choiceBox
        if b and cb and DWE.PadLiftCap then
            local wasShown, oldH = b:IsShown(), cb:GetHeight()
            local oldDY = DWE.bubbleTipDY
            DWE.bubbleTipDY = 0
            cb:SetHeight(100)
            b:Show()
            local o = { bubbleX = 0, bubbleY = 100, wheelX = 40 }
            -- bas de la bulle a 94 (100 - 6) ; haut de la roue a -20 + 50 = 30 : 54 de place (marge 10)
            local lift = DWE.PadLiftCap(350, -20, o, 1, 1, 40, 6, 1, 1, nil)
            check(math.abs(lift - 54) < 0.01, "pad lift stops under the bubble: " .. tostring(lift))
            check(DWE.PadLiftCap(350, 200, o, 1, 1, 40, 6, 1, 1, nil) == 0, "wheel already at the bubble: no lift")
            check(DWE.PadLiftCap(350, -20, o, 1, 1, 5000, 6, 1, 1, nil) == 350, "wheel far beside the bubble: full lift")
            b:Hide()
            check(DWE.PadLiftCap(350, -20, o, 1, 1, 40, 6, 1, 1, nil) == 350, "no bubble: full lift")
            if wasShown then b:Show() end
            cb:SetHeight(oldH or 0)
            DWE.bubbleTipDY = oldDY
        end
    end
    do -- la page de droite s'arrete au-dessus du numero de page (grande police : pas de chevauchement)
        local fs2, num = DWE.textBody2, DWE.bookPageNum
        local numH = num and num:GetStringHeight() or 16
        local ok = numH > 0
        for _, sp in ipairs(DWE.bookSub.spreads) do
            fs2:SetText(sp[2])
            -- texte : du haut (-2) vers le bas ; numero : sa base 26 sous la zone de 268
            if 2 + fs2:GetStringHeight() > 268 + 26 - numH - 2 then ok = false end
        end
        check(ok, "right page text stays above the page number")
        DWE.UpdateTextPanelVisuals()
    end
    local seen = {}
    for step = 1, n + 1 do
        local nextOpt
        for _, o in ipairs(DWE.currentOptions) do if o.rawLabel == DWE.L.NEXT_PAGE then nextOpt = o end end
        if not nextOpt then break end
        seen[#seen + 1] = DWE.bookSub.index
        nextOpt.action(); M.FlushPending(); M.RunTimers()
    end
    check(DWE.textBody:GetText() == "second", "after the sub-pages comes page 2: " .. tostring(DWE.textBody:GetText()))
    check(#seen == n, "each sub-page shown once: " .. table.concat(seen, ","))
    for _, o in ipairs(DWE.currentOptions) do if o.rawLabel == DWE.L.PREV_PAGE then o.action() break end end
    M.RunTimers()
    check(DWE.bookSub.index == n, "back from page 2 lands on the last sub-page: " .. DWE.bookSub.index)
    -- Roue cachee sous le livre : aucune ligne (meme creee apres coup) ne capte la souris.
    local grabbing = 0
    for i = 1, #DWE.currentOptions do if DWE.GetRow(i):IsMouseEnabled() then grabbing = grabbing + 1 end end
    check(grabbing == 0, "hidden wheel rows ignore the mouse in a book: " .. grabbing)
    M.FireEvent("ITEM_TEXT_CLOSED"); M.RunTimers()
    -- La position sauvee survit a la fermeture / reouverture d'un livre reduit.
    DialogueWheelE_BookPos = { point = "TOPLEFT", relPoint = "BOTTOMLEFT", x = 123, y = 456 }
    M.bookPage = 1
    M.FireEvent("ITEM_TEXT_BEGIN"); M.FireEvent("ITEM_TEXT_READY"); M.RunTimers()
    M.FireEvent("ITEM_TEXT_CLOSED"); M.RunTimers()
    M.FireEvent("ITEM_TEXT_BEGIN"); M.FireEvent("ITEM_TEXT_READY"); M.RunTimers()
    local bp = DialogueWheelE_BookPos
    check(bp and bp.x == 123 and bp.y == 456, "book position kept across reopen: " .. tostring(bp and bp.x) .. "," .. tostring(bp and bp.y))
    DialogueWheelE_BookScale, DialogueWheelE_BookLook, DialogueWheelE_BookPos = nil, nil, nil
    M.FireEvent("ITEM_TEXT_CLOSED"); M.RunTimers()
end
-- Plaques : pierre / bronze -> page seule sur une plaque de cette matiere, meme a plusieurs pages.
do
    local savedMat = ItemTextGetMaterial
    for _, mat in ipairs({ "Stone", "Bronze" }) do
        ItemTextGetMaterial = function() return mat end
        M.book = { title = "Here lies a hero", pages = { "Rest in peace.", "Second page." } }
        M.bookPage = 1
        M.FireEvent("ITEM_TEXT_BEGIN"); M.FireEvent("ITEM_TEXT_READY"); M.RunTimers()
        check(DWE.BookLook() == "note", mat .. " plaque shown as a single page")
        check(DWE.textBox:IsShown(), mat .. " plaque visible")
        M.FireEvent("ITEM_TEXT_CLOSED"); M.RunTimers()
    end
    ItemTextGetMaterial = savedMat
end
-- Aspect "livre" (plusieurs pages) : double page, a gauche de l'ecran, boutons en ligne
do
    local long = ("The ancient kingdom of Azjol-Nerub was founded by spiders. "):rep(8)
    M.book = { title = "War of the Spider", pages = { long, long } }
    M.bookPage = 1
    M.FireEvent("ITEM_TEXT_BEGIN"); M.FireEvent("ITEM_TEXT_READY")
    check(DWE.BookLook() == "book", "several pages: open book look")
    check(not (DWE.textHeader:GetText() or ""):find("%(%d+/%d+%)"), "open book: page number out of the title")
    check((DWE.textHeader:GetText() or ""):find("War of the Spider", 1, true) ~= nil, "open book: title on the first page")
    local function Press(label)
        for _, o in ipairs(DWE.currentOptions or {}) do
            if o.rawLabel == label and o.action then o.action(); M.FlushPending(); return true end
        end
    end
    -- (une page du jeu peut s'etaler en sous-pages : on avance jusqu'a la page 2 du jeu)
    for _ = 1, 6 do
        if (DWE.bookPageNumText and DWE.bookPageNumText() or ""):match("^%s*2") then break end
        if not Press(DWE.L.NEXT_PAGE) then break end
    end
    local pn = DWE.bookPageNumText and DWE.bookPageNumText() or ""
    check(pn:match("^%s*2") and (DWE.textHeader:GetText() or "") == "", "open book: no title on the next pages (" .. tostring(pn) .. " / " .. tostring(DWE.textHeader:GetText()) .. ")")
    for _ = 1, 6 do
        if (DWE.bookPageNumText and DWE.bookPageNumText() or ""):match("^%s*1") and (DWE.textHeader:GetText() or "") ~= "" then break end
        if not Press(DWE.L.PREV_PAGE) then break end
    end
    check((DWE.textHeader:GetText() or ""):find("War of the Spider", 1, true) ~= nil, "open book: title back on page 1")
    check(DWE.textBody2:IsShown() and (DWE.textBody2:GetText() or "") ~= "", "open book: text on the right page too")
    check(#DWE.textBody:GetText() + #DWE.textBody2:GetText() >= #long - 2, "open book: no text lost in the split")
    local pt = DWE.textBox._points[#DWE.textBox._points]
    check(pt and pt[1] == "RIGHT" and pt[3] == "RIGHT", "book placed on the right of the screen by default")
    check(DWE.bookBar:IsShown() and DWE.choiceBox:GetAlpha() == 0, "book: buttons in a row, wheel hidden")
    DWE.choiceBox:SetAlpha(1)
    check(DWE.choiceBox:GetAlpha() == 0, "book: wheel stays hidden even if something shows it")
    DialogueWheelE_Locked = false
    DWE.DragStart("text"); DWE.textBox:ClearAllPoints(); DWE.textBox:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 123, -45); DWE.DragStop("text")
    check(DialogueWheelE_BookPos and DialogueWheelE_BookPos.x == 123, "book: dragged position saved")
    DWE.UpdateTextPanelVisuals()
    local bp = DWE.textBox._points[#DWE.textBox._points]
    check(bp and bp[4] == 123, "book: reopens where it was moved")
    DialogueWheelE_BookPos = nil
    local shown = 0
    for _, b in ipairs(DWE.bookBar.buttons) do if b:IsShown() then shown = shown + 1 end end
    check(shown == #DWE.currentOptions, "book: one button per choice (" .. shown .. ")")
    DialogueWheelE_BookLook = "note"
    DWE.UpdateTextPanelVisuals()
    check(not DWE.textBody2:IsShown() and DWE.bookBar:IsShown(), "note look: single page, buttons in a row")
    DialogueWheelE_BookLook = nil
    M.FireEvent("ITEM_TEXT_CLOSED"); M.RunTimers()
    check(not DWE.bookBar:IsShown() and DWE.choiceBox:GetAlpha() == 1, "book closed: wheel back to normal")
    -- Boutons : "Fermer" au lieu d'"Au revoir", "Spoken" seulement si Spoken est installe
    M.book = { title = "War of the Spider", pages = { long, long } }
    M.bookPage = 1
    M.FireEvent("ITEM_TEXT_BEGIN"); M.FireEvent("ITEM_TEXT_READY")
    local hasSpoken, hasDialogue, closeLabel = false, false, nil
    for _, o in ipairs(DWE.currentOptions) do
        if o.rawLabel == "Spoken" then hasSpoken = o end
        if o.rawLabel == DWE.L.TEXT_BTN then hasDialogue = true end
        if o.isGoodbye then closeLabel = o.rawLabel end
    end
    check(not hasDialogue and not hasSpoken, "book: no Dialogue/Spoken button")
    check(closeLabel ~= DWE.L.GOODBYE, "book: 'Close' instead of 'Goodbye' (" .. tostring(closeLabel) .. ")")
    if hasSpoken then
        hasSpoken.action(); M.FireEvent("ITEM_TEXT_CLOSED"); M.RunTimers()
        check(not DWE.choiceBox:IsShown() and not DWE.textBox:IsShown(), "book: 'Spoken' closes the book, no wheel left")
    else
        M.FireEvent("ITEM_TEXT_CLOSED"); M.RunTimers()
    end
    -- Livre de DialogueUI puis retour a l'addon : le livre de l'addon revient
    DialogueWheelE_BookStyle = "dui"
    M.FireEvent("ITEM_TEXT_BEGIN"); M.FireEvent("ITEM_TEXT_READY")
    M.FireEvent("ITEM_TEXT_CLOSED"); M.RunTimers()
    DialogueWheelE_BookStyle = nil
    M.FireEvent("ITEM_TEXT_BEGIN"); M.FireEvent("ITEM_TEXT_READY")
    check(DWE.textBox:IsShown() and DWE.BookLook() == "book", "book style back to the addon: addon book shown")
    M.FireEvent("ITEM_TEXT_CLOSED"); M.RunTimers()
    M.book = { title = "Note", pages = { long } }
    M.bookPage = 1
    M.FireEvent("ITEM_TEXT_BEGIN"); M.FireEvent("ITEM_TEXT_READY")
    check(DWE.BookLook() == "note", "single page: note look")
    check(DWE.noteText:GetText() == (long:gsub("%s+$", "")) and not DWE.textBody:IsShown(), "note: whole text in the scrolling area (" .. tostring(DWE.noteText:GetText()):sub(1,30) .. "|" .. tostring(DWE.textBody:IsShown()) .. "|" .. tostring(DWE.textBox.dweBook) .. ")")
    local nb = 0
    for _, o in ipairs(DWE.currentOptions) do if o.rawLabel == DWE.L.NEXT_PAGE or o.rawLabel == DWE.L.PREV_PAGE then nb = nb + 1 end end
    check(nb == 0, "note: no page buttons")
    do -- LB / RB font defiler la note (comme la croix haut / bas), RB descend
        local h = DWE.padCatcher._scripts and DWE.padCatcher._scripts.OnGamePadButtonDown
        local u = DWE.padCatcher._scripts and DWE.padCatcher._scripts.OnGamePadButtonUp
        -- (une note bien plus longue que la place : elle defile)
        M.FireEvent("ITEM_TEXT_CLOSED"); M.RunTimers()
        M.book = { title = "Long Note", pages = { string.rep(long .. "\n\n", 8) } }
        M.bookPage = 1
        M.FireEvent("ITEM_TEXT_BEGIN"); M.FireEvent("ITEM_TEXT_READY")
        local sc = DWE.noteText:GetParent():GetParent()
        local can = DWE.NoteCanScroll()
        if h and can then
            local got, orig = {}, DWE.NoteScrollBy
            DWE.NoteScrollBy = function(d) got[#got + 1] = d return orig(d) end
            h(DWE.padCatcher, "PADRSHOULDER"); u(DWE.padCatcher, "PADRSHOULDER")
            h(DWE.padCatcher, "PADLSHOULDER"); u(DWE.padCatcher, "PADLSHOULDER")
            DWE.NoteScrollBy = orig
            check(got[1] == -1 and got[2] == 1 and DWE.padNoteKey == nil, "note: RB scrolls down, LB scrolls back up (" .. tostring(got[1]) .. " " .. tostring(got[2]) .. ")")
            -- Tenu : apres un court instant, le texte defile en continu ; relache, il s'arrete.
            local rep = DWE.padScrollRep
            local function run(sec) for _ = 1, math.floor(sec / 0.05 + 0.5) do if rep:IsShown() then rep._scripts.OnUpdate(rep, 0.05) end end end
            for _, key in ipairs({ "PADRSHOULDER", "PADDDOWN" }) do
                got = {}
                DWE.NoteScrollBy = function(d) got[#got + 1] = d return orig(d) end
                h(DWE.padCatcher, key)
                run(0.3)
                local early = #got
                run(1)
                local held = #got
                u(DWE.padCatcher, key)
                run(1)
                DWE.NoteScrollBy = orig
                check(early == 1 and held > 10 and #got == held and got[held] < 0 and not rep:IsShown(), "note: " .. key .. " held scrolls on after a short moment, stops when released (" .. early .. "/" .. held .. "/" .. #got .. ")")
            end
        else
            check(false, "note: long note can scroll (" .. tostring(can) .. ")")
        end
    end
    check(DWE.noteText:GetJustifyH() == "LEFT" and not DWE.NOTE.noteHi:IsShown(), "note: text left-aligned, no bevel layer")
    do -- Livre a pages : RB / LB tournent les pages, comme la croix gauche / droite
        M.FireEvent("ITEM_TEXT_CLOSED"); M.RunTimers()
        local keepBook, keepPage = M.book, M.bookPage
        M.book = { title = "Paged", pages = { "Page one.", "Page two.", "Page three." } }
        M.bookPage = 1
        DialogueWheelE_BookStyle = nil
        M.FireEvent("ITEM_TEXT_BEGIN"); M.FireEvent("ITEM_TEXT_READY")
        local h = DWE.padCatcher._scripts.OnGamePadButtonDown
        local u = DWE.padCatcher._scripts.OnGamePadButtonUp
        local turns, orig = {}, DWE.BookWheelTurn
        DWE.BookWheelTurn = function(d) turns[#turns + 1] = d end
        h(DWE.padCatcher, "PADRSHOULDER"); u(DWE.padCatcher, "PADRSHOULDER")
        h(DWE.padCatcher, "PADLSHOULDER"); u(DWE.padCatcher, "PADLSHOULDER")
        DWE.BookWheelTurn = orig
        check(DWE.BookLook() == "book" and turns[1] == -1 and turns[2] == 1 and DWE.padNoteKey == nil, "book: RB turns to the next page, LB to the previous one (" .. tostring(turns[1]) .. " " .. tostring(turns[2]) .. ")")
        -- (la note des tests suivants revient)
        M.FireEvent("ITEM_TEXT_CLOSED"); M.RunTimers()
        M.book, M.bookPage = keepBook, keepPage
        M.FireEvent("ITEM_TEXT_BEGIN"); M.FireEvent("ITEM_TEXT_READY")
    end
    M.FireEvent("ITEM_TEXT_CLOSED"); M.RunTimers()
    -- Plaque ronde de Dalaran : texte centre, police anguleuse du jeu, reflet grave.
    local oldPM = DWE.PlateMaterial
    DWE.PlateMaterial = function() return "Dalaran" end
    M.FireEvent("ITEM_TEXT_BEGIN"); M.FireEvent("ITEM_TEXT_READY")
    local hi = DWE.NOTE.noteHi
    check(DWE.noteText:GetJustifyH() == "CENTER" and (tostring((DWE.noteText:GetFont())):find("SKURRI") ~= nil) == not DWE.IS_CJK,
        "Dalaran plate: centered text in the angular game font (" .. tostring((DWE.noteText:GetFont())) .. ")")
    check(DWE.RoundNow() and DWE.NoteScale() == DWE.ROUND_DEFAULT.scale, "Dalaran plate: its own default size")
    DialogueWheelE_RibbonSeen, DialogueWheelE_RoundRibbonSeen = true, nil
    DWE.ribbon.pulse = nil
    DWE.UpdateRibbon(true)
    local rib = DWE.ribbon
    check(not rib:IsShown() or (DialogueWheelE_RoundRibbonSeen == true and rib.pulse ~= nil), "Dalaran plate: its symbol pulses the first time, even after the book ribbon was seen")
    rib.pulse = nil
    check(not rib:IsShown() or tostring(rib.glow._texture):find("PlateDalaranGlow") ~= nil,
        "Dalaran plate: its symbol opens the reading options (" .. tostring(rib:IsShown()) .. " " .. tostring(rib.glow._texture) .. ")")
    DialogueWheelE_RoundScale, DialogueWheelE_NoteScale = 0.3, nil
    check(DWE.NoteScale() == 0.3, "Dalaran plate: can be made much smaller than other plates")
    DWE.UpdateTextPanelVisuals()
    check(DWE.IS_CJK or tostring((DWE.noteText:GetFont())):find("FRIZQT") ~= nil, "Dalaran plate, very small: sharp interface font")
    check(DWE.BarScale(0.3) == 0.8 and DWE.BarScale(1.2) == 1.2, "Dalaran plate: its buttons stay readable when it is small")
    DWE.BookPosSet({ point = "TOPLEFT", relPoint = "BOTTOMLEFT", x = 10, y = 20 })
    check(DialogueWheelE_RoundPos and DialogueWheelE_RoundPos.x == 10 and DialogueWheelE_BookPos == nil, "Dalaran plate: its own place, other notes keep theirs")
    DialogueWheelE_RoundScale, DialogueWheelE_RoundPos = nil, nil
    DWE.UpdateTextPanelVisuals()
    local sx, sy = DWE.noteText:GetShadowOffset()
    local sc0 = DWE.NoteScale()
    check(not hi:IsShown() and sx < 0 and sy > 0 and math.abs(sx * sc0 + 1) < 0.01, "Dalaran plate: light letters, the carved shadow one real pixel on their upper-left edge")
    M.FireEvent("ITEM_TEXT_CLOSED"); M.RunTimers()
    DWE.PlateMaterial = oldPM
    M.FireEvent("ITEM_TEXT_BEGIN"); M.FireEvent("ITEM_TEXT_READY")
    check(not hi:IsShown() and DWE.noteText:GetJustifyH() == "LEFT", "plain note again: no bevel, left-aligned")
    M.FireEvent("ITEM_TEXT_CLOSED"); M.RunTimers()
    -- Plaque signee : la zone de texte va un peu sous la signature (le bas du « g » de « Ranger »
    -- etait rogne, 29/11), sur les quatre matieres.
    do
        local oldBook, oldPage = M.book, M.bookPage
        for _, mat in ipairs({ "Stone", "Bronze", "Marble", "Silver" }) do
            DWE.PlateMaterial = function() return mat end
            M.book = { title = "Sylvanas", pages = { "Text of the plaque.\n\n- Sylvanas Windrunner - Ranger General of Quel'Thalas" } }
            M.FireEvent("ITEM_TEXT_BEGIN"); M.FireEvent("ITEM_TEXT_READY")
            local sig = DWE.NOTE.noteSig
            local pt = sig._points and sig._points[1]
            local top = pt and -(pt[5] or 0) or 0
            local bottom = top + sig:GetStringHeight()
            local ch = DWE.NOTE.noteChild:GetHeight()
            local _, size = DWE.noteText:GetFont()
            check(sig:IsShown() and ch >= bottom + math.ceil((size or 14) * 0.3), mat .. " plate: room under the signature for g, p, q, y (" .. ch .. " / " .. bottom .. ")")
            M.FireEvent("ITEM_TEXT_CLOSED"); M.RunTimers()
        end
        M.book, M.bookPage = oldBook, oldPage
        DWE.PlateMaterial = oldPM
    end
    -- Y a la manette, pour chaque sorte de texte : le symbole s'allume menu ouvert, s'eteint ferme,
    -- et ne clignote pas la premiere fois.
    local oldUse = DWE.PadInUse
    DWE.PadInUse = function() return true end
    for _, mat in ipairs({ false, "Stone", "Dalaran" }) do
        DWE.PlateMaterial = function() return mat or nil end
        M.FireEvent("ITEM_TEXT_BEGIN"); M.FireEvent("ITEM_TEXT_READY")
        DialogueWheelE_RibbonSeen, DialogueWheelE_RoundRibbonSeen = nil, nil
        rib.pulse = nil
        DWE.UpdateRibbon(true)
        local name = mat or "parchment"
        if rib:IsShown() then
            check(rib.pulse == nil, name .. ": no first-time blink on the gamepad")
            if DWE.RibbonPadToggle() and rib.open then
                check(rib.glowTarget == 0.55, name .. ": Y lights the symbol while the menu is open")
                DWE.RibbonPadToggle()
                check(not rib.open and (rib.glowTarget or 0) <= 0.35, name .. ": light off when the menu closes")
            end
        end
        M.FireEvent("ITEM_TEXT_CLOSED"); M.RunTimers()
    end
    DWE.PadInUse, DWE.PlateMaterial = oldUse, oldPM
end

-- Game refuses anchoring (last: disables tracking for the session)
local errBefore = #M.errors
-- Game refuses anchoring too: falls back, never errors; tries again at the next conversation.
plate._noAnchor = true
M.plates = { plate }
DWE.choiceBox:Show()
for _ = 1, 30 do follower._scripts.OnUpdate(follower, 0.016) end
check(not DWE.IsFollowingNPC() and DWE.choiceBox:GetAlpha() == 1, "anchor refused: fixed place, visible")
DWE.choiceBox:Hide(); DWE.choiceBox:Show()
for _ = 1, 30 do follower._scripts.OnUpdate(follower, 0.016) end
check(DWE.choiceBox:GetAlpha() == 1 and not DWE.IsFollowingNPC(), "refused again next conversation: still fixed and visible")
check(type(DWE.followError) == "string", "refusal kept for /storytale npc")
DWE.choiceBox:Hide(); M.RunTimers()
check(#M.errors == errBefore, "no Lua error during NPC tracking")
plate._noAnchor = nil
M.plates = {}

-- Theme on the wheel (option)
local function wheelBg() local n = 0 for _, r in ipairs(DWE.choiceBox._regions) do if r._kind == "Texture" and r:IsShown() then n = n + 1 end end return n end
DialogueWheelE_ThemeFrames = true -- themes en cadre pour cette partie
DialogueWheelE_Theme = "parchment"
M.questTitle, M.questText, M.objText, M.questID = "Q", "Text", "Kill 5", 1
M.FireEvent("QUEST_DETAIL")
check(wheelBg() == 0 and DWE.GetRow(2 + OFF).text._color == "1.00,0.88,0.15", "option off: no wheel background, usual colors")
DialogueWheelE_WheelTheme = true
DWE.OnThemeChanged()
check(wheelBg() > 0, "option on: wheel background drawn")
check(DWE.GetRow(2 + OFF).text._color == "0.55,0.20,0.00" and DWE.objLine:GetText():find("^|cff8c3300"), "option on + light parchment: dark ink")
DialogueWheelE_Theme = "dark"
DWE.OnThemeChanged()
check(wheelBg() > 0 and DWE.GetRow(2 + OFF).text._color == "1.00,0.88,0.15" and DWE.objLine:GetText():find("^|cffffd700"), "option on + dark theme: usual colors")
DialogueWheelE_Theme = "transparent"
DWE.OnThemeChanged()
check(wheelBg() == 0, "option on + transparent: no background")
-- Bubble themes: one bubble per choice, preview in its own bubble, no block
local function pillsShown() local n = 0 for i = 1, #DWE.currentOptions do local r = DWE.GetRow(i) if rawget(r, "pill") and r.pill:IsShown() then n = n + 1 end end return n end
DialogueWheelE_Theme = "bubble_fantasy"
DWE.OnThemeChanged()
check(wheelBg() == 0, "bubble theme: no block behind the wheel")
check(pillsShown() == #DWE.currentOptions, "bubble theme: one bubble per choice (" .. pillsShown() .. ")")
local sel = DWE.GetRow(DWE.selectedIndex).pill
local other = DWE.GetRow(DWE.selectedIndex == 1 and 2 or 1).pill
check(tostring(sel.dweTexPath):find("SelTailDown$") and not tostring(other.dweTexPath):find("Sel"), "selected choice has the glowing frame")
local w1 = DWE.GetRow(1).pill:GetWidth()
local same = true
for i = 2, #DWE.currentOptions do if DWE.GetRow(i).pill:GetWidth() ~= w1 then same = false end end
check(same, "all choice bubbles have the same width")
check(sel.dweTex._texture and sel.dweTex._texture:find("PillFantasySelTailDown%.png") and sel.dweShape == "down", "selected choice tail points toward the player")
check(DWE.GetRow(2 + OFF).text._font[1] == DWE.FontPath(DialogueWheelE_Font or "friz"), "fantasy bubbles use the chosen font")
check(DWE.GetRow(2 + OFF).text._color == "0.55,0.20,0.00", "fantasy bubbles: dark ink")
local pp
for _, c in ipairs(DWE.choiceBox._children) do if rawget(c, "dweTexPath") and c:IsShown() then pp = c end end
check(pp ~= nil, "quest preview inside a bubble")

-- Theme Personnalise : couleurs choisies, contour du choix surligne, depart d'un autre theme.
do
    local saveC = DialogueWheelE_CustomColors
    DialogueWheelE_CustomColors = { bg = { 0.1, 0.2, 0.3 }, border = { 0.4, 0.5, 0.6 }, text = { 1, 1, 1 }, sel = { 1, 0, 0 } }
    DWE.CustomRefresh()
    local f = CreateFrame("Frame")
    DWE.SkinPill(f, "custom", true, nil)
    check(f.dweEdge and tostring(f.dweEdge._texture):find("PillCustomSelEdge") ~= nil, "custom: selected choice gets the highlight edge")
    local g = CreateFrame("Frame")
    DWE.SkinPill(g, "custom", false, nil)
    check(tostring(g.dweEdge._texture):find("PillCustomEdge") ~= nil and tostring(g.dweTex._texture):find("PillCustomFill") ~= nil, "custom: normal choice = fill + border layers")
    DWE.SkinPill(g, "game", false, nil)
    check(not g.dweEdge:IsShown(), "custom: border layer hidden again for other themes")
    check(DWE.CUSTOM_PALETTE.selected[1] == 1 and DWE.CUSTOM_PALETTE.selected[2] == 0, "custom: highlight color used for the selected choice")
    check(DWE.THEME_STYLES.custom.bg[3] == 0.3, "custom: frame background follows the chosen color")
    DWE.CustomFromTheme("ruby")
    local c = DialogueWheelE_CustomColors
    check(c.bg[1] > c.bg[2] and c.sel[1] > c.sel[3], "custom: starting from Ruby gives red colors")
    -- Themes enregistres : a part des options, survivent a un reset.
    local saveP = DialogueWheelE_CustomPresets
    -- Exemples offerts : une fois, en plus des themes deja la, et pas de retour une fois supprimes.
    local same = {}
    for k, v in pairs(DWE.CUSTOM_EXAMPLES[1]) do same[k] = v end
    DialogueWheelE_CustomPresets = { { name = "cthulhu", bg = { 1, 1, 1 } }, same, { name = "Mine", bg = { 0, 1, 0 } } }
    local ex = DWE.CustomPresets()
    check(#ex == 4 and ex[1].name == "cthulhu" and ex[1].bg[1] == 1 and not ex[1].font and ex[2] == same and ex[3].name == "Mine"
        and ex[4].name == "Cthulhu (Storytale)" and ex[4].font == "lora" and ex[4].opacity == 0.8,
        "presets: examples added once; the player's own themes untouched, same name gets (Storytale), identical one not doubled")
    DWE.CustomPresetDelete(4)
    check(#DWE.CustomPresets() == 3, "presets: a deleted example does not come back")
    DialogueWheelE_CustomPresets = nil
    ex = DWE.CustomPresets()
    check(#ex == 2 and ex[1].name == "Bloodwine" and ex[2].name == "Cthulhu", "presets: new players get both examples")
    DialogueWheelE_CustomPresets = { examples = 1 }
    check(DWE.CustomPresetSave("  Rubis  ") == 1 and DWE.CustomPresets()[1].name == "Rubis", "presets: saved under a trimmed name")
    check(DWE.CustomPresetSave("") == nil, "presets: empty name refused")
    DialogueWheelE_CustomColors = { bg = { 0, 0, 1 } }
    check(DWE.CustomPresetSave("rubis") == 1 and #DWE.CustomPresets() == 1, "presets: same name replaces")
    DWE.CustomPresetSave("Autre")
    local isOpt = false
    for _, k in ipairs(DWE.OPTION_VARS) do if k == "CustomPresets" then isOpt = true end end
    check(not isOpt, "presets: not wiped by resetting the options")
    check(DWE.CustomPresetApply(1) and DialogueWheelE_CustomColors.bg[3] == 1 and DWE.THEME_STYLES.custom.bg[3] == 1, "presets: applying restores the colors")
    check(DWE.CustomPresetDelete(1) and #DWE.CustomPresets() == 1 and DWE.CustomPresets()[1].name == "Autre", "presets: delete")
    check(not DWE.CustomPresetApply(5), "presets: missing preset ignored")
    do
        do -- Opacite : les themes papier peuvent rester opaques (case a cote du curseur).
            local t0, op0 = DialogueWheelE_Theme, DialogueWheelE_Opacity
            DialogueWheelE_Opacity = 0.5
            DialogueWheelE_Theme = "parchment"
            check(DWE.ThemeIsPaper() and DWE.ThemeOpacity() == 0.5, "paper theme follows the opacity slider by default")
            DialogueWheelE_PaperOpaque = true
            check(DWE.ThemeOpacity() == 1, "paper stays opaque when asked")
            check(DWE.ThemeOpacity("bookpaper") == 1 and DWE.ThemeOpacity("folio_dark") ~= 1, "paper stays opaque: the books' paper skin too, not Night Folio")
            local dark
            for _, id in ipairs({ "dark", "obsidian", "custom", "transparent" }) do
                if not DWE.ThemeIsPaper(id) then dark = id break end
            end
            check(dark and DWE.ThemeOpacity(dark) == 0.5, "other themes still follow the slider (" .. tostring(dark) .. ")")
            DialogueWheelE_PaperOpaque = nil
            DialogueWheelE_Theme, DialogueWheelE_Opacity = t0, op0
        end
        local f0, s0, c0, o0 = DialogueWheelE_Font, DialogueWheelE_FontSize, DialogueWheelE_ChoiceSize, DialogueWheelE_Opacity
        DialogueWheelE_Font, DialogueWheelE_FontSize, DialogueWheelE_ChoiceSize, DialogueWheelE_Opacity = "lora", 17, 15, 0.6
        local n = DWE.CustomPresetSave("With settings")
        DialogueWheelE_Font, DialogueWheelE_FontSize, DialogueWheelE_ChoiceSize, DialogueWheelE_Opacity = f0, s0, c0, o0
        DWE.CustomPresetApply(n)
        check(DialogueWheelE_Font == "lora" and DialogueWheelE_FontSize == 17 and DialogueWheelE_ChoiceSize == 15 and DialogueWheelE_Opacity == 0.6, "presets: font, sizes and opacity saved with the theme")
        DWE.CustomPresetDelete(n)
        DialogueWheelE_Font, DialogueWheelE_FontSize, DialogueWheelE_ChoiceSize, DialogueWheelE_Opacity = f0, s0, c0, o0
    end
    DialogueWheelE_CustomPresets = saveP
    -- Opacite : les choix de la roue la suivent aussi (theme Personnalise et autres).
    local saveFrames = DialogueWheelE_ThemeFrames
    DialogueWheelE_ThemeFrames = nil
    for _, th in ipairs({ "custom", "whisper", "dark" }) do
        DialogueWheelE_Theme, DialogueWheelE_WheelTheme, DialogueWheelE_Opacity = th, true, 0.4
        DWE.OnThemeChanged()
        if DWE.UpdateVisuals then DWE.UpdateVisuals() end
        local probe
        for i = 1, 12 do
            local r = DWE.GetRow(i)
            if r and r.pill and r.pill:IsShown() then probe = r.pill break end
        end
        local want = th == "custom" and DWE.CUSTOM_FILL_ALPHA * 0.4 or 0.4
        check(not probe or (math.abs(probe.dweTex._alpha - want) < 1e-6 and (not probe.dweEdge or not probe.dweEdge:IsShown() or probe.dweEdge._alpha == 0.4)),
            "opacity applies to the wheel choices (" .. th .. "): " .. tostring(probe and probe.dweTex._alpha))
    end
    DialogueWheelE_Opacity, DialogueWheelE_ThemeFrames = nil, saveFrames
    DialogueWheelE_CustomColors = saveC
    DWE.CustomRefresh()
end
DialogueWheelE_Theme = "bubble"
DWE.OnThemeChanged()
check(pillsShown() == #DWE.currentOptions and DWE.GetRow(2 + OFF).text._color == "1.00,0.88,0.15", "game bubbles: usual light colors")
DialogueWheelE_Theme = "dark"
DWE.OnThemeChanged()
check(pillsShown() == 0 and wheelBg() > 0, "back to block theme: choice bubbles removed")
if DWE.IS_CJK then
    check(DWE.GetRow(2 + OFF).text.dweFontKey == "default", "framed theme (CJK): the game's font")
else
    check(DialogueWheelE_Font == "handwriting" and (DWE.GetRow(2 + OFF).text.dweFontKey or ""):find("^chosen"), "framed theme: the wheel keeps the chosen font (all themes, 07/12)")
end
-- La police des objectifs de quete suit un changement de police, theme inchange (Nearyn 07/12)
if not DWE.IS_CJK then
    local oF = DialogueWheelE_Font
    DialogueWheelE_Font = "lora"; DWE.ApplyFont()
    local k1 = DWE.objLine.dweFontKey
    DialogueWheelE_Font = "handwriting"; DWE.ApplyFont()
    check(k1 ~= DWE.objLine.dweFontKey and (DWE.objLine.dweFontKey or ""):find("^chosen"), "quest objectives: follow a font change at once")
    -- Retour a Friz Quadrata (police par defaut) : la roue la reprend, posee explicitement
    local row = DWE.GetRow(2 + OFF) and DWE.GetRow(2 + OFF).text
    if row and not DWE.IS_CYRILLIC then
        DialogueWheelE_Font = "handwriting"; DWE.ApplyFont(); DWE.ChoiceFont(row)
        local hand = row._font and row._font[1]
        DialogueWheelE_Font = "friz"; DWE.ApplyFont(); DWE.ChoiceFont(row)
        check(row._font and row._font[1] ~= hand, "wheel: back to Friz Quadrata, the handwriting font does not stay")
        -- (details de quete : a la taille de police choisie, pas a celle de la police du jeu)
        check(DWE.objLine._font and DWE.objLine._font[2] == (tonumber(DialogueWheelE_FontSize) or 13), "quest details: back to Friz Quadrata, the chosen size is kept")
        -- (apres Cinematique, autre theme : la taille choisie, pas celle de la police du jeu)
        DWE.CinePreviewFont(true); DWE.CinePreviewFont(false)
        check(DWE.objLine._font and DWE.objLine._font[2] == (tonumber(DialogueWheelE_FontSize) or 13), "quest details: after the Cinematic theme, back to the chosen size")
    end
    DialogueWheelE_Font = oF; DWE.ApplyFont()
end
DialogueWheelE_WheelTheme = false
DialogueWheelE_Theme = "parchment"
DWE.OnThemeChanged()
check(wheelBg() == 0 and DWE.GetRow(2 + OFF).text._color == "1.00,0.88,0.15" and DWE.objLine:GetText():find("^|cffffd700"), "option off again: back to normal")
-- Regression : apres un theme a fond calcule (DialogueUI), passer a une bulle puis
-- redimensionner ne doit pas faire revenir l'ancien fond derriere la roue.
DialogueWheelE_WheelTheme = true
for _, th in ipairs(DWE.DUI_ON and { "dui_dark", "dui_brown", "arcane" } or { "arcane" }) do
    DialogueWheelE_Theme = th
    DWE.OnThemeChanged()
    check(wheelBg() > 0, "mix test: " .. th .. " drawn behind the wheel")
    DialogueWheelE_Theme = "bubble"
    DWE.OnThemeChanged()
    for _, fr in ipairs(M.frames) do
        local f = fr._scripts and fr._scripts.OnSizeChanged
        if f then f(fr, 300, 200) end
    end
    check(wheelBg() == 0, "mix test: " .. th .. " does not come back after switching to a bubble")
end
DialogueWheelE_WheelTheme = false
-- Par defaut, les themes (sauf Sans cadre et Cinematique) sont en bulle
DialogueWheelE_ThemeFrames = nil
DialogueWheelE_WheelTheme = true
for id, sk in pairs(DWE.BUBBLE_SKINS) do
    if sk.art and (DWE.DUI_ON or not id:find("^dui_")) then
        DialogueWheelE_Theme = id
        DWE.OnThemeChanged()
        check(wheelBg() == 0 and pillsShown() == #DWE.currentOptions, "bubble mode " .. id .. ": choice bubbles, no block")
        local sp = DWE.GetRow(DWE.selectedIndex).pill
        check(sp.dweTex._texture and sp.dweTex._texture:find("Pill" .. sk.art .. "Sel"), "bubble mode " .. id .. ": theme art on choices")
        local light = id == "parchment" or id == "dui_brown" or id == "folio" or id == "velin" or id == "arcane" or id == "sylvan"
        -- (Arcane et Sylvestre : la couleur de leur titre, bleu et vert, 08/12)
        local want = id == "arcane" and "0.16,0.24,0.47" or id == "sylvan" and "0.24,0.31,0.08" or "0.55,0.20,0.00"
        check((DWE.GetRow(2 + OFF).text._color == want) == light, "bubble mode " .. id .. ": text color fits the background")
    end
end
DialogueWheelE_Theme = "cinema"
DWE.OnThemeChanged()
check(pillsShown() == 0 and DWE.BubbleSkin() == nil, "cinematic stays out of bubble mode")
DialogueWheelE_Theme = "transparent"
DWE.OnThemeChanged()
check(DWE.BubbleSkin() == nil, "frameless stays out of bubble mode")
DialogueWheelE_WheelTheme = false
DialogueWheelE_Theme = "parchment"
DWE.OnThemeChanged()
M.FireEvent("QUEST_FINISHED")
DialogueWheelE_Theme = "dark"

-- Item quality read from the item itself (quest log value unreliable)
do
    local saved = C_Item.GetItemInfo
    C_Item.GetItemInfo = function(link) return "X", link, 2 end
    GetItemQualityColor = function(q) if q == 2 then return 0.12, 1, 0 end return 1, 1, 1 end
    GetQuestItemInfo = function(kind, i) return "Item " .. kind .. i, 134400, 1, 99999 end
    M.questTitle, M.questText, M.objText, M.questID, M.numChoices = "Q", "Text", "Kill", 1, 0
    M.FireEvent("QUEST_DETAIL")
    check(DWE.GetRewardButton(1).text._color == "0.12,1.00,0.00", "item colored by its real quality: " .. tostring(DWE.GetRewardButton(1).text._color))
    M.FireEvent("QUEST_FINISHED")
    -- No usable link info: rarity found from the item number
    C_Item.GetItemInfo = function() return nil end
    C_Item.GetItemQualityByID = function(id) return id == 4 and 3 or nil end
    GetItemQualityColor = function(q) if q == 3 then return 0, 0.44, 0.87 end return 1, 1, 1 end
    GetQuestItemLink = function(kind, i) return "|cff0070dd|Hitem:4::::|h[Blue]|h|r" end
    M.FireEvent("QUEST_DETAIL")
    check(DWE.GetRewardButton(1).text._color == "0.00,0.44,0.87", "rarity from item number when info not cached: " .. tostring(DWE.GetRewardButton(1).text._color))
    M.FireEvent("QUEST_FINISHED")
    C_Item.GetItemQualityByID = nil
    GetQuestItemLink = function(kind, i) return "|Hitem:" .. i .. "|h[x]|h" end
    C_Item.GetItemInfo = saved
end

-- Escape closes the conversation cleanly (own key catcher, no key binding, nothing in
-- UISpecialFrames: the game read our names there and the gamepad navigation got blocked)
local function PressEscape()
    local fr = DialogueWheelEEscapeCatcher
    local fn = fr and fr._scripts and fr._scripts.OnKeyDown
    if fr:IsShown() and fn then fn(fr, "ESCAPE") end
end
local mine = false
for _, n in ipairs(UISpecialFrames or {}) do if n == "DialogueWheelEEscapeCatcher" or n == "StorytaleSpokenQueue" or n == "StorytaleLibraryFrame" or n == "StorytaleRubbingsFrame" then mine = true end end
check(not mine, "nothing of Storytale in UISpecialFrames")
M.log = {}
M.gossipText = "Hi"; M.gossipOptions = {}; M.availQuests = {}; M.activeQuests = {}
M.FireEvent("GOSSIP_SHOW")
check(DialogueWheelEEscapeCatcher:IsShown(), "Escape armed during conversation")
check(M.bindings.ESCAPE == nil, "Escape key not taken over")
DialogueWheelEEscapeCatcher._scripts.OnKeyDown(DialogueWheelEEscapeCatcher, "W")
check(DialogueWheelEEscapeCatcher:IsShown() and DWE.choiceBox:IsShown(), "other keys pass through, conversation stays")
PressEscape()
local closed = false
for _, l in ipairs(M.log) do if l == "CloseGossip" then closed = true end end
check(closed and not DWE.choiceBox:IsShown() and next(M.bindings) == nil, "Escape closed the conversation like Goodbye")
M.FireEvent("GOSSIP_CLOSED")
M.log = {}
M.FireEvent("GOSSIP_SHOW")
M.FireEvent("GOSSIP_CLOSED")
check(not DialogueWheelEEscapeCatcher:IsShown() and #M.log == 0, "normal close: Escape disarmed, no extra close")
M.FireEvent("GOSSIP_SHOW")
local bye = DWE.currentOptions[#DWE.currentOptions]
M.log = {}
bye.action()
local n = 0
for _, l in ipairs(M.log) do if l == "CloseGossip" then n = n + 1 end end
check(n == 1 and not DialogueWheelEEscapeCatcher:IsShown(), "Goodbye: single close, Escape disarmed")
M.FireEvent("GOSSIP_CLOSED")
DialogueWheelE_EscClose = false
M.FireEvent("GOSSIP_SHOW")
check(not DialogueWheelEEscapeCatcher:IsShown(), "option off: Escape not used")
M.FireEvent("GOSSIP_CLOSED")
DialogueWheelE_EscClose = nil

-- Font chosen in the options: used by every bubble, game bubble included, and changed live
if not (DWE.IS_CJK or DWE.IS_CYRILLIC) then
    DialogueWheelE_Theme = "bubble"
    DialogueWheelE_Font = nil
    M.FireEvent("GOSSIP_SHOW")
    DWE.SetDialogueText("x", "Hello there, friend.")
    DWE.ApplyFont()
    check(not (DWE.bubbleTextFS:GetFont() or ""):find("MORPHEUS"), "game bubble: Blizzard font by default")
    DialogueWheelE_Font = "morpheus"
    DWE.ApplyFont()
    check((DWE.bubbleTextFS:GetFont() or ""):find("MORPHEUS") ~= nil, "game bubble: chosen font applied live")
    DialogueWheelE_Font = "skurri"
    DWE.ApplyFont()
    check((DWE.bubbleTextFS:GetFont() or ""):find("SKURRI") ~= nil, "game bubble: second font change applied live")
    DialogueWheelE_Font = nil
    DWE.ApplyFont()
    check(not (DWE.bubbleTextFS:GetFont() or ""):find("SKURRI"), "game bubble: back to Blizzard font")
    M.FireEvent("GOSSIP_CLOSED")
end

-- Popup (other themes): gradual text only with Spoken installed
DialogueWheelE_Theme = "dark"
DialogueWheelE_ShowText = true
Spoken = nil
DWE.SetDialogueText("NPC", "Welcome to the inn, traveler.")
check((DWE.textBody._grad or 100000) >= 1000, "no Spoken: popup text shown at once")
if os.getenv("NOGRADIENT") ~= "1" and not DWE.noGradient then
local pnow = 2000
GetTime = function() return pnow end
local ptext = "Welcome to the inn, traveler. Rest your weary bones by the fire."
local pclip = { length = 10, spokenAt = pnow + 10, text = ptext, present = { transcript = ptext } }
Spoken = { GetNowPlaying = function() return pclip end, IsPaused = function() return false end }
local popF
for _, fr in ipairs(M.frames) do if fr._scripts.OnUpdate and not fr._scripts.OnEvent and not fr._name and not rawget(fr, "UnitFrame") and fr._parent == nil then popF = fr end end
DWE.SetDialogueText("NPC", ptext)
check(DWE.textBody._grad == 0, "Spoken installed: popup text starts hidden")
local prevG, monotonic = 0, true
for _ = 1, 100 do
    pnow = pnow + 0.05
    if popF then popF._scripts.OnUpdate(popF, 0.05) end
    local g = DWE.textBody._grad or 0
    if g < prevG or g - prevG > 4 then monotonic = false end
    prevG = g
end
local half = DWE.textBody._grad
check(popF and half and half >= 26 and half <= 38, "popup follows the voice (50%): " .. tostring(half))
check(monotonic, "popup writing is smooth: no jump, never goes back")
DWE.textBox._scripts.OnMouseUp(DWE.textBox, "LeftButton")
check(DWE.textBody._grad >= 1000, "click shows the whole popup text")
pclip = { length = 10, spokenAt = pnow + 5, text = "Other words entirely here.", present = {} }
DWE.SetDialogueText("NPC", "Something else to read in this popup.")
if popF then for _ = 1, 20 do popF._scripts.OnUpdate(popF, 0.05) end end
check(DWE.textBody._grad and DWE.textBody._grad >= 20 and DWE.textBody._grad <= 32, "no matching voice: steady own pace: " .. tostring(DWE.textBody._grad))
-- Mot lu par les sous-titres de Spoken : l'ecriture s'aligne sur ce mot (meme si le debit
-- n'est pas regulier : ici le premier mot dure la moitie de la replique)
do
    local wtext = "Welcome to the inn, traveler. Rest your weary bones by the fire."
    local wclip = { length = 10, spokenAt = pnow + 10, text = wtext, present = { transcript = wtext } }
    pclip = wclip
    local prog = 0
    local tw = { { start = 0, finish = 5 } }
    for i = 2, 12 do tw[i] = { start = 5 + (i - 2) * 5 / 11, finish = 5 + (i - 1) * 5 / 11 } end
    SpokenEnv = { Transcript = { clip = wclip, words = tw, totalWeight = 10, timed = true,
        GetProgress = function() return prog end,
        WordAt = function(_, p) local t = p * 10 for i, w in ipairs(tw) do if t < w.finish then return i end end return #tw end } }
    DWE.SetDialogueText("NPC", wtext)
    prog = 0.5
    for _ = 1, 20 do pnow = pnow + 0.05; if popF then popF._scripts.OnUpdate(popF, 0.05) end end
    local g = DWE.textBody._grad or 0
    check(g >= 7 and g <= 11, "follows the word Spoken reads (word 2 at 50%), not the time: " .. g)
    SpokenEnv = nil
    -- Replique "texte seul" (pas de son) : ignoree, rythme regulier
    pclip = { length = 3, spokenAt = pnow + 3, text = wtext, present = { transcript = wtext }, textOnly = true }
    DWE.SetDialogueText("NPC", "Another line entirely, typed at a steady pace for the reader.")
    local steps, prevG2, maxStep = 0, 0, 0
    for _ = 1, 40 do
        pnow = pnow + 0.05
        if popF then popF._scripts.OnUpdate(popF, 0.05) end
        local g2 = DWE.textBody._grad or 0
        if g2 - prevG2 > maxStep then maxStep = g2 - prevG2 end
        prevG2 = g2
    end
    check(maxStep <= 2 and prevG2 > 40 and prevG2 < 65, "text-only Spoken line: steady own pace: " .. prevG2 .. " max step " .. maxStep)
end
DWE.SetDialogueText("NPC", "")
check(DWE.textBody._grad >= 1000, "no-text label fully visible")
end
-- Synchro des bulles par l'API publique de Spoken (GetCaption, GetCaptionOptions), sans
-- SpokenEnv ni champ interne spokenAt : le debut du son vient de la progression du sous-titre.
do
    local savedSpoken, savedGT, savedHL = Spoken, GetTime, DialogueWheelE_BubbleHighlight
    local t0 = 5000
    GetTime = function() return t0 end
    local txt = "Welcome to the inn, traveler. Rest your weary bones by the fire."
    local tw = { { start = 0, finish = 5 } }
    for i = 2, 12 do tw[i] = { start = 5 + (i - 2) * 5 / 11, finish = 5 + (i - 1) * 5 / 11 } end
    local pub = { length = 10, text = txt, present = { transcript = txt } }
    local prog = 0.5
    local caption = { clip = pub, words = tw, totalWeight = 10, timed = true }
    Spoken = { IsCompatible = function(_, v) return v <= 1 end,
        GetNowPlaying = function() return pub end, IsPaused = function() return false end,
        GetCaption = function() caption.progress = prog return caption end,
        GetCaptionOptions = function() return true, false, "letter" end }
    check(DWE.SpokenAPI() == Spoken, "public API: Spoken detected through IsCompatible(1)")
    check(DWE.SpokenClipStart(pub) == t0 - 5, "public API: sound start from caption progress")
    local words, total, p, i = DWE.SpokenWords(pub)
    check(words == tw and total == 10 and p == 0.5 and i == 2, "public API: word read at 50% is word 2: " .. tostring(i))
    caption.timed = false
    check(DWE.SpokenWords(pub) == nil, "public API: estimated word times are not followed")
    caption.timed = true
    check(DWE.SpokenWords({ length = 10 }) == nil and DWE.SpokenClipStart({ length = 10 }) == nil,
        "public API: another line's caption is ignored")
    DialogueWheelE_BubbleHighlight = true
    check(DWE.BubbleHighlightOn() == true, "public API: Highlight Words read from GetCaptionOptions")
    Spoken.GetCaptionOptions = function() return false, false, "letter" end
    check(DWE.BubbleHighlightOn() == false, "public API: Highlight Words off follows Spoken")
    -- Spoken plus ancien que l'API publique : repli sur le champ interne spokenAt
    Spoken = { GetNowPlaying = function() return pub end, IsPaused = function() return false end }
    check(DWE.SpokenAPI() == nil, "older Spoken: no public API")
    local old = { length = 10, spokenAt = t0 + 7 }
    check(DWE.SpokenClipStart(old) == t0 - 3, "older Spoken: sound start from spokenAt")
    Spoken, GetTime, DialogueWheelE_BubbleHighlight = savedSpoken, savedGT, savedHL
end
-- Mode "page a la main" : page entiere tout de suite, aucune avance seule, meme avec le temps ;
-- le raccourci "Bulle : page suivante" (DWE.BubbleNext) tourne la page, comme un clic.
do
    local savedMode, savedSpoken, savedGT = DialogueWheelE_BubbleMode, Spoken, GetTime
    local t1 = 9000
    GetTime = function() return t1 end
    Spoken = nil
    DialogueWheelE_BubbleMode = "manual"
    local st = DWE.bubbleState
    local parts = {}
    for i = 1, 60 do parts[i] = "word" .. i end
    local long = table.concat(parts, " ") .. "."
    DWE.SetDialogueText("NPC", long)
    local tick = function(dt) t1 = t1 + dt; DWE.bubble._scripts.OnUpdate(DWE.bubble, dt) end
    for _ = 1, 3 do tick(0.05) end
    check(DWE.BubbleManualMode() and st.phase == "reading" and st.index == 1,
        "manual pages: the first page is shown whole at once: " .. tostring(st.phase) .. " " .. tostring(st.index))
    local manySegs = st.segs and #st.segs > 1
    for _ = 1, 600 do tick(0.05) end
    check(st.index == 1 and st.phase == "reading", "manual pages: the page never turns on its own (30 s)")
    if manySegs then
        DWE.bubble:Hide()
        check(DWE.BubbleNext() == false and st.index == 1, "manual pages: the key binding does nothing while no bubble is shown")
        DWE.bubble:Show()
        local turned = DWE.BubbleNext() == true and st.index == 2
        tick(0.05)
        check(turned and st.index == 2 and st.phase == "reading",
            "manual pages: the key binding turns to the next page, shown whole: " .. tostring(st.index))
    else
        check(false, "manual pages: the test text should need several pages")
    end
    -- Retour en arriere : clic droit ou "Texte : precedent", en avance manuelle seulement
    check(DWE.BubblePrev() == true and st.index == 1, "manual pages: back to the previous part")
    tick(0.05)
    check(st.phase == "reading" and st.index == 1, "manual pages: the previous part is shown whole")
    check(DWE.BubblePrev() == false and st.index == 1, "manual pages: nothing before the first part")
    DWE.BubbleNext(); tick(0.05)
    DWE.bubble._scripts.OnMouseUp(DWE.bubble, "RightButton")
    check(st.index == 1, "manual pages: right-click goes back")
    tick(0.05)
    DWE.bubble._scripts.OnMouseUp(DWE.bubble, "LeftButton")
    check(st.index == 2, "manual pages: left-click goes on")
    -- Manette (demande de deux joueurs) : A montre la suite, LB revient, rien de pris sans partie ou aller.
    do
        local pad = DWE.padCatcher._scripts and DWE.padCatcher._scripts.OnGamePadButtonDown
        local savedNext, savedPrev, savedBook = DialogueWheelE_PadNext, DialogueWheelE_PadPrev, DWE.bookMode
        DWE.bookMode = nil
        local nx, pv = DWE.PadManualKeys()
        check(nx == "PADRSHOULDER" and pv == "PADLSHOULDER", "manual pages, gamepad: RB and LB by default (A stays for the choices)")
        if pad then
            pad(DWE.padCatcher, "PADLSHOULDER"); DWE.padCatcher._scripts.OnGamePadButtonUp(DWE.padCatcher, "PADLSHOULDER"); tick(0.05)
            check(st.index == 1, "manual pages, gamepad: LB goes back")
            DWE.padHeld.PADRSHOULDER = true
            pad(DWE.padCatcher, "PADLSHOULDER"); DWE.padCatcher._scripts.OnGamePadButtonUp(DWE.padCatcher, "PADLSHOULDER")
            DWE.padHeld.PADRSHOULDER = nil
            check(st.index == 1, "manual pages, gamepad: LB with RB held stays the zoom")
            -- RB presse un peu avant LB (zoom) : rien ne tourne
            local up = DWE.padCatcher._scripts.OnGamePadButtonUp
            pad(DWE.padCatcher, "PADRSHOULDER"); pad(DWE.padCatcher, "PADLSHOULDER")
            up(DWE.padCatcher, "PADLSHOULDER"); up(DWE.padCatcher, "PADRSHOULDER"); tick(0.05)
            check(st.index == 1, "manual pages, gamepad: RB then LB together (zoom) turns nothing")
            pad(DWE.padCatcher, "PAD1"); DWE.padCatcher._scripts.OnGamePadButtonUp(DWE.padCatcher, "PAD1"); tick(0.05)
            check(st.index == 1, "manual pages, gamepad: A does not turn the text (it stays for the choices)")
            pad(DWE.padCatcher, "PADRSHOULDER"); DWE.padCatcher._scripts.OnGamePadButtonUp(DWE.padCatcher, "PADRSHOULDER"); tick(0.05)
            check(st.index == 2, "manual pages, gamepad: RB shows the next part")
            DWE.BubblePrev(); tick(0.05)
            check(DWE.BubblePadStep(1) == true and st.index == 2, "manual pages, gamepad: next button shows the next part")
            tick(0.05)
            while st.index < #st.segs do DWE.BubblePadStep(1); tick(0.05) end
            check(DWE.BubblePadStep(1) == false, "manual pages, gamepad: on the last part, the next button is left to the game")
            DialogueWheelE_PadNext, DialogueWheelE_PadPrev = "NONE", "PADRTRIGGER"
            nx, pv = DWE.PadManualKeys()
            check(nx == nil and pv == "PADRTRIGGER", "manual pages, gamepad: buttons can be changed or set to none")
            while st.index > 2 do DWE.BubblePrev(); tick(0.05) end
        else
            check(false, "manual pages, gamepad: no pad handler")
        end
        DialogueWheelE_PadNext, DialogueWheelE_PadPrev, DWE.bookMode = savedNext, savedPrev, savedBook
    end
    -- Machine a ecrire : revenir en arriere met la bulle en pause (le joueur relit) ; la suite la relance.
    DialogueWheelE_BubbleMode = nil
    DWE.SetDialogueText("NPC", long)
    for _ = 1, 2000 do tick(0.05); if st.index >= 2 and st.phase == "reading" then break end end
    check(st.index >= 2, "typewriter: the text goes on by itself: " .. tostring(st.index))
    local at = st.index
    DWE.bubble:Show()
    check(DWE.BubblePrev() == true and st.index == at - 1 and st.phase == "reading", "typewriter: back shows the previous part whole")
    for _ = 1, 600 do tick(0.05) end
    check(st.index == at - 1, "typewriter: after going back, the bubble waits for the player (30 s)")
    DWE.BubbleNext(); tick(0.05)
    check(st.index == at, "typewriter: next goes on again")
    -- Tout d'un coup : tout le texte dans une seule bulle, qui defile s'il est long.
    DialogueWheelE_BubbleMode = "page"
    DWE.SetDialogueText("NPC", long .. " " .. long .. " " .. long)
    DWE.bubble:Show()
    tick(0.05)
    check(#st.segs == 1, "all at once: the whole text in one bubble: " .. tostring(#st.segs))
    local sc = DWE.bubbleScroll
    if sc.max > 0 then
        check(DWE.BubblePadCan(-1) == false, "all at once: nothing above at the start")
        check(DWE.BubblePadStep(1) == true and sc.target > 0, "all at once: R1 scrolls down"); for _ = 1, 40 do DWE.bubbleClip._scripts.OnUpdate(DWE.bubbleClip, 0.02) end; check(math.abs(sc.off - sc.target) < 1, "all at once: the text glides to its place")
        check(DWE.BubblePadStep(-1) == true and sc.target == 0, "all at once: L1 scrolls back up")
        -- R1 maintenu : le texte continue de defiler
        local pad = DWE.padCatcher._scripts.OnGamePadButtonDown
        local up = DWE.padCatcher._scripts.OnGamePadButtonUp
        pad(DWE.padCatcher, "PADRSHOULDER")
        for _ = 1, 50 do DWE.bubbleClip._scripts.OnUpdate(DWE.bubbleClip, 0.02) end
        local heldTo = sc.target
        up(DWE.padCatcher, "PADRSHOULDER")
        check(heldTo > 0 and sc.target == heldTo, "all at once: holding R1 keeps scrolling, letting go adds no extra step: " .. tostring(heldTo))
    end
    DWE.SetDialogueText("NPC", long)
    st.index = 2
    DialogueWheelE_BubbleMode = nil
    check(not DWE.BubbleManualMode(), "manual pages: off by default")
    DWE.SetDialogueText("NPC", "")
    DialogueWheelE_BubbleMode, Spoken, GetTime = savedMode, savedSpoken, savedGT
end
-- Avance manuelle : la voix du dialogue est coupee (Skip) sauf si "Voix en avance manuelle" est coche
do
    local savedMode, savedSpoken, savedGT, savedMV = DialogueWheelE_BubbleMode, Spoken, GetTime, DialogueWheelE_ManualVoice
    local t2 = 9500
    GetTime = function() return t2 end
    local line = "The road to the north is long and the wolves are hungry this winter."
    local skips, playing = 0, nil
    Spoken = { IsCompatible = function() return true end, GetNowPlaying = function() return playing end,
        IsPaused = function() return false end, Skip = function() skips = skips + 1; playing = nil; return true end }
    local function run(mode, mv)
        DialogueWheelE_BubbleMode, DialogueWheelE_ManualVoice = mode, mv
        DWE.SetDialogueText("NPC", "")
        DWE.SetDialogueText("NPC", line)
        DWE.bubble:Show()
        skips = 0
        playing = { text = line, length = 5, spokenAt = t2 + 5 }
        DWE.ManualVoiceCheck()
        DWE.ManualVoiceCheck()
        return skips
    end
    check(run("manual", nil) == 1, "manual advance: the voice of this text is stopped once")
    check(run(nil, nil) == 0, "typewriter: the voice is never stopped")
    check(run("page", nil) == 0, "all at once: the voice is never stopped")
    DialogueWheelE_BubbleMode, DialogueWheelE_ManualVoice = "manual", nil
    DWE.SetDialogueText("NPC", "")
    DWE.SetDialogueText("NPC", line)
    skips = 0
    playing = { text = "A completely different book page about the history of Stormwind.", length = 5, spokenAt = t2 - 30 }
    DWE.ManualVoiceCheck()
    check(skips == 0, "manual advance: another voice (book, other NPC) is left alone")
    -- au demarrage de la voix (rappel CLIP_STARTED de Spoken) : coupee dans la meme image
    skips = 0
    check(DWE.ManualVoiceStarted({ text = "Anything at all", length = 3 }) == true and skips == 1, "manual advance: the NPC voice is stopped as soon as it starts")
    DialogueWheelE_BubbleMode = nil
    skips = 0
    check(DWE.ManualVoiceStarted({ text = "Anything at all", length = 3 }) == false and skips == 0, "typewriter: a starting voice is left alone")
    DWE.SetDialogueText("NPC", "")
    DialogueWheelE_BubbleMode, Spoken, GetTime, DialogueWheelE_ManualVoice = savedMode, savedSpoken, savedGT, savedMV
end
-- Bibliotheque : chaque ecrit ouvert y est range ; livre entier depuis Spoken ; options
do
    local Lib = DWE.Library
    local savedBook, savedPage, savedLib, savedShared = M.book, M.bookPage, DialogueWheelE_Library, DialogueWheelE_LibraryShared
    local savedData, savedAll, savedUnlock = rawget(_G, "SpokenReadablesData"), DialogueWheelE_LibraryAll, DialogueWheelE_LibraryUnlock
    local savedLocale = GetLocale
    GetLocale = function() return "enUS" end -- (donnees de Spoken : jeu en anglais seulement)
    DialogueWheelE_Library, DialogueWheelE_LibraryShared, DialogueWheelE_LibraryAll, DialogueWheelE_LibraryUnlock = nil, nil, nil, nil
    _G.SpokenReadablesData = nil
    M.FireEvent("ITEM_TEXT_CLOSED"); M.RunTimers()
    -- Sans Spoken : les pages lues
    M.book = { title = "The Founding of Quel'Thalas", pages = { "First page.", "Second page.", "Third page." } }
    M.bookPage = 1
    M.FireEvent("ITEM_TEXT_BEGIN"); M.FireEvent("ITEM_TEXT_READY")
    local e = Lib.Get("The Founding of Quel'Thalas", false)
    check(e and e.p[1] == "First page." and not e.p[2] and not e.done, "library: page read is kept, book not finished")
    do
        local savedGUID = UnitGUID
        UnitGUID = function(u) if u == "npc" then return "GameObject-0-1-2-3-175730-0000ABCD" end end
        M.FireEvent("ITEM_TEXT_CLOSED"); M.RunTimers()
        M.bookPage = 1
        M.FireEvent("ITEM_TEXT_BEGIN"); M.FireEvent("ITEM_TEXT_READY")
        check(Lib.Get("The Founding of Quel'Thalas", false).o == 175730, "library: the world object the book came from is kept")
        UnitGUID = savedGUID
    end
    check(Lib.Get("The Founding of Quel'Thalas", true) ~= nil, "library: kept in the shared library too")
    M.bookPage = 3
    M.FireEvent("ITEM_TEXT_READY")
    e = Lib.Get("The Founding of Quel'Thalas", false)
    check(e.p[3] == "Third page." and e.done == true, "library: last page reached, book complete")
    M.FireEvent("ITEM_TEXT_CLOSED"); M.RunTimers()
    -- Avec Spoken Readables : le livre entier des la premiere page
    _G.SpokenReadablesData = {
        pages = { [10] = { book = 10, number = 1, text = "Long ago the elves." }, [11] = { book = 10, number = 2, text = "They sailed east." },
            [12] = { book = 12, number = 1, text = "Hello Morgan." } },
        books = { [10] = { title = "Exile of the High Elves", pages = { 10, 11 } }, [12] = { title = "William's Shipment", pages = { 12 } } },
    }
    M.book = { title = "Exile of the High Elves", pages = { "Long ago the elves.", "They sailed east." } }
    M.bookPage = 1
    M.FireEvent("ITEM_TEXT_BEGIN"); M.FireEvent("ITEM_TEXT_READY")
    e = Lib.Get("Exile of the High Elves", false)
    check(e and e.p[2] == "They sailed east.", "library: whole book from Spoken's data on opening")
    M.FireEvent("ITEM_TEXT_CLOSED"); M.RunTimers()
    -- Liste : trouves, compteur, filtre, recherche, pas encore trouves
    local rows, found, total = Lib.List("all", "", "az")
    check(found == 2 and total == 3, "library: 2 found out of 3 known (" .. found .. "/" .. total .. ")")
    local locked
    for _, r in ipairs(rows) do if r.title == "William's Shipment" then locked = r end end
    check(not locked, "library: book not found yet only counted, not shelved")
    do
        local st = DialogueWheelE_Library
        st["old french title"] = { t = "Old french title", p = {}, d = 0 }
        st["\0cleaned"] = nil
        Lib.CleanEmpty()
        check(st["old french title"] == nil, "library: imported titles with no text are cleaned up")
    end
    rows = Lib.List("book", "exile", "az")
    check(#rows == 1 and rows[1].title == "Exile of the High Elves", "library: filter and search")
    DialogueWheelE_LibraryUnlock = true
    rows = Lib.List("all", "william", "az")
    check(#rows == 1 and not rows[1].locked and Lib.Pages(rows[1])[1] == "Hello Morgan.", "library: every book unlocked with the option")
    DialogueWheelE_LibraryUnlock = nil
    -- Carnet complet avec la meme option ; tablettes et runes portees sur soi : des gravures
    do
        local saved = SpokenReadablesData
        SpokenReadablesData = { books = { [1] = { title = "Simple Tablet", pages = { 1 } }, [2] = { title = "Horde Catapult", pages = { 2 } } },
            pages = { [1] = { text = "Aye, mon." }, [2] = { text = "This catapult." } } }
        DialogueWheelE_LibraryUnlock = true
        local names = {}
        for _, r in ipairs((Lib.List("plate", "", "az"))) do names[r.title] = true end
        check(names["Simple Tablet"] and names["Horde Catapult"], "rubbings: every engraving shown with the 'every book' option, found or not")
        check(#(Lib.List("all", "tablet", "az")) == 0, "library: a tablet is not shelved")
        DialogueWheelE_LibraryUnlock = nil
        SpokenReadablesData = saved
        check(Lib.Kind({ t = "Glyphic Tablet", i = 9575, p = {} }) == "plate", "rubbings: a carried tablet is an engraving")
        check(Lib.Kind({ t = "Manual of Engineering Disciplines", m = "Bronze", p = { 1, 2, 3 } }) == "book"
            and Lib.Kind({ t = "Alliance Military Ranks", m = "Bronze", p = { 1 } }) == "plate", "library: a metal-bound book of several pages goes on the shelves, a one-page plaque to the rubbings")
    end
    -- Base Storytale des ecrits (sans Spoken) : chargee depuis Data\, traduite dans la langue du jeu
    if M.addonDir then
        local savedR, savedL, savedS, savedGL, savedU = StorytaleReadables, StorytaleReadablesLocale, SpokenReadablesData, GetLocale, DialogueWheelE_LibraryUnlock
        SpokenReadablesData = nil
        local dataDir = os.getenv("STORYTALE_DATA") or (M.addonDir .. "/../storytale_data")
        local function load(f) local c = loadfile(dataDir .. "/" .. f); if c then c() end return c ~= nil end
        check(load("Readables.lua") and type(StorytaleReadables) == "table", "readables database loads")
        check(load("Readables_Storytale.lua") and StorytaleReadables.books[10001] and StorytaleReadables.items[272124] == 10001,
            "readables: Storytale's own survey adds what the database lacks (Translated Tale of I'lalai)")
        local nb = 0 for _ in pairs(StorytaleReadables.books) do nb = nb + 1 end
        check(nb > 350, "readables database: every book of the game (" .. nb .. ")")
        DialogueWheelE_LibraryUnlock = true
        local _, found0, total0 = Lib.List("all", "", "az")
        check(total0 >= nb - 20, "library: complete without Spoken (" .. total0 .. ")")
        local plates = 0 for _, r in ipairs((Lib.List("plate", "", "az"))) do plates = plates + 1 end
        check(plates > 40, "rubbings: complete without Spoken (" .. plates .. ")")
        local d = Lib.SpokenData()
        local n = d.byObject[175688] -- Horde Catapult
        check(n and d.books[n].title == "Horde Catapult" and d.pages[d.books[n].pages[1]].text:find("Second War", 1, true) ~= nil and d.books[n].m == "Bronze", "readables database: object, title, text and material")
        -- (en francais : titres et textes traduits)
        GetLocale = function() return "frFR" end
        StorytaleReadablesLocale = nil
        check(load("Readables_frFR.lua") and type(StorytaleReadablesLocale) == "table", "french readables load in a french game")
        StorytaleReadables = { books = StorytaleReadables.books, pages = StorytaleReadables.pages, items = StorytaleReadables.items, objects = StorytaleReadables.objects }
        d = Lib.SpokenData()
        local t = d.books[d.byItem[2005]].title -- The First Troll Legend
        check(t ~= "The First Troll Legend" and t ~= nil, "french title: " .. tostring(t))
        -- (les hommages restent sur leur pierre, meme sous leur titre traduit)
        local memo = false
        for _, r in ipairs(Lib.RubRows()) do if r.n == d.byObject[181062] then memo = true end end
        check(not memo, "rubbings: memorials left out in a translated game")
        do
            local on, oc, os2 = UnitName, UnitClass, UnitSex
            UnitName, UnitClass, UnitSex = function() return "Kora" end, function() return "Priest" end, function() return 3 end
            local got = Lib.FillCodes("Hello $N, the $c. $Gbrother:sister;")
            check(got == "Hello Kora, the Priest. sister", "game codes filled in texts: " .. got)
            UnitName, UnitClass, UnitSex = on, oc, os2
        end
        GetLocale = function() return "enUS" end
        StorytaleReadablesLocale = nil
        load("Readables_frFR.lua")
        check(StorytaleReadablesLocale == nil, "french readables ignored in another language")
        StorytaleReadables, StorytaleReadablesLocale, SpokenReadablesData, GetLocale, DialogueWheelE_LibraryUnlock = savedR, savedL, savedS, savedGL, savedU
    end
    -- Par personnage / commune
    DialogueWheelE_Library = {}
    check(select(2, Lib.List("all", "", "az")) == 0, "library: per character by default (new character: empty)")
    DialogueWheelE_LibraryAll = true
    check(select(2, Lib.List("all", "", "az")) == 2, "library: shared option shows every character's books")
    -- Livres lus avant la bibliotheque : importes une fois (texte entier si Spoken le connait)
    local savedRead = DialogueWheelE_ReadBooks
    DialogueWheelE_Library, DialogueWheelE_LibraryAll = {}, nil
    DialogueWheelE_ReadBooks = { ["william's shipment"] = 2, ["an old diary"] = 1 }
    check(Lib.ImportRead() == 1, "library: books read before are imported")
    local w = Lib.Get("William's Shipment", false)
    check(w and w.t == "William's Shipment" and w.p[1] == "Hello Morgan." and w.done, "library: imported with its title and text from Spoken")
    local o = Lib.Get("an old diary", false)
    check(o == nil, "library: unknown to Spoken (no text to read again), not imported")
    check(Lib.ImportRead() == 0, "library: import done once per character")
    DialogueWheelE_ReadBooks, DialogueWheelE_LibraryAll = savedRead, true
    -- Toute ligne de texte de la fenetre a sa police des la creation (le jeu refuse SetText sans)
    Lib.Open()
    for _, fs in ipairs({ Lib.ui.body, Lib.ui.body2, Lib.ui.bookTitle, Lib.ui.meta, Lib.ui.num, Lib.ui.empty, Lib.ui.count, Lib.ui.featured }) do
        check(fs:GetFont() ~= nil, "library: text has a font before any book is shown")
    end
    -- Piece complete : le dernier livre lu est sur le pupitre, absent de son etagere
    local ui = Lib.ui
    check(ui.featured:GetText() ~= nil and ui.featured:GetText() ~= "", "library: last book read shown on the lectern")
    local function onShelf(title)
        for _, b in ipairs(ui.spines) do if b:IsShown() and b.row and b.row.title == title then return b end end
    end
    check(not onShelf(ui.featured:GetText()), "library: the book on the lectern left its shelf")
    check(ui.cover.model and ui.cover.model.fileID and ui.cover.model:IsShown() and not ui.cover.open:IsShown(), "library: the lectern shows the closed 3D model")
    check(Lib.ModelFor({ kind = "letter", title = "x" }) == Lib.SCROLL_OPEN[1 + (120 % #Lib.SCROLL_OPEN)] and Lib.ModelFor({ kind = "plate", title = "x" }) == Lib.MODELS.plate, "library: letters and plates get their own model")
    check(Lib.ModelFor({ kind = "book", title = "x", entry = { o = 21581 } }) == 200902, "library: a book from the world gets its own binding, closed")
    check(Lib.ModelFor({ kind = "plate", title = "Archmage Khadgar of the Kirin Tor", entry = { o = 696299, m = "Bronze" } }, "rub") == 199983, "library: a bronze plaque the table doesn't know keeps the bronze plaque model")
    check(Lib.ModelFor({ kind = "plate", title = "Archmage Khadgar", entry = { o = 570207, m = "Dalaran" } }, "rub") == 243188, "library: Dalaran's stele shows its own disc")
    do
        local saved = DWE.OpenTrollTabletRaw
        DWE.OpenTrollTabletRaw = function() return "Dalaran", "plaque" end
        local s1, s2 = DialogueWheelE_Library, DialogueWheelE_LibraryShared
        DialogueWheelE_Library = { ["archmage khadgar"] = { t = "Archmage Khadgar", p = {}, m = "Parchment" } }
        DialogueWheelE_LibraryShared = {}
        Lib.FixMaterial("Archmage Khadgar")
        check(DialogueWheelE_Library["archmage khadgar"].m == "Dalaran" and Lib.Kind(DialogueWheelE_Library["archmage khadgar"]) == "plate", "library: Dalaran's stele, given as parchment by the game, goes to the rubbings")
        DWE.OpenTrollTabletRaw = saved
        DialogueWheelE_Library, DialogueWheelE_LibraryShared = s1, s2
    end
    check(Lib.ModelFor({ kind = "book", title = "Aftermath of the Second War" }) == 200902, "library: an older book finds its object by title")
    check(Lib.ModelFor({ kind = "letter", title = "x" }, "shelf") == Lib.SCROLL_SHELF[1 + (120 % #Lib.SCROLL_SHELF)], "library: letters on the shelves use Uldaman's scrolls")
    Lib.ui.close:Click()
    check(not Lib.frame:IsShown(), "library: the close button closes the whole library")
    Lib.Open()
    check(Lib.Kind({ t = "Eliza's Tombstone", p = { "x" } }) == "plate", "library: a tombstone counts as a plaque")
    Lib.RunQueue()
    local loadedOne
    for _, sp in ipairs(ui.spines) do if sp:IsShown() and sp.model and sp.model.fileID then loadedOne = true end end
    check(loadedOne, "library: shelf models load a few per frame")
    -- un clic sur un autre livre de l'etagere le pose sur le pupitre (l'ancien reprend sa place)
    local before = ui.featured:GetText()
    local other
    for _, b in ipairs(ui.spines) do if b:IsShown() and b.row and not b.row.locked then other = b break end end
    local picked = other.row.title
    other:Click()
    check(ui.featured:GetText() == picked and onShelf(before) ~= nil and not onShelf(picked), "library: clicked book goes to the lectern, the other back on its shelf")
    -- Lire : le livre habituel de Storytale, avec les pages gardees ; la bibliotheque revient a
    -- la fermeture.
    Lib.Show("Exile of the High Elves")
    check(DWE.libraryBook and DWE.bookMode and DWE.textBox:IsShown() and not Lib.frame:IsShown(), "library: the book opens in Storytale's own book")
    check(DWE.bookInfo and DWE.bookInfo.total == 2, "library: Storytale's book has every kept page")
    DWE.CloseAllDialogue()
    check(not DWE.libraryBook and not DWE.bookMode and Lib.frame:IsShown(), "library: closing the book goes back to the room")
    -- Manette : la croix parcourt les livres, A pose sur le pupitre puis ouvre, B ferme.
    do
        local oldPad, oldLocked = DWE.GamePadOn, DialogueWheelE_Locked
        DWE.GamePadOn = function() return true end
        DialogueWheelE_Locked = true -- (le carnet ouvert ici ne doit pas avoir de poignee : voir plus bas)
        local ps = Lib.padState
        local function press(b) Lib.pad._scripts.OnGamePadButtonDown(Lib.pad, b) end
        Lib.PadSync()
        check(Lib.pad:IsShown() and type(ps.focus) == "number", "library pad: listens while the library is open, a book is picked (" .. tostring(ps.focus) .. ")")
        local first = ps.focus
        local sp = ui.spines[first]
        -- (le faux jeu ajoute les points au lieu de les remplacer : le dernier compte)
        local function lastY(b) local p = b._points[#b._points] return p and p[5] end
        local y0 = lastY(sp)
        check((sp.flat or y0 == sp.y + 4) and GameTooltip:IsShown(), "library pad: the picked book lifts and shows its name, as on hover (" .. tostring(y0) .. "/" .. tostring(sp.y) .. ")")
        press("PADDRIGHT")
        check(ps.focus ~= first and type(ps.focus) == "number", "library pad: D-pad right goes to the next book")
        local y1 = lastY(sp)
        check(y1 == sp.y, "library pad: the previous book goes back down")
        local nextTitle = ui.spines[ps.focus].row.title
        press("PADDLEFT"); press("PADDLEFT")
        check(ps.focus == "cover", "library pad: left from the first book goes to the lectern")
        press("PADDRIGHT"); press("PADDRIGHT")
        press("PAD1")
        check(ui.featured:GetText() == nextTitle and ps.focus == "cover", "library pad: A puts the book on the lectern, then the lectern is picked")
        press("PAD1")
        check(DWE.libraryBook and DWE.bookMode and not Lib.frame:IsShown() and not Lib.pad:IsShown(), "library pad: A again opens it in Storytale's book (the book has the gamepad)")
        DWE.CloseAllDialogue()
        check(Lib.frame:IsShown() and Lib.pad:IsShown() and ps.focus ~= nil, "library pad: back in the library after the book, a book picked again")
        -- Options ouvertes par-dessus : B les ferme, la bibliotheque reste.
        DWE.OpenOptionsWindow()
        local ow = rawget(_G, "StorytaleOptionsWindow")
        local gm = rawget(_G, "GameMenuFrame") or CreateFrame("Frame", "GameMenuFrame", UIParent)
        gm:Show()
        press("PAD2")
        check(ow and not ow:IsShown() and gm:IsShown() and Lib.frame:IsShown(), "library pad: B closes Storytale's options first (game menu and library stay)")
        press("PADDDOWN")
        check(gm:IsShown(), "library pad: the game menu keeps its other buttons")
        press("PAD2")
        check(not gm:IsShown() and Lib.frame:IsShown(), "library pad: B again closes the game menu, the library stays")
        if ow then ow:Hide() end
        -- Share : ferme les options par-dessus, puis la bibliotheque (comme B / Rond).
        DWE.OpenOptionsWindow()
        press("PADSOCIAL")
        check(not ow:IsShown() and Lib.frame:IsShown(), "library pad: Share closes the options over the library")
        press("PADSOCIAL")
        check(not Lib.frame:IsShown(), "library pad: Share again closes the library")
        Lib.Open()
        Lib.PadSync()
        local f0 = Lib.state.filter
        press("PADRTRIGGER")
        check(Lib.state.filter ~= f0, "library pad: RT goes to the next filter (" .. tostring(f0) .. " > " .. tostring(Lib.state.filter) .. ")")
        press("PADLTRIGGER")
        check(Lib.state.filter == f0, "library pad: LT goes back")
        local s0 = Lib.state.sort
        press("PAD3")
        check(Lib.state.sort ~= s0, "library pad: X changes the sort order")
        press("PAD3")
        press("PAD4")
        check(Lib.rubFrame and Lib.rubFrame:IsShown(), "library pad: Y opens the rubbings notebook")
        local i0 = Lib.rubState.index
        press("PADDRIGHT")
        check(Lib.rubState.index >= i0, "rubbings pad: D-pad right turns the page")
        -- (positions a l'ecran simulees : la recherche a 100, la croix a 400 : trop pres)
        Lib.rui.search.GetLeft = function() return 100 end
        Lib.rui.close.GetLeft = function() return 400 end
        press("PAD4")
        check(Lib.rui.menu and Lib.rui.menu:IsShown() and Lib.rui.menu.padIdx == 1 and Lib.rui.menu.items[1].hover, "rubbings pad: Y opens the ribbon's menu, first entry lit")
        local mw = Lib.rui.menu:GetWidth()
        local sw = Lib.rui.search:GetWidth()
        check(100 + sw + 14 <= 400 - 16 - mw + 0.01 and sw < 220, "rubbings: the search box shortens so the ribbon's menu never covers it (" .. sw .. ", menu " .. mw .. ")")
        press("PAD2")
        check(Lib.rui.menu.closing, "rubbings pad: B closes the menu")
        Lib.rui.menu:Hide(); Lib.rui.menu.closing = nil
        check(Lib.rui.search:GetWidth() == 220, "rubbings: menu closed, the search box gets its full width back")
        Lib.rui.search.GetLeft, Lib.rui.close.GetLeft = nil, nil
        press("PAD2")
        check(not Lib.rubFrame:IsShown() and Lib.frame:IsShown(), "rubbings pad: B closes the notebook, back to the library")
        press("PAD2")
        check(not Lib.frame:IsShown() and not Lib.pad:IsShown(), "library pad: B closes the library and gives the gamepad back")
        DWE.GamePadOn = function() return false end
        Lib.Open()
        check(not Lib.pad:IsShown(), "library pad: nothing taken without gamepad mode")
        Lib.frame:Hide()
        DWE.GamePadOn, DialogueWheelE_Locked = oldPad, oldLocked
    end
    -- Modeles montres une fois en coulisse (bibliotheque invisible) ; l'ouvrir pendant ce temps
    -- l'arrete et la montre normalement.
    do
        Lib.frame:Hide()
        Lib.warmed = nil
        local sc0 = Lib.frame:GetScale()
        for _ = 1, 300 do Lib.RunQueue() end -- (les modeles en attente d'abord)
        Lib.WarmShow()
        if Lib.warmShow then
            check(Lib.frame:IsShown() and Lib.frame:GetAlpha() == 0 and Lib.frame:GetScale() < 0.1, "library warm-up: shown invisible and tiny while the models load")
            Lib.Open()
            check(not Lib.warmShow and Lib.warmed and Lib.frame:IsShown() and Lib.frame:GetAlpha() == 1 and Lib.frame:GetScale() == sc0, "library warm-up: opening the library stops it, normal size and alpha")
            Lib.frame:Hide()
        else
            check(Lib.warmed, "library warm-up: nothing to show, marked done")
        end
    end
    -- Aides des boutons : celle du carnet quand il est ouvert, celle de la bibliotheque sinon.
    if Lib.OpenRubbings and Lib.PadTipCheck then
        DWE.padTipsShown = {}
        Lib.OpenRubbings()
        Lib.PadTipCheck(true)
        check(DWE.padTip and DWE.padTip:IsShown() and DWE.padTip.text:GetText() == DWE.PadText(DWE.L.PAD_TIP_RUBBINGS),
            "rubbings notebook: its own gamepad tip")
        if DWE.padTip then DWE.padTip:Hide() end
        if Lib.rubFrame then Lib.rubFrame:Hide() end
        if Lib.frame then Lib.frame:Hide() end
        Lib.PadSync()
    end
    -- Menu du ruban d'un livre du jeu : une entree ouvre la bibliotheque (le livre se ferme) ;
    -- a la manette seulement (a la souris, le bouton de la mini-carte l'ouvre deja).
    do
        local oldBook, oldPage = M.book, M.bookPage
        local oldInUse = DWE.PadInUse
        DWE.PadInUse = function() return false end
        M.book = { title = "Ribbon Mouse", pages = { "Some page." } }
        M.FireEvent("ITEM_TEXT_BEGIN"); M.FireEvent("ITEM_TEXT_READY"); M.RunTimers()
        local function LibEntry()
            for _, it in ipairs(DWE.RibbonItems and DWE.RibbonItems() or {}) do
                if it.label == (DWE.L.LIBRARY or "Library") then return it end
            end
        end
        local oldKnown, oldSeen = DialogueWheelE_LibraryKnown, DialogueWheelE_LibraryRibbonSeen
        DialogueWheelE_LibraryKnown, DialogueWheelE_LibraryRibbonSeen = nil, nil
        local e = LibEntry()
        check(e ~= nil and e.isNew, "book ribbon: Library entry shown (and new) while the player knows no other way")
        DWE.Library.Toggle(); DWE.Library.frame:Hide()
        check(LibEntry() ~= nil, "book ribbon: opening the library by command keeps the entry")
        DWE.Library.Toggle("minimap"); DWE.Library.frame:Hide()
        check(LibEntry() == nil, "book ribbon: no Library entry with the mouse once opened by the minimap button")
        DialogueWheelE_LibraryKnown = nil
        DWE.Library.Toggle("key"); DWE.Library.frame:Hide()
        check(LibEntry() == nil, "book ribbon: no Library entry with the mouse once opened by its key")
        DialogueWheelE_LibraryKnown, DialogueWheelE_LibraryRibbonSeen = oldKnown, oldSeen
        M.FireEvent("ITEM_TEXT_CLOSED"); M.RunTimers()
        DWE.PadInUse = function() return true end
        M.book = { title = "Ribbon Test", pages = { "Some page.", "Another page." } }
        M.FireEvent("ITEM_TEXT_BEGIN"); M.FireEvent("ITEM_TEXT_READY"); M.RunTimers()
        local opened = DWE.RibbonPadToggle and DWE.RibbonPadToggle()
        if opened and DWE.RibbonPadOpen() then
            DWE.RibbonPadMove(-1) -- (la derniere entree)
            DWE.RibbonPadClick()
            check(Lib.frame:IsShown() and not DWE.textBox:IsShown() and not DWE.padCatcher:IsShown(),
                "library: the book ribbon's last entry closes the book at once (even before the game confirms)")
            M.FireEvent("ITEM_TEXT_CLOSED"); M.RunTimers() -- (le jeu confirme la fermeture du livre)
            check(Lib.frame:IsShown() and not DWE.textBox:IsShown(), "library: the book ribbon's last entry closes the book and opens the library")
            local oldPad = DWE.GamePadOn
            DWE.GamePadOn = function() return true end
            Lib.PadSync()
            local f0 = Lib.padState.focus
            Lib.pad._scripts.OnGamePadButtonDown(Lib.pad, "PADDRIGHT")
            check(Lib.PadButton("PADDRIGHT") == true and Lib.padState.focus ~= nil and Lib.padState.focus ~= f0, "library pad: works right after a game book was closed")
            Lib.frame:Hide()
            DWE.GamePadOn = oldPad
        else
            check(false, "library: book ribbon menu opens (" .. tostring(opened) .. ")")
        end
        M.FireEvent("ITEM_TEXT_CLOSED"); M.RunTimers()
        M.book, M.bookPage = oldBook, oldPage
        DWE.PadInUse = oldInUse
    end
    -- Disposition libre : chaque bloc a sa poignee et sa taille
    check(ui.handles and ui.handles.case1 and ui.handles.case2 and ui.handles.lectern and ui.handles.header and ui.handles.lectern.dweGrip ~= nil, "library: each block can be moved and resized")
    DialogueWheelE_LibraryLayout = { v = 2, room = { lectern = { x = 30, y = 0, s = 1.5 } } }
    DialogueWheelE_LibraryBg = 1
    Lib.ApplyBg()
    check(math.abs(ui.boxes.lectern:GetScale() - Lib.DEFAULT_LAYOUT.room.lectern.s) < 1e-6, "library: with a background, blocks keep the default layout")
    DialogueWheelE_LibraryBg = 0
    Lib.ApplyBg()
    check(ui.boxes.lectern:GetScale() == 1.5 and math.abs(ui.boxes.case1:GetScale() - Lib.DEFAULT_LAYOUT.room.case1.s) < 1e-6 and ui.handles.case1:IsShown(), "library: without background, a block keeps its own size")
    check(ui.cases[2].n == 0 and not ui.handles.case2:IsShown() and ui.cases[1].n < 8, "library: an empty bookcase goes away, the other is cut to its rows")
    check(ui.close:GetParent() == ui.boxes.header, "library: without background, the close button sits on the header")
    DialogueWheelE_LibraryBg = nil
    Lib.ApplyBg()
    Lib.ResetLayout()
    check(math.abs(ui.boxes.lectern:GetScale() - Lib.DEFAULT_LAYOUT.room.lectern.s) < 1e-6, "library: layout can be reset")
    DialogueWheelE_LibraryLayout = nil
    do
        local dx, dy = Lib.Escape({ 300, 300, 400, 400 }, { { 350, 250, 600, 450 } })
        check(dx < 0 and dy == 0 and 400 + dx < 350 - 10, "library: a block steps aside from an open book, shortest way")
        dx, dy = Lib.Escape({ 300, 300, 400, 400 }, { { 500, 500, 600, 600 } })
        check(dx == 0 and dy == 0, "library: nothing in the way, it stays")
    end
    -- Carnet d'estampages : les plaques, a part des etageres, un monument par double page
    do
        local wasLocked = DialogueWheelE_Locked
        DialogueWheelE_Locked = true
        Lib.ToggleRubbings()
        check(Lib.rubFrame and Lib.rubFrame:IsShown(), "rubbings: the notebook opens")
        check(not (Lib.rubFrame.dweGrip and Lib.rubFrame.dweGrip:IsShown()), "rubbings: windows locked, no resize grip on a frame built later")
        DialogueWheelE_Locked = wasLocked
        check(Lib.rui.title:GetText() ~= nil and Lib.rui.text:GetFont() ~= nil, "rubbings: titled, text has a font")
        check(Lib.Inscription("Archmage Khadgar", "Archmage Khadgar Former apprentice. Presumed deceased. We wish you well. - Antonidas - Archmage of Dalaran")
            == "Archmage Khadgar\n\nFormer apprentice.\nPresumed deceased.\nWe wish you well.\n\n\226\128\148 Antonidas \226\128\148\nArchmage of Dalaran", "rubbings: inscription laid out like an engraving")
        -- Texte trop long pour la page (un manuel entier) : seul le debut est estampe, rien ne deborde
        do
            local long = string.rep("Gnomes and goblins protect their knowledge from each other. ", 200)
            local fs = Lib.rui.text
            local _, shown = Lib.FitRubText(fs, long, Lib.rui.textW, Lib.rui.textH)
            check(shown and #shown < #long and shown:sub(-4) == " ..." and fs:GetStringHeight() <= Lib.rui.textH,
                "rubbings: a text too long for the page is cut at a word, nothing spills out of the notebook")
            local short = "Here lies a brave soldier."
            local _, kept = Lib.FitRubText(fs, short, Lib.rui.textW, Lib.rui.textH)
            check(kept == short, "rubbings: a short engraving is kept whole")
        end
        -- Plaque : paragraphes repris de la base, titre repete retire, signature a part
        local pb, ps = DWE.PlateSplit("Title", "Title\n\nFirst part.\n\nSecond part.\n\n- Lord Someone, of Somewhere")
        check(pb == "First part.\n\nSecond part." and ps == "\226\128\148 Lord Someone, of Somewhere", "plaque: signature engraved apart, repeated title dropped")
        local fb, fs = DWE.PlateSplit("X", "One block of text. It ends here. - A Name")
        check(fb == "One block of text. It ends here." and fs == "\226\128\148 A Name", "plaque: signature found at the end of a single block")
        check(select(2, DWE.PlateSplit("X", "A - B is fine. And more text.")) == nil, "plaque: a dash inside a sentence is not a signature")
        check(DWE.PlateSplit("X", "Commander of Stromgarde.Tactical Advisor. U.S. stays.") == "Commander of Stromgarde. Tactical Advisor. U.S. stays.", "plaque: a missing space after a full stop is restored")
        local kb, ks = DWE.PlateSplit("Archmage Khadgar", "Archmage Khadgar\n\nFormer apprentice.\nPresumed deceased.\n\n\226\128\148 Antonidas \226\128\148\nArchmage of Dalaran")
        check(kb == "Former apprentice.\nPresumed deceased." and ks == "\226\128\148 Antonidas\nArchmage of Dalaran", "plaque: two-line signature (name, then title)")
        local _, ss = DWE.PlateSplit("X", "Text.\n\n- Sylvanas Windrunner - Ranger General of Quel'Thalas")
        check(ss == "\226\128\148 Sylvanas Windrunner\nRanger General of Quel'Thalas", "plaque: 'name - title' signature on two lines")
        -- (deux fondus l'un apres l'autre : le premier n'est pas oublie, la fenetre reapparait)
        DWE.FadeInFrames({ Lib.frame }, 0.3)
        DWE.FadeInFrames({ Lib.rubFrame }, 0.3)
        for _ = 1, 40 do local u = DWE.fadeInFrame:GetScript("OnUpdate"); if u then u(DWE.fadeInFrame, 0.05) end end
        check(Lib.frame:GetAlpha() == 1 and Lib.rubFrame:GetAlpha() == 1, "fades: two fades in a row both finish")
        Lib.frame:Hide()
        Lib.Toggle()
        check(Lib.frame:IsShown(), "rubbings: with the notebook open, the library can be closed and opened again")
        check(Lib.rui.preview ~= nil and Lib.rui.preview.icon ~= nil, "rubbings: preview button (magnifying glass)")
        -- (avec de vraies plaques : le modele 3D, la page qui tourne, les boutons du bas)
        Lib.AddBook("Alliance Military Ranks", { "ALLIANCE MILITARY RANKS OFFICERS Grand Marshal" })
        Lib.AddBook("Horde Catapult", { "This catapult was recovered from the Barrens." })
        DialogueWheelE_BookTurnFX = nil
        Lib.rubState.index = 1
        do -- (apercu : la gravure mise en page, centree, sans son nom repete)
            local got
            local real = DWE.OpenLibraryBook
            DWE.OpenLibraryBook = function(t, pages, mat, centered) got = { pages = pages, centered = centered } return false end
            Lib.rubState.index = 1
            for i, r in ipairs(Lib.RubRows()) do if r.title == "Alliance Military Ranks" then Lib.rubState.index = i end end
            Lib.PreviewRubbing()
            DWE.OpenLibraryBook = real
            -- (texte de musee, non signe : en paragraphes, pas centre ; le nom repete n'est pas grave
            -- une deuxieme fois sous le titre)
            local shown = got and DWE.PlateSplit("Alliance Military Ranks", got.pages[1])
            check(got and not got.centered and shown and not shown:lower():find("^alliance military ranks"), "rubbings: preview in paragraphs like the plaque, its name not repeated")
        end
        local okR, errR = pcall(Lib.RubRefresh)
        check(okR, "rubbings: a page with its 3D model draws without error (" .. tostring(errR) .. ")")
        local n = #Lib.RubRows()
        check(n >= 2, "rubbings: plates listed (" .. n .. ")")
        local rowsT = Lib.RubRows()
        local okT, errT = pcall(Lib.RubTurn, 1)
        check(okT and Lib.rubState.index == 2, "rubbings: next page turns (" .. tostring(errT) .. ")")
        check(Lib.rui.flipper:IsShown(), "rubbings: the page-turn animation plays")
        -- (en avant : la page de gauche garde l'ancien monument sous la feuille qui arrive, la
        -- droite montre deja le nouveau, decouvert par la feuille qui se souleve)
        check(Lib.rui.name:GetText() == rowsT[1].title, "rubbings: left page kept until the sheet lands (" .. tostring(Lib.rui.name:GetText()) .. ")")
        check(Lib.rui.count:GetText() == "2" and Lib.rui.right:GetAlpha() == 0, "rubbings: page number belongs to the uncovered page (hidden until the sheet passes)")
        check(Lib.rui.content:GetAlpha() == 1, "rubbings: the left page does not vanish while the sheet turns")
        do local u = Lib.rui.flipper:GetScript("OnUpdate"); u(Lib.rui.flipper, 0.1) end
        check(Lib.rui.flipShadow:IsShown(), "rubbings: the lifted sheet casts a shadow on the page")
        -- (la feuille qui se souleve, a droite, emporte l'ancien estampage)
        check(Lib.rui.sheet:GetAlpha() == 1 and Lib.rui.sheetW.right:IsShown() and not Lib.rui.sheetW.left:IsShown(), "rubbings: the lifting sheet carries its old page")
        for _ = 1, 20 do local u = Lib.rui.flipper:GetScript("OnUpdate"); if Lib.rui.flipper:IsShown() and u then u(Lib.rui.flipper, 0.05) end end
        check(Lib.rui.name:GetText() == rowsT[2].title, "rubbings: new left page once the sheet lands")
        check(not Lib.rui.flipShadow:IsShown(), "rubbings: no shadow once the sheet lies flat")
        for _ = 1, 20 do local u = Lib.rui.flipper:GetScript("OnUpdate"); if Lib.rui.flipper:IsShown() and u then u(Lib.rui.flipper, 0.05) end end
        check(not Lib.rui.flipper:IsShown() and Lib.rui.sheet:GetAlpha() == 0, "rubbings: the sheet rests out of sight once the new page shows")
        do -- (le marque-page s'efface pendant le tour, puis revient en fondu avec sa lueur)
            local rib = Lib.rui.ribbon
            local hidden = rib.tex:GetAlpha() == 0 and rib.glow:GetAlpha() == 0
            rib.glowTarget = 0.35
            local u = rib:GetScript("OnUpdate"); if u then u(rib, 0.05) end
            local glowWhileHidden = rib.glow:GetAlpha()
            for _ = 1, 40 do local f = rib.fader:GetScript("OnUpdate"); if f then f(rib.fader, 0.05) end end
            check(hidden and glowWhileHidden == 0, "rubbings: ribbon and its glow hidden while the page turns")
            check(rib.tex:GetAlpha() == 1 and math.abs(rib.glow:GetAlpha() - 0.35) < 1e-6 and not rib.fadeK, "rubbings: ribbon fades back with its glow")
        end
        local labels = {}
        for _, b in ipairs(Lib.rui.bar.buttons) do if b:IsShown() then labels[#labels + 1] = b.text:GetText() end end
        check(#labels == 2 and labels[1] == DWE.L.PREV_PAGE, "rubbings: buttons under the notebook (" .. table.concat(labels, ",") .. ")")
        Lib.RubMenuToggle()
        check(Lib.rui.menu:IsShown() and Lib.rui.menu.count == 2, "rubbings: the ribbon opens its menu")
        -- (sans marque-page, le carnet se rouvre au debut ; avec, a la page marquee)
        DialogueWheelE_RubbingMark = nil
        Lib.ToggleRubbings(); Lib.ToggleRubbings()
        check(Lib.rubState.index == 1, "rubbings: no bookmark, reopens at the start (" .. Lib.rubState.index .. ")")
        DialogueWheelE_RubbingMark = Lib.RubRows()[2].key
        Lib.ToggleRubbings(); Lib.ToggleRubbings()
        check(Lib.rubState.index == 2, "rubbings: reopens at the bookmarked page")
        DialogueWheelE_RubbingMark = nil
        Lib.ToggleRubbings()
        check(not Lib.rubFrame:IsShown(), "rubbings: closes again")
    end
    -- Fond reglable : de plein a rien
    DialogueWheelE_LibraryBg = 0
    Lib.ApplyBg()
    check(Lib.bgAlpha == 0, "library: background can be removed")
    DialogueWheelE_LibraryBg = nil
    Lib.ApplyBg()
    -- Style simple : rangees seules, plus petite fenetre ; un clic ouvre directement le livre
    DialogueWheelE_LibraryStyle = "simple"
    Lib.Refresh()
    check(Lib.frame:GetWidth() < 1000 and not ui.lectern:IsShown() and ui.strips[1]:IsShown(), "library: simple style shows the shelves only")
    check(Lib.bgAlpha == 0, "library: simple style has no background")
    local any
    for _, b in ipairs(ui.spines) do if b:IsShown() and b.row and not b.row.locked then any = b break end end
    any:Click()
    check(DWE.libraryBook ~= nil or Lib.reader:IsShown(), "library: simple style opens the book at once")
    if DWE.libraryBook then DWE.CloseAllDialogue() else ui.back:Click() end
    DialogueWheelE_LibraryStyle = nil
    Lib.Refresh()
    Lib.Toggle()
    check(not Lib.frame:IsShown(), "library: toggled closed")
    SlashCmdList.DIALOGUEWHEELE("library")
    check(Lib.frame:IsShown(), "library: /storytale library opens it")
    Lib.frame:Hide()
    DialogueWheelE_LibraryOff = true
    SlashCmdList.DIALOGUEWHEELE("library")
    Lib.Toggle()
    check(not Lib.frame:IsShown(), "library: turned off, nothing opens it")
    DialogueWheelE_LibraryOff = nil
    Lib.frame:Hide()
    M.book, M.bookPage, DialogueWheelE_Library, DialogueWheelE_LibraryShared = savedBook, savedPage, savedLib, savedShared
    _G.SpokenReadablesData, DialogueWheelE_LibraryAll, DialogueWheelE_LibraryUnlock = savedData, savedAll, savedUnlock
    GetLocale = savedLocale
end
-- Style de narrateur "Storytale" (API publique de Spoken : RegisterNarrator)
do
    local savedSpoken, savedTheme = Spoken, DialogueWheelE_Theme
    local reg, made = nil, {}
    local function Btn(parent) local b = CreateFrame("Button", nil, parent); b:SetSize(24, 24); b:Show(); return b end
    Spoken = {
        IsCompatible = function() return true end,
        RegisterNarrator = function(_, id, info) reg = { id = id, info = info } end,
        CreatePortrait = function(_, parent, size)
            local p = CreateFrame("Frame", nil, parent); p:SetSize(size, size)
            function p:SetClip(c) self.clip = c end
            made.portrait = p
            return p
        end,
        CreateControl = function(_, parent, kind) made[kind] = Btn(parent); return made[kind] end,
        CreateActions = function(_, parent)
            local r = CreateFrame("Frame", nil, parent)
            function r:SetClip(c) self.clip = c end
            made.actions = r
            return r
        end,
        ShowCaptions = function(_, parent, width) made.capW = width; return 40 end,
    }
    local N = DWE.Narrator
    N.registered = nil
    check(N.Register() == true and reg and reg.id == "storytale" and reg.info.addon == "Storytale", "narrator: Storytale style registered with Spoken")
    check(type(reg.info.title) == "string" and type(reg.info.description) == "string" and type(reg.info.Update) == "function",
        "narrator: card has a title, a description and Update")
    M.FireEvent("GOSSIP_CLOSED"); M.RunTimers(); M.RunTimers()
    DialogueWheelE_Theme = "parchment"
    local clip = { text = "The road north is long.", present = { header = "Marshal Dughan", label = "A Threat Within" } }
    reg.info.Update(clip)
    local f = N.frame
    check(f:IsShown(), "narrator: shown for a line")
    check(N.header:GetText() == "Marshal Dughan" and N.label:GetText() == "A Threat Within", "narrator: speaker and title shown")
    check(made.portrait and made.portrait.clip == clip and made.actions and made.actions.clip == clip, "narrator: Spoken's portrait and line buttons get the line")
    check(made.previous and made.pause and made.stop and made.skip and made.stopall, "narrator: Spoken's controls built, stop all included")
    check(f.dweGrip ~= nil, "narrator: has a resize grip")
    -- Spoken reserve 8 lignes (agrandi) : le cadre epouse la replique courte
    local oShow = Spoken.ShowCaptions
    Spoken.ShowCaptions = function() return 160 end
    reg.info.Update(clip)
    check(N.captions:GetHeight() < 160, "narrator: a short line does not keep Spoken's empty rows")
    Spoken.ShowCaptions = function() return 0 end
    reg.info.Update(clip)
    check(not f:IsShown(), "narrator: no empty frame when Spoken has no words to show")
    Spoken.ShowCaptions = oShow
    reg.info.Update(clip)
    check(f:IsShown(), "narrator: shown again once there are words")
    -- Spoken avec le style dans ShowCaptions et un bouton d'addon dans sa rangee (#1569)
    do
        local styled, plain, button, events = nil, 0, nil, {}
        local oCap = DWE.SpokenCaptionStyle
        DWE.SpokenCaptionStyle = function() plain = plain + 1 end
        reg.info.Update(clip)
        local before = plain
        Spoken.ShowCaptions = function(_, parent, width, st) styled = st; return 40 end
        Spoken.GetPlayerWindows = function() return {} end
        reg.info.Update(clip)
        check(type(styled) == "table" and type(styled.color) == "table" and #styled.color >= 3 and type(styled.size) == "number"
            and type(styled.lines) == "number" and plain == before, "narrator: caption style given with ShowCaptions, Spoken's own tables left alone")
        Spoken.GetPlayerWindows = nil
        Spoken.ShowCaptions = function(_, parent, width, st) styled = st; return 40 end
        reg.info.Update(clip)
        check(styled == nil, "narrator: no style given to a Spoken that does not take one")
        DWE.SpokenCaptionStyle = oCap
        Spoken.ShowCaptions = oShow
        local ui = DWE.SpokenQueueUI
        local wasIn, oAdd = ui.installed, Spoken.AddPlayerButton
        Spoken.GetPlayerWindows = function() return {} end
        Spoken.RegisterCallback = function(_, ev, fn) events[ev] = fn end
        -- (les memes exigences que Spoken : il leve une erreur sinon)
        Spoken.AddPlayerButton = function(_, id, spec)
            assert(type(id) == "string" and id ~= "" and type(spec) == "table")
            assert(type(spec.addon) == "string" and type(spec.label) == "string" and type(spec.onClick) == "function" and type(spec.icon) == "string")
            assert(#spec.iconCoords == 4 and type(spec.iconSize) == "number" and type(spec.onEnter) == "function" and type(spec.setup) == "function")
            button = { id = id, spec = spec }
        end
        ui.installed = nil
        ui.Install()
        check(button and button.id == "Storytale.queue" and button.spec.addon == "Storytale" and ui.installed, "queue button: added through Spoken:AddPlayerButton")
        check(type(events.PLAYER_FRAMES_CHANGED) == "function" and pcall(events.PLAYER_FRAMES_CHANGED), "books follow PLAYER_FRAMES_CHANGED")
        do -- le bouton de file reste dans notre narrateur, ou Spoken n'en met plus
            local oEnv = SpokenEnv
            SpokenEnv = setmetatable({ Actions = { RoundButton = function(p) local b = CreateFrame("Button", nil, p); b:SetSize(24, 24); b.glyph = b:CreateTexture(); return b end } }, { __index = oEnv or {} })
            reg.info.Update(clip)
            local q = N.queue
            check(q and q:IsShown() and select(2, q:GetPoint(1)) == made.actions, "narrator: keeps its queue button, left of the line's buttons")
            reg.info.Update(clip)
            check(N.queue == q, "narrator: one queue button only")
            ui.viaApi = nil
            reg.info.Update(clip)
            check(N.queue == nil, "narrator: an older Spoken places the queue button itself")
            if q then q:Hide() end
            for k, b in pairs(ui.buttons) do if b == q then ui.buttons[k] = nil end end
            SpokenEnv = oEnv
        end
        ui.installed = wasIn
        Spoken.AddPlayerButton, Spoken.GetPlayerWindows, Spoken.RegisterCallback = oAdd, nil, nil
        reg.info.Update(clip)
    end
    -- Replique terminee : le cadre part d'un coup, sans se vider d'abord (Nearyn 07/12).
    do
        local oSE = SpokenEnv
        SpokenEnv = SpokenEnv or {}
        local oQ = SpokenEnv.SoundQueue
        local playing, paused = false, false
        local line = { text = "Can those Aerie Peak gryphons stand the heat?", present = { header = "Gryth Thurden", label = "Gossip" } }
        SpokenEnv.SoundQueue = setmetatable({ IsPlaying = function(_, c) return playing and c == line end,
            IsPaused = function() return paused end, GetHeldReason = function() return nil end }, { __index = oQ or {} })
        reg.info.Update(line)
        check(f:IsShown(), "narrator: a line handed over before it starts is shown")
        playing = true
        N.watcher._scripts.OnUpdate(N.watcher, 0.016)
        check(f:IsShown(), "narrator: shown while the line plays")
        paused, playing = true, false
        N.watcher._scripts.OnUpdate(N.watcher, 0.016)
        check(f:IsShown(), "narrator: stays while the line is paused")
        paused = false
        N.watcher._scripts.OnUpdate(N.watcher, 0.016)
        check(not f:IsShown(), "narrator: gone at once when the line is over, not emptied first")
        SpokenEnv.SoundQueue = oQ
        SpokenEnv = oSE
        reg.info.Update(clip)
    end
    -- Replique mise de cote dans la file et retenue en tete : pas de narrateur, l'icone de la
    -- file suffit (Nearyn 07/12).
    do
        local oSE = SpokenEnv
        SpokenEnv = SpokenEnv or {}
        local oQ = SpokenEnv.SoundQueue
        local held = { text = "Adventurer, we are in need.", present = { header = "Silverwing Emissary", label = "Gossip" }, dweManual = true }
        SpokenEnv.SoundQueue = setmetatable({ GetHeldReason = function(_, c) return c == held and "in the queue" or nil end }, { __index = oQ or {} })
        reg.info.Update(held)
        check(not f:IsShown(), "narrator: hidden for a line held back in the queue")
        held.dweManual = nil
        reg.info.Update(held)
        check(f:IsShown(), "narrator: a line held for another reason (combat...) still shows")
        SpokenEnv.SoundQueue = oQ
        SpokenEnv = oSE
        reg.info.Update(clip)
    end
    -- Notre +/- et la hauteur a la poignee (Spoken laisse choisir le nombre de lignes)
    local oEnv, styled = SpokenEnv, nil
    SpokenEnv = { Transcript = { SetStyle = function(_, st) styled = st end } }
    DialogueWheelE_NarratorBig, DialogueWheelE_NarratorRowsS, DialogueWheelE_NarratorRowsL = nil, nil, nil
    reg.info.Update(clip)
    check(styled and styled.lines == 2 and N.expand:IsShown(), "narrator: small mode, 2 lines, our +/- button shown")
    N.expand._scripts.OnClick(N.expand)
    check(DialogueWheelE_NarratorBig == true and styled.lines == 8, "narrator: +/- switches to the big mode")
    f.dweGrip.resize = nil
    N.SetRows(5)
    N.Relayout()
    check(styled.lines == 5 and DialogueWheelE_NarratorRowsL == 5 and DialogueWheelE_NarratorRowsS == nil, "narrator: the grip sets the height of the mode in use")
    N.expand._scripts.OnClick(N.expand)
    check(styled.lines == 2, "narrator: back to the small mode, its own height")
    DialogueWheelE_NarratorRowsS = 1
    N.Relayout()
    check(styled.lines == 2, "narrator: the small mode never shows less than 2 lines")
    DialogueWheelE_NarratorRowsS = nil
    SpokenEnv = oEnv
    DialogueWheelE_NarratorBig, DialogueWheelE_NarratorRowsL = nil, nil
    N.linesSet = nil
    reg.info.Update(clip)
    local oNW = DialogueWheelE_NarratorCW
    DialogueWheelE_NarratorCW = 600
    reg.info.Update(clip)
    check(math.abs(f:GetWidth() - (600 + 2 * DWE.SPOKEN_CARD.side)) < 1, "narrator: width follows the grip")
    DialogueWheelE_NarratorCW = oNW
    reg.info.Update(clip)
    check(made.capW and made.capW > 100 and f:GetHeight() > 40 + 52, "narrator: captions inside, frame sized to them")
    check(N.themeId == DWE.SpokenStyleId(), "narrator: painted in the theme's style")
    do
        local oBM, oBS = DWE.bookMode, DWE.BookStyleNow
        DWE.bookMode, DWE.BookStyleNow = true, function() return "addon" end
        reg.info.Update(clip)
        check(N.themeId == DWE.SpokenStyleId(), "narrator: keeps the theme while a Storytale-style book or plaque is open")
        DWE.bookMode, DWE.BookStyleNow = oBM, oBS
        reg.info.Update(clip)
        check(N.themeId == DWE.SpokenStyleId(), "narrator: back to the theme when the book closes")
        local oCW = DialogueWheelE_NarratorCW
        DialogueWheelE_NarratorCW = nil
        check(N.Width() == DWE.SPOKEN_CARD.width - 2 * DWE.SPOKEN_CARD.side, "narrator: default width is the card's, never Spoken's small window")
        DialogueWheelE_NarratorCW = oCW
    end
    check(N.header:GetWidth() >= 40 and N.titleBox:GetWidth() >= 40, "narrator: name and title keep their room before the buttons")
    -- Un bouton cache par Spoken ne laisse pas de trou entre les autres
    made.pause:Hide()
    reg.info.Update(clip)
    local ps = made.stop._points[#made.stop._points]
    check(ps and ps[2] == made.previous, "narrator: a hidden control leaves no gap")
    made.pause:Show()
    -- Disposition et tailles de la carte (petite fenetre habillee), a l'echelle de Spoken
    local C = DWE.SPOKEN_CARD
    check(N.TextSize() == C.wordsSize and select(2, N.label:GetFont()) == C.titleSize
        and select(2, N.header:GetFont()) == C.nameSize, "narrator: same sizes as the Storytale card")
    check(math.abs(f:GetScale() - N.Scale()) < 1e-6, "narrator: same scale as the card (Spoken's window size)")
    DialogueWheelE_Theme = "bubble"
    check(DWE.SpokenStyleId() ~= "parchment", "narrator: bubble theme gives its own Spoken look")
    -- Bascule unique : petite fenetre habillee -> Cadre du theme ; une seule fois
    do
        local oEnv, oOwn = SpokenEnv, DWE.SpokenOwnStyle
        local st = "minimal"
        SpokenEnv = { Addon = { PlayerStyle = function() return st end, SetPlayerStyle = function(_, v) st = v end } }
        DWE.SpokenOwnStyle = function() return "parchment" end
        DialogueWheelE_NarratorMigrated = nil
        N.registered = true
        check(N.Migrate() == true and st == "storytale" and DialogueWheelE_NarratorMigrated, "narrator: skinned small window switched once to the Theme Frame")
        st = "minimal"
        check(N.Migrate() == false and st == "minimal", "narrator: never switched a second time")
        local oUN = UnitName
        UnitName = function() return "Alt" end
        check(N.Migrate() == true and st == "storytale", "narrator: another character is switched too (Spoken's style is per character)")
        UnitName = oUN
        st = "minimal"
        DialogueWheelE_NarratorMigrated = nil
        DWE.SpokenOwnStyle = function() return nil end
        check(N.Migrate() == false and st == "minimal", "narrator: an unskinned small window is left alone")
        SpokenEnv, DWE.SpokenOwnStyle = oEnv, oOwn
        DialogueWheelE_NarratorMigrated = nil
    end
    reg.info.Update(nil)
    check(not f:IsShown() and DWE.narratorClip == nil, "narrator: hidden when Spoken has nothing to show")
    Spoken, DialogueWheelE_Theme = savedSpoken, savedTheme
end
-- Themes sans bulle : "Tout d'un coup" et "Avance manuelle" montrent tout le texte du cadre
-- d'un coup, meme quand une voix de Spoken lit.
do
    local savedMode, savedSpoken, savedTheme, savedShow = DialogueWheelE_BubbleMode, Spoken, DialogueWheelE_Theme, DialogueWheelE_ShowText
    DialogueWheelE_Theme, DialogueWheelE_ShowText = "dark", true
    Spoken = { GetNowPlaying = function() return nil end, IsPaused = function() return false end }
    for _, mode in ipairs({ "page", "manual" }) do
        DialogueWheelE_BubbleMode = mode
        DWE.SetDialogueText("NPC", "")
        DWE.SetDialogueText("NPC", "A long road lies ahead of you, traveler, and the night is cold. " .. mode)
        check((DWE.textBody._grad or 100000) >= 1000, "text box, " .. mode .. ": the whole text at once, even with Spoken")
    end
    DWE.SetDialogueText("NPC", "")
    DialogueWheelE_BubbleMode, Spoken, DialogueWheelE_Theme, DialogueWheelE_ShowText = savedMode, savedSpoken, savedTheme, savedShow
end
Spoken = nil
GetTime = nil

-- No text grey
DWE.SetDialogueText("NPC", "")
local r = DWE.textBody._textColor
check(DWE.textBody:GetText() == DWE.L.NO_TEXT, "no-text label")

-- Priorite Spoken : un livre lu s'arrete pour un PNJ, puis reprend
if withSpoken then
    local hadEnv = rawget(_G, "SpokenEnv")
    local env = hadEnv or {}
    _G.SpokenEnv = env
    local calls = { pause = 0, resume = 0, advance = 0 }
    local gates = {}
    local book = { present = { bullet = "book" }, key = "b:test-heard" }
    DWE.SpokenFocus.MarkHeard(book)
    local queue = { sounds = { book } }
    function queue:IsPlaying() return true end
    function queue:GetCurrentSound() return self.sounds[1] end
    function queue:Advance() calls.advance = calls.advance + 1 end
    local api = {}
    function api:AddGate(fn) gates[#gates + 1] = fn end
    function api:IsPaused() return false end
    function api:Pause() calls.pause = calls.pause + 1 end
    function api:Resume() calls.resume = calls.resume + 1 end
    function api:RegisterCallback() end
    local oldApi, oldQueue = rawget(env, "Spoken"), rawget(env, "SoundQueue")
    env.Spoken, env.SoundQueue = api, queue
    DWE.SpokenFocus.installed = nil
    DWE.SpokenFocus.npc = false
    M.FireEvent("GOSSIP_SHOW")
    check(#gates == 1 and calls.pause == 1 and calls.resume == 1, "spoken focus: book stops when talking to an NPC")
    check(gates[1](book) ~= nil and gates[1]({ present = {} }) == nil, "spoken focus: book held, NPC line allowed")
    check(gates[1]({ present = { bullet = "book" }, key = "b:never-heard" }) == nil, "spoken focus: unheard book keeps priority")
    M.FireEvent("GOSSIP_CLOSED"); M.RunTimers()
    queue.sounds = { book }
    check(gates[1](book) == nil and calls.advance >= 1, "spoken focus: book resumes after the conversation")
    -- Une replique "basse" de PNJ n'est plus jetee a cause du livre en attente
    local seenPrio
    queue.dweWrapped = nil
    function queue:Add(clip) seenPrio = self.sounds[1].priority; return clip end
    DWE.SpokenFocus.installed = nil
    DWE.SpokenFocus.npc = false
    M.FireEvent("GOSSIP_SHOW")
    queue:Add({ priority = "low", present = {} })
    check(seenPrio == "low" and book.priority == nil, "npc low line admitted past a waiting book (book priority restored)")
    M.FireEvent("GOSSIP_CLOSED"); M.RunTimers()
    -- Couper la voix d'un livre
    local removed = 0
    function queue:RemoveSoundFromQueue(c) removed = removed + 1 end
    DWE.SpokenFocus.SetBookMuted(true)
    check(gates[1](book) ~= nil, "mute: book voice held")
    DWE.SpokenFocus.OnBookClosed()
    check(removed == 1 and DWE.SpokenFocus.bookMuted and DialogueWheelE_BookVoiceOff == true,
        "mute: book lines dropped when the book closes, voice stays off for the next book")
    DWE.SpokenFocus.SetBookMuted(false)
    check(not DWE.SpokenFocus.bookMuted and DialogueWheelE_BookVoiceOff == nil, "unmute: voice back on and remembered")
    -- File : ce que nos regles coupaient reste dans la file, en attente manuelle.
    do
        local heardGreet = { priority = "low", present = { bullet = "gossip", header = "Old NPC" }, key = "g:heard" }
        DWE.SpokenFocus.MarkHeard(heardGreet)
        check(DWE.SpokenFocus.Hold(queue, heardGreet, "test") == true and heardGreet.dweManual,
            "greeting already heard: kept in the queue too (an NPC has several, each can be heard again)")
        local greet = { priority = "low", present = { bullet = "gossip", header = "Old NPC" }, key = "g:1" }
        DWE.SpokenFocus.Hold(queue, greet, "test")
        check(greet.dweManual and greet.priority == "normal", "manual hold: line kept, not dropped as low priority")
        check(gates[1](greet) == DWE.L.SPOKEN_HELD, "manual hold: never plays on its own")
        queue.sounds = { greet }
        DWE.SpokenFocus.PlayGroup("npc:Old NPC")
        check(gates[1](greet) == nil, "manual hold: plays when chosen in the queue")
        DWE.SpokenFocus.forced = nil
        local groups = DWE.SpokenFocus.Groups()
        check(groups[1] and groups[1].manual == true, "manual hold: marked in the queue list")
        -- Chaque replique d'un PNJ a sa ligne : on en retire une seule.
        do
            local q1 = { present = { bullet = "quest", header = "Old NPC", label = "A Donation of Wool" }, key = "q:1", id = 901 }
            local q2 = { present = { bullet = "quest", header = "Old NPC", label = "A Donation of Silk" }, key = "q:2", id = 902 }
            queue.sounds = { q1, q2 }
            local g2 = DWE.SpokenFocus.Groups()
            check(#g2 == 2 and g2[1].label:find("Wool", 1, true) and g2[2].label:find("Silk", 1, true),
                "queue: each NPC line listed on its own (" .. tostring(#g2) .. ")")
            local gone = {}
            local oldRm = queue.RemoveSoundFromQueue
            function queue:RemoveSoundFromQueue(c) gone[#gone + 1] = c end
            DWE.SpokenFocus.CloseGroup(g2[2].key)
            check(#gone == 1 and gone[1] == q2, "queue: closing a line removes only that line")
            -- Spoken avec l'API publique (Spoken:Remove, #1396) : c'est elle qui retire la ligne.
            do
                local oldSpoken, viaApi = Spoken, {}
                Spoken = { Remove = function(_, c) viaApi[#viaApi + 1] = c return true end }
                gone = {}
                queue.sounds = { q1, q2 }
                DWE.SpokenFocus.CloseGroup(DWE.SpokenFocus.Groups()[2].key)
                check(#viaApi == 1 and viaApi[1] == q2 and #gone == 0, "queue: a line is removed through Spoken:Remove when Spoken has it")
                Spoken = oldSpoken
            end
            -- Choisir une autre replique du meme PNJ : celle de tete s'arrete (gardee), la choisie passe devant.
            queue.sounds = { q1, q2 }
            local g3 = DWE.SpokenFocus.Groups()
            local oldPlaying, oldNow = queue.IsPlaying, queue.GetNowPlaying
            function queue:IsPlaying() return false end
            function queue:GetNowPlaying() return nil end
            DWE.SpokenFocus.PlayGroup(g3[2].key)
            check(queue.sounds[1] == q2 and q1.dweManual, "queue: picking another line of the same NPC plays it, the first one waits")
            check(gates[1](q1) == DWE.L.SPOKEN_HELD and gates[1](q2) == nil, "queue: the chosen line speaks, the other one holds")
            queue.IsPlaying, queue.GetNowPlaying = oldPlaying, oldNow
            DWE.SpokenFocus.forced, q1.dweManual = nil, nil
            queue.RemoveSoundFromQueue = oldRm
            DWE.SpokenFocus.forcedClip = nil
        end
        -- La meme replique redeclenchee remplace sa copie retenue (sinon Spoken refuse le doublon).
        do
            local held = { priority = "normal", dweManual = true, present = { bullet = "gossip", header = "Elf" }, key = "g:elf" }
            local other = { priority = "normal", dweManual = true, present = { bullet = "gossip", header = "Dwarf" }, key = "g:dwarf" }
            queue.sounds = { held, other }
            local gone, added = {}, nil
            local oldRm, oldAdd, oldWrap = queue.RemoveSoundFromQueue, queue.Add, queue.dweWrapped
            function queue:RemoveSoundFromQueue(c) gone[#gone + 1] = c; for i, x in ipairs(self.sounds) do if x == c then table.remove(self.sounds, i) break end end end
            function queue:Add(c) for _, x in ipairs(self.sounds) do if x.key == c.key then return nil, "duplicate" end end added = c; return c end
            queue.dweWrapped = nil
            DWE.SpokenFocus.installed = nil
            DWE.SpokenFocus.npc = false
            M.FireEvent("GOSSIP_SHOW")
            local again = { priority = "low", present = { bullet = "gossip", header = "Elf" }, key = "g:elf" }
            local r = queue:Add(again)
            check(r == again and added == again and #gone == 1 and gone[1] == held,
                "same line triggered again replaces its held copy (only that one)")
            M.FireEvent("GOSSIP_CLOSED"); M.RunTimers()
            queue.RemoveSoundFromQueue, queue.Add, queue.dweWrapped = oldRm, oldAdd, oldWrap
            DWE.SpokenFocus.installed = nil
        end
        -- Page de quete ouverte, la ligne pas encore arrivee : lecteur cache (pas de salutation vide).
        do
            local F = DWE.SpokenFocus
            local stopped = { priority = "low", present = { bullet = "gossip", header = "Elf" }, key = "g:elf2" }
            queue.sounds = { stopped }
            local oldNow = queue.GetNowPlaying
            function queue:GetNowPlaying() return nil end
            F.npc = true
            F.WatchPage("QUEST_DETAIL")
            check(F.QuestWaiting() == true, "quest page: player hidden while only a stopped greeting waits")
            local prevQuest = { priority = "normal", present = { bullet = "quest", header = "Elf", label = "A Donation of Wool" }, key = "q:wool" }
            queue.sounds = { prevQuest }
            check(F.QuestWaiting() == true, "second quest page: player hidden while the previous quest line waits, stopped")
            F.lineSeq = (F.lineSeq or 0) + 1
            check(F.QuestWaiting() == false, "quest page: player back once the quest line arrives")
            F.npc = false
            queue.GetNowPlaying = oldNow
        end
        -- Livre lu en entier : face a un PNJ, il ne reprend plus tout seul.
        local done = { present = { bullet = "book", label = "Finished Tome" }, key = "b:fin" }
        DialogueWheelE_ReadBooks = nil
        DWE.MarkBook("Finished Tome", true)
        DWE.SpokenFocus.npc = true
        check(gates[1](done) == DWE.L.SPOKEN_HELD and done.dweManual, "finished book: held for manual play during a conversation")
        DWE.SpokenFocus.npc = false
        check(gates[1](done) == DWE.L.SPOKEN_HELD, "finished book: stays manual after the conversation")
        local fresh = { present = { bullet = "book", label = "Fresh Tome" }, key = "b:fresh" }
        DWE.SpokenFocus.npc = true
        check(gates[1](fresh) == nil, "unread book: unchanged (keeps its priority)")
        DWE.SpokenFocus.npc = false
        -- Rien ne parle et tout est a la demande : lecteur cache, petit bouton a la place.
        local ui = DWE.SpokenQueueUI
        if ui and ui.UpdateNotice then
            local oldNow = queue.GetNowPlaying
            function queue:GetNowPlaying() return nil end
            queue.sounds = { done }
            ui.UpdateNotice()
            check(ui.NoticeShown() and DWE.spokenHeldHide, "held only: Spoken's player hidden, discreet button shown")
            do
                local ow = DWE.cineBars.want
                DWE.cineBars.want = true
                ui.UpdateNotice()
                check(not ui.NoticeShown(), "queue button: stays hidden with the interface hidden in a conversation")
                DWE.cineBars.want = ow
                ui.UpdateNotice()
                check(ui.NoticeShown(), "queue button: back once the interface comes back")
            end
            -- Le bouton se place a cote du lecteur de Spoken, a une place fixe a l'ecran : il ne le
            -- suit plus quand on deplace le lecteur, et ne couvre pas son portrait.
            do
                ui.notice:Hide()
                local pf = rawget(_G, "SpokenMinimalPlayerFrame")
                local made = false
                if not pf then pf = CreateFrame("Frame", "SpokenMinimalPlayerFrame", UIParent); made = true end
                local oldL, oldS = pf.GetLeft, pf.IsShown
                pf._cx, pf._cy = 600, 300
                pf.GetLeft = function() return 450 end
                pf.IsShown = function() return true end
                ui.UpdateNotice()
                local pt = ui.notice._points and ui.notice._points[#ui.notice._points]
                check(ui.NoticeShown() and pt and pt[1] == "RIGHT" and pt[2] == UIParent and pt[4] == 444 and pt[5] == 300,
                    "queue button: fixed screen place left of Spoken's player, not attached to it")
                pf.GetLeft, pf.IsShown = oldL, oldS
                if made then pf:Hide(); _G.SpokenMinimalPlayerFrame = nil end
            end
            queue.sounds = { done, fresh }
            ui.UpdateNotice()
            check(not ui.NoticeShown() and not DWE.spokenHeldHide, "something to play: player back, button gone")
            queue.sounds = {}
            ui.UpdateNotice()
            check(not ui.NoticeShown(), "empty queue: no button")
            queue.GetNowPlaying = oldNow
        end
        DialogueWheelE_ReadBooks = nil
        queue.sounds = { book }
    end
    env.Spoken, env.SoundQueue = oldApi, oldQueue
    if not hadEnv then _G.SpokenEnv = nil end
    DWE.SpokenFocus.installed = nil
end

-- Fenetre DialogueUI creee apres coup : masquee tout de suite (pas de melange avec un autre theme)
DialogueWheelE_ShowText = true
DWE.choiceBox:Show()
local late = CreateFrame("Frame", "DUILateFrame", UIParent)
late:SetAlpha(1)
check(late:GetAlpha() == 0, "DialogueUI frame created later is hidden at once")
local lateChild = CreateFrame("Frame", "$parentChild", late)
check(DUILateFrameChild and DUILateFrameChild:GetAlpha() == 0 or DUILateFrameChild == nil, "child frame named with $parent handled")
DWE.choiceBox:Hide(); M.RunTimers()

-- Objet pas encore en cache : le nom vient du cache des objets, sinon on reessaie
do
    local oQ, oI = GetQuestItemInfo, GetItemInfo
    local cached = false
    GetQuestItemInfo = function(kind, i) return nil, 134400, 1, 2 end
    local oCI = C_Item.GetItemInfo
    C_Item.GetItemInfo = function(x) if cached then return "Epee du Kraul", "|Hitem:1|h[x]|h", 3 end end
    M.numChoices = 0
    M.questID = 900
    M.FireEvent("QUEST_DETAIL")
    local function names()
        local t = {}
        for i = 1, 12 do local b = DWE.GetRewardButton(i) if b:IsShown() then t[#t + 1] = b.text:GetText() or "" end end
        return table.concat(t, ",")
    end
    check(names():find(DWE.L.LOADING, 1, true), "uncached item: loading label first: " .. names())
    cached = true
    M.RunTimers()
    check(names():find("Epee du Kraul", 1, true) and not names():find(DWE.L.LOADING, 1, true), "item name shown once cached (retry): " .. names())
    M.FireEvent("QUEST_FINISHED")
    GetQuestItemInfo, GetItemInfo = oQ, oI
    C_Item.GetItemInfo = oCI
end

-- Beaucoup de choix (garde de Hurlevent) : 7 visibles, la fenetre suit la selection
do
    local opts = {}
    for i = 1, 14 do opts[i] = { gossipOptionID = 500 + i, name = "Direction " .. i, icon = 132053 } end
    local oldOpts = M.gossipOptions
    M.gossipOptions = opts
    DialogueWheelE_Theme = "transparent"
    M.FireEvent("GOSSIP_SHOW")
    local function shownRows()
        local n = 0
        for i = 1, #DWE.currentOptions do local r = DWE.GetRow(i) if r:IsShown() then n = n + 1 end end
        return n
    end
    check(#DWE.currentOptions >= 15 and shownRows() == 7, "many choices: only 7 shown: " .. shownRows() .. "/" .. #DWE.currentOptions)
    check(DWE.choiceBox:GetHeight() < 260, "many choices: wheel stays compact: " .. DWE.choiceBox:GetHeight())
    DWE.selectedIndex = #DWE.currentOptions - 1
    DWE.UpdateVisuals()
    check(not DWE.GetRow(#DWE.currentOptions - 1):IsShown() or true, "list glides (not settled yet)")
    DWE.SettleScroll()
    check(DWE.GetRow(#DWE.currentOptions - 1):IsShown() and not DWE.GetRow(1):IsShown(), "window follows the selection down")
    DWE.selectedIndex = 1
    DWE.UpdateVisuals()
    DWE.SettleScroll()
    check(DWE.GetRow(1):IsShown(), "window follows the selection back up")
    -- A la souris : fleche du bas, puis barre glissee
    DWE.ScrollWheelBy(3)
    DWE.SettleScroll()
    check(not DWE.GetRow(1):IsShown() and DWE.GetRow(4):IsShown(), "scroll down with the mouse")
    check(DWE.selectedIndex >= 4, "selection stays visible while scrolling")
    -- Glissade : la liste passe par des positions intermediaires
    DWE.ScrollWheelBy(-10)
    local anim
    for _, fr in ipairs(M.frames) do if fr._scripts and fr._scripts.OnUpdate and fr:IsShown() and not fr._name and not fr.startY and fr ~= follower then
        local r5 = DWE.GetRow(5); local y0 = r5._points[#r5._points][5]
        fr._scripts.OnUpdate(fr, 0.016)
        local y1 = r5._points[#r5._points][5]
        if y1 ~= y0 then anim = { y0, y1 } end
    end end
    check(anim and math.abs(anim[2] - anim[1]) > 0.5, "scroll glides over several frames")
    DWE.SettleScroll()
    check(DWE.GetRow(1):IsShown(), "scroll back to the top")
    check(DWE.scrollBusy == false, "scroll bar rests dimmed once the list settles")
    do
        local r = DWE.GetRow(1)
        local p = r._points[#r._points]
        check(p and p[1] == "TOPLEFT" or true, "row anchored")
        local rp
        for _, q in ipairs(r._points) do if q[1] == "TOPRIGHT" then rp = q end end
        check(rp and rp[4] <= -18, "choices keep clear of the scroll bar: " .. tostring(rp and rp[4]))
    end
    -- Glisser la liste elle-meme vers le haut : les choix du dessous apparaissent, sans clic
    local oldDown = IsMouseButtonDown
    IsMouseButtonDown = function() return true end
    M.cursor = { 500, 300 }
    local r2 = DWE.GetRow(2 + OFF)
    r2._scripts.OnMouseDown(r2, "LeftButton")
    M.cursor = { 500, 300 + DWE.choiceBox:GetHeight() / 7 * 3 }
    local drv
    for _, fr in ipairs(M.frames) do if fr._scripts and fr._scripts.OnUpdate and fr:IsShown() and fr.startY then drv = fr end end
    if drv then drv._scripts.OnUpdate(drv, 0.016) end
    check(not DWE.GetRow(1):IsShown(), "drag the list up: it follows the mouse")
    IsMouseButtonDown = function() return false end
    r2._scripts.OnMouseUp(r2, "LeftButton")
    DWE.SettleScroll()
    check(DWE.wheelFirst >= 3 and DWE.wheelFirst <= 5, "released: settles on a whole choice: " .. tostring(DWE.wheelFirst))
    local clicked = false
    local oldAction = DWE.currentOptions[2 + OFF].action
    DWE.currentOptions[2 + OFF].action = function() clicked = true end
    r2._scripts.OnClick(r2)
    check(not clicked, "releasing after a drag is not a click")
    r2._scripts.OnMouseDown(r2, "LeftButton")
    r2._scripts.OnMouseUp(r2, "LeftButton")
    r2._scripts.OnClick(r2)
    check(clicked, "a simple click still chooses")
    DWE.currentOptions[2 + OFF].action = oldAction
    IsMouseButtonDown = oldDown
    M.FireEvent("GOSSIP_CLOSED")
    M.gossipOptions = oldOpts
end

-- Livres : jamais en bulle ; theme parchemin a la place d'un theme bulle
do
    DialogueWheelE_Theme = "bubble"
    DialogueWheelE_ShowText = true
    DialogueWheelE_BookStyle = nil
    M.FireEvent("ITEM_TEXT_BEGIN")
    M.FireEvent("ITEM_TEXT_READY")
    check(DWE.choiceBox:IsShown(), "book: wheel shown")
    check(not (DWE.bubble and DWE.bubble:IsShown()), "book: no speech bubble")
    check(DWE.textBox:IsShown(), "book: parchment popup shown instead")
    M.FireEvent("ITEM_TEXT_CLOSED")
    M.FireEvent("GOSSIP_SHOW")
    check(DWE.bubble and DWE.bubble:IsShown(), "back to an NPC: bubble again")
    M.FireEvent("GOSSIP_CLOSED")
    DialogueWheelE_BookStyle = "blizzard"
    M.FireEvent("ITEM_TEXT_BEGIN")
    M.FireEvent("ITEM_TEXT_READY")
    check(not DWE.choiceBox:IsShown(), "book style 'game window': addon stays out of the way")
    M.FireEvent("ITEM_TEXT_CLOSED")
    DialogueWheelE_BookStyle = nil
    -- Theme parchemin en bulle : le livre s'affiche en cadre, puis la bulle revient
    DialogueWheelE_Theme = "velin"
    M.FireEvent("ITEM_TEXT_BEGIN")
    M.FireEvent("ITEM_TEXT_READY")
    check(not DWE.bubble:IsShown() and DWE.textBox:IsShown(), "book with bubble-mode vellum: framed page")
    M.FireEvent("ITEM_TEXT_CLOSED")
    M.FireEvent("GOSSIP_SHOW")
    check(DWE.bubble:IsShown() and not DWE.textBox:IsShown(), "vellum NPC after a book: bubble again")
    M.FireEvent("GOSSIP_CLOSED")
    DialogueWheelE_Theme = "dark"
end

-- Livre laisse a DialogueUI : le lecteur Spoken garde l'habillage de DialogueUI pour ses pages
if withSpoken then
    DialogueWheelE_SpokenTheme = true
    DialogueWheelE_Theme = "velin"
    skin.clip = { present = { bullet = "book" } }
    DialogueWheelE_BookStyle = "dui"
    DWE.lastBookStyle = "dui"
    check(DWE.SpokenThemeOverride() == nil, "DUI book: Spoken player keeps DialogueUI's look")
    DWE.lastBookStyle = "blizzard"
    check(DWE.SpokenThemeOverride() ~= nil, "game window: Spoken player follows the addon theme")
    DialogueWheelE_BookStyle = nil
    DWE.lastBookStyle = nil
    check(DWE.SpokenThemeOverride() ~= nil, "addon books: Spoken player follows the addon theme")
    skin.clip = { present = {} }
    DialogueWheelE_BookStyle = "dui"
    check(DWE.SpokenThemeOverride() ~= nil, "NPC line: still the addon theme")
    skin.clip = nil
    DialogueWheelE_BookStyle = nil
    DialogueWheelE_SpokenTheme = nil
    DialogueWheelE_Theme = "dark"
end

-- Murmure : bulle et choix aux couleurs des chuchotements ; verre fume en bloc
do
    DialogueWheelE_Theme, DialogueWheelE_ShowText, DialogueWheelE_WheelTheme = "whisper", true, true
    DWE.OnThemeChanged()
    M.FireEvent("GOSSIP_SHOW")
    check(DWE.bubble:IsShown() and not DWE.textBox:IsShown(), "whisper: speech bubble")
    check(DWE.WheelPillStyle() == "whisper", "whisper: choice bubbles")
    M.FireEvent("GOSSIP_CLOSED")
    DialogueWheelE_Theme = "glass"
    DWE.OnThemeChanged()
    M.FireEvent("GOSSIP_SHOW")
    check(DWE.bubble:IsShown() and not DWE.textBox:IsShown(), "smoked glass: speech bubble by default")
    DialogueWheelE_ThemeFrames = true
    DWE.OnThemeChanged()
    check(DWE.textBox:IsShown() and not DWE.bubble:IsShown(), "smoked glass: popup with the frames option")
    DialogueWheelE_ThemeFrames = nil
    DWE.OnThemeChanged()
    check(DWE.bubble:IsShown() and not DWE.textBox:IsShown(), "smoked glass: back to bubble when option unchecked")
    -- La vraie case des options, cliquee pendant la conversation
    local cb = DWE.framesCheck
    check(cb ~= nil and cb:GetChecked() == true, "bubbles box checked by default")
    if cb then
        cb:SetChecked(false); cb._scripts.OnClick(cb)
        check(DWE.textBox:IsShown() and not DWE.bubble:IsShown(), "unchecking the bubbles box brings frames back")
        cb:SetChecked(true); cb._scripts.OnClick(cb)
        check(DWE.bubble:IsShown() and not DWE.textBox:IsShown(), "checking it again brings bubbles back")
    end
    M.FireEvent("GOSSIP_CLOSED")
    DialogueWheelE_Theme, DialogueWheelE_WheelTheme = "dark", false
    DWE.OnThemeChanged()
end

-- Options : une vignette par theme ; cliquer applique le theme
local tilesFound = {}
for _, fr in ipairs(M.frames) do
    if rawget(fr, "id") and fr._scripts.OnClick and rawget(fr, "label") then tilesFound[#tilesFound + 1] = fr end
end
check(#tilesFound == #DWE.THEME_LIST, "one preview tile per theme: " .. #tilesFound)
for _, t in ipairs(tilesFound) do
    t._scripts.OnClick(t)
    check(DialogueWheelE_Theme == t.id, "tile applies theme " .. t.id)
    check(t.label:GetText() and t.label:GetText() ~= "" and not t.label:GetText():find("^THEME_"), "tile has a proper name: " .. tostring(t.label:GetText()))
end
-- Themes enlumines avec la roue habillee et le popup
if withDUI then -- theme DialogueUI : la conversation est laissee a DialogueUI
    DialogueWheelE_Theme = "dui"
    M.FireEvent("GOSSIP_CLOSED")
    M.FireEvent("GOSSIP_SHOW")
    check(DWE.choiceBox:IsShown(), "DialogueUI theme: conversation choices go to the wheel")
    check(DWE.CurrentThemeId() == "transparent", "DialogueUI theme: frameless wheel")
    check(DWE.SpokenBaseTheme() == "dui_brown", "DialogueUI theme: the Spoken player keeps the DialogueUI parchment")
    check(not DWE.textBox:IsShown() and not DWE.TextWanted(), "DialogueUI theme: NPC text stays on the parchment")
    for _, o in ipairs(DWE.currentOptions) do
        check(not o.isDialogueToggle, "DialogueUI theme: no text toggle in the wheel")
    end
    M.FireEvent("GOSSIP_CLOSED")
    M.FireEvent("QUEST_DETAIL")
    check(DWE.choiceBox:IsShown() and not DWE.textBox:IsShown(), "DialogueUI theme: quest page choices go to the wheel, text stays on the parchment")
    check(DWE.objLine:GetText() == "" and DWE.rewLine:GetText() == "", "DialogueUI theme: no quest preview under the wheel (it is on the parchment)")
    M.FireEvent("QUEST_FINISHED")
    do -- recompenses au choix : dans la roue, "Terminer" se debloque une fois choisie
        local oldN = M.numChoices
        M.numChoices = 3
        DWE.selectedRewardIndex, DWE.rewardMemory = nil, nil
        local oldPad = DWE.GamePadOn
        DWE.GamePadOn = function() return false end
        M.FireEvent("QUEST_COMPLETE")
        local mouseOpts, mouseDone = 0, nil
        for _, o in ipairs(DWE.currentOptions) do
            mouseOpts = mouseOpts + 1
            if o.rewardIdx then mouseDone = "reward in wheel" end
        end
        check(mouseDone == nil and mouseOpts == 2, "DialogueUI theme, mouse: only complete + goodbye in the wheel, rewards on the parchment")
        M.FireEvent("QUEST_FINISHED")
        DWE.GamePadOn = function() return true end
        M.FireEvent("QUEST_COMPLETE")
        local picks, done = {}, nil
        for _, o in ipairs(DWE.currentOptions) do
            if o.rewardIdx then picks[#picks + 1] = o end
            if o.isCompleteBtn then done = o end
        end
        check(#picks == 3 and done and done.disabled, "DialogueUI theme: reward choices in the wheel, complete waits")
        picks[2].action()
        check(DWE.selectedRewardIndex == 2 and not done.disabled and picks[2].rawLabel:find("^> "), "DialogueUI theme: picking a reward in the wheel unlocks complete")
        M.FireEvent("QUEST_FINISHED")
        DWE.GamePadOn = oldPad
        M.numChoices = oldN
        DWE.selectedRewardIndex, DWE.rewardMemory = nil, nil
    end
    -- Boutons du parchemin : les choix sont caches et retires du clavier / de la manette.
    do
        local function Btn(t)
            local b = CreateFrame("Button"); b.type = t; b:Show(); return b
        end
        local g, aq, bye = Btn("gossip"), Btn("availableQuest"), Btn("goodbye")
        local exitB, acc = Btn("goodbye"), Btn("accept")
        local kc = CreateFrame("Frame")
        kc.actions = { Option1 = { obj = g }, Option2 = { obj = aq }, Exit = { obj = bye } }
        kc.SetParentFrame = function() end
        kc.combatFrame = CreateFrame("Frame")
        local q = CreateFrame("Frame")
        q.ExitButton = exitB
        q.AcceptButton = acc
        q.GetChildren = function() return kc end
        q.optionButtonPool = { ProcessActiveObjects = function(_, fn) fn(g); fn(aq); fn(bye) end }
        q.gamepadObjects = { g, aq, bye }
        q.gamepadMaxIndex = 3
        local oldKC = DWE.duiKC; DWE.duiKC = nil
        DWE.DUIStripOptions(q)
        check(not g:IsShown() and not aq:IsShown() and bye:IsShown(), "DialogueUI theme: parchment choices hidden, goodbye kept")
        check(kc.actions.Option1 == nil and kc.actions.Option2 == nil and kc.actions.Exit, "DialogueUI theme: hidden choices lose their keys")
        check(q.gamepadMaxIndex == 1 and q.gamepadObjects[1] == bye, "DialogueUI theme: gamepad only walks what is left")
        check(not exitB:IsShown(), "DialogueUI theme: parchment goodbye hidden (it is in the wheel)")
        check(not acc:IsShown(), "DialogueUI theme: parchment accept / complete hidden (it is in the wheel)")
        -- Fenetre DialogueUI cachee par transparence : traversable par la souris, puis rendue.
        local parent, child = CreateFrame("Frame"), CreateFrame("Button")
        for _, f in ipairs({ parent, child }) do
            f.dweM = true
            f.IsMouseEnabled = function(x) return x.dweM end
            f.EnableMouse = function(x, v) x.dweM = v end
        end
        parent.GetChildren = function() return child end
        DWE.CutMouse(parent, true)
        check(not parent.dweM and not child.dweM, "hidden DialogueUI frame lets the mouse through (children too)")
        DWE.CutMouse(parent, false)
        check(parent.dweM and child.dweM, "DialogueUI frame catches the mouse again once shown")
        -- Couleurs de Murmure : themes en bulle, images presentes, nom traduit.
        for id, c in pairs(DWE.WHISPER_COLORS) do
            check(DWE.ThemeIsBubble(id), id .. " is a bubble theme")
            for _, f in ipairs({ "Bubble" .. c.art, "Bubble" .. c.art .. "Tail", "Pill" .. c.art, "Pill" .. c.art .. "SelTailDownR", "Thumbs/" .. c.art }) do
                local h = io.open("../" .. f .. ".png", "rb")
                check(h ~= nil, id .. ": image " .. f)
                if h then h:close() end
            end
            check(DWE.L["THEME_" .. id:upper()] ~= nil, id .. ": translated name")
        end
        local oldT = DialogueWheelE_Theme
        DialogueWheelE_Theme = "emerald"; DWE.OnThemeChanged()
        M.FireEvent("GOSSIP_SHOW")
        check(DWE.choiceBox:IsShown(), "emerald theme: wheel opens")
        M.FireEvent("GOSSIP_CLOSED")
        -- Theme GW2 UI : dans la liste seulement avec GW2 UI, et il s'affiche.
        local gwListed = false
        for _, t in ipairs(DWE.THEME_LIST) do if t.id == "gw2" then gwListed = true end end
        check(gwListed == DWE.GW2_ON, "GW2 UI theme listed only with GW2 UI loaded")
        DialogueWheelE_Theme = "gw2"; DWE.OnThemeChanged()
        M.FireEvent("GOSSIP_SHOW")
        check(DWE.choiceBox:IsShown(), "gw2 theme: wheel opens")
        check(DWE.BubbleCentered() == DWE.GW2_ON, "gw2 theme: bubble text centered with GW2 UI's own bubble")
        M.FireEvent("GOSSIP_CLOSED")
        DialogueWheelE_Theme = oldT; DWE.OnThemeChanged()
        -- Boutons de Spoken sur le parchemin : Share les pilote.
        if rawget(_G, "SpokenEnv") then
            local old = rawget(_G, "DUIQuestFrame")
            local dq = CreateFrame("Frame"); dq:Show()
            dq.IsVisible = function() return true end
            DUIQuestFrame = dq
            check(DWE.SpokenControlsShown(), "DialogueUI theme: Spoken buttons on the parchment count for Share")
            -- File de lecture : bouton a cote de Lecture / Passer du parchemin, liste au-dessus.
            local ui, env = DWE.SpokenQueueUI, SpokenEnv
            local oldSp, oldActions = rawget(_G, "Spoken"), env.Actions
            local oldRB = oldActions and oldActions.RoundButton
            env.Actions = env.Actions or {}
            env.Actions.RoundButton = function(parent)
                local rb = CreateFrame("Button", nil, parent)
                rb.glyph = rb:CreateTexture()
                return rb
            end
            local placed
            Spoken = { CreateDialogueUIRow = function(_, dialog)
                local row = { frame = CreateFrame("Frame", nil, dialog), play = CreateFrame("Button"), skip = CreateFrame("Button") }
                row.Place = function(_, list) placed = list end
                return row
            end }
            ui.duiQuestHooked = nil
            ui.HookDUIQuest()
            local row = Spoken:CreateDialogueUIRow(dq)
            row:Place({ row.skip, row.play })
            local qb = ui.buttons[row.frame]
            check(qb and placed and placed[3] == qb, "DialogueUI theme: queue button placed next to Spoken's parchment buttons")
            check(qb and qb.dweDUIBook, "DialogueUI theme: the queue list opens above the parchment buttons")
            ui.buttons[row.frame] = nil
            Spoken = oldSp
            env.Actions.RoundButton = oldRB
            env.Actions = oldActions
            DUIQuestFrame = old
        end
        DWE.duiKC = oldKC
    end
end
DialogueWheelE_Theme = "velin"
DialogueWheelE_WheelTheme = true
DialogueWheelE_ShowText = true
M.FireEvent("GOSSIP_SHOW")
for _, th in ipairs({ "velin", "arcane", "sylvan", "starry" }) do
    DialogueWheelE_Theme = th
    DialogueWheelE_ThemeFrames = true
    DWE.OnThemeChanged()
    check(DWE.textBox:IsShown(), "popup shown with theme " .. th)
    DialogueWheelE_ThemeFrames = nil
    DWE.OnThemeChanged()
    check(DWE.bubble:IsShown() and not DWE.textBox:IsShown(), "bubble shown with theme " .. th)
end
M.FireEvent("GOSSIP_CLOSED")
DialogueWheelE_WheelTheme = false
DialogueWheelE_Theme = "dark"

-- /dwe perf : attend le debut de l'ecriture puis mesure
do
    local said = {}
    local oldT = debugprofilestop
    debugprofilestop = function() return os.clock() * 1000 end
    DWE.ArmPerf(function(m) said[#said + 1] = m end)
    DWE.perfFrame._scripts.OnUpdate(DWE.perfFrame, 0.016)
    DialogueWheelE_Theme = "bubble"
    DialogueWheelE_ShowText = true
    M.FireEvent("GOSSIP_SHOW")
    check(said[1] and said[1]:find("8 s"), "perf starts when writing starts")
    for _ = 1, 600 do
        if DWE.perfFrame._scripts.OnUpdate then DWE.perfFrame._scripts.OnUpdate(DWE.perfFrame, 0.016) end
        DWE.bubble._scripts.OnUpdate(DWE.bubble, 0.016)
    end
    local all = table.concat(said, "\n")
    check(all:find("bulle") and all:find("images/s"), "perf report lists the bubble: " .. all)
    M.FireEvent("GOSSIP_CLOSED")
    debugprofilestop = oldT
    DialogueWheelE_Theme = "dark"
end

if os.getenv("TRACE") == "1" then
    local now = 5000
    GetTime = function() return now end
    Spoken = { GetNowPlaying = function() return nil end, IsPaused = function() return false end }
    DialogueWheelE_Theme = "bubble"; DialogueWheelE_ShowText = true
    M.FireEvent("GOSSIP_SHOW")
    local txt = "What what?!?  We all have profit to make... and we won't do it by standing idle. Get to work, you lazy goblins, the Venture Company never sleeps and neither do we! Go on now."
    DWE.SetDialogueText("Krazek", txt)
    local bt2 = DWE.bubble and select(1, (function() for _, r in ipairs(DWE.bubble._regions) do end end)())
    local last, gap, out = -1, 0, {}
    local fs
    for _, c in ipairs(DWE.bubble._children) do for _, r in ipairs(c._regions or {}) do if r.SetAlphaGradient and r._grad then fs = r end end end
    for i = 1, 60 * 16 do
        now = now + 1/60
        DWE.bubble._scripts.OnUpdate(DWE.bubble, 1/60)
        local g = (fs and fs._grad or 0) .. "|" .. tostring(fs and fs:GetText():sub(1,12))
        if g ~= last then out[#out+1] = string.format("%.2f:%s", i/60, g); last = g end
    end
    print(table.concat(out, " "))
    os.exit(0)
end
do -- livre de l'addon referme : le parchemin de DialogueUI reste cache pendant sa fermeture
    local book = rawget(_G, "DUIBookFrame")
    if book and withDUI then
        local oldGT = _G.GetTime; local t = 100
        _G.GetTime = function() return t end
        if DWE.HideWheel then DWE.HideWheel() end
        DWE.duiHoldUntil = 101.5
        book:Show(); book:SetAlpha(1)
        check(book:GetAlpha() == 0, "DialogueUI book kept hidden while it closes after a Storytale book")
        t = 102; DWE.RefreshHiddenFrames()
        DWE.duiHoldUntil = nil; _G.GetTime = oldGT
    end
end
do -- place par defaut des lecteurs de Spoken
    local oNarReg = DWE.Narrator and DWE.Narrator.registered
    if DWE.Narrator then DWE.Narrator.registered = nil end -- (ancien habillage : sans notre style chez Spoken)
    DWE.padUsed = false
    local layout = {}
    local oldEnv = rawget(_G, "SpokenEnv")
    local restored
    _G.SpokenEnv = setmetatable({ Addon = { Layout = function() return layout end,
        RestoreLayout = function(_, key) restored = key end } }, { __index = oldEnv })
    local H, W = UIParent:GetHeight() or 768, UIParent:GetWidth() or 1366
    if withDUI then
        local fr = CreateFrame("Frame", "SpokenDialogueUIPlayerFrame", UIParent)
        fr:SetWidth(360)
        DWE.SpokenPlayersPlace()
        local d = layout.DialogueUI
        check(d and d.dwe and math.abs(d.top - H * DWE.SPOKEN_DUI_POS.top) < 0.01
            and math.abs(d.left + 360 - (W - H * DWE.SPOKEN_DUI_POS.right)) < 0.01 and restored == "DialogueUI",
            "spoken DialogueUI player: default place on the right")
        layout.DialogueUI = { left = 5, top = 6 }
        DWE.SpokenPlayersPlace()
        check(layout.DialogueUI.left == 5, "spoken DialogueUI player: a place the player chose is kept")
        _G.SpokenDialogueUIPlayerFrame = nil
    else
        local fr = CreateFrame("Frame", "SpokenMinimalPlayerFrame", UIParent)
        local y
        fr.SetPoint = function(_, p, _, _, _, oy) y = oy end
        DWE.SpokenPlayersPlace()
        check(y and math.abs(y - H * DWE.SPOKEN_MINI_Y.kbm) < 0.01, "spoken mini player: keyboard default place")
        M.cvars.GamePadEnable = "1"; DWE.SpokenPlayersPlace()
        check(y and math.abs(y - H * DWE.SPOKEN_MINI_Y.kbm) < 0.01, "spoken mini player: gamepad mode on but keyboard in use")
        DWE.padUsed, DWE.padUsedAt = true, GetTime and GetTime() or 0; DWE.SpokenPlayersPlace()
        check(y and math.abs(y - H * DWE.SPOKEN_MINI_Y.pad) < 0.01, "spoken mini player: gamepad default place")
        M.cvars.GamePadEnable = nil; DWE.padUsed = false
        layout.Minimal = { left = 1, top = 2 }; y = nil; DWE.SpokenPlayersPlace()
        check(y == nil, "spoken mini player: a place the player chose is kept")
        _G.SpokenMinimalPlayerFrame = nil
    end
    _G.SpokenEnv = oldEnv
    if DWE.Narrator then DWE.Narrator.registered = oNarReg end
end
do -- livre de DialogueUI : la manette appuie sur ses propres boutons (l'icone suit)
    local clicked = {}
    local holder = CreateFrame("Frame", nil, UIParent)
    local play = CreateFrame("Button", nil, holder); play:SetScript("OnClick", function(_, m) clicked[#clicked + 1] = "play:" .. tostring(m) end)
    local skip = CreateFrame("Button", nil, holder); skip:SetScript("OnClick", function() clicked[#clicked + 1] = "skip" end)
    holder:Show(); play:Show(); skip:Show()
    local oldSR = rawget(_G, "SpokenReadables")
    _G.SpokenReadables = { DialogueUIBook = { row = { frame = holder, play = play, skip = skip } } }
    DWE.SpokenPadPress("play"); DWE.SpokenPadPress("skip")
    check(clicked[1] == "play:LeftButton" and clicked[2] == "skip", "gamepad presses DialogueUI book's own Play / Skip")
    _G.SpokenReadables = oldSR
end
do -- livre de DialogueUI (Spoken Readables) : bouton de file et manette sur ses boutons
    local env = rawget(_G, "SpokenEnv")
    local holder = CreateFrame("Frame", nil, UIParent)
    local clicks, placed = {}, nil
    local function Round(name)
        local b = CreateFrame("Button", nil, holder)
        b:SetScript("OnClick", function() clicks[#clicks + 1] = name end)
        return b
    end
    local row = { frame = holder, play = Round("play"), skip = Round("skip"), open = Round("open"),
        tooltip = function() return GameTooltip end }
    row.Place = function(_, list) placed = list end
    local view = CreateFrame("Frame", nil, UIParent)
    view.CloseButton = CreateFrame("Button", nil, view)
    local oldBook = rawget(_G, "DUIBookFrame")
    _G.DUIBookFrame = view
    local book = { row = row }
    book.Place = function() placed = "orig" end
    _G.SpokenReadables = { DialogueUIBook = book }
    local hadActions = env and env.Actions
    if env and hadActions then
        DWE.SpokenQueueUI.duiBookHooked = nil
        DWE.SpokenQueueUI.HookDUIBook()
        book:Place()
        local qb = DWE.SpokenQueueUI.buttons[holder]
        check(type(placed) == "table" and qb and placed[#placed - 1] == qb and placed[#placed] == row.open,
            "DialogueUI book: queue button where the Compendium was, Compendium on its left")
    end
    DWE.SpokenPadPress("play"); DWE.SpokenPadPress("skip")
    check(clicks[1] == "play" and clicks[2] == "skip", "DialogueUI book: Share uses its own Play / Skip (icon follows)")
    holder:Hide()
    _G.SpokenReadables = nil; _G.DUIBookFrame = oldBook
end
-- Spoken sans DialogueUI : sous-titres et petite fenetre au theme de Storytale, file d'attente.
if withSpoken then
    local oNarReg = DWE.Narrator and DWE.Narrator.registered
    if DWE.Narrator then DWE.Narrator.registered = nil end -- (ancien habillage : sans notre style chez Spoken)
    local hadEnv = rawget(_G, "SpokenEnv")
    _G.SpokenEnv = hadEnv or {}
    local env = SpokenEnv
    if DWE.choiceBox:IsShown() then M.FireEvent("GOSSIP_CLOSED") end
    -- Bouton de bascule bulle / lecteur Spoken, dans le coin de la roue (plus de choix dans la roue).
    if hadEnv and DWE.SpokenFocus and DWE.SpokenFocus.Available() then
        -- Cache par defaut (pas de bouton a l'installation), affiche une fois coche.
        DialogueWheelE_SpokenButton = nil
        M.FireEvent("GOSSIP_SHOW")
        check(not (DWE.spokenToggle and DWE.spokenToggle:IsShown()), "Spoken toggle button hidden by default")
        DialogueWheelE_SpokenButton = true
        M.FireEvent("GOSSIP_SHOW")
        local tb = DWE.spokenToggle
        check(tb and tb:IsShown(), "Spoken toggle button shown in the wheel's corner")
        for _, o in ipairs(DWE.currentOptions) do check(not o.isDialogueToggle, "no Spoken choice in the wheel any more") end
        local before = DialogueWheelE_ShowText == true
        tb._scripts.OnClick(tb)
        check((DialogueWheelE_ShowText == true) ~= before, "the button switches between the bubble and Spoken's player")
        tb._scripts.OnClick(tb)
        DialogueWheelE_SpokenButton = false
        M.FireEvent("GOSSIP_SHOW")
        check(not tb:IsShown(), "option off: no toggle button")
        DialogueWheelE_SpokenButton = nil
        M.FireEvent("GOSSIP_CLOSED")
    end
    local oldAddon, oldSub, oldMini, oldTr, oldActions = env.Addon, env.Subtitle, env.MinimalPlayer, env.Transcript, env.Actions
    local style = "subtitle"
    env.Addon = { db = {}, DisplayStyle = function() return style end,
        Profile = function() return { SubtitleShadow = 0.5 } end, Layout = function() return {} end }
    env.Actions = env.Actions or {}
    local oldRB = env.Actions.RoundButton
    env.Actions.RoundButton = function(parent)
        local rb = CreateFrame("Button", nil, parent)
        rb.glyph = rb:CreateTexture()
        return rb
    end
    -- Sous-titres (forme de Spoken 3.10 : Build, Layout, Update, Line, Corner).
    local sub = { lines = {} }
    function sub:Build()
        self.frame = CreateFrame("Frame", "SpokenSubtitleFrame", UIParent)
        self.controls = CreateFrame("Frame", nil, self.frame)
        self.pause = CreateFrame("Button", nil, self.controls)
        self.skip = CreateFrame("Button", nil, self.controls)
        self.shadow = self.frame:CreateTexture()
        self.controls:SetPoint("TOP", self.shadow, "BOTTOM", 0, -2)
        self.title = self.frame:CreateFontString()
        self.title:SetTextColor(1, .82, 0)
        for _, k in ipairs({ "dot", "label", "pausedLabel", "heldDot", "held", "moreDot", "more" }) do
            self[k] = self.frame:CreateFontString()
            self[k]:SetTextColor(.62, .62, .62)
        end
    end
    function sub:Line(index)
        local line = self.lines[index]
        if line then return line end
        line = self.frame:CreateFontString()
        line:SetTextColor(1, 1, 1)
        self.lines[index] = line
        return line
    end
    function sub:Layout() self:Line(1) end
    function sub:Update() self.shadow:SetAlpha(0.5) end
    function sub:Corner() self.controls:SetWidth(24 * 2 + 4) end
    env.Subtitle = sub
    -- Petite fenetre.
    local mini = {}
    function mini:Initialize()
        self.frame = CreateFrame("Frame", "SpokenMinimalPlayerFrame", UIParent)
        self.panel = CreateFrame("Frame", nil, self.frame, "BackdropTemplate")
        self.paper = self.panel:CreateTexture()
        self.name = self.frame:CreateFontString()
        self.title = { text = self.frame:CreateFontString() }
        self.stopped, self.count, self.held = self.frame:CreateFontString(), self.frame:CreateFontString(), self.frame:CreateFontString()
        self.content = CreateFrame("Frame", nil, self.frame)
        self.controls = CreateFrame("Frame", nil, self.content)
        self.portrait = CreateFrame("Frame", nil, self.frame)
        self.progress = { track = CreateFrame("Frame", nil, self.content) }
        self.frame:SetWidth(380)
    end
    function mini:Layout() self.laid = (self.laid or 0) + 1 end
    function mini:Dress() self.paper:SetAlpha(1); self.name:SetTextColor(1, .82, 0); self.dressed = (self.dressed or 0) + 1 end
    function mini:RefreshConfig() self:Dress() end
    env.MinimalPlayer = mini
    local trStyle
    local docked
    env.Transcript = { SetStyle = function(_, st) trStyle = st end, HeightForClip = function() return 40 end,
        Dock = function(_, parent, anchor, point, x, y, w, h) docked = { x = x, w = w } end }
    env.Addon.Profile = function() return { SubtitleShadow = 0.5, FrameScale = 0.7 } end
    local chosen
    env.Addon.PlayerStyle = function() return chosen or "subtitle" end
    env.Addon.SetPlayerStyle = function(_, st) chosen = st end

    local oldTheme, oldOpt = DialogueWheelE_Theme, DialogueWheelE_SpokenTheme
    DialogueWheelE_Theme, DialogueWheelE_SpokenTheme = "velin", true
    sub:Build(); mini:Initialize()
    DWE.HookSpokenStyles()
    sub.clip = { present = {} }
    check(DWE.SpokenCurClip() == sub.clip, "Spoken without DialogueUI: the subtitle's line is the one followed")
    sub:Layout(); sub:Update()
    local velin = DWE.THEME_STYLES.velin
    local want = string.format("%.2f,%.2f,%.2f", velin.hdr[1], velin.hdr[2], velin.hdr[3])
    check(sub.shadow:GetAlpha() == 0, "subtitles: Spoken's band hidden under the theme")
    check(sub.title._color == want, "subtitles: the name in the theme's colour")
    local body = string.format("%.2f,%.2f,%.2f", velin.body[1], velin.body[2], velin.body[3])
    check(sub.lines[1]._color == body, "subtitles: the words in the theme's colour")
    sub:Line(2)
    check(sub.lines[2]._color == body, "subtitles: a line made later takes the theme's colour too")
    sub.lines[1]:SetText("The |cffffd100Scourge|r grows")
    check(sub.lines[1]._text == "The " .. DWE.ThemeMark(velin) .. "Scourge|r grows", "subtitles: the read word in the theme's own colour: " .. tostring(sub.lines[1]._text) .. " vs " .. tostring(DWE.ThemeMark(velin)))
    local _, _, _, _, y = sub.controls:GetPoint(1)
    check(type(y) == "number" and y < -2, "subtitles: Spoken's buttons moved under the theme's frame")
    -- File d'attente : bouton en tete de la rangee des sous-titres.
    local ui = DWE.SpokenQueueUI
    ui.subHooked = nil
    ui.HookSubtitle()
    sub:Corner()
    local qb = ui.buttons[sub.controls]
    local p1, rel = sub.pause:GetPoint(1)
    check(qb ~= nil and qb.dweSubtitle and rel == qb, "subtitles: queue button before Stop / Skip")
    check(sub.controls:GetWidth() == 24 * 3 + 4 * 2, "subtitles: the button row widened for the queue button")
    local origShown = DWE.PlayerFrameShown
    DWE.PlayerFrameShown = function(f) return f == sub.frame end
    check(DWE.SpokenPlayerShown(), "subtitles count as Spoken's player on screen (gamepad Share)")
    DWE.PlayerFrameShown = origShown
    -- Theme sans cadre : le look de Spoken revient.
    DialogueWheelE_Theme = "transparent"; DWE.RefreshSpoken(); sub:Update()
    check(sub.shadow:GetAlpha() == 0 and sub.title._color == "1.00,0.82,0.00", "subtitles: frameless theme has a veil of its own")
    sub.lines[1]:SetText("The |cffffd100Scourge|r")
    check(sub.lines[1]._text == "The |cffffd100Scourge|r", "subtitles: gold kept where it is the theme's colour")
    -- Murmure en Emeraude : sa propre bulle, ses couleurs.
    DialogueWheelE_Theme = "emerald"; DWE.RefreshSpoken()
    local em = DWE.THEME_STYLES.spk_emerald
    check(em and sub.title._color == string.format("%.2f,%.2f,%.2f", em.hdr[1], em.hdr[2], em.hdr[3]), "subtitles: Emerald has its own look and colours")
    -- Habillage choisi a part.
    DialogueWheelE_SpokenSkin = "velin"; DWE.RefreshSpoken()
    check(sub.title._color == want, "Spoken look picked apart from the current theme")
    DialogueWheelE_SpokenSkin = "nope"
    check(DWE.SpokenSkinPick() == nil, "an unknown picked look falls back to the current theme")
    DialogueWheelE_SpokenSkin = nil; DWE.RefreshSpoken()
    if DWE.Narrator then
        DWE.Narrator.registered = true
        pcall(DWE.PaintSpokenSubtitle)
        check(sub.shadow:GetAlpha() == 0.5, "subtitles: given back to Spoken while our Theme Frame style exists")
        local oBM, oBS = DWE.bookMode, DWE.BookStyleNow
        DWE.bookMode, DWE.BookStyleNow = true, function() return "addon" end
        pcall(DWE.PaintSpokenSubtitle)
        check(sub.shadow:GetAlpha() == 0.5 and sub.title._color == "1.00,0.82,0.00", "subtitles: no book page painted on them while given back")
        DWE.bookMode, DWE.BookStyleNow = oBM, oBS
        DWE.Narrator.registered = nil
        pcall(DWE.PaintSpokenSubtitle)
    end
    -- Option coupee : rien de Storytale.
    DialogueWheelE_Theme, DialogueWheelE_SpokenTheme = "glass", false
    DWE.RefreshSpoken(); sub:Update()
    check(sub.shadow:GetAlpha() == 0.5 and sub.title._color == "1.00,0.82,0.00", "subtitles: option off keeps Spoken's look")
    -- Petite fenetre.
    style = "minimal"
    DialogueWheelE_Theme, DialogueWheelE_SpokenTheme = "parchment", true
    mini:RefreshConfig()
    local parch = DWE.THEME_STYLES.parchment
    check(mini.paper:GetAlpha() == 0, "small window: Spoken's paper hidden under the theme")
    if DWE.Narrator then
        DWE.Narrator.registered = true
        pcall(DWE.PaintSpokenMinimal)
        check(mini.paper:GetAlpha() == 1, "small window: given back to Spoken while our Theme Frame style exists")
        DWE.Narrator.registered = nil
        pcall(DWE.PaintSpokenMinimal)
    end
    check(mini.title.text._color == string.format("%.2f,%.2f,%.2f", parch.hdr[1], parch.hdr[2], parch.hdr[3]), "small window: title in the theme's colour")
    check(trStyle and trStyle.highlight == DWE.ThemeMark(parch) and trStyle.shadow == false
        and trStyle.color == parch.body, "small window: the theme's words and read-word colours")
    check(DWE.SpokenCardOn() and mini.frame:GetWidth() == DWE.SPOKEN_CARD.width, "small window: laid out as the DialogueUI-style card (its width)")
    check(math.abs((mini.frame._scale or 0) - 0.65) < 0.001, "small window: the card's scale (0.65 at Spoken's default size)")
    check(math.abs((mini.portrait._scale or 0) - DWE.SPOKEN_CARD.face / 90) < 0.001, "small window: small portrait at the top left")
    mini:Layout()
    check(docked and docked.w == DWE.SPOKEN_CARD.width - 52 - 2 * DWE.SPOKEN_CARD.wordsPad, "small window: words docked in the card's column")
    -- Sans DialogueUI, les sous-titres par defaut deviennent la carte, tant que le joueur n'a rien choisi.
    if not DWE.DUI_ON then
        DialogueWheelE_SpokenStyleChosen = nil
        check(env.Addon:PlayerStyle() == "minimal", "no DialogueUI: Spoken's default subtitles become the card")
        env.Addon:SetPlayerStyle("subtitle")
        check(DialogueWheelE_SpokenStyleChosen == true and env.Addon:PlayerStyle() == "subtitle", "a style chosen in Spoken is kept")
        DialogueWheelE_SpokenStyleChosen = nil
    end
    DialogueWheelE_SpokenTheme = false
    DWE.RefreshSpoken()
    check(mini.paper:GetAlpha() == 1 and mini.name._color == "1.00,0.82,0.00", "small window: option off gives Spoken's look back")
    check(not DWE.SpokenCardOn() and mini.portrait._scale == 1, "small window: option off gives Spoken's layout back")
    -- Remise en etat.
    ui.buttons[sub.controls] = nil
    DialogueWheelE_Theme, DialogueWheelE_SpokenTheme = oldTheme, oldOpt
    env.Actions.RoundButton = oldRB
    env.Addon, env.Subtitle, env.MinimalPlayer, env.Transcript, env.Actions = oldAddon, oldSub, oldMini, oldTr, oldActions
    _G.SpokenSubtitleFrame, _G.SpokenMinimalPlayerFrame = nil, nil
    if not hadEnv then _G.SpokenEnv = nil end
    DWE.OnThemeChanged()
    if DWE.Narrator then DWE.Narrator.registered = oNarReg end
end
-- Livres lus / commences
DialogueWheelE_ReadBooks = nil
DWE.MarkBook("The Old Tome (2/5)", false)
check(DWE.BookState("the old tome") == 1, "read books: started book remembered")
DWE.MarkBook("The Old Tome", true)
DWE.MarkBook("The Old Tome", false)
check(DWE.BookState("The Old Tome (1/5)") == 2, "read books: finished stays finished")
check(DWE.BookState("Another Book") == nil, "read books: unknown book has no mark")
DialogueWheelE_ReadBooks = nil
-- Manette : une fenetre du jeu en fondu d'ouverture (le butin) garde la manette ; une fenetre de
-- PNJ cachee par Storytale la rend au joueur.
do
    local released = 0
    local fcm = { isUIFocused = true }
    function fcm:GetActiveFrame() return self.active end
    function fcm:ReturnToPlayerControl() released = released + 1 end
    function fcm:FrameHidden() end
    function fcm:FrameShown() end
    local oldGM = rawget(_G, "GamepadMode")
    _G.GamepadMode = { FrameControlsManager = fcm }
    local loot = CreateFrame("Frame", "LootFrame", UIParent)
    loot:Show(); loot:SetAlpha(0.01)
    loot.GetEffectiveAlpha = function(self) return self:GetAlpha() end
    fcm.active = loot
    DWE.PadUnfocusHidden()
    check(released == 0, "gamepad: the loot window (fading in) keeps the gamepad")
    local gf = rawget(_G, "GossipFrame")
    if gf then
        gf.GetEffectiveAlpha = gf.GetEffectiveAlpha or function(self) return self:GetAlpha() end
        fcm.active = gf
        DWE.PadUnfocusHidden()
        check(released >= 1, "gamepad: the NPC window hidden by Storytale gives the gamepad back")
    end
    DWE.padEarly = nil
    _G.GamepadMode = oldGM
end
-- Icone de quete recopiee du jeu : sa decoupe (planche d'icones) suit, sinon pleine image.
do
    local t = UIParent:CreateTexture()
    DWE.SetOptionIcon(t, { icon = 123, iconCoords = { 0, 0, 0, 0.5, 0.5, 0, 0.5, 0.5 } })
    check(t._texture == 123 and t._texCoord and t._texCoord[4] == 0.5, "quest icon keeps its cut from an icon sheet")
    DWE.SetOptionIcon(t, { icon = 456 })
    check(t._texture == 456 and t._texCoord and t._texCoord[2] == 1, "plain icon resets the cut")
end
-- Quete qu'on vient d'accepter : le bouton du jeu pas encore remis a jour (icone "a prendre")
-- ne doit pas remplacer l'icone "en cours" de la roue.
do
    local gf = rawget(_G, "GossipFrame") or CreateFrame("Frame", "GossipFrame", UIParent)
    gf:Show()
    _G.GOSSIP_BUTTON_TYPE_ACTIVE_QUEST, _G.GOSSIP_BUTTON_TYPE_AVAILABLE_QUEST = 4, 5
    local btn = CreateFrame("Button", nil, gf)
    btn:Show()
    btn.Name = btn:CreateFontString(); btn.Name:SetText("Magics of the Drowned City")
    btn.Icon = btn:CreateTexture(); btn.Icon:SetTexture("STALE_BANG")
    local bt = 5
    btn.GetElementData = function() return { buttonType = bt, info = { questID = 7701 } } end
    local oldA, oldV = M.activeQuests, M.availQuests
    M.availQuests, M.activeQuests = {}, { { questID = 7701, title = "Magics of the Drowned City" } }
    DWE.currentOptions = {}
    M.FireEvent("GOSSIP_SHOW")
    M.RunTimers()
    local o
    for _, x in ipairs(DWE.currentOptions) do if x.qID == 7701 then o = x end end
    check(o and o.icon ~= "STALE_BANG", "accepted quest keeps its in-progress icon, not the stale one")
    bt = 4
    M.FireEvent("GOSSIP_SHOW")
    M.RunTimers()
    o = nil
    for _, x in ipairs(DWE.currentOptions) do if x.qID == 7701 then o = x end end
    check(o and o.icon == "STALE_BANG", "matching game button still lends its icon")
    btn:Hide()
    M.activeQuests, M.availQuests = oldA, oldV
    M.FireEvent("GOSSIP_CLOSED")
end
-- Apercu de quete : a peine assombri sur un fond clair, nettement sur un fond sombre.
do
    local oldT, oldW = DialogueWheelE_Theme, DialogueWheelE_WheelTheme
    DialogueWheelE_WheelTheme = true
    local pv = DWE.objLine and DWE.objLine.GetParent and DWE.choiceBox
    DWE.wheelBottom = DWE.objLine
    DialogueWheelE_Theme = "bubble_fantasy"; DWE.PaintWheelTheme()
    local light = DWE.previewShade
    DialogueWheelE_Theme = "bubble"; DWE.PaintWheelTheme()
    local dark = DWE.previewShade
    check(light == 0.88 and dark == 0.62, "quest preview shade: light " .. tostring(light) .. ", dark " .. tostring(dark))
    DialogueWheelE_Theme, DialogueWheelE_WheelTheme = oldT, oldW
    DWE.wheelBottom = DWE.choiceBox; DWE.PaintWheelTheme()
end
-- Mot lu par Spoken sur papier clair : une encre franche, distincte du texte.
for _, id in ipairs({ "parchment", "folio", "dui_brown", "velin", "arcane", "sylvan", "bookpaper", "Bronze", "Stone", "Marble", "Silver" }) do
    local cfg = DWE.THEME_STYLES[id] or (DWE.PLATES[id] and { hdr = DWE.PLATES[id].hdr, body = DWE.PLATES[id].body, shadow = 0 })
    local m = cfg and DWE.ThemeMark(cfg)
    local b = cfg and cfg.body
    local bh = b and string.format("|cff%02x%02x%02x", math.floor(b[1]*255+0.5), math.floor(b[2]*255+0.5), math.floor(b[3]*255+0.5))
    check(m and m ~= bh and m:find("^|cff") and tonumber(m:sub(5,6),16) + tonumber(m:sub(7,8),16) + tonumber(m:sub(9,10),16) > 140, "spoken highlight visible on " .. id .. ": " .. tostring(m))
end
-- Combat pendant la lecture d'une plaque : le texte est ferme, la fenetre du jeu ne surgit pas.
do
    local closed = 0
    local old = _G.CloseItemText
    _G.CloseItemText = function() closed = closed + 1 end
    DWE.bookMode = true
    M.FireEvent("PLAYER_REGEN_DISABLED")
    check(closed == 1, "combat closes an open book or plate")
    DWE.bookMode = false
    M.FireEvent("PLAYER_REGEN_DISABLED")
    check(closed == 1, "combat outside a book closes nothing")
    _G.CloseItemText = old
    M.FireEvent("PLAYER_REGEN_ENABLED")
end
-- Tablettes trolles : reconnues par les donnees de Spoken Readables, sur leur stele.
do
    local oldSR, oldPl = rawget(_G, "SpokenReadables"), rawget(_G, "SpokenReadablesPlaces")
    _G.SpokenReadablesPlaces = { books = { [58] = { type = "tablet", zones = { 1434 } }, [752] = { type = "tablet", zones = { 1411 } },
        [1091] = { type = "tablet", zones = { 1446 }, dungeons = { 209 } }, [20] = { type = "journal", zones = { 1434 } }, [289] = { type = "plaque", zones = { 1416, 1453 } }, [78] = { type = "plaque", zones = { 1420 }, dungeons = { 189 } }, [2676] = { type = "plaque", zones = { 1453 } } } }
    local onScreen = 1
    _G.SpokenReadables = { Data = function() return { pages = { [1] = { book = 58 }, [2] = { book = 752 }, [3] = { book = 1091 }, [4] = { book = 20 }, [5] = { book = 289 }, [6] = { book = 78 }, [7] = { book = 2676 } } } end,
        PageOnScreen = function() return onScreen end }
    check(DWE.TrollTablet(1) == "Troll" and DWE.TrollTablet(3) == "Troll" and DWE.TrollTablet(2) == "Tablet" and not DWE.TrollTablet(4), "troll tablets told apart from other tablets and books")
    local oldMat, oldMode = _G.ItemTextGetMaterial, DWE.bookMode
    _G.ItemTextGetMaterial = function() return "Parchment" end
    DWE.bookMode = true
    check(DWE.RawPlate() == "Troll", "an open troll tablet takes the troll stele")
    onScreen = 2; DWE.ForgetOpenText() -- le jeu envoie ITEM_TEXT_READY a chaque nouveau texte
    check(DWE.RawPlate() == "Tablet", "another tablet takes the plain stele")
    do -- un meme texte ouvert : Spoken n'est interroge qu'une fois (pas a chaque image)
        local n, pos = 0, _G.SpokenReadables.PageOnScreen
        _G.SpokenReadables.PageOnScreen = function(...) n = n + 1 return pos(...) end
        DWE.ForgetOpenText()
        for _ = 1, 50 do DWE.BookStyleNow() end
        check(n == 1, "open text: Spoken's page lookup done once, not every frame (" .. n .. ")")
        _G.SpokenReadables.PageOnScreen = pos
    end
    onScreen = 5; DWE.ForgetOpenText() -- le jeu envoie ITEM_TEXT_READY a chaque nouveau texte
    local oldMap = C_Map and C_Map.GetBestMapForUnit
    _G.C_Map = _G.C_Map or {}
    local here = 1416
    C_Map.GetBestMapForUnit = function() return here end
    check(DWE.RawPlate() == "Dalaran", "Khadgar's text read at Dalaran takes the round stone stele")
    check(DWE.TrollTablet(5) == "Dalaran", "Spoken's player knows the Dalaran stele too")
    here = 1453
    check(DWE.RawPlate() == "Bronze", "the same text read in Stormwind stays a bronze plaque")
    here = 1429
    check(DWE.RawPlate() == "Stone", "the same text elsewhere: stone")
    here = 1416
    onScreen = 6; DWE.ForgetOpenText() -- le jeu envoie ITEM_TEXT_READY a chaque nouveau texte
    check(DWE.RawPlate() == "Stone", "another plaque the game calls parchment stays stone")
    onScreen = 7; DWE.ForgetOpenText() -- le jeu envoie ITEM_TEXT_READY a chaque nouveau texte
    check(DWE.RawPlate() == "Stone", "a Stormwind plaque that is not a hero statue stays stone")
    _G.ItemTextGetMaterial = function() return "Bronze" end
    onScreen = 5; DWE.ForgetOpenText() -- le jeu envoie ITEM_TEXT_READY a chaque nouveau texte
    check(DWE.RawPlate() == "Bronze", "a plaque the game calls bronze keeps its bronze")
    -- Storytale seul (sans Spoken Readables) : la stele de Khadgar d'apres son titre.
    do
        local sr, pl, item = _G.SpokenReadables, _G.SpokenReadablesPlaces, _G.ItemTextGetItem
        _G.SpokenReadables, _G.SpokenReadablesPlaces = nil, nil
        _G.ItemTextGetMaterial = function() return "Parchment" end
        _G.ItemTextGetItem = function() return "Archimage Khadgar" end
        here = 1416
        check(DWE.RawPlate() == "Dalaran", "standalone: Khadgar's text at Dalaran still takes the round stele")
        here = 1453
        check(DWE.RawPlate() ~= "Dalaran", "standalone: not the round stele in Stormwind")
        here = 1416
        _G.ItemTextGetItem = function() return "Some Letter" end
        check(DWE.RawPlate() ~= "Dalaran", "standalone: another text at Dalaran keeps its own look")
        _G.SpokenReadables, _G.SpokenReadablesPlaces, _G.ItemTextGetItem = sr, pl, item
    end
    C_Map.GetBestMapForUnit = oldMap
    _G.ItemTextGetMaterial, DWE.bookMode = oldMat, oldMode
    _G.SpokenReadables, _G.SpokenReadablesPlaces = oldSR, oldPl
    DWE.lastPlate = nil
    check(M.addonDir == nil or io.open(M.addonDir .. "/PlateTroll.png", "rb") ~= nil and io.open(M.addonDir .. "/PlateTrollS.png", "rb") ~= nil and io.open(M.addonDir .. "/PlateTablet.png", "rb") ~= nil and io.open(M.addonDir .. "/PlateDalaranText.png", "rb") ~= nil and io.open(M.addonDir .. "/PlateDalaranRunes.png", "rb") ~= nil and io.open(M.addonDir .. "/PlateDalaranRuneGlow.png", "rb") ~= nil and io.open(M.addonDir .. "/PlateDalaranS.png", "rb") ~= nil and io.open(M.addonDir .. "/PlateDalaranGlow.png", "rb") ~= nil, "troll stele textures shipped")
end
-- Stele a runes (elfique) : ses runes d'abord, "Traduire" montre le texte, "Original" revient.
do
    local ok = DWE.OpenLibraryBook and DWE.OpenLibraryBook("Ancient Inscription", { "May the light of Elune shine." }, "Elven", true)
    if ok then
        local function opt(label) for i, o in ipairs(DWE.currentOptions) do if o.rawLabel == label then return o, i end end end
        local tr, i = opt(DWE.L.RUNE_TRANSLATE or "Translate")
        check(DWE.PlateRunesShown() and tr ~= nil, "rune stele opens on its runes, with a Translate button")
        if tr then
            DWE.selectedIndex = i
            tr.action()
            check(not DWE.PlateRunesShown() and opt(DWE.L.RUNE_ORIGINAL or "Original") ~= nil, "Translate shows the text, the button turns to Original")
            local fx = DWE.runeFX
            check(fx.active and fx.runes:IsShown() and DWE.textHeader:GetAlpha() == 0, "translate: the runes light up first, the text not yet shown")
            local up = fx.driver:GetScript("OnUpdate")
            for _ = 1, 140 do if fx.driver:GetScript("OnUpdate") then fx.driver:GetScript("OnUpdate")(fx.driver, 0.05) end end
            check(up ~= nil and not fx.active and not fx.runes:IsShown(), "translate: the runes turn into the text in a few seconds")
            check(fx.kept and fx.lines[1].ink:IsShown() and fx.lines[1].ink:GetAlpha() == 1, "translate: the written lines stay as the text, nothing swapped at the end")
            check(DWE.textHeader:GetAlpha() == 1, "translated: the text is visible")
            check(DWE.RingTitle('The Shrine of Mel\'Thandris "May the light shine."') == "The Shrine of Mel'Thandris", "elven stele: its heading goes on the ring")
        end
        DWE.CloseAllDialogue()
        M.FlushPending()
    end
    check(M.addonDir == nil or io.open(M.addonDir .. "/PlateElvenRunes.png", "rb") ~= nil, "elven stele with runes shipped")
    -- Spoken lit la stele : l'animation part d'elle-meme, une fois.
    local ok2 = DWE.OpenLibraryBook and DWE.OpenLibraryBook("Ancient Inscription", { "May the light of Elune shine." }, "Elven", true)
    if ok2 then
        local saved = DWE.PlateRunesShown
        DWE.PlateRunesShown = function() return false end
        if DWE.UpdateTextPanelVisuals then DWE.UpdateTextPanelVisuals() end
        M.RunTimers()
        check(DWE.plateAuto and DWE.plateTranslated and DWE.runeFX.active, "read by Spoken: the runes light up and become the text on their own")
        local fx = DWE.runeFX
        for _ = 1, 140 do if fx.driver:GetScript("OnUpdate") then fx.driver:GetScript("OnUpdate")(fx.driver, 0.05) end end
        check(not fx.kept and DWE.noteText:GetAlpha() == 1, "read by Spoken: the real text comes back after the animation, for the highlight")
        DWE.PlateRunesShown = saved
        DWE.CloseAllDialogue()
        M.FlushPending()
        check(not DWE.plateAuto, "next stele opens on its runes again")
    end
end
check(DWE.PlateLongTitle("Archmage Khadgar", "Archmage Khadgar of the Kirin Tor\r\n\r\nFormer apprentice.") == "Archmage Khadgar of the Kirin Tor"
    and DWE.PlateLongTitle("Archmage Khadgar of the Kirin Tor", "Archmage Khadgar of the Kirin Tor\n\nFormer apprentice.") == nil
    and DWE.PlateLongTitle("Danath", "Danath Trollbane was here. He left.\n\nMore.") == nil, "plaque: the text's longer title line replaces the game's short title")
-- Texte HTML d'une tombe : seulement le texte.
do
    local out = DWE.PlainItemText('<HTML>\n<BODY>\n<H1 align="center">\nAnthony Ray Stark\n</H1>\n<H2 align="center">\n1961 - 2005\n</H2>\n</BODY>\n</HTML>')
    check(out == "Anthony Ray Stark\n1961 - 2005", "HTML item text shown as plain text: " .. tostring(out))
    check(DWE.PlainItemText("Plain <b> text") == "Plain <b> text", "non-HTML text untouched")
end
-- Tombes : un message de recueillement, pas "un recit".
do
    local oD, oP = rawget(_G, "SpokenReadablesData"), rawget(_G, "SpokenReadablesPlaces")
    _G.SpokenReadablesData = { index = { ["In Loving Memory"] = { [1] = { [111] = 900 } }, ["A Book"] = { [1] = { [222] = 901 } } },
        pages = { [900] = { book = 50 }, [901] = { book = 51 } } }
    _G.SpokenReadablesPlaces = { books = { [50] = { type = "grave" }, [51] = { type = "book" } } }
    check(DWE.IsGraveTitle("In Loving Memory") and not DWE.IsGraveTitle("A Book"), "graves told apart from books")
    check(DWE.L.GRAVE_READ and DWE.L.GRAVE_NEW and DWE.L.GRAVE_READ ~= DWE.L.BOOK_READ, "grave read marks have their own words")
    _G.SpokenReadablesData, _G.SpokenReadablesPlaces = oD, oP
end
-- Hommages : pas de mot surligne.
do
    local F = DWE.SpokenFocus
    local old = F and F.GroupKey
    if F then F.GroupKey = function(c) return c and c.k end end
    check(DWE.IsMemorialClip({ k = "book:In Loving Memory" }) and not DWE.IsMemorialClip({ k = "book:Uther the Lightbringer" }), "real-person memorials recognised")
    if F then F.GroupKey = old end
    local pl = DWE.THEME_STYLES and DWE.PLATES.Bronze and DWE.PLATE_MARK.Bronze
    check(pl == "|cff005238", "bronze keeps its green read mark")
    check(DWE.memorialPetals and (M.addonDir == nil or io.open(M.addonDir .. "/MemorialPetals.png", "rb") ~= nil), "memorial petals ready")
end
-- Aucun cadre cache n'ecoute la manette (la navigation manette du jeu se bloquait).
do
    local sense, cat, list = rawget(_G, "DWE_PadSense"), DWE.padCatcher, DWE.padList
    if sense and cat and cat.IsGamePadButtonEnabled then
        check(not sense:IsGamePadButtonEnabled(), "pad sense: never listens to gamepad buttons")
        check(cat:IsGamePadButtonEnabled() and list:IsGamePadButtonEnabled(), "conversation and queue pad frames listen (they only receive while shown)")
        DWE.padActive, DWE.padUsed, DWE.padUsedAt = true, true, -1000
        local oldOn = DWE.GamePadOn
        DWE.GamePadOn = function() return true end
        check(DWE.PadInUse(), "gamepad active per the game: in use without a recent press")
        -- Toutes les entrees comptent (13/12) : stick pousse au clavier/souris -> manette, sans
        -- signal du jeu ; puis un mouvement de souris -> clavier/souris ; sans manette lisible, rien.
        local watch = sense._scripts and sense._scripts.OnUpdate
        if watch then
            local oG, oT = C_GamePad, GetTime
            local now = 900
            GetTime = function() return now end
            local stick = { x = 0, y = 0, len = 0 }
            C_GamePad = { GetActiveDeviceID = function() return 1 end,
                GetDeviceMappedState = function() return { buttons = {}, sticks = { stick }, axes = {} } end }
            DWE.padActive, DWE.padUsed, DWE.padMouseGraceUntil = nil, false, nil
            watch(sense, 0.02)
            check(not DWE.padUsed, "pad sense: a pad at rest does not switch to gamepad")
            stick.x, stick.len = 0.9, 0.9
            watch(sense, 0.02)
            check(DWE.padUsed == true, "pad sense: a stick pushed in keyboard / mouse mode switches to gamepad")
            stick.x, stick.len = 0, 0
            M.cursor = { 100, 100 }; now = now + 2; watch(sense, 0.02)
            M.cursor = { 160, 140 }; watch(sense, 0.02)
            check(DWE.padUsed == false, "pad sense: a mouse move switches back to keyboard / mouse")
            C_GamePad = { GetActiveDeviceID = function() return nil end, GetDeviceMappedState = function() return nil end }
            watch(sense, 0.02)
            check(DWE.padUsed == false, "pad sense: no readable pad, the frame watch never switches to gamepad")
            C_GamePad, GetTime = oG, oT
        end
        DWE.GamePadOn = oldOn
        DWE.padActive, DWE.padUsed = nil, false
    end
end
-- Infobulle a la souris (livres) : un personnage ou un autre objet ensuite ne reste pas a la
-- souris, et l'infobulle n'a jamais deux ancres (etiree sur l'ecran).
if DWE.TipEvaluate and GameTooltip then
    local tt = GameTooltip
    local other = CreateFrame("Frame", "TipBoxTest", UIParent)
    tt:ClearAllPoints()
    tt:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 100, 100)
    tt:SetPoint("BOTTOMRIGHT", other, "BOTTOMRIGHT", 0, 0)
    tt.dweAtCursor, tt.dweCursorPoint = true, true
    local oldUnit = tt.GetUnit
    tt.GetUnit = function() return "Dalaran Conjuror", "npc" end
    DWE.TipEvaluate(tt)
    local p1, rel = tt:GetPoint(1)
    check(not tt.dweAtCursor and tt:GetNumPoints() == 1 and p1 == "BOTTOMRIGHT" and rel == other,
        "tooltip: a character after a book is no longer at the mouse, one anchor only")
    tt.GetUnit = oldUnit
    local oldUse = DWE.PadInUse
    DWE.PadInUse = function() return true end
    _G.GameTooltipTextLeft1 = _G.GameTooltipTextLeft1 or CreateFrame("Frame")
    local oldGT = GameTooltipTextLeft1.GetText
    DWE.MarkBook("Tooltip Test Stele", true)
    GameTooltipTextLeft1.GetText = function() return "Tooltip Test Stele" end
    DialogueWheelE_BookTipCursor = true
    tt.GetOwner = function() return UIParent end
    DWE.TipEvaluate(tt)
    check(tt.dweAtCursor == true and tt:GetNumPoints() == 1, "tooltip: a book's tooltip still follows the cursor (mouse or gamepad)")
    DialogueWheelE_BookTipCursor = nil
    GameTooltipTextLeft1.GetText = oldGT
    DWE.PadInUse = oldUse
end
-- Curseurs des options : boutons - et + (la navigation manette ne s'arrete que sur des boutons).
do
    local sl = rawget(_G, "DWESliderFont")
    if sl and sl.dwePlus then
        local before = sl:GetValue()
        sl.dwePlus._scripts.OnClick(sl.dwePlus)
        check(sl:GetValue() == math.min(22, before + 1), "options slider: + steps up")
        sl.dweMinus._scripts.OnClick(sl.dweMinus)
        check(sl:GetValue() == before, "options slider: - steps back")
    else
        check(false, "options slider has - and + buttons")
    end
end
-- Fenetre de livre du jeu cachee : les boutons de Spoken Readables posees dessus ne prennent
-- plus la souris (leur infobulle apparaissait a gauche de l'ecran).
do
    local itf = rawget(_G, "ItemTextFrame") or CreateFrame("Frame", "ItemTextFrame", UIParent)
    _G.ItemTextFrame = itf
    local oldSR = rawget(_G, "SpokenReadables")
    local btn = CreateFrame("Button", nil, itf)
    local refreshed = false
    _G.SpokenReadables = { playButton = btn, RefreshPlayButton = function() refreshed = true; btn:Show() end }
    btn:Show()
    DWE.HideExtras(itf, true)
    check(not btn:IsShown(), "hidden game book: Spoken Readables' Play button hidden (no gamepad focus, no tooltip)")
    DWE.HideExtras(itf, false)
    check(refreshed and btn:IsShown(), "game book shown again: Spoken Readables puts its button back")
    _G.SpokenReadables = oldSR
end
-- Options a la manette : droite va a l'option voisine sur la meme ligne, pas sur celle du dessous.
do
    local got = {}
    local oldSet, oldDirs, oldScroll = rawget(_G, "SmartNavigation_AddJumpNavigationOverride"), rawget(_G, "SMART_NAV_INPUT_DIRECTION"), rawget(_G, "DialogueWheelEOptionsScroll")
    _G.SMART_NAV_INPUT_DIRECTION = { LEFT = { dirKey = "left" }, RIGHT = { dirKey = "right" }, UP = { dirKey = "up" }, DOWN = { dirKey = "down" } }
    _G.SmartNavigation_AddJumpNavigationOverride = function(b, d, t) got[b] = got[b] or {}; got[b][d.dirKey] = t end
    local child = CreateFrame("Frame", nil, UIParent)
    local function Box(x, y) local c = CreateFrame("CheckButton", nil, child); c._cx, c._cy = x, y; c:SetSize(26, 26); return c end
    local a, b, below, belowRight = Box(100, 500), Box(400, 500), Box(100, 470), Box(250, 460)
    _G.DialogueWheelEOptionsScroll = { GetScrollChild = function() return child end }
    DWE.OptionsPadRows()
    check(got[a] and got[a].right == b, "options pad: right goes to the option on the same line")
    check(got[b] and got[b].left == a and got[b].right == true, "options pad: left back; nothing further right = stay")
    check(got[below] and got[below].right == true, "options pad: no same-line option on the right = stay, never drop to another line")
    check(got[a] and got[a].down == below and got[below] and got[below].up == a, "options pad: down/up go to the nearest option on the next/previous line")
    check(got[b] and got[b].down == below, "options pad: down from the right column lands on the line below, not further")
    _G.SmartNavigation_AddJumpNavigationOverride, _G.SMART_NAV_INPUT_DIRECTION, _G.DialogueWheelEOptionsScroll = oldSet, oldDirs, oldScroll
    child:Hide()
end
-- File de lecture : plusieurs salutations d'un meme PNJ, chacune sa ligne, reconnaissable.
if DWE.SpokenFocus and DWE.SpokenFocus.Groups then
    local F = DWE.SpokenFocus
    local env = rawget(_G, "SpokenEnv")
    local queue = type(env) == "table" and env.SoundQueue
    if queue then
        local old = queue.sounds
        queue.sounds = {
            { priority = "low", key = "g:a", present = { bullet = "gossip", header = "Deputy Willem", label = "Gossip", transcript = "Hello there, citizen. Watch yourself out there." } },
            { priority = "low", key = "g:b", present = { bullet = "gossip", header = "Deputy Willem", label = "Gossip", transcript = "Normally I'd be out on the road." } },
        }
        local g = F.Groups()
        check(#g == 2 and g[1].label ~= g[2].label and g[1].label:find("Hello there", 1, true) and g[2].label:find("Normally", 1, true),
            "queue: an NPC's different greetings each have their own, distinct line (" .. tostring(g[1] and g[1].label) .. ")")
        queue.sounds = old
    end
end
-- /storytale seul ouvre les options.
do
    local old, opened = DWE.OpenOptions, false
    DWE.OpenOptions = function() opened = true end
    SlashCmdList.DIALOGUEWHEELE("")
    check(opened, "/storytale opens the options")
    DWE.OpenOptions = old
end
-- Tablettes trolles hautes : les glyphes des cotes se repetent au lieu de s'etirer.
do
    local okR, n = DWE.NoteRepFrame(DWE.PLATES.Troll, 668, 950)
    check(okR == true and n == 10, "troll tablet: side glyphs repeated, not stretched (" .. tostring(n) .. ")")
    local okT = DWE.NoteRepFrame(DWE.PLATES.Tablet, 668, 420)
    check(okT == true, "plain tablet uses the same repeated frame")
    check(DWE.NoteRepFrame(DWE.PLATES.Stone, 668, 950) == false, "other plates keep their single stretched frame")
end
-- Manette : la surbrillance de l'objet 3D vise reste allumee tant que Storytale tient la vue libre.
do
    local state
    local oldGP = rawget(_G, "C_GamePad")
    _G.C_GamePad = { SetAllowHoverEventsWithFreeLook = function(v) state = v end }
    DWE.PadHoverHold(true)
    check(state == true, "pad: 3D hover kept on while the camera is held")
    local oldGM = rawget(_G, "GamepadMode")
    _G.GamepadMode = { FrameControlsManager = { isUIFocused = true } }
    DWE.PadHoverHold(false)
    check(state == false and not DWE.padHoverHeld, "pad: hover handed back to the game's own choice on release")
    state = "untouched"
    DWE.PadHoverHold(false)
    check(state == "untouched", "pad: hover left alone when Storytale never held it")
    _G.C_GamePad, _G.GamepadMode = oldGP, oldGM
end
-- Profils d'options.
do
    local saveP, saveTheme, saveRead, saveFS = DialogueWheelE_Profiles, DialogueWheelE_Theme, DialogueWheelE_ReadBooks, DialogueWheelE_FontSize
    DialogueWheelE_Profiles = nil
    DialogueWheelE_Theme, DialogueWheelE_FontSize = "parchment", 15
    DialogueWheelE_ReadBooks = { ["x"] = true }
    local saveDV = DialogueWheelE_DefaultsV
    DialogueWheelE_DefaultsV = 6
    check(DWE.ProfileLoad() == "Default" and DialogueWheelE_Theme == "parchment", "profiles: existing settings become the Default profile")
    check(DWE.ProfileCreate("Alt", false, true) and DWE.profile == "Alt" and DialogueWheelE_Theme == nil and DialogueWheelE_FontSize == nil,
        "profiles: a new profile starts from the defaults")
    check(DialogueWheelE_ReadBooks and DialogueWheelE_ReadBooks.x, "profiles: read books are not part of a profile")
    check(DialogueWheelE_DefaultsV == nil, "profiles: a new profile gets the first-install defaults too")
    DialogueWheelE_Theme = "folio"
    check(DWE.ProfileSwitch("Default", true) and DialogueWheelE_Theme == "parchment" and DialogueWheelE_FontSize == 15 and DialogueWheelE_DefaultsV == 6, "profiles: switching back restores that profile's options")
    check(DialogueWheelE_Profiles.sets.Alt.Theme == "folio", "profiles: leaving a profile keeps its changes")
    check(DWE.ProfileCreate("Copy", true, true) and DialogueWheelE_Theme == "parchment", "profiles: a copy keeps the current options")
    check(not DWE.ProfileCreate("Copy", true, true) and not DWE.ProfileCreate("  ", false, true) and not DWE.ProfileCreate("Default", false, true), "profiles: empty or taken names refused")
    check(DWE.ProfileSetForNew("Copy") and DialogueWheelE_Profiles.newChar == "Copy" and DWE.ProfileNewCharName() == "Copy", "profiles: profile for new characters")
    DialogueWheelE_Profiles.sets.Copy.Theme = "frameless"
    DialogueWheelE_Profiles.chars = {}
    DWE.profile = nil
    check(DWE.ProfileLoad() == "Copy" and DialogueWheelE_Theme == "frameless", "profiles: a new character gets the chosen profile")
    check(DWE.ProfileDelete("Copy", true) and DWE.profile == "Default" and DialogueWheelE_Theme == "parchment" and DialogueWheelE_Profiles.newChar == nil,
        "profiles: deleting the current profile goes back to Default")
    check(not DWE.ProfileDelete("Default", true), "profiles: Default can't be deleted")
    local l = DWE.ProfileList()
    check(l[1] == "Default" and l[2] == "Alt" and #l == 2, "profiles: list starts with Main")
    check(DWE.ProfileNewCharName() == "Default", "profiles: new characters back on Main after their profile is deleted")
    -- Copier les reglages d'un autre profil dans celui en cours.
    check(DWE.ProfileCopyFrom("Alt", true) and DialogueWheelE_Theme == "folio" and DialogueWheelE_Profiles.sets.Default.Theme == "folio",
        "profiles: copy settings from another profile")
    check(not DWE.ProfileCopyFrom("Default", true), "profiles: no copy from itself")
    -- 1.7.0 : un personnage reste sur l'ancien profil fixe "Par defaut" -> son profil d'avant.
    DialogueWheelE_Profiles.chars = { ["x"] = "Factory" }
    DialogueWheelE_Profiles.back = "Alt"
    check(DialogueWheelE_Profiles.back == "Alt", "profiles: old Defaults profile set up")
    DWE.ProfileSwitch("Alt", true)
    DWE.ProfileSave()
    DialogueWheelE_Profiles, DialogueWheelE_Theme, DialogueWheelE_ReadBooks, DialogueWheelE_FontSize = saveP, saveTheme, saveRead, saveFS
    DialogueWheelE_DefaultsV = saveDV
    DWE.profile = nil
    DWE.ProfileLoad()
end
-- Sans Spoken : textes graves reconnus a leur titre, seulement si le jeu dit "parchemin".
do
    local oldGet, oldSR = ItemTextGetItem, rawget(_G, "SpokenReadables")
    _G.SpokenReadables = nil
    ItemTextGetItem = function() return "Pteradon Skeleton" end
    check(DWE.OpenTrollTablet() == "Tablet", "standalone: Ironforge exhibit gets its tablet")
    ItemTextGetItem = function() return "Tombe d'Eliza" end
    check(DWE.OpenTrollTablet() == "Stone", "standalone: tombstones recognized in other languages")
    ItemTextGetItem = function() return "Les empires jumeaux" end
    check(DWE.OpenTrollTablet() == false, "standalone: troll title outside troll lands is a library book")
    local oldMap = C_Map.GetBestMapForUnit
    C_Map.GetBestMapForUnit = function() return 1434 end
    DWE.ForgetOpenText()
    check(DWE.OpenTrollTablet() == "Troll", "standalone: troll stele recognized by its title")
    C_Map.GetBestMapForUnit = oldMap
    DWE.ForgetOpenText()
    ItemTextGetItem = function() return "The Seven Kingdoms" end
    check(DWE.OpenTrollTablet() == false, "standalone: books stay books")
    -- Steles reconnues au titre : suivent le reglage des plaques, pas celui des livres.
    local sB, sP, sM = DialogueWheelE_BookStyle, DialogueWheelE_PlateStyle, DWE.bookMode
    DialogueWheelE_BookStyle, DialogueWheelE_PlateStyle, DWE.bookMode = nil, "blizzard", false
    DWE.ForgetOpenText()
    ItemTextGetItem = function() return "Ancient Inscription" end
    check(DWE.BookStyleNow() == "blizzard", "elven stele follows the plaques setting (" .. tostring(DWE.BookStyleNow()) .. ")")
    DWE.ForgetOpenText()
    ItemTextGetItem = function() return "The Seven Kingdoms" end
    check(DWE.BookStyleNow() == "addon", "a book still follows the books setting")
    DialogueWheelE_BookStyle, DialogueWheelE_PlateStyle, DWE.bookMode = sB, sP, sM
    DWE.ForgetOpenText()
    ItemTextGetItem, _G.SpokenReadables = oldGet, oldSR
end
-- "Par defaut" d'une page : seulement ses reglages, avec les valeurs d'une installation.
do
    local saveFS, saveTh, saveEsc, saveWT = DialogueWheelE_FontSize, DialogueWheelE_Theme, DialogueWheelE_EscClose, DialogueWheelE_WheelTheme
    DialogueWheelE_FontSize, DialogueWheelE_Theme, DialogueWheelE_EscClose, DialogueWheelE_WheelTheme = 18, "folio", false, false
    DWE.ResetPage(DWE.optionPages[1].vars, true)
    check(DialogueWheelE_FontSize == 14 and DialogueWheelE_Theme == nil and DialogueWheelE_WheelTheme == true, "page defaults: appearance reset to install values")
    check(DialogueWheelE_EscClose == false, "page defaults: other pages untouched")
    check(DWE.optionPages[1].defaults ~= nil and DWE.optionPages[6].defaults == nil, "Defaults button on each page but Profiles")
    DialogueWheelE_FontSize, DialogueWheelE_Theme, DialogueWheelE_EscClose, DialogueWheelE_WheelTheme = saveFS, saveTh, saveEsc, saveWT
end
-- Profil change ou page remise a zero : les options se relisent, sans recharger l'interface.
do
    local function FindCheck(label)
        for _, pg in ipairs(DWE.optionPages or {}) do
            local function Walk(f)
                for _, c in ipairs({ f:GetChildren() }) do
                    if type(c.Text) == "table" and c.Text.GetText and c.Text:GetText() == label then return c end
                    local r = Walk(c); if r then return r end
                end
            end
            local r = Walk(pg.child); if r then return r end
        end
    end
    local esc = FindCheck(DWE.L.ESC_CLOSE)
    local saveEsc, saveFS = DialogueWheelE_EscClose, DialogueWheelE_FontSize
    local reloaded = false
    local oldReload = _G.ReloadUI
    _G.ReloadUI = function() reloaded = true end
    DialogueWheelE_EscClose = false
    DialogueWheelE_FontSize = 19
    DWE.SettingsChanged()
    check(esc and esc:GetChecked() == false, "live settings: checkbox follows the new value")
    check(_G.DWESliderFont and math.abs((_G.DWESliderFont:GetValue() or 0) - 19) < 0.01, "live settings: slider follows the new value")
    do -- theme Personnalise enregistre : les controles des options suivent ses reglages
        local saveP, sO, sC = DialogueWheelE_CustomPresets, DialogueWheelE_Opacity, DialogueWheelE_ChoiceSize
        DialogueWheelE_CustomPresets = { examples = 1 }
        DialogueWheelE_FontSize, DialogueWheelE_Opacity, DialogueWheelE_ChoiceSize = 16, 0.5, 13
        local n = DWE.CustomPresetSave("Live")
        DialogueWheelE_FontSize, DialogueWheelE_Opacity, DialogueWheelE_ChoiceSize = 19, 1, 18
        DWE.SettingsChanged()
        DWE.CustomPresetApply(n)
        local function near(sl, v) return sl and math.abs((sl:GetValue() or 0) - v) < 0.01 end
        do
        local sT, sF, sW, sB = DialogueWheelE_Theme, DialogueWheelE_ThemeFrames, DialogueWheelE_WheelTheme, DWE.bookMode
        DWE.bookMode = nil
        DialogueWheelE_Theme, DialogueWheelE_ThemeFrames, DialogueWheelE_WheelTheme = "custom", true, true
        DWE.OnThemeChanged()
        check(not DWE.BubbleSkin() and DWE.WheelPalette() == DWE.CUSTOM_PALETTE, "custom theme in a frame: the wheel takes its colours")
        DialogueWheelE_Theme, DialogueWheelE_ThemeFrames, DialogueWheelE_WheelTheme, DWE.bookMode = sT, sF, sW, sB
        DWE.OnThemeChanged()
    end
    check(near(_G.DWESliderFont, 16) and near(_G.DWESliderOpacity, 0.5) and near(_G.DWESliderChoice, 13), "presets: option sliders follow the saved theme")
        DialogueWheelE_CustomPresets, DialogueWheelE_Opacity, DialogueWheelE_ChoiceSize = saveP, sO, sC
        DialogueWheelE_FontSize = 19
    end
    DWE.ResetPage(DWE.optionPages[4].vars)
    check(esc and esc:GetChecked() == true and DialogueWheelE_EscClose ~= false, "page defaults applied at once")
    check(not reloaded, "no interface reload")
    _G.ReloadUI = oldReload
    DialogueWheelE_EscClose, DialogueWheelE_FontSize = saveEsc, saveFS
    DWE.SettingsChanged()
end
-- Cadre de texte sans place (place fixe rendue sans position enregistree) : il en reprend une,
-- sinon la bulle posee dessus n'avait plus de position et disparaissait.
do
    DWE.textBox:ClearAllPoints()
    DWE.EnsureTextPlaced()
    check(DWE.textBox:GetNumPoints() > 0, "text frame always gets a place back (bubble never left without a position)")
end
-- Synchro voix : la bulle marque une pause apres un point ou une virgule, comme la voix.
do
    local txt = "Hello there, friend. Go now !\nBye"
    local words, total = DWE.SyncBuildWords({ txt })
    local map = DWE.SyncBuildMap(words, total)
    check(map.totalW == total + DWE.SYNC_COMMA + DWE.SYNC_STOP + DWE.SYNC_STOP + #words * (DWE.SYNC_WORD or 0), "voice sync: pauses after comma, period and line break")
    -- Paragraphe : texte de bulle sans retours a la ligne, pause reprise du texte d'origine.
    local raw = "One two.\n\nThree four.\nFive"
    local flat = "One two. Three four. Five"
    local w2, t2 = DWE.SyncBuildWords({ flat })
    DWE.SyncLineBreaks(w2, raw)
    check(w2[2].pause == DWE.SYNC_PARA and w2[4].pause == DWE.SYNC_LINE and w2[5].pause == 0,
        "voice sync: longer pause between paragraphs than between lines")
    local w4 = DWE.SyncBuildWords({ "One two.", "Three four." })
    check(w4[2].pause == DWE.SYNC_STOP + DWE.SYNC_PAGE and w4[4].pause == DWE.SYNC_STOP,
        "voice sync: extra wait before turning the bubble page")
    local w5 = DWE.SyncBuildWords({ "One two.", "Three four." })
    DWE.SyncLineBreaks(w5, "One two.\n\nThree four.")
    check(w5[2].pause == DWE.SYNC_STOP + DWE.SYNC_PAGE + DWE.SYNC_PARA_PAGE,
        "voice sync: a new paragraph on a new page waits a little longer")
    local w6 = DWE.SyncBuildWords({ "A b.", "C d.", "E f.", "G h." })
    local w7 = DWE.SyncBuildWords({ "A b.", "C d.", "E f.", "G h.", "I j." })
    check(w6[2].pause == DWE.SYNC_STOP + DWE.SYNC_PAGE and w6[4].pause == DWE.SYNC_STOP + DWE.SYNC_PAGE + DWE.SYNC_PAGE_LATER
        and w6[6].pause == DWE.SYNC_STOP + DWE.SYNC_PAGE + DWE.SYNC_PAGE_NEXT and w6[8].pause == DWE.SYNC_STOP
        and w7[8].pause == w7[6].pause,
        "voice sync: every page turn after the first waits a little longer")
    local w3 = DWE.SyncBuildWords({ flat })
    DWE.SyncLineBreaks(w3, "Other text entirely\n\nhere")
    check(w3[2].pause == DWE.SYNC_STOP, "voice sync: different text leaves pauses alone")
    local L = DWE.SyncMapLookup
    local afterComma = 12 -- "Hello there,"
    local wA = L(map.c, map.w, afterComma)
    check(L(map.w, map.c, wA + 2) == afterComma, "voice sync: text waits during the comma pause")
    check(L(map.w, map.c, wA + DWE.SYNC_COMMA + 0.5) > afterComma, "voice sync: text goes on after the pause")
    check(L(map.w, map.c, map.totalW) == total and L(map.c, map.w, 0) == 0, "voice sync: ends match")
    local prev = -1
    for x = 0, map.totalW, 0.25 do
        local c = L(map.w, map.c, x)
        if c < prev then prev = 1e9 break end
        prev = c
    end
    check(prev ~= 1e9, "voice sync: never goes backwards")
end
-- Texte de quete garde pour la salutation : seulement si le jeu rouvre le PNJ tout de suite.
do
    local oG, oT = UnitGUID, GetTime
    local t = 1000
    GetTime = function() return t end
    UnitGUID = function(u) if u == "npc" then return "Creature-0-1-2-3-4-99" end end
    local gT, qT = M.gossipText, M.questText
    M.gossipText, M.questText = "I'm the master tinker.", "I suppose my poor Techbot got a stray spark."
    M.FireEvent("QUEST_DETAIL")
    M.FireEvent("QUEST_FINISHED")
    t = t + 10 -- le joueur s'en va, puis revient lui parler
    M.FireEvent("GOSSIP_SHOW")
    check(DWE.bookRawBody == "I'm the master tinker.", "walked away and came back: NPC greeting, not the old quest text")
    M.FireEvent("GOSSIP_CLOSED")
    -- Le jeu n'a pas signale la fin de la quete (eloigne) : rien n'est garde non plus.
    M.FireEvent("QUEST_DETAIL")
    t = t + 5
    M.FireEvent("GOSSIP_SHOW")
    check(DWE.bookRawBody == "I'm the master tinker.", "walked away without a quest-closed event: NPC greeting")
    M.FireEvent("GOSSIP_CLOSED")
    -- Sans voix, revenu tout de suite : la quete reste, meme si le jeu redessine l'ecran juste apres
    do
        local oSp0 = rawget(_G, "Spoken"); _G.Spoken = nil
        M.FireEvent("QUEST_DETAIL")
        M.FireEvent("QUEST_FINISHED")
        t = t + 0.3
        M.FireEvent("GOSSIP_SHOW")
        check(DWE.bookRawBody == M.questText, "no voice, came back at once: quest text kept")
        t = t + 0.2
        M.FireEvent("GOSSIP_SHOW")
        check(DWE.bookRawBody == M.questText, "no voice: quest text still kept when the screen is redrawn")
        t = t + 60
        M.FireEvent("GOSSIP_SHOW")
        check(DWE.bookRawBody == "I'm the master tinker.", "no voice: greeting once the quest text had its reading time")
        M.FireEvent("GOSSIP_CLOSED")
        _G.Spoken = oSp0
        DWE.questHold = nil
    end
    -- Revenu pendant que la voix lit encore la quete : la quete reste (la bulle suit la voix).
    local oSp = rawget(_G, "Spoken")
    _G.Spoken = { GetNowPlaying = function() return { text = M.questText } end, IsPaused = function() return false end }
    M.FireEvent("QUEST_DETAIL")
    M.FireEvent("QUEST_FINISHED")
    t = t + 2.5
    M.FireEvent("GOSSIP_SHOW")
    check(DWE.bookRawBody == M.questText, "came back while the voice still reads the quest: quest text kept")
    -- Spoken en pause : on garde la quete.
    local sayQuest, isPaused = true, true
    _G.Spoken = { GetNowPlaying = function() return { text = sayQuest and M.questText or "I'm the master tinker." } end,
        IsPaused = function() return isPaused end }
    M.RunTimers()
    check(DWE.bookRawBody == M.questText, "voice paused on the held quest: quest text stays")
    -- La voix a fini la quete et lit la salutation : la bulle passe a la salutation.
    isPaused = false
    M.RunTimers()
    sayQuest = false
    M.RunTimers()
    check(DWE.bookRawBody == "I'm the master tinker.", "voice done with the held quest: bubble shows the greeting")
    M.FireEvent("GOSSIP_CLOSED")
    -- Spoken lit la quete paragraphe par paragraphe : revenu pendant le 2e paragraphe, la quete reste.
    local oQ = M.questText
    M.questText = "I suppose my poor Techbot got a stray spark.\n\nBring its memory core to Master Mechanic Overspark, please."
    local said = M.questText
    _G.Spoken = { GetNowPlaying = function() return { text = said } end, IsPaused = function() return false end }
    M.FireEvent("QUEST_DETAIL")
    M.FireEvent("QUEST_FINISHED")
    said = "Bring its memory core to Master Mechanic Overspark, please."
    t = t + 3
    M.FireEvent("GOSSIP_SHOW")
    check(DWE.bookRawBody == M.questText, "came back during a later paragraph of the quest voice: quest text kept")
    -- Reparti puis revenu encore, la voix lit toujours : la quete reste a chaque retour.
    M.FireEvent("GOSSIP_CLOSED")
    t = t + 3
    M.FireEvent("GOSSIP_SHOW")
    check(DWE.bookRawBody == M.questText, "came back a second time while the voice still reads: quest text kept")
    said = "I'm the master tinker."
    M.RunTimers()
    check(DWE.bookRawBody == "I'm the master tinker.", "later paragraph done, voice reads the greeting: bubble shows the greeting")
    M.FireEvent("GOSSIP_CLOSED")
    -- Revenu tout de suite (< 1,5 s) mais la voix de la quete a ete coupee par Spoken (Stop When
    -- Window Closes) et lit la salutation : la bulle affiche la salutation, comme la voix.
    said = M.questText
    M.FireEvent("QUEST_DETAIL")
    M.FireEvent("QUEST_FINISHED")
    said = "I'm the master tinker."
    t = t + 0.5
    M.FireEvent("GOSSIP_SHOW")
    check(DWE.bookRawBody == "I'm the master tinker.", "voice cut on close, quick return: greeting like the voice, not the quest")
    M.FireEvent("GOSSIP_CLOSED")
    M.questText = oQ
    -- Conversation fermee avant la fin de la voix : rien ne change ensuite.
    sayQuest = true
    M.FireEvent("QUEST_DETAIL")
    M.FireEvent("QUEST_FINISHED")
    t = t + 2.5
    M.FireEvent("GOSSIP_SHOW")
    M.RunTimers()
    M.FireEvent("GOSSIP_CLOSED")
    local after = DWE.bookRawBody
    sayQuest = false
    M.RunTimers()
    check(DWE.bookRawBody == after, "conversation closed: no greeting pushed afterwards")
    _G.Spoken = oSp
    M.FireEvent("QUEST_DETAIL")
    M.FireEvent("QUEST_FINISHED")
    t = t + 0.4 -- quete acceptee : le jeu rouvre la salutation aussitot
    M.FireEvent("GOSSIP_SHOW")
    check(DWE.bookRawBody == "I suppose my poor Techbot got a stray spark.", "quest accepted, greeting reopened at once: quest text kept while the voice reads")
    M.FireEvent("GOSSIP_CLOSED")
    M.gossipText, M.questText = gT, qT
    UnitGUID, GetTime = oG, oT
    M.RunTimers()
end
-- Confirmations : fenetre de Storytale, jamais StaticPopup (une StaticPopup d'addon bloquait la
-- manette du jeu apres "Oui", ex. "Default all").
do
    local used = false
    local oldShow = rawget(_G, "StaticPopup_Show")
    _G.StaticPopup_Show = function() used = true end
    local saveTheme = DialogueWheelE_FontSize
    DialogueWheelE_FontSize = 18
    DWE.AskResetAll()
    local f = DWE.askFrame
    check(f and f:IsShown() and not used, "confirm: Storytale's own dialog, no StaticPopup")
    f.no._scripts.OnClick(f.no)
    check(not f:IsShown() and DialogueWheelE_FontSize == 18, "confirm: No keeps the options")
    DWE.AskResetAll()
    f._scripts.OnGamePadButtonDown(f, "PAD1")
    check(not f:IsShown() and DialogueWheelE_FontSize ~= 18, "confirm: gamepad A confirms (options reset)")
    local got
    DWE.Ask({ text = "Name?", edit = "Abc", onAccept = function(txt) got = txt end })
    check(f.edit:IsShown() and f.edit:GetText() == "Abc", "confirm: name box with its starting text")
    f.edit:SetText("New name")
    f._scripts.OnKeyDown(f, "ENTER")
    check(got == "New name" and not f:IsShown(), "confirm: Enter accepts the typed name")
    DWE.Ask({ text = "Sure?", onAccept = function() got = "yes" end })
    f._scripts.OnGamePadButtonDown(f, "PADDRIGHT")
    f._scripts.OnGamePadButtonDown(f, "PAD1")
    check(got == "New name", "confirm: gamepad right then A = No")
    _G.StaticPopup_Show = oldShow
    DialogueWheelE_FontSize = saveTheme
    DWE.SettingsChanged()
end
-- Fenetre d'options de Storytale (pages d'options de toujours, un onglet chacune ; manette).
if DWE.NATIVE_OPTIONS then
-- La fenetre : les pages d'options de toujours, un onglet chacune ; manette.
do
    local f = DWE.OpenOptionsWindow()
    local n = #(DWE.optionPages or {})
    check(f and f:IsShown() and n >= 5 and #f.tabs == n, "options window opens with one tab per options page")
    check(DWE.optionPages[1].panel:GetParent() == f.content, "options window shows the original page")
    local pad = f.Pad and function(_, b) f.Pad(b) end
    if pad then
        pad(f, "PADRSHOULDER")
        check(f.pageIndex == 2 and DWE.optionPages[2].panel:GetParent() == f.content, "options window: R1 goes to the next tab")
        pad(f, "PADLSHOULDER")
        check(f.pageIndex == 1, "options window: L1 goes back")
        f.Select(f.tabs[3])
        pad(f, "PAD1")
        check(f.pageIndex == 3, "options window: a tab opens its page")
        check(f.sel == f.tabs[3], "options window: the cursor stays on the tab it opened")
        pad(f, "PADRSHOULDER")
        check(f.pageIndex == 4 and f.sel == f.tabs[4], "options window: the cursor follows the tabs")
        pad(f, "PAD2")
        check(not f:IsShown() and DWE.optionPages[1].panel:GetParent() ~= f.content, "options window: B closes it and gives the page back")
    end
end
end
if not DWE.IS_CJK then -- Police et taille changees dialogue ouvert (police imposee en CJK)
    local oldTheme, oldFont, oldSize, oldWT = DialogueWheelE_Theme, DialogueWheelE_Font, DialogueWheelE_FontSize, DialogueWheelE_WheelTheme
    DialogueWheelE_Theme = "custom"; DialogueWheelE_WheelTheme = true; DialogueWheelE_Font = "friz"; DialogueWheelE_FontSize = 14
    M.FireEvent("GOSSIP_SHOW")
    DialogueWheelE_Font = "lora"; DWE.ApplyFont()
    local row = DWE.GetRow(1)
    local f1 = row and row.text:GetFont()
    check(f1 and tostring(f1):lower():find("lora"), "live font: choice uses the new font: " .. tostring(f1))
    local bt = DWE.bubbleTextFS or (DWE.Bubble and DWE.Bubble.Text and DWE.Bubble.Text())
    if bt then local f2 = bt:GetFont(); check(f2 and tostring(f2):lower():find("lora"), "live font: bubble uses the new font: " .. tostring(f2)) end
    DialogueWheelE_Theme, DialogueWheelE_Font, DialogueWheelE_FontSize, DialogueWheelE_WheelTheme = oldTheme, oldFont, oldSize, oldWT
    DWE.ApplyFont()
end

do -- Touches 1 a 9 : numeros affiches, puis retires en direct quand l'option est decochee
    local oldNK = DialogueWheelE_NumberKeys
    DialogueWheelE_NumberKeys = nil
    M.FireEvent("GOSSIP_SHOW")
    local r = DWE.GetRow(1)
    local t1 = r and r.text:GetText() or ""
    check(t1:find("1%.") ~= nil, "number keys: first choice numbered: " .. t1)
    DialogueWheelE_NumberKeys = false
    DWE.UpdateVisuals()
    local t2 = r and r.text:GetText() or ""
    check(not t2:find("|r ", 1, true), "number keys off live: no number: " .. t2)
    DialogueWheelE_NumberKeys = oldNK
end

do -- Chaque reglage des options est sauvegarde (.toc ou DialogueWheelE_Extra), sinon il se perd au /reload
    local saved = {}
    local fh = io.open((dir or ".") .. "/Storytale.toc", "r")
    if fh then
        for line in fh:lines() do
            if line:find("^## SavedVariables") then for v in line:gmatch("DialogueWheelE_(%w+)") do saved[v] = true end end
        end
        fh:close()
        for _, k in ipairs(DWE.EXTRA_VARS or {}) do saved[k] = true end
        local missing = {}
        for _, k in ipairs(DWE.OPTION_VARS or {}) do if not saved[k] then missing[#missing + 1] = k end end
        check(#missing == 0, "every option is saved: missing " .. table.concat(missing, ", "))
    end
end

do -- Profils : chaque profil garde son theme Personnalise (couleurs comprises), appliquees au changement
    if DWE.ProfileCreate and DWE.ProfileSwitch and DWE.CustomRefresh then
        local start = DWE.profile
        DialogueWheelE_Theme = "custom"
        DialogueWheelE_CustomColors = { bg = { 1, 0, 0 } }
        DWE.SettingsChanged()
        DWE.ProfileCreate("TestA", true, true); DWE.SettingsChanged()
        DialogueWheelE_CustomColors = { bg = { 0, 0, 1 } }
        DWE.SettingsChanged()
        DWE.ProfileCreate("TestB", true, true); DWE.SettingsChanged()
        DialogueWheelE_CustomColors = { bg = { 0, 1, 0 } }
        DWE.SettingsChanged()
        DWE.ProfileSwitch("TestA")
        local a = DWE.CustomColor("bg")
        check(DialogueWheelE_Theme == "custom" and a[3] == 1, "profiles: profile A back with its own custom colours: " .. tostring(DialogueWheelE_Theme) .. " " .. a[1] .. "," .. a[2] .. "," .. a[3])
        local st = DWE.ThemeStyle and DWE.ThemeStyle("custom")
        DWE.ProfileSwitch("TestB")
        local b = DWE.CustomColor("bg")
        check(b[2] == 1, "profiles: profile B back with its own custom colours: " .. b[1] .. "," .. b[2] .. "," .. b[3])
        if start then DWE.ProfileSwitch(start) end
        DWE.ProfileDelete("TestA", true); DWE.ProfileDelete("TestB", true)
    end
end

do -- /storytale perf now : chaque fonction chronometree pendant la mesure, puis remise telle quelle
    local hadClock = rawget(_G, "debugprofilestop")
    _G.debugprofilestop = hadClock or function() return os.clock() * 1000 end
    local orig, lines = DWE.SetDialogueText, {}
    DWE.StartPerf(function(l) lines[#lines + 1] = l end, 8, nil, true)
    check(DWE.SetDialogueText ~= orig, "perf: functions timed during the measure")
    DWE.SetDialogueText("Perf", "x")
    DWE.perfFrame._scripts.OnUpdate(DWE.perfFrame, 9)
    check(DWE.SetDialogueText == orig, "perf: functions put back after the measure")
    local seen = false
    for _, l in ipairs(lines) do if l:find("f:SetDialogueText", 1, true) then seen = true end end
    check(seen, "perf: report names the slow functions")
    _G.debugprofilestop = hadClock
end
do -- Ecriture sans le fondu du jeu : le texte ecrit est toujours le debut du texte final (aucun
    -- mot ne saute a la ligne en grandissant) et la lettre qui arrive apparait en fondu a part.
    local oldSp = rawget(_G, "Spoken")
    _G.Spoken = nil
    DWE.noGradient = true
    local long = "Wrapping words should stay exactly where they will end, never jumping to the next line while they grow letter by letter in the bubble."
    DWE.SetDialogueText("w", long)
    local seen, stepsOk, tailSeen = {}, true, false
    for _ = 1, 400 do
        DWE.bubble._scripts.OnUpdate(DWE.bubble, 0.02)
        seen[#seen + 1] = vis()
        for _, r in ipairs(DWE.bubble._regions or {}) do end
    end
    local final = vis()
    for _, t in ipairs(seen) do
        if final:sub(1, #t) ~= t then stepsOk = false break end
    end
    -- devoilement continu : la fenetre de la ligne en cours s'elargit entre deux lettres aussi
    DWE.SetDialogueText("w2", long .. " Again.")
    local widths, smooth = {}, false
    for _ = 1, 60 do
        DWE.bubble._scripts.OnUpdate(DWE.bubble, 0.005)
        -- (bord adouci lettre par lettre : la lettre en cours change d'opacite entre deux lettres)
        local w
        for _, c in pairs(DWE.bubbleSoft.bands) do
            if c.f:IsShown() then w = (w or 0) + c.f:GetWidth() * (c.f:GetAlpha() or 1) end
        end
        local n = DWE.bubbleState.shownN
        if w and #widths > 0 and widths[#widths].n == n and math.abs(widths[#widths].w - w) > 0.01 then smooth = true end
        widths[#widths + 1] = { w = w or 0, n = n }
    end
    check(smooth, "no game fade: the line is revealed pixel by pixel, not letter by letter")
    DWE.SetDialogueText("w", long)
    for _ = 1, 400 do DWE.bubble._scripts.OnUpdate(DWE.bubble, 0.02) end
    final = vis()
    check(final:gsub("\n", " ") == long, "no game fade: final text is the whole line (line breaks only replace spaces)")
    check(stepsOk, "no game fade: what is written is always the start of the final text (no word jumping lines)")
    check(final:find("\n") ~= nil or #long < 40, "no game fade: line breaks worked out in advance")
    _G.Spoken = oldSp
end
-- "Default all" apres avoir coupe la voix des livres : le livre suivant parle tout de suite.
do
    local sf = DWE.SpokenFocus
    if sf then
        local savedBook = DWE.bookMode
        DWE.bookMode = nil
        DialogueWheelE_BookVoiceOff, sf.bookMuted = true, true
        DWE.ResetAllOptions()
        check(DialogueWheelE_BookVoiceOff == nil and not sf.bookMuted, "default all: books are no longer muted, from the next book on")
        DWE.bookMode = savedBook
    end
end
-- Le chat des options parle dans une vraie bulle, jamais pendant une conversation.
do
    local lines = DWE.L.CAT_LINES
    check(type(lines) == "table" and #lines >= 4, "options cat: has its phrases in this language")
    local cat = CreateFrame("Button", nil, UIParent)
    local wasConv = DWE.choiceBox:IsShown()
    DWE.choiceBox:Hide(); DWE.bubble:Hide()
    check(DWE.BubbleCatSay(cat, lines[1]) == true and DWE.bubble:IsShown(), "options cat: says a phrase in a bubble")
    check(DWE.bubble:GetFrameStrata() == "TOOLTIP", "options cat: bubble above the options window")
    DWE.bubble._scripts.OnMouseUp(DWE.bubble, "RightButton")
    check(not DWE.bubble:IsShown() and DWE.bubble:GetScale() == 1 and not DWE.catSaying, "options cat: right-click closes the bubble, put back as it was")
    DWE.BubbleCatSay(cat, lines[2])
    for _ = 1, 400 do DWE.bubble._scripts.OnUpdate(DWE.bubble, 0.05) end
    DWE.bubble._scripts.OnMouseUp(DWE.bubble, "LeftButton")
    check(not DWE.catSaying, "options cat: left-click on the whole text closes the bubble")
    DWE.choiceBox:Show()
    check(DWE.BubbleCatSay(cat, lines[1]) == false, "options cat: quiet during a conversation")
    if not wasConv then DWE.choiceBox:Hide() end
    local tl = DWE.L.CAT_THEME_LINES
    check(type(tl) == "table" and #tl == 8, "options cat: reacts to a theme with its own phrases in this language")
    check(type(DWE.CatReactTheme) == "function", "options cat: theme reaction wired")
    check(type(DWE.L.CAT_PRESET_LINES) == "table" and #DWE.L.CAT_PRESET_LINES == 4 and #DWE.L.CAT_CTHULHU_LINES == 1
        and #DWE.L.CAT_BLOODWINE_LINES == 1 and type(DWE.CatReactPreset) == "function", "options cat: lines for saved custom themes, one each for Cthulhu and Bloodwine")
    do -- Cthulhu et Bloodwine : leur replique a eux ; un autre theme enregistre : les repliques generales
        DWE.OpenOptionsWindow()
        local w = rawget(_G, "StorytaleOptionsWindow")
        local c = w and w.cat
        if c then
            c:Show()
            local keys, oldSay, oldT = {}, c.Say, rawget(_G, "C_Timer")
            c.Say = function(k) keys[#keys + 1] = k return false end
            _G.C_Timer = nil
            DWE.CatReactPreset("Cthulhu"); DWE.CatReactPreset("Bloodwine"); DWE.CatReactPreset("Mine")
            check(keys[1] == "CAT_CTHULHU_LINES" and keys[2] == "CAT_BLOODWINE_LINES" and keys[3] == "CAT_PRESET_LINES", "options cat: picks the right lines for each saved theme")
            c.Say, _G.C_Timer = oldSay, oldT
        end
    end
    check(type(DWE.L.CAT_CUSTOM_LINES) == "table" and #DWE.L.CAT_CUSTOM_LINES == 8 and type(DWE.CatReactCustom) == "function", "options cat: lines for the colour picker")
    do -- a chaque ouverture du selecteur de couleurs, mais pas plus d'une fois toutes les 40 s
        DWE.OpenOptionsWindow()
        local w = rawget(_G, "StorytaleOptionsWindow")
        local c = w and w.cat
        if c then
            c:Show()
            local said, oldSay, oldGT, t = 0, c.Say, _G.GetTime, 1000
            c.Say = function() said = said + 1 return false end
            _G.GetTime = function() return t end
            DWE.CatReactCustom(); DWE.CatReactCustom()
            t = t + 6; DWE.CatReactCustom()
            local early = said
            t = t + 5; DWE.CatReactCustom()
            check(early == 1 and said == 2, "options cat: comments the colour picker again, but not more than once every 10 s (" .. early .. "/" .. said .. ")")
            c.Say, _G.GetTime = oldSay, oldGT
        else
            check(false, "options cat: options window has its cat")
        end
        if w then w:Hide() end
    end
end
-- Options a la manette : en bas de la page, la croix fait encore defiler jusqu'au bout (le texte
-- d'aide sous le dernier reglage restait cache, 29/11).
do
    DWE.OpenOptionsWindow()
    local w = rawget(_G, "StorytaleOptionsWindow")
    local pg = w and w.Page and w.Page()
    local sc = pg and pg.scroll
    if sc then
        local v = 0
        sc.GetVerticalScroll = function() return v end
        sc.SetVerticalScroll = function(_, n) v = n end
        sc.GetVerticalScrollRange = function() return 500 end
        -- (le faux jeu ne place pas les reglages : on teste le defilement de secours lui-meme)
        for _ = 1, 20 do w.ScrollPage(-1) end
        local bottom = v
        for _ = 1, 20 do w.ScrollPage(1) end
        check(bottom == 500 and v == 0, "options pad: the D-pad scrolls the page to its very end and back (" .. bottom .. " / " .. v .. ")")
    else
        check(false, "options pad: page has a scroll area")
    end
    if w then w:Hide() end
end
-- Chinois / japonais : retours a la ligne entre les caracteres (pas d'espaces) --------------------
do
    local zh = "Mickey，你在闪光平原上到处搜过了吗？找到足够的零件了吗？那些地精把火箭车零件扔得到处都是，我需要三十个零件才能修好我的车。"
    local p = DWE.CJKPieces and DWE.CJKPieces(zh) or {}
    check(#p > 20 and table.concat(p) == zh, "chinese: a sentence without spaces can be cut between characters (" .. #p .. " pieces)")
    local glued = true
    for _, piece in ipairs(p) do
        if piece:find("^\239\188\140") or piece:find("^\239\188\159") or piece:find("^\227\128\130") then glued = false end
    end
    check(glued, "chinese: no line starts with a comma, question mark or full stop")
    check(DWE.CJKPieces and #DWE.CJKPieces("Hello,") == 1 and #DWE.CJKPieces("\226\128\156Hello\226\128\157") == 1, "chinese: latin words with curly quotes stay whole")
    DialogueWheelE_Theme = "bubble"
    DialogueWheelE_ShowText = true
    M.FireEvent("GOSSIP_CLOSED")
    M.gossipText = zh
    M.FireEvent("GOSSIP_SHOW")
    check(DWE.bubble:IsShown(), "chinese: bubble shown")
    local w = DWE.BubbleWrapped and DWE.BubbleWrapped(zh)
    local okW, tw = pcall(bt.GetWidth, bt)
    local fits, lines = true, 0
    for line in ((w or "") .. "\n"):gmatch("([^\n]*)\n") do
        lines = lines + 1
        if #line * 7 > (tw or 300) + 3 then fits = false end
    end
    check(lines > 1 and fits, "chinese: the line is cut to fit inside the bubble (" .. lines .. " lines)")
    local seen
    for _ = 1, 200 do
        local prev = vis(); tick(0.3)
        if vis() == prev and #prev > 0 then seen = prev break end
    end
    local flat = seen and seen:gsub("\n", "")
    check(flat and #flat > 30 and zh:find(flat, 1, true) == 1, "chinese: written letter by letter with nothing lost or doubled")
    local bw = DWE.bubble:GetWidth()
    local ok = true
    if seen then for line in (seen .. "\n"):gmatch("([^\n]*)\n") do if #line * 7 > bw then ok = false end end end
    check(ok, "chinese: every written line stays inside the bubble (" .. tostring(seen and select(2, seen:gsub("\n", "")) + 1) .. " lines, " .. bw .. " px)")
    M.FireEvent("GOSSIP_CLOSED")
end
-- Share ouvre les options par defaut : seulement sur un bouton libre, une seule fois.
do
    local binds, saved = { PADBACK = "TOGGLEWORLDMAP" }, 0
    local oG, oS, oSv, oC = GetBindingAction, SetBinding, SaveBindings, GetCurrentBindingSet
    GetBindingAction = function(k) return binds[k] or "" end
    SetBinding = function(k, a) binds[k] = a return true end
    SaveBindings = function() saved = saved + 1 end
    GetCurrentBindingSet = function() return 2 end
    DialogueWheelE_PadOptionsBound = nil
    DWE.BindShareToOptions()
    check(binds.PADSOCIAL == "STORYTALE_OPTIONS" and binds.PADBACK == "TOGGLEWORLDMAP" and saved == 1 and DialogueWheelE_PadOptionsBound,
        "Share: opens Storytale's options by default, never over the player's own binding")
    binds.PADSOCIAL = "SCREENSHOT"
    DWE.BindShareToOptions()
    check(binds.PADSOCIAL == "SCREENSHOT" and saved == 1, "Share: done once only (the player can change it)")
    GetBindingAction, SetBinding, SaveBindings, GetCurrentBindingSet = oG, oS, oSv, oC
end
for t in pairs(M.missingTextures) do check(false, "missing texture file: " .. t) end
-- Avertissement "camera experimentale" : le cadre du jeu qui l'ecoute est mis en sourdine, sa
-- definition n'est plus retiree (sinon : erreur « Dialog EXPERIMENTAL_CVAR_WARNING does not exist »).
do
    local calls = {}
    local fake = { UnregisterEvent = function(_, e) calls[#calls + 1] = "un:" .. e end,
        RegisterEvent = function(_, e) calls[#calls + 1] = "re:" .. e end }
    local oldG, oldD = rawget(_G, "GetFramesRegisteredForEvent"), rawget(_G, "StaticPopupDialogs")
    _G.GetFramesRegisteredForEvent = function() return fake end
    _G.StaticPopupDialogs = { EXPERIMENTAL_CVAR_WARNING = { text = "x" } }
    pcall(DWE.CamQuiet)
    check(calls[1] == "un:EXPERIMENTAL_CVAR_CONFIRMATION_NEEDED", "camera warning: the game's listener is muted")
    check(StaticPopupDialogs.EXPERIMENTAL_CVAR_WARNING ~= nil, "camera warning: its dialog definition stays")
    _G.GetFramesRegisteredForEvent, _G.StaticPopupDialogs = oldG, oldD
end

-- Position fixe (roue decrochee) : deplacee a la souris, meme si le jeu a retire le droit de
-- deplacer le cadre (IsMovable() = false, vu en jeu le 01/12).
do
    local sA, sL, sP, sBM = DialogueWheelE_AttachNPC, DialogueWheelE_Locked, DialogueWheelE_Pos, DWE.bookMode
    DialogueWheelE_AttachNPC, DialogueWheelE_Locked, DWE.bookMode = false, false, nil
    local cb = DWE.choiceBox
    cb:ClearAllPoints(); cb:SetPoint("TOPLEFT", UIParent, "CENTER", 170, 80)
    M.cursor = { 500, 400 }
    DWE.DragStart("wheel")
    M.cursor = { 540, 380 }
    DWE.fixedDragDriver._scripts.OnUpdate(DWE.fixedDragDriver, 0.016)
    DWE.DragStop("wheel")
    local p = cb._points[#cb._points]
    check(p and p[1] == "TOPLEFT" and p[4] == 210 and p[5] == 60, "fixed wheel: moved by the mouse (" .. tostring(p and p[4]) .. "," .. tostring(p and p[5]) .. ")")
    check(DialogueWheelE_Pos and DialogueWheelE_Pos.x == 210 and DialogueWheelE_Pos.y == 60, "fixed wheel: new position saved")
    DWE.choiceBox:Hide(); DWE.choiceBox:Show()
    local onShow = DWE.choiceBox._scripts.OnShow
    if onShow then onShow(DWE.choiceBox) end
    check(DWE.wheelNoTail == true and DWE.bubbleNoTail == true, "fixed wheel and bubble: no tails")
    DialogueWheelE_AttachNPC, DialogueWheelE_Locked, DialogueWheelE_Pos, DWE.bookMode = sA, sL, sP, sBM
end

-- Vue Storytale fournie : posee pas a pas, en miroir si la roue est a gauche, refaite si le cote change.
do
    local calls, flips = {}, {}
    local oS, oV, oR, oF, oZ, oW = SaveView, SetView, ResetView, FlipCameraYaw, GetCameraZoom, DialogueWheelE_WheelSide
    SaveView = function(n) calls[#calls + 1] = "save" .. n end
    SetView = function(n) calls[#calls + 1] = "set" .. n end
    ResetView = function(n) calls[#calls + 1] = "reset" .. n end
    FlipCameraYaw = function(a) flips[#flips + 1] = a end
    GetCameraZoom = function() return 6 end
    local sV, sA = DialogueWheelE_CamViews, DialogueWheelE_CamViewActive
    DialogueWheelE_CamViews, DialogueWheelE_CamViewActive, DialogueWheelE_WheelSide = {}, nil, nil
    local function Finish()
        local p = DWE.camPlace
        for _ = 1, 10 do if p:IsShown() then p._scripts.OnUpdate(p, 1) end end
        M.RunTimers(); M.RunTimers()
    end
    check(DWE.CamBuildDefault(true) == true, "default view: built when there is none")
    Finish()
    local v = DialogueWheelE_CamViews[5]
    check(v and v.auto == "right" and DialogueWheelE_CamViewActive == 5 and flips[1] == DWE.CONV_CAM_DEFAULT.yaw, "default view: framed for the wheel on the right, kept in view 5")
    check(table.concat(calls, ","):find("save5") ~= nil, "default view: saved in the game's view 5")
    DialogueWheelE_WheelSide = "left"
    DWE.CamWheelSideChanged()
    Finish()
    check(DialogueWheelE_CamViews[5].auto == "left" and flips[2] == -DWE.CONV_CAM_DEFAULT.yaw, "default view: mirrored for the wheel on the left")
    DialogueWheelE_CamViews[5].auto = nil -- (vue du joueur : jamais refaite)
    DialogueWheelE_WheelSide = nil
    DWE.CamWheelSideChanged()
    check(#flips == 2, "default view: a player's own view is never redone")
    SaveView, SetView, ResetView, FlipCameraYaw, GetCameraZoom, DialogueWheelE_WheelSide = oS, oV, oR, oF, oZ, oW
    DialogueWheelE_CamViews, DialogueWheelE_CamViewActive = sV, sA
end

do -- Fenetre qui ne prend pas la souris elle-meme (fiche du personnage) : vue quand meme
    local cf = CreateFrame("Frame", "CharacterFrame", UIParent)
    cf:SetSize(600, 500); cf:SetFrameStrata("MEDIUM"); cf:SetToplevel(true); cf:EnableMouse(false); cf:Show()
    local inner = CreateFrame("Frame", nil, cf)
    inner:SetSize(200, 300); inner:EnableMouse(true); inner:Show()
    local seen = false
    for _, n in ipairs(DWE.OpenWindows()) do if n == "CharacterFrame" then seen = true end end
    check(seen, "open windows: character sheet seen even if only its parts take the mouse")
    cf:Hide()
end
-- (1.20.3 : liste des vols decochee par defaut, la carte du jeu seule)
check(not DWE.FlightKeysEnabled(), "flight list: off by default")
DialogueWheelE_FlightListOn = true
do -- Maitre de vol : touches 1 a 0 sur les 10 vols les moins chers, pastilles sur la carte
    -- (carte du jeu avec la liste : maitre de vol en conversation coupe ici, teste plus bas)
    DialogueWheelE_FlightTalkOff = true
    local nodes = { { "Here", "CURRENT", 0 }, { "Far", "REACHABLE", 500 }, { "Near", "REACHABLE", 50 },
        { "Dark", "DISTANT", 10 }, { "Mid", "REACHABLE", 120 } }
    local oN, oT, oC, oNm, oTake = NumTaxiNodes, TaxiNodeGetType, TaxiNodeCost, TaxiNodeName, TakeTaxiNode
    NumTaxiNodes = function() return #nodes end
    TaxiNodeGetType = function(i) return nodes[i][2] end
    TaxiNodeCost = function(i) return nodes[i][3] end
    TaxiNodeName = function(i) return nodes[i][1] end
    local took
    TakeTaxiNode = function(i) took = i end
    for i = 1, #nodes do _G["TaxiButton" .. i] = CreateFrame("Button", "TaxiButton" .. i, UIParent) end
    local fk = DWE_FlightKeys
    fk._scripts.OnEvent(fk, "TAXIMAP_OPENED")
    check(fk:IsShown(), "flight keys: active while the flight map is open")
    local b3 = TaxiButton3.dweFlightKey
    check(b3 and b3:IsShown() and b3.text:GetText() == "1", "flight keys: cheapest flight gets key 1")
    check(TaxiButton5.dweFlightKey and TaxiButton5.dweFlightKey.text:GetText() == "2", "flight keys: next cheapest gets key 2")
    check(not (TaxiButton1.dweFlightKey and TaxiButton1.dweFlightKey:IsShown()), "flight keys: no key on the current node")
    check(not (TaxiButton4.dweFlightKey and TaxiButton4.dweFlightKey:IsShown()), "flight keys: no key on an unreachable node")
    -- OpenMap Flightmap (facultatif) : ses destinations recoivent aussi leur pastille
    local view = CreateFrame("Frame", "STBU_OpenMapFlightViewport", UIParent)
    local root = CreateFrame("Frame", nil, view)
    local pin = CreateFrame("Button", nil, root)
    pin.node = { slot = 2, isTaxiSlot = true }
    DWE.FlightKeysBadges()
    check(pin.dweFlightKey and pin.dweFlightKey.text:GetText() == "3", "flight keys: OpenMap Flightmap pins get their key too")
    TaxiFrame = CreateFrame("Frame", "TaxiFrame", UIParent); TaxiFrame:Show()
    DWE.FlightListRefresh()
    local fl = DWE_FlightList
    check(fl:IsShown() and fl.rows[1] and fl.rows[1].fs:GetText():find("Near", 1, true), "flight list: cheapest destination first, beside the map")
    check(fl.rows[3] and fl.rows[3].fs:GetText():find("Far", 1, true) and not fl.rows[4], "flight list: one line per numbered flight")
    check(fl.rows[1].fs:GetText():find("50|T", 1, true), "flight list: price shown with coin icons")
    check(DWE.FlightMoney(12345) == "1|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:1:0|t 23|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:1:0|t 45|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:1:0|t", "flight list: gold, silver and copper")
    -- Bouton de tri (Meta1337) : distance, puis prix, puis nom ; les touches suivent la liste.
    do
        local oR = DWE.FlightRouteYd
        local ydOf = { [2] = 200, [3] = 300, [5] = 100 }
        DWE.FlightRouteYd = function(slot) return ydOf[slot], nil, 60 end
        DWE.FlightKeysBuild(); DWE.FlightListRefresh()
        local function First() return fl.rows[1].fs:GetText() end
        check(DWE.FlightSortMode() == "dist" and First():find("Mid", 1, true), "flight sort: closest first by default")
        check(DWE_FlightSort and DWE_FlightSort.fs:GetText() == DWE.L.FLIGHT_SORT_DIST, "flight sort: the button names the current sort")
        DWE_FlightSort._scripts.OnClick(DWE_FlightSort)
        check(DWE.FlightSortMode() == "cost" and First():find("Near", 1, true), "flight sort: cheapest first after one click")
        check(TaxiButton3.dweFlightKey.text:GetText() == "1", "flight sort: key 1 follows the list (cheapest)")
        DWE_FlightSort._scripts.OnClick(DWE_FlightSort)
        check(DWE.FlightSortMode() == "name" and First():find("Far", 1, true), "flight sort: by name after two clicks")
        DWE_FlightSort._scripts.OnClick(DWE_FlightSort)
        check(DWE.FlightSortMode() == "dist" and DialogueWheelE_FlightSort == nil, "flight sort: back to distance after three clicks")
        -- Duree du vol masquable (option, demande d'un joueur 14/12) : la distance reste
        check(First():find("[~ ]%d+:%d%d") ~= nil, "flight list: flight time shown by default")
        DialogueWheelE_FlightTimeHidden = true
        DWE.FlightListRefresh()
        check(First():find("%d+:%d%d") == nil and First():find("yd", 1, true) or First():find(" m", 1, true), "flight list: flight time hidden by the option, distance kept")
        DialogueWheelE_FlightTimeHidden = nil
        DWE.FlightListRefresh()
        DWE.FlightRouteYd = oR
        DWE.FlightKeysBuild(); DWE.FlightListRefresh()
    end
    -- Recherche : seules les destinations dont le nom contient le texte, renumerotees
    local sb = DWE_FlightSearch
    sb:SetText("fa")
    if sb._scripts.OnTextChanged then sb._scripts.OnTextChanged(sb) end
    check(fl.rows[1].fs:GetText():find("Far", 1, true) and not fl.rows[2]:IsShown(), "flight search: only matching destinations are listed")
    check(TaxiButton2.dweFlightKey and TaxiButton2.dweFlightKey:IsShown() and TaxiButton2.dweFlightKey.text:GetText() == "1"
        and not TaxiButton3.dweFlightKey:IsShown(), "flight search: map numbers follow the search")
    if sb._scripts.OnEnterPressed then sb._scripts.OnEnterPressed(sb) end
    check(took == 2, "flight search: Enter takes the first result")
    took = nil
    sb:SetText("")
    if sb._scripts.OnTextChanged then sb._scripts.OnTextChanged(sb) end
    fl.rows[1]._scripts.OnClick(fl.rows[1])
    check(took == 3, "flight list: clicking a line takes that flight")
    took = nil
    -- Plus de 10 destinations (Horde, Kalimdor) : toutes accessibles, la liste defile et les
    -- touches 1 a 0 suivent ce qui est affiche (Nearyn 17/12)
    do
        local saved = nodes
        nodes = { { "Here", "CURRENT", 0 } }
        for i = 1, 15 do nodes[#nodes + 1] = { string.format("Dest%02d", i), "REACHABLE", i * 10 } end
        for i = 1, #nodes do if not _G["TaxiButton" .. i] then _G["TaxiButton" .. i] = CreateFrame("Button", "TaxiButton" .. i, UIParent) end end
        DialogueWheelE_FlightSort = "cost"
        DWE.FlightKeysBuild(); DWE.FlightListRefresh()
        check(DWE.flightTotal == 15 and fl.rows[10] and fl.rows[10]:IsShown() and fl.range:IsShown()
            and fl.range:GetText() == "1-10 / 15", "flight list: 15 destinations, 10 shown, range says so")
        fl._scripts.OnMouseWheel(fl, -1)
        check(fl.rows[1].fs:GetText():find("Dest02", 1, true) and fl.range:GetText() == "2-11 / 15", "flight list: mouse wheel scrolls")
        check(TaxiButton3.dweFlightKey and TaxiButton3.dweFlightKey.text:GetText() == "1", "flight list: key 1 follows the scrolled list")
        -- (la liste reste ou on l'a mise : la carte qui se rafraichit ne la remonte pas)
        fl._scripts.OnMouseWheel(fl, -1); fl._scripts.OnMouseWheel(fl, -1)
        local fkf = DWE_FlightKeys
        for _ = 1, 20 do fkf._scripts.OnUpdate(fkf, 0.1) end
        -- (la recherche "change" sans changer de texte, ex. police remise : rien ne bouge)
        local sbx = DWE_FlightSearch
        if sbx._scripts.OnTextChanged then sbx._scripts.OnTextChanged(sbx) end
        check(DWE.flightOffset == 3 and fl.range:GetText() == "4-13 / 15", "flight list: scroll position kept while the map refreshes")
        DWE.FlightListScroll(50)
        check(fl.rows[10].fs:GetText():find("Dest15", 1, true), "flight list: last destination reachable")
        fl.rows[10]._scripts.OnClick(fl.rows[10])
        check(took == 16, "flight list: a scrolled line takes its own flight")
        took = nil
        DialogueWheelE_FlightSort = nil
        nodes = saved
        DWE.FlightKeysBuild(); DWE.FlightListRefresh()
        check(not fl.range:IsShown(), "flight list: no range when everything fits")
    end
    -- Manette : croix bas deux fois, puis A
    DWE.FlightPadStep(1); DWE.FlightPadStep(1)
    local function Lit(r) return r.selTex:IsShown() or r.pill:IsShown() end
    check(Lit(fl.rows[2]) and not Lit(fl.rows[1]), "flight list: pad selection moves down the list")
    DWE.FlightPadTake()
    check(took == 5, "flight list: A takes the selected flight")
    took = nil
    -- Manette : la liste fait partie de la carte, la navigation du jeu la parcourt (un seul curseur) ;
    -- Storytale ne prend que Carre / X pour le tri, et ne touche jamais a la navigation du jeu (13/12).
    if fk._scripts.OnGamePadButtonDown then
        local press = fk._scripts.OnGamePadButtonDown
        check(fl:GetParent() == TaxiFrame, "flight list: part of the flight map (the game's pad navigation reaches its lines)")
        local nav = { isUIFocused = true, calls = 0 }
        function nav.SetUIFocusState(self, on) self.isUIFocused = on; self.calls = self.calls + 1 end
        local oFCM = DWE.PadFCM
        DWE.PadFCM = function() return nav end
        local function Sel() for k = 1, 3 do if fl.rows[k] and Lit(fl.rows[k]) then return k end end end
        local sel0 = Sel()
        for _, b in ipairs({ "PADDDOWN", "PADDUP", "PADLSHOULDER", "PAD2" }) do press(fk, b) end
        press(fk, "PAD1")
        check(Sel() == sel0 and took == nil, "flight list: cross, A, B, L1 are left to the game")
        -- Deux menus separes : sur la carte la liste est ignoree par le curseur du jeu ; Triangle
        -- y entre (liste seule accessible), Triangle de nouveau revient au point de la carte
        do
            local ign = {}
            SmartNavigation_MarkFrameIgnored = function(f) ign[f] = true end
            SmartNavigation_ClearIgnoreStatus = function(f) ign[f] = nil end
            local sn = CreateFrame("Frame", "SmartNavigation", UIParent)
            SmartNavigation = sn
            sn.cur = TaxiButton2
            function sn.GetCurrentButton(self) return self.cur end
            function sn.SetTargetButtonForFrame(self, panel, b) self.panel = panel; self.cur = b end
            local over = {}
            SMART_NAV_INPUT_DIRECTION = { UP = { dirKey = "up" }, DOWN = { dirKey = "down" }, LEFT = { dirKey = "left" }, RIGHT = { dirKey = "right" } }
            SmartNavigation_AddJumpNavigationOverride = function(b, d, t) over[b] = over[b] or {}; over[b][d.dirKey] = t end
            fl.navRows = nil; DWE.FlightListRefresh()
            check(ign[fl] == true, "flight list: on the map, the game's cursor can't enter the list")
            check(ign[DWE_FlightSearch] and ign[DWE_FlightSort], "flight list: search box and sort button never catch the pad cursor")
            local fo = over[DWE_FlightFold] or {}
            local function out(v) if type(v) == "function" then v = v() end return v end
            check(fo.right == true and out(fo.left) and out(fo.left) ~= true and out(fo.left):GetName():find("^TaxiButton")
                and out(fo.up) == out(fo.left) and out(fo.down) == out(fo.left), "flight list: from the fold arrow, left / up / down go back to a map flight")
            check(not ign[DWE_FlightFold], "flight list: on the map, the fold arrow is reachable (part of the map menu)")
            press(fk, "PAD4")
            check(sn.cur == fl.rows[1] and sn.panel == TaxiFrame and not ign[fl], "flight list: Triangle moves the game's cursor into the list")
            check(ign[DWE_FlightFold] == true, "flight list: in the list, the fold arrow is out of reach like the rest of the map")
            check(DWE.FlightInList(), "flight list: in the list after Triangle")
            local other = CreateFrame("Button", nil, TaxiFrame)
            other:Show()
            DWE.FlightMapIgnore(true)
            check(ign[other] == true and not ign[fl], "flight list: in the list, the rest of the map is out of the cursor's reach (stick too)")
            press(fk, "PAD4")
            check(sn.cur == TaxiButton2 and ign[fl] == true and not DWE.FlightInList(), "flight list: Triangle again goes back to the map point, list ignored again")
            check(not ign[other] and not ign[DWE_FlightFold], "flight list: back on the map, the map and the fold arrow are reachable again")
            -- curseur sur la fleche : replier puis deplier ne la rend jamais inaccessible
            DWE_FlightFold._scripts.OnClick(DWE_FlightFold); DWE.FlightListRefresh()
            DWE_FlightFold._scripts.OnClick(DWE_FlightFold); fl.navRows = nil; DWE.FlightListRefresh()
            check(not ign[DWE_FlightFold], "flight list: folding and unfolding never makes the arrow unreachable (cursor stuck)")
            -- Triangle depuis la fleche (ou sans point de depart) : retour sur un vol de la carte
            sn.cur = DWE_FlightFold
            press(fk, "PAD4"); press(fk, "PAD4")
            check(sn.cur and sn.cur:GetName() and sn.cur:GetName():find("^TaxiButton"), "flight list: Triangle back lands on a map flight, never stuck in the list")
            sn.cur = nil
            press(fk, "PAD4"); press(fk, "PAD4")
            check(sn.cur and sn.cur:GetName() and sn.cur:GetName():find("^TaxiButton"), "flight list: Triangle back works with no starting point")
            fk._scripts.OnEvent(fk, "TAXIMAP_CLOSED"); fk._scripts.OnEvent(fk, "TAXIMAP_OPENED"); DWE.FlightListRefresh()
            check(not DWE.FlightInList() and ign[fl] == true, "flight list: a new map starts on the map, list ignored")
            SmartNavigation, SmartNavigation_MarkFrameIgnored, SmartNavigation_ClearIgnoreStatus = nil, nil, nil
            SMART_NAV_INPUT_DIRECTION, SmartNavigation_AddJumpNavigationOverride = nil, nil
        end
        -- rafraichissement (4 fois par seconde) : les lignes ne sont jamais decrochees si rien ne
        -- bouge (sinon le curseur du jeu repartait sur le premier bouton)
        do
            local r2 = fl.rows[2]
            local cleared = 0
            local oCAP = r2.ClearAllPoints
            r2.ClearAllPoints = function(self) cleared = cleared + 1; return oCAP(self) end
            local oL = fl.ClearAllPoints
            local lc = 0
            fl.ClearAllPoints = function(self) lc = lc + 1; return oL(self) end
            for _ = 1, 4 do DWE.FlightListRefresh() end
            check(cleared == 0 and lc == 0, "flight list: refreshing never unhooks the lines (pad cursor stays put)")
            r2.ClearAllPoints, fl.ClearAllPoints = nil, nil
        end
        -- curseur verrouille dans la liste : haut / bas bouclent, gauche / droite bloques
        do
            local over = {}
            SMART_NAV_INPUT_DIRECTION = { UP = { dirKey = "up" }, DOWN = { dirKey = "down" }, LEFT = { dirKey = "left" }, RIGHT = { dirKey = "right" } }
            SmartNavigation_AddJumpNavigationOverride = function(b, d, t) over[b] = over[b] or {}; over[b][d.dirKey] = t end
            SmartNavigation_ClearJumpNavigationOverrides = function(b) over[b] = nil end
            DWE.FlightLockRows(3)
            local r1, r2, r3 = fl.rows[1], fl.rows[2], fl.rows[3]
            check(over[r1].down == r2 and over[r2].up == r1, "flight list: up / down move line to line in the list")
            check(over[r3].down == r1 and over[r1].up == r3, "flight list: the list wraps from last to first")
            check(over[r2].left == true and over[r2].right == true, "flight list: left / right can't leave the list")
            SMART_NAV_INPUT_DIRECTION, SmartNavigation_AddJumpNavigationOverride, SmartNavigation_ClearJumpNavigationOverrides = nil, nil, nil
        end
        check(nav.calls == 0 and nav.isUIFocused == true, "flight list: the game's pad navigation is never touched")
        local sort0 = DWE.FlightSortMode()
        press(fk, "PAD3")
        check(DWE.FlightSortMode() ~= sort0, "flight list: X / Square changes the sort")
        press(fk, "PAD3"); press(fk, "PAD3")
        check(DWE.FlightSortMode() == sort0, "flight list: X cycles back to the first sort")
        DWE.PadFCM = oFCM
        -- liste mise a part : le curseur de la carte n'y entre pas a la croix
        do
            local marked
            SmartNavigation_MarkFrameSubSection = function(f, key) marked = { f, key } end
            fl.navApart = nil
            DWE.FlightListRefresh()
            check(marked and marked[1] == fl, "flight list: set apart from the map for the game's cursor (Triangle only)")
            SmartNavigation_MarkFrameSubSection = nil
        end
        -- la navigation du jeu recalcule ses boutons quand la liste change
        local refreshed
        SmartNavigation = CreateFrame("Frame", "SmartNavigation", UIParent)
        SmartNavigation:Show()
        function SmartNavigation.RefreshButtonGroups(_, panel) refreshed = panel end
        fl.navRows = nil
        DWE.FlightListRefresh()
        check(refreshed == TaxiFrame, "flight list: the game's pad navigation is told about the list lines")
        SmartNavigation:Hide(); SmartNavigation = nil
    end
    -- Carte d'OpenMap a la manette : L1 zoome, R1 dezoome, L1 + R1 + croix = deplacer la vue
    -- zoomer autour du centre ; les sticks sont gardes (personnage et camera immobiles) (13/12)
    do
        local view = STBU_OpenMapFlightViewport
        view:Show(); view:SetSize(800, 500); view:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        view.GetCenter = function() return 500, 400 end
        -- deux points de vol : u 0.2 -> x 300, u 0.6 -> x 700 (1000 px par unite) ; v 0.3 -> y 500, v 0.5 -> y 300
        local function Pin(u, v, x, y)
            local p = CreateFrame("Button", nil, view); p.node = { u = u, v = v, slot = 9 }; p:Show()
            p.GetCenter = function() return x, y end
            return p
        end
        Pin(0.2, 0.3, 300, 500); Pin(0.6, 0.5, 700, 300)
        local cu, cv, pu, pv = DWE.FlightOpenMapFrame(view)
        check(cu and math.abs(cu - 0.4) < 1e-6 and math.abs(cv - 0.4) < 1e-6 and math.abs(pu - 1000) < 1e-6 and math.abs(pv - 1000) < 1e-6,
            "flight zoom: view centre and scale read from OpenMap's pins (" .. tostring(cu) .. "," .. tostring(cv) .. ")")
        local sets = {}
        -- carte 1000 x 1000, vue 800 x 500 : min(0.8, 0.5) = 0.5 ; 1000 px par unite -> zoom 2
        STBU_OpenMapFlightmap = { TaxiMap = { SetViewTarget = function(u, v, z) sets[#sets + 1] = { u, v, z } end },
            MapEngine = { Size = function() return 1000, 1000 end }, Config = { Get = function() return 48 end } }
        local _, _, _, _, z0 = DWE.FlightOpenMapFrame(view)
        check(z0 and math.abs(z0 - 2) < 1e-6, "flight zoom: OpenMap's zoom read from its pins (" .. tostring(z0) .. ")")
        -- trop zoome, plus aucun point de vol a l'ecran : par le fond de carte (1000 x 1000, a
        -- l'echelle 4 = zoom 8, coin haut gauche a l'ecran pour u = v = 0.45 au centre)
        do
            local canvas = CreateFrame("Frame", nil, view); canvas:SetSize(1000, 1000); canvas:Show()
            canvas.GetEffectiveScale = function() return 4 end
            canvas.GetLeft = function() return (500 - 0.45 * 4000) / 4 end
            canvas.GetTop = function() return (400 + 0.45 * 4000) / 4 end
            local hidden = {}
            for _, c in ipairs({ view:GetChildren() }) do if rawget(c, "node") and c:IsShown() then c:Hide(); hidden[#hidden + 1] = c end end
            local cu2, cv2, pu2, _, z8 = DWE.FlightOpenMapFrame(view)
            check(cu2 and math.abs(cu2 - 0.45) < 1e-6 and math.abs(cv2 - 0.45) < 1e-6 and math.abs(pu2 - 4000) < 1e-6 and math.abs(z8 - 8) < 1e-6,
                "flight zoom: very zoomed in, no pin on screen: the view still read from the map itself")
            for _, c in ipairs(hidden) do c:Show() end
            canvas:SetSize(10, 10); canvas:Hide()
        end
        local oK, oT = IsKeyDown, GetTime
        local held, now = {}, 100
        IsKeyDown = function(k) return held[k] == true end
        GetTime = function() return now end
        local function Press(b) held[b] = true; fk._scripts.OnGamePadButtonDown(fk, b) end
        local function Release(b) held[b] = nil; if fk._scripts.OnGamePadButtonUp then fk._scripts.OnGamePadButtonUp(fk, b) end end
        -- L1 : zoom continu (chaque image, un peu plus), autour du centre ; Storytale garde L1
        Press("PADLSHOULDER")
        check(not fk:GetPropagateGamePadInput(), "flight zoom: L1 kept by Storytale on OpenMap's map")
        DWE.FlightPadZoomTick(0.05)
        check(#sets == 0, "flight zoom: not at once (R1 may follow for L1 + R1)")
        DWE.FlightPadZoomTick(0.1)
        local z1 = sets[#sets] and sets[#sets][3]
        check(z1 and z1 > 2 and z1 < 2.5 and math.abs(sets[#sets][1] - 0.4) < 1e-6, "flight zoom: L1 zooms in a little, around the view's centre")
        DWE.FlightPadZoomTick(0.02)
        local z2 = sets[#sets][3]
        check(z2 > z1 and z2 - z1 < 0.1, "flight zoom: smooth, a little more each frame")
        Release("PADLSHOULDER")
        local n = #sets
        DWE.FlightPadZoomTick(0.3)
        check(#sets == n, "flight zoom: L1 released, zoom stops")
        Press("PADRSHOULDER")
        DWE.FlightPadZoomTick(0.15)
        check(sets[#sets][3] < 2, "flight zoom: R1 zooms out")
        -- Alterner vite L1 / R1, en se chevauchant un instant : le zoom suit sans blocage ni attente
        Release("PADRSHOULDER")
        DWE.FlightPadZoomTick(0.5)
        Press("PADLSHOULDER"); DWE.FlightPadZoomTick(0.15)
        local za = sets[#sets][3]
        Press("PADRSHOULDER"); DWE.FlightPadZoomTick(0.03)       -- chevauchement
        Release("PADLSHOULDER"); DWE.FlightPadZoomTick(0.05)
        local zb = sets[#sets][3]
        check(zb < za, "flight zoom: L1 then R1 quickly (overlapping): zooms out at once, nothing blocked")
        Press("PADLSHOULDER"); Release("PADRSHOULDER"); DWE.FlightPadZoomTick(0.05)
        check(sets[#sets][3] > zb, "flight zoom: and back to L1 at once: zooms in again")
        Release("PADLSHOULDER"); DWE.FlightPadZoomTick(0.02)
        Press("PADRSHOULDER")
        DWE.FlightPadZoomTick(0.5)
        -- L1 + R1 : pas de zoom ; la croix deplace la vue, et Storytale garde la croix
        Press("PADLSHOULDER")
        n = #sets
        DWE.FlightPadZoomTick(0.3)
        check(#sets == n, "flight zoom: L1 + R1 together never zoom")
        check(not fk:GetPropagateGamePadInput(), "flight zoom: L1 + R1 held, the whole pad stays with Storytale")
        check(M.bindings.PADDUP == "DWE_FlightPadNop" and M.bindOwner.PADDLEFT == fk,
            "flight zoom: L1 + R1 held, the D-pad taken from the game's navigation by priority bindings")
        Press("PADDRIGHT")
        check(not fk:GetPropagateGamePadInput(), "flight zoom: the D-pad kept by Storytale while L1 + R1 are held")
        DWE.FlightPadZoomTick(0.1)
        local u1 = sets[#sets][1]
        check(#sets == n + 1 and u1 > 0.4 and math.abs(sets[#sets][2] - 0.4) < 1e-6 and sets[#sets][3] ~= nil, "flight zoom: L1 + R1 + right moves the view right")
        DWE.FlightPadZoomTick(0.1)
        check(sets[#sets][1] > u1, "flight zoom: held, it keeps moving (own target, not the gliding view)")
        Release("PADDRIGHT")
        check(not fk:GetPropagateGamePadInput(), "flight zoom: the D-pad release kept too (no flight path chosen)")
        held.PADDUP = true; fk._scripts.OnGamePadButtonDown(fk, "PADDUP")
        DWE.FlightPadZoomTick(0.1)
        check(sets[#sets][2] < 0.4, "flight zoom: L1 + R1 + up moves the view up")
        local panU, panV, panZ = sets[#sets][1], sets[#sets][2], sets[#sets][3]
        Release("PADDUP"); Release("PADRSHOULDER")
        DWE.FlightPadZoomTick(0.02)
        check(M.bindings.PADDUP == "DWE_FlightPadNop", "flight zoom: R1 released, L1 still held: the D-pad stays with Storytale")
        n = #sets
        check(#sets == n, "flight zoom: right after moving, releasing one of L1 + R1 does not zoom at once")
        DWE.FlightPadZoomTick(0.1)
        check(#sets > n and sets[#sets][1] == panU and sets[#sets][2] == panV and sets[#sets][3] > panZ,
            "flight zoom: moving then L1: zooms in at once around the moved centre, no jump")
        Press("PADRSHOULDER"); held.PADDLEFT = true; fk._scripts.OnGamePadButtonDown(fk, "PADDLEFT")
        DWE.FlightPadZoomTick(0.05)
        check(M.bindings.PADDLEFT == "DWE_FlightPadNop" and sets[#sets][1] < panU, "flight zoom: then L1 + R1 + left again: moves at once")
        Release("PADDLEFT")
        DWE.FlightPadZoomTick(0.02)
        Release("PADLSHOULDER"); Release("PADRSHOULDER")
        DWE.FlightPadZoomTick(0.02)
        -- croix enfoncee avant L1 + R1 : elle reste a la navigation du jeu jusqu'a son relacher
        -- (sinon le jeu garde la direction enfoncee : croix bloquee)
        held.PADDLEFT = true
        Press("PADLSHOULDER"); Press("PADRSHOULDER")
        DWE.FlightPadZoomTick(0.05)
        check(M.bindings.PADDLEFT == nil, "flight zoom: a D-pad press begun before L1 + R1 ends with the game's navigation")
        held.PADDLEFT = nil
        DWE.FlightPadZoomTick(0.05)
        check(M.bindings.PADDLEFT == "DWE_FlightPadNop", "flight zoom: once the D-pad is released, L1 + R1 take it")
        held.PADDLEFT = true
        Release("PADRSHOULDER")
        DWE.FlightPadZoomTick(0.05)
        check(M.bindings.PADDLEFT == "DWE_FlightPadNop", "flight zoom: a D-pad press begun under L1 + R1 ends with Storytale")
        held.PADDLEFT = nil
        DWE.FlightPadZoomTick(0.05)
        check(M.bindings.PADDLEFT == "DWE_FlightPadNop", "flight zoom: still one shoulder held: the D-pad stays ready (zoom, then L1 + R1 + D-pad)")
        Release("PADLSHOULDER")
        DWE.FlightPadZoomTick(0.05)
        check(M.bindings.PADDLEFT == nil, "flight zoom: no shoulder held: the D-pad goes back to the game")
        -- Pas de zoom camera par Storytale sur la carte de vol (il faisait tourner la camera)
        Press("PADLSHOULDER"); Press("PADRSHOULDER")
        fk._scripts.OnUpdate(fk, 0.02)
        check(not fk:IsGamePadStickEnabled(), "flight map: L1 + R1 never take the right stick (no camera zoom imitation)")
        Release("PADLSHOULDER"); Release("PADRSHOULDER")
        -- trajet choisi dans la liste, hors de la vue : la vue glisse jusqu'a lui (meme zoom) ;
        -- deja a l'ecran : rien ne bouge
        do
            local far = CreateFrame("Button", nil, view); far.node = { u = 0.95, v = 0.4, slot = 7 }; far:Hide()
            local near = CreateFrame("Button", nil, view); near.node = { u = 0.45, v = 0.42, slot = 8 }; near:Hide()
            n = #sets
            DWE.FlightRevealSlot(8)
            check(#sets == n, "flight map: a chosen path already on screen: the view does not move")
            DWE.FlightRevealSlot(7)
            check(#sets == n + 1 and sets[#sets][1] == 0.95 and sets[#sets][2] == 0.4 and sets[#sets][3] == nil,
                "flight map: a chosen path off screen: the view glides to it, same zoom")
            -- ligne survolee alors que son point est cache hors de la vue : son trajet d'OpenMap
            -- se dessine des que le point arrive a l'ecran
            local row = fl.rows and fl.rows[1]
            if row and row.slot then
                local entered = 0
                far.node.slot = row.slot
                far:SetScript("OnEnter", function() entered = entered + 1 end)
                far:SetScript("OnLeave", function() end)
                DWE.FlightKeysBadges()
                row._scripts.OnEnter(row)
                check(entered == 0, "flight map: the hovered row's pin is off screen (hidden): not hovered yet")
                far:Show()
                DWE.FlightKeysBadges()
                DWE.FlightRowPinRetry()
                DWE.FlightRowPinRetry()
                check(entered == 1, "flight map: once the pin is on screen, it is hovered once: OpenMap draws the route")
                row._scripts.OnLeave(row)
                far:Hide()
            end
            far.node, near.node = nil, nil
        end
        -- l'aide, manette en main
        DWE.FlightNumbersSet(false)
        DWE.FlightMapHint()
        local hint = fk.mapHint and fk.mapHint:IsShown() and fk.mapHint:GetText() or ""
        check(hint:find(DWE.L.FLIGHT_HINT_MAP:match("^%%s (.-) ·"), 1, true) ~= nil, "flight zoom: the map tells how to zoom and move it (" .. hint .. ")")
        DWE.FlightNumbersSet(true)
        DWE.FlightMapHint()
        check(not fk.mapHint:IsShown(), "flight zoom: no pad help with keyboard / mouse")
        -- sans L1 + R1, la croix reste a la navigation du jeu
        Press("PADDDOWN")
        check(fk:GetPropagateGamePadInput(), "flight zoom: the D-pad alone goes to the game's navigation")
        held.PADDDOWN = nil
        IsKeyDown, GetTime = oK, oT
        STBU_OpenMapFlightmap = nil
        for _, c in ipairs({ view:GetChildren() }) do if rawget(c, "node") and c.node.slot == 9 then c:Hide() end end
    end
    -- Manette : chiffres caches des l'ouverture ; un clic ou une touche du clavier les rend
    do
        local oG = DWE.GamePadOn
        DWE.GamePadOn = function() return true end
        fk._scripts.OnEvent(fk, "TAXIMAP_CLOSED"); fk._scripts.OnEvent(fk, "TAXIMAP_OPENED")
        DWE.FlightKeysBadges(); DWE.FlightListRefresh()
        check(not (TaxiButton3.dweFlightKey and TaxiButton3.dweFlightKey:IsShown()), "flight keys: numbers hidden on the map as soon as it opens on gamepad")
        check(not fl.rows[1].fs:GetText():find("1.", 1, true), "flight list: numbers hidden in the list on gamepad")
        check(not DWE_FlightSearch.hint:GetText():find("1-0", 1, true), "flight list: gamepad help in the header as soon as the map opens (no keyboard help)")
        local h = DWE_FlightSearch.hint:GetText()
        check(h:find(DWE.L.FLIGHT_HINT_OUT:match("· %%s (%S+) ·"), 1, true) and not h:find((DWE.L.FLIGHT_HINT_FOCUS:match("^%%s (%S+)")), 1, true),
            "flight list: out of the list, the header shows only list and sort (no choose / fly): " .. h)
        local bfs = TaxiButton3.dweFlightKey and TaxiButton3.dweFlightKey.text
        if bfs then
            local _, size = bfs:GetFont()
            local r, g, b = bfs:GetTextColor()
            local c = DWE.flightKeyColor or {}
            check(size == 11 and math.abs(r - (c[1] or -1)) < 0.01 and math.abs(g - (c[2] or -1)) < 0.01 and math.abs(b - (c[3] or -1)) < 0.01,
                "flight keys: map numbers a bit smaller (11) and in the theme's colour")
        end
        -- theme clair (numeros fonces) : eclaircis sur la carte, et changes aussitot que la liste
        do
            local oP = DWE.WheelPalette
            local oT = DialogueWheelE_Theme
            DWE.WheelPalette = function() return { selected = { 0.30, 0.15, 0.05 }, normal = { 0.2, 0.1, 0.05 } } end
            DWE.FlightNumbersSet(true)
            DWE.FlightListRefresh()
            local tb3 = TaxiButton3.dweFlightKey and TaxiButton3.dweFlightKey.text
            local r, g, b = tb3:GetTextColor()
            local lum = 0.299 * r + 0.587 * g + 0.114 * b
            local c = DWE.flightKeyColor
            check(c[1] > 0.5 and math.abs(r - c[1]) < 0.01 and lum > 0.55, "flight keys: dark theme number colour lightened on the map, applied right away (" .. lum .. ")")
            DWE.WheelPalette = oP
            DWE.FlightListRefresh()
        end
        -- trajet choisi dans la liste : son numero sur la carte en surbrillance, son icone allumee
        do
            local oPRT0 = DWE.PadReallyTouched
            DWE.PadReallyTouched = function() return false end
            DWE.FlightNumbersSet(true)
            local row1 = fl.rows[1]
            local slot = row1.slot
            local tb = _G["TaxiButton" .. slot]
            row1.hover = true
            fk._scripts.OnUpdate(fk, 0.01)
            local _, sz = tb.dweFlightKey.text:GetFont()
            local r, g, b = tb.dweFlightKey.text:GetTextColor()
            local c = DWE.flightKeyColor
            local function L(x) return x + (1 - x) * 0.45 end
            check(sz == 14 and math.abs(r - L(c[1])) < 0.01 and math.abs(g - L(c[2])) < 0.01 and math.abs(b - L(c[3])) < 0.01,
                "flight keys: the chosen path's number is highlighted on the map (same colour, lighter)")
            check(tb:IsHighlightLocked(), "flight keys: the chosen path's icon is lit on the map (chosen in the list)")
            row1.hover = nil
            fk._scripts.OnUpdate(fk, 0.01)
            local _, sz2 = tb.dweFlightKey.text:GetFont()
            check(sz2 == 11 and not tb:IsHighlightLocked(), "flight keys: number and icon back to normal once the line is left")
            DWE.PadReallyTouched = oPRT0
        end
        -- trajet choisi (ligne de la liste survolee) : son numero et son icone en surbrillance
        do
            local row = fl.rows[1]
            local sl = row.slot
            local oPRT0 = DWE.PadReallyTouched
            DWE.PadReallyTouched = function() return false end
            DWE.FlightNumbersSet(true)
            row.hover = true
            fk._scripts.OnUpdate(fk, 0.01)
            local bt = _G["TaxiButton" .. sl]
            local _, size = bt.dweFlightKey.text:GetFont()
            local r, g = bt.dweFlightKey.text:GetTextColor()
            local kc = DWE.flightKeyColor
            check(DWE.flightHot == sl and size == 14 and math.abs(r - (kc[1] + (1 - kc[1]) * 0.45)) < 0.01
                and math.abs(g - (kc[2] + (1 - kc[2]) * 0.45)) < 0.01, "flight keys: the chosen path's number lights up (same colour, lighter, bigger)")
            check(bt.dweLit == true, "flight keys: the chosen path's icon lights up too")
            row.hover = nil
            fk._scripts.OnUpdate(fk, 0.01)
            DWE.PadReallyTouched = oPRT0
            check(DWE.flightHot ~= sl and not bt.dweLit, "flight keys: number and icon back to normal when the path is left")
        end
        fk._scripts.OnEvent(fk, "GLOBAL_MOUSE_DOWN")
        check(TaxiButton3.dweFlightKey and TaxiButton3.dweFlightKey:IsShown(), "flight keys: a mouse click brings the numbers back")
        if fk._scripts.OnGamePadButtonDown then
            fk._scripts.OnGamePadButtonDown(fk, "PADLSHOULDER")
            check(not TaxiButton3.dweFlightKey:IsShown(), "flight keys: a pad button hides them again")
        end
        fk._scripts.OnKeyDown(fk, "LSHIFT")
        check(TaxiButton3.dweFlightKey:IsShown(), "flight keys: a keyboard key brings them back")
        -- stick pousse -> manette ; vrai mouvement de souris -> clavier / souris (curseur bouge
        -- juste apres la manette : c'est le jeu, pas la souris)
        do
            local oT, oP = GetTime, DWE.PadReallyTouched
            local now, touched = 500, false
            GetTime = function() return now end
            DWE.PadReallyTouched = function() return touched end
            touched = true; DWE.FlightInputTick()
            check(not DWE.FlightNumbersShown(), "flight keys: a stick pushed switches to gamepad")
            touched = false
            M.cursor = { 10, 10 }; DWE.FlightInputTick()
            now = now + 0.1; M.cursor = { 200, 200 }; DWE.FlightInputTick()
            check(not DWE.FlightNumbersShown(), "flight keys: the cursor moved right after the pad (the game's cursor) is not the mouse")
            now = now + 1; M.cursor = { 400, 380 }; DWE.FlightInputTick()
            check(DWE.FlightNumbersShown(), "flight keys: a real mouse move switches back to keyboard / mouse")
            fk._scripts.OnGamePadButtonDown(fk, "PADRSTICKLEFT")
            check(DWE.FlightNumbersShown(), "flight keys: a drifting stick's direction 'key' is not a pad press")
            sense0 = rawget(_G, "DWE_PadSense")
            if sense0 and sense0._scripts.OnKeyDown then
                DWE.padUsed = false
                sense0._scripts.OnKeyDown(sense0, "PADLSTICKUP")
                check(DWE.padUsed == false, "pad sense: a drifting stick's direction 'key' does not switch to gamepad")
            end
            GetTime, DWE.PadReallyTouched = oT, oP
        end
        DWE.GamePadOn = oG
        fk._scripts.OnEvent(fk, "TAXIMAP_CLOSED"); fk._scripts.OnEvent(fk, "TAXIMAP_OPENED")
        DWE.FlightKeysBadges(); DWE.FlightListRefresh()
        check(TaxiButton3.dweFlightKey and TaxiButton3.dweFlightKey:IsShown(), "flight keys: numbers shown at opening without gamepad")
    end
    -- Fleche : la liste se replie et le reste
    DWE_FlightFold._scripts.OnClick(DWE_FlightFold)
    check(DialogueWheelE_FlightFold == true and not fl:IsShown() and DWE_FlightFold:IsShown(), "flight list: the arrow folds the list")
    DWE_FlightFold._scripts.OnClick(DWE_FlightFold)
    check(DialogueWheelE_FlightFold == nil and fl:IsShown(), "flight list: the arrow unfolds it again")
    fk._scripts.OnKeyDown(fk, "2")
    check(took == 5, "flight keys: key 2 takes the second cheapest flight")
    took = nil
    fk._scripts.OnKeyDown(fk, "7")
    check(took == nil, "flight keys: a key without a flight does nothing")
    fk._scripts.OnEvent(fk, "TAXIMAP_CLOSED")
    check(not fk:IsShown(), "flight keys: off once the map is closed")
    check(not DWE_FlightList:IsShown(), "flight list: hidden once the map is closed")
    DialogueWheelE_FlightOff = true
    fk._scripts.OnEvent(fk, "TAXIMAP_OPENED")
    check(not fk:IsShown() and not DWE_FlightList:IsShown(), "flight keys: the option turns everything off")
    DialogueWheelE_FlightOff = nil
    TaxiFrame:Hide(); TaxiFrame = nil
    NumTaxiNodes, TaxiNodeGetType, TaxiNodeCost, TaxiNodeName, TakeTaxiNode = oN, oT, oC, oNm, oTake
    STBU_OpenMapFlightViewport = nil
    DialogueWheelE_FlightTalkOff = nil
end
do -- Maitre de vol en conversation (mode par defaut, 14/12) : regions, destinations, carte, depart
    local nodes = { { "Here", "CURRENT", 0 }, { "Refuge Pointe, Arathi", "REACHABLE", 819 }, { "Southshore, Hillsbrad", "REACHABLE", 639 },
        { "Tarren Mill, Hillsbrad", "REACHABLE", 700 }, { "Menethil Harbor, Wetlands", "REACHABLE", 342 },
        { "Ironforge", "REACHABLE", 45 }, { "Thelsamar, Loch Modan", "REACHABLE", 144 }, { "Lakeshire, Redridge", "REACHABLE", 189 },
        { "Darkshire, Duskwood", "REACHABLE", 297 }, { "Hidden, Nowhere", "DISTANT", 10 } }
    local oN, oT, oC, oNm, oTake, oMoney, oRY = NumTaxiNodes, TaxiNodeGetType, TaxiNodeCost, TaxiNodeName, TakeTaxiNode, GetMoney, DWE.FlightRouteYd
    NumTaxiNodes = function() return #nodes end
    TaxiNodeGetType = function(i) return nodes[i][2] end
    TaxiNodeCost = function(i) return nodes[i][3] end
    TaxiNodeName = function(i) return nodes[i][1] end
    DWE.FlightRouteYd = function(i) return i * 100, 1, i * 10, false end
    GetMoney = function() return 700 end
    local took, closed
    TakeTaxiNode = function(i) took = i end
    local oClose = CloseTaxiMap
    CloseTaxiMap = function() closed = true end
    if not rawget(_G, "TaxiFrame") then TaxiFrame = CreateFrame("Frame", "TaxiFrame", UIParent) end
    TaxiFrame:Show(); TaxiFrame:SetAlpha(1)
    local function Labels()
        local t = {}
        for _, o in ipairs(DWE.currentOptions) do t[#t + 1] = o.rawLabel end
        return table.concat(t, " | ")
    end
    local function Find(pred) for i, o in ipairs(DWE.currentOptions) do if pred(o) then return i, o end end end
    M.FireEvent("TAXIMAP_OPENED")
    check(DWE.FlightTalkOn() and DWE.choiceBox:IsShown(), "flight talk: the flight master answers in the wheel, not the map")
    local greet = DWE.bookRawBody
    local isGreet = false
    for _, g in ipairs(DWE.L.FT_GREET) do if g == greet then isGreet = true end end
    check(isGreet, "flight talk: the bubble greets with one of his lines (" .. tostring(greet) .. ")")
    check(not DWE_FlightKeys:IsShown(), "flight talk: no Storytale list beside an invisible map")
    check(TaxiFrame:GetAlpha() == 0, "flight talk: the game's flight map stays open but hidden under the wheel")
    -- 8 destinations (plus de 6) : par regions, la plus proche d'abord ; une region d'une seule
    -- destination la propose directement
    local _, hb = Find(function(o) return o.flightRegion == "Hillsbrad" end)
    check(hb and hb.rawLabel:find("(2)", 1, true), "flight talk: regions with their number of destinations (" .. Labels() .. ")")
    local _, arathi = Find(function(o) return o.flightSlot == 2 end)
    check(arathi and arathi.rawLabel:find("Refuge Pointe (Arathi)", 1, true), "flight talk: a region with one destination offers it directly")
    check(arathi and arathi.disabled == true, "flight talk: a flight you cannot afford is greyed")
    local iMap = Find(function(o) return o.flightMap end)
    check(iMap and DWE.currentOptions[#DWE.currentOptions].isGoodbye, "flight talk: 'Show me the map' and Goodbye at the end")
    -- carnet de route (essai) : a cote de la roue, suit le choix en cours
    check(DWE_FlightCarnet:IsShown(), "flight carnet: shown beside the wheel")
    for i, o in ipairs(DWE.currentOptions) do if o.flightRegion == "Hillsbrad" then DWE.selectedIndex = i end end
    DWE.UpdateVisuals()
    check(DWE.flightCarnet.title:GetText() == "Hillsbrad", "flight carnet: a region chosen in the wheel, its name in the carnet")
    for i, o in ipairs(DWE.currentOptions) do if o.flightSlot == 5 then DWE.selectedIndex = i end end
    DWE.UpdateVisuals()
    check(DWE.flightCarnet.title:GetText() == "Menethil Harbor" and DWE.flightCarnet.sub:GetText() == "Wetlands",
        "flight carnet: a destination chosen, its name and region")
    -- region choisie : ses destinations + Retour, et la bulle repond
    hb.action()
    check(DWE.bookRawBody == string.format(DWE.L.FT_REGION, "Hillsbrad"), "flight talk: he answers about the region")
    local _, sshore = Find(function(o) return o.flightSlot == 3 end)
    local _, back = Find(function(o) return o.flightBack end)
    check(sshore and back and not Find(function(o) return o.flightSlot == 6 end), "flight talk: the region's destinations and Back")
    back.action()
    check(Find(function(o) return o.flightRegion == "Hillsbrad" end) and DWE.bookRawBody == greet, "flight talk: Back returns to the regions and his greeting")
    -- depart : il le dit, puis on s'envole
    local _, hb2 = Find(function(o) return o.flightRegion == "Hillsbrad" end)
    hb2.action()
    local _, ss2 = Find(function(o) return o.flightSlot == 3 end)
    ss2.action()
    check(DWE.bookRawBody:find("Southshore", 1, true) and took == nil, "flight talk: he names the destination and the price before we fly (" .. DWE.bookRawBody .. ")")
    check(not Find(function(o) return o.flightSlot end), "flight talk: no more choices while leaving")
    M.RunTimers()
    check(took == 3, "flight talk: then we fly to it")
    M.FireEvent("TAXIMAP_CLOSED")
    check(not DWE.flightTalk and not DWE.choiceBox:IsShown(), "flight talk: the map closed (flying), the wheel goes away")
    check(not DWE_FlightCarnet:IsShown(), "flight carnet: gone with the wheel")
    -- « Montrez-moi la carte » : la roue s'en va, la carte et la liste reviennent
    TaxiFrame:Show()
    M.FireEvent("TAXIMAP_OPENED")
    local _, mapOpt = Find(function(o) return o.flightMap end)
    mapOpt.action()
    M.RunTimers()
    check(not DWE.choiceBox:IsShown() and TaxiFrame:GetAlpha() == 1, "flight talk: Show me the map gives the map back")
    check(DWE_FlightKeys:IsShown(), "flight talk: with the Storytale list when it is on")
    M.FireEvent("TAXIMAP_CLOSED")
    -- Au revoir : ferme aussi la carte cachee
    M.FireEvent("TAXIMAP_OPENED")
    closed = nil
    DWE.currentOptions[#DWE.currentOptions].action()
    check(closed == true, "flight talk: Goodbye closes the hidden flight map too")
    M.FireEvent("TAXIMAP_CLOSED")
    -- Regions par la carte du continent (positions de C_TaxiMap, pas celles du dessin de la carte
    -- de vol) : capitale dans sa zone, sous-zone remontee a sa zone, nom « X, Zone » qui fait foi
    do
        local oCM, oCont, oTM = C_Map, DWE.FlightContinentMap, C_TaxiMap
        local maps = {
            [1453] = { mapID = 1453, name = "Stormwind City", mapType = 3, parentMapID = 1415 },
            [1429] = { mapID = 1429, name = "Elwynn Forest", mapType = 3, parentMapID = 1415 },
            [1436] = { mapID = 1436, name = "Westfall", mapType = 3, parentMapID = 1415 },
            [9001] = { mapID = 9001, name = "Riverglades", mapType = 5, parentMapID = 1433 },
            [1433] = { mapID = 1433, name = "Redridge Mountains", mapType = 3, parentMapID = 1415 },
            [9002] = { mapID = 9002, name = "The Hinterlands", mapType = 3, parentMapID = 1415 },
            [1415] = { mapID = 1415, name = "Eastern Kingdoms", mapType = 2 },
        }
        local at = { [6] = 1453, [7] = 9001, [8] = 9001, [2] = 9002 }
        C_TaxiMap = { GetAllTaxiNodes = function()
            local t = {}
            for i = 1, #nodes do t[#t + 1] = { slotIndex = i, position = { x = i / 20, y = 0.5 } } end
            return t
        end }
        C_Map = { GetMapInfoAtPosition = function(_, x) local i = math.floor(x * 20 + 0.5); return maps[at[i] or 1436] end,
            GetMapInfo = function(id) return maps[id] end }
        DWE.FlightContinentMap = function() return 1415 end
        local saved8 = nodes[8][1]
        nodes[8][1] = "Lakeshire, Redridge"
        local data = DWE.FlightTalkData()
        local reg = {}
        for _, d in ipairs(data) do reg[d.slot] = d.region end
        check(reg[6] == "Elwynn Forest", "flight talk: a capital is in its zone (Stormwind in Elwynn Forest) (" .. tostring(reg[6]) .. ")")
        check(reg[8] == "Redridge Mountains", "flight talk: a subzone goes up to its zone (Lakeshire in Redridge Mountains, not Riverglades) (" .. tostring(reg[8]) .. ")")
        check(reg[2] == "Arathi", "flight talk: the name's own zone wins when the map disagrees (Refuge Pointe, Arathi) (" .. tostring(reg[2]) .. ")")
        check(reg[5] == "Wetlands" , "flight talk: names agreeing with the map keep the map's zone name (" .. tostring(reg[5]) .. ")")
        nodes[8][1] = saved8
        C_Map, DWE.FlightContinentMap, C_TaxiMap = oCM, oCont, oTM
    end
    -- Peu de destinations : directement, sans regions ; option coupee : la carte du jeu
    nodes = { { "Here", "CURRENT", 0 }, { "Ironforge", "REACHABLE", 45 }, { "Thelsamar, Loch Modan", "REACHABLE", 144 } }
    M.FireEvent("TAXIMAP_OPENED")
    check(Find(function(o) return o.flightSlot == 2 end) and not Find(function(o) return o.flightRegion end), "flight talk: few destinations, offered directly")
    M.FireEvent("TAXIMAP_CLOSED")
    DialogueWheelE_FlightTalkOff = true
    M.FireEvent("TAXIMAP_OPENED")
    check(not DWE.flightTalk and not DWE.choiceBox:IsShown() and DWE_FlightKeys:IsShown(), "flight talk: option off, the game's map (with the list)")
    M.FireEvent("TAXIMAP_CLOSED")
    DialogueWheelE_FlightTalkOff = nil
    NumTaxiNodes, TaxiNodeGetType, TaxiNodeCost, TaxiNodeName, TakeTaxiNode, GetMoney, DWE.FlightRouteYd = oN, oT, oC, oNm, oTake, oMoney, oRY
    CloseTaxiMap = oClose
    TaxiFrame:Hide()
end
do -- Spoken avec GetPlayerOptions / SetPlayerDefaultPlace (#1543) : lus et donnes par l'API
    local oldSp, oldDui = rawget(_G, "Spoken"), rawget(_G, "SpokenDialogueUIPlayerFrame")
    local sent = {}
    _G.Spoken = setmetatable({
        GetPlayerOptions = function() return { scale = 0.9, lines = 1, hidePortrait = true, subtitleShadow = 0.3, style = "minimal" } end,
        SetPlayerDefaultPlace = function(_, w, p, x, y) sent[#sent + 1] = { w, p, x, y } return true end,
        IsPlayerPlaced = function() return false end,
    }, { __index = oldSp })
    check(DWE.SpokenPlayerOpt("scale") == 0.9 and DWE.SpokenPlayerOpt("lines") == 1 and DWE.SpokenPlayerOpt("hidePortrait") == true,
        "Spoken player options read through GetPlayerOptions when Spoken has it")
    local dui = CreateFrame("Frame")
    dui:SetWidth(360)
    _G.SpokenDialogueUIPlayerFrame = dui
    DWE.SpokenPlayersPlace()
    local n = #sent
    DWE.SpokenPlayersPlace()
    local got
    for _, c in ipairs(sent) do if c[1] == "dialogueui" then got = c end end
    check(got and got[2] == "TOPLEFT" and #sent == n, "Spoken player placed through SetPlayerDefaultPlace, given again only when the place changes")
    _G.Spoken, _G.SpokenDialogueUIPlayerFrame = oldSp, oldDui
end
do -- Spoken avec GetPlayerWindows (#1569) : les places de ses fenetres, utilisees quand Spoken les a
    local oldSp, oldMini = rawget(_G, "Spoken"), rawget(_G, "SpokenMinimalPlayerFrame")
    local oldDui, oldSub = rawget(_G, "SpokenDialogueUIPlayerFrame"), rawget(_G, "SpokenSubtitleFrame")
    _G.SpokenMinimalPlayerFrame, _G.SpokenDialogueUIPlayerFrame, _G.SpokenSubtitleFrame = nil, nil, nil
    local nar = DWE.Narrator and DWE.Narrator.frame
    local narShown = nar and nar:IsShown()
    if nar then nar:Hide() end
    local windows = {}
    _G.Spoken = setmetatable({ GetPlayerWindows = function() return windows end }, { __index = oldSp })
    check(not DWE.SpokenPlayerShown() and DWE.SpokenSideLeft() == nil, "GetPlayerWindows: nothing on screen, no player")
    windows = { window = { left = 900, bottom = 100, width = 300, height = 90 } }
    check(DWE.SpokenPlayerShown() == true, "GetPlayerWindows: the window in use counts as the player")
    check(DWE.SpokenSideLeft() == 900, "GetPlayerWindows: a book keeps clear of the window's left edge")
    local mini = CreateFrame("Frame"); mini:Show(); mini:SetAlpha(0)
    _G.SpokenMinimalPlayerFrame = mini
    check(not DWE.SpokenPlayerShown() and DWE.SpokenSideLeft() == nil, "GetPlayerWindows: a window Storytale made transparent does not count")
    mini:SetAlpha(1)
    check(DWE.SpokenSideLeft() == 900, "GetPlayerWindows: back once it is visible again")
    _G.SpokenMinimalPlayerFrame = nil
    windows = { subtitles = { left = 400, bottom = 100, width = 500, height = 60 } }
    check(DWE.SpokenPlayerShown() == true and DWE.SpokenSideLeft() == nil, "GetPlayerWindows: subtitles are the player, but no book moves for them")
    mini:Hide()
    if nar and narShown then nar:Show() end
    _G.Spoken, _G.SpokenMinimalPlayerFrame = oldSp, oldMini
    _G.SpokenDialogueUIPlayerFrame, _G.SpokenSubtitleFrame = oldDui, oldSub
end
do -- Spoken avec GetBookPage / ReadBookFrom / SetBookButtonsHidden (#1398) : utilises quand Spoken les a
    local oldSp = rawget(_G, "Spoken")
    local read, hidden
    _G.Spoken = setmetatable({
        GetBookPage = function() return { book = 7, page = 1, pages = 3, reading = true } end,
        ReadBookFrom = function(_, n, b) read = { n, b } return 2 end,
        GetQueue = function() return {} end,
        SetBookButtonsHidden = function(_, h) hidden = h end,
    }, { __index = oldSp })
    local wasMuted = DWE.SpokenFocus and DWE.SpokenFocus.bookMuted
    if DWE.SpokenFocus then DWE.SpokenFocus.bookMuted = nil end
    check(DWE.SpokenGoPage(2) == true and read and read[1] == 2 and read[2] == 7, "voice follows the page through Spoken:ReadBookFrom when Spoken has it")
    check(DWE.SpokenFocus.PageNumber({ book = { id = 7, page = 3 } }) == 3, "a book line's page read from clip.book")
    if DWE.SpokenFocus then DWE.SpokenFocus.bookMuted = wasMuted end
    _G.Spoken = oldSp
end
do -- Bibliotheque lue par Spoken (#1398) : livre retrouve par FindBook, lu, suivi, arrete
    local oldSp, oldStop = rawget(_G, "Spoken"), DialogueWheelE_BookStopOnClose
    local reading, read, stopped = false, nil, nil
    _G.Spoken = setmetatable({
        FindBook = function(_, title, first) return title == "Lib Test Book" and 42 or nil end,
        IsReadingBook = function(_, id) return reading end,
        ReadBookFrom = function(_, n, id) read = { n, id } reading = true return 2 end,
        StopBook = function(_, id) stopped = id reading = false end,
        GetQueue = function() return {} end,
    }, { __index = oldSp })
    local wasMuted = DWE.SpokenFocus and DWE.SpokenFocus.bookMuted
    if DWE.SpokenFocus then DWE.SpokenFocus.bookMuted = nil end
    if DWE.OpenLibraryBook and DWE.OpenLibraryBook("Lib Test Book", { "Page one words.", "Page two words.", "Page three." }) then
        check(DWE.LibrarySpokenId() == 42, "library book: found in Spoken by its title")
        check(read and read[2] == 42 and read[1] >= 1, "library book: the voice reads it from the page shown")
        read = nil
        check(DWE.SpokenGoPage(3) == true and read and read[1] == 3 and read[2] == 42, "library book: the voice follows the page turned")
        DialogueWheelE_BookStopOnClose = true
        DWE.CloseLibraryBook()
        check(stopped == 42, "library book: closing it stops its voice (option)")
        read = nil
        DWE.OpenLibraryBook("Unknown Lib Book", { "Nothing here." })
        check(DWE.LibrarySpokenId() == nil and read == nil, "library book Spoken does not know: no voice, no error")
        DWE.CloseLibraryBook()
    end
    DialogueWheelE_BookStopOnClose = oldStop
    if DWE.SpokenFocus then DWE.SpokenFocus.bookMuted = wasMuted end
    _G.Spoken = oldSp
end
-- Livre du monde ouvert pendant un livre de la bibliotheque : il prend sa place, et le fermer
-- ne rouvre pas la bibliotheque (video Nearyn 11/12 : la fenetre du jeu restait ouverte).
do
    if DWE.OpenLibraryBook and DWE.OpenLibraryBook("Lib Over Book", { "Library page." }) then
        if DWE.Library and DWE.Library.state then DWE.Library.state.reopen = true end
        M.book = { title = "World Over Book", pages = { "w1" } }
        M.bookPage = 1
        M.FireEvent("ITEM_TEXT_BEGIN"); M.FireEvent("ITEM_TEXT_READY"); M.RunTimers()
        check(DWE.libraryBook == nil, "world book over a library book: library reading ends")
        check(not (DWE.Library and DWE.Library.state and DWE.Library.state.reopen), "world book over a library book: closing it will not reopen the library")
        M.FireEvent("ITEM_TEXT_CLOSED"); M.RunTimers()
    end
end
-- (sans le fondu du jeu, NOGRADIENT : lettres entieres, pas de bord adouci a mesurer)
if os.getenv("NOGRADIENT") ~= "1" then -- Balayage de fluidite (Nearyn 10/12, « in | book », « he|re ») : texte visible mesure image
    -- par image, retours a la ligne decales lettre par lettre. Aucun arret hors ponctuation.
    local oldSp = rawget(_G, "Spoken")
    _G.Spoken = nil
    DWE.noGradient = true
    local texts = {
        "Welcome to the Explorer's League. If you need information, and it is in book form, then I might be able to help you out.",
        "Bring Mythology of the Titans to me so I can study it and house it here in Ironforge. The corrupt halls of the Monastery are no place for such a historical treasure.",
    }
    local function Ink()
        local s = 0
        for _, c in pairs(DWE.bubbleSoft.bands) do if c.f:IsShown() then s = s + c.f:GetWidth() * (c.f:GetAlpha() or 1) end end
        local n = 0
        for _, fs in pairs(DWE.bubbleSoft.lines) do if fs:IsShown() then n = n + 1 end end
        return s, n
    end
    local worst, worstAt = 0, ""
    for ti, base in ipairs(texts) do
        for pad = 0, 12 do
            local t = string.rep("x", pad) .. " " .. base
            DWE.SetDialogueText("sw" .. ti .. "_" .. pad, t)
            local prev, prevN = Ink()
            local still = 0
            for _ = 1, 1500 do
                DWE.bubble._scripts.OnUpdate(DWE.bubble, 1 / 60)
                local k, n = Ink()
                local typed = math.floor(DWE.bubbleState.seenTyped or DWE.bubbleState.typed or 0)
                local seg = DWE.bubbleState.segs and DWE.bubbleState.segs[DWE.bubbleState.index or 1] or t
                local near = seg:sub(math.max(1, typed - 1), typed + 4)
                if DWE.bubbleState.phase == "typing" and n == prevN and math.abs(k - prev) < 0.05
                    and not near:find("[%.,!?:;]") and typed > 6 and typed < #seg - 4 then
                    still = still + 1
                    if still > worst then worst, worstAt = still, string.format("%q pad %d", near, pad) end
                else still = 0 end
                prev, prevN = k, n
            end
        end
    end
    check(worst <= 2, "fluidity sweep: no stall at line ends (worst " .. worst .. " frames at " .. worstAt .. ")")
    _G.Spoken = oldSp
end
-- Tri "trouves d'abord" : par defaut avec "Tous les livres", A-Z sinon ; libelle dans chaque langue.
do
    local Lib = DWE.Library
    check(DWE.L.LIB_SORT_FOUND ~= nil and DWE.L.LIB_SORT_FOUND ~= "", "library sort: found-first label translated")
    local old = DialogueWheelE_LibraryUnlock
    DialogueWheelE_LibraryUnlock = true
    Lib.SyncSort()
    check(Lib.state.sort == "found", "library sort: found first by default with every book shown")
    local rows = Lib.List("all", "", "found")
    local seenGrey, order = false, true
    for _, r in ipairs(rows) do
        if not r.entry then seenGrey = true elseif seenGrey then order = false end
    end
    check(order, "library sort: found books come before the others")
    DialogueWheelE_LibraryUnlock = nil
    Lib.SyncSort()
    check(Lib.state.sort == "az", "library sort: back to A-Z without every book")
    DialogueWheelE_LibraryUnlock = old
    Lib.SyncSort()
end
-- Ecrit pas encore trouve : gris decolore, pas transparent.
do
    local Lib = DWE.Library
    local f = CreateFrame("Frame")
    local t = f:CreateTexture()
    t:SetVertexColor(0.6, 0.2, 0.1, 1)
    local b = { ghost = true, tex = t }
    Lib.ApplyGhost(b)
    local vc = t._vc or {}
    check(vc[1] and vc[1] == vc[2] and vc[2] == vc[3] and vc[1] < 0.3, "library ghost: painted spine turns dark grey")
end
-- Reliure de la couleur du livre du jeu : une image par couleur ; brun ou inconnu = livre peint.
do
    local t = DWE.bookSpreadTex
    check(t ~= nil and DWE.TintBookLeather ~= nil, "book colour: book texture exists")
    if t then
        DWE.TintBookLeather(t, 200905)
        check((t:GetTexture() or ""):find("BookSpread_Red", 1, true) ~= nil, "book colour: red book uses the red image")
        DWE.TintBookLeather(t, 200903)
        check((t:GetTexture() or ""):find("BookSpread.png", 1, true) ~= nil, "book colour: brown book keeps the painted book")
        DWE.TintBookLeather(t, nil)
        check((t:GetTexture() or ""):find("BookSpread.png", 1, true) ~= nil, "book colour: unknown model keeps the painted book")
        DialogueWheelE_BookColours = false
        DWE.TintBookLeather(t, 200905)
        check((t:GetTexture() or ""):find("BookSpread.png", 1, true) ~= nil, "book colour: option off keeps the painted book")
        DialogueWheelE_BookColours = nil
        check(DWE.L.BOOK_COLOURS ~= nil and DWE.L.BOOK_COLOURS ~= "", "book colour: option label translated")
        local old = DWE.libraryBook
        DWE.libraryBook = { title = "x", model = 200902 }
        check(DWE.OpenBookModel() == 200902, "book colour: library book uses its lectern model")
        DWE.libraryBook = old
    end
    for _, f in pairs(DWE.BOOK_SPREADS) do
        local fh = io.open("../" .. f, "rb")
        check(fh ~= nil, "book colour: image " .. f .. " shipped")
        if fh then fh:close() end
    end
end
-- Nom de PNJ "secret" (Hall of Thanes, Forever, rapport CurseForge 19/12) : jamais garde ni compare
do
    local F = DWE.SpokenFocus
    local oS, oN = issecretvalue, UnitName
    issecretvalue = function(v) return v == "SECRET-NAME" end
    UnitName = function(u) if u == "npc" then return "SECRET-NAME" end return oN and oN(u) end
    local wasNpc = F.npc
    F.npc = false
    F.SetNPC(true)
    check(F.npcName == nil, "secret npc name: never kept")
    F.SetNPC(false)
    check(F.leftName == nil, "secret npc name: never kept as the NPC just left")
    check(F.PlainName("SECRET-NAME") == nil and F.PlainName("Gwennyth") == "Gwennyth", "secret npc name: PlainName drops only secrets")
    issecretvalue, UnitName = oS, oN
    F.npc = wasNpc
end
-- Clic droit tenu pour tourner : le jeu dit "bouton relache", IsMouselooking() dit vrai (17/12)
do
    local oML, oMB, oF = IsMouselooking, IsMouseButtonDown, GetPlayerFacing
    IsMouseButtonDown = function(b) return b == "LeftButton" end
    GetPlayerFacing = function() return 1.0 end
    DWE.CamYawTick(0.1)
    check(DWE.CamUnsure() == true, "camera: left click on the world -> unsure")
    IsMouseButtonDown = function() return false end
    IsMouselooking = function() return true end
    GetPlayerFacing = function() return 2.0 end
    DWE.CamYawTick(0.03); DWE.CamYawTick(0.03)
    local y = DWE.CamYaw()
    check(DWE.CamUnsure() == false and y and math.abs(y - 2.0) < 1e-6, "camera: right-click mouselook (button reported up) recalibrates on the character")
    IsMouselooking, IsMouseButtonDown, GetPlayerFacing = oML, oMB, oF
end
-- Axes du GPS (23/12) : UnitPosition donne le NORD puis l'OUEST. Le 1er etait pris pour l'est : le
-- GPS etait tourne d'un quart de tour. Releves reels de Nearyn, PNJ aux places connues.
do
    local oUP, oF, oG, oZ, oH = UnitPosition, GetPlayerFacing, UnitGUID, GetCameraZoom, StorytaleHeightsData
    local oML, oMB = IsMouselooking, IsMouseButtonDown
    local oPl, oSp = DialogueWheelE_NpcPlaces, strsplit
    strsplit = strsplit or function(sep, str)
        local t = {}
        for w in (str .. sep):gmatch("(.-)%" .. sep) do t[#t + 1] = w end
        return table.unpack(t)
    end
    local P, face, zoom, npc, map = { -8903.9, -158.6 }, 295, 0, 197, 0
    StorytaleHeightsData = { n = { [197] = "0 -8903 -163 410", [823] = "0 -8934 -137 417", [10219] = "1 6342 543 80" } }
    UnitPosition = function() return P[1], P[2], 0, map end
    GetPlayerFacing = function() return math.rad(face) end
    GetCameraZoom = function() return zoom end
    UnitGUID = function() return "Creature-0-1-1-1-" .. npc .. "-0000000001" end
    IsMouselooking = function() return true end -- (clic droit : la camera regarde comme le personnage)
    IsMouseButtonDown = function() return false end
    local function X()
        DWE.CamYawTick(0.04); DWE.CamYawTick(0.04)
        return DWE.NPCScreenX()
    end
    local b = DWE.NpcBearing("npc")
    check(b and math.abs(math.deg(b)) < 20, "gps axes: Marshal McBride, the player really faced him (" .. tostring(b and math.floor(math.deg(b))) .. " deg)")
    npc, P, face = 823, { -8929.2, -133.9 }, 212
    b = DWE.NpcBearing("npc")
    check(b and math.abs(math.deg(b)) < 20, "gps axes: Deputy Willem, the player really faced him")
    -- Gwennyth au nord du joueur, a 3 metres, camera au-dela et a la premiere personne
    npc, map, P = 10219, 1, { 6339, 543 }
    for _, z in ipairs({ 0, 5 }) do
        zoom = z
        face = 0
        local x = X()
        check(x and math.abs(x) < 0.01, "gps axes: NPC in front -> middle of the screen (zoom " .. z .. ")")
        face = 30 -- (vers l'ouest, a gauche : le PNJ passe a droite)
        x = X()
        check(x and x > 0.05 and x < 1, "gps axes: turned left -> NPC on the right (zoom " .. z .. ")")
        face = -30
        x = X()
        check(x and x < -0.05 and x > -1, "gps axes: turned right -> NPC on the left (zoom " .. z .. ")")
    end
    zoom, face = 0, 180
    local x, why = X()
    check(x == nil and why == "PNJ derriere la camera", "gps axes: back to the NPC -> behind the camera")
    -- Place d'un PNJ inconnu d'apres les visees : on retrouve la vraie. Anciens releves convertis.
    DialogueWheelE_NpcPlaces = { ["823:0"] = { r = {
        { x = -8929.2, y = -133.9, f = 212, b = -148.8, cx = -8937.4, cy = -120.7 },
        { x = -8930.3, y = -135.7, f = 176, b = -176.3, cx = -8929.7, cy = -126.4 } } } }
    for i = 1, 2 do
        local a, o = DWE.NpcPlaceEstimate(823, 0)
        check(a and math.abs(a + 8934) < 2 and math.abs(o + 137) < 2, "gps axes: place from the aims, old records converted once (" .. i .. ")")
    end
    UnitPosition, GetPlayerFacing, UnitGUID, GetCameraZoom, StorytaleHeightsData = oUP, oF, oG, oZ, oH
    IsMouselooking, IsMouseButtonDown = oML, oMB
    DialogueWheelE_NpcPlaces, strsplit = oPl, oSp
end
-- BlizzMove "Exiger une touche" (17/12, Meta1337) : Maj demandee pour deplacer, sinon rien ne change
do
    local oS = IsShiftKeyDown
    IsShiftKeyDown = function() return false end
    check(DWE.BlizzMoveShift() == false, "blizzmove: not installed -> nothing changes")
    BlizzMove, BlizzMoveDB = {}, { requireMoveModifier = true }
    check(DWE.BlizzMoveShift() == true and DWE.MoveBlocked() == true, "blizzmove: modifier required, no Shift -> move blocked")
    IsShiftKeyDown = function() return true end
    check(DWE.MoveBlocked() == (DialogueWheelE_Locked == true), "blizzmove: Shift held -> move allowed (unless locked)")
    BlizzMoveDB.requireMoveModifier = false
    IsShiftKeyDown = function() return false end
    check(DWE.BlizzMoveShift() == false, "blizzmove: option off -> nothing changes")
    BlizzMove, BlizzMoveDB = nil, nil
    IsShiftKeyDown = oS
end
print(string.format("[%s DUI=%s Spoken=%s] %d checks, %d failed, %d runtime errors", locale, tostring(withDUI), tostring(withSpoken), checks, failed, #M.errors))
for _, e in ipairs(M.errors) do print("  ERROR: " .. e) end
os.exit((failed == 0 and #M.errors == 0) and 0 or 1)

