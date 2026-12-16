-- Storytale - Locales.lua
-- Table globale de l'addon et textes. Charge en premier (voir le .toc).
-- La langue est detectee automatiquement (GetLocale). Ordre de recherche d'un texte :
--   1. le texte traduit par Blizzard dans le jeu (boutons de quete, "Au revoir"...) ;
--   2. la traduction de cet addon (panneau d'options surtout) ;
--   3. l'anglais.

DWE = {
    selectedIndex = 1,
    currentOptions = {},
    needBindingClear = false,
    needsItemRefresh = false,
    hoveredRewardBtn = nil,
    selectedRewardIndex = nil,
    hasDialogueText = false,
    lastQuestEvent = nil,
}

local LOCALE = GetLocale and GetLocale() or "enUS"
DWE.LOCALE = LOCALE
-- Polices des clients coreen et chinois : les polices latines n'y ont pas les caracteres.
DWE.IS_CJK = (LOCALE == "koKR" or LOCALE == "zhCN" or LOCALE == "zhTW")
DWE.IS_CYRILLIC = (LOCALE == "ruRU")

local enUS = {
    ACCEPT = "Accept Quest",
    CONTINUE = "Continue",
    INCOMPLETE = "Objectives in progress...",
    COMPLETE = "Complete Quest",
    CHOOSE_HDR = "Choose one of these rewards:",
    CHOICES_HDR = "You will be able to choose one of these rewards:",
    REQ_ITEMS = "Required items:",
    GOODBYE = "Goodbye",
    OBJ = "Objectives: ",
    REWARDS = "Rewards: ",
    TEXT_BTN = "Spoken",
    NO_TEXT = "...",
    NEXT_PAGE = "Next Page",
    PREV_PAGE = "Previous Page",
    LOADING = "Loading...",
    OPT_SUB = "Dialogue frame appearance:",
    THEME_TRANS = "Transparent",
    THEME_DARK = "Semi-Transparent (Dark)",
    THEME_PARCH = "Parchment",
    THEME_PARCH_DARK = "Parchment (Dark)",
    THEME_DUI_BROWN = "Parchment (DialogueUI)",
    THEME_FOLIO = "Folio",
    THEME_FOLIO_DARK = "Night Folio",
    THEME_DUI_DARK = "Parchment Dark (DialogueUI)",
    FONT_FAMILY = "Font:",
    FONT_DEFAULT = "default",
    FONT_LOCKED = "This language uses the game font.",
    FONT_SIZE = "Font size",
    SCALE_LBL = "Frame scale",
    OPACITY_LBL = "Background opacity",
    KEY_USE_BLIZZ = "Use Blizzard interact key",
    KEY_CUSTOM = "Choose key:",
    KEY_TOGGLE = "Dialogue key:",
    ESC_CLOSE = "Escape closes the conversation",
    SPOKEN_CHOICE = "Show the \"Spoken\" choice in the wheel (switch to Spoken's window)",
    KEY_PRESS = "Press a key... (Esc = none)",
    KEY_NONE = "None",
    KEY_BLIZZ_TAG = " (Blizzard)",
    WHEEL_SCROLL = "Scroll choices with mouse wheel (hold click to zoom)",
    SPOKEN_THEME = "Match Spoken window to theme",
    ATTACH_NPC = "Attach to the NPC (follows the camera)",
    ATTACH_TIP = "Right-click drag the wheel or text to move them (they stay attached).",
    NPC_RESET = "Reset position and size",
    THEME_BUBBLE = "Speech bubble",
    THEME_BUBBLE_FANTASY = "Speech bubble (fantasy)",
    LOCK = "Lock (no moving or resizing)",
    WHEEL_THEME = "Apply the theme to the dialogue wheel",
    DM_FACTION = "Darkmoon Faire",
    DM_TICKET = "Darkmoon Faire Prize Ticket",
    REPUTATION = "Reputation",
}

local T = {}

T.frFR = {
    NO_TEXT = "...",
    NEXT_PAGE = "Page suivante",
    PREV_PAGE = "Page précédente",
    OPT_SUB = "Apparence du cadre de dialogue :",
    THEME_DARK = "Semi-transparent (sombre)",
    THEME_PARCH = "Parchemin",
    THEME_PARCH_DARK = "Parchemin (sombre)",
    THEME_DUI_BROWN = "Parchemin (DialogueUI)",
    THEME_FOLIO = "Folio",
    THEME_FOLIO_DARK = "Folio nocturne",
    THEME_DUI_DARK = "Parchemin sombre (DialogueUI)",
    FONT_FAMILY = "Police d'écriture :",
    FONT_DEFAULT = "défaut",
    FONT_LOCKED = "Cette langue utilise la police du jeu.",
    FONT_SIZE = "Taille de police",
    SCALE_LBL = "Taille du cadre",
    OPACITY_LBL = "Opacité du fond",
    KEY_USE_BLIZZ = "Utiliser la touche d'interaction Blizzard",
    KEY_CUSTOM = "Touche dédiée :",
    KEY_TOGGLE = "Touche Dialogue :",
    KEY_PRESS = "Appuyez sur une touche... (Échap = aucune)",
    KEY_NONE = "Aucune",
    WHEEL_SCROLL = "Molette pour changer de choix (maintenir clic pour zoomer)",
    SPOKEN_THEME = "Adapter la fenêtre Spoken au thème",
    DM_FACTION = "Foire de Sombrelune",
    DM_TICKET = "Bon pour un prix de la Foire de Sombrelune",
    ATTACH_NPC = "Attacher au PNJ (suit la caméra)",
    ATTACH_TIP = "Clic droit maintenu sur la roue ou le texte pour les déplacer (ils restent attachés).",
    NPC_RESET = "Réinitialiser position et taille",
    THEME_BUBBLE = "Bulle de dialogue",
    LOCK = "Verrouiller (ni déplacement ni redimensionnement)",
    THEME_BUBBLE_FANTASY = "Bulle de dialogue (fantasy)",
    WHEEL_THEME = "Appliquer le thème à la roue de dialogue",
    ESC_CLOSE = "Échap ferme la conversation",
    SPOKEN_CHOICE = "Afficher le choix « Spoken » dans la roue (passer à la fenêtre de Spoken)",
}

T.deDE = {
    NO_TEXT = "...",
    NEXT_PAGE = "Nächste Seite",
    PREV_PAGE = "Vorherige Seite",
    OPT_SUB = "Aussehen des Dialogfensters:",
    THEME_TRANS = "Transparent",
    THEME_DARK = "Halbtransparent (dunkel)",
    THEME_PARCH = "Pergament",
    THEME_PARCH_DARK = "Pergament (dunkel)",
    THEME_DUI_BROWN = "Pergament (DialogueUI)",
    THEME_DUI_DARK = "Dunkles Pergament (DialogueUI)",
    FONT_FAMILY = "Schriftart:",
    FONT_DEFAULT = "Standard",
    FONT_LOCKED = "Diese Sprache verwendet die Spielschrift.",
    FONT_SIZE = "Schriftgröße",
    SCALE_LBL = "Fenstergröße",
    OPACITY_LBL = "Hintergrund-Deckkraft",
    KEY_USE_BLIZZ = "Blizzard-Interaktionstaste verwenden",
    KEY_CUSTOM = "Eigene Taste:",
    KEY_TOGGLE = "Dialog-Taste:",
    KEY_PRESS = "Taste drücken... (Esc = keine)",
    KEY_NONE = "Keine",
    WHEEL_SCROLL = "Auswahl mit dem Mausrad (Klick halten zum Zoomen)",
    SPOKEN_THEME = "Spoken-Fenster an das Thema anpassen",
    ATTACH_NPC = "Am NPC anheften (folgt der Kamera)",
    ATTACH_TIP = "Rad oder Text mit gedrückter rechter Maustaste verschieben (bleiben angeheftet).",
    NPC_RESET = "Position und Größe zurücksetzen",
    THEME_BUBBLE = "Sprechblase",
    LOCK = "Sperren (kein Verschieben oder Größenändern)",
    THEME_BUBBLE_FANTASY = "Sprechblase (Fantasy)",
    WHEEL_THEME = "Thema auf das Dialograd anwenden",
    ESC_CLOSE = "Esc beendet das Gespräch",
}

T.esES = {
    NO_TEXT = "...",
    NEXT_PAGE = "Página siguiente",
    PREV_PAGE = "Página anterior",
    OPT_SUB = "Aspecto del marco de diálogo:",
    THEME_TRANS = "Transparente",
    THEME_DARK = "Semitransparente (oscuro)",
    THEME_PARCH = "Pergamino",
    THEME_PARCH_DARK = "Pergamino (oscuro)",
    THEME_DUI_BROWN = "Pergamino (DialogueUI)",
    THEME_DUI_DARK = "Pergamino oscuro (DialogueUI)",
    FONT_FAMILY = "Fuente:",
    FONT_DEFAULT = "predeterminada",
    FONT_LOCKED = "Este idioma usa la fuente del juego.",
    FONT_SIZE = "Tamaño de fuente",
    SCALE_LBL = "Tamaño del marco",
    OPACITY_LBL = "Opacidad del fondo",
    KEY_USE_BLIZZ = "Usar la tecla de interacción de Blizzard",
    KEY_CUSTOM = "Tecla propia:",
    KEY_TOGGLE = "Tecla Diálogo:",
    KEY_PRESS = "Pulsa una tecla... (Esc = ninguna)",
    KEY_NONE = "Ninguna",
    WHEEL_SCROLL = "Cambiar de opción con la rueda (mantén clic para zoom)",
    SPOKEN_THEME = "Adaptar la ventana de Spoken al tema",
    ATTACH_NPC = "Anclar al PNJ (sigue la cámara)",
    ATTACH_TIP = "Arrastra la rueda o el texto con clic derecho (siguen anclados).",
    NPC_RESET = "Restablecer posición y tamaño",
    THEME_BUBBLE = "Bocadillo de diálogo",
    LOCK = "Bloquear (sin mover ni redimensionar)",
    THEME_BUBBLE_FANTASY = "Bocadillo de diálogo (fantasía)",
    WHEEL_THEME = "Aplicar el tema a la rueda de diálogo",
    ESC_CLOSE = "Esc cierra la conversación",
}
T.esMX = T.esES

T.itIT = {
    NO_TEXT = "...",
    NEXT_PAGE = "Pagina successiva",
    PREV_PAGE = "Pagina precedente",
    OPT_SUB = "Aspetto della finestra di dialogo:",
    THEME_TRANS = "Trasparente",
    THEME_DARK = "Semitrasparente (scuro)",
    THEME_PARCH = "Pergamena",
    THEME_PARCH_DARK = "Pergamena (scura)",
    THEME_DUI_BROWN = "Pergamena (DialogueUI)",
    THEME_DUI_DARK = "Pergamena scura (DialogueUI)",
    FONT_FAMILY = "Carattere:",
    FONT_DEFAULT = "predefinito",
    FONT_LOCKED = "Questa lingua usa il carattere del gioco.",
    FONT_SIZE = "Dimensione carattere",
    SCALE_LBL = "Dimensione finestra",
    OPACITY_LBL = "Opacità dello sfondo",
    KEY_USE_BLIZZ = "Usa il tasto di interazione Blizzard",
    KEY_CUSTOM = "Tasto dedicato:",
    KEY_TOGGLE = "Tasto Dialogo:",
    KEY_PRESS = "Premi un tasto... (Esc = nessuno)",
    KEY_NONE = "Nessuno",
    WHEEL_SCROLL = "Scorri le scelte con la rotella (tieni premuto per lo zoom)",
    SPOKEN_THEME = "Adatta la finestra di Spoken al tema",
    ATTACH_NPC = "Ancora al PNG (segue la telecamera)",
    ATTACH_TIP = "Trascina la ruota o il testo col tasto destro (restano ancorati).",
    NPC_RESET = "Ripristina posizione e dimensione",
    THEME_BUBBLE = "Fumetto",
    LOCK = "Blocca (niente spostamento né ridimensionamento)",
    THEME_BUBBLE_FANTASY = "Fumetto (fantasy)",
    WHEEL_THEME = "Applica il tema alla ruota di dialogo",
    ESC_CLOSE = "Esc chiude la conversazione",
}

T.ptBR = {
    NO_TEXT = "...",
    NEXT_PAGE = "Próxima página",
    PREV_PAGE = "Página anterior",
    OPT_SUB = "Aparência da janela de diálogo:",
    THEME_TRANS = "Transparente",
    THEME_DARK = "Semitransparente (escuro)",
    THEME_PARCH = "Pergaminho",
    THEME_PARCH_DARK = "Pergaminho (escuro)",
    THEME_DUI_BROWN = "Pergaminho (DialogueUI)",
    THEME_DUI_DARK = "Pergaminho escuro (DialogueUI)",
    FONT_FAMILY = "Fonte:",
    FONT_DEFAULT = "padrão",
    FONT_LOCKED = "Este idioma usa a fonte do jogo.",
    FONT_SIZE = "Tamanho da fonte",
    SCALE_LBL = "Tamanho da janela",
    OPACITY_LBL = "Opacidade do fundo",
    KEY_USE_BLIZZ = "Usar a tecla de interação da Blizzard",
    KEY_CUSTOM = "Tecla própria:",
    KEY_TOGGLE = "Tecla Diálogo:",
    KEY_PRESS = "Pressione uma tecla... (Esc = nenhuma)",
    KEY_NONE = "Nenhuma",
    WHEEL_SCROLL = "Trocar de escolha com a roda (segure o clique para zoom)",
    SPOKEN_THEME = "Adaptar a janela do Spoken ao tema",
    ATTACH_NPC = "Prender ao PNJ (segue a câmera)",
    ATTACH_TIP = "Arraste a roda ou o texto com o botão direito (continuam presos).",
    NPC_RESET = "Redefinir posição e tamanho",
    THEME_BUBBLE = "Balão de fala",
    LOCK = "Travar (sem mover nem redimensionar)",
    THEME_BUBBLE_FANTASY = "Balão de fala (fantasia)",
    WHEEL_THEME = "Aplicar o tema à roda de diálogo",
    ESC_CLOSE = "Esc fecha a conversa",
}

T.ruRU = {
    TEXT_BTN = "Spoken",
    NO_TEXT = "...",
    NEXT_PAGE = "Следующая страница",
    PREV_PAGE = "Предыдущая страница",
    OPT_SUB = "Оформление окна диалога:",
    THEME_TRANS = "Прозрачное",
    THEME_DARK = "Полупрозрачное (тёмное)",
    THEME_PARCH = "Пергамент",
    THEME_PARCH_DARK = "Пергамент (тёмный)",
    THEME_DUI_BROWN = "Пергамент (DialogueUI)",
    THEME_DUI_DARK = "Тёмный пергамент (DialogueUI)",
    FONT_FAMILY = "Шрифт:",
    FONT_DEFAULT = "по умолчанию",
    FONT_LOCKED = "Для этого языка используется шрифт игры.",
    FONT_SIZE = "Размер шрифта",
    SCALE_LBL = "Размер окна",
    OPACITY_LBL = "Непрозрачность фона",
    KEY_USE_BLIZZ = "Клавиша взаимодействия Blizzard",
    KEY_CUSTOM = "Своя клавиша:",
    KEY_TOGGLE = "Клавиша «Диалог»:",
    KEY_PRESS = "Нажмите клавишу... (Esc = нет)",
    KEY_NONE = "Нет",
    WHEEL_SCROLL = "Выбор колесом мыши (удерживайте кнопку для зума)",
    SPOKEN_THEME = "Окно Spoken в стиле темы",
    ATTACH_NPC = "Привязать к НИП (следует за камерой)",
    ATTACH_TIP = "Перетаскивайте колесо или текст правой кнопкой мыши (они остаются привязанными).",
    NPC_RESET = "Сбросить положение и размер",
    THEME_BUBBLE = "Облачко реплики",
    LOCK = "Закрепить (без перемещения и изменения размера)",
    THEME_BUBBLE_FANTASY = "Облачко реплики (фэнтези)",
    WHEEL_THEME = "Применить тему к колесу диалога",
    ESC_CLOSE = "Esc закрывает разговор",
}

T.koKR = {
    TEXT_BTN = "Spoken",
    NO_TEXT = "...",
    NEXT_PAGE = "다음 페이지",
    PREV_PAGE = "이전 페이지",
    OPT_SUB = "대화창 모양:",
    THEME_TRANS = "투명",
    THEME_DARK = "반투명 (어두움)",
    THEME_PARCH = "양피지",
    THEME_PARCH_DARK = "양피지 (어두움)",
    THEME_DUI_BROWN = "양피지 (DialogueUI)",
    THEME_DUI_DARK = "어두운 양피지 (DialogueUI)",
    FONT_FAMILY = "글꼴:",
    FONT_DEFAULT = "기본",
    FONT_LOCKED = "이 언어는 게임 글꼴을 사용합니다.",
    FONT_SIZE = "글꼴 크기",
    SCALE_LBL = "창 크기",
    OPACITY_LBL = "배경 불투명도",
    KEY_USE_BLIZZ = "블리자드 상호작용 키 사용",
    KEY_CUSTOM = "전용 키:",
    KEY_TOGGLE = "대화 키:",
    KEY_PRESS = "키를 누르세요... (Esc = 없음)",
    KEY_NONE = "없음",
    WHEEL_SCROLL = "마우스 휠로 선택 (클릭 유지 시 확대/축소)",
    SPOKEN_THEME = "Spoken 창을 테마에 맞춤",
    ATTACH_NPC = "NPC에 고정 (카메라를 따라감)",
    ATTACH_TIP = "오른쪽 클릭으로 끌어 휠이나 텍스트를 옮기세요 (고정 유지).",
    NPC_RESET = "위치와 크기 초기화",
    THEME_BUBBLE = "말풍선",
    LOCK = "잠금 (이동 및 크기 조절 불가)",
    THEME_BUBBLE_FANTASY = "말풍선 (판타지)",
    WHEEL_THEME = "대화 휠에 테마 적용",
    ESC_CLOSE = "Esc로 대화 닫기",
}

T.zhCN = {
    TEXT_BTN = "Spoken",
    NO_TEXT = "...",
    NEXT_PAGE = "下一页",
    PREV_PAGE = "上一页",
    OPT_SUB = "对话框外观：",
    THEME_TRANS = "透明",
    THEME_DARK = "半透明（深色）",
    THEME_PARCH = "羊皮纸",
    THEME_PARCH_DARK = "羊皮纸（深色）",
    THEME_DUI_BROWN = "羊皮纸（DialogueUI）",
    THEME_DUI_DARK = "深色羊皮纸（DialogueUI）",
    FONT_FAMILY = "字体：",
    FONT_DEFAULT = "默认",
    FONT_LOCKED = "此语言使用游戏字体。",
    FONT_SIZE = "字体大小",
    SCALE_LBL = "窗口大小",
    OPACITY_LBL = "背景不透明度",
    KEY_USE_BLIZZ = "使用暴雪互动按键",
    KEY_CUSTOM = "自定义按键：",
    KEY_TOGGLE = "对话按键：",
    KEY_PRESS = "请按一个键……（Esc = 无）",
    KEY_NONE = "无",
    WHEEL_SCROLL = "用鼠标滚轮切换选项（按住点击可缩放）",
    SPOKEN_THEME = "让 Spoken 窗口匹配主题",
    ATTACH_NPC = "附着在NPC上（跟随镜头）",
    ATTACH_TIP = "按住右键拖动轮盘或文字（仍保持附着）。",
    NPC_RESET = "重置位置和大小",
    THEME_BUBBLE = "对话气泡",
    LOCK = "锁定（禁止移动和调整大小）",
    THEME_BUBBLE_FANTASY = "对话气泡（奇幻）",
    WHEEL_THEME = "将主题应用到对话轮盘",
    ESC_CLOSE = "Esc 关闭对话",
}

T.zhTW = {
    TEXT_BTN = "Spoken",
    NO_TEXT = "...",
    NEXT_PAGE = "下一頁",
    PREV_PAGE = "上一頁",
    OPT_SUB = "對話框外觀：",
    THEME_TRANS = "透明",
    THEME_DARK = "半透明（深色）",
    THEME_PARCH = "羊皮紙",
    THEME_PARCH_DARK = "羊皮紙（深色）",
    THEME_DUI_BROWN = "羊皮紙（DialogueUI）",
    THEME_DUI_DARK = "深色羊皮紙（DialogueUI）",
    FONT_FAMILY = "字型：",
    FONT_DEFAULT = "預設",
    FONT_LOCKED = "此語言使用遊戲字型。",
    FONT_SIZE = "字型大小",
    SCALE_LBL = "視窗大小",
    OPACITY_LBL = "背景不透明度",
    KEY_USE_BLIZZ = "使用暴雪互動按鍵",
    KEY_CUSTOM = "自訂按鍵：",
    KEY_TOGGLE = "對話按鍵：",
    KEY_PRESS = "請按一個鍵……（Esc = 無）",
    KEY_NONE = "無",
    WHEEL_SCROLL = "用滑鼠滾輪切換選項（按住點擊可縮放）",
    SPOKEN_THEME = "讓 Spoken 視窗符合主題",
    ATTACH_NPC = "附著在NPC上（跟隨鏡頭）",
    ATTACH_TIP = "按住右鍵拖曳輪盤或文字（仍保持附著）。",
    NPC_RESET = "重設位置和大小",
    THEME_BUBBLE = "對話氣泡",
    LOCK = "鎖定（禁止移動和調整大小）",
    THEME_BUBBLE_FANTASY = "對話氣泡（奇幻）",
    WHEEL_THEME = "將主題套用到對話輪盤",
    ESC_CLOSE = "Esc 關閉對話",
}

-- Textes deja traduits par Blizzard dans le jeu (GlobalStrings) : utilises en priorite,
-- dans la langue du joueur. Les traductions ci-dessus ne servent qu'en secours.
local COLON = (type(HEADER_COLON) == "string" and HEADER_COLON or ":") .. " "
local function Game(globalName, suffix)
    local s = _G[globalName]
    if type(s) == "string" and s ~= "" then return s .. (suffix or "") end
end
local GAME = {
    ACCEPT = Game("ACCEPT"),
    CONTINUE = Game("CONTINUE"),
    COMPLETE = Game("COMPLETE_QUEST"),
    GOODBYE = Game("GOODBYE"),
    INCOMPLETE = Game("INCOMPLETE"),
    OBJ = Game("QUEST_OBJECTIVES", COLON),
    REWARDS = Game("REWARDS", COLON),
    REQ_ITEMS = Game("TURN_IN_ITEMS"),
    CHOOSE_HDR = Game("REWARD_CHOOSE"),
    CHOICES_HDR = Game("REWARD_CHOICES"),
    LOADING = Game("RETRIEVING_ITEM_INFO"),
    REPUTATION = Game("REPUTATION"),
}

-- Titre des recompenses au choix quand on ne peut pas encore choisir (si le jeu ne le fournit pas)
local CHOICES = {
    frFR = "Vous pourrez choisir une de ces récompenses :", deDE = "Ihr dürft Euch eine dieser Belohnungen aussuchen:",
    esES = "Podrás elegir una de estas recompensas:", esMX = "Podrás elegir una de estas recompensas:",
    itIT = "Potrai scegliere una di queste ricompense:", ptBR = "Você poderá escolher uma destas recompensas:",
    ruRU = "Вы сможете выбрать одну из наград:", koKR = "다음 보상 중 하나를 선택할 수 있습니다:",
    zhCN = "你可以从这些奖励中选择一个：", zhTW = "你可以從這些獎勵中選擇一個：",
}
for loc, str in pairs(CHOICES) do if T[loc] then T[loc].CHOICES_HDR = str end end

-- "<joueur>" (ligne du dessus) "vous partage une quete"
enUS.SHARED_QUEST = "is sharing a quest with you"
local SHARED = {
    frFR = "vous partage une quête", deDE = "teilt eine Quest mit Euch",
    esES = "comparte una misión contigo", esMX = "comparte una misión contigo",
    itIT = "condivide una missione con te", ptBR = "está compartilhando uma missão com você",
    ruRU = "делится с вами заданием", koKR = "님이 퀘스트를 공유합니다",
    zhCN = "与你共享了一个任务", zhTW = "與你分享了一個任務",
}
for loc, str in pairs(SHARED) do if T[loc] then T[loc].SHARED_QUEST = str end end

-- Noms des themes et libelles des options (toutes les langues).
local NAMES = {
    --          Sans cadre / Voile / Parchemin / Grimoire / DUI / DUI nuit / Bulle / Bulle enl. / Velin / Arcane / Sylvain / Nuit
    enUS = { "Frameless", "Shadow Veil", "Old Parchment", "Dark Grimoire", "DialogueUI Parchment", "DialogueUI Night Parchment", "Azeroth Bubble", "Illuminated Bubble", "Gilded Vellum", "Arcane", "Sylvan", "Starlit Night" },
    frFR = { "Sans cadre", "Voile d'ombre", "Parchemin ancien", "Grimoire sombre", "Parchemin de DialogueUI", "Parchemin nocturne (DialogueUI)", "Bulle d'Azeroth", "Bulle enluminée", "Vélin doré", "Arcanes", "Sylvain", "Nuit étoilée" },
    deDE = { "Rahmenlos", "Schattenschleier", "Altes Pergament", "Dunkles Grimoire", "DialogueUI-Pergament", "DialogueUI-Nachtpergament", "Azeroth-Sprechblase", "Illuminierte Sprechblase", "Goldenes Velin", "Arkan", "Sylvanisch", "Sternennacht" },
    esES = { "Sin marco", "Velo de sombra", "Pergamino antiguo", "Grimorio oscuro", "Pergamino de DialogueUI", "Pergamino nocturno (DialogueUI)", "Bocadillo de Azeroth", "Bocadillo iluminado", "Vitela dorada", "Arcano", "Silvano", "Noche estrellada" },
    itIT = { "Senza cornice", "Velo d'ombra", "Pergamena antica", "Grimorio oscuro", "Pergamena di DialogueUI", "Pergamena notturna (DialogueUI)", "Fumetto di Azeroth", "Fumetto miniato", "Pergamena dorata", "Arcano", "Silvano", "Notte stellata" },
    ptBR = { "Sem moldura", "Véu de sombra", "Pergaminho antigo", "Grimório sombrio", "Pergaminho do DialogueUI", "Pergaminho noturno (DialogueUI)", "Balão de Azeroth", "Balão iluminado", "Velino dourado", "Arcano", "Silvestre", "Noite estrelada" },
    ruRU = { "Без рамки", "Покров тени", "Старый пергамент", "Тёмный гримуар", "Пергамент DialogueUI", "Ночной пергамент (DialogueUI)", "Облачко Азерота", "Расписное облачко", "Золочёный пергамент", "Тайная магия", "Лесной", "Звёздная ночь" },
    koKR = { "테두리 없음", "그림자 장막", "오래된 양피지", "어둠의 마법서", "DialogueUI 양피지", "DialogueUI 밤 양피지", "아제로스 말풍선", "채색 말풍선", "금박 양피지", "비전", "숲의 정령", "별이 빛나는 밤" },
    zhCN = { "无边框", "暗影帷幕", "古旧羊皮纸", "黑暗魔典", "DialogueUI 羊皮纸", "DialogueUI 夜色羊皮纸", "艾泽拉斯气泡", "彩饰气泡", "鎏金羊皮纸", "奥术", "林地", "星夜" },
    zhTW = { "無邊框", "暗影帷幕", "古舊羊皮紙", "黑暗魔典", "DialogueUI 羊皮紙", "DialogueUI 夜色羊皮紙", "艾澤拉斯對話泡泡", "彩飾對話泡泡", "鎏金羊皮紙", "秘法", "林地", "星夜" },
}
NAMES.esMX = NAMES.esES
local NAME_KEYS = { "THEME_TRANS", "THEME_DARK", "THEME_PARCH", "THEME_PARCH_DARK", "THEME_DUI_BROWN", "THEME_DUI_DARK", "THEME_BUBBLE", "THEME_BUBBLE_FANTASY", "THEME_VELIN", "THEME_ARCANE", "THEME_SYLVAN", "THEME_STARRY" }
for loc, list in pairs(NAMES) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then for i, key in ipairs(NAME_KEYS) do dest[key] = list[i] end end
end

-- Bulle d'Azeroth facon PNJ (texte jaune pale des bulles du jeu).
local BUBBLE_NPC = {
    enUS = "Azeroth NPC Bubble",
    frFR = "Bulle d'Azeroth (PNJ)",
    deDE = "Azeroth-Sprechblase (NSC)",
    esES = "Bocadillo de Azeroth (PNJ)",
    itIT = "Fumetto di Azeroth (PNG)",
    ptBR = "Balão de Azeroth (PNJ)",
    ruRU = "Облачко Азерота (НИП)",
    koKR = "아제로스 말풍선 (NPC)",
    zhCN = "艾泽拉斯气泡（NPC）",
    zhTW = "艾澤拉斯對話泡泡（NPC）",
}
BUBBLE_NPC.esMX = BUBBLE_NPC.esES
for loc, str in pairs(BUBBLE_NPC) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.THEME_BUBBLE_NPC = str end
end

-- Section « Interface » de la page General, et renvoi de la page des touches vers la touche
-- Bulle / Spoken (page Spoken).
-- (1.11.4) Immersion charge en meme temps que Storytale : les deux affichent les dialogues.
local IMMERSION_WARN = {
    enUS = "Immersion is also enabled: both addons show the dialogues. Disable one of the two.",
    frFR = "Immersion est aussi activé : les deux addons affichent les dialogues. Désactivez l'un des deux.",
    deDE = "Immersion ist ebenfalls aktiviert: Beide Addons zeigen die Dialoge an. Deaktiviere eines der beiden.",
    esES = "Immersion también está activado: ambos addons muestran los diálogos. Desactiva uno de los dos.",
    esMX = "Immersion también está activado: ambos addons muestran los diálogos. Desactiva uno de los dos.",
    itIT = "Anche Immersion è attivo: entrambi gli addon mostrano i dialoghi. Disattivane uno dei due.",
    ptBR = "O Immersion também está ativado: os dois addons mostram os diálogos. Desative um dos dois.",
    ruRU = "Immersion тоже включён: оба аддона показывают диалоги. Отключите один из них.",
    koKR = "Immersion도 켜져 있습니다: 두 애드온이 모두 대화를 표시합니다. 둘 중 하나를 끄세요.",
    zhCN = "Immersion 也已启用：两个插件都会显示对话。请禁用其中一个。",
    zhTW = "Immersion 也已啟用：兩個插件都會顯示對話。請停用其中一個。",
}
for loc, txt in pairs(IMMERSION_WARN) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.IMMERSION_WARN = txt end
end

local UI_EXTRA = {
    enUS = { "Interface", "The key to switch between the bubble and Spoken's narrator is set in Storytale's \"Spoken\" tab, on the left.", "Keys 1-9 pick a choice", "Numbers follow the scrolling (long lists)", "Number intensity" },
    frFR = { "Interface", "La touche pour passer de la bulle au narrateur de Spoken se règle dans l'onglet « Spoken » de Storytale, à gauche.", "Touches 1 à 9 : choisir directement", "Numéros qui suivent le défilement (longues listes)", "Intensité des numéros" },
    deDE = { "Oberfläche", "Die Taste zum Wechseln zwischen Sprechblase und Spokens Erzähler wird im Storytale-Reiter „Spoken“ links eingestellt.", "Tasten 1-9 wählen eine Antwort", "Nummern folgen dem Scrollen (lange Listen)", "Helligkeit der Nummern" },
    esES = { "Interfaz", "La tecla para cambiar entre el bocadillo y el narrador de Spoken se ajusta en la pestaña «Spoken» de Storytale, a la izquierda.", "Teclas 1-9 eligen una opción", "Los números siguen el desplazamiento (listas largas)", "Intensidad de los números" },
    itIT = { "Interfaccia", "Il tasto per passare dal fumetto al narratore di Spoken si imposta nella scheda «Spoken» di Storytale, a sinistra.", "Tasti 1-9 scelgono un'opzione", "I numeri seguono lo scorrimento (liste lunghe)", "Intensità dei numeri" },
    ptBR = { "Interface", "A tecla para alternar entre o balão e o narrador do Spoken fica na aba \"Spoken\" do Storytale, à esquerda.", "Teclas 1-9 escolhem uma opção", "Números acompanham a rolagem (listas longas)", "Intensidade dos números" },
    ruRU = { "Интерфейс", "Клавиша переключения между облачком и рассказчиком Spoken настраивается во вкладке «Spoken» Storytale слева.", "Клавиши 1-9 выбирают ответ", "Номера следуют за прокруткой (длинные списки)", "Яркость номеров" },
    koKR = { "인터페이스", "말풍선과 Spoken 내레이터를 전환하는 키는 왼쪽 Storytale의 \"Spoken\" 탭에서 설정합니다.", "1-9 키로 선택지 고르기", "번호가 스크롤을 따라감 (긴 목록)", "번호 선명도" },
    zhCN = { "界面", "在气泡和 Spoken 旁白之间切换的按键，在左侧 Storytale 的“Spoken”页中设置。", "按 1-9 直接选择选项", "编号随滚动变化（长列表）", "编号亮度" },
    zhTW = { "介面", "在對話泡泡和 Spoken 旁白之間切換的按鍵，在左側 Storytale 的「Spoken」頁中設定。", "按 1-9 直接選擇選項", "編號隨捲動變化（長列表）", "編號亮度" },
}
UI_EXTRA.esMX = UI_EXTRA.esES
for loc, v in pairs(UI_EXTRA) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.SEC_UI, dest.KEY_SPOKEN_HINT, dest.NUMBER_KEYS, dest.NUMBER_VISIBLE, dest.NUMBER_INTENSITY = v[1], v[2], v[3], v[4], v[5] end
end

-- Titres des sections et libelles revus des options.
local OPTS = {
    enUS = { OPT_WINDOW_OPEN = "Open Storytale options", OPT_LAUNCH_TEXT = "Options in their own window, with theme previews.", OPT_LAUNCH_HOW = "You can also type /storytale, use the minimap button, or set a key in Options > Keybindings > AddOns > Storytale.", OPT_TAB_MAIN = "General", OPT_WINDOW_HINT = "Gamepad: {DPAD} to move, {A} to select, {B} to close, {LB} / {RB} to change tab", SEC_THEME = "Theme", SEC_TEXT = "Text", SEC_PLACE = "Placement", SEC_KEYS = "Controls",
        THEME_HINT = "Click a theme to apply it.", FONT_FAMILY = "Font", FONT_SIZE = "Text size",
        OPACITY_LBL = "Frame opacity", WHEEL_THEME = "Also dress the choice wheel",
        SPOKEN_THEME = "Also dress the Spoken player", ATTACH_NPC = "Follow the NPC on screen",
        ATTACH_TIP = "Hold right-click on the wheel or the text to move them.", LOCK = "Lock frames",
        NPC_RESET = "Reset position and size", KEY_USE_BLIZZ = "Use the game's Interact key",
        KEY_TOGGLE = "\"Dialogue\" key:", ESC_CLOSE = "Escape ends the conversation",
        WHEEL_SCROLL = "Mouse wheel browses choices (hold click to zoom)",
        BOOK_STYLE = "Books and letters:", BOOK_ADDON = "This addon, with a parchment theme (Gilded Vellum if a bubble theme is chosen)",
        BOOK_DUI = "DialogueUI", BOOK_BLIZZ = "Blizzard" },
    frFR = { OPT_WINDOW_OPEN = "Ouvrir les options Storytale", OPT_LAUNCH_TEXT = "Options dans leur propre fenêtre, avec l'aperçu des thèmes.", OPT_LAUNCH_HOW = "Vous pouvez aussi taper /storytale, utiliser le bouton de la mini-carte, ou choisir une touche dans Options > Raccourcis > AddOns > Storytale.", OPT_TAB_MAIN = "Général", OPT_WINDOW_HINT = "Manette : {DPAD} pour se déplacer, {A} pour valider, {B} pour fermer, {LB} / {RB} pour changer d'onglet", SEC_THEME = "Thème", SEC_TEXT = "Texte", SEC_PLACE = "Placement", SEC_KEYS = "Commandes",
        THEME_HINT = "Cliquez sur un thème pour l'appliquer.", FONT_FAMILY = "Police", FONT_SIZE = "Taille du texte",
        OPACITY_LBL = "Opacité du cadre", WHEEL_THEME = "Habiller aussi la roue des choix",
        SPOKEN_THEME = "Habiller aussi le lecteur Spoken", ATTACH_NPC = "Suivre le PNJ à l'écran",
        ATTACH_TIP = "Clic droit maintenu sur la roue ou le texte pour les déplacer.", LOCK = "Verrouiller les cadres",
        NPC_RESET = "Réinitialiser position et taille", KEY_USE_BLIZZ = "Utiliser la touche « Interagir » du jeu",
        KEY_TOGGLE = "Touche « Dialogue » :", ESC_CLOSE = "Échap termine la conversation",
        WHEEL_SCROLL = "La molette parcourt les choix (clic maintenu : zoom)",
        BOOK_STYLE = "Livres et lettres :", BOOK_ADDON = "Cet addon, avec un thème parchemin (Vélin doré si un thème bulle est choisi)",
        BOOK_DUI = "DialogueUI", BOOK_BLIZZ = "Blizzard" },
    deDE = { SEC_THEME = "Thema", SEC_TEXT = "Text", SEC_PLACE = "Platzierung", SEC_KEYS = "Steuerung", THEME_HINT = "Klickt auf ein Thema, um es anzuwenden." },
    esES = { SEC_THEME = "Tema", SEC_TEXT = "Texto", SEC_PLACE = "Posición", SEC_KEYS = "Controles", THEME_HINT = "Haz clic en un tema para aplicarlo." },
    itIT = { SEC_THEME = "Tema", SEC_TEXT = "Testo", SEC_PLACE = "Posizione", SEC_KEYS = "Comandi", THEME_HINT = "Clicca su un tema per applicarlo." },
    ptBR = { SEC_THEME = "Tema", SEC_TEXT = "Texto", SEC_PLACE = "Posição", SEC_KEYS = "Controles", THEME_HINT = "Clique em um tema para aplicá-lo." },
    ruRU = { SEC_THEME = "Тема", SEC_TEXT = "Текст", SEC_PLACE = "Расположение", SEC_KEYS = "Управление", THEME_HINT = "Нажмите на тему, чтобы применить её." },
    koKR = { SEC_THEME = "테마", SEC_TEXT = "글자", SEC_PLACE = "위치", SEC_KEYS = "조작", THEME_HINT = "테마를 클릭하면 적용됩니다." },
    zhCN = { SEC_THEME = "主题", SEC_TEXT = "文字", SEC_PLACE = "位置", SEC_KEYS = "操作", THEME_HINT = "点击主题即可应用。" },
    zhTW = { SEC_THEME = "主題", SEC_TEXT = "文字", SEC_PLACE = "位置", SEC_KEYS = "操作", THEME_HINT = "點擊主題即可套用。" },
}
OPTS.esMX = OPTS.esES
for loc, list in pairs(OPTS) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then for k, v in pairs(list) do dest[k] = v end end
end

local NEW_THEMES = {
    enUS = { "Whisper", "Smoked Glass" }, frFR = { "Murmure", "Verre fumé" },
    deDE = { "Flüstern", "Rauchglas" }, esES = { "Susurro", "Cristal ahumado" }, esMX = { "Susurro", "Cristal ahumado" },
    itIT = { "Sussurro", "Vetro fumé" }, ptBR = { "Sussurro", "Vidro fumê" }, ruRU = { "Шёпот", "Дымчатое стекло" },
    koKR = { "귓속말", "연기 유리" }, zhCN = { "密语", "烟熏玻璃" }, zhTW = { "密語", "煙燻玻璃" },
}
for loc, list in pairs(NEW_THEMES) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.THEME_WHISPER, dest.THEME_GLASS = list[1], list[2] end
end

-- Avance manuelle avec la voix : la voix relit la page quand on revient en arriere (Nearyn 08/12).
local MANUAL_REREAD = {
    enUS = "Manual advance: the voice rereads a page you go back to",
    frFR = "Avance manuelle : la voix relit la page quand vous revenez en arrière",
    deDE = "Manuelles Weiterblättern: Die Stimme liest eine Seite erneut, zu der du zurückblätterst",
    esES = "Avance manual: la voz vuelve a leer la página a la que retrocedes",
    esMX = "Avance manual: la voz vuelve a leer la página a la que retrocedes",
    itIT = "Avanzamento manuale: la voce rilegge la pagina a cui torni indietro",
    ptBR = "Avanço manual: a voz relê a página para a qual você volta",
    ruRU = "Ручное перелистывание: голос перечитывает страницу, к которой вы вернулись",
    koKR = "수동 넘기기: 이전 페이지로 돌아가면 목소리가 다시 읽기",
    zhCN = "手动翻页：返回上一页时语音重新朗读该页",
    zhTW = "手動翻頁：返回上一頁時語音重新朗讀該頁",
}
for loc, text in pairs(MANUAL_REREAD) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.MANUAL_REREAD = text end
end

-- Noms des couleurs de Murmure : Emeraude, Rubis, Saphir, Ambre.
local GEM_THEMES = {
    enUS = { "Emerald", "Ruby", "Sapphire", "Amber" }, frFR = { "Émeraude", "Rubis", "Saphir", "Ambre" },
    deDE = { "Smaragd", "Rubin", "Saphir", "Bernstein" }, esES = { "Esmeralda", "Rubí", "Zafiro", "Ámbar" },
    esMX = { "Esmeralda", "Rubí", "Zafiro", "Ámbar" }, itIT = { "Smeraldo", "Rubino", "Zaffiro", "Ambra" },
    ptBR = { "Esmeralda", "Rubi", "Safira", "Âmbar" }, ruRU = { "Изумруд", "Рубин", "Сапфир", "Янтарь" },
    koKR = { "에메랄드", "루비", "사파이어", "호박" }, zhCN = { "翡翠", "红宝石", "蓝宝石", "琥珀" },
    zhTW = { "翡翠", "紅寶石", "藍寶石", "琥珀" },
}
for loc, list in pairs(GEM_THEMES) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then
        dest.THEME_EMERALD, dest.THEME_RUBY, dest.THEME_SAPPHIRE, dest.THEME_AMBER = list[1], list[2], list[3], list[4]
        dest.THEME_GW2 = "GW2 UI" -- (nom de l'addon, le meme partout)
    end
end

-- Habillage du lecteur Spoken : choix a part (ou le theme actuel).
local SPOKEN_SKIN = {
    enUS = { "Spoken player look", "Current theme" },
    frFR = { "Habillage du lecteur Spoken", "Thème actuel" },
    deDE = { "Aussehen des Spoken-Players", "Aktuelles Thema" },
    esES = { "Aspecto del reproductor de Spoken", "Tema actual" },
    esMX = { "Aspecto del reproductor de Spoken", "Tema actual" },
    itIT = { "Aspetto del lettore di Spoken", "Tema attuale" },
    ptBR = { "Visual do reprodutor do Spoken", "Tema atual" },
    ruRU = { "Оформление плеера Spoken", "Текущая тема" },
    koKR = { "Spoken 플레이어 모양", "현재 테마" },
    zhCN = { "Spoken 播放器外观", "当前主题" },
    zhTW = { "Spoken 播放器外觀", "目前主題" },
}
for loc, list in pairs(SPOKEN_SKIN) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.SPOKEN_SKIN, dest.SPOKEN_SKIN_FOLLOW = list[1], list[2] end
end

-- Bouton de bascule bulle / lecteur Spoken, dans le coin de la roue.
local SPOKEN_BUTTON = {
    enUS = "Show a button on the wheel to switch between the bubble and Spoken's player",
    frFR = "Afficher un bouton sur la roue pour basculer entre la bulle et le lecteur Spoken",
    deDE = "Eine Schaltfläche am Rad anzeigen, um zwischen Sprechblase und Spoken-Player zu wechseln",
    esES = "Mostrar un botón en la rueda para alternar entre el bocadillo y el reproductor de Spoken",
    esMX = "Mostrar un botón en la rueda para alternar entre el globo y el reproductor de Spoken",
    itIT = "Mostra un pulsante sulla ruota per passare dal fumetto al lettore di Spoken",
    ptBR = "Mostrar um botão na roda para alternar entre o balão e o reprodutor do Spoken",
    ruRU = "Показывать на колесе кнопку переключения между облачком и плеером Spoken",
    koKR = "휠에 말풍선과 Spoken 플레이어를 전환하는 버튼 표시",
    zhCN = "在轮盘上显示在气泡和 Spoken 播放器之间切换的按钮",
    zhTW = "在輪盤上顯示在氣泡和 Spoken 播放器之間切換的按鈕",
}
for loc, text in pairs(SPOKEN_BUTTON) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.SPOKEN_BUTTON = text end
end

-- Lignes "Habillage" de la section Spoken.
local SKIN_ROWS = {
    enUS = { "NPC voices", "Zone narration", "Books" }, frFR = { "Voix des PNJ", "Narration des zones", "Livres" },
    deDE = { "NSC-Stimmen", "Gebietserzählung", "Bücher" }, esES = { "Voces de PNJ", "Narración de zonas", "Libros" },
    esMX = { "Voces de PNJ", "Narración de zonas", "Libros" }, itIT = { "Voci dei PNG", "Narrazione delle zone", "Libri" },
    ptBR = { "Vozes dos NPCs", "Narração das zonas", "Livros" }, ruRU = { "Голоса NPC", "Рассказ о зонах", "Книги" },
    koKR = { "NPC 음성", "지역 내레이션", "책" }, zhCN = { "NPC 语音", "区域旁白", "书籍" }, zhTW = { "NPC 語音", "區域旁白", "書籍" },
}
for loc, list in pairs(SKIN_ROWS) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.SKIN_ROW_VOICE, dest.SKIN_ROW_PLACE, dest.SKIN_ROW_BOOK = list[1], list[2], list[3] end
end

-- Habillage "papier des livres de Storytale" dans les listes de themes (Spoken).
local SKIN_PAPER = {
    enUS = "Book page", frFR = "Page de livre", deDE = "Buchseite", esES = "Página de libro", esMX = "Página de libro",
    itIT = "Pagina di libro", ptBR = "Página de livro", ruRU = "Книжная страница", koKR = "책 페이지",
    zhCN = "书页", zhTW = "書頁",
}
for loc, text in pairs(SKIN_PAPER) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.SKIN_PAPER = text end
end

-- Ou s'affiche la replique du PNJ (meme reglage que le bouton de la roue).
local TEXT_IN = {
    enUS = { "Show the NPC's line in:", "Storytale", "Spoken's player" },
    frFR = { "Afficher la réplique du PNJ dans :", "Storytale", "Le lecteur Spoken" },
    deDE = { "Text des NSCs anzeigen in:", "Storytale", "Spoken-Player" },
    esES = { "Mostrar la frase del PNJ en:", "Storytale", "Reproductor de Spoken" },
    esMX = { "Mostrar la frase del PNJ en:", "Storytale", "Reproductor de Spoken" },
    itIT = { "Mostra la battuta del PNG in:", "Storytale", "Lettore di Spoken" },
    ptBR = { "Mostrar a fala do NPC em:", "Storytale", "Reprodutor do Spoken" },
    ruRU = { "Показывать реплику NPC в:", "Storytale", "Плеер Spoken" },
    koKR = { "NPC 대사 표시 위치:", "Storytale", "Spoken 플레이어" },
    zhCN = { "NPC 台词显示在：", "Storytale", "Spoken 播放器" },
    zhTW = { "NPC 台詞顯示在：", "Storytale", "Spoken 播放器" },
}
for loc, list in pairs(TEXT_IN) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.TEXT_IN, dest.TEXT_IN_STORYTALE, dest.TEXT_IN_SPOKEN = list[1], list[2], list[3] end
end

-- Ligne "Plaques" de l'habillage Spoken.
local PLATE_ROW = {
    enUS = { "Plaques", "Same as the plaque" }, frFR = { "Plaques", "Comme la plaque" },
    deDE = { "Tafeln", "Wie die Tafel" }, esES = { "Placas", "Como la placa" }, esMX = { "Placas", "Como la placa" },
    itIT = { "Targhe", "Come la targa" }, ptBR = { "Placas", "Como a placa" }, ruRU = { "Таблички", "Как у таблички" },
    koKR = { "명판", "명판과 동일" }, zhCN = { "铭牌", "与铭牌相同" }, zhTW = { "銘牌", "與銘牌相同" },
}
for loc, list in pairs(PLATE_ROW) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.SKIN_ROW_PLATE, dest.PLATE_FOLLOW = list[1], list[2] end
end

-- Narration de zone : suivre l'habillage des voix.
local PLACE_FOLLOW = {
    enUS = "Same as voices", frFR = "Comme les voix", deDE = "Wie die Stimmen", esES = "Como las voces",
    esMX = "Como las voces", itIT = "Come le voci", ptBR = "Como as vozes", ruRU = "Как у голосов",
    koKR = "음성과 동일", zhCN = "与语音相同", zhTW = "與語音相同",
}
for loc, text in pairs(PLACE_FOLLOW) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.PLACE_FOLLOW = text end
end

-- Theme Personnalise : nom, ligne des couleurs, les 4 couleurs, bouton "partir du theme actuel".
local CUSTOM_THEME = {
    enUS = { "Custom", "Custom theme colors:", "Background", "Border", "Text", "Highlight", "Copy colors from the selected theme" },
    frFR = { "Personnalisé", "Couleurs du thème Personnalisé :", "Fond", "Contour", "Texte", "Surbrillance", "Copier les couleurs du thème sélectionné" },
    deDE = { "Eigenes", "Farben des eigenen Themas:", "Hintergrund", "Rand", "Text", "Hervorhebung", "Farben des gewählten Themas kopieren" },
    esES = { "Personalizado", "Colores del tema personalizado:", "Fondo", "Borde", "Texto", "Resaltado", "Copiar los colores del tema seleccionado" },
    esMX = { "Personalizado", "Colores del tema personalizado:", "Fondo", "Borde", "Texto", "Resaltado", "Copiar los colores del tema seleccionado" },
    itIT = { "Personalizzato", "Colori del tema personalizzato:", "Sfondo", "Bordo", "Testo", "Evidenziazione", "Copia i colori del tema selezionato" },
    ptBR = { "Personalizado", "Cores do tema personalizado:", "Fundo", "Borda", "Texto", "Destaque", "Copiar as cores do tema selecionado" },
    ruRU = { "Свой", "Цвета своей темы:", "Фон", "Рамка", "Текст", "Выделение", "Скопировать цвета выбранной темы" },
    koKR = { "사용자 지정", "사용자 지정 테마 색상:", "배경", "테두리", "글자", "강조", "선택한 테마의 색상 복사" },
    zhCN = { "自定义", "自定义主题颜色：", "背景", "边框", "文字", "高亮", "复制所选主题的颜色" },
    zhTW = { "自訂", "自訂主題顏色：", "背景", "邊框", "文字", "高亮", "複製所選主題的顏色" },
}
for loc, list in pairs(CUSTOM_THEME) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then
        dest.THEME_CUSTOM, dest.CUSTOM_COLORS, dest.CUSTOM_BG, dest.CUSTOM_BORDER = list[1], list[2], list[3], list[4]
        dest.CUSTOM_TEXT, dest.CUSTOM_SEL, dest.CUSTOM_FROM_THEME = list[5], list[6], list[7]
    end
end

-- Option : cacher l'interface du jeu pendant les conversations et les livres.
local HIDE_UI = {
    enUS = "Hide the game interface during conversations and books",
    frFR = "Cacher l'interface du jeu pendant les dialogues et les livres",
    deDE = "Spieloberfläche während Gesprächen und Büchern ausblenden",
    esES = "Ocultar la interfaz del juego en conversaciones y libros",
    esMX = "Ocultar la interfaz del juego en conversaciones y libros",
    itIT = "Nascondi l'interfaccia di gioco durante dialoghi e libri",
    ptBR = "Ocultar a interface do jogo em conversas e livros",
    ruRU = "Скрывать интерфейс игры во время разговоров и чтения книг",
    koKR = "대화 및 책을 읽는 동안 게임 인터페이스 숨기기",
    zhCN = "对话和阅读书籍时隐藏游戏界面",
    zhTW = "對話和閱讀書籍時隱藏遊戲介面",
}
for loc, text in pairs(HIDE_UI) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.HIDE_UI = text end
end
-- Style de narrateur "Storytale" dans Spoken : description de sa carte (le titre reste Storytale).
local NARRATOR = {
    enUS = "Spoken's lines in a Storytale frame, in your theme (bubble or frame), with Spoken's portrait, captions and buttons.",
    frFR = "Les répliques de Spoken dans un cadre Storytale, à votre thème (bulle ou cadre), avec le portrait, les sous-titres et les boutons de Spoken.",
    deDE = "Spokens Zeilen in einem Storytale-Rahmen, in deinem Thema (Sprechblase oder Rahmen), mit Spokens Porträt, Untertiteln und Knöpfen.",
    esES = "Las frases de Spoken en un marco de Storytale, con tu tema (bocadillo o marco), con el retrato, los subtítulos y los botones de Spoken.",
    esMX = "Las frases de Spoken en un marco de Storytale, con tu tema (bocadillo o marco), con el retrato, los subtítulos y los botones de Spoken.",
    itIT = "Le battute di Spoken in una cornice di Storytale, con il tuo tema (fumetto o cornice), con ritratto, sottotitoli e pulsanti di Spoken.",
    ptBR = "As falas do Spoken em um quadro do Storytale, no seu tema (balão ou quadro), com o retrato, as legendas e os botões do Spoken.",
    ruRU = "Реплики Spoken в рамке Storytale, в вашей теме (облачко или рамка), с портретом, субтитрами и кнопками Spoken.",
    koKR = "Spoken의 대사를 Storytale 창에, 선택한 테마(말풍선 또는 창)로 표시합니다. Spoken의 초상화, 자막, 버튼 포함.",
    zhCN = "以你的主题（气泡或边框）在 Storytale 框中显示 Spoken 的台词，附带 Spoken 的头像、字幕和按钮。",
    zhTW = "以你的主題（氣泡或邊框）在 Storytale 框中顯示 Spoken 的台詞，附帶 Spoken 的頭像、字幕和按鈕。",
}
for loc, text in pairs(NARRATOR) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.NARRATOR_DESC = text end
end
-- Titre du style chez Spoken, qui ajoute " · Storytale" (le nom de l'addon) : "Storytale" s'y
-- lisait deux fois (Nearyn 06/12).
local NARRATOR_TITLE = {
    enUS = "Theme Frame", frFR = "Cadre du thème", deDE = "Themenrahmen", esES = "Marco del tema",
    esMX = "Marco del tema", itIT = "Cornice del tema", ptBR = "Moldura do tema", ruRU = "Рамка темы",
    koKR = "테마 창", zhCN = "主题框", zhTW = "主題框",
}
for loc, text in pairs(NARRATOR_TITLE) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.NARRATOR_TITLE = text end
end
-- Ce que "Cacher l'interface" garde visible (rien par defaut) : titre, puis discussion,
-- mini-carte, portraits, barres d'action, effets (ameliorations), suivi des quetes.
local HIDE_KEEP = {
    enUS = { "Keep visible:", "Chat", "Minimap", "Unit frames", "Action bars", "Buffs", "Quest tracker", "Names" },
    frFR = { "Garder visibles :", "Discussion", "Mini-carte", "Portraits", "Barres d'action", "Effets", "Suivi des quêtes", "Noms" },
    deDE = { "Sichtbar lassen:", "Chat", "Minimap", "Einheitenfenster", "Aktionsleisten", "Buffs", "Questverfolgung", "Namen" },
    esES = { "Mantener visibles:", "Chat", "Minimapa", "Marcos de unidad", "Barras de acción", "Beneficios", "Seguimiento", "Nombres" },
    esMX = { "Mantener visibles:", "Chat", "Minimapa", "Marcos de unidad", "Barras de acción", "Beneficios", "Seguimiento", "Nombres" },
    itIT = { "Lascia visibili:", "Chat", "Minimappa", "Riquadri unità", "Barre azione", "Benefici", "Missioni", "Nomi" },
    ptBR = { "Manter visíveis:", "Bate-papo", "Minimapa", "Quadros de unidade", "Barras de ação", "Bônus", "Missões", "Nomes" },
    ruRU = { "Оставить видимыми:", "Чат", "Миникарта", "Рамки юнитов", "Панели команд", "Эффекты", "Задания", "Имена" },
    koKR = { "계속 표시:", "대화창", "미니맵", "유닛 프레임", "행동 단축바", "강화 효과", "퀘스트 추적", "이름" },
    zhCN = { "保持显示：", "聊天", "小地图", "单位框体", "动作条", "增益效果", "任务追踪", "名字" },
    zhTW = { "保持顯示：", "聊天", "小地圖", "單位框架", "快捷列", "增益效果", "任務追蹤", "名字" },
}
for loc, v in pairs(HIDE_KEEP) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then
        dest.HIDE_KEEP, dest.HIDE_KEEP_CHAT, dest.HIDE_KEEP_MINIMAP, dest.HIDE_KEEP_UNITS = v[1], v[2], v[3], v[4]
        dest.HIDE_KEEP_BARS, dest.HIDE_KEEP_AURAS, dest.HIDE_KEEP_TRACKER, dest.HIDE_KEEP_NAMES = v[5], v[6], v[7], v[8]
    end
end

-- Option : illustration du lieu au-dessus de la petite fenetre de Spoken.
local ZONE_ART = {
    enUS = "Show place pictures in Spoken's small window",
    frFR = "Afficher les illustrations des lieux dans la petite fenêtre de Spoken",
    deDE = "Ortsbilder in Spokens kleinem Fenster zeigen",
    esES = "Mostrar las ilustraciones de los lugares en la ventana pequeña de Spoken",
    esMX = "Mostrar las ilustraciones de los lugares en la ventana pequeña de Spoken",
    itIT = "Mostra le illustrazioni dei luoghi nella finestra piccola di Spoken",
    ptBR = "Mostrar as ilustrações dos locais na janela pequena do Spoken",
    ruRU = "Показывать иллюстрации мест в маленьком окне Spoken",
    koKR = "Spoken 작은 창에 장소 그림 표시",
    zhCN = "在 Spoken 小窗口中显示地点插图",
    zhTW = "在 Spoken 小視窗中顯示地點插圖",
}
local ZONE_ART_PAPER = {
    enUS = "Keep the painted paper edge of the picture",
    frFR = "Garder le bord de papier peint de l'illustration",
    deDE = "Gemalten Papierrand des Bildes behalten",
    esES = "Conservar el borde de papel pintado de la ilustración",
    esMX = "Conservar el borde de papel pintado de la ilustración",
    itIT = "Mantieni il bordo di carta dipinto dell'illustrazione",
    ptBR = "Manter a borda de papel pintada da ilustração",
    ruRU = "Сохранять нарисованный бумажный край иллюстрации",
    koKR = "그림의 종이 테두리 유지",
    zhCN = "保留插图的纸张边缘",
    zhTW = "保留插圖的紙張邊緣",
}
for loc, text in pairs(ZONE_ART_PAPER) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.ZONE_ART_PAPER = text end
end
for loc, text in pairs(ZONE_ART) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.ZONE_ART = text end
end

-- Bibliotheque : titre, filtres, tri, ecrits pas encore trouves, messages, options.
-- { titre, tous, livres, lettres, plaques, A-Z, recents, pas encore trouve, vide, choisir,
--   option commune, option tous les livres, son aide, bouton d'ouverture }
local LIBRARY = {
    enUS = { "Library", "All", "Books", "Letters", "Plaques", "A-Z", "Recent", "not found yet",
        "Every book, letter or plaque you open is kept here, whole, to read again.", "Pick a book on the left.",
        "Library shared by all my characters", "Show every book",
        "Also lists the books not found yet, to read them now.", "Open the library" },
    frFR = { "Bibliothèque", "Tout", "Livres", "Lettres", "Plaques", "A-Z", "Récents", "pas encore trouvé",
        "Chaque livre, lettre ou plaque que vous ouvrez est rangé ici, en entier, pour être relu.", "Choisissez un livre à gauche.",
        "Bibliothèque commune à tous mes personnages", "Tous les livres",
        "Montre aussi les livres pas encore trouvés, pour les lire tout de suite.", "Ouvrir la bibliothèque" },
    deDE = { "Bibliothek", "Alle", "Bücher", "Briefe", "Tafeln", "A-Z", "Neueste", "noch nicht gefunden",
        "Jedes Buch, jeder Brief und jede Tafel, die du öffnest, wird hier vollständig aufbewahrt, zum erneuten Lesen.", "Wähle links ein Buch.",
        "Bibliothek für alle meine Charaktere", "Alle Bücher zeigen",
        "Zeigt auch noch nicht gefundene Bücher, um sie gleich zu lesen.", "Bibliothek öffnen" },
    esES = { "Biblioteca", "Todo", "Libros", "Cartas", "Placas", "A-Z", "Recientes", "aún no encontrado",
        "Cada libro, carta o placa que abres se guarda aquí, completo, para volver a leerlo.", "Elige un libro a la izquierda.",
        "Biblioteca común a todos mis personajes", "Todos los libros",
        "Muestra también los libros aún no encontrados, para leerlos ya.", "Abrir la biblioteca" },
    esMX = { "Biblioteca", "Todo", "Libros", "Cartas", "Placas", "A-Z", "Recientes", "aún no encontrado",
        "Cada libro, carta o placa que abres se guarda aquí, completo, para volver a leerlo.", "Elige un libro a la izquierda.",
        "Biblioteca común a todos mis personajes", "Todos los libros",
        "Muestra también los libros aún no encontrados, para leerlos ya.", "Abrir la biblioteca" },
    itIT = { "Biblioteca", "Tutto", "Libri", "Lettere", "Targhe", "A-Z", "Recenti", "non ancora trovato",
        "Ogni libro, lettera o targa che apri viene conservato qui, intero, per rileggerlo.", "Scegli un libro a sinistra.",
        "Biblioteca comune a tutti i miei personaggi", "Tutti i libri",
        "Mostra anche i libri non ancora trovati, per leggerli subito.", "Apri la biblioteca" },
    ptBR = { "Biblioteca", "Tudo", "Livros", "Cartas", "Placas", "A-Z", "Recentes", "ainda não encontrado",
        "Cada livro, carta ou placa que você abre fica guardado aqui, inteiro, para reler.", "Escolha um livro à esquerda.",
        "Biblioteca comum a todos os meus personagens", "Todos os livros",
        "Mostra também os livros ainda não encontrados, para lê-los já.", "Abrir a biblioteca" },
    ruRU = { "Библиотека", "Все", "Книги", "Письма", "Таблички", "А-Я", "Недавние", "ещё не найдено",
        "Каждая открытая книга, письмо или табличка хранится здесь целиком, чтобы перечитать.", "Выберите книгу слева.",
        "Общая библиотека для всех моих персонажей", "Все книги",
        "Показывает и ещё не найденные книги, чтобы прочитать их сразу.", "Открыть библиотеку" },
    koKR = { "서재", "전체", "책", "편지", "명판", "가나다", "최근", "아직 찾지 못함",
        "열어 본 모든 책, 편지, 명판이 통째로 여기에 보관되어 다시 읽을 수 있습니다.", "왼쪽에서 책을 고르세요.",
        "모든 캐릭터가 함께 쓰는 서재", "모든 책 표시",
        "아직 찾지 못한 책도 보여 주어 바로 읽을 수 있습니다.", "서재 열기" },
    zhCN = { "藏书馆", "全部", "书籍", "信件", "铭牌", "A-Z", "最近", "尚未找到",
        "你打开的每本书、每封信、每块铭牌都会完整保存在这里，可随时重读。", "在左侧选择一本书。",
        "所有角色共用藏书馆", "显示所有书籍",
        "也列出尚未找到的书，可立即阅读。", "打开藏书馆" },
    zhTW = { "藏書館", "全部", "書籍", "信件", "銘牌", "A-Z", "最近", "尚未找到",
        "你打開的每本書、每封信、每塊銘牌都會完整保存在這裡，可隨時重讀。", "在左側選擇一本書。",
        "所有角色共用藏書館", "顯示所有書籍",
        "也列出尚未找到的書，可立即閱讀。", "打開藏書館" },
}
-- (categorie des ecrits d'une page : rangee en parchemins sur les etageres, d'ou son nom)
local LIB_SCROLLS = { enUS = "Scrolls", frFR = "Parchemins", deDE = "Schriftrollen", esES = "Pergaminos",
    esMX = "Pergaminos", itIT = "Pergamene", ptBR = "Pergaminhos", ruRU = "Свитки", koKR = "두루마리",
    zhCN = "卷轴", zhTW = "卷軸" }
-- (tri "Tous les livres" : les ecrits trouves d'abord, puis les autres, chacun de A a Z)
local LIB_SORT_FOUND = { enUS = "Found first", frFR = "Trouvés d'abord", deDE = "Gefundene zuerst",
    esES = "Encontrados primero", esMX = "Encontrados primero", itIT = "Trovati prima", ptBR = "Encontrados primeiro",
    ruRU = "Сначала найденные", koKR = "찾은 책 먼저", zhCN = "已找到优先", zhTW = "已找到優先" }
-- (option : reliure de la couleur du livre du jeu)
local BOOK_COLOURS = { enUS = "Coloured books", frFR = "Livres colorés", deDE = "Farbige Bücher",
    esES = "Libros de colores", esMX = "Libros de colores", itIT = "Libri colorati", ptBR = "Livros coloridos",
    ruRU = "Цветные книги", koKR = "색깔 있는 책", zhCN = "彩色书籍", zhTW = "彩色書籍" }
for loc, v in pairs(LIBRARY) do
    if LIB_SCROLLS[loc] then v[4] = LIB_SCROLLS[loc] end
    local destF = (loc == "enUS") and enUS or T[loc]
    if destF then destF.LIB_SORT_FOUND = LIB_SORT_FOUND[loc]; destF.BOOK_COLOURS = BOOK_COLOURS[loc] end
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then
        dest.LIBRARY, dest.LIB_ALL, dest.LIB_BOOKS, dest.LIB_LETTERS, dest.LIB_PLATES = v[1], v[2], v[3], v[4], v[5]
        dest.LIB_SORT_AZ, dest.LIB_SORT_RECENT, dest.LIB_NOT_FOUND, dest.LIB_EMPTY, dest.LIB_PICK = v[6], v[7], v[8], v[9], v[10]
        dest.LIB_SHARED, dest.LIB_UNLOCK, dest.LIB_UNLOCK_TIP, dest.LIB_OPEN = v[11], v[12], v[13], v[14]
    end
end
local LIB_BG = {
    enUS = "Library background",
    frFR = "Fond de la bibliothèque",
    deDE = "Bibliothekshintergrund",
    esES = "Fondo de la biblioteca",
    esMX = "Fondo de la biblioteca",
    itIT = "Sfondo della biblioteca",
    ptBR = "Fundo da biblioteca",
    ruRU = "Фон библиотеки",
    koKR = "서재 배경",
    zhCN = "藏书馆背景",
    zhTW = "藏書館背景",
}
for loc, text in pairs(LIB_BG) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.LIB_BG = text end
end
local LIB_SIMPLE = {
    enUS = "Simple library (shelves only)",
    frFR = "Bibliothèque simple (étagères seules)",
    deDE = "Einfache Bibliothek (nur Regale)",
    esES = "Biblioteca simple (solo estantes)",
    esMX = "Biblioteca simple (solo estantes)",
    itIT = "Biblioteca semplice (solo scaffali)",
    ptBR = "Biblioteca simples (só prateleiras)",
    ruRU = "Простая библиотека (только полки)",
    koKR = "간단한 서재 (선반만)",
    zhCN = "简易藏书馆（仅书架）",
    zhTW = "簡易藏書館（僅書架）",
}
for loc, text in pairs(LIB_SIMPLE) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.LIB_SIMPLE = text end
end
local LIB_READ = {
    enUS = "Read",
    frFR = "Lire",
    deDE = "Lesen",
    esES = "Leer",
    esMX = "Leer",
    itIT = "Leggi",
    ptBR = "Ler",
    ruRU = "Читать",
    koKR = "읽기",
    zhCN = "阅读",
    zhTW = "閱讀",
}
for loc, text in pairs(LIB_READ) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.LIB_READ = text end
end
local LIB_NO_TEXT = {
    enUS = "Read before the library existed: open it again in game to keep its text.",
    frFR = "Lu avant la bibliothèque : rouvrez-le en jeu pour garder son texte.",
    deDE = "Vor der Bibliothek gelesen: öffne es im Spiel erneut, um seinen Text zu behalten.",
    esES = "Leído antes de la biblioteca: vuelve a abrirlo en el juego para guardar su texto.",
    esMX = "Leído antes de la biblioteca: vuelve a abrirlo en el juego para guardar su texto.",
    itIT = "Letto prima della biblioteca: riaprilo in gioco per conservarne il testo.",
    ptBR = "Lido antes da biblioteca: abra-o de novo no jogo para guardar o texto.",
    ruRU = "Прочитано до появления библиотеки: откройте снова в игре, чтобы сохранить текст.",
    koKR = "서재가 생기기 전에 읽음: 게임에서 다시 열면 내용이 보관됩니다.",
    zhCN = "在藏书馆出现前读过：在游戏中再次打开即可保存其内容。",
    zhTW = "在藏書館出現前讀過：在遊戲中再次打開即可保存其內容。",
}
for loc, text in pairs(LIB_NO_TEXT) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.LIB_NO_TEXT = text end
end
local LIB_PARTIAL = {
    enUS = "unfinished: read it further in game to keep the next pages",
    frFR = "inachevé : lisez la suite en jeu pour garder les pages suivantes",
    deDE = "unvollständig: lies im Spiel weiter, um die nächsten Seiten zu behalten",
    esES = "incompleto: sigue leyéndolo en el juego para guardar las páginas siguientes",
    esMX = "incompleto: sigue leyéndolo en el juego para guardar las páginas siguientes",
    itIT = "incompleto: continua a leggerlo in gioco per conservare le pagine successive",
    ptBR = "incompleto: continue lendo no jogo para guardar as próximas páginas",
    ruRU = "не дочитано: читайте дальше в игре, чтобы сохранить следующие страницы",
    koKR = "미완: 게임에서 이어 읽으면 다음 페이지가 보관됩니다",
    zhCN = "未读完：在游戏中继续阅读即可保存后续页面",
    zhTW = "未讀完：在遊戲中繼續閱讀即可保存後續頁面",
}
for loc, text in pairs(LIB_PARTIAL) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then
        dest.LIB_PARTIAL = text
    end
end

-- Carnet d'estampages (plaques, monuments, tombes) : son nom, et le texte quand il est vide.
local RUB = {
    enUS = { "Rubbings", "Every plaque, monument or tombstone you read is copied here.", "Preview" },
    frFR = { "Estampages", "Chaque plaque, monument ou pierre tombale que vous lisez est recopié ici.", "Aperçu" },
    deDE = { "Abriebe", "Jede Tafel, jedes Denkmal und jeder Grabstein, den Ihr lest, wird hier abgerieben.", "Vorschau" },
    esES = { "Calcos", "Cada placa, monumento o lápida que leas se calca aquí.", "Vista previa" },
    esMX = { "Calcos", "Cada placa, monumento o lápida que leas se calca aquí.", "Vista previa" },
    itIT = { "Ricalchi", "Ogni targa, monumento o lapide che leggi viene ricalcata qui.", "Anteprima" },
    ptBR = { "Decalques", "Cada placa, monumento ou lápide que você ler é decalcada aqui.", "Prévia" },
    ruRU = { "Оттиски", "Каждая прочитанная табличка, памятник или надгробие копируется сюда.", "Просмотр" },
    koKR = { "탁본", "읽은 모든 명판, 기념비, 묘비가 여기에 탁본으로 남습니다.", "미리 보기" },
    zhCN = { "拓本", "你读过的每块铭牌、纪念碑和墓碑都会拓印在这里。", "预览" },
    zhTW = { "拓本", "你讀過的每塊銘牌、紀念碑和墓碑都會拓印在這裡。", "預覽" },
}
for loc, v in pairs(RUB) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.RUB_TITLE, dest.RUB_EMPTY, dest.RUB_PREVIEW = v[1], v[2], v[3] end
end

-- Steles gravees de runes : "Traduire" montre le texte, "Original" revient aux runes.
local RUNES = {
    enUS = { "Translate", "Original" }, frFR = { "Traduire", "Original" }, deDE = { "Übersetzen", "Original" },
    esES = { "Traducir", "Original" }, esMX = { "Traducir", "Original" }, itIT = { "Traduci", "Originale" },
    ptBR = { "Traduzir", "Original" }, ruRU = { "Перевести", "Оригинал" }, koKR = { "번역", "원본" },
    zhCN = { "翻译", "原文" }, zhTW = { "翻譯", "原文" },
}
for loc, v in pairs(RUNES) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.RUNE_TRANSLATE, dest.RUNE_ORIGINAL = v[1], v[2] end
end

-- Bibliotheque activee (decochee : plus rien ne l'ouvre, ni clic droit, ni raccourci).
local LIB_ENABLE = {
    enUS = { "Enable the library", "Click: options. Drag: move this button." },
    frFR = { "Activer la bibliothèque", "Clic : options. Glisser : déplacer ce bouton." },
    deDE = { "Bibliothek aktivieren", "Klick: Optionen. Ziehen: Knopf verschieben." },
    esES = { "Activar la biblioteca", "Clic: opciones. Arrastrar: mover este botón." },
    esMX = { "Activar la biblioteca", "Clic: opciones. Arrastrar: mover este botón." },
    itIT = { "Attiva la biblioteca", "Clic: opzioni. Trascina: sposta questo pulsante." },
    ptBR = { "Ativar a biblioteca", "Clique: opções. Arrastar: mover este botão." },
    ruRU = { "Включить библиотеку", "Щелчок: настройки. Перетащить: переместить кнопку." },
    koKR = { "서재 사용", "클릭: 설정. 드래그: 버튼 이동." },
    zhCN = { "启用藏书馆", "点击：设置。拖动：移动此按钮。" },
    zhTW = { "啟用藏書館", "點擊：設定。拖曳：移動此按鈕。" },
}
local FLIGHT_KEYS = {
    enUS = "Flight master: numbers, list and search",
    frFR = "Maître de vol : numéros, liste et recherche",
    deDE = "Flugmeister: Nummern, Liste und Suche",
    esES = "Maestro de vuelo: números, lista y búsqueda",
    esMX = "Maestro de vuelo: números, lista y búsqueda",
    itIT = "Maestro di volo: numeri, elenco e ricerca",
    ptBR = "Mestre de voo: números, lista e busca",
    ruRU = "Распорядитель полетов: номера, список и поиск",
    koKR = "비행 조련사: 번호, 목록 및 검색",
    zhCN = "飞行管理员：编号、列表和搜索",
    zhTW = "飛行管理員：編號、列表和搜尋",
}
-- Maitre de vol en conversation (FlightTalk.lua, 14/12)
local FLIGHT_TALK = {
    enUS = { greet = { "Where are you headed, friend?", "Need a ride? Where to?", "The skies are clear. Where shall we fly?" },
        region = "%s, then. Where exactly?", go = "To %s it is. That'll be %s. Hold on tight!", gofree = "To %s it is. Hold on tight!",
        map = "Show me the map", elsewhere = "Elsewhere", opt = "Flight master in conversation" },
    frFR = { greet = { "Où allez-vous, l'ami ?", "Besoin d'un vol ? Pour où ?", "Le ciel est dégagé. Où voulez-vous aller ?" },
        region = "%s, alors. Où exactement ?", go = "Direction %s. Ça fera %s. Accrochez-vous !", gofree = "Direction %s. Accrochez-vous !",
        map = "Montrez-moi la carte", elsewhere = "Ailleurs", opt = "Maître de vol en conversation" },
    deDE = { greet = { "Wohin soll es gehen, Freund?", "Braucht Ihr einen Flug? Wohin?", "Der Himmel ist klar. Wohin wollen wir fliegen?" },
        region = "%s also. Wohin genau?", go = "Nach %s also. Das macht %s. Haltet Euch gut fest!", gofree = "Nach %s also. Haltet Euch gut fest!",
        map = "Zeigt mir die Karte", elsewhere = "Anderswo", opt = "Flugmeister im Gespräch" },
    esES = { greet = { "¿Adónde os dirigís, amigo?", "¿Necesitáis volar? ¿Adónde?", "El cielo está despejado. ¿Adónde volamos?" },
        region = "%s, entonces. ¿Adónde exactamente?", go = "Rumbo a %s. Serán %s. ¡Agarraos bien!", gofree = "Rumbo a %s. ¡Agarraos bien!",
        map = "Muéstrame el mapa", elsewhere = "Otros lugares", opt = "Maestro de vuelo en conversación" },
    esMX = { greet = { "¿Adónde te diriges, amigo?", "¿Necesitas volar? ¿Adónde?", "El cielo está despejado. ¿Adónde volamos?" },
        region = "%s, entonces. ¿Adónde exactamente?", go = "Rumbo a %s. Serán %s. ¡Agárrate bien!", gofree = "Rumbo a %s. ¡Agárrate bien!",
        map = "Muéstrame el mapa", elsewhere = "Otros lugares", opt = "Maestro de vuelo en conversación" },
    itIT = { greet = { "Dove sei diretto, amico?", "Ti serve un passaggio? Per dove?", "Il cielo è sereno. Dove voliamo?" },
        region = "%s, allora. Dove esattamente?", go = "Si va a %s. Fanno %s. Tieniti forte!", gofree = "Si va a %s. Tieniti forte!",
        map = "Mostrami la mappa", elsewhere = "Altrove", opt = "Maestro di volo in conversazione" },
    ptBR = { greet = { "Para onde vai, amigo?", "Precisa de um voo? Para onde?", "O céu está limpo. Para onde vamos voar?" },
        region = "%s, então. Para onde exatamente?", go = "Rumo a %s. Vai custar %s. Segure firme!", gofree = "Rumo a %s. Segure firme!",
        map = "Mostre-me o mapa", elsewhere = "Outros lugares", opt = "Mestre de voo em conversa" },
    ruRU = { greet = { "Куда направляетесь, друг?", "Нужен полет? Куда?", "Небо ясное. Куда летим?" },
        region = "Значит, %s. Куда именно?", go = "Летим: %s. С вас %s. Держитесь крепче!", gofree = "Летим: %s. Держитесь крепче!",
        map = "Покажите карту", elsewhere = "Другие места", opt = "Распорядитель полетов в диалоге" },
    koKR = { greet = { "어디로 가시겠습니까, 친구?", "비행이 필요하신가요? 어디로요?", "하늘이 맑군요. 어디로 날아갈까요?" },
        region = "%s 말이군요. 정확히 어디로요?", go = "%s(으)로 가는군요. %s입니다. 꽉 잡으세요!", gofree = "%s(으)로 가는군요. 꽉 잡으세요!",
        map = "지도를 보여 주세요", elsewhere = "기타 지역", opt = "대화형 비행 조련사" },
    zhCN = { greet = { "朋友，你要去哪儿？", "需要飞行吗？去哪儿？", "天空晴朗。我们飞去哪儿？" },
        region = "%s啊。具体去哪儿？", go = "去%s。需要%s。抓紧了！", gofree = "去%s。抓紧了！",
        map = "给我看看地图", elsewhere = "其他地方", opt = "飞行管理员对话模式" },
    zhTW = { greet = { "朋友，你要去哪裡？", "需要飛行嗎？去哪裡？", "天空晴朗。我們飛去哪裡？" },
        region = "%s啊。具體去哪裡？", go = "去%s。需要%s。抓緊了！", gofree = "去%s。抓緊了！",
        map = "給我看看地圖", elsewhere = "其他地方", opt = "飛行管理員對話模式" },
}
local FLIGHT_CARNET = {
    enUS = { "Flight routes", "%d destinations", "%d stops" }, frFR = { "Routes aériennes", "%d destinations", "%d escales" },
    deDE = { "Flugrouten", "%d Ziele", "%d Zwischenstopps" }, esES = { "Rutas de vuelo", "%d destinos", "%d escalas" },
    esMX = { "Rutas de vuelo", "%d destinos", "%d escalas" }, itIT = { "Rotte di volo", "%d destinazioni", "%d scali" },
    ptBR = { "Rotas de voo", "%d destinos", "%d escalas" }, ruRU = { "Маршруты полетов", "Пунктов назначения: %d", "Пересадок: %d" },
    koKR = { "비행 경로", "목적지 %d곳", "경유 %d회" }, zhCN = { "飞行路线", "%d个目的地", "%d次中转" }, zhTW = { "飛行路線", "%d個目的地", "%d次中轉" },
}
for loc, t in pairs(FLIGHT_CARNET) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.FT_CARNET, dest.FT_DESTS, dest.FT_STOPS = t[1], t[2], t[3] end
end
for loc, t in pairs(FLIGHT_TALK) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then
        dest.FT_GREET, dest.FT_REGION, dest.FT_GO, dest.FT_GO_FREE = t.greet, t.region, t.go, t.gofree
        dest.FT_MAP, dest.FT_ELSEWHERE, dest.FLIGHT_TALK_OPT = t.map, t.elsewhere, t.opt
    end
end
local FLIGHT_TIME_SHOW = {
    enUS = "Show flight times", frFR = "Afficher la durée des vols", deDE = "Flugdauer anzeigen",
    esES = "Mostrar la duración de los vuelos", esMX = "Mostrar la duración de los vuelos",
    itIT = "Mostra la durata dei voli", ptBR = "Mostrar a duração dos voos", ruRU = "Показывать время полета",
    koKR = "비행 시간 표시", zhCN = "显示飞行时间", zhTW = "顯示飛行時間",
}
for loc, txt in pairs(FLIGHT_TIME_SHOW) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.FLIGHT_TIME_SHOW = txt end
end
local CINE_QUEST_INFO = {
    enUS = "Objectives and rewards", frFR = "Objectifs et récompenses", deDE = "Ziele und Belohnungen",
    esES = "Objetivos y recompensas", esMX = "Objetivos y recompensas", itIT = "Obiettivi e ricompense",
    ptBR = "Objetivos e recompensas", ruRU = "Задачи и награды", koKR = "목표 및 보상",
    zhCN = "目标和奖励", zhTW = "目標和獎勵",
}
local CINE_LINKS = {
    enUS = { "Hide", "Details" }, frFR = { "Masquer", "Détails" }, deDE = { "Ausblenden", "Details" },
    esES = { "Ocultar", "Detalles" }, esMX = { "Ocultar", "Detalles" }, itIT = { "Nascondi", "Dettagli" },
    ptBR = { "Ocultar", "Detalhes" }, ruRU = { "Скрыть", "Подробности" }, koKR = { "숨기기", "세부 정보" },
    zhCN = { "隐藏", "详情" }, zhTW = { "隱藏", "詳情" },
}
for loc, t in pairs(CINE_LINKS) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.CINE_HIDE, dest.CINE_DETAILS = t[1], t[2] end
end
for loc, txt in pairs(CINE_QUEST_INFO) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.CINE_QUEST_INFO = txt end
end
for loc, txt in pairs(FLIGHT_KEYS) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.FLIGHT_KEYS = txt end
end
-- Bascule unique du narrateur de Spoken vers "Cadre du theme" (1.19.5).
local NARRATOR_SWITCHED = {
    enUS = "Spoken's narrator now uses the \"Theme Frame · Storytale\" style: same look. You can change it any time in Spoken's options.",
    frFR = "Le narrateur de Spoken utilise maintenant le style « Cadre du thème · Storytale » : même apparence. Vous pouvez le changer à tout moment dans les options de Spoken.",
    deDE = "Spokens Erzähler nutzt jetzt den Stil „Themenrahmen · Storytale“: gleiches Aussehen. Jederzeit in Spokens Optionen änderbar.",
    esES = "El narrador de Spoken usa ahora el estilo «Marco del tema · Storytale»: mismo aspecto. Puedes cambiarlo cuando quieras en las opciones de Spoken.",
    esMX = "El narrador de Spoken usa ahora el estilo «Marco del tema · Storytale»: mismo aspecto. Puedes cambiarlo cuando quieras en las opciones de Spoken.",
    itIT = "Il narratore di Spoken ora usa lo stile «Cornice del tema · Storytale»: stesso aspetto. Puoi cambiarlo quando vuoi nelle opzioni di Spoken.",
    ptBR = "O narrador do Spoken agora usa o estilo \"Moldura do tema · Storytale\": mesma aparência. Você pode mudar a qualquer momento nas opções do Spoken.",
    ruRU = "Рассказчик Spoken теперь использует стиль «Рамка темы · Storytale»: тот же вид. Его можно сменить в настройках Spoken.",
    koKR = "Spoken 내레이터가 이제 \"테마 창 · Storytale\" 스타일을 사용합니다(같은 모습). Spoken 설정에서 언제든 바꿀 수 있습니다.",
    zhCN = "Spoken 的旁白现在使用“主题框 · Storytale”样式：外观相同。可随时在 Spoken 设置中更改。",
    zhTW = "Spoken 的旁白現在使用「主題框 · Storytale」樣式：外觀相同。可隨時在 Spoken 設定中更改。",
}
for loc, t in pairs(NARRATOR_SWITCHED) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.NARRATOR_SWITCHED = t end
end
-- Option du theme Cinematique : l'ancienne disposition (roue pres du PNJ).
local CINE_CLASSIC = {
    enUS = "Cinematic: wheel next to the NPC (old style)",
    frFR = "Cinématique : roue près du PNJ (ancien style)",
    deDE = "Kinomodus: Rad neben dem NSC (alter Stil)",
    esES = "Cinemático: rueda junto al PNJ (estilo antiguo)",
    esMX = "Cinemático: rueda junto al PNJ (estilo antiguo)",
    itIT = "Cinematico: ruota accanto al PNG (vecchio stile)",
    ptBR = "Cinemático: roda ao lado do PNJ (estilo antigo)",
    ruRU = "Кинорежим: колесо рядом с НИП (старый стиль)",
    koKR = "시네마틱: NPC 옆 선택지 (이전 방식)",
    zhCN = "电影模式：选项轮在NPC旁（旧样式）",
    zhTW = "電影模式：選項輪在NPC旁（舊樣式）",
}
for loc, t in pairs(CINE_CLASSIC) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.CINE_CLASSIC = t end
end
-- Texte grise de la recherche des vols : dit que les touches marchent (Nearyn 06/12).
local FLIGHT_HINT = {
    enUS = { "Search · keys 1-0 to fly", "%s choose · %s fly", "Search · %s list", "%s choose · %s fly · %s sort · %s list" },
    frFR = { "Rechercher · touches 1-0 pour voler", "%s choisir · %s voler", "Rechercher · %s liste", "%s choisir · %s voler · %s trier · %s liste" },
    deDE = { "Suchen · Tasten 1-0 zum Fliegen", "%s wählen · %s fliegen", "Suchen · %s Liste", "%s wählen · %s fliegen · %s sortieren · %s Liste" },
    esES = { "Buscar · teclas 1-0 para volar", "%s elegir · %s volar", "Buscar · %s lista", "%s elegir · %s volar · %s ordenar · %s lista" },
    esMX = { "Buscar · teclas 1-0 para volar", "%s elegir · %s volar", "Buscar · %s lista", "%s elegir · %s volar · %s ordenar · %s lista" },
    itIT = { "Cerca · tasti 1-0 per volare", "%s scegli · %s vola", "Cerca · %s elenco", "%s scegli · %s vola · %s ordina · %s elenco" },
    ptBR = { "Buscar · teclas 1-0 para voar", "%s escolher · %s voar", "Buscar · %s lista", "%s escolher · %s voar · %s ordenar · %s lista" },
    ruRU = { "Поиск · клавиши 1-0 для полета", "%s выбор · %s полет", "Поиск · %s список", "%s выбор · %s полет · %s сортировка · %s список" },
    koKR = { "검색 · 1-0 키로 비행", "%s 선택 · %s 비행", "검색 · %s 목록", "%s 선택 · %s 비행 · %s 정렬 · %s 목록" },
    zhCN = { "搜索 · 按 1-0 飞行", "%s 选择 · %s 飞行", "搜索 · %s 列表", "%s 选择 · %s 飞行 · %s 排序 · %s 列表" },
    zhTW = { "搜尋 · 按 1-0 飛行", "%s 選擇 · %s 飛行", "搜尋 · %s 列表", "%s 選擇 · %s 飛行 · %s 排序 · %s 列表" },
}
-- Hors de la liste de vols, a la manette : entrer dans la liste, trier (Nearyn 13/12).
local FLIGHT_HINT_OUT = {
    enUS = "Search · %s list · %s sort", frFR = "Rechercher · %s liste · %s trier", deDE = "Suchen · %s Liste · %s sortieren",
    esES = "Buscar · %s lista · %s ordenar", esMX = "Buscar · %s lista · %s ordenar", itIT = "Cerca · %s elenco · %s ordina",
    ptBR = "Buscar · %s lista · %s ordenar", ruRU = "Поиск · %s список · %s сортировка", koKR = "검색 · %s 목록 · %s 정렬",
    zhCN = "搜索 · %s 列表 · %s 排序", zhTW = "搜尋 · %s 列表 · %s 排序",
}
-- (carte d'OpenMap Flightmap a la manette : L1, R1, L1, R1, croix)
local FLIGHT_HINT_MAP = {
    enUS = "%s zoom in · %s zoom out · %s + %s + %s move the map",
    frFR = "%s zoomer · %s dézoomer · %s + %s + %s déplacer la carte",
    deDE = "%s vergrößern · %s verkleinern · %s + %s + %s Karte verschieben",
    esES = "%s acercar · %s alejar · %s + %s + %s mover el mapa",
    esMX = "%s acercar · %s alejar · %s + %s + %s mover el mapa",
    itIT = "%s ingrandisci · %s riduci · %s + %s + %s sposta la mappa",
    ptBR = "%s aproximar · %s afastar · %s + %s + %s mover o mapa",
    ruRU = "%s приблизить · %s отдалить · %s + %s + %s сдвинуть карту",
    koKR = "%s 확대 · %s 축소 · %s + %s + %s 지도 이동",
    zhCN = "%s 放大 · %s 缩小 · %s + %s + %s 移动地图",
    zhTW = "%s 放大 · %s 縮小 · %s + %s + %s 移動地圖",
}
for loc, t in pairs(FLIGHT_HINT_MAP) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.FLIGHT_HINT_MAP = t end
end
for loc, t in pairs(FLIGHT_HINT_OUT) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.FLIGHT_HINT_OUT = t end
end
for loc, t in pairs(FLIGHT_HINT) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.FLIGHT_HINT_KEYS, dest.FLIGHT_HINT_PAD, dest.FLIGHT_HINT_LIST, dest.FLIGHT_HINT_FOCUS = t[1], t[2], t[3], t[4] end
end
for loc, list in pairs(LIB_ENABLE) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.LIB_ENABLE, dest.MINIMAP_TIP_NOLIB = list[1], list[2] end
end

-- Bouton de la mini-carte : option, et son infobulle.
local MINIMAP = {
    enUS = { "Show the minimap button", "Click: options. Right-click: library. Drag: move this button." },
    frFR = { "Afficher le bouton de la mini-carte", "Clic : options. Clic droit : bibliothèque. Glisser : déplacer ce bouton." },
    deDE = { "Minikarten-Knopf anzeigen", "Klick: Optionen. Rechtsklick: Bibliothek. Ziehen: Knopf verschieben." },
    esES = { "Mostrar el botón del minimapa", "Clic: opciones. Clic derecho: biblioteca. Arrastrar: mover este botón." },
    esMX = { "Mostrar el botón del minimapa", "Clic: opciones. Clic derecho: biblioteca. Arrastrar: mover este botón." },
    itIT = { "Mostra il pulsante della minimappa", "Clic: opzioni. Clic destro: biblioteca. Trascina: sposta questo pulsante." },
    ptBR = { "Mostrar o botão do minimapa", "Clique: opções. Clique direito: biblioteca. Arrastar: mover este botão." },
    ruRU = { "Показывать кнопку у мини-карты", "Щелчок: настройки. Правый щелчок: библиотека. Перетащить: переместить кнопку." },
    koKR = { "미니맵 버튼 표시", "클릭: 설정. 오른쪽 클릭: 서재. 드래그: 버튼 이동." },
    zhCN = { "显示小地图按钮", "点击：设置。右键：藏书馆。拖动：移动此按钮。" },
    zhTW = { "顯示小地圖按鈕", "點擊：設定。右鍵：藏書館。拖曳：移動此按鈕。" },
}
for loc, list in pairs(MINIMAP) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.MINIMAP_BTN, dest.MINIMAP_TIP = list[1], list[2] end
end

-- Themes Personnalises enregistres : Enregistrer, liste, nom, suppression, liste vide, Supprimer.
local CUSTOM_PRESETS = {
    enUS = { "Save", "Saved themes", "Name of this theme:", "Delete the theme \"%s\"?", "No saved theme yet", "Delete" },
    frFR = { "Enregistrer", "Thèmes enregistrés", "Nom de ce thème :", "Supprimer le thème « %s » ?", "Aucun thème enregistré", "Supprimer" },
    deDE = { "Speichern", "Gespeicherte Themen", "Name dieses Themas:", "Das Thema „%s“ löschen?", "Noch kein gespeichertes Thema", "Löschen" },
    esES = { "Guardar", "Temas guardados", "Nombre de este tema:", "¿Borrar el tema «%s»?", "Aún no hay temas guardados", "Borrar" },
    esMX = { "Guardar", "Temas guardados", "Nombre de este tema:", "¿Borrar el tema «%s»?", "Aún no hay temas guardados", "Borrar" },
    itIT = { "Salva", "Temi salvati", "Nome di questo tema:", "Eliminare il tema «%s»?", "Nessun tema salvato", "Elimina" },
    ptBR = { "Salvar", "Temas salvos", "Nome deste tema:", "Excluir o tema «%s»?", "Nenhum tema salvo ainda", "Excluir" },
    ruRU = { "Сохранить", "Сохранённые темы", "Название темы:", "Удалить тему «%s»?", "Сохранённых тем пока нет", "Удалить" },
    koKR = { "저장", "저장된 테마", "테마 이름:", "「%s」 테마를 삭제할까요?", "저장된 테마가 없습니다", "삭제" },
    zhCN = { "保存", "已保存的主题", "主题名称：", "删除主题“%s”？", "还没有保存的主题", "删除" },
    zhTW = { "儲存", "已儲存的主題", "主題名稱：", "刪除主題「%s」？", "尚無已儲存的主題", "刪除" },
}
for loc, list in pairs(CUSTOM_PRESETS) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then
        dest.PRESET_SAVE, dest.PRESET_LIST, dest.PRESET_NAME = list[1], list[2], list[3]
        dest.PRESET_DELETE_ASK, dest.PRESET_EMPTY, dest.PRESET_DELETE = list[4], list[5], list[6]
    end
end

-- Noms des themes Halo d'ombre, Encre et or, Cinematique.
local EXP_THEMES = {
    enUS = { "Shadow Halo", "Ink & Gold", "Cinematic", "experimental" },
    frFR = { "Halo d'ombre", "Encre et or", "Cinématique", "expérimental" },
    deDE = { "Schattenhalo", "Tinte & Gold", "Filmisch", "experimentell" },
    esES = { "Halo de sombra", "Tinta y oro", "Cinemático", "experimental" },
    esMX = { "Halo de sombra", "Tinta y oro", "Cinemático", "experimental" },
    itIT = { "Alone d'ombra", "Inchiostro e oro", "Cinematico", "sperimentale" },
    ptBR = { "Halo de sombra", "Tinta e ouro", "Cinemático", "experimental" },
    ruRU = { "Ореол тени", "Чернила и золото", "Кинематограф", "эксперимент" },
    koKR = { "그림자 후광", "먹과 금", "시네마틱", "실험적" },
    zhCN = { "暗影光晕", "墨与金", "电影", "实验性" },
    zhTW = { "暗影光暈", "墨與金", "電影", "實驗性" },
}
for loc, list in pairs(EXP_THEMES) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then
        dest.THEME_HALO, dest.THEME_INK, dest.THEME_CINEMA = list[1], list[2], list[3]
    end
end

local BUBBLES_OPT = {
    enUS = "Show themes as bubbles (uncheck for frames)", frFR = "Afficher les thèmes en bulle (décocher pour des cadres)",
    deDE = "Themen als Sprechblasen anzeigen (abwählen für Rahmen)", esES = "Mostrar los temas como bocadillos (desmarcar para marcos)",
    esMX = "Mostrar los temas como globos (desmarcar para marcos)", itIT = "Mostra i temi come fumetti (deseleziona per i riquadri)",
    ptBR = "Mostrar os temas como balões (desmarque para molduras)", ruRU = "Показывать темы облачком (снимите для рамки)",
    koKR = "테마를 말풍선으로 표시 (해제하면 테두리)", zhCN = "以气泡显示主题（取消勾选则为边框）", zhTW = "以對話泡泡顯示主題（取消勾選則為邊框）",
}
for loc, v in pairs(BUBBLES_OPT) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.THEME_BUBBLES = v end
end

local BOOK_LOOK = {
    enUS = { "Book look:", "Automatic", "Note", "Open book", "Theme frame", "Close", "Mute voice", "Read aloud", "waiting for the conversation", "voice muted", "Reading queue", "Nothing waiting.", "Remove from the queue", "NPCs and books waiting to be read. Click one to hear it now; the others keep their place." },
    frFR = { "Aspect des livres :", "Automatique", "Note", "Livre ouvert", "Cadre du thème", "Fermer", "Couper la voix", "Lire à voix haute", "en attente de la conversation", "voix coupée", "File de lecture", "Rien en attente.", "Retirer de la file", "PNJ et livres en attente de lecture. Clique sur l'un d'eux pour l'écouter tout de suite ; les autres gardent leur place." },
}
for loc, l in pairs(BOOK_LOOK) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then
        dest.BOOK_LOOK, dest.BOOK_LOOK_AUTO, dest.BOOK_LOOK_NOTE, dest.BOOK_LOOK_BOOK = l[1], l[2], l[3], l[4]
        dest.BOOK_LOOK_FRAME, dest.BOOK_CLOSE, dest.BOOK_MUTE, dest.BOOK_UNMUTE = l[5], l[6], l[7], l[8]
        dest.SPOKEN_WAIT, dest.SPOKEN_MUTED = l[9], l[10]
        dest.SPOKEN_QUEUE, dest.SPOKEN_QUEUE_EMPTY, dest.SPOKEN_QUEUE_CLOSE, dest.SPOKEN_QUEUE_TIP = l[11], l[12], l[13], l[14]
    end
end

-- Options reorganisees (sections Apparence / Texte / Livres / Position / Commandes / Spoken).
local OPTS2 = {
    enUS = { SEC_THEME = "Appearance", SEC_BOOKS = "Books, letters and plaques", SEC_SPOKEN = "Spoken", BOOKS_HDR = "Books and letters",
        BOOK_LOOK = "Style:", BOOK_LOOK_NOTE = "Single page", BOOK_ADDON = "Storytale",
        BOOK_ADDON_TIP = "Shown by Storytale with a parchment theme (Gilded Vellum if a bubble theme is chosen).",
        PLATE_ADDON_TIP = "Shown by Storytale on a plaque of the matching material.",
        THEME_BUBBLES = "Show the theme as a bubble above the NPC (uncheck for a fixed frame)",
        WHEEL_THEME = "Also apply the theme to the choice wheel",
        SPOKEN_THEME = "Also apply the theme to Spoken's player",
        OPACITY_LBL = "Background opacity",
        FONT_SIZE = "Text size (bubble, frame, books)", CHOICE_SIZE = "Choice size",
        BOOK_STYLE = "Displayed by:", BOOK_READ = "I already know this tale.", BOOK_UNFINISHED = "I never finished this one...", BOOK_NEW = "I have never read this...", BOOK_READING = "I am reading this tale...",
        MENU_VOICE_TURN = "Voice follows my pages", BOOK_VOICE_TURN = "The voice follows the pages I turn (books read by Spoken)", BOOK_STOP_CLOSE = "Stop the voice when I close a book (Spoken)", MENU_STOP_CLOSE = "Stop voice on close", MENU_MARK = "Bookmark this page", ERR_NOTICE = "an error occurred. Type /storytale errors for details.", ERR_LOOP = "%s keeps failing and was stopped until /reload.", ERR_NONE = "no error this session.", ERR_CLEARED = "errors cleared.", MENU_VOICE = "Read aloud", MENU_TURN_FX = "Page animation", RIBBON_TIP = "Reading options", BOOK_TURN_FX = "Page-turn animation and sound for the open book", HIGHLIGHT_BTN = "Highlight", HIGHLIGHT_BTN_OFF = "Highlight: off", HIGHLIGHT_ON = "Highlight the words read", HIGHLIGHT_OFF = "Hide the highlight", AUTOSCROLL_STOP = "Stop following the voice", AUTOSCROLL_START = "Follow the voice", BOOK_AUTOSCROLL = "Books read aloud by Spoken follow the voice (scrolling, page turns)", SPOKEN_SMART = "Smart reading queue", SPOKEN_SMART_TIP = "Storytale decides who speaks first: greetings give way, quests are never cut, books wait for conversations. Uncheck to let Spoken manage its queue on its own, untouched.", READ_MARKS = "Show whether a book or plaque was already read (tooltip, Spoken queue)", PLATE_LOOK = "Plaque material:", PLACE_SKIN = "Zone narration window (places you enter):", PLACE_THEME = "Current theme", PLACE_PAPER = "Single page", QUEST_AUTO_W = "Quest preview width adapts to its text (uncheck to set it with its grip)", BOOK_TIP_CURSOR = "Show the tooltip of books and plaques at the mouse (instead of the screen corner)", PLATE_STONE = "Stone", PLATE_MARBLE = "Marble",
        PLATE_BRONZE = "Bronze", PLATE_SILVER = "Silver",
        PLATE_AUTO_TIP = "Uses the material of the plaque in the game. Pick another one to use it for every plaque.",
        SPOKEN_CHOICE = "Show a \"Spoken\" choice in the wheel",
        KEY_TOGGLE = "Key to switch between the bubble and Spoken's player:",
        SPOKEN_NEEDED = "Requires the Spoken addon.",
        SPOKEN_KEY_HINT = "Turn on the \"Spoken\" choice above to use this key.",
        RESET_ALL = "Reset this profile",
        PLATE_STYLE = "Engraved plaques (stone, marble, bronze, silver)", PLATE_ADDON = "Storytale",
        WHEEL_SIDE = "Choice wheel side:", SIDE_RIGHT = "Right of the NPC", SIDE_LEFT = "Left of the NPC",
        RESET_ALL_CONFIRM = "Reset the profile \"%s\" to how it was when Storytale was installed?" },
    frFR = { SEC_THEME = "Apparence", SEC_BOOKS = "Livres, lettres et plaques", SEC_SPOKEN = "Spoken", BOOKS_HDR = "Livres et lettres",
        BOOK_LOOK = "Style :", BOOK_LOOK_NOTE = "Page seule", BOOK_ADDON = "Storytale",
        BOOK_ADDON_TIP = "Affichés par Storytale avec un thème parchemin (Vélin doré si un thème bulle est choisi).",
        PLATE_ADDON_TIP = "Affichées par Storytale sur une plaque de la même matière.",
        THEME_BUBBLES = "Afficher le thème en bulle au-dessus du PNJ (décocher : cadre fixe)",
        WHEEL_THEME = "Appliquer aussi le thème à la roue des choix",
        SPOKEN_THEME = "Appliquer aussi le thème au lecteur de Spoken",
        OPACITY_LBL = "Opacité du fond",
        FONT_SIZE = "Taille du texte (bulle, cadre, livres)", CHOICE_SIZE = "Taille des choix",
        BOOK_STYLE = "Affichés par :", BOOK_READ = "Je connais déjà ce récit.", BOOK_UNFINISHED = "Je ne l'ai jamais terminé…", BOOK_NEW = "Je n'ai jamais lu ceci…", BOOK_READING = "Je suis en train de lire ce récit…",
        MENU_VOICE_TURN = "La voix suit mes pages", BOOK_VOICE_TURN = "La voix suit les pages que je tourne (livres lus par Spoken)", BOOK_STOP_CLOSE = "Couper la voix quand je ferme un livre (Spoken)", MENU_STOP_CLOSE = "Couper la voix à la fermeture", MENU_MARK = "Marquer cette page", ERR_NOTICE = "une erreur s'est produite. Tapez /storytale errors pour les détails.", ERR_LOOP = "%s échoue en boucle et a été coupé jusqu'au /reload.", ERR_NONE = "aucune erreur pendant cette session.", ERR_CLEARED = "erreurs effacées.", MENU_VOICE = "Lecture à voix haute", MENU_TURN_FX = "Animation des pages", RIBBON_TIP = "Options de lecture", BOOK_TURN_FX = "Animation et son des pages tournées (livre ouvert)", HIGHLIGHT_BTN = "Surbrillance", HIGHLIGHT_BTN_OFF = "Surbrillance : non", HIGHLIGHT_ON = "Surligner les mots lus", HIGHLIGHT_OFF = "Retirer la surbrillance", AUTOSCROLL_STOP = "Ne plus suivre la voix", AUTOSCROLL_START = "Suivre la voix", BOOK_AUTOSCROLL = "Les livres lus par Spoken suivent la voix (défilement, pages tournées)", SPOKEN_SMART = "File de lecture intelligente", SPOKEN_SMART_TIP = "Storytale décide qui parle en premier : les salutations cèdent la place, les quêtes ne sont jamais coupées, les livres attendent la fin des conversations. Décochez pour laisser Spoken gérer seul sa file, sans aucune modification.", READ_MARKS = "Indiquer si un livre ou une plaque a déjà été lu (infobulle, file Spoken)", PLATE_LOOK = "Matière de la plaque :", PLACE_SKIN = "Fenêtre de narration des zones (lieux où vous entrez) :", PLACE_THEME = "Thème actuel", PLACE_PAPER = "Page seule", QUEST_AUTO_W = "Largeur de l'aperçu de quête adaptée au texte (décocher pour la régler avec sa poignée)", BOOK_TIP_CURSOR = "Afficher l'infobulle des livres et plaques à la souris (au lieu du coin de l'écran)", PLATE_STONE = "Pierre", PLATE_MARBLE = "Marbre",
        PLATE_BRONZE = "Bronze", PLATE_SILVER = "Argent",
        PLATE_AUTO_TIP = "Utilise la matière de la plaque dans le jeu. Choisis-en une autre pour l'utiliser sur toutes les plaques.",
        SPOKEN_CHOICE = "Afficher un choix « Spoken » dans la roue",
        KEY_TOGGLE = "Touche pour basculer entre la bulle et le lecteur de Spoken :",
        SPOKEN_NEEDED = "Nécessite l'addon Spoken.",
        SPOKEN_KEY_HINT = "Active le choix « Spoken » ci-dessus pour utiliser cette touche.",
        RESET_ALL = "Réinitialiser ce profil",
        PLATE_STYLE = "Plaques gravées (pierre, marbre, bronze, argent)", PLATE_ADDON = "Storytale",
        WHEEL_SIDE = "Côté de la roue des choix :", SIDE_RIGHT = "À droite du PNJ", SIDE_LEFT = "À gauche du PNJ",
        RESET_ALL_CONFIRM = "Remettre le profil « %s » comme à l'installation de Storytale ?" },
}
for loc, list in pairs(OPTS2) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then for k, v in pairs(list) do dest[k] = v end end
end

-- Traductions des options recentes (autres langues que l'anglais et le francais).
local OPTS3 = {
    deDE = { MENU_VOICE_TURN = "Stimme folgt meinen Seiten", BOOK_VOICE_TURN = "Die Stimme folgt den Seiten, die ich umblättere (von Spoken gelesene Bücher)", BOOK_STOP_CLOSE = "Stimme beim Schließen eines Buches stoppen (Spoken)", MENU_STOP_CLOSE = "Stimme beim Schließen stoppen", MENU_MARK = "Seite markieren", ERR_NOTICE = "ein Fehler ist aufgetreten. Gib /storytale errors für Details ein.", ERR_LOOP = "%s schlägt ständig fehl und wurde bis zum /reload gestoppt.", ERR_NONE = "kein Fehler in dieser Sitzung.", ERR_CLEARED = "Fehler gelöscht.", MENU_VOICE = "Vorlesen", MENU_TURN_FX = "Seitenanimation", RIBBON_TIP = "Leseoptionen", BOOK_TURN_FX = "Animation und Geräusch beim Umblättern (offenes Buch)", HIGHLIGHT_BTN = "Hervorhebung", HIGHLIGHT_BTN_OFF = "Hervorhebung: aus", HIGHLIGHT_ON = "Gelesene Wörter hervorheben", HIGHLIGHT_OFF = "Hervorhebung ausblenden", AUTOSCROLL_STOP = "Stimme nicht mehr folgen", AUTOSCROLL_START = "Der Stimme folgen", BOOK_AUTOSCROLL = "Von Spoken vorgelesene Bücher folgen der Stimme (Scrollen, Umblättern)", SPOKEN_SMART = "Intelligente Lesewarteschlange", SPOKEN_SMART_TIP = "Storytale entscheidet, wer zuerst spricht: Begrüßungen weichen, Quests werden nie unterbrochen, Bücher warten auf das Ende von Gesprächen. Abwählen, damit Spoken seine Warteschlange unverändert selbst verwaltet.", SEC_BOOKS = "Bücher, Briefe und Tafeln", BOOKS_HDR = "Bücher und Briefe", BOOK_STYLE = "Angezeigt von:", BOOK_DUI = "DialogueUI", BOOK_BLIZZ = "Blizzard", BOOK_ADDON_TIP = "Von Storytale mit einem Pergament-Thema angezeigt (Goldenes Velin, wenn ein Sprechblasen-Thema gewählt ist).", BOOK_LOOK = "Stil:", BOOK_LOOK_AUTO = "Automatisch", BOOK_LOOK_NOTE = "Einzelne Seite", BOOK_LOOK_BOOK = "Offenes Buch", BOOK_LOOK_FRAME = "Themenrahmen", BOOK_CLOSE = "Schließen", BOOK_MUTE = "Stimme stumm", BOOK_UNMUTE = "Vorlesen", BOOK_READING = "Ich lese diese Geschichte gerade…", BOOK_NEW = "Das habe ich noch nie gelesen…", BOOK_UNFINISHED = "Das habe ich nie zu Ende gelesen…", BOOK_READ = "Diese Geschichte kenne ich schon.", READ_MARKS = "Anzeigen, ob ein Buch oder eine Tafel schon gelesen wurde (Tooltip, Spoken-Warteschlange)", BOOK_TIP_CURSOR = "Tooltip von Büchern und Tafeln an der Maus anzeigen (statt in der Bildschirmecke)", PLATE_STYLE = "Gravierte Tafeln (Stein, Marmor, Bronze, Silber)", PLATE_ADDON_TIP = "Von Storytale auf einer Tafel aus passendem Material angezeigt.", PLATE_LOOK = "Material der Tafel:", PLATE_STONE = "Stein", PLATE_MARBLE = "Marmor", PLATE_BRONZE = "Bronze", PLATE_SILVER = "Silber", PLATE_AUTO_TIP = "Verwendet das Material der Tafel im Spiel. Wähle ein anderes, um es für alle Tafeln zu nutzen.", QUEST_AUTO_W = "Breite der Questvorschau passt sich dem Text an (abwählen, um sie mit dem Griff einzustellen)", PLACE_SKIN = "Fenster der Gebietserzählung (betretene Orte):", PLACE_THEME = "Aktuelles Thema", PLACE_PAPER = "Einzelne Seite", CHOICE_SIZE = "Größe der Auswahl", WHEEL_SIDE = "Seite des Auswahlrads:", SIDE_RIGHT = "Rechts vom NPC", SIDE_LEFT = "Links vom NPC", RESET_ALL = "Dieses Profil zurücksetzen", RESET_ALL_CONFIRM = "Das Profil „%s“ auf den Stand nach der Installation von Storytale zurücksetzen?", SPOKEN_CHOICE = "Eine Auswahl „Spoken“ im Rad anzeigen", SPOKEN_KEY_HINT = "Aktiviere oben die Auswahl „Spoken“, um diese Taste zu verwenden.", SPOKEN_NEEDED = "Benötigt das Addon Spoken.", SPOKEN_MUTED = "Stimme stumm", SPOKEN_WAIT = "wartet auf das Gespräch", SPOKEN_QUEUE = "Lesewarteschlange", SPOKEN_QUEUE_CLOSE = "Aus der Warteschlange entfernen", SPOKEN_QUEUE_EMPTY = "Nichts in der Warteschlange.", SPOKEN_QUEUE_TIP = "NPCs und Bücher, die vorgelesen werden. Klicke auf einen, um ihn sofort zu hören; die anderen behalten ihren Platz.", THEME_FOLIO = "Folio", THEME_FOLIO_DARK = "Nacht-Folio", DM_FACTION = "Dunkelmond-Jahrmarkt", DM_TICKET = "Preisticket des Dunkelmond-Jahrmarkts" },
    esES = { MENU_VOICE_TURN = "La voz sigue mis páginas", BOOK_VOICE_TURN = "La voz sigue las páginas que paso (libros leídos por Spoken)", BOOK_STOP_CLOSE = "Detener la voz al cerrar un libro (Spoken)", MENU_STOP_CLOSE = "Detener la voz al cerrar", MENU_MARK = "Marcar esta página", ERR_NOTICE = "se produjo un error. Escribe /storytale errors para ver los detalles.", ERR_LOOP = "%s falla una y otra vez y se detuvo hasta el /reload.", ERR_NONE = "ningún error en esta sesión.", ERR_CLEARED = "errores borrados.", MENU_VOICE = "Leer en voz alta", MENU_TURN_FX = "Animación de páginas", RIBBON_TIP = "Opciones de lectura", BOOK_TURN_FX = "Animación y sonido al pasar página (libro abierto)", HIGHLIGHT_BTN = "Resaltado", HIGHLIGHT_BTN_OFF = "Resaltado: no", HIGHLIGHT_ON = "Resaltar las palabras leídas", HIGHLIGHT_OFF = "Quitar el resaltado", AUTOSCROLL_STOP = "Dejar de seguir la voz", AUTOSCROLL_START = "Seguir la voz", BOOK_AUTOSCROLL = "Los libros leídos por Spoken siguen la voz (desplazamiento, cambio de página)", SPOKEN_SMART = "Cola de lectura inteligente", SPOKEN_SMART_TIP = "Storytale decide quién habla primero: los saludos ceden el paso, las misiones nunca se cortan y los libros esperan a que terminen las conversaciones. Desmarca para que Spoken gestione su cola por sí solo, sin cambios.", SEC_BOOKS = "Libros, cartas y placas", BOOKS_HDR = "Libros y cartas", BOOK_STYLE = "Mostrados por:", BOOK_DUI = "DialogueUI", BOOK_BLIZZ = "Blizzard", BOOK_ADDON_TIP = "Mostrados por Storytale con un tema de pergamino (Vitela dorada si se elige un tema de bocadillo).", BOOK_LOOK = "Estilo:", BOOK_LOOK_AUTO = "Automático", BOOK_LOOK_NOTE = "Página única", BOOK_LOOK_BOOK = "Libro abierto", BOOK_LOOK_FRAME = "Marco del tema", BOOK_CLOSE = "Cerrar", BOOK_MUTE = "Silenciar voz", BOOK_UNMUTE = "Leer en voz alta", BOOK_READING = "Estoy leyendo este relato…", BOOK_NEW = "Nunca he leído esto…", BOOK_UNFINISHED = "Nunca lo terminé…", BOOK_READ = "Ya conozco este relato.", READ_MARKS = "Indicar si un libro o una placa ya se ha leído (descripción emergente, cola de Spoken)", BOOK_TIP_CURSOR = "Mostrar la descripción de libros y placas junto al ratón (en lugar de la esquina de la pantalla)", PLATE_STYLE = "Placas grabadas (piedra, mármol, bronce, plata)", PLATE_ADDON_TIP = "Mostradas por Storytale en una placa del material correspondiente.", PLATE_LOOK = "Material de la placa:", PLATE_STONE = "Piedra", PLATE_MARBLE = "Mármol", PLATE_BRONZE = "Bronce", PLATE_SILVER = "Plata", PLATE_AUTO_TIP = "Usa el material de la placa del juego. Elige otro para usarlo en todas las placas.", QUEST_AUTO_W = "Ancho de la vista previa de misión adaptado al texto (desmarcar para ajustarlo con su asa)", PLACE_SKIN = "Ventana de narración de zonas (lugares en los que entras):", PLACE_THEME = "Tema actual", PLACE_PAPER = "Página única", CHOICE_SIZE = "Tamaño de las opciones", WHEEL_SIDE = "Lado de la rueda de opciones:", SIDE_RIGHT = "A la derecha del PNJ", SIDE_LEFT = "A la izquierda del PNJ", RESET_ALL = "Restablecer este perfil", RESET_ALL_CONFIRM = "¿Dejar el perfil «%s» como al instalar Storytale?", SPOKEN_CHOICE = "Mostrar una opción «Spoken» en la rueda", SPOKEN_KEY_HINT = "Activa la opción «Spoken» de arriba para usar esta tecla.", SPOKEN_NEEDED = "Requiere el addon Spoken.", SPOKEN_MUTED = "voz silenciada", SPOKEN_WAIT = "esperando la conversación", SPOKEN_QUEUE = "Cola de lectura", SPOKEN_QUEUE_CLOSE = "Quitar de la cola", SPOKEN_QUEUE_EMPTY = "Nada en espera.", SPOKEN_QUEUE_TIP = "PNJ y libros a la espera de ser leídos. Haz clic en uno para oírlo ya; los demás conservan su lugar.", THEME_FOLIO = "Folio", THEME_FOLIO_DARK = "Folio nocturno", DM_FACTION = "Feria de la Luna Negra", DM_TICKET = "Boleto de premio de la Feria de la Luna Negra" },
    itIT = { MENU_VOICE_TURN = "La voce segue le mie pagine", BOOK_VOICE_TURN = "La voce segue le pagine che sfoglio (libri letti da Spoken)", BOOK_STOP_CLOSE = "Fermare la voce quando chiudo un libro (Spoken)", MENU_STOP_CLOSE = "Fermare la voce alla chiusura", MENU_MARK = "Segna questa pagina", ERR_NOTICE = "si è verificato un errore. Digita /storytale errors per i dettagli.", ERR_LOOP = "%s continua a fallire ed è stato fermato fino al /reload.", ERR_NONE = "nessun errore in questa sessione.", ERR_CLEARED = "errori cancellati.", MENU_VOICE = "Lettura ad alta voce", MENU_TURN_FX = "Animazione delle pagine", RIBBON_TIP = "Opzioni di lettura", BOOK_TURN_FX = "Animazione e suono del cambio pagina (libro aperto)", HIGHLIGHT_BTN = "Evidenziazione", HIGHLIGHT_BTN_OFF = "Evidenziazione: no", HIGHLIGHT_ON = "Evidenzia le parole lette", HIGHLIGHT_OFF = "Togli l'evidenziazione", AUTOSCROLL_STOP = "Non seguire più la voce", AUTOSCROLL_START = "Segui la voce", BOOK_AUTOSCROLL = "I libri letti da Spoken seguono la voce (scorrimento, cambio pagina)", SPOKEN_SMART = "Coda di lettura intelligente", SPOKEN_SMART_TIP = "Storytale decide chi parla per primo: i saluti cedono il passo, le missioni non vengono mai interrotte, i libri aspettano la fine delle conversazioni. Deseleziona per lasciare che Spoken gestisca la sua coda da solo, senza modifiche.", SEC_BOOKS = "Libri, lettere e targhe", BOOKS_HDR = "Libri e lettere", BOOK_STYLE = "Mostrati da:", BOOK_DUI = "DialogueUI", BOOK_BLIZZ = "Blizzard", BOOK_ADDON_TIP = "Mostrati da Storytale con un tema pergamena (Pergamena dorata se è scelto un tema a fumetto).", BOOK_LOOK = "Stile:", BOOK_LOOK_AUTO = "Automatico", BOOK_LOOK_NOTE = "Pagina singola", BOOK_LOOK_BOOK = "Libro aperto", BOOK_LOOK_FRAME = "Cornice del tema", BOOK_CLOSE = "Chiudi", BOOK_MUTE = "Silenzia voce", BOOK_UNMUTE = "Leggi ad alta voce", BOOK_READING = "Sto leggendo questo racconto…", BOOK_NEW = "Non l'ho mai letto…", BOOK_UNFINISHED = "Non l'ho mai finito…", BOOK_READ = "Conosco già questo racconto.", READ_MARKS = "Indicare se un libro o una targa è già stato letto (descrizione, coda di Spoken)", BOOK_TIP_CURSOR = "Mostrare la descrizione di libri e targhe vicino al mouse (invece che nell'angolo dello schermo)", PLATE_STYLE = "Targhe incise (pietra, marmo, bronzo, argento)", PLATE_ADDON_TIP = "Mostrate da Storytale su una targa del materiale corrispondente.", PLATE_LOOK = "Materiale della targa:", PLATE_STONE = "Pietra", PLATE_MARBLE = "Marmo", PLATE_BRONZE = "Bronzo", PLATE_SILVER = "Argento", PLATE_AUTO_TIP = "Usa il materiale della targa nel gioco. Scegline un altro per usarlo su tutte le targhe.", QUEST_AUTO_W = "Larghezza dell'anteprima missione adattata al testo (deseleziona per regolarla con la maniglia)", PLACE_SKIN = "Finestra di narrazione delle zone (luoghi in cui entri):", PLACE_THEME = "Tema attuale", PLACE_PAPER = "Pagina singola", CHOICE_SIZE = "Dimensione delle scelte", WHEEL_SIDE = "Lato della ruota delle scelte:", SIDE_RIGHT = "A destra del PNG", SIDE_LEFT = "A sinistra del PNG", RESET_ALL = "Ripristina questo profilo", RESET_ALL_CONFIRM = "Riportare il profilo «%s» a come era all'installazione di Storytale?", SPOKEN_CHOICE = "Mostrare una scelta «Spoken» nella ruota", SPOKEN_KEY_HINT = "Attiva la scelta «Spoken» qui sopra per usare questo tasto.", SPOKEN_NEEDED = "Richiede l'addon Spoken.", SPOKEN_MUTED = "voce silenziata", SPOKEN_WAIT = "in attesa della conversazione", SPOKEN_QUEUE = "Coda di lettura", SPOKEN_QUEUE_CLOSE = "Rimuovi dalla coda", SPOKEN_QUEUE_EMPTY = "Niente in attesa.", SPOKEN_QUEUE_TIP = "PNG e libri in attesa di essere letti. Cliccane uno per ascoltarlo subito; gli altri mantengono il loro posto.", THEME_FOLIO = "Folio", THEME_FOLIO_DARK = "Folio notturno", DM_FACTION = "Fiera di Lunacupa", DM_TICKET = "Biglietto premio della Fiera di Lunacupa" },
    ptBR = { MENU_VOICE_TURN = "A voz segue minhas páginas", BOOK_VOICE_TURN = "A voz segue as páginas que eu viro (livros lidos pelo Spoken)", BOOK_STOP_CLOSE = "Parar a voz ao fechar um livro (Spoken)", MENU_STOP_CLOSE = "Parar a voz ao fechar", MENU_MARK = "Marcar esta página", ERR_NOTICE = "ocorreu um erro. Digite /storytale errors para ver os detalhes.", ERR_LOOP = "%s continua falhando e foi parado até o /reload.", ERR_NONE = "nenhum erro nesta sessão.", ERR_CLEARED = "erros apagados.", MENU_VOICE = "Leitura em voz alta", MENU_TURN_FX = "Animação das páginas", RIBBON_TIP = "Opções de leitura", BOOK_TURN_FX = "Animação e som ao virar a página (livro aberto)", HIGHLIGHT_BTN = "Destaque", HIGHLIGHT_BTN_OFF = "Destaque: não", HIGHLIGHT_ON = "Destacar as palavras lidas", HIGHLIGHT_OFF = "Remover o destaque", AUTOSCROLL_STOP = "Parar de seguir a voz", AUTOSCROLL_START = "Seguir a voz", BOOK_AUTOSCROLL = "Os livros lidos pelo Spoken acompanham a voz (rolagem, virar páginas)", SPOKEN_SMART = "Fila de leitura inteligente", SPOKEN_SMART_TIP = "O Storytale decide quem fala primeiro: as saudações cedem a vez, as missões nunca são cortadas e os livros esperam o fim das conversas. Desmarque para deixar o Spoken gerenciar a fila sozinho, sem alterações.", SEC_BOOKS = "Livros, cartas e placas", BOOKS_HDR = "Livros e cartas", BOOK_STYLE = "Exibidos por:", BOOK_DUI = "DialogueUI", BOOK_BLIZZ = "Blizzard", BOOK_ADDON_TIP = "Exibidos pelo Storytale com um tema de pergaminho (Velino dourado se um tema de balão for escolhido).", BOOK_LOOK = "Estilo:", BOOK_LOOK_AUTO = "Automático", BOOK_LOOK_NOTE = "Página única", BOOK_LOOK_BOOK = "Livro aberto", BOOK_LOOK_FRAME = "Moldura do tema", BOOK_CLOSE = "Fechar", BOOK_MUTE = "Silenciar voz", BOOK_UNMUTE = "Ler em voz alta", BOOK_READING = "Estou lendo este relato…", BOOK_NEW = "Nunca li isto…", BOOK_UNFINISHED = "Nunca terminei este…", BOOK_READ = "Já conheço este relato.", READ_MARKS = "Indicar se um livro ou placa já foi lido (dica, fila do Spoken)", BOOK_TIP_CURSOR = "Mostrar a dica de livros e placas junto ao mouse (em vez do canto da tela)", PLATE_STYLE = "Placas gravadas (pedra, mármore, bronze, prata)", PLATE_ADDON_TIP = "Exibidas pelo Storytale numa placa do material correspondente.", PLATE_LOOK = "Material da placa:", PLATE_STONE = "Pedra", PLATE_MARBLE = "Mármore", PLATE_BRONZE = "Bronze", PLATE_SILVER = "Prata", PLATE_AUTO_TIP = "Usa o material da placa no jogo. Escolha outro para usá-lo em todas as placas.", QUEST_AUTO_W = "Largura da prévia da missão adaptada ao texto (desmarque para ajustá-la com a alça)", PLACE_SKIN = "Janela de narração das zonas (lugares em que você entra):", PLACE_THEME = "Tema atual", PLACE_PAPER = "Página única", CHOICE_SIZE = "Tamanho das escolhas", WHEEL_SIDE = "Lado da roda de escolhas:", SIDE_RIGHT = "À direita do NPC", SIDE_LEFT = "À esquerda do NPC", RESET_ALL = "Redefinir este perfil", RESET_ALL_CONFIRM = "Deixar o perfil «%s» como na instalação do Storytale?", SPOKEN_CHOICE = "Mostrar uma escolha «Spoken» na roda", SPOKEN_KEY_HINT = "Ative a escolha «Spoken» acima para usar esta tecla.", SPOKEN_NEEDED = "Requer o addon Spoken.", SPOKEN_MUTED = "voz silenciada", SPOKEN_WAIT = "aguardando a conversa", SPOKEN_QUEUE = "Fila de leitura", SPOKEN_QUEUE_CLOSE = "Remover da fila", SPOKEN_QUEUE_EMPTY = "Nada na espera.", SPOKEN_QUEUE_TIP = "NPCs e livros aguardando leitura. Clique em um para ouvi-lo agora; os outros mantêm o lugar.", THEME_FOLIO = "Fólio", THEME_FOLIO_DARK = "Fólio noturno", DM_FACTION = "Feira de Negraluna", DM_TICKET = "Bilhete de prêmio da Feira de Negraluna" },
    ruRU = { MENU_VOICE_TURN = "Голос следует за моими страницами", BOOK_VOICE_TURN = "Голос следует за страницами, которые я листаю (книги, читаемые Spoken)", BOOK_STOP_CLOSE = "Останавливать голос при закрытии книги (Spoken)", MENU_STOP_CLOSE = "Стоп голоса при закрытии", MENU_MARK = "Заложить эту страницу", ERR_NOTICE = "произошла ошибка. Введите /storytale errors, чтобы узнать подробности.", ERR_LOOP = "%s постоянно выдаёт ошибку и остановлен до /reload.", ERR_NONE = "в этом сеансе ошибок нет.", ERR_CLEARED = "ошибки очищены.", MENU_VOICE = "Чтение вслух", MENU_TURN_FX = "Анимация страниц", RIBBON_TIP = "Настройки чтения", BOOK_TURN_FX = "Анимация и звук перелистывания (открытая книга)", HIGHLIGHT_BTN = "Подсветка", HIGHLIGHT_BTN_OFF = "Подсветка: выкл.", HIGHLIGHT_ON = "Подсвечивать читаемые слова", HIGHLIGHT_OFF = "Убрать подсветку", AUTOSCROLL_STOP = "Не следовать за голосом", AUTOSCROLL_START = "Следовать за голосом", BOOK_AUTOSCROLL = "Книги, читаемые Spoken, следуют за голосом (прокрутка, перелистывание)", SPOKEN_SMART = "Умная очередь чтения", SPOKEN_SMART_TIP = "Storytale решает, кто говорит первым: приветствия уступают, задания никогда не обрываются, книги ждут окончания разговоров. Снимите, чтобы Spoken сам управлял своей очередью без изменений.", SEC_BOOKS = "Книги, письма и таблички", BOOKS_HDR = "Книги и письма", BOOK_STYLE = "Показывает:", BOOK_DUI = "DialogueUI", BOOK_BLIZZ = "Blizzard", BOOK_ADDON_TIP = "Показывает Storytale в стиле пергамента (Золочёный пергамент, если выбрана тема-облачко).", BOOK_LOOK = "Стиль:", BOOK_LOOK_AUTO = "Автоматически", BOOK_LOOK_NOTE = "Одна страница", BOOK_LOOK_BOOK = "Открытая книга", BOOK_LOOK_FRAME = "Рамка темы", BOOK_CLOSE = "Закрыть", BOOK_MUTE = "Без голоса", BOOK_UNMUTE = "Читать вслух", BOOK_READING = "Я читаю эту историю…", BOOK_NEW = "Я никогда это не читал…", BOOK_UNFINISHED = "Я так и не дочитал это…", BOOK_READ = "Эту историю я уже знаю.", READ_MARKS = "Показывать, прочитана ли книга или табличка (подсказка, очередь Spoken)", BOOK_TIP_CURSOR = "Показывать подсказку книг и табличек у курсора (а не в углу экрана)", PLATE_STYLE = "Гравированные таблички (камень, мрамор, бронза, серебро)", PLATE_ADDON_TIP = "Показывает Storytale на табличке из того же материала.", PLATE_LOOK = "Материал таблички:", PLATE_STONE = "Камень", PLATE_MARBLE = "Мрамор", PLATE_BRONZE = "Бронза", PLATE_SILVER = "Серебро", PLATE_AUTO_TIP = "Использует материал таблички из игры. Выберите другой, чтобы применить его ко всем табличкам.", QUEST_AUTO_W = "Ширина обзора задания подстраивается под текст (снимите, чтобы задать её ручкой)", PLACE_SKIN = "Окно рассказа о зонах (места, куда вы входите):", PLACE_THEME = "Текущая тема", PLACE_PAPER = "Одна страница", CHOICE_SIZE = "Размер вариантов", WHEEL_SIDE = "Сторона колеса выбора:", SIDE_RIGHT = "Справа от NPC", SIDE_LEFT = "Слева от NPC", RESET_ALL = "Сбросить этот профиль", RESET_ALL_CONFIRM = "Вернуть профиль «%s» к состоянию после установки Storytale?", SPOKEN_CHOICE = "Показывать вариант «Spoken» в колесе", SPOKEN_KEY_HINT = "Включите вариант «Spoken» выше, чтобы использовать эту клавишу.", SPOKEN_NEEDED = "Требуется аддон Spoken.", SPOKEN_MUTED = "голос выключен", SPOKEN_WAIT = "ждёт окончания разговора", SPOKEN_QUEUE = "Очередь чтения", SPOKEN_QUEUE_CLOSE = "Убрать из очереди", SPOKEN_QUEUE_EMPTY = "Очередь пуста.", SPOKEN_QUEUE_TIP = "NPC и книги в очереди на чтение. Нажмите, чтобы услышать сейчас; остальные сохранят место.", THEME_FOLIO = "Фолиант", THEME_FOLIO_DARK = "Ночной фолиант", DM_FACTION = "Ярмарка Новолуния", DM_TICKET = "Призовой билет Ярмарки Новолуния" },
    koKR = { MENU_VOICE_TURN = "목소리가 내 페이지를 따라감", BOOK_VOICE_TURN = "내가 넘기는 페이지를 목소리가 따라갑니다 (Spoken이 읽는 책)", BOOK_STOP_CLOSE = "책을 닫으면 목소리 멈추기 (Spoken)", MENU_STOP_CLOSE = "닫으면 목소리 멈춤", MENU_MARK = "이 페이지 표시", ERR_NOTICE = "오류가 발생했습니다. 자세한 내용은 /storytale errors 를 입력하세요.", ERR_LOOP = "%s 이(가) 계속 실패하여 /reload 까지 중지되었습니다.", ERR_NONE = "이번 세션에 오류가 없습니다.", ERR_CLEARED = "오류를 지웠습니다.", MENU_VOICE = "소리 내어 읽기", MENU_TURN_FX = "페이지 애니메이션", RIBBON_TIP = "읽기 설정", BOOK_TURN_FX = "페이지 넘김 애니메이션과 소리 (펼친 책)", HIGHLIGHT_BTN = "강조", HIGHLIGHT_BTN_OFF = "강조: 끔", HIGHLIGHT_ON = "읽는 단어 강조", HIGHLIGHT_OFF = "강조 끄기", AUTOSCROLL_STOP = "목소리 따라가기 끄기", AUTOSCROLL_START = "목소리 따라가기", BOOK_AUTOSCROLL = "Spoken이 읽는 책이 목소리를 따라갑니다 (스크롤, 페이지 넘김)", SPOKEN_SMART = "스마트 읽기 대기열", SPOKEN_SMART_TIP = "Storytale이 누가 먼저 말할지 정합니다: 인사는 양보하고, 퀘스트는 절대 끊기지 않으며, 책은 대화가 끝날 때까지 기다립니다. 해제하면 Spoken이 대기열을 그대로 직접 관리합니다.", SEC_BOOKS = "책, 편지, 명판", BOOKS_HDR = "책과 편지", BOOK_STYLE = "표시 방식:", BOOK_DUI = "DialogueUI", BOOK_BLIZZ = "Blizzard", BOOK_ADDON_TIP = "양피지 테마로 Storytale이 표시합니다 (말풍선 테마를 고르면 금박 양피지).", BOOK_LOOK = "스타일:", BOOK_LOOK_AUTO = "자동", BOOK_LOOK_NOTE = "한 페이지", BOOK_LOOK_BOOK = "펼친 책", BOOK_LOOK_FRAME = "테마 테두리", BOOK_CLOSE = "닫기", BOOK_MUTE = "음성 끄기", BOOK_UNMUTE = "소리 내어 읽기", BOOK_READING = "이 이야기를 읽는 중이다…", BOOK_NEW = "한 번도 읽어 본 적이 없다…", BOOK_UNFINISHED = "끝까지 읽지 못했다…", BOOK_READ = "이미 아는 이야기다.", READ_MARKS = "책이나 명판을 이미 읽었는지 표시 (툴팁, Spoken 대기열)", BOOK_TIP_CURSOR = "책과 명판 툴팁을 마우스 옆에 표시 (화면 모서리 대신)", PLATE_STYLE = "새겨진 명판 (돌, 대리석, 청동, 은)", PLATE_ADDON_TIP = "같은 재질의 명판으로 Storytale이 표시합니다.", PLATE_LOOK = "명판 재질:", PLATE_STONE = "돌", PLATE_MARBLE = "대리석", PLATE_BRONZE = "청동", PLATE_SILVER = "은", PLATE_AUTO_TIP = "게임 속 명판의 재질을 사용합니다. 다른 재질을 고르면 모든 명판에 적용됩니다.", QUEST_AUTO_W = "퀘스트 미리보기 너비를 글에 맞춤 (해제하면 손잡이로 조절)", PLACE_SKIN = "지역 내레이션 창 (들어가는 장소):", PLACE_THEME = "현재 테마", PLACE_PAPER = "한 페이지", CHOICE_SIZE = "선택지 크기", WHEEL_SIDE = "선택 휠 위치:", SIDE_RIGHT = "NPC 오른쪽", SIDE_LEFT = "NPC 왼쪽", RESET_ALL = "이 프로필 초기화", RESET_ALL_CONFIRM = "「%s」 프로필을 Storytale 설치 직후 상태로 되돌릴까요?", SPOKEN_CHOICE = "휠에 「Spoken」 선택지 표시", SPOKEN_KEY_HINT = "이 키를 쓰려면 위의 「Spoken」 선택지를 켜세요.", SPOKEN_NEEDED = "Spoken 애드온이 필요합니다.", SPOKEN_MUTED = "음성 꺼짐", SPOKEN_WAIT = "대화가 끝나길 기다리는 중", SPOKEN_QUEUE = "읽기 대기열", SPOKEN_QUEUE_CLOSE = "대기열에서 제거", SPOKEN_QUEUE_EMPTY = "대기 중인 항목이 없습니다.", SPOKEN_QUEUE_TIP = "읽기를 기다리는 NPC와 책입니다. 하나를 클릭하면 바로 들을 수 있고, 나머지는 순서를 유지합니다.", THEME_FOLIO = "폴리오", THEME_FOLIO_DARK = "밤의 폴리오", DM_FACTION = "다크문 유랑단", DM_TICKET = "다크문 유랑단 상품 교환권" },
    zhCN = { MENU_VOICE_TURN = "声音跟随我翻的页", BOOK_VOICE_TURN = "声音跟随我翻到的页面（Spoken 朗读的书）", BOOK_STOP_CLOSE = "关闭书本时停止朗读（Spoken）", MENU_STOP_CLOSE = "关闭时停止朗读", MENU_MARK = "标记此页", ERR_NOTICE = "发生了错误。输入 /storytale errors 查看详情。", ERR_LOOP = "%s 持续出错，已停止直到 /reload。", ERR_NONE = "本次会话没有错误。", ERR_CLEARED = "错误已清除。", MENU_VOICE = "朗读", MENU_TURN_FX = "翻页动画", RIBBON_TIP = "阅读选项", BOOK_TURN_FX = "翻页动画与音效（打开的书）", HIGHLIGHT_BTN = "高亮", HIGHLIGHT_BTN_OFF = "高亮：关", HIGHLIGHT_ON = "高亮朗读的词语", HIGHLIGHT_OFF = "取消高亮", AUTOSCROLL_STOP = "不再跟随声音", AUTOSCROLL_START = "跟随声音", BOOK_AUTOSCROLL = "Spoken 朗读的书籍跟随声音（滚动、翻页）", SPOKEN_SMART = "智能朗读队列", SPOKEN_SMART_TIP = "由 Storytale 决定谁先说话：问候会让位，任务绝不会被打断，书籍会等对话结束。取消勾选则由 Spoken 自行管理队列，不做任何更改。", SEC_BOOKS = "书籍、信件与铭牌", BOOKS_HDR = "书籍与信件", BOOK_STYLE = "显示方式：", BOOK_DUI = "DialogueUI", BOOK_BLIZZ = "Blizzard", BOOK_ADDON_TIP = "由 Storytale 以羊皮纸主题显示（选择气泡主题时为鎏金羊皮纸）。", BOOK_LOOK = "样式：", BOOK_LOOK_AUTO = "自动", BOOK_LOOK_NOTE = "单页", BOOK_LOOK_BOOK = "打开的书", BOOK_LOOK_FRAME = "主题边框", BOOK_CLOSE = "关闭", BOOK_MUTE = "静音", BOOK_UNMUTE = "朗读", BOOK_READING = "我正在读这个故事……", BOOK_NEW = "我从没读过这个……", BOOK_UNFINISHED = "我从没读完过……", BOOK_READ = "我已经知道这个故事了。", READ_MARKS = "显示书籍或铭牌是否已读（鼠标提示、Spoken 队列）", BOOK_TIP_CURSOR = "在鼠标旁显示书籍和铭牌的提示（而非屏幕角落）", PLATE_STYLE = "刻字铭牌（石、大理石、青铜、银）", PLATE_ADDON_TIP = "由 Storytale 以相同材质的铭牌显示。", PLATE_LOOK = "铭牌材质：", PLATE_STONE = "石", PLATE_MARBLE = "大理石", PLATE_BRONZE = "青铜", PLATE_SILVER = "银", PLATE_AUTO_TIP = "使用游戏中铭牌的材质。选择其他材质则所有铭牌都使用它。", QUEST_AUTO_W = "任务预览宽度随文字调整（取消勾选可用拖柄调整）", PLACE_SKIN = "区域旁白窗口（进入的地点）：", PLACE_THEME = "当前主题", PLACE_PAPER = "单页", CHOICE_SIZE = "选项大小", WHEEL_SIDE = "选项轮位置：", SIDE_RIGHT = "NPC 右侧", SIDE_LEFT = "NPC 左侧", RESET_ALL = "重置此配置文件", RESET_ALL_CONFIRM = "将配置文件「%s」恢复到刚安装 Storytale 时的状态？", SPOKEN_CHOICE = "在选项轮中显示「Spoken」选项", SPOKEN_KEY_HINT = "请先启用上方的「Spoken」选项以使用此按键。", SPOKEN_NEEDED = "需要 Spoken 插件。", SPOKEN_MUTED = "已静音", SPOKEN_WAIT = "等待对话结束", SPOKEN_QUEUE = "朗读队列", SPOKEN_QUEUE_CLOSE = "从队列移除", SPOKEN_QUEUE_EMPTY = "没有等待中的内容。", SPOKEN_QUEUE_TIP = "等待朗读的 NPC 与书籍。点击其中一个立即收听，其余保持顺序。", THEME_FOLIO = "对开本", THEME_FOLIO_DARK = "夜色对开本", DM_FACTION = "暗月马戏团", DM_TICKET = "暗月马戏团奖券" },
    zhTW = { MENU_VOICE_TURN = "聲音跟隨我翻的頁", BOOK_VOICE_TURN = "聲音跟隨我翻到的頁面（Spoken 朗讀的書）", BOOK_STOP_CLOSE = "關閉書本時停止朗讀（Spoken）", MENU_STOP_CLOSE = "關閉時停止朗讀", MENU_MARK = "標記此頁", ERR_NOTICE = "發生了錯誤。輸入 /storytale errors 查看詳情。", ERR_LOOP = "%s 持續出錯，已停止直到 /reload。", ERR_NONE = "本次工作階段沒有錯誤。", ERR_CLEARED = "錯誤已清除。", MENU_VOICE = "朗讀", MENU_TURN_FX = "翻頁動畫", RIBBON_TIP = "閱讀選項", BOOK_TURN_FX = "翻頁動畫與音效（打開的書）", HIGHLIGHT_BTN = "醒目標示", HIGHLIGHT_BTN_OFF = "醒目標示：關", HIGHLIGHT_ON = "醒目標示朗讀的詞語", HIGHLIGHT_OFF = "取消醒目標示", AUTOSCROLL_STOP = "不再跟隨聲音", AUTOSCROLL_START = "跟隨聲音", BOOK_AUTOSCROLL = "Spoken 朗讀的書籍跟隨聲音（捲動、翻頁）", SPOKEN_SMART = "智慧朗讀佇列", SPOKEN_SMART_TIP = "由 Storytale 決定誰先說話：問候會讓位，任務絕不會被打斷，書籍會等對話結束。取消勾選則由 Spoken 自行管理佇列，不做任何更改。", SEC_BOOKS = "書籍、信件與銘牌", BOOKS_HDR = "書籍與信件", BOOK_STYLE = "顯示方式：", BOOK_DUI = "DialogueUI", BOOK_BLIZZ = "Blizzard", BOOK_ADDON_TIP = "由 Storytale 以羊皮紙主題顯示（選擇對話泡泡主題時為鎏金羊皮紙）。", BOOK_LOOK = "樣式：", BOOK_LOOK_AUTO = "自動", BOOK_LOOK_NOTE = "單頁", BOOK_LOOK_BOOK = "打開的書", BOOK_LOOK_FRAME = "主題邊框", BOOK_CLOSE = "關閉", BOOK_MUTE = "靜音", BOOK_UNMUTE = "朗讀", BOOK_READING = "我正在讀這個故事……", BOOK_NEW = "我從沒讀過這個……", BOOK_UNFINISHED = "我從沒讀完過……", BOOK_READ = "我已經知道這個故事了。", READ_MARKS = "顯示書籍或銘牌是否已讀（滑鼠提示、Spoken 佇列）", BOOK_TIP_CURSOR = "在滑鼠旁顯示書籍和銘牌的提示（而非螢幕角落）", PLATE_STYLE = "刻字銘牌（石、大理石、青銅、銀）", PLATE_ADDON_TIP = "由 Storytale 以相同材質的銘牌顯示。", PLATE_LOOK = "銘牌材質：", PLATE_STONE = "石", PLATE_MARBLE = "大理石", PLATE_BRONZE = "青銅", PLATE_SILVER = "銀", PLATE_AUTO_TIP = "使用遊戲中銘牌的材質。選擇其他材質則所有銘牌都使用它。", QUEST_AUTO_W = "任務預覽寬度隨文字調整（取消勾選可用拖柄調整）", PLACE_SKIN = "區域旁白視窗（進入的地點）：", PLACE_THEME = "目前主題", PLACE_PAPER = "單頁", CHOICE_SIZE = "選項大小", WHEEL_SIDE = "選項輪位置：", SIDE_RIGHT = "NPC 右側", SIDE_LEFT = "NPC 左側", RESET_ALL = "重設此設定檔", RESET_ALL_CONFIRM = "將設定檔「%s」恢復到剛安裝 Storytale 時的狀態？", SPOKEN_CHOICE = "在選項輪中顯示「Spoken」選項", SPOKEN_KEY_HINT = "請先啟用上方的「Spoken」選項以使用此按鍵。", SPOKEN_NEEDED = "需要 Spoken 插件。", SPOKEN_MUTED = "已靜音", SPOKEN_WAIT = "等待對話結束", SPOKEN_QUEUE = "朗讀佇列", SPOKEN_QUEUE_CLOSE = "從佇列移除", SPOKEN_QUEUE_EMPTY = "沒有等待中的內容。", SPOKEN_QUEUE_TIP = "等待朗讀的 NPC 與書籍。點擊其中一個立即收聽，其餘保持順序。", THEME_FOLIO = "對開本", THEME_FOLIO_DARK = "夜色對開本", DM_FACTION = "暗月馬戲團", DM_TICKET = "暗月馬戲團獎券" },
}
OPTS3.esMX = OPTS3.esES
for loc, list in pairs(OPTS3) do
    if T[loc] then for k, v in pairs(list) do T[loc][k] = v end end
end

-- Lecteur Spoken depuis la manette (menu du bouton Y).
local SPOKEN_PAD = {
    enUS = { SPOKEN_NOTICE_TIP = "%d waiting: click to choose", SPOKEN_HELD = "in the queue", SPOKEN_HELD_TAG = "paused", PAD_SPOKEN_PAUSE = "Pause / Resume", PAD_SPOKEN_SKIP = "Skip" },
    frFR = { SPOKEN_NOTICE_TIP = "%d en attente : clique pour choisir", SPOKEN_HELD = "dans la file", SPOKEN_HELD_TAG = "à la demande", PAD_SPOKEN_PAUSE = "Pause / Reprise", PAD_SPOKEN_SKIP = "Passer" },
    deDE = { SPOKEN_NOTICE_TIP = "%d wartend: klicken zum Auswählen", SPOKEN_HELD = "in der Warteschlange", SPOKEN_HELD_TAG = "auf Abruf", PAD_SPOKEN_PAUSE = "Pause / Weiter", PAD_SPOKEN_SKIP = "Überspringen" },
    esES = { SPOKEN_NOTICE_TIP = "%d en espera: haz clic para elegir", SPOKEN_HELD = "en la cola", SPOKEN_HELD_TAG = "a demanda", PAD_SPOKEN_PAUSE = "Pausa / Reanudar", PAD_SPOKEN_SKIP = "Saltar" },
    itIT = { SPOKEN_NOTICE_TIP = "%d in attesa: clicca per scegliere", SPOKEN_HELD = "nella coda", SPOKEN_HELD_TAG = "a richiesta", PAD_SPOKEN_PAUSE = "Pausa / Riprendi", PAD_SPOKEN_SKIP = "Salta" },
    ptBR = { SPOKEN_NOTICE_TIP = "%d aguardando: clique para escolher", SPOKEN_HELD = "na fila", SPOKEN_HELD_TAG = "sob demanda", PAD_SPOKEN_PAUSE = "Pausar / Retomar", PAD_SPOKEN_SKIP = "Pular" },
    ruRU = { SPOKEN_NOTICE_TIP = "%d в ожидании: нажмите, чтобы выбрать", SPOKEN_HELD = "в очереди", SPOKEN_HELD_TAG = "по запросу", PAD_SPOKEN_PAUSE = "Пауза / Продолжить", PAD_SPOKEN_SKIP = "Пропустить" },
    koKR = { SPOKEN_NOTICE_TIP = "%d개 대기 중: 클릭하여 선택", SPOKEN_HELD = "대기열에", SPOKEN_HELD_TAG = "수동", PAD_SPOKEN_PAUSE = "일시정지 / 재개", PAD_SPOKEN_SKIP = "건너뛰기" },
    zhCN = { SPOKEN_NOTICE_TIP = "%d 个等待中：点击选择", SPOKEN_HELD = "在队列中", SPOKEN_HELD_TAG = "手动", PAD_SPOKEN_PAUSE = "暂停 / 继续", PAD_SPOKEN_SKIP = "跳过" },
    zhTW = { SPOKEN_NOTICE_TIP = "%d 個等待中：點擊選擇", SPOKEN_HELD = "在佇列中", SPOKEN_HELD_TAG = "手動", PAD_SPOKEN_PAUSE = "暫停 / 繼續", PAD_SPOKEN_SKIP = "跳過" },
}
SPOKEN_PAD.esMX = SPOKEN_PAD.esES
for loc, list in pairs(SPOKEN_PAD) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then for k, v in pairs(list) do dest[k] = v end end
end

-- Profils d'options.
local PROFILES = {
    enUS = { CAT_KEYS = "Keys and gamepad", PROFILE_FACTORY = "Defaults", PROFILE_USE_FACTORY = "Default options", PROFILE_BACK = "Back to \"%s\"", PROFILE_FACTORY_NOTE = "The Defaults profile is always as installed: changes made on it are not kept.",
        SEC_PROFILES = "Profiles", PROFILE_CUR = "Profile:", PROFILE_DEFAULT = "Main", PROFILE_USE = "Use", PROFILE_NEW = "New", PROFILE_COPY = "Copy", PROFILE_DEL = "Delete",
        PROFILE_NEWCHAR = "Use this profile for new characters", PROFILE_HINT = "Each profile keeps its own theme and Custom colours. Read books, heard lines and saved custom themes are shared by all profiles.",
        PROFILE_NAME_NEW = "Name of the new profile (default options):", PROFILE_NAME_COPY = "Name of the copy of this profile:",
        PROFILE_SWITCH_CONFIRM = "Use the profile \"%s\" on this character?\nThe interface will reload.",
        PROFILE_DEL_CONFIRM = "Delete the profile \"%s\"?\nCharacters using it go back to Main. The interface will reload." },
    frFR = { CAT_KEYS = "Touches et manette", PROFILE_FACTORY = "Par défaut", PROFILE_USE_FACTORY = "Options par défaut", PROFILE_BACK = "Revenir à « %s »", PROFILE_FACTORY_NOTE = "Le profil Par défaut reste toujours comme à l'installation : les changements faits dessus ne sont pas gardés.",
        SEC_PROFILES = "Profils", PROFILE_CUR = "Profil :", PROFILE_DEFAULT = "Principal", PROFILE_USE = "Utiliser", PROFILE_NEW = "Nouveau", PROFILE_COPY = "Copier", PROFILE_DEL = "Supprimer",
        PROFILE_NEWCHAR = "Utiliser ce profil pour les nouveaux personnages", PROFILE_HINT = "Chaque profil garde son thème et ses couleurs Personnalisé. Les livres lus, les répliques entendues et les thèmes perso enregistrés sont communs à tous les profils.",
        PROFILE_NAME_NEW = "Nom du nouveau profil (options par défaut) :", PROFILE_NAME_COPY = "Nom de la copie de ce profil :",
        PROFILE_SWITCH_CONFIRM = "Utiliser le profil « %s » sur ce personnage ?\nL'interface va se recharger.",
        PROFILE_DEL_CONFIRM = "Supprimer le profil « %s » ?\nLes personnages qui l'utilisent reviennent au profil Principal. L'interface va se recharger." },
    deDE = { CAT_KEYS = "Tasten und Gamepad", PROFILE_FACTORY = "Standard", PROFILE_USE_FACTORY = "Standardoptionen", PROFILE_BACK = "Zurück zu „%s“", PROFILE_FACTORY_NOTE = "Das Profil Standard bleibt immer wie nach der Installation: Änderungen daran werden nicht gespeichert.",
        SEC_PROFILES = "Profile", PROFILE_CUR = "Profil:", PROFILE_DEFAULT = "Haupt", PROFILE_USE = "Verwenden", PROFILE_NEW = "Neu", PROFILE_COPY = "Kopieren", PROFILE_DEL = "Löschen",
        PROFILE_NEWCHAR = "Dieses Profil für neue Charaktere verwenden", PROFILE_HINT = "Jedes Profil behält sein Thema und seine eigenen Farben. Gelesene Bücher, gehörte Sätze und gespeicherte eigene Themen gelten für alle Profile.",
        PROFILE_NAME_NEW = "Name des neuen Profils (Standardoptionen):", PROFILE_NAME_COPY = "Name der Kopie dieses Profils:",
        PROFILE_SWITCH_CONFIRM = "Das Profil „%s“ für diesen Charakter verwenden?\nDie Oberfläche wird neu geladen.",
        PROFILE_DEL_CONFIRM = "Das Profil „%s“ löschen?\nCharaktere, die es nutzen, kehren zu Haupt zurück. Die Oberfläche wird neu geladen." },
    esES = { CAT_KEYS = "Teclas y mando", PROFILE_FACTORY = "Predeterminado", PROFILE_USE_FACTORY = "Opciones predeterminadas", PROFILE_BACK = "Volver a «%s»", PROFILE_FACTORY_NOTE = "El perfil Predeterminado siempre queda como al instalar: los cambios hechos en él no se guardan.",
        SEC_PROFILES = "Perfiles", PROFILE_CUR = "Perfil:", PROFILE_DEFAULT = "Principal", PROFILE_USE = "Usar", PROFILE_NEW = "Nuevo", PROFILE_COPY = "Copiar", PROFILE_DEL = "Borrar",
        PROFILE_NEWCHAR = "Usar este perfil para los personajes nuevos", PROFILE_HINT = "Cada perfil guarda su tema y sus colores propios. Los libros leídos, las frases oídas y los temas propios guardados son comunes a todos los perfiles.",
        PROFILE_NAME_NEW = "Nombre del nuevo perfil (opciones predeterminadas):", PROFILE_NAME_COPY = "Nombre de la copia de este perfil:",
        PROFILE_SWITCH_CONFIRM = "¿Usar el perfil «%s» en este personaje?\nLa interfaz se recargará.",
        PROFILE_DEL_CONFIRM = "¿Borrar el perfil «%s»?\nLos personajes que lo usan vuelven al perfil Principal. La interfaz se recargará." },
    itIT = { CAT_KEYS = "Tasti e controller", PROFILE_FACTORY = "Predefinito", PROFILE_USE_FACTORY = "Opzioni predefinite", PROFILE_BACK = "Torna a «%s»", PROFILE_FACTORY_NOTE = "Il profilo Predefinito resta sempre come all'installazione: le modifiche fatte non vengono salvate.",
        SEC_PROFILES = "Profili", PROFILE_CUR = "Profilo:", PROFILE_DEFAULT = "Principale", PROFILE_USE = "Usa", PROFILE_NEW = "Nuovo", PROFILE_COPY = "Copia", PROFILE_DEL = "Elimina",
        PROFILE_NEWCHAR = "Usa questo profilo per i nuovi personaggi", PROFILE_HINT = "Ogni profilo conserva il suo tema e i suoi colori personalizzati. Libri letti, battute ascoltate e temi personalizzati salvati sono comuni a tutti i profili.",
        PROFILE_NAME_NEW = "Nome del nuovo profilo (opzioni predefinite):", PROFILE_NAME_COPY = "Nome della copia di questo profilo:",
        PROFILE_SWITCH_CONFIRM = "Usare il profilo «%s» su questo personaggio?\nL'interfaccia verrà ricaricata.",
        PROFILE_DEL_CONFIRM = "Eliminare il profilo «%s»?\nI personaggi che lo usano tornano al profilo Principale. L'interfaccia verrà ricaricata." },
    ptBR = { CAT_KEYS = "Teclas e controle", PROFILE_FACTORY = "Padrão", PROFILE_USE_FACTORY = "Opções padrão", PROFILE_BACK = "Voltar para «%s»", PROFILE_FACTORY_NOTE = "O perfil Padrão fica sempre como na instalação: as mudanças feitas nele não são guardadas.",
        SEC_PROFILES = "Perfis", PROFILE_CUR = "Perfil:", PROFILE_DEFAULT = "Principal", PROFILE_USE = "Usar", PROFILE_NEW = "Novo", PROFILE_COPY = "Copiar", PROFILE_DEL = "Excluir",
        PROFILE_NEWCHAR = "Usar este perfil para novos personagens", PROFILE_HINT = "Cada perfil guarda seu tema e suas cores personalizadas. Livros lidos, falas ouvidas e temas personalizados salvos são comuns a todos os perfis.",
        PROFILE_NAME_NEW = "Nome do novo perfil (opções padrão):", PROFILE_NAME_COPY = "Nome da cópia deste perfil:",
        PROFILE_SWITCH_CONFIRM = "Usar o perfil «%s» neste personagem?\nA interface será recarregada.",
        PROFILE_DEL_CONFIRM = "Excluir o perfil «%s»?\nOs personagens que o usam voltam ao perfil Principal. A interface será recarregada." },
    ruRU = { CAT_KEYS = "Клавиши и геймпад", PROFILE_FACTORY = "По умолчанию", PROFILE_USE_FACTORY = "Настройки по умолчанию", PROFILE_BACK = "Вернуться к «%s»", PROFILE_FACTORY_NOTE = "Профиль «По умолчанию» всегда как после установки: изменения в нём не сохраняются.",
        SEC_PROFILES = "Профили", PROFILE_CUR = "Профиль:", PROFILE_DEFAULT = "Основной", PROFILE_USE = "Выбрать", PROFILE_NEW = "Новый", PROFILE_COPY = "Копия", PROFILE_DEL = "Удалить",
        PROFILE_NEWCHAR = "Использовать этот профиль для новых персонажей", PROFILE_HINT = "Каждый профиль хранит свою тему и свои цвета. Прочитанные книги, услышанные реплики и сохранённые свои темы общие для всех профилей.",
        PROFILE_NAME_NEW = "Название нового профиля (настройки по умолчанию):", PROFILE_NAME_COPY = "Название копии этого профиля:",
        PROFILE_SWITCH_CONFIRM = "Использовать профиль «%s» для этого персонажа?\nИнтерфейс будет перезагружен.",
        PROFILE_DEL_CONFIRM = "Удалить профиль «%s»?\nПерсонажи с ним вернутся к профилю «Основной». Интерфейс будет перезагружен." },
    koKR = { CAT_KEYS = "키와 게임패드", PROFILE_FACTORY = "기본값", PROFILE_USE_FACTORY = "기본 설정 사용", PROFILE_BACK = "「%s」(으)로 돌아가기", PROFILE_FACTORY_NOTE = "기본값 프로필은 항상 설치 직후 상태입니다: 바꾼 내용은 저장되지 않습니다.",
        SEC_PROFILES = "프로필", PROFILE_CUR = "프로필:", PROFILE_DEFAULT = "기본 프로필", PROFILE_USE = "사용", PROFILE_NEW = "새로 만들기", PROFILE_COPY = "복사", PROFILE_DEL = "삭제",
        PROFILE_NEWCHAR = "새 캐릭터에 이 프로필 사용", PROFILE_HINT = "각 프로필은 자신의 테마와 사용자 색상을 유지합니다. 읽은 책, 들은 대사, 저장한 사용자 테마는 모든 프로필이 공유합니다.",
        PROFILE_NAME_NEW = "새 프로필 이름 (기본 설정):", PROFILE_NAME_COPY = "이 프로필 복사본의 이름:",
        PROFILE_SWITCH_CONFIRM = "이 캐릭터에 「%s」 프로필을 사용할까요?\n인터페이스가 다시 불러와집니다.",
        PROFILE_DEL_CONFIRM = "「%s」 프로필을 삭제할까요?\n이 프로필을 쓰던 캐릭터는 기본 프로필로 돌아갑니다. 인터페이스가 다시 불러와집니다." },
    zhCN = { CAT_KEYS = "按键与手柄", PROFILE_FACTORY = "默认", PROFILE_USE_FACTORY = "使用默认选项", PROFILE_BACK = "返回「%s」", PROFILE_FACTORY_NOTE = "默认配置始终与刚安装时一致：在其上的更改不会保存。",
        SEC_PROFILES = "配置文件", PROFILE_CUR = "配置文件：", PROFILE_DEFAULT = "主配置", PROFILE_USE = "使用", PROFILE_NEW = "新建", PROFILE_COPY = "复制", PROFILE_DEL = "删除",
        PROFILE_NEWCHAR = "新角色使用此配置文件", PROFILE_HINT = "每个配置文件保留自己的主题和自定义颜色。已读书籍、听过的台词和已保存的自定义主题由所有配置文件共享。",
        PROFILE_NAME_NEW = "新配置文件名称（默认选项）：", PROFILE_NAME_COPY = "此配置文件副本的名称：",
        PROFILE_SWITCH_CONFIRM = "在此角色上使用配置文件「%s」？\n界面将重新载入。",
        PROFILE_DEL_CONFIRM = "删除配置文件「%s」？\n使用它的角色将恢复为主配置。界面将重新载入。" },
    zhTW = { CAT_KEYS = "按鍵與手把", PROFILE_FACTORY = "預設", PROFILE_USE_FACTORY = "使用預設選項", PROFILE_BACK = "返回「%s」", PROFILE_FACTORY_NOTE = "預設設定檔始終與剛安裝時一致：在其上的變更不會保存。",
        SEC_PROFILES = "設定檔", PROFILE_CUR = "設定檔：", PROFILE_DEFAULT = "主設定檔", PROFILE_USE = "使用", PROFILE_NEW = "新增", PROFILE_COPY = "複製", PROFILE_DEL = "刪除",
        PROFILE_NEWCHAR = "新角色使用此設定檔", PROFILE_HINT = "每個設定檔保留自己的主題與自訂顏色。已讀書籍、聽過的台詞與已儲存的自訂主題由所有設定檔共用。",
        PROFILE_NAME_NEW = "新設定檔名稱（預設選項）：", PROFILE_NAME_COPY = "此設定檔副本的名稱：",
        PROFILE_SWITCH_CONFIRM = "在此角色上使用設定檔「%s」？\n介面將重新載入。",
        PROFILE_DEL_CONFIRM = "刪除設定檔「%s」？\n使用它的角色將回到主設定檔。介面將重新載入。" },
}
PROFILES.esMX = PROFILES.esES
for loc, list in pairs(PROFILES) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then for k, v in pairs(list) do dest[k] = v end end
end

-- Aide manette (options et astuce unique).
local PAD_HELP = {
    enUS = { SEC_PAD = "Gamepad", PAD_USE = "Use the gamepad in conversations and books",
        PAD_HELP1 = "Conversations and books: {DPAD} to pick, {A} to confirm, {B} to close.",
        PAD_HELP2 = "Books: {LEFT}{RIGHT} turns the pages, {Y} opens the ribbon's menu.",
        PAD_HELP4 = "Quests: {LEFT}{RIGHT} goes through the items and rewards (shows their details), {A} picks the reward to choose.",
        PAD_HELP3 = "Spoken's player: {SHARE}, tap to pause, double-tap for the previous line, hold for the next one. {SHARE} + {Y} opens the reading queue ({X} stops everything).",
        PAD_TIP = "{DPAD}: choose  ·  {A}: confirm  ·  {B}: close  (all buttons in Storytale's options)" },
    frFR = { SEC_PAD = "Manette", PAD_USE = "Utiliser la manette dans les conversations et les livres",
        PAD_HELP1 = "Conversations et livres : {DPAD} pour choisir, {A} pour valider, {B} pour fermer.",
        PAD_HELP2 = "Livres : {LEFT}{RIGHT} pour tourner les pages, {Y} pour le menu du ruban.",
        PAD_HELP4 = "Quêtes : {LEFT}{RIGHT} pour parcourir les objets et récompenses (affiche leur fiche), {A} pour choisir la récompense.",
        PAD_HELP3 = "Lecteur de Spoken : {SHARE}, appui court pour la pause, double appui pour la ligne précédente, appui long pour la suivante. {SHARE} maintenu + {Y} ouvre la file de lecture ({X} arrête tout).",
        PAD_TIP = "{DPAD} : choisir  ·  {A} : valider  ·  {B} : fermer  (tous les boutons dans les options de Storytale)" },
    deDE = { SEC_PAD = "Controller", PAD_USE = "Controller in Gesprächen und Büchern verwenden",
        PAD_HELP1 = "Gespräche und Bücher: {DPAD} zum Wählen, {A} zum Bestätigen, {B} zum Schließen.",
        PAD_HELP2 = "Bücher: {LEFT}{RIGHT} blättert, {Y} öffnet das Menü des Lesebands.",
        PAD_HELP4 = "Quests: {LEFT}{RIGHT} durchläuft Gegenstände und Belohnungen (zeigt Details), {A} wählt die Belohnung.",
        PAD_HELP3 = "Spoken-Player: {SHARE}, kurz für Pause, doppelt für die vorherige Zeile, lang für die nächste. {SHARE} halten + {Y} öffnet die Warteschlange ({X} stoppt alles).",
        PAD_TIP = "{DPAD}: wählen  ·  {A}: bestätigen  ·  {B}: schließen  (alle Tasten in den Storytale-Optionen)" },
    esES = { SEC_PAD = "Mando", PAD_USE = "Usar el mando en conversaciones y libros",
        PAD_HELP1 = "Conversaciones y libros: {DPAD} para elegir, {A} para confirmar, {B} para cerrar.",
        PAD_HELP2 = "Libros: {LEFT}{RIGHT} pasa las páginas, {Y} abre el menú de la cinta.",
        PAD_HELP4 = "Misiones: {LEFT}{RIGHT} recorre objetos y recompensas (muestra sus detalles), {A} elige la recompensa.",
        PAD_HELP3 = "Reproductor de Spoken: {SHARE}, pulsar para pausar, doble pulsación para la línea anterior, mantener para la siguiente. {SHARE} + {Y} abre la cola ({X} detiene todo).",
        PAD_TIP = "{DPAD}: elegir  ·  {A}: confirmar  ·  {B}: cerrar  (todos los botones en las opciones de Storytale)" },
    itIT = { SEC_PAD = "Controller", PAD_USE = "Usa il controller nelle conversazioni e nei libri",
        PAD_HELP1 = "Conversazioni e libri: {DPAD} per scegliere, {A} per confermare, {B} per chiudere.",
        PAD_HELP2 = "Libri: {LEFT}{RIGHT} gira le pagine, {Y} apre il menu del nastro.",
        PAD_HELP4 = "Missioni: {LEFT}{RIGHT} scorre oggetti e ricompense (ne mostra i dettagli), {A} sceglie la ricompensa.",
        PAD_HELP3 = "Lettore di Spoken: {SHARE}, premi per la pausa, doppio tocco per la riga precedente, tieni premuto per la successiva. {SHARE} + {Y} apre la coda ({X} ferma tutto).",
        PAD_TIP = "{DPAD}: scegli  ·  {A}: conferma  ·  {B}: chiudi  (tutti i tasti nelle opzioni di Storytale)" },
    ptBR = { SEC_PAD = "Controle", PAD_USE = "Usar o controle em conversas e livros",
        PAD_HELP1 = "Conversas e livros: {DPAD} para escolher, {A} para confirmar, {B} para fechar.",
        PAD_HELP2 = "Livros: {LEFT}{RIGHT} vira as páginas, {Y} abre o menu da fita.",
        PAD_HELP4 = "Missões: {LEFT}{RIGHT} percorre itens e recompensas (mostra os detalhes), {A} escolhe a recompensa.",
        PAD_HELP3 = "Player do Spoken: {SHARE}, toque para pausar, toque duplo para a linha anterior, segure para a próxima. {SHARE} + {Y} abre a fila ({X} para tudo).",
        PAD_TIP = "{DPAD}: escolher  ·  {A}: confirmar  ·  {B}: fechar  (todos os botões nas opções do Storytale)" },
    ruRU = { SEC_PAD = "Геймпад", PAD_USE = "Использовать геймпад в диалогах и книгах",
        PAD_HELP1 = "Диалоги и книги: {DPAD} — выбор, {A} — подтвердить, {B} — закрыть.",
        PAD_HELP2 = "Книги: {LEFT}{RIGHT} листает страницы, {Y} открывает меню закладки.",
        PAD_HELP4 = "Задания: {LEFT}{RIGHT} перебирает предметы и награды (показывает описание), {A} выбирает награду.",
        PAD_HELP3 = "Плеер Spoken: {SHARE} — нажать для паузы, дважды — предыдущая строка, удерживать — следующая. {SHARE} + {Y} — очередь ({X} — остановить всё).",
        PAD_TIP = "{DPAD}: выбор  ·  {A}: подтвердить  ·  {B}: закрыть  (все кнопки в настройках Storytale)" },
    koKR = { SEC_PAD = "게임패드", PAD_USE = "대화와 책에서 게임패드 사용",
        PAD_HELP1 = "대화와 책: {DPAD}로 선택, {A}로 확인, {B}로 닫기.",
        PAD_HELP2 = "책: {LEFT}{RIGHT}로 페이지 넘기기, {Y}로 책갈피 메뉴 열기.",
        PAD_HELP4 = "퀘스트: {LEFT}{RIGHT}로 아이템과 보상을 둘러봅니다 (정보 표시), {A}로 보상 선택.",
        PAD_HELP3 = "Spoken 플레이어: {SHARE} 짧게 눌러 일시정지, 두 번 눌러 이전 줄, 길게 눌러 다음 줄. {SHARE} + {Y}로 대기열 ({X} 모두 정지).",
        PAD_TIP = "{DPAD}: 선택  ·  {A}: 확인  ·  {B}: 닫기  (모든 버튼은 Storytale 설정에)" },
    zhCN = { SEC_PAD = "手柄", PAD_USE = "在对话和书籍中使用手柄",
        PAD_HELP1 = "对话和书籍：{DPAD}选择，{A} 确认，{B} 关闭。",
        PAD_HELP2 = "书籍：{LEFT}{RIGHT}翻页，{Y} 打开书签菜单。",
        PAD_HELP4 = "任务：{LEFT}{RIGHT}浏览物品和奖励（显示详情），{A} 选择奖励。",
        PAD_HELP3 = "Spoken 播放器：{SHARE}短按暂停，双击回到上一句，长按跳到下一句。按住 {SHARE} + {Y} 打开队列（{X} 全部停止）。",
        PAD_TIP = "{DPAD}：选择  ·  {A}：确认  ·  {B}：关闭（全部按键见 Storytale 设置）" },
    zhTW = { SEC_PAD = "手把", PAD_USE = "在對話與書籍中使用手把",
        PAD_HELP1 = "對話與書籍：{DPAD}選擇，{A} 確認，{B} 關閉。",
        PAD_HELP2 = "書籍：{LEFT}{RIGHT}翻頁，{Y} 開啟書籤選單。",
        PAD_HELP4 = "任務：{LEFT}{RIGHT}瀏覽物品和獎勵（顯示詳情），{A} 選擇獎勵。",
        PAD_HELP3 = "Spoken 播放器：{SHARE}短按暫停，雙擊回到上一句，長按跳到下一句。按住 {SHARE} + {Y} 開啟佇列（{X} 全部停止）。",
        PAD_TIP = "{DPAD}：選擇  ·  {A}：確認  ·  {B}：關閉（全部按鍵見 Storytale 設定）" },
}
-- Avance manuelle a la manette : bouton "suite" et bouton "precedent".
local PAD_MANUAL = {
    enUS = { OPT_WINDOW_HINT = "Gamepad: {DPAD} to move, {A} to select, {B} to close, {LB} / {RB} for the previous / next category",
        PAD_HELP5 = "Bubble text: {NEXT} goes on, {PREV} goes back (the bubble then waits while you reread). With \"All at once\", they scroll the text. {A} picks an answer at any time.",
        PAD_TIP_MANUAL = "Bubble text:  {NEXT}: go on  ·  {PREV}: go back  ·  {A}: confirm",
        PAD_MANUAL_NEXT = "Bubble text, go on:", PAD_MANUAL_PREV = "Bubble text, go back:",
        PAD_NONE = "None", PAD_PS_NAMES = "Xbox: A, B, X, Y, LB, RB, LT, RT\nPlayStation: Cross, Circle, Square, Triangle, L1, R1, L2, R2" },
    frFR = { OPT_WINDOW_HINT = "Manette : {DPAD} pour se déplacer, {A} pour valider, {B} pour fermer, {LB} / {RB} pour la catégorie précédente / suivante",
        PAD_HELP5 = "Texte de la bulle : {NEXT} avance, {PREV} revient en arrière (la bulle attend alors que vous relisiez). En « Tout d'un coup », ils font défiler le texte. {A} choisit une réponse à tout moment.",
        PAD_TIP_MANUAL = "Texte de la bulle :  {NEXT} : avancer  ·  {PREV} : revenir  ·  {A} : valider",
        PAD_MANUAL_NEXT = "Texte de la bulle, avancer :", PAD_MANUAL_PREV = "Texte de la bulle, revenir :",
        PAD_NONE = "Aucun", PAD_PS_NAMES = "Xbox : A, B, X, Y, LB, RB, LT, RT\nPlayStation : Croix, Rond, Carré, Triangle, L1, R1, L2, R2" },
    deDE = { OPT_WINDOW_HINT = "Controller: {DPAD} zum Bewegen, {A} zum Auswählen, {B} zum Schließen, {LB} / {RB} für die vorherige / nächste Kategorie",
        PAD_HELP5 = "Blasentext: {NEXT} geht weiter, {PREV} zurück (die Blase wartet dann, während du nachliest). Bei „Alles auf einmal“ scrollen sie den Text. {A} wählt jederzeit eine Antwort.",
        PAD_TIP_MANUAL = "Blasentext:  {NEXT}: weiter  ·  {PREV}: zurück  ·  {A}: bestätigen",
        PAD_MANUAL_NEXT = "Blasentext, weiter:", PAD_MANUAL_PREV = "Blasentext, zurück:",
        PAD_NONE = "Keine", PAD_PS_NAMES = "Xbox: A, B, X, Y, LB, RB, LT, RT\nPlayStation: Kreuz, Kreis, Quadrat, Dreieck, L1, R1, L2, R2" },
    esES = { OPT_WINDOW_HINT = "Mando: {DPAD} para moverse, {A} para elegir, {B} para cerrar, {LB} / {RB} para la categoría anterior / siguiente",
        PAD_HELP5 = "Texto del bocadillo: {NEXT} avanza, {PREV} retrocede (el bocadillo espera mientras relees). Con «Todo de una vez», desplazan el texto. {A} elige una respuesta en cualquier momento.",
        PAD_TIP_MANUAL = "Texto del bocadillo:  {NEXT}: avanzar  ·  {PREV}: retroceder  ·  {A}: confirmar",
        PAD_MANUAL_NEXT = "Texto del bocadillo, avanzar:", PAD_MANUAL_PREV = "Texto del bocadillo, retroceder:",
        PAD_NONE = "Ninguno", PAD_PS_NAMES = "Xbox: A, B, X, Y, LB, RB, LT, RT\nPlayStation: Equis, Círculo, Cuadrado, Triángulo, L1, R1, L2, R2" },
    itIT = { OPT_WINDOW_HINT = "Controller: {DPAD} per spostarsi, {A} per scegliere, {B} per chiudere, {LB} / {RB} per la categoria precedente / successiva",
        PAD_HELP5 = "Testo del fumetto: {NEXT} va avanti, {PREV} torna indietro (il fumetto aspetta mentre rileggi). Con «Tutto subito», scorrono il testo. {A} sceglie una risposta in qualsiasi momento.",
        PAD_TIP_MANUAL = "Testo del fumetto:  {NEXT}: avanti  ·  {PREV}: indietro  ·  {A}: conferma",
        PAD_MANUAL_NEXT = "Testo del fumetto, avanti:", PAD_MANUAL_PREV = "Testo del fumetto, indietro:",
        PAD_NONE = "Nessuno", PAD_PS_NAMES = "Xbox: A, B, X, Y, LB, RB, LT, RT\nPlayStation: Croce, Cerchio, Quadrato, Triangolo, L1, R1, L2, R2" },
    ptBR = { OPT_WINDOW_HINT = "Controle: {DPAD} para mover, {A} para escolher, {B} para fechar, {LB} / {RB} para a categoria anterior / seguinte",
        PAD_HELP5 = "Texto do balão: {NEXT} avança, {PREV} volta (o balão espera enquanto você relê). Em \"Tudo de uma vez\", eles rolam o texto. {A} escolhe uma resposta a qualquer momento.",
        PAD_TIP_MANUAL = "Texto do balão:  {NEXT}: avançar  ·  {PREV}: voltar  ·  {A}: confirmar",
        PAD_MANUAL_NEXT = "Texto do balão, avançar:", PAD_MANUAL_PREV = "Texto do balão, voltar:",
        PAD_NONE = "Nenhum", PAD_PS_NAMES = "Xbox: A, B, X, Y, LB, RB, LT, RT\nPlayStation: Xis, Círculo, Quadrado, Triângulo, L1, R1, L2, R2" },
    ruRU = { OPT_WINDOW_HINT = "Геймпад: {DPAD} — перемещение, {A} — выбрать, {B} — закрыть, {LB} / {RB} — предыдущая / следующая категория",
        PAD_HELP5 = "Текст облачка: {NEXT} — дальше, {PREV} — назад (облачко ждёт, пока вы перечитываете). В режиме «Сразу целиком» они прокручивают текст. {A} выбирает ответ в любой момент.",
        PAD_TIP_MANUAL = "Текст облачка:  {NEXT}: дальше  ·  {PREV}: назад  ·  {A}: подтвердить",
        PAD_MANUAL_NEXT = "Текст облачка, дальше:", PAD_MANUAL_PREV = "Текст облачка, назад:",
        PAD_NONE = "Нет", PAD_PS_NAMES = "Xbox: A, B, X, Y, LB, RB, LT, RT\nPlayStation: Крест, Круг, Квадрат, Треугольник, L1, R1, L2, R2" },
    koKR = { OPT_WINDOW_HINT = "게임패드: {DPAD}로 이동, {A}로 선택, {B}로 닫기, {LB} / {RB}로 이전 / 다음 분류",
        PAD_HELP5 = "말풍선 텍스트: {NEXT}은 다음으로, {PREV}은 이전으로 (다시 읽는 동안 말풍선이 기다립니다). \"한 번에\"에서는 텍스트를 스크롤합니다. {A}로 언제든지 답을 고를 수 있습니다.",
        PAD_TIP_MANUAL = "말풍선 텍스트:  {NEXT}: 다음  ·  {PREV}: 이전  ·  {A}: 확인",
        PAD_MANUAL_NEXT = "말풍선 텍스트, 다음:", PAD_MANUAL_PREV = "말풍선 텍스트, 이전:",
        PAD_NONE = "없음", PAD_PS_NAMES = "Xbox: A, B, X, Y, LB, RB, LT, RT\nPlayStation: X 버튼, 동그라미, 네모, 세모, L1, R1, L2, R2" },
    zhCN = { OPT_WINDOW_HINT = "手柄：{DPAD}移动，{A} 选择，{B} 关闭，{LB} / {RB}切换上一个 / 下一个分类",
        PAD_HELP5 = "气泡文字：{NEXT}前进，{PREV}后退（重读时气泡会等待）。“一次显示”模式下用于滚动文字。随时可按 {A} 选择回答。",
        PAD_TIP_MANUAL = "气泡文字：{NEXT}：前进  ·  {PREV}：后退  ·  {A}：确认",
        PAD_MANUAL_NEXT = "气泡文字，前进：", PAD_MANUAL_PREV = "气泡文字，后退：",
        PAD_NONE = "无", PAD_PS_NAMES = "Xbox：A，B，X，Y，LB，RB，LT，RT\nPlayStation：叉，圆圈，方块，三角，L1，R1，L2，R2" },
    zhTW = { OPT_WINDOW_HINT = "手把：{DPAD}移動，{A} 選擇，{B} 關閉，{LB} / {RB}切換上一個 / 下一個分類",
        PAD_HELP5 = "泡泡文字：{NEXT}前進，{PREV}後退（重讀時泡泡會等待）。「一次顯示」模式下用於捲動文字。隨時可按 {A} 選擇回答。",
        PAD_TIP_MANUAL = "泡泡文字：{NEXT}：前進  ·  {PREV}：後退  ·  {A}：確認",
        PAD_MANUAL_NEXT = "泡泡文字，前進：", PAD_MANUAL_PREV = "泡泡文字，後退：",
        PAD_NONE = "無", PAD_PS_NAMES = "Xbox：A，B，X，Y，LB，RB，LT，RT\nPlayStation：叉，圓圈，方塊，三角，L1，R1，L2，R2" },
}
-- Aide de la file de lecture ouverte a la manette (deux lignes au-dessus du lecteur, un instant).
local PAD_QUEUE = {
    enUS = "{A} play · {Y} remove · {X} stop everything · {B} close",
    frFR = "{A} lire · {Y} retirer · {X} tout arrêter · {B} fermer",
    deDE = "{A} abspielen · {Y} entfernen · {X} alles stoppen · {B} schließen",
    esES = "{A} reproducir · {Y} quitar · {X} detener todo · {B} cerrar",
    itIT = "{A} ascolta · {Y} rimuovi · {X} ferma tutto · {B} chiudi",
    ptBR = "{A} tocar · {Y} remover · {X} parar tudo · {B} fechar",
    ruRU = "{A} слушать · {Y} убрать · {X} остановить всё · {B} закрыть",
    koKR = "{A} 재생 · {Y} 제거 · {X} 모두 정지 · {B} 닫기",
    zhCN = "{A} 播放 · {Y} 移除 · {X} 全部停止 · {B} 关闭",
    zhTW = "{A} 播放 · {Y} 移除 · {X} 全部停止 · {B} 關閉",
}
-- Croix directionnelle sans manette branchee (pas d'icone) : en mots.
local PAD_DPAD_WORDS = {
    enUS = { "D-pad", "D-pad left/right" },
    frFR = { "flèches", "flèches gauche/droite" },
    deDE = { "Steuerkreuz", "Steuerkreuz links/rechts" },
    esES = { "cruceta", "cruceta izquierda/derecha" },
    itIT = { "croce", "croce sinistra/destra" },
    ptBR = { "direcional", "direcional esquerda/direita" },
    ruRU = { "крестовина", "крестовина влево/вправо" },
    koKR = { "방향키", "방향키 좌/우" },
    zhCN = { "方向键", "方向键左/右" },
    zhTW = { "方向鍵", "方向鍵左/右" },
}
-- Case : aides des boutons de la manette.
local PAD_HINTS_LABEL = {
    enUS = "Show the button hints",
    frFR = "Afficher les aides des boutons",
    deDE = "Tastenhinweise anzeigen",
    esES = "Mostrar las ayudas de botones",
    itIT = "Mostra gli aiuti dei tasti",
    ptBR = "Mostrar as dicas de botões",
    ruRU = "Показывать подсказки кнопок",
    koKR = "버튼 도움말 표시",
    zhCN = "显示按键提示",
    zhTW = "顯示按鍵提示",
}
local PAD_HINTS_KEEP_LABEL = {
    enUS = "Keep the hints on screen",
    frFR = "Garder les aides affichées",
    deDE = "Hinweise eingeblendet lassen",
    esES = "Mantener las ayudas en pantalla",
    itIT = "Tieni gli aiuti sullo schermo",
    ptBR = "Manter as dicas na tela",
    ruRU = "Не скрывать подсказки",
    koKR = "도움말 계속 표시",
    zhCN = "保持显示提示",
    zhTW = "保持顯示提示",
}
for loc, t in pairs(PAD_HINTS_KEEP_LABEL) do
    if PAD_HELP[loc] then PAD_HELP[loc].PAD_HINTS_KEEP = t end
end
for loc, t in pairs(PAD_HINTS_LABEL) do
    if PAD_HELP[loc] then PAD_HELP[loc].PAD_HINTS = t end
end
-- Case a cote du curseur d'opacite : les themes papier n'en tiennent pas compte.
local PAPER_OPAQUE_LABEL = {
    enUS = "Paper stays opaque",
    frFR = "Le papier reste opaque",
    deDE = "Papier bleibt deckend",
    esES = "El papel sigue opaco",
    itIT = "La carta resta opaca",
    ptBR = "O papel fica opaco",
    ruRU = "Бумага остаётся непрозрачной",
    koKR = "종이는 불투명하게",
    zhCN = "纸张保持不透明",
    zhTW = "紙張保持不透明",
}
for loc, t in pairs(PAPER_OPAQUE_LABEL) do
    if PAD_HELP[loc] then PAD_HELP[loc].PAPER_OPAQUE = t end
end
-- Points de progression au-dessus de la bulle (decoches par defaut).
local BUBBLE_PROGRESS_LABEL = {
    enUS = "Show the text's progress",
    frFR = "Afficher la progression du texte",
    deDE = "Textfortschritt anzeigen",
    esES = "Mostrar el progreso del texto",
    itIT = "Mostra l'avanzamento del testo",
    ptBR = "Mostrar o progresso do texto",
    ruRU = "Показывать ход текста",
    koKR = "텍스트 진행 표시",
    zhCN = "显示文本进度",
    zhTW = "顯示文字進度",
}
for loc, t in pairs(BUBBLE_PROGRESS_LABEL) do
    if PAD_HELP[loc] then PAD_HELP[loc].BUBBLE_PROGRESS = t end
end
for loc, w in pairs(PAD_DPAD_WORDS) do
    if PAD_HELP[loc] then PAD_HELP[loc].PAD_DPAD, PAD_HELP[loc].PAD_DPAD_LR = w[1], w[2] end
end
for loc, text in pairs(PAD_QUEUE) do
    if PAD_HELP[loc] then PAD_HELP[loc].SPOKEN_QUEUE_PAD = text end
end
for loc, list in pairs(PAD_MANUAL) do
    local h = PAD_HELP[loc]
    if h then for k, v in pairs(list) do h[k] = v end end
end
PAD_HELP.esMX = PAD_HELP.esES
for loc, list in pairs(PAD_HELP) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then for k, v in pairs(list) do dest[k] = v end end
end


-- Le chat des options : ses phrases au hasard.
local CAT = {
    enUS = { "Thanks for using Storytale! I hope you enjoy your stories.", "Something wrong? Tell Nearyn on CurseForge, everything gets read.", "Meow. That means \"have a good adventure\".", "I guard the books. Mostly, I sleep on them.", "Every NPC has a story. I nap through most of them.", "Your choices are safe with me. Purr..." },
    frFR = { "Merci d'utiliser Storytale ! J'espère que tes histoires te plaisent.", "Un souci ? Dis-le à Nearyn sur CurseForge, il lit tout.", "Miaou. Ça veut dire « bonne aventure ».", "Je veille sur les livres. Enfin… surtout, je dors dessus.", "Chaque PNJ a une histoire. Je fais la sieste pendant la plupart.", "Tes choix sont en sécurité avec moi. Ronron..." },
    deDE = { "Danke, dass du Storytale nutzt! Ich hoffe, deine Geschichten gefallen dir.", "Stimmt etwas nicht? Sag es Nearyn auf CurseForge, er liest alles.", "Miau. Das heißt „gutes Abenteuer“.", "Ich wache über die Bücher. Na ja… meistens schlafe ich darauf.", "Jeder NPC hat eine Geschichte. Die meisten verschlafe ich.", "Deine Entscheidungen sind bei mir sicher. Schnurr..." },
    esES = { "¡Gracias por usar Storytale! Espero que disfrutes de tus historias.", "¿Algo va mal? Díselo a Nearyn en CurseForge, lo lee todo.", "Miau. Eso significa «buena aventura».", "Velo por los libros. Bueno… sobre todo, duermo encima.", "Cada PNJ tiene una historia. Me echo la siesta en casi todas.", "Tus decisiones están a salvo conmigo. Rrrr..." },
    itIT = { "Grazie per usare Storytale! Spero che le tue storie ti piacciano.", "Qualcosa non va? Dillo a Nearyn su CurseForge, legge tutto.", "Miao. Vuol dire «buona avventura».", "Veglio sui libri. Be'… soprattutto, ci dormo sopra.", "Ogni PNG ha una storia. Io dormo durante quasi tutte.", "Le tue scelte sono al sicuro con me. Purr..." },
    ptBR = { "Obrigado por usar o Storytale! Espero que você goste das suas histórias.", "Algo errado? Conte ao Nearyn no CurseForge, ele lê tudo.", "Miau. Isso quer dizer \"boa aventura\".", "Eu cuido dos livros. Bom… principalmente, durmo em cima deles.", "Todo PNJ tem uma história. Eu cochilo na maioria.", "Suas escolhas estão seguras comigo. Rrrr..." },
    ruRU = { "Спасибо, что пользуешься Storytale! Надеюсь, тебе нравятся твои истории.", "Что-то не так? Напиши Nearyn на CurseForge, он читает всё.", "Мяу. Это значит «удачного приключения».", "Я стерегу книги. Ну… в основном сплю на них.", "У каждого НИП есть история. Большую часть я просыпаю.", "Твои решения в безопасности со мной. Мрр..." },
    koKR = { "Storytale을 써 줘서 고마워! 이야기들이 마음에 들면 좋겠어.", "문제가 있어? CurseForge에서 Nearyn에게 알려 줘, 그는 다 읽어.", "야옹. \"즐거운 모험 되길\"이라는 뜻이야.", "나는 책을 지켜. 음… 주로 그 위에서 자지만.", "NPC마다 이야기가 있어. 나는 대부분 낮잠으로 보내.", "네 선택은 나와 함께라면 안전해. 그르릉..." },
    zhCN = { "感谢使用 Storytale！希望你喜欢这些故事。", "遇到问题？在 CurseForge 上告诉 Nearyn，他每条都会看。", "喵。意思是“冒险愉快”。", "我守护着这些书。嗯……其实大多时候是睡在上面。", "每个 NPC 都有故事。大多数时候我在打盹。", "你的选择在我这里很安全。呼噜噜……" },
    zhTW = { "感謝使用 Storytale！希望你喜歡這些故事。", "遇到問題？在 CurseForge 上告訴 Nearyn，他每則都會看。", "喵。意思是「冒險愉快」。", "我守護著這些書。嗯……其實大多時候是睡在上面。", "每個 NPC 都有故事。大多數時候我在打盹。", "你的選擇在我這裡很安全。呼嚕嚕……" },
}
CAT.esMX = CAT.esES
for loc, list in pairs(CAT) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.CAT_LINES = list end
end
-- Le chat reagit quand on choisit un theme (sa bulle montre le nouveau theme).
local CAT_THEME = {
    enUS = { "Interesting choice...", "Oh... pretty!", "Ooh, fancy. I approve.", "Hmm. It matches my fur.", "Purr... this one suits you.", "Bold. I like bold.", "Nice. But I still prefer napping.", "New look? Let me see... yes." },
    frFR = { "Choix intéressant...", "Oh... joli !", "Ooh, classe. J'approuve.", "Hmm. Ça va bien avec mon pelage.", "Ronron... celui-là te va bien.", "Audacieux. J'aime l'audace.", "Pas mal. Mais je préfère toujours la sieste.", "Nouveau style ? Voyons voir... oui." },
    deDE = { "Interessante Wahl...", "Oh... hübsch!", "Ooh, edel. Gefällt mir.", "Hmm. Passt zu meinem Fell.", "Schnurr... das steht dir.", "Mutig. Ich mag mutig.", "Nicht schlecht. Aber ein Nickerchen ist mir lieber.", "Neuer Look? Mal sehen... ja." },
    esES = { "Elección interesante...", "Oh... ¡qué bonito!", "Ooh, elegante. Lo apruebo.", "Mmm. Va con mi pelaje.", "Rrrr... este te queda bien.", "Atrevido. Me gusta lo atrevido.", "No está mal. Pero prefiero la siesta.", "¿Nuevo estilo? A ver... sí." },
    itIT = { "Scelta interessante...", "Oh... che bello!", "Ooh, elegante. Approvo.", "Mmm. Si intona col mio pelo.", "Purr... questo ti sta bene.", "Audace. Mi piace l'audacia.", "Niente male. Ma preferisco il pisolino.", "Nuovo stile? Vediamo... sì." },
    ptBR = { "Escolha interessante...", "Oh... que bonito!", "Ooh, chique. Aprovado.", "Hmm. Combina com o meu pelo.", "Rrrr... esse fica bem em você.", "Ousado. Eu gosto de ousadia.", "Nada mal. Mas eu ainda prefiro um cochilo.", "Visual novo? Deixa eu ver... sim." },
    ruRU = { "Интересный выбор...", "О... красиво!", "Оо, изысканно. Одобряю.", "Хм. Подходит к моей шёрстке.", "Мррр... тебе идёт.", "Смело. Люблю смелость.", "Неплохо. Но я всё равно больше люблю поспать.", "Новый облик? Посмотрим... да." },
    koKR = { "흥미로운 선택이네...", "오... 예쁘다!", "오, 고급스러운데. 마음에 들어.", "음. 내 털 색이랑 잘 어울려.", "그르릉... 이거 너한테 잘 어울려.", "대담하네. 대담한 거 좋아.", "괜찮네. 그래도 난 낮잠이 더 좋아.", "새 스타일? 어디 보자... 좋아." },
    zhCN = { "有趣的选择……", "哦……真漂亮！", "哇，好精致。我喜欢。", "嗯。和我的毛色很配。", "呼噜……这个很适合你。", "大胆。我喜欢大胆的。", "不错。不过我还是更想打个盹。", "换新造型了？让我看看……嗯，好看。" },
    zhTW = { "有趣的選擇……", "哦……真漂亮！", "哇，好精緻。我喜歡。", "嗯。和我的毛色很配。", "呼嚕……這個很適合你。", "大膽。我喜歡大膽的。", "不錯。不過我還是比較想打個盹。", "換新造型了？讓我看看……嗯，好看。" },
}
-- Le chat, la premiere fois qu'on touche une couleur du theme personnalise.
local CAT_CUSTOM = {
    enUS = { "Ooh, you're making your own? Show me!", "A custom theme... I'll be your model.", "Careful, I have very refined taste.", "That colour? Bold. Very bold.", "Purr... maybe a little more gold?", "I'm not saying it clashes. I'm just staring.", "Mix, mix, mix... like a potion!", "Don't forget to save it, or I'll forget it too." },
    frFR = { "Ooh, tu crées le tien ? Montre-moi !", "Un thème sur mesure... Je serai ton modèle.", "Attention, j'ai des goûts très raffinés.", "Cette couleur ? Audacieuse. Très audacieuse.", "Ronron... un peu plus doré, peut-être ?", "Je ne dis pas que ça jure. Je regarde, c'est tout.", "On mélange, on mélange... comme une potion !", "Pense à l'enregistrer, sinon je l'oublie aussi." },
    deDE = { "Ooh, du machst dein eigenes? Zeig her!", "Ein eigenes Thema... Ich stehe Modell.", "Vorsicht, ich habe einen sehr feinen Geschmack.", "Diese Farbe? Mutig. Sehr mutig.", "Schnurr... vielleicht etwas mehr Gold?", "Ich sage nicht, dass es sich beißt. Ich starre nur.", "Mischen, mischen, mischen... wie ein Trank!", "Vergiss nicht zu speichern, sonst vergesse ich es auch." },
    esES = { "Oh, ¿creas el tuyo? ¡Enséñamelo!", "Un tema a medida... Yo seré tu modelo.", "Cuidado, tengo un gusto muy refinado.", "¿Ese color? Atrevido. Muy atrevido.", "Rrrr... ¿un poco más dorado, quizá?", "No digo que desentone. Solo lo miro fijamente.", "Mezclar, mezclar, mezclar... ¡como una poción!", "No olvides guardarlo, o yo también lo olvidaré." },
    itIT = { "Ooh, ne crei uno tuo? Fammi vedere!", "Un tema su misura... Farò io da modello.", "Attento, ho gusti molto raffinati.", "Quel colore? Audace. Molto audace.", "Purr... un po' più d'oro, forse?", "Non dico che stona. Lo sto solo fissando.", "Mescola, mescola, mescola... come una pozione!", "Ricordati di salvarlo, o me lo scordo anch'io." },
    ptBR = { "Ooh, está criando o seu? Me mostra!", "Um tema sob medida... Eu serei seu modelo.", "Cuidado, eu tenho um gosto muito refinado.", "Essa cor? Ousada. Muito ousada.", "Rrrr... um pouco mais de dourado, talvez?", "Não estou dizendo que não combina. Só estou encarando.", "Mistura, mistura, mistura... como uma poção!", "Não esqueça de salvar, senão eu esqueço também." },
    ruRU = { "О, создаёшь свою? Покажи!", "Своя тема... Я буду твоей моделью.", "Осторожно, у меня очень изысканный вкус.", "Этот цвет? Смело. Очень смело.", "Мррр... может, чуть больше золота?", "Я не говорю, что не сочетается. Я просто смотрю.", "Смешиваем, смешиваем... как зелье!", "Не забудь сохранить, а то я тоже забуду." },
    koKR = { "오, 직접 만드는 거야? 보여 줘!", "나만의 테마라... 내가 모델이 되어 줄게.", "조심해, 난 취향이 아주 까다롭거든.", "그 색? 대담하네. 아주 대담해.", "그르릉... 금색을 조금 더 넣어 볼까?", "안 어울린다는 건 아니야. 그냥 빤히 보는 중이야.", "섞고, 섞고, 또 섞고... 물약 같아!", "저장하는 거 잊지 마, 안 그럼 나도 까먹어." },
    zhCN = { "哦，你在做自己的主题？给我看看！", "定制主题……我来当你的模特。", "小心，我的品味可是很挑剔的。", "这个颜色？大胆。非常大胆。", "呼噜……要不要再多一点金色？", "我没说不搭。我只是盯着看而已。", "调啊调啊调……像在调药水！", "记得保存哦，不然我也会忘的。" },
    zhTW = { "哦，你在做自己的主題？給我看看！", "訂製主題……我來當你的模特兒。", "小心，我的品味可是很挑剔的。", "這個顏色？大膽。非常大膽。", "呼嚕……要不要再多一點金色？", "我沒說不搭。我只是盯著看而已。", "調啊調啊調……像在調藥水！", "記得儲存喔，不然我也會忘記。" },
}
CAT_CUSTOM.esMX = CAT_CUSTOM.esES
for loc, list in pairs(CAT_CUSTOM) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.CAT_CUSTOM_LINES = list end
end
-- Le chat, quand on choisit un theme Personnalise enregistre ; et une replique a lui pour chacun
-- des deux exemples.
local CAT_PRESET = {
    enUS = { "Your own creation? Let me sit on it first.", "Ah, a custom theme. Very you.", "Handmade colours. I can tell.", "A theme of your own... I'll get used to it. Eventually." },
    frFR = { "Ta propre création ? Laisse-moi d'abord m'asseoir dessus.", "Ah, un thème personnalisé. Ça te ressemble bien.", "Des couleurs faites main. Ça se voit.", "Un thème bien à toi... Je vais m'y habituer. Un jour." },
    deDE = { "Deine eigene Schöpfung? Lass mich mich erst mal draufsetzen.", "Ah, ein eigenes Thema. Typisch du.", "Handgemachte Farben. Das sieht man.", "Ein Thema ganz für dich... Ich gewöhne mich dran. Irgendwann." },
    esES = { "¿Tu propia creación? Déjame sentarme encima primero.", "Ah, un tema personalizado. Muy tú.", "Colores hechos a mano. Se nota.", "Un tema solo tuyo... Ya me acostumbraré. Algún día." },
    itIT = { "Una tua creazione? Prima lasciami sedere sopra.", "Ah, un tema personalizzato. Proprio da te.", "Colori fatti a mano. Si vede.", "Un tema tutto tuo... Mi ci abituerò. Prima o poi." },
    ptBR = { "Sua própria criação? Deixa eu sentar em cima primeiro.", "Ah, um tema personalizado. Bem a sua cara.", "Cores feitas à mão. Dá para ver.", "Um tema só seu... Eu me acostumo. Um dia." },
    ruRU = { "Твоё творение? Дай сначала на нём посидеть.", "А, своя тема. Очень в твоём духе.", "Цвета ручной работы. Сразу видно.", "Тема только твоя... Я привыкну. Когда-нибудь." },
    koKR = { "네가 직접 만든 거야? 먼저 그 위에 좀 앉아 볼게.", "아, 사용자 테마구나. 딱 너답네.", "손수 고른 색이네. 티가 나.", "너만의 테마라... 언젠가는 익숙해지겠지." },
    zhCN = { "你自己做的？先让我在上面坐一会儿。", "啊，自定义主题。很有你的风格。", "亲手调的颜色。看得出来。", "专属于你的主题……我会习惯的。总有一天。" },
    zhTW = { "你自己做的？先讓我在上面坐一下。", "啊，自訂主題。很有你的風格。", "親手調的顏色。看得出來。", "專屬於你的主題……我會習慣的。總有一天。" },
}
local CAT_CTHULHU = {
    enUS = "The deep is calling... I'll pretend I didn't hear it. Purr.",
    frFR = "Les profondeurs appellent... Je fais semblant de ne pas entendre. Ronron.",
    deDE = "Die Tiefe ruft... Ich tue so, als hätte ich nichts gehört. Schnurr.",
    esES = "Las profundidades llaman... Haré como que no las oigo. Rrrr.",
    itIT = "Gli abissi chiamano... Faccio finta di non sentire. Purr.",
    ptBR = "As profundezas estão chamando... Vou fingir que não ouvi. Rrrr.",
    ruRU = "Бездна зовёт... Сделаю вид, что не слышу. Мрр.",
    koKR = "심연이 부르고 있어... 못 들은 척할래. 그르릉.",
    zhCN = "深渊在呼唤……我就当没听见。呼噜。",
    zhTW = "深淵在呼喚……我就當沒聽見。呼嚕。",
}
local CAT_BLOODWINE = {
    enUS = "Bloodwine... I'll take a saucer. Of milk, obviously.",
    frFR = "Bloodwine... J'en prendrai une soucoupe. De lait, évidemment.",
    deDE = "Bloodwine... Ich nehme ein Schälchen. Milch natürlich.",
    esES = "Bloodwine... Yo tomaré un platito. De leche, claro.",
    itIT = "Bloodwine... Ne prendo un piattino. Di latte, ovviamente.",
    ptBR = "Bloodwine... Vou querer um pires. De leite, é claro.",
    ruRU = "Bloodwine... Мне блюдечко. Молока, разумеется.",
    koKR = "Bloodwine... 나도 한 접시 줘. 물론 우유로.",
    zhCN = "Bloodwine……给我来一小碟。当然是牛奶。",
    zhTW = "Bloodwine……給我來一小碟。當然是牛奶。",
}
CAT_PRESET.esMX, CAT_CTHULHU.esMX, CAT_BLOODWINE.esMX = CAT_PRESET.esES, CAT_CTHULHU.esES, CAT_BLOODWINE.esES
for loc, list in pairs(CAT_PRESET) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then
        dest.CAT_PRESET_LINES = list
        dest.CAT_CTHULHU_LINES = { CAT_CTHULHU[loc] }
        dest.CAT_BLOODWINE_LINES = { CAT_BLOODWINE[loc] }
    end
end
CAT_THEME.esMX = CAT_THEME.esES
for loc, list in pairs(CAT_THEME) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.CAT_THEME_LINES = list end
end

-- Recherche dans les options.
local OPT_SEARCH = {
    enUS = { OPT_SEARCH = "Search options", OPT_SEARCH_NONE = "No match" },
    frFR = { OPT_SEARCH = "Rechercher une option", OPT_SEARCH_NONE = "Aucun résultat" },
    deDE = { OPT_SEARCH = "Optionen durchsuchen", OPT_SEARCH_NONE = "Kein Treffer" },
    esES = { OPT_SEARCH = "Buscar opciones", OPT_SEARCH_NONE = "Sin resultados" },
    itIT = { OPT_SEARCH = "Cerca opzioni", OPT_SEARCH_NONE = "Nessun risultato" },
    ptBR = { OPT_SEARCH = "Buscar opções", OPT_SEARCH_NONE = "Nenhum resultado" },
    ruRU = { OPT_SEARCH = "Поиск настроек", OPT_SEARCH_NONE = "Ничего не найдено" },
    koKR = { OPT_SEARCH = "설정 검색", OPT_SEARCH_NONE = "결과 없음" },
    zhCN = { OPT_SEARCH = "搜索选项", OPT_SEARCH_NONE = "无结果" },
    zhTW = { OPT_SEARCH = "搜尋選項", OPT_SEARCH_NONE = "無結果" },
}
OPT_SEARCH.esMX = OPT_SEARCH.esES
for loc, list in pairs(OPT_SEARCH) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then for k, v in pairs(list) do dest[k] = v end end
end

-- Astuces manette : livre et lecteur Spoken.
local PAD_TIPS2 = {
    enUS = { PAD_TIP_BOOK = "{LEFT}{RIGHT} {LB}{RB}: turn pages  ·  {Y}: bookmark ribbon menu  ·  {B}: close", PAD_TIP_SPOKEN = "Spoken's player  —  {SHARE}: tap to pause, double-tap for the previous line, hold for the next  ·  hold {SHARE} + {Y}: reading queue" },
    frFR = { PAD_TIP_BOOK = "{LEFT}{RIGHT} {LB}{RB} : tourner les pages  ·  {Y} : menu du ruban  ·  {B} : fermer", PAD_TIP_SPOKEN = "Lecteur Spoken  —  {SHARE} : appui court pour la pause, double appui pour la ligne précédente, appui long pour la suivante  ·  {SHARE} maintenu + {Y} : file de lecture" },
    deDE = { PAD_TIP_BOOK = "{LEFT}{RIGHT} {LB}{RB}: blättern  ·  {Y}: Menü des Lesebands  ·  {B}: schließen", PAD_TIP_SPOKEN = "Spoken-Player  —  {SHARE}: kurz für Pause, doppelt für die vorherige Zeile, lang für die nächste  ·  {SHARE} halten + {Y}: Warteschlange" },
    esES = { PAD_TIP_BOOK = "{LEFT}{RIGHT} {LB}{RB}: pasar páginas  ·  {Y}: menú de la cinta  ·  {B}: cerrar", PAD_TIP_SPOKEN = "Reproductor de Spoken  —  {SHARE}: pulsar para pausar, doble pulsación para la línea anterior, mantener para la siguiente  ·  mantener {SHARE} + {Y}: cola" },
    itIT = { PAD_TIP_BOOK = "{LEFT}{RIGHT} {LB}{RB}: gira le pagine  ·  {Y}: menu del nastro  ·  {B}: chiudi", PAD_TIP_SPOKEN = "Lettore di Spoken  —  {SHARE}: premi per la pausa, doppio tocco per la riga precedente, tieni premuto per la successiva  ·  {SHARE} + {Y}: coda" },
    ptBR = { PAD_TIP_BOOK = "{LEFT}{RIGHT} {LB}{RB}: virar páginas  ·  {Y}: menu da fita  ·  {B}: fechar", PAD_TIP_SPOKEN = "Player do Spoken  —  {SHARE}: toque para pausar, toque duplo para a linha anterior, segure para a próxima  ·  segure {SHARE} + {Y}: fila" },
    ruRU = { PAD_TIP_BOOK = "{LEFT}{RIGHT} {LB}{RB}: листать  ·  {Y}: меню закладки  ·  {B}: закрыть", PAD_TIP_SPOKEN = "Плеер Spoken  —  {SHARE}: нажать — пауза, дважды — предыдущая строка, удерживать — следующая  ·  {SHARE} + {Y}: очередь" },
    koKR = { PAD_TIP_BOOK = "{LEFT}{RIGHT} {LB}{RB}: 페이지 넘기기  ·  {Y}: 책갈피 메뉴  ·  {B}: 닫기", PAD_TIP_SPOKEN = "Spoken 플레이어  —  {SHARE}: 짧게 일시정지, 두 번 이전 줄, 길게 다음 줄  ·  {SHARE} + {Y}: 대기열" },
    zhCN = { PAD_TIP_BOOK = "{LEFT}{RIGHT} {LB}{RB}：翻页  ·  {Y}：书签菜单  ·  {B}：关闭", PAD_TIP_SPOKEN = "Spoken 播放器 —— {SHARE}：短按暂停，双击上一句，长按下一句  ·  按住 {SHARE} + {Y}：队列" },
    zhTW = { PAD_TIP_BOOK = "{LEFT}{RIGHT} {LB}{RB}：翻頁  ·  {Y}：書籤選單  ·  {B}：關閉", PAD_TIP_SPOKEN = "Spoken 播放器 —— {SHARE}：短按暫停，雙擊上一句，長按下一句  ·  按住 {SHARE} + {Y}：佇列" },
}
-- Astuce manette de la bibliotheque (une fois).
PAD_TIPS2.enUS.PAD_TIP_LIBRARY = "Library  —  {DPAD}: choose  ·  {A}: lectern, then read  ·  {LB}, {RB}: shelves  ·  {LT}, {RT}: filter  ·  {X}: sort  ·  {Y}: rubbings  ·  {B}: close"
PAD_TIPS2.frFR.PAD_TIP_LIBRARY = "Bibliothèque  —  {DPAD} : choisir  ·  {A} : pupitre, puis lire  ·  {LB}, {RB} : étagères  ·  {LT}, {RT} : filtre  ·  {X} : tri  ·  {Y} : estampages  ·  {B} : fermer"
PAD_TIPS2.deDE.PAD_TIP_LIBRARY = "Bibliothek  —  {DPAD}: wählen  ·  {A}: Lesepult, dann lesen  ·  {LB}, {RB}: Regale  ·  {LT}, {RT}: Filter  ·  {X}: Sortierung  ·  {Y}: Abriebe  ·  {B}: schließen"
PAD_TIPS2.esES.PAD_TIP_LIBRARY = "Biblioteca  —  {DPAD}: elegir  ·  {A}: atril, luego leer  ·  {LB}, {RB}: estantes  ·  {LT}, {RT}: filtro  ·  {X}: orden  ·  {Y}: calcos  ·  {B}: cerrar"
PAD_TIPS2.itIT.PAD_TIP_LIBRARY = "Biblioteca  —  {DPAD}: scegli  ·  {A}: leggio, poi leggi  ·  {LB}, {RB}: scaffali  ·  {LT}, {RT}: filtro  ·  {X}: ordine  ·  {Y}: calchi  ·  {B}: chiudi"
PAD_TIPS2.ptBR.PAD_TIP_LIBRARY = "Biblioteca  —  {DPAD}: escolher  ·  {A}: atril, depois ler  ·  {LB}, {RB}: estantes  ·  {LT}, {RT}: filtro  ·  {X}: ordem  ·  {Y}: decalques  ·  {B}: fechar"
PAD_TIPS2.ruRU.PAD_TIP_LIBRARY = "Библиотека  —  {DPAD}: выбор  ·  {A}: на пюпитр, затем читать  ·  {LB}, {RB}: полки  ·  {LT}, {RT}: фильтр  ·  {X}: сортировка  ·  {Y}: оттиски  ·  {B}: закрыть"
PAD_TIPS2.koKR.PAD_TIP_LIBRARY = "서재  —  {DPAD}: 선택  ·  {A}: 독서대, 다시 누르면 읽기  ·  {LB}, {RB}: 책장  ·  {LT}, {RT}: 분류  ·  {X}: 정렬  ·  {Y}: 탁본  ·  {B}: 닫기"
PAD_TIPS2.zhCN.PAD_TIP_LIBRARY = "藏书馆  —  {DPAD}：选择  ·  {A}：放上书架台，再按阅读  ·  {LB}，{RB}：书架  ·  {LT}，{RT}：分类  ·  {X}：排序  ·  {Y}：拓本  ·  {B}：关闭"
PAD_TIPS2.zhTW.PAD_TIP_LIBRARY = "藏書館  —  {DPAD}：選擇  ·  {A}：放上書架台，再按閱讀  ·  {LB}，{RB}：書架  ·  {LT}，{RT}：分類  ·  {X}：排序  ·  {Y}：拓本  ·  {B}：關閉"
PAD_TIPS2.enUS.PAD_TIP_RUBBINGS = "Rubbings  —  {LEFT}{RIGHT} {LB}{RB}: turn pages  ·  {A}: see the plaque  ·  {Y}: ribbon menu  ·  {B}: close"
PAD_TIPS2.frFR.PAD_TIP_RUBBINGS = "Estampages  —  {LEFT}{RIGHT} {LB}{RB} : tourner les pages  ·  {A} : voir la plaque  ·  {Y} : menu du ruban  ·  {B} : fermer"
PAD_TIPS2.deDE.PAD_TIP_RUBBINGS = "Abriebe  —  {LEFT}{RIGHT} {LB}{RB}: blättern  ·  {A}: Tafel ansehen  ·  {Y}: Menü des Lesebands  ·  {B}: schließen"
PAD_TIPS2.esES.PAD_TIP_RUBBINGS = "Calcos  —  {LEFT}{RIGHT} {LB}{RB}: pasar páginas  ·  {A}: ver la placa  ·  {Y}: menú de la cinta  ·  {B}: cerrar"
PAD_TIPS2.itIT.PAD_TIP_RUBBINGS = "Calchi  —  {LEFT}{RIGHT} {LB}{RB}: gira le pagine  ·  {A}: vedi la targa  ·  {Y}: menu del nastro  ·  {B}: chiudi"
PAD_TIPS2.ptBR.PAD_TIP_RUBBINGS = "Decalques  —  {LEFT}{RIGHT} {LB}{RB}: virar páginas  ·  {A}: ver a placa  ·  {Y}: menu da fita  ·  {B}: fechar"
PAD_TIPS2.ruRU.PAD_TIP_RUBBINGS = "Оттиски  —  {LEFT}{RIGHT} {LB}{RB}: листать  ·  {A}: смотреть табличку  ·  {Y}: меню закладки  ·  {B}: закрыть"
PAD_TIPS2.koKR.PAD_TIP_RUBBINGS = "탁본  —  {LEFT}{RIGHT} {LB}{RB}: 페이지 넘기기  ·  {A}: 비석 보기  ·  {Y}: 책갈피 메뉴  ·  {B}: 닫기"
PAD_TIPS2.zhCN.PAD_TIP_RUBBINGS = "拓本  —  {LEFT}{RIGHT} {LB}{RB}：翻页  ·  {A}：查看石碑  ·  {Y}：书签菜单  ·  {B}：关闭"
PAD_TIPS2.zhTW.PAD_TIP_RUBBINGS = "拓本  —  {LEFT}{RIGHT} {LB}{RB}：翻頁  ·  {A}：查看石碑  ·  {Y}：書籤選單  ·  {B}：關閉"
-- Aide de la page Manette : bibliotheque et Share.
PAD_TIPS2.enUS.PAD_HELP6 = "Library and rubbings: {DPAD} to choose, {A} puts the book on the lectern then reads it, {LB} and {RB} for the previous / next shelves (when there are more books than fit), {LT} and {RT} for the filters, {X} to sort, {Y} for the notebook."
PAD_TIPS2.enUS.PAD_HELP7 = "{SHARE} opens and closes Storytale's options by default. You can put it on something else, like the library, in the game's key bindings (Storytale). During a conversation or a book, it stays with Spoken's player."
PAD_TIPS2.frFR.PAD_HELP6 = "Bibliothèque et estampages : {DPAD} pour choisir, {A} pose le livre sur le pupitre puis le lit, {LB} et {RB} pour les étagères précédentes / suivantes (quand il y a plus de livres que de place), {LT} et {RT} pour les filtres, {X} pour le tri, {Y} pour le carnet."
PAD_TIPS2.frFR.PAD_HELP7 = "{SHARE} ouvre et ferme les options de Storytale par défaut. Vous pouvez le mettre sur autre chose, comme la bibliothèque, dans les raccourcis du jeu (Storytale). Pendant une conversation ou un livre, il reste au lecteur de Spoken."
PAD_TIPS2.deDE.PAD_HELP6 = "Bibliothek und Abriebe: {DPAD} zum Wählen, {A} legt das Buch aufs Lesepult und liest es dann, {LB} und {RB} für die vorherigen / nächsten Regale (wenn nicht alle Bücher Platz haben), {LT} und {RT} für die Filter, {X} zum Sortieren, {Y} für das Heft."
PAD_TIPS2.deDE.PAD_HELP7 = "{SHARE} öffnet und schließt standardmäßig die Storytale-Optionen. Du kannst es in den Tastenbelegungen des Spiels (Storytale) auf etwas anderes legen, etwa die Bibliothek. In einem Gespräch oder Buch bleibt es beim Spoken-Player."
PAD_TIPS2.esES.PAD_HELP6 = "Biblioteca y calcos: {DPAD} para elegir, {A} pone el libro en el atril y luego lo lee, {LB} y {RB} para los estantes anteriores / siguientes (cuando hay más libros de los que caben), {LT} y {RT} para los filtros, {X} para ordenar, {Y} para el cuaderno."
PAD_TIPS2.esES.PAD_HELP7 = "{SHARE} abre y cierra las opciones de Storytale por defecto. Puedes asignarlo a otra cosa, como la biblioteca, en los atajos del juego (Storytale). Durante una conversación o un libro, sigue siendo del reproductor de Spoken."
PAD_TIPS2.itIT.PAD_HELP6 = "Biblioteca e calchi: {DPAD} per scegliere, {A} mette il libro sul leggio e poi lo legge, {LB} e {RB} per gli scaffali precedenti / successivi (quando i libri non ci stanno tutti), {LT} e {RT} per i filtri, {X} per l'ordine, {Y} per il quaderno."
PAD_TIPS2.itIT.PAD_HELP7 = "{SHARE} apre e chiude le opzioni di Storytale per impostazione predefinita. Puoi assegnarlo ad altro, come la biblioteca, nei tasti del gioco (Storytale). Durante una conversazione o un libro resta al lettore di Spoken."
PAD_TIPS2.ptBR.PAD_HELP6 = "Biblioteca e decalques: {DPAD} para escolher, {A} põe o livro no atril e depois o lê, {LB} e {RB} para as estantes anteriores / seguintes (quando há mais livros do que cabem), {LT} e {RT} para os filtros, {X} para ordenar, {Y} para o caderno."
PAD_TIPS2.ptBR.PAD_HELP7 = "{SHARE} abre e fecha as opções do Storytale por padrão. Você pode atribuí-lo a outra coisa, como a biblioteca, nos atalhos do jogo (Storytale). Durante uma conversa ou um livro, continua com o reprodutor do Spoken."
PAD_TIPS2.ruRU.PAD_HELP6 = "Библиотека и оттиски: {DPAD} — выбор, {A} кладёт книгу на пюпитр, затем открывает её, {LB} и {RB} — предыдущие / следующие полки (когда книги не помещаются), {LT} и {RT} — фильтры, {X} — сортировка, {Y} — тетрадь."
PAD_TIPS2.ruRU.PAD_HELP7 = "По умолчанию {SHARE} открывает и закрывает настройки Storytale. Его можно назначить на другое, например на библиотеку, в назначениях клавиш игры (Storytale). Во время разговора или чтения книги он остаётся у проигрывателя Spoken."
PAD_TIPS2.koKR.PAD_HELP6 = "서재와 탁본: {DPAD}로 선택, {A}은 책을 독서대에 올리고 다시 누르면 읽기, {LB} {RB} 이전 / 다음 책장 (책이 다 들어가지 않을 때), {LT} {RT} 분류, {X} 정렬, {Y} 탁본 수첩."
PAD_TIPS2.koKR.PAD_HELP7 = "{SHARE}는 기본적으로 Storytale 설정을 열고 닫습니다. 게임 단축키 설정(Storytale)에서 서재 등 다른 기능에 지정할 수 있습니다. 대화나 책을 읽는 동안에는 Spoken 플레이어가 사용합니다."
PAD_TIPS2.zhCN.PAD_HELP6 = "藏书馆与拓本：{DPAD}选择，{A} 把书放上书架台，再按阅读，{LB} 和 {RB} 切换上一个 / 下一个书架（书放不下时），{LT} 和 {RT} 切换分类，{X} 排序，{Y} 打开拓本册。"
PAD_TIPS2.zhCN.PAD_HELP7 = "{SHARE} 默认打开和关闭 Storytale 设置。可以在游戏的按键设置（Storytale）中把它改为其他功能，例如藏书馆。对话或阅读书籍时，它仍归 Spoken 播放器使用。"
PAD_TIPS2.zhTW.PAD_HELP6 = "藏書館與拓本：{DPAD}選擇，{A} 把書放上書架台，再按閱讀，{LB} 和 {RB} 切換上一個 / 下一個書架（書放不下時），{LT} 和 {RT} 切換分類，{X} 排序，{Y} 打開拓本冊。"
PAD_TIPS2.zhTW.PAD_HELP7 = "{SHARE} 預設打開和關閉 Storytale 設定。可以在遊戲的按鍵設定（Storytale）中把它改為其他功能，例如藏書館。對話或閱讀書籍時，它仍歸 Spoken 播放器使用。"
PAD_TIPS2.esMX = PAD_TIPS2.esES
for loc, list in pairs(PAD_TIPS2) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then for k, v in pairs(list) do dest[k] = v end end
end

-- Theme DialogueUI : sa vraie interface.
local THEME_DUI_L = {
    enUS = { THEME_DUI = "DialogueUI (its own interface)" },
    frFR = { THEME_DUI = "DialogueUI (sa propre interface)" },
    deDE = { THEME_DUI = "DialogueUI (eigene Oberfläche)" },
    esES = { THEME_DUI = "DialogueUI (su propia interfaz)" },
    itIT = { THEME_DUI = "DialogueUI (la sua interfaccia)" },
    ptBR = { THEME_DUI = "DialogueUI (interface própria)" },
    ruRU = { THEME_DUI = "DialogueUI (собственный интерфейс)" },
    koKR = { THEME_DUI = "DialogueUI (자체 인터페이스)" },
    zhCN = { THEME_DUI = "DialogueUI（其自身界面）" },
    zhTW = { THEME_DUI = "DialogueUI（其自身介面）" },
}
THEME_DUI_L.esMX = THEME_DUI_L.esES
for loc, list in pairs(THEME_DUI_L) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then for k, v in pairs(list) do dest[k] = v end end
end

-- Tombes et monuments (souvent l'hommage a une vraie personne) : pas un "recit".
enUS.GRAVE_READ, enUS.GRAVE_NEW = "I have paid my respects here.", "I have not paid my respects here yet..."
enUS.GRAVE_READING = "I am paying my respects..."
for loc, v in pairs({
    frFR = { "Je me suis déjà recueilli ici.", "Je ne me suis pas encore recueilli ici…" },
    deDE = { "Ich habe hier bereits innegehalten.", "Hier habe ich noch nicht innegehalten…" },
    esES = { "Ya presenté aquí mis respetos.", "Aún no he presentado aquí mis respetos…" },
    esMX = { "Ya presenté aquí mis respetos.", "Aún no he presentado aquí mis respetos…" },
    itIT = { "Ho già reso omaggio qui.", "Non ho ancora reso omaggio qui…" },
    ptBR = { "Já prestei minhas homenagens aqui.", "Ainda não prestei minhas homenagens aqui…" },
    ruRU = { "Я уже почтил здесь память.", "Я ещё не почтил здесь память…" },
    koKR = { "이곳에서 이미 추모했다.", "아직 이곳에서 추모하지 않았다…" },
    zhCN = { "我已在此致敬。", "我还未在此致敬……" },
    zhTW = { "我已在此致敬。", "我還未在此致敬……" },
}) do if T[loc] then T[loc].GRAVE_READ, T[loc].GRAVE_NEW = v[1], v[2] end end
for loc, v in pairs({ frFR = "Je me recueille…", deDE = "Ich halte inne…", esES = "Estoy presentando mis respetos…", esMX = "Estoy presentando mis respetos…", itIT = "Sto rendendo omaggio…", ptBR = "Estou prestando minhas homenagens…", ruRU = "Я чту память…", koKR = "추모하는 중이다…", zhCN = "我正在致敬……", zhTW = "我正在致敬……" }) do if T[loc] then T[loc].GRAVE_READING = v end end

-- Astuce sous "File de lecture intelligente".
enUS.SPOKEN_SMART_HINT = "Tip: to let NPCs finish their line when you close the window, uncheck \"Stop When Window Closes\" in Spoken's options."
for loc, v in pairs({
    frFR = "Astuce : pour laisser les PNJ finir leur phrase quand vous fermez la fenêtre, décochez « Stop When Window Closes » dans les options de Spoken.",
    deDE = "Tipp: Damit NPCs ihren Satz beim Schließen des Fensters beenden, deaktiviere „Stop When Window Closes“ in den Optionen von Spoken.",
    esES = "Consejo: para que los PNJ terminen su frase al cerrar la ventana, desmarca «Stop When Window Closes» en las opciones de Spoken.",
    esMX = "Consejo: para que los PNJ terminen su frase al cerrar la ventana, desmarca «Stop When Window Closes» en las opciones de Spoken.",
    itIT = "Suggerimento: per lasciare che i PNG finiscano la frase quando chiudi la finestra, deseleziona «Stop When Window Closes» nelle opzioni di Spoken.",
    ptBR = "Dica: para os NPCs terminarem a frase ao fechar a janela, desmarque «Stop When Window Closes» nas opções do Spoken.",
    ruRU = "Совет: чтобы NPC договаривали фразу при закрытии окна, снимите «Stop When Window Closes» в настройках Spoken.",
    koKR = "팁: 창을 닫아도 NPC가 말을 끝내게 하려면 Spoken 설정에서 「Stop When Window Closes」를 해제하세요.",
    zhCN = "提示：若要在关闭窗口时让 NPC 说完，请在 Spoken 的选项中取消勾选「Stop When Window Closes」。",
    zhTW = "提示：若要在關閉視窗時讓 NPC 說完，請在 Spoken 的選項中取消勾選「Stop When Window Closes」。",
}) do if T[loc] then T[loc].SPOKEN_SMART_HINT = v end end

-- Message unique dans le chat quand Spoken n'est pas installe.
enUS.SPOKEN_TIP = "Storytale pairs well with |cffffd200Spoken|r, which gives a voice to NPCs, quests and books. You'll find it on CurseForge."
for loc, v in pairs({
    frFR = "Storytale s'accorde très bien avec |cffffd200Spoken|r, qui donne une voix aux PNJ, aux quêtes et aux livres. Vous le trouverez sur CurseForge.",
    deDE = "Storytale passt wunderbar zu |cffffd200Spoken|r, das NPCs, Quests und Büchern eine Stimme gibt. Du findest es auf CurseForge.",
    esES = "Storytale combina muy bien con |cffffd200Spoken|r, que da voz a los PNJ, las misiones y los libros. Lo encontrarás en CurseForge.",
    esMX = "Storytale combina muy bien con |cffffd200Spoken|r, que da voz a los PNJ, las misiones y los libros. Lo encontrarás en CurseForge.",
    itIT = "Storytale si abbina benissimo a |cffffd200Spoken|r, che dà voce a PNG, missioni e libri. Lo trovi su CurseForge.",
    ptBR = "Storytale combina muito bem com o |cffffd200Spoken|r, que dá voz aos NPCs, às missões e aos livros. Você o encontra no CurseForge.",
    ruRU = "Storytale отлично сочетается со |cffffd200Spoken|r, который озвучивает NPC, задания и книги. Его можно найти на CurseForge.",
    koKR = "Storytale은 NPC, 퀘스트, 책에 목소리를 입혀 주는 |cffffd200Spoken|r과 잘 어울립니다. CurseForge에서 찾을 수 있습니다.",
    zhCN = "Storytale 与 |cffffd200Spoken|r 搭配效果很好，它能为 NPC、任务和书籍配音。可在 CurseForge 上找到。",
    zhTW = "Storytale 與 |cffffd200Spoken|r 搭配效果很好，它能為 NPC、任務和書籍配音。可在 CurseForge 上找到。",
}) do if T[loc] then T[loc].SPOKEN_TIP = v end end

-- Surlignage du mot lu dans la bulle (libelle court + infobulle).
enUS.BUBBLE_HIGHLIGHT = "Highlight the word being read"
enUS.BUBBLE_HIGHLIGHT_TIP = "In the bubble, the word the voice is saying is coloured, like in Spoken's window. Only when \"Highlight Words\" is also checked in Spoken's options."
for loc, v in pairs({
    frFR = { "Surligner le mot lu", "Dans la bulle, le mot que dit la voix est mis en couleur, comme dans la fenêtre de Spoken. Seulement si « Highlight Words » est aussi coché dans les options de Spoken." },
    deDE = { "Gelesenes Wort hervorheben", "In der Sprechblase wird das Wort, das die Stimme gerade spricht, farbig hervorgehoben, wie im Fenster von Spoken. Nur wenn „Highlight Words“ auch in den Optionen von Spoken aktiviert ist." },
    esES = { "Resaltar la palabra leída", "En el bocadillo, la palabra que dice la voz se colorea, como en la ventana de Spoken. Solo si «Highlight Words» también está marcado en las opciones de Spoken." },
    esMX = { "Resaltar la palabra leída", "En el globo, la palabra que dice la voz se colorea, como en la ventana de Spoken. Solo si «Highlight Words» también está marcado en las opciones de Spoken." },
    itIT = { "Evidenzia la parola letta", "Nel fumetto, la parola che la voce sta dicendo viene colorata, come nella finestra di Spoken. Solo se «Highlight Words» è selezionato anche nelle opzioni di Spoken." },
    ptBR = { "Destacar a palavra lida", "No balão, a palavra que a voz está dizendo fica colorida, como na janela do Spoken. Só se «Highlight Words» também estiver marcado nas opções do Spoken." },
    ruRU = { "Подсвечивать читаемое слово", "В облачке слово, которое произносит голос, выделяется цветом, как в окне Spoken. Только если в настройках Spoken тоже включено «Highlight Words»." },
    koKR = { "읽는 단어 강조", "말풍선에서 목소리가 읽고 있는 단어에 색을 입힙니다. Spoken 창과 같습니다. Spoken 설정에서 「Highlight Words」도 켜져 있을 때만 작동합니다." },
    zhCN = { "高亮正在朗读的词", "在气泡中，为语音正在朗读的词着色，与 Spoken 的窗口相同。仅当 Spoken 选项中也勾选了「Highlight Words」时生效。" },
    zhTW = { "醒目標示正在朗讀的詞", "在對話泡泡中，為語音正在朗讀的詞上色，與 Spoken 的視窗相同。僅當 Spoken 選項中也勾選了「Highlight Words」時生效。" },
}) do if T[loc] then T[loc].BUBBLE_HIGHLIGHT, T[loc].BUBBLE_HIGHLIGHT_TIP = v[1], v[2] end end

-- Affichage de la bulle : ecriture progressive ou page entiere.
local BUBBLE_MODE = {
    enUS = { "Text display:", "Typewriter", "All at once",
        "The text is written letter by letter, at the pace of the voice when a voice reads.",
        "The text is shown at once. In bubbles, the whole text is in one bubble: when it is long, scroll it with the mouse wheel over the bubble or L1 / R1 on a gamepad (it follows the voice until you scroll). While a voice reads, the word it is saying is coloured when \"Highlight the word being read\" is checked (and \"Highlight Words\" in Spoken's options).",
        "Manual advance", "The text is shown at once, without highlighting. In bubbles, each part stays until you turn it, like a book: left-click the bubble or use \"Text: next\", right-click or \"Text: previous\" to go back (Key Bindings > AddOns > Storytale; a gamepad button works too). The voice is off: you read at your own pace.", "Text: next", "Text: previous" },
    frFR = { "Affichage du texte :", "Écriture progressive", "Tout d'un coup",
        "Le texte s'écrit lettre par lettre, au rythme de la voix quand une voix lit.",
        "Le texte s'affiche d'un coup. Dans les bulles, tout le texte tient dans une seule bulle : quand il est long, faites-le défiler avec la molette sur la bulle ou L1 / R1 à la manette (il suit la voix tant que vous ne le faites pas défiler). Quand une voix lit, le mot qu'elle dit est mis en couleur si « Surligner le mot lu » est coché (et « Highlight Words » dans les options de Spoken).",
        "Avance manuelle", "Le texte s'affiche d'un coup, sans surlignage. Dans les bulles, chaque partie reste jusqu'à ce que vous la tourniez, comme un livre : clic gauche sur la bulle ou « Texte : suite », clic droit ou « Texte : précédent » pour revenir (Raccourcis > AddOns > Storytale ; un bouton de manette marche aussi). La voix est coupée : vous lisez à votre rythme.", "Texte : suite", "Texte : précédent" },
    deDE = { "Textanzeige:", "Schreibmaschine", "Alles auf einmal",
        "Der Text wird Buchstabe für Buchstabe geschrieben, im Tempo der Stimme, wenn eine Stimme liest.",
        "Der Text wird auf einmal angezeigt. In Sprechblasen steht der ganze Text in einer Blase: Ist er lang, scrollst du ihn mit dem Mausrad über der Blase oder mit L1 / R1 am Controller (er folgt der Stimme, bis du selbst scrollst). Während eine Stimme liest, wird das gesprochene Wort farbig hervorgehoben, wenn „Gelesenes Wort hervorheben“ aktiviert ist (und „Highlight Words“ in den Optionen von Spoken).",
        "Manuell weiter", "Der Text wird auf einmal angezeigt, ohne Hervorhebung. In Sprechblasen bleibt jeder Teil, bis du weiterblätterst, wie in einem Buch: Linksklick auf die Sprechblase oder „Text: weiter“, Rechtsklick oder „Text: zurück“ zum Zurückgehen (Tastenbelegung > AddOns > Storytale; auch eine Controllertaste geht). Die Stimme ist aus: Du liest in deinem Tempo.", "Text: weiter", "Text: zurück" },
    esES = { "Visualización del texto:", "Escritura progresiva", "Todo de una vez",
        "El texto se escribe letra a letra, al ritmo de la voz cuando lee una voz.",
        "El texto se muestra de una vez. En los bocadillos, todo el texto cabe en un solo bocadillo: si es largo, desplázalo con la rueda del ratón sobre el bocadillo o con L1 / R1 en el mando (sigue a la voz hasta que lo desplaces tú). Mientras lee una voz, la palabra que dice se colorea si «Resaltar la palabra leída» está marcado (y «Highlight Words» en las opciones de Spoken).",
        "Avance manual", "El texto se muestra de una vez, sin resaltado. En los bocadillos, cada parte se queda hasta que la pases, como un libro: clic izquierdo en el bocadillo o «Texto: siguiente», clic derecho o «Texto: anterior» para volver (Asignar teclas > Accesorios > Storytale; también vale un botón del mando). La voz está desactivada: lees a tu ritmo.", "Texto: siguiente", "Texto: anterior" },
    esMX = { "Visualización del texto:", "Escritura progresiva", "Todo de una vez",
        "El texto se escribe letra por letra, al ritmo de la voz cuando lee una voz.",
        "El texto se muestra de una vez. En los globos, todo el texto cabe en un solo globo: si es largo, desplázalo con la rueda del ratón sobre el globo o con L1 / R1 en el control (sigue a la voz hasta que lo desplaces tú). Mientras lee una voz, la palabra que dice se colorea si «Resaltar la palabra leída» está marcado (y «Highlight Words» en las opciones de Spoken).",
        "Avance manual", "El texto se muestra de una vez, sin resaltado. En los globos, cada parte se queda hasta que la pases, como un libro: clic izquierdo en el globo o «Texto: siguiente», clic derecho o «Texto: anterior» para regresar (Asignar teclas > Accesorios > Storytale; también sirve un botón del control). La voz está desactivada: lees a tu ritmo.", "Texto: siguiente", "Texto: anterior" },
    itIT = { "Visualizzazione del testo:", "Scrittura progressiva", "Tutto subito",
        "Il testo si scrive lettera per lettera, al ritmo della voce quando una voce legge.",
        "Il testo appare subito. Nei fumetti, tutto il testo sta in un solo fumetto: se è lungo, scorrilo con la rotellina sul fumetto o con L1 / R1 sul controller (segue la voce finché non lo scorri tu). Mentre una voce legge, la parola che sta dicendo viene colorata se «Evidenzia la parola letta» è selezionato (e «Highlight Words» nelle opzioni di Spoken).",
        "Avanzamento manuale", "Il testo appare subito, senza evidenziazione. Nei fumetti, ogni parte resta finché non la giri, come un libro: clic sinistro sul fumetto o «Testo: avanti», clic destro o «Testo: indietro» per tornare (Comandi > AddOn > Storytale; va bene anche un tasto del controller). La voce è disattivata: leggi al tuo ritmo.", "Testo: avanti", "Testo: indietro" },
    ptBR = { "Exibição do texto:", "Escrita progressiva", "Tudo de uma vez",
        "O texto é escrito letra por letra, no ritmo da voz quando uma voz lê.",
        "O texto aparece de uma vez. Nos balões, todo o texto fica em um só balão: se for longo, role-o com a roda do mouse sobre o balão ou com L1 / R1 no controle (ele segue a voz até você rolar). Enquanto uma voz lê, a palavra que ela diz fica colorida se «Destacar a palavra lida» estiver marcado (e «Highlight Words» nas opções do Spoken).",
        "Avanço manual", "O texto aparece de uma vez, sem destaque. Nos balões, cada parte fica até você virá-la, como um livro: clique esquerdo no balão ou «Texto: próximo», clique direito ou «Texto: anterior» para voltar (Atalhos > AddOns > Storytale; um botão do controle também serve). A voz fica desligada: você lê no seu ritmo.", "Texto: próximo", "Texto: anterior" },
    ruRU = { "Показ текста:", "Постепенно", "Сразу целиком",
        "Текст пишется по буквам, в темпе голоса, когда читает голос.",
        "Текст показывается сразу. В облачках весь текст помещается в одно облачко: если он длинный, прокручивайте его колесом мыши над облачком или L1 / R1 на геймпаде (он следует за голосом, пока вы не прокрутите сами). Пока читает голос, произносимое слово выделяется цветом, если включено «Подсвечивать читаемое слово» (и «Highlight Words» в настройках Spoken).",
        "Вручную", "Текст показывается сразу, без подсветки. В облачках каждая часть остаётся, пока вы её не перевернёте, как в книге: левый щелчок по облачку или «Текст: далее», правый щелчок или «Текст: назад», чтобы вернуться (Назначение клавиш > Модификации > Storytale; подойдёт и кнопка геймпада). Голос выключен: вы читаете в своём темпе.", "Текст: далее", "Текст: назад" },
    koKR = { "텍스트 표시:", "한 글자씩", "한 번에",
        "글이 한 글자씩 써집니다. 목소리가 읽을 때는 목소리의 속도에 맞춥니다.",
        "텍스트가 한 번에 표시됩니다. 말풍선에서는 전체 텍스트가 하나의 말풍선에 들어갑니다. 길면 말풍선 위에서 마우스 휠이나 게임패드의 L1 / R1로 스크롤합니다 (직접 스크롤하기 전까지는 목소리를 따라갑니다). 목소리가 읽는 동안 「읽는 단어 강조」가 켜져 있으면 읽고 있는 단어에 색을 입힙니다 (Spoken 설정의 「Highlight Words」도 필요).",
        "수동 넘김", "텍스트가 강조 없이 한 번에 표시됩니다. 말풍선에서는 책처럼 직접 넘길 때까지 각 부분이 유지됩니다: 말풍선 왼쪽 클릭 또는 「텍스트: 다음」, 오른쪽 클릭 또는 「텍스트: 이전」으로 돌아가기 (단축키 설정 > 애드온 > Storytale, 게임패드 버튼도 가능). 목소리는 꺼지며, 원하는 속도로 읽습니다.", "텍스트: 다음", "텍스트: 이전" },
    zhCN = { "文字显示：", "逐字显示", "一次显示",
        "文字逐字出现；有语音朗读时随语音的节奏。",
        "文字一次显示。在气泡中，全部文字在同一个气泡里：文字较长时，可在气泡上用鼠标滚轮或手柄的 L1 / R1 滚动（在你自己滚动之前会跟随语音）。语音朗读时，若勾选「高亮正在朗读的词」（以及 Spoken 选项中的「Highlight Words」），正在朗读的词会着色。",
        "手动翻页", "文字一次显示，不高亮。在气泡中，每一段会停留到你翻页为止，就像一本书：左键点击气泡或「文字：下一段」，右键或「文字：上一段」返回（按键设置 > 插件 > Storytale；也可用手柄按键）。不播放语音，按你自己的节奏阅读。", "文字：下一段", "文字：上一段" },
    zhTW = { "文字顯示：", "逐字顯示", "一次顯示",
        "文字逐字出現；有語音朗讀時隨語音的節奏。",
        "文字一次顯示。在泡泡中，全部文字在同一個泡泡裡：文字較長時，可在泡泡上用滑鼠滾輪或手把的 L1 / R1 捲動（在你自己捲動之前會跟隨語音）。語音朗讀時，若勾選「醒目標示正在朗讀的詞」（以及 Spoken 選項中的「Highlight Words」），正在朗讀的詞會上色。",
        "手動翻頁", "文字一次顯示，不醒目標示。在泡泡中，每一段會停留到你翻頁為止，就像一本書：左鍵點擊泡泡或「文字：下一段」，右鍵或「文字：上一段」返回（按鍵設定 > 插件 > Storytale；也可用手把按鍵）。不播放語音，依你自己的節奏閱讀。", "文字：下一段", "文字：上一段" },
}
for loc, v in pairs(BUBBLE_MODE) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then
        dest.BUBBLE_MODE, dest.BUBBLE_MODE_TYPE, dest.BUBBLE_MODE_PAGE = v[1], v[2], v[3]
        dest.BUBBLE_MODE_TYPE_TIP, dest.BUBBLE_MODE_PAGE_TIP = v[4], v[5]
        dest.BUBBLE_MODE_MANUAL, dest.BUBBLE_MODE_MANUAL_TIP, dest.BUBBLE_NEXT_KEY, dest.BUBBLE_PREV_KEY = v[6], v[7], v[8], v[9]
    end
end

-- Theme Personnalise : couleur du mot lu par la voix de Spoken (pastille, avec Spoken seulement).
local CUSTOM_WORD = {
    enUS = { "Word read", "Colour of the word the voice is saying in the bubble (Spoken). Right-click: automatic (gold on light text, dark red on dark text)." },
    frFR = { "Mot lu", "Couleur du mot que dit la voix dans la bulle (Spoken). Clic droit : automatique (or sur texte clair, rouge foncé sur texte sombre)." },
    deDE = { "Gelesenes Wort", "Farbe des Wortes, das die Stimme in der Sprechblase spricht (Spoken). Rechtsklick: automatisch (Gold auf hellem Text, Dunkelrot auf dunklem Text)." },
    esES = { "Palabra leída", "Color de la palabra que dice la voz en el bocadillo (Spoken). Clic derecho: automático (dorado sobre texto claro, rojo oscuro sobre texto oscuro)." },
    esMX = { "Palabra leída", "Color de la palabra que dice la voz en el globo (Spoken). Clic derecho: automático (dorado sobre texto claro, rojo oscuro sobre texto oscuro)." },
    itIT = { "Parola letta", "Colore della parola che la voce sta dicendo nel fumetto (Spoken). Clic destro: automatico (oro su testo chiaro, rosso scuro su testo scuro)." },
    ptBR = { "Palavra lida", "Cor da palavra que a voz está dizendo no balão (Spoken). Clique direito: automático (dourado em texto claro, vermelho escuro em texto escuro)." },
    ruRU = { "Читаемое слово", "Цвет слова, которое произносит голос в облачке (Spoken). Правый клик: автоматически (золотой на светлом тексте, тёмно-красный на тёмном)." },
    koKR = { "읽는 단어", "말풍선에서 목소리가 읽고 있는 단어의 색입니다 (Spoken). 오른쪽 클릭: 자동 (밝은 글자에는 금색, 어두운 글자에는 진한 빨강)." },
    zhCN = { "朗读的词", "气泡中语音正在朗读的词的颜色（Spoken）。右键：自动（浅色文字用金色，深色文字用深红色）。" },
    zhTW = { "朗讀的詞", "泡泡中語音正在朗讀的詞的顏色（Spoken）。右鍵：自動（淺色文字用金色，深色文字用深紅色）。" },
}
for loc, v in pairs(CUSTOM_WORD) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then dest.CUSTOM_WORD, dest.CUSTOM_WORD_TIP = v[1], v[2] end
end

-- Libelles courts des options (details dans l'infobulle de chaque case, cles *_TIP).
local SHORT = {
    enUS = { FRAMED_FOLLOW = "Frames stick to the NPC", SIDE_AUTO = "Automatic", HIDE_NAMES = "Hide names during conversations", FLIGHT_SORT_DIST = "Distance", FLIGHT_SORT_COST = "Price", FLIGHT_SORT_NAME = "Name", FLIGHT_SORT_TIP = "Sort the flights by distance, price or name", WHEEL_SHADE = "Dark background behind the wheel", SELL_COIN = "Coin on the reward worth the most at a vendor", SELL_COIN_TIP = "|TInterface\\MoneyFrame\\UI-GoldIcon:0|t Sells for the most at a vendor (not necessarily the best item for you).", DEFAULTS_ALL_BTN = "Default all", PAGE_RESET_CONFIRM = "Reset the options of the page \"%s\" to their defaults?", DEFAULTS_BTN = "Defaults", PROFILE_COPY_FROM = "Copy settings from", PROFILE_DEL_ROW = "Delete profile", PROFILE_NEW_BTN = "New profile", PROFILE_FOR_NEW = "Profile for new characters", PROFILE_CLICK_TIP = "Pick with the arrows, then click to apply.", PROFILE_COPY_CONFIRM = "Copy the options of \"%s\" into this profile?", PROFILE_DEL_CONFIRM = "Delete the profile \"%s\"?\nCharacters using it go back to Main.", LOCK = "Lock windows", LOCK_TIP = "Prevents moving and resizing the wheel, the bubble and books.", ATTACH_NPC = "Wheel and bubble stick to the NPC", READ_MARKS = "Show if already read", READ_MARKS_TIP = "In the tooltip and in Spoken's queue.", BOOK_TIP_CURSOR = "Tooltip at the mouse", BOOK_TIP_CURSOR_TIP = "Instead of the corner of the screen.", BOOK_AUTOSCROLL = "Follow Spoken's voice", BOOK_AUTOSCROLL_TIP = "The text scrolls and the pages turn with the voice.", BOOK_TURN_FX = "Page-turn animation and sound", BOOK_VOICE_TURN = "Voice follows my pages", BOOK_STOP_CLOSE = "Stop the voice when closing a book", PLATE_STYLE = "Engraved plaques", FONT_SIZE = "Text size", HIDE_UI = "Hide UI while talking or reading", HIDE_UI_TIP = "During conversations and books.", PAD_USE = "Use the gamepad", QUEST_AUTO_W = "Automatic quest preview width", QUEST_AUTO_W_TIP = "Uncheck to set it with its grip.", THEME_BUBBLES = "Bubble above the NPC", THEME_BUBBLES_TIP = "Uncheck for a fixed frame. Azeroth, Illuminated and Whisper themes (and its colours) are always bubbles.", WHEEL_THEME = "Theme on the wheel too", SPOKEN_THEME = "Theme on Spoken's player too", SPOKEN_BUTTON = "Bubble / Spoken button on the wheel", SPOKEN_BUTTON_TIP = "Switches between the bubble and Spoken's player.", KEY_TOGGLE = "Bubble / Spoken key:", ZONE_ART = "Area pictures (Spoken)", ZONE_ART_TIP = "In Spoken's small window.", ZONE_ART_PAPER = "Painted paper edge", PROFILE_FACTORY_NOTE = "The Defaults profile keeps no changes." },
    frFR = { FRAMED_FOLLOW = "Les cadres restent collés au PNJ", SIDE_AUTO = "Automatique", HIDE_NAMES = "Cacher les noms pendant les conversations", FLIGHT_SORT_DIST = "Distance", FLIGHT_SORT_COST = "Prix", FLIGHT_SORT_NAME = "Nom", FLIGHT_SORT_TIP = "Trier les vols par distance, prix ou nom", WHEEL_SHADE = "Fond sombre derrière la roue", SELL_COIN = "Pièce d'or sur la récompense qui se revend le plus cher", SELL_COIN_TIP = "|TInterface\\MoneyFrame\\UI-GoldIcon:0|t Se revend le plus cher au marchand (pas forcément le meilleur objet pour vous).", DEFAULTS_ALL_BTN = "Tout par défaut", PAGE_RESET_CONFIRM = "Remettre par défaut les options de la page « %s » ?", DEFAULTS_BTN = "Par défaut", PROFILE_COPY_FROM = "Copier les réglages de", PROFILE_DEL_ROW = "Supprimer un profil", PROFILE_NEW_BTN = "Nouveau profil", PROFILE_FOR_NEW = "Profil des nouveaux personnages", PROFILE_CLICK_TIP = "Choisissez avec les flèches, puis cliquez pour appliquer.", PROFILE_COPY_CONFIRM = "Copier les options de « %s » dans ce profil ?", PROFILE_DEL_CONFIRM = "Supprimer le profil « %s » ?\nLes personnages qui l'utilisent reviennent au profil Principal.", LOCK = "Verrouiller les fenêtres", LOCK_TIP = "Empêche de déplacer et de redimensionner la roue, la bulle et les livres.", ATTACH_NPC = "La roue et la bulle restent collées au PNJ", READ_MARKS = "Indiquer si déjà lu", READ_MARKS_TIP = "Dans l'infobulle et dans la file de Spoken.", BOOK_TIP_CURSOR = "Infobulle à la souris", BOOK_TIP_CURSOR_TIP = "Au lieu du coin de l'écran.", BOOK_AUTOSCROLL = "Suivre la voix de Spoken", BOOK_AUTOSCROLL_TIP = "Le texte défile et les pages tournent avec la voix.", BOOK_TURN_FX = "Animation et son des pages", BOOK_VOICE_TURN = "La voix suit mes pages", BOOK_STOP_CLOSE = "Couper la voix en fermant un livre", PLATE_STYLE = "Plaques gravées", FONT_SIZE = "Taille du texte", HIDE_UI = "Cacher l'interface en dialogue et en lecture", HIDE_UI_TIP = "Pendant les dialogues et les livres.", PAD_USE = "Utiliser la manette", QUEST_AUTO_W = "Largeur auto de l'aperçu de quête", QUEST_AUTO_W_TIP = "Décocher pour la régler avec sa poignée.", THEME_BUBBLES = "Bulle au-dessus du PNJ", THEME_BUBBLES_TIP = "Décocher : cadre fixe. Les thèmes Azeroth, Bulle enluminée et Murmure (et ses couleurs) restent toujours en bulle.", WHEEL_THEME = "Thème aussi sur la roue", SPOKEN_THEME = "Thème aussi sur le lecteur Spoken", SPOKEN_BUTTON = "Bouton bulle / Spoken sur la roue", SPOKEN_BUTTON_TIP = "Bascule entre la bulle et le lecteur de Spoken.", KEY_TOGGLE = "Touche bulle / Spoken :", ZONE_ART = "Illustrations des lieux (Spoken)", ZONE_ART_TIP = "Dans la petite fenêtre de Spoken.", ZONE_ART_PAPER = "Bord de papier peint", PROFILE_FACTORY_NOTE = "Le profil Par défaut ne garde aucun changement." },
    deDE = { FRAMED_FOLLOW = "Rahmen bleiben am NPC", SIDE_AUTO = "Automatisch", HIDE_NAMES = "Namen während Gesprächen ausblenden", FLIGHT_SORT_DIST = "Entfernung", FLIGHT_SORT_COST = "Preis", FLIGHT_SORT_NAME = "Name", FLIGHT_SORT_TIP = "Flüge nach Entfernung, Preis oder Name sortieren", WHEEL_SHADE = "Dunkler Hintergrund hinter dem Dialograd", SELL_COIN = "Münze an der Belohnung, die beim Händler am meisten wert ist", SELL_COIN_TIP = "|TInterface\\MoneyFrame\\UI-GoldIcon:0|t Bringt beim Händler am meisten ein (nicht unbedingt der beste Gegenstand für Euch).", DEFAULTS_ALL_BTN = "Alles zurücksetzen", PAGE_RESET_CONFIRM = "Die Optionen der Seite „%s“ auf die Standardwerte zurücksetzen?", DEFAULTS_BTN = "Standard", PROFILE_COPY_FROM = "Einstellungen kopieren von", PROFILE_DEL_ROW = "Profil löschen", PROFILE_NEW_BTN = "Neues Profil", PROFILE_FOR_NEW = "Profil für neue Charaktere", PROFILE_CLICK_TIP = "Mit den Pfeilen wählen, dann klicken.", PROFILE_COPY_CONFIRM = "Die Optionen von „%s“ in dieses Profil kopieren?", PROFILE_DEL_CONFIRM = "Das Profil „%s“ löschen?\nCharaktere, die es nutzen, kehren zu Haupt zurück.", LOCK = "Fenster sperren", LOCK_TIP = "Verhindert das Verschieben und Ändern der Größe von Rad, Sprechblase und Büchern.", ATTACH_NPC = "Rad und Sprechblase bleiben am NPC", READ_MARKS = "Anzeigen, ob schon gelesen", READ_MARKS_TIP = "Im Tooltip und in Spokens Warteschlange.", BOOK_TIP_CURSOR = "Tooltip an der Maus", BOOK_TIP_CURSOR_TIP = "Statt in der Bildschirmecke.", BOOK_AUTOSCROLL = "Spokens Stimme folgen", BOOK_AUTOSCROLL_TIP = "Der Text scrollt und die Seiten blättern mit der Stimme.", BOOK_TURN_FX = "Animation und Geräusch beim Umblättern", BOOK_VOICE_TURN = "Stimme folgt meinen Seiten", BOOK_STOP_CLOSE = "Stimme beim Schließen eines Buches stoppen", PLATE_STYLE = "Gravierte Tafeln", FONT_SIZE = "Textgröße", HIDE_UI = "Oberfläche beim Sprechen und Lesen ausblenden", HIDE_UI_TIP = "Während Gesprächen und Büchern.", PAD_USE = "Gamepad verwenden", QUEST_AUTO_W = "Automatische Breite der Questvorschau", QUEST_AUTO_W_TIP = "Abwählen, um sie mit dem Griff einzustellen.", THEME_BUBBLES = "Sprechblase über dem NPC", THEME_BUBBLES_TIP = "Abwählen für einen festen Rahmen. Die Themen Azeroth, Illuminiert und Flüstern (samt Farben) bleiben immer Sprechblasen.", WHEEL_THEME = "Thema auch auf dem Rad", SPOKEN_THEME = "Thema auch auf Spokens Player", SPOKEN_BUTTON = "Knopf Sprechblase / Spoken am Rad", SPOKEN_BUTTON_TIP = "Wechselt zwischen Sprechblase und Spokens Player.", KEY_TOGGLE = "Taste Sprechblase / Spoken:", ZONE_ART = "Ortsbilder (Spoken)", ZONE_ART_TIP = "Im kleinen Fenster von Spoken.", ZONE_ART_PAPER = "Bemalter Papierrand", PROFILE_FACTORY_NOTE = "Das Profil Standard speichert keine Änderungen." },
    esES = { FRAMED_FOLLOW = "Los marcos se pegan al PNJ", SIDE_AUTO = "Automático", HIDE_NAMES = "Ocultar los nombres durante las conversaciones", FLIGHT_SORT_DIST = "Distancia", FLIGHT_SORT_COST = "Precio", FLIGHT_SORT_NAME = "Nombre", FLIGHT_SORT_TIP = "Ordenar los vuelos por distancia, precio o nombre", WHEEL_SHADE = "Fondo oscuro tras la rueda", SELL_COIN = "Moneda en la recompensa que más vale ante un mercader", SELL_COIN_TIP = "|TInterface\\MoneyFrame\\UI-GoldIcon:0|t Es la que más vale al venderla a un mercader (no necesariamente el mejor objeto para ti).", DEFAULTS_ALL_BTN = "Restablecer todo", PAGE_RESET_CONFIRM = "¿Restablecer las opciones de la página «%s»?", DEFAULTS_BTN = "Predeterminado", PROFILE_COPY_FROM = "Copiar ajustes de", PROFILE_DEL_ROW = "Borrar perfil", PROFILE_NEW_BTN = "Nuevo perfil", PROFILE_FOR_NEW = "Perfil para personajes nuevos", PROFILE_CLICK_TIP = "Elige con las flechas y haz clic para aplicar.", PROFILE_COPY_CONFIRM = "¿Copiar las opciones de «%s» en este perfil?", PROFILE_DEL_CONFIRM = "¿Borrar el perfil «%s»?\nLos personajes que lo usan vuelven al perfil Principal.", LOCK = "Bloquear ventanas", LOCK_TIP = "Impide mover y cambiar el tamaño de la rueda, el bocadillo y los libros.", ATTACH_NPC = "La rueda y el bocadillo se pegan al PNJ", READ_MARKS = "Indicar si ya se leyó", READ_MARKS_TIP = "En la descripción emergente y en la cola de Spoken.", BOOK_TIP_CURSOR = "Descripción junto al ratón", BOOK_TIP_CURSOR_TIP = "En lugar de la esquina de la pantalla.", BOOK_AUTOSCROLL = "Seguir la voz de Spoken", BOOK_AUTOSCROLL_TIP = "El texto se desplaza y las páginas pasan con la voz.", BOOK_TURN_FX = "Animación y sonido de las páginas", BOOK_VOICE_TURN = "La voz sigue mis páginas", BOOK_STOP_CLOSE = "Detener la voz al cerrar un libro", PLATE_STYLE = "Placas grabadas", FONT_SIZE = "Tamaño del texto", HIDE_UI = "Ocultar la interfaz al hablar o leer", HIDE_UI_TIP = "Durante las conversaciones y los libros.", PAD_USE = "Usar el mando", QUEST_AUTO_W = "Ancho automático de la vista previa de misión", QUEST_AUTO_W_TIP = "Desmarca para ajustarlo con su asa.", THEME_BUBBLES = "Bocadillo sobre el PNJ", THEME_BUBBLES_TIP = "Desmarca para un marco fijo. Los temas Azeroth, Iluminado y Susurro (y sus colores) siempre son bocadillos.", WHEEL_THEME = "Tema también en la rueda", SPOKEN_THEME = "Tema también en el reproductor de Spoken", SPOKEN_BUTTON = "Botón bocadillo / Spoken en la rueda", SPOKEN_BUTTON_TIP = "Alterna entre el bocadillo y el reproductor de Spoken.", KEY_TOGGLE = "Tecla bocadillo / Spoken:", ZONE_ART = "Imágenes de lugares (Spoken)", ZONE_ART_TIP = "En la ventana pequeña de Spoken.", ZONE_ART_PAPER = "Borde de papel pintado", PROFILE_FACTORY_NOTE = "El perfil Predeterminado no guarda cambios." },
    itIT = { FRAMED_FOLLOW = "Le cornici restano attaccate al PNG", SIDE_AUTO = "Automatico", HIDE_NAMES = "Nascondi i nomi durante le conversazioni", FLIGHT_SORT_DIST = "Distanza", FLIGHT_SORT_COST = "Prezzo", FLIGHT_SORT_NAME = "Nome", FLIGHT_SORT_TIP = "Ordina i voli per distanza, prezzo o nome", WHEEL_SHADE = "Sfondo scuro dietro la ruota", SELL_COIN = "Moneta sulla ricompensa che vale di più dal mercante", SELL_COIN_TIP = "|TInterface\\MoneyFrame\\UI-GoldIcon:0|t È quella che si vende a più dal mercante (non per forza l'oggetto migliore per te).", DEFAULTS_ALL_BTN = "Ripristina tutto", PAGE_RESET_CONFIRM = "Ripristinare le opzioni della pagina «%s»?", DEFAULTS_BTN = "Predefinite", PROFILE_COPY_FROM = "Copia impostazioni da", PROFILE_DEL_ROW = "Elimina profilo", PROFILE_NEW_BTN = "Nuovo profilo", PROFILE_FOR_NEW = "Profilo per i nuovi personaggi", PROFILE_CLICK_TIP = "Scegli con le frecce, poi clicca per applicare.", PROFILE_COPY_CONFIRM = "Copiare le opzioni di «%s» in questo profilo?", PROFILE_DEL_CONFIRM = "Eliminare il profilo «%s»?\nI personaggi che lo usano tornano al profilo Principale.", LOCK = "Blocca le finestre", LOCK_TIP = "Impedisce di spostare e ridimensionare la ruota, il fumetto e i libri.", ATTACH_NPC = "Ruota e fumetto restano attaccati al PNG", READ_MARKS = "Indica se già letto", READ_MARKS_TIP = "Nella descrizione e nella coda di Spoken.", BOOK_TIP_CURSOR = "Descrizione vicino al mouse", BOOK_TIP_CURSOR_TIP = "Invece che nell'angolo dello schermo.", BOOK_AUTOSCROLL = "Segui la voce di Spoken", BOOK_AUTOSCROLL_TIP = "Il testo scorre e le pagine girano con la voce.", BOOK_TURN_FX = "Animazione e suono delle pagine", BOOK_VOICE_TURN = "La voce segue le mie pagine", BOOK_STOP_CLOSE = "Ferma la voce chiudendo un libro", PLATE_STYLE = "Targhe incise", FONT_SIZE = "Dimensione del testo", HIDE_UI = "Nascondi l'interfaccia in dialogo e lettura", HIDE_UI_TIP = "Durante dialoghi e libri.", PAD_USE = "Usa il controller", QUEST_AUTO_W = "Larghezza automatica dell'anteprima missione", QUEST_AUTO_W_TIP = "Deseleziona per regolarla con la maniglia.", THEME_BUBBLES = "Fumetto sopra il PNG", THEME_BUBBLES_TIP = "Deseleziona per una cornice fissa. I temi Azeroth, Miniato e Sussurro (e i suoi colori) restano sempre fumetti.", WHEEL_THEME = "Tema anche sulla ruota", SPOKEN_THEME = "Tema anche sul lettore di Spoken", SPOKEN_BUTTON = "Pulsante fumetto / Spoken sulla ruota", SPOKEN_BUTTON_TIP = "Passa dal fumetto al lettore di Spoken.", KEY_TOGGLE = "Tasto fumetto / Spoken:", ZONE_ART = "Immagini dei luoghi (Spoken)", ZONE_ART_TIP = "Nella finestra piccola di Spoken.", ZONE_ART_PAPER = "Bordo di carta dipinta", PROFILE_FACTORY_NOTE = "Il profilo Predefinito non salva modifiche." },
    ptBR = { FRAMED_FOLLOW = "Os quadros ficam presos ao NPC", SIDE_AUTO = "Automático", HIDE_NAMES = "Ocultar os nomes durante as conversas", FLIGHT_SORT_DIST = "Distância", FLIGHT_SORT_COST = "Preço", FLIGHT_SORT_NAME = "Nome", FLIGHT_SORT_TIP = "Ordenar os voos por distância, preço ou nome", WHEEL_SHADE = "Fundo escuro atrás da roda", SELL_COIN = "Moeda na recompensa que vale mais no mercador", SELL_COIN_TIP = "|TInterface\\MoneyFrame\\UI-GoldIcon:0|t É a que vende por mais no mercador (não necessariamente o melhor item para você).", DEFAULTS_ALL_BTN = "Redefinir tudo", PAGE_RESET_CONFIRM = "Redefinir as opções da página «%s»?", DEFAULTS_BTN = "Padrão", PROFILE_COPY_FROM = "Copiar configurações de", PROFILE_DEL_ROW = "Excluir perfil", PROFILE_NEW_BTN = "Novo perfil", PROFILE_FOR_NEW = "Perfil para novos personagens", PROFILE_CLICK_TIP = "Escolha com as setas e clique para aplicar.", PROFILE_COPY_CONFIRM = "Copiar as opções de «%s» para este perfil?", PROFILE_DEL_CONFIRM = "Excluir o perfil «%s»?\nOs personagens que o usam voltam ao perfil Principal.", LOCK = "Travar janelas", LOCK_TIP = "Impede mover e redimensionar a roda, o balão e os livros.", ATTACH_NPC = "Roda e balão ficam presos ao NPC", READ_MARKS = "Indicar se já foi lido", READ_MARKS_TIP = "Na dica e na fila do Spoken.", BOOK_TIP_CURSOR = "Dica junto ao mouse", BOOK_TIP_CURSOR_TIP = "Em vez do canto da tela.", BOOK_AUTOSCROLL = "Seguir a voz do Spoken", BOOK_AUTOSCROLL_TIP = "O texto rola e as páginas viram com a voz.", BOOK_TURN_FX = "Animação e som das páginas", BOOK_VOICE_TURN = "A voz segue minhas páginas", BOOK_STOP_CLOSE = "Parar a voz ao fechar um livro", PLATE_STYLE = "Placas gravadas", FONT_SIZE = "Tamanho do texto", HIDE_UI = "Esconder a interface ao conversar ou ler", HIDE_UI_TIP = "Durante conversas e livros.", PAD_USE = "Usar o controle", QUEST_AUTO_W = "Largura automática da prévia da missão", QUEST_AUTO_W_TIP = "Desmarque para ajustá-la com a alça.", THEME_BUBBLES = "Balão sobre o NPC", THEME_BUBBLES_TIP = "Desmarque para um quadro fixo. Os temas Azeroth, Iluminado e Sussurro (e suas cores) são sempre balões.", WHEEL_THEME = "Tema também na roda", SPOKEN_THEME = "Tema também no reprodutor do Spoken", SPOKEN_BUTTON = "Botão balão / Spoken na roda", SPOKEN_BUTTON_TIP = "Alterna entre o balão e o reprodutor do Spoken.", KEY_TOGGLE = "Tecla balão / Spoken:", ZONE_ART = "Imagens dos lugares (Spoken)", ZONE_ART_TIP = "Na janela pequena do Spoken.", ZONE_ART_PAPER = "Borda de papel pintado", PROFILE_FACTORY_NOTE = "O perfil Padrão não guarda alterações." },
    ruRU = { FRAMED_FOLLOW = "Рамки держатся у NPC", SIDE_AUTO = "Автоматически", HIDE_NAMES = "Скрывать имена во время разговоров", FLIGHT_SORT_DIST = "Расстояние", FLIGHT_SORT_COST = "Цена", FLIGHT_SORT_NAME = "Название", FLIGHT_SORT_TIP = "Сортировать полёты по расстоянию, цене или названию", WHEEL_SHADE = "Тёмный фон за колесом диалога", SELL_COIN = "Монета у награды, которая дороже всего стоит у торговца", SELL_COIN_TIP = "|TInterface\\MoneyFrame\\UI-GoldIcon:0|t Дороже всего продаётся торговцу (не обязательно лучший предмет для вас).", DEFAULTS_ALL_BTN = "Сбросить всё", PAGE_RESET_CONFIRM = "Сбросить настройки страницы «%s»?", DEFAULTS_BTN = "По умолчанию", PROFILE_COPY_FROM = "Скопировать настройки из", PROFILE_DEL_ROW = "Удалить профиль", PROFILE_NEW_BTN = "Новый профиль", PROFILE_FOR_NEW = "Профиль для новых персонажей", PROFILE_CLICK_TIP = "Выберите стрелками, затем нажмите, чтобы применить.", PROFILE_COPY_CONFIRM = "Скопировать настройки «%s» в этот профиль?", PROFILE_DEL_CONFIRM = "Удалить профиль «%s»?\nПерсонажи с ним вернутся к профилю «Основной».", LOCK = "Закрепить окна", LOCK_TIP = "Запрещает перемещать и менять размер колеса, облачка и книг.", ATTACH_NPC = "Колесо и облачко держатся у NPC", READ_MARKS = "Показывать, прочитано ли", READ_MARKS_TIP = "В подсказке и в очереди Spoken.", BOOK_TIP_CURSOR = "Подсказка у курсора", BOOK_TIP_CURSOR_TIP = "Вместо угла экрана.", BOOK_AUTOSCROLL = "Следовать за голосом Spoken", BOOK_AUTOSCROLL_TIP = "Текст прокручивается и страницы листаются вместе с голосом.", BOOK_TURN_FX = "Анимация и звук страниц", BOOK_VOICE_TURN = "Голос следует за моими страницами", BOOK_STOP_CLOSE = "Останавливать голос при закрытии книги", PLATE_STYLE = "Гравированные таблички", FONT_SIZE = "Размер текста", HIDE_UI = "Скрывать интерфейс в разговорах и при чтении", HIDE_UI_TIP = "Во время разговоров и чтения книг.", PAD_USE = "Использовать геймпад", QUEST_AUTO_W = "Автоширина обзора задания", QUEST_AUTO_W_TIP = "Снимите, чтобы задать её ручкой.", THEME_BUBBLES = "Облачко над NPC", THEME_BUBBLES_TIP = "Снимите для фиксированной рамки. Темы «Азерот», «Расписное» и «Шёпот» (и его цвета) всегда остаются облачками.", WHEEL_THEME = "Тема и для колеса", SPOKEN_THEME = "Тема и для плеера Spoken", SPOKEN_BUTTON = "Кнопка облачко / Spoken на колесе", SPOKEN_BUTTON_TIP = "Переключает между облачком и плеером Spoken.", KEY_TOGGLE = "Клавиша облачко / Spoken:", ZONE_ART = "Картинки мест (Spoken)", ZONE_ART_TIP = "В маленьком окне Spoken.", ZONE_ART_PAPER = "Край расписной бумаги", PROFILE_FACTORY_NOTE = "Профиль «По умолчанию» не сохраняет изменений." },
    koKR = { FRAMED_FOLLOW = "테두리 창이 NPC에 붙어 다님", SIDE_AUTO = "자동", HIDE_NAMES = "대화 중 이름 숨기기", FLIGHT_SORT_DIST = "거리", FLIGHT_SORT_COST = "가격", FLIGHT_SORT_NAME = "이름", FLIGHT_SORT_TIP = "비행 경로를 거리, 가격 또는 이름순으로 정렬", WHEEL_SHADE = "대화 휠 뒤 어두운 배경", SELL_COIN = "상인에게 가장 값어치 있는 보상에 동전 표시", SELL_COIN_TIP = "|TInterface\\MoneyFrame\\UI-GoldIcon:0|t 상인에게 가장 비싸게 팔립니다 (꼭 나에게 가장 좋은 아이템은 아닙니다).", DEFAULTS_ALL_BTN = "모두 기본값", PAGE_RESET_CONFIRM = "「%s」 페이지의 설정을 기본값으로 되돌릴까요?", DEFAULTS_BTN = "기본값", PROFILE_COPY_FROM = "설정 복사해 올 프로필", PROFILE_DEL_ROW = "프로필 삭제", PROFILE_NEW_BTN = "새 프로필", PROFILE_FOR_NEW = "새 캐릭터용 프로필", PROFILE_CLICK_TIP = "화살표로 고른 뒤 클릭해 적용하세요.", PROFILE_COPY_CONFIRM = "「%s」의 설정을 이 프로필로 복사할까요?", PROFILE_DEL_CONFIRM = "「%s」 프로필을 삭제할까요?\n이 프로필을 쓰던 캐릭터는 기본 프로필로 돌아갑니다.", LOCK = "창 잠금", LOCK_TIP = "휠, 말풍선, 책을 옮기거나 크기를 바꿀 수 없게 합니다.", ATTACH_NPC = "휠과 말풍선이 NPC에 붙어 다님", READ_MARKS = "읽음 여부 표시", READ_MARKS_TIP = "툴팁과 Spoken 대기열에 표시합니다.", BOOK_TIP_CURSOR = "마우스 옆 툴팁", BOOK_TIP_CURSOR_TIP = "화면 모서리 대신 표시합니다.", BOOK_AUTOSCROLL = "Spoken 목소리 따라가기", BOOK_AUTOSCROLL_TIP = "목소리에 맞춰 글이 스크롤되고 페이지가 넘어갑니다.", BOOK_TURN_FX = "페이지 애니메이션과 소리", BOOK_VOICE_TURN = "목소리가 내 페이지를 따라감", BOOK_STOP_CLOSE = "책을 닫으면 목소리 멈추기", PLATE_STYLE = "새겨진 명판", FONT_SIZE = "글자 크기", HIDE_UI = "대화와 읽기 중 UI 숨기기", HIDE_UI_TIP = "대화와 책을 읽는 동안.", PAD_USE = "게임패드 사용", QUEST_AUTO_W = "퀘스트 미리보기 너비 자동", QUEST_AUTO_W_TIP = "해제하면 손잡이로 조절합니다.", THEME_BUBBLES = "NPC 위 말풍선", THEME_BUBBLES_TIP = "해제하면 고정 창으로 표시합니다. 아제로스, 채색, 속삭임(및 그 색상) 테마는 항상 말풍선입니다.", WHEEL_THEME = "휠에도 테마 적용", SPOKEN_THEME = "Spoken 플레이어에도 테마 적용", SPOKEN_BUTTON = "휠에 말풍선 / Spoken 버튼", SPOKEN_BUTTON_TIP = "말풍선과 Spoken 플레이어를 전환합니다.", KEY_TOGGLE = "말풍선 / Spoken 키:", ZONE_ART = "장소 그림 (Spoken)", ZONE_ART_TIP = "Spoken의 작은 창에 표시합니다.", ZONE_ART_PAPER = "그림 종이 테두리", PROFILE_FACTORY_NOTE = "기본값 프로필은 변경 사항을 저장하지 않습니다." },
    zhCN = { FRAMED_FOLLOW = "框体跟随 NPC", SIDE_AUTO = "自动", HIDE_NAMES = "对话时隐藏名字", FLIGHT_SORT_DIST = "距离", FLIGHT_SORT_COST = "价格", FLIGHT_SORT_NAME = "名称", FLIGHT_SORT_TIP = "按距离、价格或名称排序航线", WHEEL_SHADE = "对话轮盘后的深色背景", SELL_COIN = "在商人处最值钱的奖励旁显示金币", SELL_COIN_TIP = "|TInterface\\MoneyFrame\\UI-GoldIcon:0|t 卖给商人最值钱（不一定是最适合你的物品）。", DEFAULTS_ALL_BTN = "全部恢复默认", PAGE_RESET_CONFIRM = "将「%s」页面的选项恢复为默认？", DEFAULTS_BTN = "默认", PROFILE_COPY_FROM = "复制设置自", PROFILE_DEL_ROW = "删除配置文件", PROFILE_NEW_BTN = "新建配置文件", PROFILE_FOR_NEW = "新角色的配置文件", PROFILE_CLICK_TIP = "用箭头选择，然后点击应用。", PROFILE_COPY_CONFIRM = "将「%s」的选项复制到此配置文件？", PROFILE_DEL_CONFIRM = "删除配置文件「%s」？\n使用它的角色将恢复为主配置。", LOCK = "锁定窗口", LOCK_TIP = "防止移动和调整选项轮、气泡和书本的大小。", ATTACH_NPC = "选项轮和气泡跟随 NPC", READ_MARKS = "显示是否已读", READ_MARKS_TIP = "在鼠标提示和 Spoken 队列中显示。", BOOK_TIP_CURSOR = "鼠标旁显示提示", BOOK_TIP_CURSOR_TIP = "而非屏幕角落。", BOOK_AUTOSCROLL = "跟随 Spoken 的声音", BOOK_AUTOSCROLL_TIP = "文字随声音滚动、翻页。", BOOK_TURN_FX = "翻页动画与音效", BOOK_VOICE_TURN = "声音跟随我翻的页", BOOK_STOP_CLOSE = "关闭书本时停止朗读", PLATE_STYLE = "刻字铭牌", FONT_SIZE = "文字大小", HIDE_UI = "对话和阅读时隐藏界面", HIDE_UI_TIP = "在对话和阅读书籍时。", PAD_USE = "使用手柄", QUEST_AUTO_W = "任务预览宽度自动", QUEST_AUTO_W_TIP = "取消勾选可用拖柄调整。", THEME_BUBBLES = "NPC 头顶气泡", THEME_BUBBLES_TIP = "取消勾选则为固定框。艾泽拉斯、彩饰和低语（及其配色）主题始终为气泡。", WHEEL_THEME = "选项轮也用此主题", SPOKEN_THEME = "Spoken 播放器也用此主题", SPOKEN_BUTTON = "选项轮上的气泡 / Spoken 按钮", SPOKEN_BUTTON_TIP = "在气泡与 Spoken 播放器之间切换。", KEY_TOGGLE = "气泡 / Spoken 切换键：", ZONE_ART = "地点插图（Spoken）", ZONE_ART_TIP = "显示在 Spoken 的小窗口中。", ZONE_ART_PAPER = "彩绘纸边", PROFILE_FACTORY_NOTE = "默认配置不保存任何更改。" },
    zhTW = { FRAMED_FOLLOW = "框體跟隨 NPC", SIDE_AUTO = "自動", HIDE_NAMES = "對話時隱藏名字", FLIGHT_SORT_DIST = "距離", FLIGHT_SORT_COST = "價格", FLIGHT_SORT_NAME = "名稱", FLIGHT_SORT_TIP = "依距離、價格或名稱排序航線", WHEEL_SHADE = "對話輪盤後的深色背景", SELL_COIN = "在商人處最值錢的獎勵旁顯示金幣", SELL_COIN_TIP = "|TInterface\\MoneyFrame\\UI-GoldIcon:0|t 賣給商人最值錢（不一定是最適合你的物品）。", DEFAULTS_ALL_BTN = "全部恢復預設", PAGE_RESET_CONFIRM = "將「%s」頁面的選項恢復為預設？", DEFAULTS_BTN = "預設", PROFILE_COPY_FROM = "複製設定自", PROFILE_DEL_ROW = "刪除設定檔", PROFILE_NEW_BTN = "新增設定檔", PROFILE_FOR_NEW = "新角色的設定檔", PROFILE_CLICK_TIP = "用箭頭選擇，然後點擊套用。", PROFILE_COPY_CONFIRM = "將「%s」的選項複製到此設定檔？", PROFILE_DEL_CONFIRM = "刪除設定檔「%s」？\n使用它的角色將回到主設定檔。", LOCK = "鎖定視窗", LOCK_TIP = "防止移動和調整選項輪、氣泡和書本的大小。", ATTACH_NPC = "選項輪和氣泡跟隨 NPC", READ_MARKS = "顯示是否已讀", READ_MARKS_TIP = "在滑鼠提示與 Spoken 佇列中顯示。", BOOK_TIP_CURSOR = "滑鼠旁顯示提示", BOOK_TIP_CURSOR_TIP = "而非螢幕角落。", BOOK_AUTOSCROLL = "跟隨 Spoken 的聲音", BOOK_AUTOSCROLL_TIP = "文字隨聲音捲動、翻頁。", BOOK_TURN_FX = "翻頁動畫與音效", BOOK_VOICE_TURN = "聲音跟隨我翻的頁", BOOK_STOP_CLOSE = "關閉書本時停止朗讀", PLATE_STYLE = "刻字銘牌", FONT_SIZE = "文字大小", HIDE_UI = "對話與閱讀時隱藏介面", HIDE_UI_TIP = "在對話與閱讀書籍時。", PAD_USE = "使用手把", QUEST_AUTO_W = "任務預覽寬度自動", QUEST_AUTO_W_TIP = "取消勾選可用拖柄調整。", THEME_BUBBLES = "NPC 頭頂氣泡", THEME_BUBBLES_TIP = "取消勾選則為固定框。艾澤拉斯、彩飾和低語（及其配色）主題始終為對話泡泡。", WHEEL_THEME = "選項輪也用此主題", SPOKEN_THEME = "Spoken 播放器也用此主題", SPOKEN_BUTTON = "選項輪上的氣泡 / Spoken 按鈕", SPOKEN_BUTTON_TIP = "在氣泡與 Spoken 播放器之間切換。", KEY_TOGGLE = "氣泡 / Spoken 切換鍵：", ZONE_ART = "地點插圖（Spoken）", ZONE_ART_TIP = "顯示在 Spoken 的小視窗中。", ZONE_ART_PAPER = "彩繪紙邊", PROFILE_FACTORY_NOTE = "預設設定檔不保存任何變更。" },
}
SHORT.esMX = SHORT.esES
for loc, list in pairs(SHORT) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then for k, v in pairs(list) do dest[k] = v end end
end

-- Roue qui attend la fin du texte, camera de conversation (demandes de Tiradox, 01/12).
local CAM_TEXTS = {
    enUS = { WHEEL_WAIT = "Choices appear once the NPC has finished", WHEEL_WAIT_TIP = "The choices stay hidden while the bubble's text plays out. Click the bubble or use {KEY} to skip to the end.", CONV_CAM = "Conversation camera", CONV_CAM_TIP = "When you talk to an NPC, the camera moves to your saved view, then goes back where it was. Uses the game's camera views 2 to 5.", CONV_CAM_SET = "Set the conversation view", CAM_SETUP_TITLE = "Conversation camera", CAM_SETUP_HELP = "Place your camera as you like: hold a mouse button and drag to turn it, use the mouse wheel to zoom. Then save. The view follows your character's facing.", CAM_SHOULDER = "Left / right", CAM_SAVE = "Save this view", CAM_CANCEL = "Cancel", CAM_SAVED = "conversation view saved." },
    frFR = { WHEEL_WAIT = "Les choix apparaissent quand le PNJ a fini", WHEEL_WAIT_TIP = "Les choix restent cachés tant que le texte de la bulle défile. Cliquez sur la bulle ou utilisez {KEY} pour aller à la fin.", CONV_CAM = "Caméra de conversation", CONV_CAM_TIP = "Quand vous parlez à un PNJ, la caméra va à votre vue enregistrée, puis revient où elle était. Utilise les vues de caméra 2 à 5 du jeu.", CONV_CAM_SET = "Régler la vue de conversation", CAM_SETUP_TITLE = "Caméra de conversation", CAM_SETUP_HELP = "Placez votre caméra comme vous voulez : maintenez un bouton de la souris et glissez pour la tourner, la molette pour zoomer. Puis enregistrez. La vue suit la direction de votre personnage.", CAM_SHOULDER = "Gauche / droite", CAM_SAVE = "Enregistrer cette vue", CAM_CANCEL = "Annuler", CAM_SAVED = "vue de conversation enregistrée." },
    deDE = { WHEEL_WAIT = "Antworten erscheinen, wenn der NPC fertig ist", WHEEL_WAIT_TIP = "Die Antworten bleiben verborgen, solange der Text der Sprechblase läuft. Klicke auf die Sprechblase oder nutze {KEY}, um ans Ende zu springen.", CONV_CAM = "Gesprächskamera", CONV_CAM_TIP = "Wenn du mit einem NPC sprichst, fährt die Kamera zu deiner gespeicherten Ansicht und danach zurück. Nutzt die Kameraansichten 2 bis 5 des Spiels.", CONV_CAM_SET = "Gesprächsansicht einstellen", CAM_SETUP_TITLE = "Gesprächskamera", CAM_SETUP_HELP = "Stelle deine Kamera nach Wunsch ein: Maustaste halten und ziehen zum Drehen, Mausrad zum Zoomen. Dann speichern. Die Ansicht folgt der Blickrichtung deines Charakters.", CAM_SHOULDER = "Links / rechts", CAM_SAVE = "Diese Ansicht speichern", CAM_CANCEL = "Abbrechen", CAM_SAVED = "Gesprächsansicht gespeichert." },
    esES = { WHEEL_WAIT = "Las opciones aparecen cuando el PNJ termina", WHEEL_WAIT_TIP = "Las opciones quedan ocultas mientras se muestra el texto del bocadillo. Haz clic en el bocadillo o usa {KEY} para ir al final.", CONV_CAM = "Cámara de conversación", CONV_CAM_TIP = "Al hablar con un PNJ, la cámara va a tu vista guardada y luego vuelve a donde estaba. Usa las vistas de cámara 2 a 5 del juego.", CONV_CAM_SET = "Ajustar la vista de conversación", CAM_SETUP_TITLE = "Cámara de conversación", CAM_SETUP_HELP = "Coloca la cámara como quieras: mantén un botón del ratón y arrastra para girarla, la rueda para el zoom. Luego guarda. La vista sigue la orientación de tu personaje.", CAM_SHOULDER = "Izquierda / derecha", CAM_SAVE = "Guardar esta vista", CAM_CANCEL = "Cancelar", CAM_SAVED = "vista de conversación guardada." },
    itIT = { WHEEL_WAIT = "Le scelte compaiono quando il PNG ha finito", WHEEL_WAIT_TIP = "Le scelte restano nascoste mentre scorre il testo del fumetto. Clicca il fumetto o usa {KEY} per andare alla fine.", CONV_CAM = "Telecamera di conversazione", CONV_CAM_TIP = "Quando parli con un PNG, la telecamera va alla tua vista salvata, poi torna dov'era. Usa le viste da 2 a 5 del gioco.", CONV_CAM_SET = "Imposta la vista di conversazione", CAM_SETUP_TITLE = "Telecamera di conversazione", CAM_SETUP_HELP = "Posiziona la telecamera come vuoi: tieni premuto un tasto del mouse e trascina per ruotarla, la rotellina per lo zoom. Poi salva. La vista segue la direzione del personaggio.", CAM_SHOULDER = "Sinistra / destra", CAM_SAVE = "Salva questa vista", CAM_CANCEL = "Annulla", CAM_SAVED = "vista di conversazione salvata." },
    ptBR = { WHEEL_WAIT = "As escolhas aparecem quando o NPC termina", WHEEL_WAIT_TIP = "As escolhas ficam ocultas enquanto o texto do balão passa. Clique no balão ou use {KEY} para ir ao fim.", CONV_CAM = "Câmera de conversa", CONV_CAM_TIP = "Ao falar com um NPC, a câmera vai para a sua vista salva e depois volta para onde estava. Usa as vistas de câmera 2 a 5 do jogo.", CONV_CAM_SET = "Ajustar a vista de conversa", CAM_SETUP_TITLE = "Câmera de conversa", CAM_SETUP_HELP = "Posicione a câmera como quiser: segure um botão do mouse e arraste para girá-la, a roda para o zoom. Depois salve. A vista acompanha a direção do personagem.", CAM_SHOULDER = "Esquerda / direita", CAM_SAVE = "Salvar esta vista", CAM_CANCEL = "Cancelar", CAM_SAVED = "vista de conversa salva." },
    ruRU = { WHEEL_WAIT = "Варианты появляются, когда NPC договорил", WHEEL_WAIT_TIP = "Варианты скрыты, пока идёт текст облачка. Щёлкните по облачку или используйте {KEY}, чтобы перейти к концу.", CONV_CAM = "Камера разговора", CONV_CAM_TIP = "Во время разговора с NPC камера переходит к сохранённому виду, а потом возвращается. Использует виды камеры 2–5 игры.", CONV_CAM_SET = "Настроить вид разговора", CAM_SETUP_TITLE = "Камера разговора", CAM_SETUP_HELP = "Поставьте камеру как хотите: зажмите кнопку мыши и тяните, чтобы повернуть, колесо — приближение. Затем сохраните. Вид следует за направлением персонажа.", CAM_SHOULDER = "Влево / вправо", CAM_SAVE = "Сохранить этот вид", CAM_CANCEL = "Отмена", CAM_SAVED = "вид разговора сохранён." },
    koKR = { WHEEL_WAIT = "NPC가 말을 마치면 선택지 표시", WHEEL_WAIT_TIP = "말풍선 글이 나오는 동안 선택지를 숨깁니다. 말풍선을 클릭하거나 {KEY}을 쓰면 끝으로 넘어갑니다.", CONV_CAM = "대화 카메라", CONV_CAM_TIP = "NPC와 대화하면 카메라가 저장한 시점으로 갔다가 끝나면 돌아옵니다. 게임의 카메라 시점 2~5를 사용합니다.", CONV_CAM_SET = "대화 시점 설정", CAM_SETUP_TITLE = "대화 카메라", CAM_SETUP_HELP = "원하는 대로 카메라를 놓으세요: 마우스 버튼을 누른 채 끌어 돌리고, 휠로 확대합니다. 그런 다음 저장하세요. 시점은 캐릭터가 보는 방향을 따릅니다.", CAM_SHOULDER = "왼쪽 / 오른쪽", CAM_SAVE = "이 시점 저장", CAM_CANCEL = "취소", CAM_SAVED = "대화 시점을 저장했습니다." },
    zhCN = { WHEEL_WAIT = "NPC 说完后再显示选项", WHEEL_WAIT_TIP = "气泡文字播放时隐藏选项。点击气泡或使用{KEY}可直接到结尾。", CONV_CAM = "对话镜头", CONV_CAM_TIP = "与 NPC 对话时，镜头移到你保存的视角，结束后回到原处。使用游戏的第 2 至第 5 个镜头视角。", CONV_CAM_SET = "设置对话视角", CAM_SETUP_TITLE = "对话镜头", CAM_SETUP_HELP = "随意摆放镜头：按住鼠标键拖动旋转，滚轮缩放。然后保存。视角跟随角色朝向。", CAM_SHOULDER = "左 / 右", CAM_SAVE = "保存此视角", CAM_CANCEL = "取消", CAM_SAVED = "已保存对话视角。" },
    zhTW = { WHEEL_WAIT = "NPC 說完後再顯示選項", WHEEL_WAIT_TIP = "氣泡文字播放時隱藏選項。點擊氣泡或使用{KEY}可直接到結尾。", CONV_CAM = "對話鏡頭", CONV_CAM_TIP = "與 NPC 對話時，鏡頭移到你儲存的視角，結束後回到原處。使用遊戲的第 2 至第 5 個鏡頭視角。", CONV_CAM_SET = "設定對話視角", CAM_SETUP_TITLE = "對話鏡頭", CAM_SETUP_HELP = "隨意擺放鏡頭：按住滑鼠鍵拖曳旋轉，滾輪縮放。然後儲存。視角跟隨角色朝向。", CAM_SHOULDER = "左 / 右", CAM_SAVE = "儲存此視角", CAM_CANCEL = "取消", CAM_SAVED = "已儲存對話視角。" },
}
CAM_TEXTS.enUS.CAM_SETUP_HELP, CAM_TEXTS.enUS.CAM_SAVE, CAM_TEXTS.enUS.CAM_CANCEL, CAM_TEXTS.enUS.CAM_STATE, CAM_TEXTS.enUS.CAM_ON, CAM_TEXTS.enUS.CAM_OFF = "Hold a mouse button and drag: turn the camera.   Mouse wheel: zoom.\nArrows or %s: move the camera left, right, up, down.\nF: turn the camera towards the NPC.   R: reset the offsets.\nThe view follows your character's facing. Your character does not move meanwhile.", "Save this view (Enter)", "Cancel (Esc)", "Left / right: %+.1f   Up / down: %.2f   Turn towards the NPC: %s", "on", "off"
CAM_TEXTS.frFR.CAM_SETUP_HELP, CAM_TEXTS.frFR.CAM_SAVE, CAM_TEXTS.frFR.CAM_CANCEL, CAM_TEXTS.frFR.CAM_STATE, CAM_TEXTS.frFR.CAM_ON, CAM_TEXTS.frFR.CAM_OFF = "Clic maintenu et glisser : tourner la caméra.   Molette : zoom.\nFlèches ou %s : décaler la caméra à gauche, à droite, en haut, en bas.\nF : la caméra se tourne vers le PNJ.   R : décalages à zéro.\nLa vue suit la direction de votre personnage. Il ne bouge pas pendant le réglage.", "Enregistrer cette vue (Entrée)", "Annuler (Échap)", "Gauche / droite : %+.1f   Haut / bas : %.2f   Tournée vers le PNJ : %s", "oui", "non"
CAM_TEXTS.deDE.CAM_SETUP_HELP, CAM_TEXTS.deDE.CAM_SAVE, CAM_TEXTS.deDE.CAM_CANCEL, CAM_TEXTS.deDE.CAM_STATE, CAM_TEXTS.deDE.CAM_ON, CAM_TEXTS.deDE.CAM_OFF = "Maustaste halten und ziehen: Kamera drehen.   Mausrad: Zoom.\nPfeiltasten oder %s: Kamera nach links, rechts, oben, unten verschieben.\nF: Kamera dreht sich zum NPC.   R: Verschiebung zurücksetzen.\nDie Ansicht folgt der Blickrichtung deines Charakters. Er bewegt sich währenddessen nicht.", "Ansicht speichern (Eingabe)", "Abbrechen (Esc)", "Links / rechts: %+.1f   Oben / unten: %.2f   Zum NPC gedreht: %s", "ja", "nein"
CAM_TEXTS.esES.CAM_SETUP_HELP, CAM_TEXTS.esES.CAM_SAVE, CAM_TEXTS.esES.CAM_CANCEL, CAM_TEXTS.esES.CAM_STATE, CAM_TEXTS.esES.CAM_ON, CAM_TEXTS.esES.CAM_OFF = "Mantén un botón del ratón y arrastra: girar la cámara.   Rueda: zoom.\nFlechas o %s: mover la cámara a la izquierda, derecha, arriba, abajo.\nF: la cámara se gira hacia el PNJ.   R: quitar los desplazamientos.\nLa vista sigue la orientación de tu personaje. No se mueve durante el ajuste.", "Guardar esta vista (Intro)", "Cancelar (Esc)", "Izquierda / derecha: %+.1f   Arriba / abajo: %.2f   Hacia el PNJ: %s", "sí", "no"
CAM_TEXTS.itIT.CAM_SETUP_HELP, CAM_TEXTS.itIT.CAM_SAVE, CAM_TEXTS.itIT.CAM_CANCEL, CAM_TEXTS.itIT.CAM_STATE, CAM_TEXTS.itIT.CAM_ON, CAM_TEXTS.itIT.CAM_OFF = "Tieni premuto un tasto del mouse e trascina: ruota la telecamera.   Rotellina: zoom.\nFrecce o %s: sposta la telecamera a sinistra, destra, in alto, in basso.\nF: la telecamera si gira verso il PNG.   R: azzera gli spostamenti.\nLa vista segue la direzione del personaggio. Non si muove durante la regolazione.", "Salva questa vista (Invio)", "Annulla (Esc)", "Sinistra / destra: %+.1f   Su / giù: %.2f   Verso il PNG: %s", "sì", "no"
CAM_TEXTS.ptBR.CAM_SETUP_HELP, CAM_TEXTS.ptBR.CAM_SAVE, CAM_TEXTS.ptBR.CAM_CANCEL, CAM_TEXTS.ptBR.CAM_STATE, CAM_TEXTS.ptBR.CAM_ON, CAM_TEXTS.ptBR.CAM_OFF = "Segure um botão do mouse e arraste: girar a câmera.   Roda: zoom.\nSetas ou %s: mover a câmera para a esquerda, direita, cima, baixo.\nF: a câmera se vira para o NPC.   R: zerar os deslocamentos.\nA vista acompanha a direção do personagem. Ele não se move durante o ajuste.", "Salvar esta vista (Enter)", "Cancelar (Esc)", "Esquerda / direita: %+.1f   Cima / baixo: %.2f   Virada para o NPC: %s", "sim", "não"
CAM_TEXTS.ruRU.CAM_SETUP_HELP, CAM_TEXTS.ruRU.CAM_SAVE, CAM_TEXTS.ruRU.CAM_CANCEL, CAM_TEXTS.ruRU.CAM_STATE, CAM_TEXTS.ruRU.CAM_ON, CAM_TEXTS.ruRU.CAM_OFF = "Зажмите кнопку мыши и тяните: поворот камеры.   Колесо: приближение.\nСтрелки или %s: сдвиг камеры влево, вправо, вверх, вниз.\nF: камера поворачивается к NPC.   R: сбросить сдвиг.\nВид следует за направлением персонажа. Во время настройки он не двигается.", "Сохранить вид (Enter)", "Отмена (Esc)", "Влево / вправо: %+.1f   Вверх / вниз: %.2f   К NPC: %s", "да", "нет"
CAM_TEXTS.koKR.CAM_SETUP_HELP, CAM_TEXTS.koKR.CAM_SAVE, CAM_TEXTS.koKR.CAM_CANCEL, CAM_TEXTS.koKR.CAM_STATE, CAM_TEXTS.koKR.CAM_ON, CAM_TEXTS.koKR.CAM_OFF = "마우스 버튼을 누른 채 끌기: 카메라 회전.   휠: 확대/축소.\n방향키 또는 %s: 카메라를 왼쪽, 오른쪽, 위, 아래로 이동.\nF: 카메라가 NPC 쪽으로 돌아감.   R: 이동 초기화.\n시점은 캐릭터가 보는 방향을 따릅니다. 설정 중에는 캐릭터가 움직이지 않습니다.", "이 시점 저장 (Enter)", "취소 (Esc)", "왼쪽 / 오른쪽: %+.1f   위 / 아래: %.2f   NPC 쪽으로: %s", "켬", "끔"
CAM_TEXTS.zhCN.CAM_SETUP_HELP, CAM_TEXTS.zhCN.CAM_SAVE, CAM_TEXTS.zhCN.CAM_CANCEL, CAM_TEXTS.zhCN.CAM_STATE, CAM_TEXTS.zhCN.CAM_ON, CAM_TEXTS.zhCN.CAM_OFF = "按住鼠标键拖动：旋转镜头。   滚轮：缩放。\n方向键或 %s：将镜头向左、右、上、下移动。\nF：镜头转向 NPC。   R：偏移归零。\n视角跟随角色朝向。设置期间角色不会移动。", "保存此视角（回车）", "取消（Esc）", "左 / 右：%+.1f   上 / 下：%.2f   转向 NPC：%s", "开", "关"
CAM_TEXTS.zhTW.CAM_SETUP_HELP, CAM_TEXTS.zhTW.CAM_SAVE, CAM_TEXTS.zhTW.CAM_CANCEL, CAM_TEXTS.zhTW.CAM_STATE, CAM_TEXTS.zhTW.CAM_ON, CAM_TEXTS.zhTW.CAM_OFF = "按住滑鼠鍵拖曳：旋轉鏡頭。   滾輪：縮放。\n方向鍵或 %s：將鏡頭向左、右、上、下移動。\nF：鏡頭轉向 NPC。   R：偏移歸零。\n視角跟隨角色朝向。設定期間角色不會移動。", "儲存此視角（Enter）", "取消（Esc）", "左 / 右：%+.1f   上 / 下：%.2f   轉向 NPC：%s", "開", "關"
CAM_TEXTS.enUS.CAM_NOTE, CAM_TEXTS.enUS.CAM_MOUSE, CAM_TEXTS.enUS.CAM_KEYS, CAM_TEXTS.enUS.CAM_ARROWS, CAM_TEXTS.enUS.CAM_STATE = "Frame the conversation as you like. The view follows your character's facing.", "Mouse\nHold a button and drag: turn the camera\nWheel: closer / further", "Keyboard\n%s: move the camera left / right\n%s: raise / lower the frame\nF: face the NPC (during the conversation)\nR: reset everything", "arrows", "Side offset: %+.1f   ·   Faces the NPC: %s"
CAM_TEXTS.frFR.CAM_NOTE, CAM_TEXTS.frFR.CAM_MOUSE, CAM_TEXTS.frFR.CAM_KEYS, CAM_TEXTS.frFR.CAM_ARROWS, CAM_TEXTS.frFR.CAM_STATE = "Cadrez la conversation comme vous voulez. La vue suit la direction de votre personnage.", "Souris\nMaintenir un bouton et glisser : tourner la caméra\nMolette : rapprocher / éloigner", "Clavier\n%s : décaler la caméra à gauche / à droite\n%s : monter / descendre le cadre\nF : tournée vers le PNJ (pendant la conversation)\nR : tout remettre à zéro", "flèches", "Décalage : %+.1f   ·   Tournée vers le PNJ : %s"
CAM_TEXTS.deDE.CAM_NOTE, CAM_TEXTS.deDE.CAM_MOUSE, CAM_TEXTS.deDE.CAM_KEYS, CAM_TEXTS.deDE.CAM_ARROWS, CAM_TEXTS.deDE.CAM_STATE = "Rahme das Gespräch nach Wunsch ein. Die Ansicht folgt der Blickrichtung deines Charakters.", "Maus\nTaste halten und ziehen: Kamera drehen\nMausrad: näher / weiter", "Tastatur\n%s: Kamera nach links / rechts verschieben\n%s: Bildausschnitt heben / senken\nF: zum NPC gedreht (während des Gesprächs)\nR: alles zurücksetzen", "Pfeiltasten", "Verschiebung: %+.1f   ·   Zum NPC gedreht: %s"
CAM_TEXTS.esES.CAM_NOTE, CAM_TEXTS.esES.CAM_MOUSE, CAM_TEXTS.esES.CAM_KEYS, CAM_TEXTS.esES.CAM_ARROWS, CAM_TEXTS.esES.CAM_STATE = "Encuadra la conversación como quieras. La vista sigue la orientación de tu personaje.", "Ratón\nMantén un botón y arrastra: girar la cámara\nRueda: acercar / alejar", "Teclado\n%s: mover la cámara a izquierda / derecha\n%s: subir / bajar el encuadre\nF: hacia el PNJ (durante la conversación)\nR: restablecer todo", "flechas", "Desplazamiento: %+.1f   ·   Hacia el PNJ: %s"
CAM_TEXTS.itIT.CAM_NOTE, CAM_TEXTS.itIT.CAM_MOUSE, CAM_TEXTS.itIT.CAM_KEYS, CAM_TEXTS.itIT.CAM_ARROWS, CAM_TEXTS.itIT.CAM_STATE = "Inquadra la conversazione come vuoi. La vista segue la direzione del personaggio.", "Mouse\nTieni premuto un tasto e trascina: ruota la telecamera\nRotellina: avvicina / allontana", "Tastiera\n%s: sposta la telecamera a sinistra / destra\n%s: alza / abbassa l'inquadratura\nF: verso il PNG (durante la conversazione)\nR: azzera tutto", "frecce", "Spostamento: %+.1f   ·   Verso il PNG: %s"
CAM_TEXTS.ptBR.CAM_NOTE, CAM_TEXTS.ptBR.CAM_MOUSE, CAM_TEXTS.ptBR.CAM_KEYS, CAM_TEXTS.ptBR.CAM_ARROWS, CAM_TEXTS.ptBR.CAM_STATE = "Enquadre a conversa como quiser. A vista acompanha a direção do personagem.", "Mouse\nSegure um botão e arraste: girar a câmera\nRoda: aproximar / afastar", "Teclado\n%s: mover a câmera para a esquerda / direita\n%s: subir / descer o enquadramento\nF: virada para o NPC (durante a conversa)\nR: zerar tudo", "setas", "Deslocamento: %+.1f   ·   Virada para o NPC: %s"
CAM_TEXTS.ruRU.CAM_NOTE, CAM_TEXTS.ruRU.CAM_MOUSE, CAM_TEXTS.ruRU.CAM_KEYS, CAM_TEXTS.ruRU.CAM_ARROWS, CAM_TEXTS.ruRU.CAM_STATE = "Настройте кадр разговора как хотите. Вид следует за направлением персонажа.", "Мышь\nЗажать кнопку и тянуть: поворот камеры\nКолесо: ближе / дальше", "Клавиатура\n%s: сдвиг камеры влево / вправо\n%s: поднять / опустить кадр\nF: камера к NPC (во время разговора)\nR: сбросить всё", "стрелки", "Сдвиг: %+.1f   ·   К NPC: %s"
CAM_TEXTS.koKR.CAM_NOTE, CAM_TEXTS.koKR.CAM_MOUSE, CAM_TEXTS.koKR.CAM_KEYS, CAM_TEXTS.koKR.CAM_ARROWS, CAM_TEXTS.koKR.CAM_STATE = "대화 장면을 원하는 대로 잡으세요. 시점은 캐릭터가 보는 방향을 따릅니다.", "마우스\n버튼을 누른 채 끌기: 카메라 회전\n휠: 가까이 / 멀리", "키보드\n%s: 카메라를 왼쪽 / 오른쪽으로 이동\n%s: 화면 구도를 위 / 아래로\nF: NPC 쪽으로 (대화 중)\nR: 모두 초기화", "방향키", "이동: %+.1f   ·   NPC 쪽으로: %s"
CAM_TEXTS.zhCN.CAM_NOTE, CAM_TEXTS.zhCN.CAM_MOUSE, CAM_TEXTS.zhCN.CAM_KEYS, CAM_TEXTS.zhCN.CAM_ARROWS, CAM_TEXTS.zhCN.CAM_STATE = "随意构图对话画面。视角跟随角色朝向。", "鼠标\n按住按键拖动：旋转镜头\n滚轮：拉近 / 拉远", "键盘\n%s：镜头左右移动\n%s：画面上移 / 下移\nF：转向 NPC（对话时）\nR：全部重置", "方向键", "偏移：%+.1f   ·   转向 NPC：%s"
CAM_TEXTS.zhTW.CAM_NOTE, CAM_TEXTS.zhTW.CAM_MOUSE, CAM_TEXTS.zhTW.CAM_KEYS, CAM_TEXTS.zhTW.CAM_ARROWS, CAM_TEXTS.zhTW.CAM_STATE = "隨意構圖對話畫面。視角跟隨角色朝向。", "滑鼠\n按住按鍵拖曳：旋轉鏡頭\n滾輪：拉近 / 拉遠", "鍵盤\n%s：鏡頭左右移動\n%s：畫面上移 / 下移\nF：轉向 NPC（對話時）\nR：全部重置", "方向鍵", "偏移：%+.1f   ·   轉向 NPC：%s"
CAM_TEXTS.enUS.CAM_HINT = "Right-click an NPC to frame a real conversation (F only shows then)."
CAM_TEXTS.frFR.CAM_HINT = "Faites un clic droit sur un PNJ pour cadrer une vraie conversation (F ne se voit qu'alors)."
CAM_TEXTS.deDE.CAM_HINT = "Rechtsklicke einen NPC, um ein echtes Gespräch einzurahmen (F wirkt nur dann)."
CAM_TEXTS.esES.CAM_HINT = "Haz clic derecho en un PNJ para encuadrar una conversación real (F solo se ve entonces)."
CAM_TEXTS.itIT.CAM_HINT = "Clic destro su un PNG per inquadrare una vera conversazione (F si vede solo allora)."
CAM_TEXTS.ptBR.CAM_HINT = "Clique com o botão direito em um NPC para enquadrar uma conversa real (F só aparece então)."
CAM_TEXTS.ruRU.CAM_HINT = "Щёлкните правой кнопкой по NPC, чтобы настроить кадр настоящего разговора (F видна только тогда)."
CAM_TEXTS.koKR.CAM_HINT = "NPC를 오른쪽 클릭해 실제 대화 장면을 잡으세요 (F는 그때만 보입니다)."
CAM_TEXTS.zhCN.CAM_HINT = "右键点击一个 NPC，为真实对话构图（F 仅在对话时可见）。"
CAM_TEXTS.zhTW.CAM_HINT = "右鍵點擊一個 NPC，為真實對話構圖（F 僅在對話時可見）。"
CAM_TEXTS.enUS.CAM_FOV_KEYS, CAM_TEXTS.enUS.CAM_FOV_STATE = "Shift + wheel, Page Up / Page Down: narrower / wider view", "Field of view: %d°"
CAM_TEXTS.frFR.CAM_FOV_KEYS, CAM_TEXTS.frFR.CAM_FOV_STATE = "Maj + molette, Page préc. / Page suiv. : champ plus serré / plus large", "Champ de vision : %d°"
CAM_TEXTS.deDE.CAM_FOV_KEYS, CAM_TEXTS.deDE.CAM_FOV_STATE = "Umschalt + Mausrad, Bild auf / Bild ab: engeres / weiteres Bild", "Sichtfeld: %d°"
CAM_TEXTS.esES.CAM_FOV_KEYS, CAM_TEXTS.esES.CAM_FOV_STATE = "Mayús + rueda, Re Pág / Av Pág: plano más cerrado / más abierto", "Campo de visión: %d°"
CAM_TEXTS.itIT.CAM_FOV_KEYS, CAM_TEXTS.itIT.CAM_FOV_STATE = "Maiusc + rotellina, Pag su / Pag giù: inquadratura più stretta / più larga", "Campo visivo: %d°"
CAM_TEXTS.ptBR.CAM_FOV_KEYS, CAM_TEXTS.ptBR.CAM_FOV_STATE = "Shift + roda, Page Up / Page Down: enquadramento mais fechado / mais aberto", "Campo de visão: %d°"
CAM_TEXTS.ruRU.CAM_FOV_KEYS, CAM_TEXTS.ruRU.CAM_FOV_STATE = "Shift + колесо, Page Up / Page Down: уже / шире обзор", "Поле зрения: %d°"
CAM_TEXTS.koKR.CAM_FOV_KEYS, CAM_TEXTS.koKR.CAM_FOV_STATE = "Shift + 휠, Page Up / Page Down: 시야 좁게 / 넓게", "시야각: %d°"
CAM_TEXTS.zhCN.CAM_FOV_KEYS, CAM_TEXTS.zhCN.CAM_FOV_STATE = "Shift + 滚轮、Page Up / Page Down：视野更窄 / 更宽", "视野：%d°"
CAM_TEXTS.zhTW.CAM_FOV_KEYS, CAM_TEXTS.zhTW.CAM_FOV_STATE = "Shift + 滾輪、Page Up / Page Down：視野更窄 / 更寬", "視野：%d°"
CAM_TEXTS.enUS.CAM_FOCUS_BOX, CAM_TEXTS.enUS.CAM_STATE2, CAM_TEXTS.enUS.CAM_HINT = "Turn the camera towards the NPC during conversations (F)", "Side offset: %+.1f", "Right-click an NPC to frame a real conversation."
CAM_TEXTS.frFR.CAM_FOCUS_BOX, CAM_TEXTS.frFR.CAM_STATE2, CAM_TEXTS.frFR.CAM_HINT = "Tourner la caméra vers le PNJ pendant les conversations (F)", "Décalage : %+.1f", "Faites un clic droit sur un PNJ pour cadrer une vraie conversation."
CAM_TEXTS.deDE.CAM_FOCUS_BOX, CAM_TEXTS.deDE.CAM_STATE2, CAM_TEXTS.deDE.CAM_HINT = "Kamera im Gespräch zum NPC drehen (F)", "Verschiebung: %+.1f", "Rechtsklicke einen NPC, um ein echtes Gespräch einzurahmen."
CAM_TEXTS.esES.CAM_FOCUS_BOX, CAM_TEXTS.esES.CAM_STATE2, CAM_TEXTS.esES.CAM_HINT = "Girar la cámara hacia el PNJ en las conversaciones (F)", "Desplazamiento: %+.1f", "Haz clic derecho en un PNJ para encuadrar una conversación real."
CAM_TEXTS.itIT.CAM_FOCUS_BOX, CAM_TEXTS.itIT.CAM_STATE2, CAM_TEXTS.itIT.CAM_HINT = "Girare la telecamera verso il PNG nelle conversazioni (F)", "Spostamento: %+.1f", "Clic destro su un PNG per inquadrare una vera conversazione."
CAM_TEXTS.ptBR.CAM_FOCUS_BOX, CAM_TEXTS.ptBR.CAM_STATE2, CAM_TEXTS.ptBR.CAM_HINT = "Virar a câmera para o NPC nas conversas (F)", "Deslocamento: %+.1f", "Clique com o botão direito em um NPC para enquadrar uma conversa real."
CAM_TEXTS.ruRU.CAM_FOCUS_BOX, CAM_TEXTS.ruRU.CAM_STATE2, CAM_TEXTS.ruRU.CAM_HINT = "Поворачивать камеру к NPC в разговоре (F)", "Сдвиг: %+.1f", "Щёлкните правой кнопкой по NPC, чтобы настроить кадр настоящего разговора."
CAM_TEXTS.koKR.CAM_FOCUS_BOX, CAM_TEXTS.koKR.CAM_STATE2, CAM_TEXTS.koKR.CAM_HINT = "대화 중 카메라를 NPC 쪽으로 (F)", "이동: %+.1f", "NPC를 오른쪽 클릭해 실제 대화 장면을 잡으세요."
CAM_TEXTS.zhCN.CAM_FOCUS_BOX, CAM_TEXTS.zhCN.CAM_STATE2, CAM_TEXTS.zhCN.CAM_HINT = "对话时镜头转向 NPC（F）", "偏移：%+.1f", "右键点击一个 NPC，为真实对话构图。"
CAM_TEXTS.zhTW.CAM_FOCUS_BOX, CAM_TEXTS.zhTW.CAM_STATE2, CAM_TEXTS.zhTW.CAM_HINT = "對話時鏡頭轉向 NPC（F）", "偏移：%+.1f", "右鍵點擊一個 NPC，為真實對話構圖。"
CAM_TEXTS.enUS.CAM_HEIGHT = "Height"
CAM_TEXTS.frFR.CAM_HEIGHT = "Hauteur"
CAM_TEXTS.deDE.CAM_HEIGHT = "Höhe"
CAM_TEXTS.esES.CAM_HEIGHT = "Altura"
CAM_TEXTS.itIT.CAM_HEIGHT = "Altezza"
CAM_TEXTS.ptBR.CAM_HEIGHT = "Altura"
CAM_TEXTS.ruRU.CAM_HEIGHT = "Высота"
CAM_TEXTS.koKR.CAM_HEIGHT = "높이"
CAM_TEXTS.zhCN.CAM_HEIGHT = "高度"
CAM_TEXTS.zhTW.CAM_HEIGHT = "高度"
CAM_TEXTS.enUS.CAM_HEIGHT_STATE = "Height: %d%%"
CAM_TEXTS.frFR.CAM_HEIGHT_STATE = "Hauteur : %d %%"
CAM_TEXTS.deDE.CAM_HEIGHT_STATE = "Höhe: %d %%"
CAM_TEXTS.esES.CAM_HEIGHT_STATE = "Altura: %d %%"
CAM_TEXTS.itIT.CAM_HEIGHT_STATE = "Altezza: %d%%"
CAM_TEXTS.ptBR.CAM_HEIGHT_STATE = "Altura: %d%%"
CAM_TEXTS.ruRU.CAM_HEIGHT_STATE = "Высота: %d%%"
CAM_TEXTS.koKR.CAM_HEIGHT_STATE = "높이: %d%%"
CAM_TEXTS.zhCN.CAM_HEIGHT_STATE = "高度：%d%%"
CAM_TEXTS.zhTW.CAM_HEIGHT_STATE = "高度：%d%%"
CAM_TEXTS.enUS.CAM_AXES, CAM_TEXTS.enUS.CAM_DISTANCE, CAM_TEXTS.enUS.CAM_PAD = "Left / right  ·  Height", "Distance: %.1f", "Gamepad\nRight stick: turn the camera\n{LT} – {RT}: closer / further\n{LB} – {RB}: narrower / wider view"
CAM_TEXTS.frFR.CAM_AXES, CAM_TEXTS.frFR.CAM_DISTANCE, CAM_TEXTS.frFR.CAM_PAD = "Gauche / droite  ·  Hauteur", "Distance : %.1f", "Manette\nStick droit : tourner la caméra\n{LT} – {RT} : rapprocher / éloigner\n{LB} – {RB} : champ plus serré / plus large"
CAM_TEXTS.deDE.CAM_AXES, CAM_TEXTS.deDE.CAM_DISTANCE, CAM_TEXTS.deDE.CAM_PAD = "Links / rechts  ·  Höhe", "Abstand: %.1f", "Gamepad\nRechter Stick: Kamera drehen\n{LT} – {RT}: näher / weiter\n{LB} – {RB}: engeres / weiteres Bild"
CAM_TEXTS.esES.CAM_AXES, CAM_TEXTS.esES.CAM_DISTANCE, CAM_TEXTS.esES.CAM_PAD = "Izquierda / derecha  ·  Altura", "Distancia: %.1f", "Mando\nStick derecho: girar la cámara\n{LT} – {RT}: acercar / alejar\n{LB} – {RB}: plano más cerrado / más abierto"
CAM_TEXTS.itIT.CAM_AXES, CAM_TEXTS.itIT.CAM_DISTANCE, CAM_TEXTS.itIT.CAM_PAD = "Sinistra / destra  ·  Altezza", "Distanza: %.1f", "Controller\nLevetta destra: ruota la telecamera\n{LT} – {RT}: avvicina / allontana\n{LB} – {RB}: inquadratura più stretta / più larga"
CAM_TEXTS.ptBR.CAM_AXES, CAM_TEXTS.ptBR.CAM_DISTANCE, CAM_TEXTS.ptBR.CAM_PAD = "Esquerda / direita  ·  Altura", "Distância: %.1f", "Controle\nAnalógico direito: girar a câmera\n{LT} – {RT}: aproximar / afastar\n{LB} – {RB}: enquadramento mais fechado / mais aberto"
CAM_TEXTS.ruRU.CAM_AXES, CAM_TEXTS.ruRU.CAM_DISTANCE, CAM_TEXTS.ruRU.CAM_PAD = "Влево / вправо  ·  Высота", "Расстояние: %.1f", "Геймпад\nПравый стик: поворот камеры\n{LT} – {RT}: ближе / дальше\n{LB} – {RB}: уже / шире обзор"
CAM_TEXTS.koKR.CAM_AXES, CAM_TEXTS.koKR.CAM_DISTANCE, CAM_TEXTS.koKR.CAM_PAD = "왼쪽 / 오른쪽  ·  높이", "거리: %.1f", "게임패드\n오른쪽 스틱: 카메라 회전\n{LT} – {RT}: 가까이 / 멀리\n{LB} – {RB}: 시야 좁게 / 넓게"
CAM_TEXTS.zhCN.CAM_AXES, CAM_TEXTS.zhCN.CAM_DISTANCE, CAM_TEXTS.zhCN.CAM_PAD = "左 / 右  ·  高度", "距离：%.1f", "手柄\n右摇杆：旋转镜头\n{LT} – {RT}：拉近 / 拉远\n{LB} – {RB}：视野更窄 / 更宽"
CAM_TEXTS.zhTW.CAM_AXES, CAM_TEXTS.zhTW.CAM_DISTANCE, CAM_TEXTS.zhTW.CAM_PAD = "左 / 右  ·  高度", "距離：%.1f", "手把\n右搖桿：旋轉鏡頭\n{LT} – {RT}：拉近 / 拉遠\n{LB} – {RB}：視野更窄 / 更寬"
CAM_TEXTS.enUS.CAM_DEFAULT = "Default view (Backspace)"
CAM_TEXTS.frFR.CAM_DEFAULT = "Vue par défaut (Retour arrière)"
CAM_TEXTS.deDE.CAM_DEFAULT = "Standardansicht (Rücktaste)"
CAM_TEXTS.esES.CAM_DEFAULT = "Vista predeterminada (Retroceso)"
CAM_TEXTS.itIT.CAM_DEFAULT = "Vista predefinita (Backspace)"
CAM_TEXTS.ptBR.CAM_DEFAULT = "Vista padrão (Backspace)"
CAM_TEXTS.ruRU.CAM_DEFAULT = "Вид по умолчанию (Backspace)"
CAM_TEXTS.koKR.CAM_DEFAULT = "기본 시점 (백스페이스)"
CAM_TEXTS.zhCN.CAM_DEFAULT = "默认视角（退格键）"
CAM_TEXTS.zhTW.CAM_DEFAULT = "預設視角（退格鍵）"
CAM_TEXTS.enUS.CAM_VIEWS, CAM_TEXTS.enUS.CAM_SAVE_AS, CAM_TEXTS.enUS.CAM_NAME_PROMPT, CAM_TEXTS.enUS.CAM_MY_VIEW, CAM_TEXTS.enUS.CAM_DEFAULT_NAME, CAM_TEXTS.enUS.CAM_VIEW_BTN, CAM_TEXTS.enUS.CAM_VIEW_DEL, CAM_TEXTS.enUS.CAM_VIEW_DEL_CONFIRM = "Views", "Save as…", "Name of this view (Enter to save, Esc to cancel):", "My view", "Storytale", "View: %s", "Delete", "Delete the camera view \"%s\"?"
CAM_TEXTS.frFR.CAM_VIEWS, CAM_TEXTS.frFR.CAM_SAVE_AS, CAM_TEXTS.frFR.CAM_NAME_PROMPT, CAM_TEXTS.frFR.CAM_MY_VIEW, CAM_TEXTS.frFR.CAM_DEFAULT_NAME, CAM_TEXTS.frFR.CAM_VIEW_BTN, CAM_TEXTS.frFR.CAM_VIEW_DEL, CAM_TEXTS.frFR.CAM_VIEW_DEL_CONFIRM = "Vues", "Enregistrer sous…", "Nom de cette vue (Entrée pour enregistrer, Échap pour annuler) :", "Ma vue", "Storytale", "Vue : %s", "Supprimer", "Supprimer la vue de caméra « %s » ?"
CAM_TEXTS.deDE.CAM_VIEWS, CAM_TEXTS.deDE.CAM_SAVE_AS, CAM_TEXTS.deDE.CAM_NAME_PROMPT, CAM_TEXTS.deDE.CAM_MY_VIEW, CAM_TEXTS.deDE.CAM_DEFAULT_NAME, CAM_TEXTS.deDE.CAM_VIEW_BTN, CAM_TEXTS.deDE.CAM_VIEW_DEL, CAM_TEXTS.deDE.CAM_VIEW_DEL_CONFIRM = "Ansichten", "Speichern unter…", "Name dieser Ansicht (Eingabe zum Speichern, Esc zum Abbrechen):", "Meine Ansicht", "Storytale", "Ansicht: %s", "Löschen", "Die Kameraansicht „%s“ löschen?"
CAM_TEXTS.esES.CAM_VIEWS, CAM_TEXTS.esES.CAM_SAVE_AS, CAM_TEXTS.esES.CAM_NAME_PROMPT, CAM_TEXTS.esES.CAM_MY_VIEW, CAM_TEXTS.esES.CAM_DEFAULT_NAME, CAM_TEXTS.esES.CAM_VIEW_BTN, CAM_TEXTS.esES.CAM_VIEW_DEL, CAM_TEXTS.esES.CAM_VIEW_DEL_CONFIRM = "Vistas", "Guardar como…", "Nombre de esta vista (Intro para guardar, Esc para cancelar):", "Mi vista", "Storytale", "Vista: %s", "Borrar", "¿Borrar la vista de cámara «%s»?"
CAM_TEXTS.itIT.CAM_VIEWS, CAM_TEXTS.itIT.CAM_SAVE_AS, CAM_TEXTS.itIT.CAM_NAME_PROMPT, CAM_TEXTS.itIT.CAM_MY_VIEW, CAM_TEXTS.itIT.CAM_DEFAULT_NAME, CAM_TEXTS.itIT.CAM_VIEW_BTN, CAM_TEXTS.itIT.CAM_VIEW_DEL, CAM_TEXTS.itIT.CAM_VIEW_DEL_CONFIRM = "Viste", "Salva come…", "Nome di questa vista (Invio per salvare, Esc per annullare):", "La mia vista", "Storytale", "Vista: %s", "Elimina", "Eliminare la vista «%s»?"
CAM_TEXTS.ptBR.CAM_VIEWS, CAM_TEXTS.ptBR.CAM_SAVE_AS, CAM_TEXTS.ptBR.CAM_NAME_PROMPT, CAM_TEXTS.ptBR.CAM_MY_VIEW, CAM_TEXTS.ptBR.CAM_DEFAULT_NAME, CAM_TEXTS.ptBR.CAM_VIEW_BTN, CAM_TEXTS.ptBR.CAM_VIEW_DEL, CAM_TEXTS.ptBR.CAM_VIEW_DEL_CONFIRM = "Vistas", "Salvar como…", "Nome desta vista (Enter para salvar, Esc para cancelar):", "Minha vista", "Storytale", "Vista: %s", "Excluir", "Excluir a vista de câmera «%s»?"
CAM_TEXTS.ruRU.CAM_VIEWS, CAM_TEXTS.ruRU.CAM_SAVE_AS, CAM_TEXTS.ruRU.CAM_NAME_PROMPT, CAM_TEXTS.ruRU.CAM_MY_VIEW, CAM_TEXTS.ruRU.CAM_DEFAULT_NAME, CAM_TEXTS.ruRU.CAM_VIEW_BTN, CAM_TEXTS.ruRU.CAM_VIEW_DEL, CAM_TEXTS.ruRU.CAM_VIEW_DEL_CONFIRM = "Виды", "Сохранить как…", "Название вида (Enter — сохранить, Esc — отмена):", "Мой вид", "Storytale", "Вид: %s", "Удалить", "Удалить вид камеры «%s»?"
CAM_TEXTS.koKR.CAM_VIEWS, CAM_TEXTS.koKR.CAM_SAVE_AS, CAM_TEXTS.koKR.CAM_NAME_PROMPT, CAM_TEXTS.koKR.CAM_MY_VIEW, CAM_TEXTS.koKR.CAM_DEFAULT_NAME, CAM_TEXTS.koKR.CAM_VIEW_BTN, CAM_TEXTS.koKR.CAM_VIEW_DEL, CAM_TEXTS.koKR.CAM_VIEW_DEL_CONFIRM = "시점", "다른 이름으로 저장…", "이 시점의 이름 (Enter 저장, Esc 취소):", "내 시점", "Storytale", "시점: %s", "삭제", "카메라 시점 「%s」을(를) 삭제할까요?"
CAM_TEXTS.zhCN.CAM_VIEWS, CAM_TEXTS.zhCN.CAM_SAVE_AS, CAM_TEXTS.zhCN.CAM_NAME_PROMPT, CAM_TEXTS.zhCN.CAM_MY_VIEW, CAM_TEXTS.zhCN.CAM_DEFAULT_NAME, CAM_TEXTS.zhCN.CAM_VIEW_BTN, CAM_TEXTS.zhCN.CAM_VIEW_DEL, CAM_TEXTS.zhCN.CAM_VIEW_DEL_CONFIRM = "视角", "另存为…", "视角名称（回车保存，Esc 取消）：", "我的视角", "Storytale", "视角：%s", "删除", "删除镜头视角「%s」？"
CAM_TEXTS.zhTW.CAM_VIEWS, CAM_TEXTS.zhTW.CAM_SAVE_AS, CAM_TEXTS.zhTW.CAM_NAME_PROMPT, CAM_TEXTS.zhTW.CAM_MY_VIEW, CAM_TEXTS.zhTW.CAM_DEFAULT_NAME, CAM_TEXTS.zhTW.CAM_VIEW_BTN, CAM_TEXTS.zhTW.CAM_VIEW_DEL, CAM_TEXTS.zhTW.CAM_VIEW_DEL_CONFIRM = "視角", "另存為…", "視角名稱（Enter 儲存，Esc 取消）：", "我的視角", "Storytale", "視角：%s", "刪除", "刪除鏡頭視角「%s」？"
CAM_TEXTS.enUS.CAM_VIEWS_FULL, CAM_TEXTS.enUS.CAM_NO_VIEW, CAM_TEXTS.enUS.CAM_SLOTS_NOTE = "3 views at most: delete one in the options, or load one and save over it.", "none", "Each view takes one of the game's saved views (2, 3, 5): its own \"Save View\" keys and other camera addons use them too."
CAM_TEXTS.enUS.CAM_SLOT, CAM_TEXTS.enUS.CAM_SLOT_FREE = "game view %d", "free"
CAM_TEXTS.frFR.CAM_VIEWS_FULL, CAM_TEXTS.frFR.CAM_NO_VIEW, CAM_TEXTS.frFR.CAM_SLOTS_NOTE = "3 vues au maximum : supprimez-en une dans les options, ou chargez-en une et enregistrez par-dessus.", "aucune", "Chaque vue occupe une vue enregistrée du jeu (2, 3, 5) : ses raccourcis « Enregistrer la vue » et d'autres addons de caméra s'en servent aussi."
CAM_TEXTS.frFR.CAM_SLOT, CAM_TEXTS.frFR.CAM_SLOT_FREE = "vue du jeu %d", "libre"
CAM_TEXTS.deDE.CAM_VIEWS_FULL, CAM_TEXTS.deDE.CAM_NO_VIEW, CAM_TEXTS.deDE.CAM_SLOTS_NOTE = "Höchstens 3 Ansichten: Lösche eine in den Optionen oder lade eine und speichere darüber.", "keine", "Jede Ansicht belegt eine gespeicherte Ansicht des Spiels (2, 3, 5): auch dessen Tasten „Ansicht speichern“ und andere Kamera-Addons nutzen sie."
CAM_TEXTS.deDE.CAM_SLOT, CAM_TEXTS.deDE.CAM_SLOT_FREE = "Spielansicht %d", "frei"
CAM_TEXTS.esES.CAM_VIEWS_FULL, CAM_TEXTS.esES.CAM_NO_VIEW, CAM_TEXTS.esES.CAM_SLOTS_NOTE = "3 vistas como máximo: borra una en las opciones, o carga una y guarda encima.", "ninguna", "Cada vista ocupa una vista guardada del juego (2, 3, 5): sus atajos «Guardar vista» y otros addons de cámara también las usan."
CAM_TEXTS.esES.CAM_SLOT, CAM_TEXTS.esES.CAM_SLOT_FREE = "vista del juego %d", "libre"
CAM_TEXTS.itIT.CAM_VIEWS_FULL, CAM_TEXTS.itIT.CAM_NO_VIEW, CAM_TEXTS.itIT.CAM_SLOTS_NOTE = "Al massimo 3 visuali: eliminane una nelle opzioni, oppure caricane una e salva sopra.", "nessuna", "Ogni visuale occupa una visuale salvata del gioco (2, 3, 5): anche i suoi tasti \"Salva visuale\" e altri addon per la telecamera le usano."
CAM_TEXTS.itIT.CAM_SLOT, CAM_TEXTS.itIT.CAM_SLOT_FREE = "visuale del gioco %d", "libera"
CAM_TEXTS.ptBR.CAM_VIEWS_FULL, CAM_TEXTS.ptBR.CAM_NO_VIEW, CAM_TEXTS.ptBR.CAM_SLOTS_NOTE = "No máximo 3 visões: exclua uma nas opções, ou carregue uma e salve por cima.", "nenhuma", "Cada visão ocupa uma visão salva do jogo (2, 3, 5): os atalhos \"Salvar visão\" e outros addons de câmera também as usam."
CAM_TEXTS.ptBR.CAM_SLOT, CAM_TEXTS.ptBR.CAM_SLOT_FREE = "visão do jogo %d", "livre"
CAM_TEXTS.ruRU.CAM_VIEWS_FULL, CAM_TEXTS.ruRU.CAM_NO_VIEW, CAM_TEXTS.ruRU.CAM_SLOTS_NOTE = "Не больше 3 видов: удалите один в настройках или загрузите вид и сохраните поверх.", "нет", "Каждый вид занимает сохранённый вид игры (2, 3, 5): их используют и её клавиши «Сохранить вид», и другие аддоны камеры."
CAM_TEXTS.ruRU.CAM_SLOT, CAM_TEXTS.ruRU.CAM_SLOT_FREE = "вид игры %d", "свободно"
CAM_TEXTS.koKR.CAM_VIEWS_FULL, CAM_TEXTS.koKR.CAM_NO_VIEW, CAM_TEXTS.koKR.CAM_SLOTS_NOTE = "시점은 최대 3개입니다. 설정에서 하나를 삭제하거나, 하나를 불러와 덮어써 저장하세요.", "없음", "각 시점은 게임의 저장 시점(2, 3, 5) 하나를 차지합니다. 게임의 \"시점 저장\" 단축키와 다른 카메라 애드온도 이를 사용합니다."
CAM_TEXTS.koKR.CAM_SLOT, CAM_TEXTS.koKR.CAM_SLOT_FREE = "게임 시점 %d", "비어 있음"
CAM_TEXTS.zhCN.CAM_VIEWS_FULL, CAM_TEXTS.zhCN.CAM_NO_VIEW, CAM_TEXTS.zhCN.CAM_SLOTS_NOTE = "最多 3 个视角：请在选项中删除一个，或载入一个并覆盖保存。", "无", "每个视角占用游戏的一个保存视角（2、3、5）：游戏的“保存视角”按键和其他镜头插件也会使用它们。"
CAM_TEXTS.zhCN.CAM_SLOT, CAM_TEXTS.zhCN.CAM_SLOT_FREE = "游戏视角 %d", "空闲"
CAM_TEXTS.zhTW.CAM_VIEWS_FULL, CAM_TEXTS.zhTW.CAM_NO_VIEW, CAM_TEXTS.zhTW.CAM_SLOTS_NOTE = "最多 3 個視角：請在選項中刪除一個，或載入一個並覆蓋儲存。", "無", "每個視角佔用遊戲的一個儲存視角（2、3、5）：遊戲的「儲存視角」按鍵和其他鏡頭插件也會使用它們。"
CAM_TEXTS.zhTW.CAM_SLOT, CAM_TEXTS.zhTW.CAM_SLOT_FREE = "遊戲視角 %d", "空閒"
CAM_TEXTS.enUS.CAM_PAD_NEXT = ": next view"
CAM_TEXTS.frFR.CAM_PAD_NEXT = " : vue suivante"
CAM_TEXTS.deDE.CAM_PAD_NEXT = ": nächste Ansicht"
CAM_TEXTS.esES.CAM_PAD_NEXT = ": vista siguiente"
CAM_TEXTS.itIT.CAM_PAD_NEXT = ": visuale successiva"
CAM_TEXTS.ptBR.CAM_PAD_NEXT = ": próxima visão"
CAM_TEXTS.ruRU.CAM_PAD_NEXT = ": следующий вид"
CAM_TEXTS.koKR.CAM_PAD_NEXT = ": 다음 시점"
CAM_TEXTS.zhCN.CAM_PAD_NEXT = "：下一个视角"
CAM_TEXTS.zhTW.CAM_PAD_NEXT = "：下一個視角"
CAM_TEXTS.enUS.CAM_PAD_SAVEAS, CAM_TEXTS.enUS.CAM_AUTO_NAME = ": save as a new view", "View %d"
CAM_TEXTS.frFR.CAM_PAD_SAVEAS, CAM_TEXTS.frFR.CAM_AUTO_NAME = " : enregistrer comme nouvelle vue", "Vue %d"
CAM_TEXTS.deDE.CAM_PAD_SAVEAS, CAM_TEXTS.deDE.CAM_AUTO_NAME = ": als neue Ansicht speichern", "Ansicht %d"
CAM_TEXTS.esES.CAM_PAD_SAVEAS, CAM_TEXTS.esES.CAM_AUTO_NAME = ": guardar como nueva vista", "Vista %d"
CAM_TEXTS.itIT.CAM_PAD_SAVEAS, CAM_TEXTS.itIT.CAM_AUTO_NAME = ": salva come nuova visuale", "Visuale %d"
CAM_TEXTS.ptBR.CAM_PAD_SAVEAS, CAM_TEXTS.ptBR.CAM_AUTO_NAME = ": salvar como nova visão", "Visão %d"
CAM_TEXTS.ruRU.CAM_PAD_SAVEAS, CAM_TEXTS.ruRU.CAM_AUTO_NAME = ": сохранить как новый вид", "Вид %d"
CAM_TEXTS.koKR.CAM_PAD_SAVEAS, CAM_TEXTS.koKR.CAM_AUTO_NAME = ": 새 시점으로 저장", "시점 %d"
CAM_TEXTS.zhCN.CAM_PAD_SAVEAS, CAM_TEXTS.zhCN.CAM_AUTO_NAME = "：另存为新视角", "视角 %d"
CAM_TEXTS.zhTW.CAM_PAD_SAVEAS, CAM_TEXTS.zhTW.CAM_AUTO_NAME = "：另存為新視角", "視角 %d"
CAM_TEXTS.enUS.CAM_PAD_DEFAULT = ": default view"
CAM_TEXTS.frFR.CAM_PAD_DEFAULT = " : vue par défaut"
CAM_TEXTS.deDE.CAM_PAD_DEFAULT = ": Standardansicht"
CAM_TEXTS.esES.CAM_PAD_DEFAULT = ": vista predeterminada"
CAM_TEXTS.itIT.CAM_PAD_DEFAULT = ": visuale predefinita"
CAM_TEXTS.ptBR.CAM_PAD_DEFAULT = ": visão padrão"
CAM_TEXTS.ruRU.CAM_PAD_DEFAULT = ": вид по умолчанию"
CAM_TEXTS.koKR.CAM_PAD_DEFAULT = ": 기본 시점"
CAM_TEXTS.zhCN.CAM_PAD_DEFAULT = "：默认视角"
CAM_TEXTS.zhTW.CAM_PAD_DEFAULT = "：預設視角"
CAM_TEXTS.enUS.CAM_PAD_NOSIDE = "Gamepad mode is on: the game ignores left / right and height."
CAM_TEXTS.frFR.CAM_PAD_NOSIDE = "Mode manette actif : le jeu ignore gauche / droite et la hauteur."
CAM_TEXTS.deDE.CAM_PAD_NOSIDE = "Gamepad-Modus aktiv: Das Spiel ignoriert Links / Rechts und Höhe."
CAM_TEXTS.esES.CAM_PAD_NOSIDE = "Modo mando activo: el juego ignora izquierda / derecha y altura."
CAM_TEXTS.itIT.CAM_PAD_NOSIDE = "Modalità controller attiva: il gioco ignora sinistra / destra e altezza."
CAM_TEXTS.ptBR.CAM_PAD_NOSIDE = "Modo controle ativo: o jogo ignora esquerda / direita e altura."
CAM_TEXTS.ruRU.CAM_PAD_NOSIDE = "Режим геймпада включён: игра игнорирует влево / вправо и высоту."
CAM_TEXTS.koKR.CAM_PAD_NOSIDE = "게임패드 모드 사용 중: 게임이 좌우 이동과 높이를 무시합니다."
CAM_TEXTS.zhCN.CAM_PAD_NOSIDE = "手柄模式已开启：游戏会忽略左右偏移和高度。"
CAM_TEXTS.zhTW.CAM_PAD_NOSIDE = "手把模式已開啟：遊戲會忽略左右偏移和高度。"
CAM_TEXTS.enUS.CAM_DEFAULT_READY = "the Storytale view is ready for your conversations."
CAM_TEXTS.frFR.CAM_DEFAULT_READY = "la vue Storytale est prête pour vos conversations."
CAM_TEXTS.deDE.CAM_DEFAULT_READY = "Die Storytale-Ansicht ist für deine Gespräche bereit."
CAM_TEXTS.esES.CAM_DEFAULT_READY = "la vista Storytale está lista para tus conversaciones."
CAM_TEXTS.itIT.CAM_DEFAULT_READY = "la vista Storytale è pronta per le tue conversazioni."
CAM_TEXTS.ptBR.CAM_DEFAULT_READY = "a vista Storytale está pronta para as suas conversas."
CAM_TEXTS.ruRU.CAM_DEFAULT_READY = "вид Storytale готов для ваших разговоров."
CAM_TEXTS.koKR.CAM_DEFAULT_READY = "대화용 Storytale 시점이 준비되었습니다."
CAM_TEXTS.zhCN.CAM_DEFAULT_READY = "Storytale 对话视角已准备好。"
CAM_TEXTS.zhTW.CAM_DEFAULT_READY = "Storytale 對話視角已準備好。"
CAM_TEXTS.enUS.CAM_HINT_PAD = "Talk to an NPC to frame a real conversation."
CAM_TEXTS.frFR.CAM_HINT_PAD = "Parlez à un PNJ pour cadrer une vraie conversation."
CAM_TEXTS.deDE.CAM_HINT_PAD = "Sprich einen NPC an, um ein echtes Gespräch einzurahmen."
CAM_TEXTS.esES.CAM_HINT_PAD = "Habla con un PNJ para encuadrar una conversación real."
CAM_TEXTS.itIT.CAM_HINT_PAD = "Parla con un PNG per inquadrare una vera conversazione."
CAM_TEXTS.ptBR.CAM_HINT_PAD = "Fale com um NPC para enquadrar uma conversa real."
CAM_TEXTS.ruRU.CAM_HINT_PAD = "Поговорите с NPC, чтобы настроить кадр настоящего разговора."
CAM_TEXTS.koKR.CAM_HINT_PAD = "NPC에게 말을 걸어 실제 대화를 구도로 잡으세요."
CAM_TEXTS.zhCN.CAM_HINT_PAD = "与NPC对话，为真实对话取景。"
CAM_TEXTS.zhTW.CAM_HINT_PAD = "與NPC對話，為真實對話取景。"
CAM_TEXTS.esMX = CAM_TEXTS.esES
for loc, list in pairs(CAM_TEXTS) do
    local dest = (loc == "enUS") and enUS or T[loc]
    if dest then for k, v in pairs(list) do dest[k] = v end end
    -- (le nom du raccourci, tel que le jeu l'affiche dans cette langue)
    if dest and dest.WHEEL_WAIT_TIP then
        local key = dest.BUBBLE_NEXT_KEY or enUS.BUBBLE_NEXT_KEY or "Text: next"
        local q = ({ frFR = { "« ", " »" }, ruRU = { "«", "»" }, deDE = { "„", "“" }, zhCN = { "“", "”" }, zhTW = { "「", "」" } })[loc] or { "\"", "\"" }
        dest.WHEEL_WAIT_TIP = dest.WHEEL_WAIT_TIP:gsub("{KEY}", function() return q[1] .. key .. q[2] end)
    end
end

-- Options plus courtes, lisibles d'un coup d'oeil (revue de Nearyn, 16/12) : remplacent les
-- anciens intitules dans toutes les langues. Ordre : enUS, frFR, deDE, esES, itIT, ptBR, ruRU,
-- koKR, zhCN, zhTW.
local OPT_LANGS = { "enUS", "frFR", "deDE", "esES", "itIT", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }
local OPT_TEXTS = {
    CINE_CLASSIC = { "Cinematic: wheel by the NPC (old style)", "Cinématique : roue près du PNJ (ancien style)", "Kinomodus: Rad am NPC (alter Stil)", "Cinemática: rueda junto al PNJ (estilo antiguo)", "Cinematica: ruota vicino al PNG (stile classico)", "Cinemático: roda junto ao NPC (estilo antigo)", "Кинорежим: колесо у NPC (старый стиль)", "시네마틱: NPC 옆 휠 (이전 방식)", "电影模式：选项轮在NPC旁（旧样式）", "電影模式：選項輪在NPC旁（舊樣式）" },
    WHEEL_SHADE = { "Dark wheel background", "Fond sombre sous la roue", "Dunkler Radhintergrund", "Fondo oscuro de la rueda", "Sfondo scuro della ruota", "Fundo escuro da roda", "Тёмный фон колеса", "휠 어두운 배경", "选项轮深色背景", "選項輪深色背景" },
    CUSTOM_WORD_TIP = { "Word being spoken (Spoken). Right-click: automatic.", "Mot prononcé (Spoken). Clic droit : automatique.", "Gesprochenes Wort (Spoken). Rechtsklick: automatisch.", "Palabra pronunciada (Spoken). Clic derecho: automático.", "Parola pronunciata (Spoken). Clic destro: automatico.", "Palavra falada (Spoken). Clique direito: automático.", "Произносимое слово (Spoken). ПКМ: автоматически.", "읽는 단어 (Spoken). 우클릭: 자동.", "正在朗读的词（Spoken）。右键：自动。", "正在朗讀的詞（Spoken）。右鍵：自動。" },
    CUSTOM_FROM_THEME = { "Copy the selected theme's colors", "Copier les couleurs du thème choisi", "Farben des gewählten Themas kopieren", "Copiar colores del tema elegido", "Copia i colori del tema scelto", "Copiar cores do tema escolhido", "Копировать цвета выбранной темы", "선택한 테마 색상 복사", "复制所选主题的颜色", "複製所選主題的顏色" },
    BUBBLE_PROGRESS = { "Show text progress", "Afficher la progression", "Textfortschritt anzeigen", "Mostrar el progreso", "Mostra l'avanzamento", "Mostrar o progresso", "Показывать прогресс текста", "텍스트 진행 표시", "显示文本进度", "顯示文字進度" },
    WHEEL_WAIT = { "Choices after the NPC's line", "Choix après la réplique du PNJ", "Auswahl nach der NPC-Zeile", "Opciones tras la frase del PNJ", "Scelte dopo la battuta del PNG", "Escolhas após a fala do NPC", "Варианты после реплики NPC", "NPC 대사 후 선택지 표시", "NPC说完后显示选项", "NPC說完後顯示選項" },
    MANUAL_REREAD = { "Manual advance: voice rereads past pages", "Avance manuelle : la voix relit en arrière", "Manuell: Stimme liest frühere Seiten erneut", "Avance manual: la voz relee al volver", "Avanzamento manuale: la voce rilegge", "Avanço manual: a voz relê ao voltar", "Вручную: голос перечитывает назад", "수동 진행: 이전 페이지 다시 읽기", "手动翻页：返回时重新朗读", "手動翻頁：返回時重新朗讀" },
    HIDE_NAMES = { "Hide names while talking", "Cacher les noms en dialogue", "Namen im Gespräch ausblenden", "Ocultar nombres al hablar", "Nascondi i nomi nei dialoghi", "Ocultar nomes ao conversar", "Скрывать имена в диалоге", "대화 중 이름 숨기기", "对话时隐藏名字", "對話時隱藏名字" },
    MINIMAP_BTN = { "Minimap button", "Bouton de la mini-carte", "Minikarten-Knopf", "Botón del minimapa", "Pulsante della minimappa", "Botão do minimapa", "Кнопка у миникарты", "미니맵 버튼", "小地图按钮", "小地圖按鈕" },
    BOOK_ADDON_TIP = { "Parchment theme (Gilded Vellum with bubble themes).", "Thème parchemin (Vélin doré avec les thèmes bulle).", "Pergament-Thema (Goldenes Velin bei Blasen-Themen).", "Tema pergamino (Vitela dorada con temas de bocadillo).", "Tema pergamena (Velina dorata con i temi a fumetto).", "Tema pergaminho (Velino dourado com temas de balão).", "Тема пергамента (золочёный велен с темами облачков).", "양피지 테마 (말풍선 테마에서는 금박 양피지).", "羊皮纸主题（气泡主题时为烫金犊皮纸）。", "羊皮紙主題（氣泡主題時為燙金犢皮紙）。" },
    PLATE_AUTO_TIP = { "Same material as in the game. Pick one to use it everywhere.", "Même matière que dans le jeu. Choisissez-en une pour toutes les plaques.", "Material wie im Spiel. Wähle eines für alle Tafeln.", "Mismo material que en el juego. Elige uno para todas.", "Stesso materiale del gioco. Scegline uno per tutte.", "Mesmo material do jogo. Escolha um para todas.", "Материал как в игре. Выберите один для всех табличек.", "게임과 같은 재질. 하나를 고르면 모두에 적용.", "与游戏相同的材质。选一种用于所有铭牌。", "與遊戲相同的材質。選一種用於所有銘牌。" },
    LIB_SHARED = { "Library shared by all characters", "Bibliothèque commune aux personnages", "Bibliothek für alle Charaktere", "Biblioteca común a los personajes", "Biblioteca comune ai personaggi", "Biblioteca comum aos personagens", "Общая библиотека персонажей", "모든 캐릭터 공용 서재", "所有角色共用书库", "所有角色共用書庫" },
    LIB_UNLOCK = { "Show every book", "Afficher tous les livres", "Alle Bücher zeigen", "Mostrar todos los libros", "Mostra tutti i libri", "Mostrar todos os livros", "Показывать все книги", "모든 책 표시", "显示所有书", "顯示所有書" },
    ATTACH_TIP = { "Hold right-click to move them.", "Clic droit maintenu pour les déplacer.", "Rechtsklick halten zum Verschieben.", "Mantén clic derecho para moverlos.", "Tieni premuto il clic destro per spostarli.", "Segure o clique direito para movê-los.", "Удерживайте ПКМ, чтобы двигать.", "우클릭을 누른 채 이동.", "按住右键移动。", "按住右鍵移動。" },
    WHEEL_SIDE = { "Wheel side:", "Côté de la roue :", "Radseite:", "Lado de la rueda:", "Lato della ruota:", "Lado da roda:", "Сторона колеса:", "휠 위치:", "选项轮位置：", "選項輪位置：" },
    SIDE_RIGHT = { "Right", "Droite", "Rechts", "Derecha", "Destra", "Direita", "Справа", "오른쪽", "右侧", "右側" },
    SIDE_LEFT = { "Left", "Gauche", "Links", "Izquierda", "Sinistra", "Esquerda", "Слева", "왼쪽", "左侧", "左側" },
    QUEST_AUTO_W = { "Quest details: automatic width", "Détails de quête : largeur auto", "Questdetails: automatische Breite", "Detalles de misión: ancho auto", "Dettagli missione: larghezza auto", "Detalhes da missão: largura auto", "Детали задания: авто-ширина", "퀘스트 정보: 자동 너비", "任务详情：自动宽度", "任務詳情：自動寬度" },
    SELL_COIN = { "Coin on the most valuable reward", "Pièce sur la récompense la plus chère", "Münze auf der wertvollsten Belohnung", "Moneda en la recompensa más valiosa", "Moneta sulla ricompensa più preziosa", "Moeda na recompensa mais valiosa", "Монета на самой ценной награде", "가장 비싼 보상에 동전 표시", "最值钱的奖励显示金币", "最值錢的獎勵顯示金幣" },
    WHEEL_SCROLL = { "Mouse wheel: choices (hold click: zoom)", "Molette : choix (clic maintenu : zoom)", "Mausrad: Auswahl (Klick halten: Zoom)", "Rueda del ratón: opciones (clic mantenido: zoom)", "Rotella: scelte (clic tenuto: zoom)", "Roda do mouse: escolhas (clique segurado: zoom)", "Колёсико: варианты (с зажатой кнопкой: зум)", "마우스 휠: 선택지 (클릭 유지: 줌)", "滚轮：选项（按住点击：缩放）", "滾輪：選項（按住點擊：縮放）" },
    FLIGHT_KEYS = { "Flight map: numbers, list, search", "Carte des vols : numéros, liste, recherche", "Flugkarte: Nummern, Liste, Suche", "Mapa de vuelo: números, lista, búsqueda", "Mappa dei voli: numeri, elenco, ricerca", "Mapa de voo: números, lista, busca", "Карта полётов: номера, список, поиск", "비행 지도: 번호, 목록, 검색", "飞行地图：编号、列表、搜索", "飛行地圖：編號、列表、搜尋" },
    NUMBER_KEYS = { "Keys 1-9 pick a choice", "Touches 1 à 9 pour choisir", "Tasten 1-9 wählen", "Teclas 1-9 para elegir", "Tasti 1-9 per scegliere", "Teclas 1-9 para escolher", "Клавиши 1-9 для выбора", "1-9 키로 선택", "1-9键直接选择", "1-9鍵直接選擇" },
    NUMBER_VISIBLE = { "Numbers follow scrolling", "Numéros qui suivent le défilement", "Nummern folgen dem Scrollen", "Los números siguen el desplazamiento", "I numeri seguono lo scorrimento", "Números seguem a rolagem", "Номера следуют за прокруткой", "번호가 스크롤을 따라감", "编号随滚动显示", "編號隨捲動顯示" },
    KEY_SPOKEN_HINT = { "Bubble / Spoken key: see the Spoken tab.", "Touche bulle / Spoken : onglet Spoken.", "Blase / Spoken-Taste: Reiter Spoken.", "Tecla bocadillo / Spoken: pestaña Spoken.", "Tasto fumetto / Spoken: scheda Spoken.", "Tecla balão / Spoken: aba Spoken.", "Клавиша облачко / Spoken: вкладка Spoken.", "말풍선 / Spoken 키: Spoken 탭.", "气泡 / Spoken 键：见 Spoken 页。", "氣泡 / Spoken 鍵：見 Spoken 頁。" },
    PAD_HINTS = { "Button hints", "Aides des boutons", "Tastenhinweise", "Ayudas de botones", "Suggerimenti pulsanti", "Dicas de botões", "Подсказки кнопок", "버튼 안내", "按键提示", "按鍵提示" },
    PAD_HINTS_KEEP = { "Always show hints", "Toujours afficher les aides", "Hinweise immer zeigen", "Mostrar siempre las ayudas", "Mostra sempre i suggerimenti", "Sempre mostrar as dicas", "Всегда показывать подсказки", "안내 항상 표시", "始终显示提示", "始終顯示提示" },
    PAD_MANUAL_NEXT = { "Next text:", "Texte suivant :", "Nächster Text:", "Texto siguiente:", "Testo successivo:", "Próximo texto:", "Следующий текст:", "다음 텍스트:", "下一段：", "下一段：" },
    PAD_MANUAL_PREV = { "Previous text:", "Texte précédent :", "Vorheriger Text:", "Texto anterior:", "Testo precedente:", "Texto anterior:", "Предыдущий текст:", "이전 텍스트:", "上一段：", "上一段：" },
    SPOKEN_SMART_TIP = { "Greetings give way, quests are never cut, books wait. Uncheck to let Spoken decide.", "Les salutations cèdent, les quêtes ne sont jamais coupées, les livres attendent. Décochez pour laisser faire Spoken.", "Grüße weichen, Quests werden nie unterbrochen, Bücher warten. Abwählen, um Spoken entscheiden zu lassen.", "Los saludos ceden, las misiones nunca se cortan, los libros esperan. Desmarca para que decida Spoken.", "I saluti cedono, le missioni non vengono mai interrotte, i libri aspettano. Deseleziona per far decidere Spoken.", "Saudações cedem, missões nunca são cortadas, livros esperam. Desmarque para Spoken decidir.", "Приветствия уступают, задания не прерываются, книги ждут. Снимите, чтобы решал Spoken.", "인사는 양보, 퀘스트는 끊기지 않음, 책은 대기. 해제하면 Spoken이 결정.", "问候让位，任务不被打断，书籍等待。取消勾选则由 Spoken 决定。", "問候讓位，任務不被打斷，書籍等待。取消勾選則由 Spoken 決定。" },
    SPOKEN_SMART_HINT = { "Tip: to let NPCs finish, uncheck \"Stop When Window Closes\" in Spoken.", "Astuce : pour que les PNJ finissent, décochez « Stop When Window Closes » dans Spoken.", "Tipp: Damit NPCs ausreden, in Spoken „Stop When Window Closes“ abwählen.", "Consejo: para que los PNJ terminen, desmarca \"Stop When Window Closes\" en Spoken.", "Consiglio: per far finire i PNG, deseleziona \"Stop When Window Closes\" in Spoken.", "Dica: para os NPCs terminarem, desmarque \"Stop When Window Closes\" no Spoken.", "Совет: чтобы NPC договаривали, снимите «Stop When Window Closes» в Spoken.", "팁: NPC가 끝까지 말하게 하려면 Spoken에서 \"Stop When Window Closes\"를 해제하세요.", "提示：要让NPC说完，请在 Spoken 中取消“Stop When Window Closes”。", "提示：要讓NPC說完，請在 Spoken 中取消「Stop When Window Closes」。" },
    PROFILE_HINT = { "Each profile has its own theme. Books read, lines heard and saved themes are shared.", "Chaque profil a son thème. Livres lus, répliques entendues et thèmes enregistrés sont partagés.", "Jedes Profil hat sein Thema. Gelesene Bücher, gehörte Zeilen und gespeicherte Themen sind gemeinsam.", "Cada perfil tiene su tema. Libros leídos, frases oídas y temas guardados se comparten.", "Ogni profilo ha il suo tema. Libri letti, battute ascoltate e temi salvati sono condivisi.", "Cada perfil tem seu tema. Livros lidos, falas ouvidas e temas salvos são compartilhados.", "У каждого профиля своя тема. Прочитанные книги, услышанные реплики и сохранённые темы общие.", "프로필마다 테마가 따로 있습니다. 읽은 책, 들은 대사, 저장한 테마는 공유됩니다.", "每个配置有自己的主题。已读书籍、已听台词和保存的主题为共用。", "每個設定檔有自己的主題。已讀書籍、已聽台詞和儲存的主題為共用。" },
}
for key, list in pairs(OPT_TEXTS) do
    for i, loc in ipairs(OPT_LANGS) do
        local dest = (loc == "enUS") and enUS or T[loc]
        if dest and list[i] then dest[key] = list[i] end
    end
end
if T.esES and T.esMX and T.esMX ~= T.esES then
    for key, list in pairs(OPT_TEXTS) do T.esMX[key] = list[4] end
end

local own = T[LOCALE] or {}
DWE.L = setmetatable({}, { __index = function(_, k)
    return GAME[k] or own[k] or enUS[k]
end })
