# Changelog / Journal des versions

## 1.20.3

**English**

### Added
- Gamepad: in the quest items list, up/down browse the items and B / Circle goes back to the wheel.
- BlizzMove: with its "require a modifier key" option on, Storytale's windows also move only while Shift is held.

### Changed
- Flight map: Storytale's numbers, list and search are now off by default, and you get the game's own flight map. To bring them back, tick the flight list in the options.
- Flight list: every destination is there, 10 at a time. Scroll with the mouse wheel or the gamepad; keys 1-0 follow what is shown.
- Gamepad: when the bubble and the wheel are centred, they sit above the gamepad action bars.

### Fixed
- Wheel and bubble: the NPC's position on screen was miscalculated. They could go to the centre while the NPC was right in front of you, or float in the air once the NPC was out of view. They now stay with the NPC while it is on screen, and go to the centre when it leaves.
- Turning the camera with the right mouse button: the bubble and the wheel no longer overlap once centred.
- Dungeons such as the Hall of Thanes: error with NPC names the game keeps hidden from addons.
- Closing the library or the rubbings notebook with Escape could cause an error in the game's gamepad bars.
- Flight list: it no longer jumps back to the top while you scroll.

**Français**

### Ajouts
- Manette : dans la liste des objets de quête, haut/bas parcourent les objets et B / Rond revient à la roue.
- BlizzMove : avec son option qui exige une touche pour déplacer, les fenêtres de Storytale ne bougent aussi que si Maj est maintenue.

### Changements
- Carte des vols : les numéros, la liste et la recherche de Storytale sont maintenant désactivés par défaut, et vous retrouvez la carte des vols du jeu. Pour les remettre, cochez la liste des vols dans les options.
- Liste des vols : toutes les destinations y sont, 10 à la fois. Elle défile à la molette ou à la manette ; les touches 1 à 0 suivent ce qui est affiché.
- Manette : quand la bulle et la roue sont centrées, elles se placent au-dessus des barres d'action de la manette.

### Corrections
- Roue et bulle : la position du PNJ à l'écran était mal calculée. Elles pouvaient se centrer alors que le PNJ était devant vous, ou flotter dans le vide une fois le PNJ hors de vue. Elles restent maintenant avec le PNJ tant qu'il est à l'écran, et se centrent quand il en sort.
- Caméra tournée au clic droit : la bulle et la roue ne se chevauchent plus une fois centrées.
- Donjons comme le Hall of Thanes : erreur avec les noms de PNJ que le jeu cache aux addons.
- Fermer la bibliothèque ou le carnet d'estampages avec Échap pouvait provoquer une erreur dans les barres manette du jeu.
- Liste des vols : elle ne revient plus en haut pendant le défilement.

## 1.20.2

**English**

### Added
- Framed themes: new option "Frames stick to the NPC" (Placement, under "Wheel and bubble stick to the NPC"). The wheel, its rewards and the text follow the NPC again, the text sitting on the wheel like in the theme's usual layout; drag the text to move it. When the NPC leaves the screen, they go to the centre like every theme.

### Changed
- Options: shorter, clearer labels in every language.
- "Reset position and size" and "Default all" bring the bubble and the wheel back to Storytale's default places for every race. Your own places are kept aside: /storytale restorepos puts them back.

### Fixed
- Options: the search bar keeps the focus while you type, even when it opens the page of a result.

**Français**

### Ajouts
- Thèmes en cadre : nouvelle option « Les cadres restent collés au PNJ » (Placement, sous « La roue et la bulle restent collées au PNJ »). La roue, ses récompenses et le texte suivent à nouveau le PNJ, le texte posé sur la roue comme dans la disposition habituelle du thème ; glissez le texte pour le déplacer. Quand le PNJ sort de l'écran, ils se placent au centre comme pour tous les thèmes.

### Changements
- Options : intitulés plus courts et plus clairs dans toutes les langues.
- « Réinitialiser position et taille » et « Tout par défaut » ramènent la bulle et la roue aux places par défaut de Storytale pour chaque race. Vos places sont mises de côté : /storytale restorepos les remet.

### Corrections
- Options : la barre de recherche garde le curseur pendant la saisie, même quand elle ouvre la page d'un résultat.

## 1.20.1

**English**

### Added
- Flight map on gamepad: the Storytale flight list is part of the flight map, driven by the game's own gamepad cursor. Triangle jumps between the map and the list (and back to where you were), up/down go through the list, Cross flies, Square sorts.
- Flight map on gamepad: the header only shows the buttons you can use where you are.
- Flight map: the map numbers are smaller and in your theme's colour, and the chosen path's number and icon light up, from the list as from the map.
- OpenMap Flightmap on gamepad: L1 zooms in and R1 zooms out, smoothly; hold L1 + R1 and use the D-pad to move the map. A help line on the map shows how.
- OpenMap Flightmap: a path chosen in the list that is off screen brings the map to it, with its route drawn.

### Changed
- Gamepad / keyboard and mouse: every input counts when switching (any key, click or real mouse move; any button or pushed stick). A slightly drifting stick no longer counts as using the gamepad.
- Flight map on gamepad: the 1-0 key numbers are hidden from the moment the map opens, and come back as soon as you use the mouse or keyboard.

### Fixed
- With DaylightUI's flight map, the gamepad no longer picks a wrong destination.
- Gamepad: Share controls the Storytale narrator of Spoken again.
- The reading queue opened with the gamepad sits on screen, above the Storytale narrator.
- Gamepad: the wheel's zoom lift stops under the bubble, with no overlap or shaking when the camera moves.

**Français**

### Ajouts
- Carte des vols à la manette : la liste des vols de Storytale fait partie de la carte, parcourue par le curseur manette du jeu. Triangle passe de la carte à la liste (et revient là où vous étiez), haut/bas parcourent la liste, Croix prend le vol, Carré trie.
- Carte des vols à la manette : l'en-tête n'affiche que les boutons utilisables là où vous êtes.
- Carte des vols : les numéros de la carte sont plus petits et dans la couleur de votre thème, et le numéro et l'icône du trajet choisi s'allument, depuis la liste comme depuis la carte.
- OpenMap Flightmap à la manette : L1 zoome et R1 dézoome, en douceur ; L1 + R1 tenus avec la croix déplacent la carte. Une ligne d'aide sur la carte l'indique.
- OpenMap Flightmap : un trajet choisi dans la liste hors de la vue y amène la carte, avec son trajet dessiné.

### Changements
- Manette / clavier et souris : toutes les entrées comptent pour basculer (toute touche, clic ou vrai mouvement de souris ; tout bouton ou stick poussé). Un stick qui dérive un peu ne compte plus comme la manette.
- Carte des vols à la manette : les numéros des touches 1-0 sont cachés dès l'ouverture de la carte, et reviennent dès que vous utilisez la souris ou le clavier.

### Corrections
- Avec la carte des vols de DaylightUI, la manette ne choisit plus une mauvaise destination.
- Manette : le bouton Partager pilote de nouveau le narrateur Storytale de Spoken.
- La file de lecture ouverte à la manette s'affiche à l'écran, au-dessus du narrateur Storytale.
- Manette : la roue qui monte avec le zoom s'arrête sous la bulle, sans chevauchement ni tremblement quand la caméra bouge.

## 1.20.0

**English**

### Added
- Coloured books: an open book takes the colour of its binding in the game (red, blue, green or black leather; the pages and metal corners stay as they are). New option "Coloured books" (Books), on by default.
- Library: new sort "Found first", used by default when every book is shown.
- Book ribbon: a "Library" entry. It is always there on a gamepad; with the mouse, it stays until you open the library with its key or the minimap button, with a golden halo the first time.
- Library books are read by Spoken: voice, page turns, highlight, and the voice stops when the book closes.

### Changed
- Open book: the title is shown on the first page only, the next pages use its room for text.
- Open book: a page too long for one spread shares its text evenly between its spreads (no spread with a single line left on it), and a short page made of one sentence stays whole on the left page instead of being cut in the middle.
- Open book: the page tops near the spine are smooth, and the turning page keeps the same edge.
- Library: books not found yet are shown dull grey in "every book" mode, instead of transparent.
- Single page: the title rule uses the themes' fading gradient, in the title's colour.

### Fixed
- Open book with a large font: the text no longer runs over the page number.
- A book opened in the world while a library book is open replaces it.
- The left page no longer stays stuck after a page turn while Spoken highlights the text.
- Bubble and wheel placement adjusted for gnomes.
- With a Spoken version that offers it, Storytale goes through Spoken's own API for its player, book window and options.

**Français**

### Ajouts
- Livres colorés : un livre ouvert prend la couleur de sa reliure dans le jeu (cuir rouge, bleu, vert ou noir ; les pages et les coins de métal ne changent pas). Nouvelle option « Livres colorés » (Livres), activée par défaut.
- Bibliothèque : nouveau tri « Trouvés d'abord », utilisé par défaut quand tous les livres sont affichés.
- Ruban du livre : une entrée « Bibliothèque ». Elle est toujours là à la manette ; à la souris, elle reste jusqu'à ce que vous ouvriez la bibliothèque avec son raccourci ou le bouton de la minicarte, avec un halo doré la première fois.
- Les livres de la bibliothèque sont lus par Spoken : voix, pages tournées, surbrillance, et la voix s'arrête à la fermeture du livre.

### Changements
- Livre ouvert : le titre n'apparaît que sur la première page, les pages suivantes gagnent sa place pour le texte.
- Livre ouvert : une page trop longue pour une double page répartit son texte à parts égales entre ses doubles pages (plus de double page avec une seule ligne), et une page courte d'une seule phrase reste entière sur la page de gauche au lieu d'être coupée au milieu.
- Livre ouvert : le haut des pages près de la reliure est lisse, et la page qui tourne garde le même bord.
- Bibliothèque : les livres pas encore trouvés sont affichés en gris terne en mode « tous les livres », au lieu de transparents.
- Page simple : le trait sous le titre suit le dégradé des thèmes, dans la couleur du titre.

### Corrections
- Livre ouvert avec une grande police : le texte ne chevauche plus le numéro de page.
- Un livre ouvert dans le monde pendant qu'un livre de la bibliothèque est ouvert le remplace.
- La page de gauche ne reste plus bloquée après avoir tourné une page pendant que Spoken surligne le texte.
- Placement de la bulle et de la roue ajusté pour les gnomes.
- Avec une version de Spoken qui le propose, Storytale passe par l'API de Spoken pour son lecteur, sa fenêtre de livre et ses options.

## 1.19.9

**English**

### Added
- Options cat: new lines when you pick a saved custom theme, and a line of its own for the Cthulhu and Bloodwine themes.

### Fixed
- Quests: handing in a quest works in two steps like Blizzard's window, with or without Spoken (Continue, then the completion text and Complete Quest). The completion text was skipped.
- Typewriter with Spoken: the text is written smoothly along the voice, in bubbles and in frames. It no longer stops for a moment at the end of a line, and the first word follows the moment the voice really starts.
- Typewriter: a word followed by a pause in the voice (end of a sentence) is written at the line's pace, then waits for the voice, instead of crawling through the whole pause.
- Typewriter: the letter being written fades in whole, it is no longer cut in the middle.
- Cinematic: the progress bar looks like a filling bar, a bit further from the text. In frames, the progress bar sits a bit lower under the text.
- Narrator in a framed theme: its border has the right thickness.
- A quest started from an item: Storytale's narrator no longer shows next to the bubble when the voice reads the open quest.
- Bronze plaques: the word read by Spoken is easier to see.
- Bubble and wheel placement shipped for more NPC models.

**Français**

### Ajouts
- Chat des options : nouvelles répliques quand on choisit un thème personnalisé enregistré, et une réplique à part pour les thèmes Cthulhu et Bloodwine.

### Corrections
- Quêtes : rendre une quête se fait en deux étapes comme dans la fenêtre de Blizzard, avec ou sans Spoken (Continuer, puis le texte de fin et Terminer la quête). Le texte de fin était sauté.
- Écriture du texte avec Spoken : le texte s'écrit en douceur au rythme de la voix, en bulle et en cadre. Il ne s'arrête plus un instant en fin de ligne, et le premier mot suit le vrai départ de la voix.
- Écriture du texte : un mot suivi d'une pause de la voix (fin de phrase) s'écrit au rythme de la réplique, puis attend la voix, au lieu de traîner pendant toute la pause.
- Écriture du texte : la lettre en cours apparaît en fondu tout entière, elle n'est plus coupée en son milieu.
- Cinématique : la barre de progression ressemble à une barre qui se remplit, un peu plus loin du texte. En cadre, la barre de progression est un peu plus bas sous le texte.
- Narrateur dans un thème en cadre : sa bordure a la bonne épaisseur.
- Quête commencée par un objet : le narrateur de Storytale ne s'affiche plus à côté de la bulle quand la voix lit la quête ouverte.
- Plaques de bronze : le mot lu par Spoken se voit mieux.
- Placement de la bulle et de la roue fourni pour d'autres modèles de PNJ.

## 1.19.8

**English**

### Fixed
- Books read by Spoken 3.14.0: the word being read is highlighted again, without a Lua error.
- Manual advance: a plaque or a book shown in the bubble is read in full (its voice stopped after one word).
- Spoken's reading window keeps your theme while a book or a plaque is open, instead of a dark grimoire page.
- Storytale's narrator shows again when you open the same plaque or book a second time (it stayed hidden).
- A plaque or a book set aside in the reading queue is read again when you reopen it (nothing was read anymore).
- Storytale's narrator moves just under an open plaque or book (and its Close choice) instead of covering it, when it is at its default place. A place you chose is never changed.
- Storytale's narrator shows again right when a plaque or a book closes, with its words (it came back late, empty for a moment).
- Opening plaques one after another: the narrator no longer flashes for an instant over a plaque already heard in full, which leaves the queue.
- Books and plaques: the highlight waits until the narrator has read the title and paused, then follows the voice (it started on the text during the title).
- NPC bubbles with Spoken: the start of a line is written smoothly while the voice starts, without writing ahead of it or stopping on the first word.

**Français**

### Corrections
- Livres lus par Spoken 3.14.0 : le mot lu est de nouveau surligné, sans erreur Lua.
- Avance manuelle : une plaque ou un livre affiché dans la bulle est lu en entier (sa voix s'arrêtait après un mot).
- La fenêtre de lecture de Spoken garde votre thème quand un livre ou une plaque est ouvert, au lieu d'une page de grimoire sombre.
- Le narrateur de Storytale réapparaît quand on rouvre la même plaque ou le même livre (il restait caché).
- Une plaque ou un livre mis de côté dans la file de lecture est relu quand on le rouvre (plus rien ne se lisait).
- Le narrateur de Storytale se place juste sous une plaque ou un livre ouvert (et son choix Fermer) au lieu de le recouvrir, quand il est à sa place par défaut. Une place que vous avez choisie n'est jamais modifiée.
- Le narrateur de Storytale réapparaît dès la fermeture d'une plaque ou d'un livre, avec son texte (il revenait en retard, vide un instant).
- Plaques ouvertes à la suite : le narrateur n'apparaît plus un instant pour une plaque déjà entendue en entier, qui quitte la file.
- Livres et plaques : la surbrillance attend que le narrateur ait lu le titre et marqué sa pause, puis suit la voix (elle démarrait sur le texte pendant le titre).
- Bulles des PNJ avec Spoken : le début d'une réplique s'écrit en douceur pendant que la voix démarre, sans prendre d'avance sur elle ni s'arrêter sur le premier mot.

## 1.19.7

**English**

### Added
- Flight master: a sort button beside the search sorts the list by distance, price or name. Keys 1-0 follow the list, so cheap routes are one key away.
- New option "Dark background behind the wheel" (Themes), for a wheel that has none: in the Cinematic old style, the same black band with thin gold rules as the narrator; elsewhere (Frameless, theme not applied to the wheel), a dark veil with soft edges.
- New option "Hide names during conversations" (Interface): the names above characters are hidden during a conversation even without Hide the interface, and come back after.
- New option "Coin on the reward worth the most at a vendor" (Placement), and the coin's tooltip now says what it means: the reward that sells for the most, not necessarily the best item for you.

### Changed
- Framed themes: by default the wheel frame has the width of the text frame, until you set the wheel's own width with its grip. Frames can no longer be stretched endlessly.
- Framed themes: each one has its own default place for the text and the wheel, with their drawn edges aligned.
- Light themes: each one has a single accent colour. Old Parchment, Folio, Gilded Vellum and DialogueUI brown titles are now in the wheel's red ink; on Arcane and Sylvan, the wheel highlight and quest labels take the blue or green of their title.
- Framed themes: the line under the title now fades out at both ends, takes the title's colour and has a little space above and below it.
- Framed themes: quest objectives and rewards under the wheel now start under the choice icons, on one left edge, across the width of the wheel (fewer lines).
- Gilded Vellum, Arcane, Sylvan and Starlit Night: the shadow around the paper now fades out, instead of a flat dark band that looked like a grey frame.
- Framed themes (bubbles off): the wheel and the text no longer stick to the NPC, whose big frames covered it. They stay at their own place, which you can move by holding right-click (with "Lock windows" off), and each framed theme keeps its own place. The text and the wheel still move separately, but they can no longer overlap: the text grows upward, the wheel downward, and a wheel placed on the text is moved just under it. The framed text is now written with Storytale's smooth fade, like the bubbles, instead of the game's letter-by-letter fade, with the same lines, line spacing and empty lines between paragraphs as the finished text.
- Wheel side: new "Automatic" choice (Placement). With Right or Left, the wheel and the bubble now stay where you put them, as before 1.19.5; only Automatic moves them to the other side or off the NPC to stay on screen.
- Hide the interface: it disappears almost at once when a conversation opens (about 0.1 s), and the Cinematic black bands leave just as fast. The game's interface still comes back with a soft fade.
- Spoken: a line set aside in the queue no longer shows the narrator, only the queue icon.
- Spoken: the narrator disappears at once when its line is over, instead of emptying and shrinking first.

### Fixed
- Several NPCs sharing one number (guards, Silverwing Emissaries...) now each use the place noted nearest to you, instead of the first one found.
- Light bubbles (Illuminated Bubble, Gilded Vellum, Arcane, Sylvan, Old Parchment, Folio): the progress dots above the bubble take the colour of its paper, and the current one the theme's accent, instead of the dark ink that was hard to see on the scenery.
- Framed themes: the whole drawn frame of the text and of the wheel (edges and quest details included) can now be grabbed to move it; clicks on the edges or the details used to go through.
- Framed themes: the wheel frame keeps the same left edge in every dialogue, so a wheel aligned with the text frame stays aligned.
- Quest details no longer stay too big after leaving the Cinematic theme.
- "Goodbye" is easier to read on light parchments, while staying distinct from the other choices.
- Quest details under the wheel no longer grow bigger than the rest after changing theme.
- Wheel: going back to Friz Quadrata (the default font, also with "Default all") now changes the choices too; the previous font stayed on them.
- Quest objectives and rewards under the wheel now take a new font at once, without reopening the conversation.
- Automatic side: when the wheel moves to the other side of the NPC to stay on screen, it is now drawn for that side (its notches pointed the wrong way).
- The wheel could jump around when moving the mouse during a conversation (since 1.19.5).
- After a conversation in the Cinematic theme (or with the wheel detached), the bubble sometimes lost its tail.
- Cinematic theme: the NPC's name no longer stays above its head.
- The wheel now uses the font chosen in the options in every theme (Frameless, Cinematic and framed themes kept the game's font).
- Without a speech bubble (Cinematic, Frameless, framed themes), the wheel sits at the same height as with one, instead of higher.

---

**Français**

### Ajouts
- Maître de vol : un bouton à côté de la recherche trie la liste par distance, prix ou nom. Les touches 1-0 suivent la liste : les trajets bon marché sont à une touche.
- Nouvelle option « Fond sombre derrière la roue » (Thèmes), pour une roue qui n'a pas de fond : en Cinématique à l'ancienne, la même bande noire aux filets dorés fins que le narrateur ; ailleurs (Sans cadre, thème non appliqué à la roue), un voile sombre aux bords fondus.
- Nouvelle option « Cacher les noms pendant les conversations » (Interface) : les noms au-dessus des personnages sont cachés pendant une conversation, même sans Cacher l'interface, et reviennent ensuite.
- Nouvelle option « Pièce d'or sur la récompense qui se revend le plus cher » (Placement), et l'infobulle de la pièce explique désormais ce qu'elle indique : la récompense qui se revend le plus cher, pas forcément le meilleur objet pour vous.

### Changements
- Thèmes en cadre : par défaut, le cadre de la roue a la largeur du cadre du texte, jusqu'à ce que vous régliez la largeur de la roue avec sa poignée. Les cadres ne s'étirent plus sans fin.
- Thèmes en cadre : chacun a sa propre place par défaut pour le texte et la roue, avec leurs bords dessinés alignés.
- Thèmes clairs : une seule couleur d'accent par thème. Les titres de Vieux parchemin, Folio, Vélin doré et DialogueUI brun passent au rouge de la roue ; sur Arcane et Sylvestre, la surbrillance et les intitulés de quête de la roue prennent le bleu ou le vert de leur titre.
- Thèmes en cadre : le trait sous le titre s'efface maintenant en douceur aux deux bouts, prend la couleur du titre et a un peu d'espace au-dessus et en dessous.
- Thèmes en cadre : les objectifs et récompenses de quête sous la roue commencent maintenant sous les icônes des choix, sur un même bord gauche, sur toute la largeur de la roue (moins de lignes).
- Vélin doré, Arcane, Sylvestre et Nuit étoilée : l'ombre autour du papier s'efface maintenant en douceur, au lieu d'une bande sombre uniforme qui faisait un cadre gris.
- Thèmes en cadre (bulles décochées) : la roue et le texte ne collent plus au PNJ, que leurs grands cadres couvraient. Ils restent à leur place, que vous déplacez au clic droit maintenu (avec « Verrouiller les fenêtres » décoché), et chaque thème en cadre garde sa propre place. Le texte et la roue se déplacent toujours séparément, mais ne peuvent plus se chevaucher : le texte grandit vers le haut, la roue vers le bas, et une roue posée sur le texte est décalée juste dessous. Le texte des cadres s'écrit maintenant avec le fondu doux de Storytale, comme les bulles, au lieu du fondu lettre par lettre du jeu, avec les mêmes lignes, le même espacement et les mêmes lignes vides entre paragraphes que le texte terminé.
- Côté de la roue : nouveau choix « Automatique » (Placement). À droite ou à gauche, la roue et la bulle restent désormais où vous les avez mises, comme avant la 1.19.5 ; seul Automatique les fait changer de côté ou quitter le PNJ pour rester à l'écran.
- Cacher l'interface : elle disparaît presque instantanément à l'ouverture d'une conversation (environ 0,1 s), et les bandes noires du thème Cinématique partent aussi vite. L'interface du jeu revient toujours en fondu doux.
- Spoken : une réplique mise de côté dans la file n'affiche plus le narrateur, seulement l'icône de la file.
- Spoken : le narrateur disparaît d'un coup à la fin de sa réplique, au lieu de se vider puis de rétrécir.

### Corrections
- Plusieurs PNJ sous un même numéro (gardes, émissaires d'Aile-argent...) : chacun utilise maintenant la place relevée la plus proche de vous, au lieu de la première trouvée.
- Bulles claires (Bulle enluminée, Vélin doré, Arcane, Sylvestre, Vieux parchemin, Folio) : les points de progression au-dessus de la bulle prennent la couleur de son papier, et celui en cours l'accent du thème, au lieu de l'encre foncée qui se voyait mal sur le décor.
- Thèmes en cadre : tout le cadre dessiné du texte et de la roue (bords et détails de quête compris) se prend maintenant à la souris pour le déplacer ; un clic sur les bords ou les détails passait au travers.
- Thèmes en cadre : le cadre de la roue garde le même bord gauche dans tous les dialogues ; une roue alignée sur le cadre du texte le reste.
- Les détails de quête ne restent plus trop gros après avoir quitté le thème Cinématique.
- « Au revoir » se lit mieux sur les parchemins clairs, tout en restant distinct des autres choix.
- Les détails de quête sous la roue ne grossissent plus par rapport au reste après un changement de thème.
- Roue : revenir à Friz Quadrata (la police par défaut, aussi avec « Default all ») change maintenant aussi les choix ; l'ancienne police y restait.
- Les objectifs et récompenses de quête sous la roue prennent tout de suite une nouvelle police, sans rouvrir la conversation.
- Côté automatique : quand la roue passe de l'autre côté du PNJ pour rester à l'écran, elle est maintenant dessinée pour ce côté (ses encoches pointaient dans le mauvais sens).
- La roue pouvait sauter d'un endroit à l'autre en bougeant la souris pendant une conversation (depuis la 1.19.5).
- Après une conversation en thème Cinématique (ou avec la roue décrochée), la bulle perdait parfois sa pointe.
- Thème Cinématique : le nom du PNJ ne reste plus affiché au-dessus de sa tête.
- La roue prend maintenant la police choisie dans les options avec tous les thèmes (Sans cadre, Cinématique et les thèmes en cadre gardaient la police du jeu).
- Sans bulle (Cinématique, Sans cadre, thèmes en cadre), la roue se place à la même hauteur qu'avec une bulle, au lieu de plus haut.

## 1.19.6

**English**

### Changed
- Cinematic theme: with the wheel on the left, the details icon sits at the top right of the quest details.
- Cinematic theme: with "Choices appear once the NPC has finished", the details icon and the separators wait too.
- The wheel switches side less often when you stand very close to an NPC.
- Dwarves: the wheel sits better next to them.
- NPC places noted in Ironforge are included (Storytale Heights).

### Fixed
- The wheel and the bubble left NPCs that are new to Forever, even when they were in the middle of the screen.
- Cinematic theme: clicks went through the black bands to the faded action bars and menus.
- Conversation camera: talking again while the camera was coming back could leave it offset until a /reload.
- Conversation camera: it could stay on the conversation view after a conversation.
- Spoken: your other characters also switch once to the "Theme Frame · Storytale" narrator.
- Spoken: the queue button stayed on screen with the interface hidden in a conversation.

---

**Français**

### Changements
- Thème Cinématique : avec la roue à gauche, l'icône des détails se place en haut à droite des détails de la quête.
- Thème Cinématique : avec « Les choix apparaissent quand le PNJ a fini », l'icône des détails et les filets attendent aussi.
- La roue change moins souvent de côté quand vous êtes tout près d'un PNJ.
- Nains : la roue se place mieux à côté d'eux.
- Les places de PNJ relevées à Forgefer sont incluses (Storytale Heights).

### Corrections
- La roue et la bulle quittaient les PNJ propres à Forever, même au milieu de l'écran.
- Thème Cinématique : les clics traversaient les bandes noires jusqu'aux barres d'action et menus effacés.
- Caméra de conversation : reparler pendant son retour pouvait la laisser décalée jusqu'à un /reload.
- Caméra de conversation : elle pouvait rester sur la vue de conversation après la fin d'une conversation.
- Spoken : vos autres personnages passent eux aussi, une fois, au narrateur « Cadre du thème · Storytale ».
- Spoken : le bouton de la file restait à l'écran avec l'interface cachée en conversation.

## 1.19.5

**English**

### Added
- Flight master: the 10 closest flights get the number keys 1-0 on the map (also on OpenMap Flightmap), with a list showing distance, time and price, a light search, and gamepad control (D-pad, then A). A hint shows the keys, or the gamepad buttons. Option in Commands.
- Spoken: a new narrator style, "Theme Frame · Storytale": Spoken's lines in a Storytale frame, in your theme (bubble or frame), with Spoken's portrait, captions and buttons, a +/- for more lines and a resize grip. While you read a book in Storytale's style, the frame turns into a dark book page.
- Cinematic theme: the details column scrolls, the details can be hidden (your choice is remembered) and everything is mirrored when the wheel is on the left.
- Cinematic theme: an "old style" option keeps the wheel next to the NPC.
- Gamepad: the detached wheel has its own place.

### Changed
- Players who had Storytale's look on Spoken's Small Window are switched once to the new Theme Frame (a chat message says so). Spoken's Small Window and Subtitles are back to Spoken's own look.
- The wheel, the bubble and the text go under a window (bags, character sheet, dressing room...) only while it is open.
- The wheel and the bubble change side, or leave the NPC, rather than go off the screen.
- Gamepad: the numbers before the choices switch at once between gamepad and keyboard/mouse; a drifting stick no longer counts.
- Gamepad: the wheel rises when the camera is zoomed out.
- Conversation camera: the framing (side offset, height, field of view) glides in and out with the camera instead of jumping, and the return to your camera is a single move.
- Cinematic theme: choice icons aligned, separators of the same width, a Goodbye icon of its own.
- New icon in the addon list.

### Fixed
- Gamepad: flight master, vendor and trainer windows answer the gamepad right away.
- Spoken: the narrator comes back after you close a plaque while the voice goes on, and no empty narrator frame is left on screen.
- The wheel and the bubble no longer sit on the target portrait of some addons.

---

**Français**

### Ajouts
- Maître de vol : les 10 vols les plus proches prennent les touches 1-0 sur la carte (aussi sur OpenMap Flightmap), avec une liste qui donne la distance, le temps et le prix, une recherche légère, et la manette (croix, puis A / Croix). Une indication montre les touches, ou les boutons de la manette. Option dans Commandes.
- Spoken : un nouveau style de narrateur, « Cadre du thème · Storytale » : les répliques de Spoken dans un cadre Storytale, à votre thème (bulle ou cadre), avec le portrait, les sous-titres et les boutons de Spoken, un +/- pour plus de lignes et une poignée de taille. Pendant la lecture d'un livre au style de Storytale, le cadre devient une page de grimoire sombre.
- Thème Cinématique : la colonne des détails défile, les détails peuvent être masqués (votre choix est retenu) et tout passe en miroir quand la roue est à gauche.
- Thème Cinématique : une option « ancien style » garde la roue près du PNJ.
- Manette : la roue détachée a sa propre place.

### Changements
- Les joueurs qui avaient le look Storytale sur la petite fenêtre de Spoken passent une fois au nouveau Cadre du thème (un message le dit dans le chat). La petite fenêtre et les sous-titres de Spoken retrouvent le look de Spoken.
- La roue, la bulle et le texte passent sous une fenêtre (sacs, fiche du personnage, cabine d'essayage...) seulement tant qu'elle est ouverte.
- La roue et la bulle changent de côté, ou quittent le PNJ, plutôt que de sortir de l'écran.
- Manette : les numéros devant les choix passent tout de suite de la manette au clavier/souris ; un stick qui dérive ne compte plus.
- Manette : la roue remonte quand la caméra est dézoomée.
- Caméra de conversation : le cadrage (décalage sur le côté, hauteur, champ de vision) glisse avec la caméra à l'entrée et au retour au lieu de sauter, et le retour à votre caméra se fait en un seul mouvement.
- Thème Cinématique : icônes des choix alignées, filets de même largeur, une icône « Au revoir » à elle.
- Nouvelle icône dans la liste des addons.

### Corrections
- Manette : les fenêtres de maître de vol, de marchand et de maître répondent tout de suite à la manette.
- Spoken : le narrateur revient quand on ferme une plaque pendant que la voix continue, et aucun cadre de narrateur vide ne reste à l'écran.
- La roue et la bulle ne se posent plus sur le portrait de cible de certains addons.

## 1.19.4

**English**

### Added
- Conversation camera: a "Storytale" view now comes with the addon, built automatically and framed for the side of your wheel (mirrored when the wheel is on the left). Your character steps to the side away from the wheel.
- Conversation camera: an NPC standing higher or lower than you (on a crate, a balcony, down some steps) stays in frame, outdoors. This uses two small data addons: Storytale Heights (ground levels, included in this download) and Storytale Data.
- Conversation camera: the wheel, the text and the bubble have their own placement while the camera is on (right-click and drag).
- Storytale Data, a separate addon (installed automatically by the CurseForge app): the game's readables for the complete library, and NPC positions.

### Changed
- The readables database moved out of Storytale into Storytale Data.
- Books of several pages with a metal cover (the Manual of Engineering Disciplines, the librams) go on the library's shelves, not in the rubbings notebook.
- Camera setup: side offset and height can always be adjusted, greyed only while a gamepad is in use.
- Ticking "Attach to the NPC" during a conversation attaches the wheel right away.
- Wheel and bubble not attached to the NPC: no tails.
- Conversation camera: it settles on the NPC in a single move, instead of reframing a moment later.

### Fixed
- Rubbings notebook: a text too long for the page no longer spills out of the notebook; only its beginning is copied.
- The fixed wheel and text could stay impossible to move after following an NPC.
- A "Dialog does not exist" error with the conversation camera.

---

**Français**

### Ajouts
- Caméra de conversation : une vue « Storytale » est maintenant fournie, construite automatiquement et cadrée selon le côté de votre roue (en miroir quand la roue est à gauche). Votre personnage se place du côté opposé à la roue.
- Caméra de conversation : un PNJ plus haut ou plus bas que vous (sur une caisse, un balcon, en bas de quelques marches) reste dans le cadre, en extérieur. Elle s'appuie sur deux petits addons de données : Storytale Heights (niveau du sol, inclus dans ce téléchargement) et Storytale Data.
- Caméra de conversation : la roue, le texte et la bulle ont leur propre place quand la caméra est active (clic droit maintenu).
- Storytale Data, un addon à part (installé automatiquement par l'application CurseForge) : les écrits du jeu pour la bibliothèque complète, et la position des PNJ.

### Changements
- La base des écrits quitte Storytale pour Storytale Data.
- Les livres de plusieurs pages à couverture de métal (le Manuel d'ingénierie, les librams) vont sur les étagères de la bibliothèque, plus dans le carnet d'estampages.
- Réglage de la caméra : le décalage sur le côté et la hauteur se règlent toujours, grisés seulement quand une manette est utilisée.
- Cocher « Attacher au PNJ » pendant une conversation attache la roue tout de suite.
- Roue et bulle non attachées au PNJ : sans pointe.
- Caméra de conversation : elle se pose sur le PNJ en un seul mouvement, au lieu de se recadrer un instant plus tard.

### Corrections
- Carnet d'estampages : un texte trop long pour la page ne déborde plus du carnet ; seul son début est recopié.
- La roue et le texte fixes pouvaient rester impossibles à déplacer après avoir suivi un PNJ.
- Une erreur « Dialog does not exist » avec la caméra de conversation.

## 1.19.3

**English**

### Added
- Conversation camera (option, off by default): set your own view in a full-screen setup mode (mouse, your own movement keys or a gamepad), with field of view and "face the NPC". Up to 3 named views, kept in the game's free view slots. "Default view" gives the game's own camera. At the end of a conversation the camera glides back to where it was.
- Bubble and wheel placement per NPC model (race and sex) and per camera zoom: right-click and drag the bubble or the wheel to set it for every NPC of that model, Shift + right-click drag for this NPC only. Placements for many models come with the addon, so the bubble sits right from the first conversation.
- Option "Show the text's progress": a discreet marker of how much of the line is left (a thin bar for frames and cinematic subtitles).
- Option: the choices can wait until the NPC has finished speaking.
- Dungeons, and NPCs out of view or without a nameplate: the game does not let addons follow friendly NPCs there, so Storytale switches to a neutral layout (bubble without a tail, centered over the choices, just above the action bars, growing upward with long texts and rewards). Both can be moved when the frames are unlocked; each family of themes keeps its own placement.
- Rune steles: Dalaran's disc and the elven stele light up and turn into the text when translated; Dalaran's stele has its own page in the rubbings notebook.

### Changed
- Frame themes: the frame fits the text's longest line, and each frame theme keeps its own text width and placement.
- Night Folio and Dark Grimoire follow the background opacity slider, even with "Paper stays opaque".
- With Spoken, quests with items to hand in go in two steps like the game: Continue, then Complete Quest.
- When the NPC says something on his own during a conversation, the bubble steps aside and comes back.
- Plaques show the text's own full title; Proudmoore's plaque is bronze like the other Stormwind heroes.
- Resize triangles sit on the corner of the frame or bubble.

### Fixed
- Dark Grimoire's frame was missing its image.
- Bubble tails: custom themes follow the opacity, Shadow Halo blends into its soft edge, Illuminated and Azeroth bubbles open under their tail.
- Reward tooltips stay on screen near the screen edge.
- An NPC's name no longer shows huge with the camera very close.
- Talking with the interact key: the bubble finds the NPC.
- Quest rewards not loaded yet by the game are requested and shown when they arrive.
- An error in some dungeons when reading the NPC.
- A tiny bubble after a quest text followed by an empty greeting.
- Troll tablets, the elven stele and Dalaran's stele follow the plaques setting, not the books one.
- The game's experimental camera warning no longer opens.
- With a gamepad, the camera no longer spins at the end of a conversation.

---

**Français**

### Ajouts
- Caméra de conversation (option, désactivée par défaut) : réglez votre propre vue dans un mode plein écran (souris, vos propres touches de déplacement ou manette), avec champ de vision et « tourner vers le PNJ ». Jusqu'à 3 vues nommées, gardées dans les emplacements de vue libres du jeu. « Vue par défaut » donne la caméra du jeu. À la fin d'une conversation, la caméra revient en douceur là où elle était.
- Placement de la bulle et de la roue par modèle de PNJ (race et sexe) et par zoom de la caméra : clic droit maintenu sur la bulle ou la roue pour le régler pour tous les PNJ de ce modèle, Maj + clic droit maintenu pour ce PNJ seulement. Les placements de nombreux modèles sont fournis : la bulle est bien placée dès la première conversation.
- Option « Afficher la progression du texte » : un repère discret de ce qu'il reste de la réplique (une fine barre pour les cadres et les sous-titres cinématiques).
- Option : les choix peuvent attendre que le PNJ ait fini de parler.
- Donjons, et PNJ hors champ ou sans barre de nom : le jeu ne laisse pas les addons y suivre les PNJ amicaux, Storytale passe donc à une disposition neutre (bulle sans pointe, centrée sur les choix, juste au-dessus des barres d'action, qui grandit vers le haut avec les longs textes et les récompenses). Les deux se déplacent quand les fenêtres sont débloquées ; chaque famille de thèmes garde sa place.
- Stèles à runes : le disque de Dalaran et la stèle elfique s'illuminent et deviennent le texte une fois traduits ; la stèle de Dalaran a sa propre page dans le carnet d'estampages.

### Changements
- Thèmes en cadre : le cadre épouse la plus longue ligne du texte, et chaque thème en cadre garde sa largeur de texte et sa place.
- Folio nocturne et Grimoire sombre suivent le curseur d'opacité du fond, même avec « Le papier reste opaque ».
- Avec Spoken, les quêtes à objets à rendre se font en deux temps comme dans le jeu : Continuer, puis Terminer la quête.
- Quand le PNJ dit quelque chose de lui-même pendant une conversation, la bulle s'écarte puis revient.
- Les plaques montrent le titre complet de leur texte ; la plaque de Proudmoore est en bronze comme celles des autres héros de Hurlevent.
- Les triangles de redimensionnement sont posés au coin du cadre ou de la bulle.

### Corrections
- Le cadre de Grimoire sombre n'avait plus son image.
- Pointes des bulles : les thèmes personnalisés suivent l'opacité, Halo d'ombre se fond dans son bord flou, les bulles enluminée et d'Azeroth s'ouvrent sous leur pointe.
- Les infobulles des récompenses restent à l'écran près du bord.
- Le nom d'un PNJ ne s'affiche plus en énorme avec la caméra tout près.
- Parler avec la touche d'interaction : la bulle trouve le PNJ.
- Les récompenses de quête pas encore chargées par le jeu sont demandées et s'affichent à leur arrivée.
- Une erreur dans certains donjons à la lecture du PNJ.
- Une bulle minuscule après un texte de quête suivi d'un accueil vide.
- Les tablettes trolles, la stèle elfique et la stèle de Dalaran suivent le réglage des plaques, plus celui des livres.
- L'avertissement du jeu sur la caméra expérimentale ne s'ouvre plus.
- À la manette, la caméra ne tourne plus sur elle-même à la fin d'une conversation.

## 1.19.2

**English**

### Fixed
- Hide UI during conversations: no more brief stutter when a conversation opens, especially in busy cities. The interface is now gathered once instead of several times in a row.

---

**Français**

### Corrections
- Cacher l'interface pendant les conversations : plus de petit ralentissement à l'ouverture d'une conversation, surtout dans les villes animées. L'interface est maintenant rassemblée une seule fois au lieu de plusieurs fois d'affilée.

## 1.19.1

**English**

### Fixed
- Works with DaylightUI: its NPC window now leaves conversations and quests to Storytale (its vendor and trainer windows stay), so the two no longer open together.
- Hide UI during conversations with DaylightUI: its bars and panels now fade away with the rest and come back at the end, instead of staying hidden until a reload.
- Nameplates drawn by an interface addon (DaylightUI and others) are hidden during a conversation like the game's own, so the NPC's name no longer shows under the bubble.

---

**Français**

### Corrections
- Compatible avec DaylightUI : sa fenêtre de PNJ laisse maintenant les dialogues et les quêtes à Storytale (ses fenêtres de marchand et d'entraîneur restent), les deux ne s'ouvrent plus ensemble.
- Cacher l'interface pendant les conversations avec DaylightUI : ses barres et panneaux s'effacent maintenant avec le reste et reviennent à la fin, au lieu de rester cachés jusqu'à un rechargement.
- Les barres de nom dessinées par un addon d'interface (DaylightUI et d'autres) sont cachées pendant une conversation comme celles du jeu : le nom du PNJ n'apparaît plus sous la bulle.

## 1.19.0

**English**

### Added
- Gamepad: Storytale's help now shows the game's own button icons for your controller (PlayStation shapes, Xbox letters, the D-pad...), in the options, the hints and the reading queue. The Gamepad page of the options is also clearer.
- Spoken's player on gamepad: double-tap Share to go back to the previous line (tap still pauses, hold still goes to the next line). In the reading queue (hold Share + Y / Triangle), X / Square stops everything, and the queue shows its buttons.
- New gamepad options: "Show the button hints" (on by default; each hint now comes back once per session) and "Keep the hints on screen" (off by default; the hint stays while a conversation, a book, Spoken's player, the library or the rubbings notebook is open). The rubbings notebook has its own hint.
- New option next to the background opacity slider: "Paper stays opaque", for the paper themes in frame mode (bubbles still follow the slider).

### Changed
- Storytale now works with Spoken through Spoken's new public API (pause, next line, current line, reading queue).
- Spoken's waiting text is shorter: "in the queue".

### Fixed
- Opening the library from a book's ribbon menu no longer leaves the book on screen with the gamepad stuck.

---

**Français**

### Ajouts
- Manette : l'aide de Storytale montre maintenant les icônes des boutons du jeu pour votre manette (formes PlayStation, lettres Xbox, la croix...), dans les options, les aides et la file de lecture. La page Manette des options est aussi plus claire.
- Lecteur de Spoken à la manette : double appui sur Share pour revenir à la ligne précédente (l'appui court met toujours en pause, l'appui long passe toujours à la ligne suivante). Dans la file de lecture (Share maintenu + Y / Triangle), X / Carré arrête tout, et la file montre ses boutons.
- Nouvelles options de manette : « Afficher les aides des boutons » (activée par défaut ; chaque aide revient maintenant une fois par session) et « Garder les aides affichées » (désactivée par défaut ; l'aide reste tant qu'une conversation, un livre, le lecteur de Spoken, la bibliothèque ou le carnet d'estampages est ouvert). Le carnet d'estampages a sa propre aide.
- Nouvelle option à côté du curseur d'opacité du fond : « Le papier reste opaque », pour les thèmes papier en mode cadre (les bulles suivent toujours le curseur).

### Changements
- Storytale fonctionne maintenant avec Spoken grâce à la nouvelle API publique de Spoken (pause, ligne suivante, ligne en cours, file de lecture).
- Le texte d'attente de Spoken est plus court : « dans la file ».

### Corrections
- Ouvrir la bibliothèque depuis le menu du ruban d'un livre ne laisse plus le livre à l'écran avec la manette bloquée.

## 1.18.0

**English**

### Added
- Library on gamepad: D-pad to go from book to book and shelf to shelf (the book lifts and shows its name), A / Cross to put it on the lectern then A / Cross again to read it, LB / L1 and RB / R1 for the other shelves, LT / L2 and RT / R2 for the filters, X / Square to sort, Y / Triangle for the rubbings notebook, B / Circle to close.
- Rubbings notebook on gamepad: D-pad or LB / L1 and RB / R1 to turn the pages, A / Cross to see the plaque, Y / Triangle for the ribbon's menu, B / Circle to close.
- Share now opens and closes Storytale's options by default (if nothing else is on that button). You can put it on something else, like the library, in the game's key bindings. The book ribbon's menu also has a Library entry.
- Scrolls and notes: LB / L1 and RB / R1 scroll the text too (the same buttons as for the bubble), besides the D-pad. Hold the button to keep scrolling.
- Books with pages: LB / L1 and RB / R1 turn the pages, like the D-pad.

### Fixed
- Plaques: the bottom of the signature is no longer slightly cut off (letters like g, p, q and y), on all four materials.
- Rubbings notebook: the ribbon's menu no longer overlaps the search box.

---

**Français**

### Ajouts
- Bibliothèque à la manette : la croix pour aller d'un livre à l'autre et d'une étagère à l'autre (le livre se soulève et montre son nom), A / Croix pour le poser sur le pupitre puis A / Croix à nouveau pour le lire, LB / L1 et RB / R1 pour les autres étagères, LT / L2 et RT / R2 pour les filtres, X / Carré pour le tri, Y / Triangle pour le carnet d'estampages, B / Rond pour fermer.
- Carnet d'estampages à la manette : la croix ou LB / L1 et RB / R1 pour tourner les pages, A / Croix pour voir la plaque, Y / Triangle pour le menu du ruban, B / Rond pour fermer.
- Share ouvre et ferme maintenant les options de Storytale par défaut (si rien d'autre n'est sur ce bouton). Vous pouvez le mettre sur autre chose, comme la bibliothèque, dans les raccourcis du jeu. Le menu du ruban des livres a aussi une entrée Bibliothèque.
- Parchemins et notes : LB / L1 et RB / R1 font aussi défiler le texte (les mêmes boutons que pour la bulle), en plus de la croix. Bouton tenu : le texte continue de défiler.
- Livres à pages : LB / L1 et RB / R1 tournent les pages, comme la croix.

### Corrections
- Plaques : le bas de la signature n'est plus légèrement rogné (les lettres comme g, p, q et y), sur les quatre matières.
- Carnet d'estampages : le menu du ruban ne chevauche plus la barre de recherche.

## 1.17.2

**English**

### Fixed
- Chinese and Japanese: long lines in the speech bubble now wrap inside the bubble instead of running off the side, and long texts are split into pages at the end of sentences.

---

**Français**

### Corrections
- Chinois et japonais : les longues lignes de la bulle passent maintenant à la ligne à l'intérieur au lieu de déborder sur le côté, et les longs textes sont découpés en pages à la fin des phrases.

## 1.17.1

**English**

### Changed
- The options cat now comments each time you open the colour picker of the custom theme (at most once every 10 seconds), with five new lines in every language.

---

**Français**

### Changements
- Le chat des options commente maintenant chaque ouverture du sélecteur de couleurs du thème personnalisé (au plus une fois toutes les 10 secondes), avec cinq nouvelles répliques dans toutes les langues.

## 1.17.0

**English**

### Added
- Guild master: his "Available Services" window now goes through Storytale. Buy a guild charter (name and price in a small window) or register it, right from the wheel.
- Rune-carved steles: Translate lights the runes up in pale blue, then the translation writes itself line by line and cools into the engraved ink, with its own sound. The heading is engraved around the ring. Click to skip.
- Custom themes: two example themes, Bloodwine and Cthulhu. Your own themes are never touched, and a deleted example does not come back.
- Custom themes now keep their font, text size, choice size and background opacity, and the options follow when you pick one.
- The options cat reacts when you pick a theme or start a custom one, in every language.

### Changed
- Engraved texts keep their paragraphs. The signature is engraved apart, under a small hollow diamond, and "Name - Title" signatures go on two lines. Signed texts are centred.
- Rubbing notebook: previews use the right material and keep their paragraphs.
- Custom theme in frame mode now uses your colours for the selected choice and the scroll bar too.
- Spoken's window, when it follows your theme, uses Storytale's font.
- The options cat: its bubble follows font and colour changes live, and stays open while the colour picker is open.
- Small Storytale windows highlight their button only when you use a gamepad.

### Fixed
- The colour picker opens above the options window.
- A missing space after a full stop in some of the game's texts is restored.
- A long signature or two-line heading no longer touches the frame.

---

**Français**

### Ajouts
- Maître de guilde : sa fenêtre « Services disponibles » passe maintenant par Storytale. Acheter une charte de guilde (nom et prix dans une petite fenêtre) ou l'enregistrer, directement depuis la roue.
- Stèles gravées de runes : Traduire illumine les runes en bleu pâle, puis la traduction s'écrit ligne par ligne et refroidit en encre gravée, avec son propre son. Le titre est gravé sur l'anneau. Un clic passe l'animation.
- Thèmes personnalisés : deux thèmes d'exemple, Bloodwine et Cthulhu. Vos propres thèmes ne sont jamais touchés, et un exemple supprimé ne revient pas.
- Les thèmes personnalisés gardent maintenant leur police, la taille du texte, la taille des choix et l'opacité du fond, et les options suivent quand vous en choisissez un.
- Le chat des options réagit quand vous choisissez un thème ou commencez un thème personnalisé, dans toutes les langues.

### Changements
- Les textes gravés gardent leurs paragraphes. La signature est gravée à part, sous un petit losange vide, et les signatures « Nom - Titre » passent sur deux lignes. Les textes signés sont centrés.
- Carnet d'estampage : les aperçus prennent la bonne matière et gardent leurs paragraphes.
- Thème personnalisé en mode cadre : le choix sélectionné et la barre de défilement prennent aussi vos couleurs.
- La fenêtre de Spoken, quand elle suit votre thème, prend la police de Storytale.
- Le chat des options : sa bulle suit en direct les changements de police et de couleurs, et reste ouverte tant que le sélecteur de couleurs est ouvert.
- Les petites fenêtres de Storytale ne mettent leur bouton en surbrillance qu'à la manette.

### Corrections
- Le sélecteur de couleurs s'ouvre au-dessus de la fenêtre d'options.
- Une espace manquante après un point, dans certains textes du jeu, est rétablie.
- Une longue signature ou un titre sur deux lignes ne touche plus le cadre.

## 1.16.0

**English**

### Added
- Gamepad: R1 and L1 now move through the speech bubble's text in every display mode. Typewriter: R1 goes on, L1 goes back and the bubble waits while you reread. All at once: they scroll the text (hold to keep scrolling). Manual advance: part by part. A picks an answer at any time. Both buttons can be changed in the options (Gamepad).
- All at once: the whole text now fits in one bubble. A long text scrolls smoothly with the mouse wheel or L1 / R1, with a discreet bar showing where you are, and follows the voice until you scroll.
- Typewriter: right-click (or L1) goes back to the previous part, and the bubble waits while you reread.
- The cat in the options window has a few things to say. Click it. :)

### Changed
- Options window with a gamepad: the D-pad always goes to the nearest setting in that direction, without skipping any, and from a category, right goes to the first setting of its page.
- Gamepad help in the options and a one-time tip for the bubble buttons, in every language.

### Fixed
- Gamepad: in Manual advance, L1 and R1 no longer change your target or detach the wheel and the bubble from the NPC.
- Gamepad: holding L1 + R1 without touching the right stick no longer zooms on its own after using the mouse.
- The confirmation window (Default all and others) always answers the gamepad.
- Default all also unmutes books from the very next book.

---

**Français**

### Ajouts
- Manette : R1 et L1 permettent maintenant de se déplacer dans le texte de la bulle, dans tous les modes d'affichage. Écriture progressive : R1 avance, L1 revient en arrière et la bulle attend pendant que vous relisez. Tout d'un coup : ils font défiler le texte (maintenus, le défilement continue). Avance manuelle : partie par partie. A choisit une réponse à tout moment. Les deux boutons se changent dans les options (Manette).
- Tout d'un coup : tout le texte tient maintenant dans une seule bulle. Un long texte défile en douceur avec la molette ou L1 / R1, avec une barre discrète qui montre où vous en êtes, et suit la voix tant que vous ne le faites pas défiler.
- Écriture progressive : clic droit (ou L1) pour revenir à la partie précédente, et la bulle attend pendant que vous relisez.
- Le chat de la fenêtre d'options a quelques mots à vous dire. Cliquez dessus. :)

### Changements
- Fenêtre d'options à la manette : la croix va toujours à l'option la plus proche dans cette direction, sans en sauter aucune, et depuis une catégorie, droite va sur le premier réglage de sa page.
- Aide manette dans les options et astuce unique pour les boutons de la bulle, dans toutes les langues.

### Corrections
- Manette : en Avance manuelle, L1 et R1 ne changent plus la cible et ne décrochent plus la roue et la bulle du PNJ.
- Manette : maintenir L1 + R1 sans toucher au stick droit ne fait plus zoomer tout seul après avoir utilisé la souris.
- La fenêtre de confirmation (Tout par défaut et autres) répond toujours à la manette.
- Tout par défaut rend aussi la voix aux livres dès le livre suivant.

## 1.15.0

**English**

### Added
- Library: Storytale now has its own collection of books and other readables, so "Show every book" fills the shelves and the rubbings notebook without Spoken. Titles and texts are in English, French, German, Spanish and Simplified Chinese, and most of Russian.

### Fixed
- Library: A Treatise on Military Ranks no longer shows as a blue square on the lectern.

---

**Français**

### Ajouts
- Bibliothèque : Storytale a maintenant sa propre collection de livres et autres écrits, donc « Tous les livres » remplit les étagères et le carnet d'estampages sans Spoken. Titres et textes en anglais, français, allemand, espagnol et chinois simplifié, et en grande partie en russe.

### Corrections
- Bibliothèque : A Treatise on Military Ranks ne s'affiche plus comme un carré bleu sur le pupitre.

## 1.14.0

**English**

### Added
- Rubbings: a notebook of its own for every plaque, monument, tombstone and engraved tablet you read. Each one has its real 3D model (turn it with the mouse), its charcoal rubbing, and where and when you found it. Open it with the "Rubbings" button of the library. Its pages turn like Storytale's book, with a bookmark ribbon.
- With "Show every book", the rubbings show every engraving too, found or not.
- The magnifying glass of a rubbing opens the engraving in Storytale, laid out like the stone.
- Ancient Inscription (Darkshore) now has its own elven stone, with its runes. "Translate" shows the text, "Original" brings the runes back.

### Changed
- Storytale's book: the turning page now carries its text and casts a shadow, and the page it uncovers appears once it has passed.
- Plaques fit their text, with no empty space above it.
- Carried tablets and runes (troll legends, class tablets and runes) are kept in the rubbings instead of the shelves.

### Fixed
- Resize grips could show while the windows were locked.

---

**Français**

### Ajouts
- Estampages : un carnet à part pour chaque plaque, monument, pierre tombale et tablette gravée que vous lisez. Chacun a son vrai modèle 3D (tournez-le à la souris), son estampage au fusain, et le lieu et la date où vous l'avez trouvé. Ouvrez-le avec le bouton « Estampages » de la bibliothèque. Ses pages se tournent comme celles du livre de Storytale, avec un marque-page.
- Avec « Tous les livres », le carnet montre aussi toutes les gravures, trouvées ou non.
- La loupe d'un estampage ouvre la gravure dans Storytale, mise en page comme sur la pierre.
- L'Ancient Inscription (Sombrivage) a maintenant sa propre stèle elfique, avec ses runes. « Traduire » affiche le texte, « Original » remet les runes.

### Changements
- Livre de Storytale : la page qui tourne emporte son texte et projette une ombre, et la page qu'elle découvre apparaît une fois qu'elle est passée.
- Les plaques s'adaptent à leur texte, sans espace vide au-dessus.
- Les tablettes et runes que l'on porte (légendes trolles, tablettes et runes de classe) sont rangées dans les estampages plutôt que sur les étagères.

### Corrections
- Les poignées de redimensionnement pouvaient apparaître alors que les fenêtres étaient verrouillées.

## 1.13.1

**English**

### Changed
- Library: the one-page writings are now called "Scrolls", like they look on the shelves.

### Fixed
- Library: when you take a book or a scroll from a pile, what lay on it no longer floats in the air.

---

**Français**

### Changements
- Bibliothèque : les écrits d'une page s'appellent maintenant « Parchemins », comme ils apparaissent sur les étagères.

### Corrections
- Bibliothèque : quand vous prenez un livre ou un parchemin dans une pile, ce qui était posé dessus ne flotte plus en l'air.

## 1.13.0

**English**

### New
- The library. Every book, letter and note you open is kept whole, to read again from start to end. Open it with a right-click on the minimap button, a key binding, the options, or /storytale library.
  - The game's real 3D models: books standing on the shelves, some leaning or lying in piles, scrolls in small piles, and the book you last read closed on a lectern. Books light up under the mouse, like in the world.
  - Click a book to put it on the lectern; click the lectern to read it in Storytale's usual book.
  - Search, filters (books, letters), A-Z or recent order, and pages of shelves. Only the rows in use are shown.
  - Per character, or shared by all your characters (option). With Spoken Readables, each book is complete from the first page, books you read before are added, and an option shows every book, even those not found yet.
  - Without background (default), every piece moves and resizes on its own while windows are unlocked; with a background, the whole library moves as one.
  - Books not found yet (with "Show every book") are half transparent.
  - Can be turned off completely in the options.
  - Spoken doesn't read the library's books aloud yet: coming in a future update.
- Option pages no longer scroll past their content.

---

**Français**

### Nouveautés
- La bibliothèque. Chaque livre, lettre ou note que vous ouvrez y est gardé en entier, à relire du début à la fin. Elle s'ouvre par un clic droit sur le bouton de la mini-carte, un raccourci, les options, ou /storytale library.
  - Les vrais modèles 3D du jeu : livres debout sur les étagères, certains penchés ou couchés en piles, parchemins en petites piles, et le dernier livre lu fermé sur un pupitre. Les livres s'éclairent sous la souris, comme dans le monde.
  - Un clic pose un livre sur le pupitre ; un clic sur le pupitre l'ouvre dans le livre habituel de Storytale.
  - Recherche, filtres (livres, lettres), ordre A-Z ou récent, et pages d'étagères. Seules les rangées utilisées s'affichent.
  - Par personnage, ou commune à tous vos personnages (option). Avec Spoken Readables, chaque livre est complet dès la première page, les livres déjà lus sont ajoutés, et une option montre tous les livres, même ceux pas encore trouvés.
  - Sans fond (par défaut), chaque élément se déplace et se redimensionne seul quand les fenêtres sont déverrouillées ; avec un fond, toute la bibliothèque se déplace d'un bloc.
  - Les livres pas encore trouvés (avec « Tous les livres ») sont à demi transparents.
  - Peut être désactivée complètement dans les options.
  - Spoken ne lit pas encore à voix haute les livres de la bibliothèque : ce sera pour une prochaine mise à jour.
- Les pages d'options ne défilent plus au-delà de leur contenu.

## 1.12.0

**English**

### New
- Text display option: Manual advance. The text is shown whole, without highlighting, and stays until you turn it, like a book: left-click the bubble or use "Text: next", right-click or "Text: previous" to go back. Both can be bound to a key or a gamepad button (Key Bindings > AddOns > Storytale). For now the voice is off in this mode: Spoken can't yet resume a line in the middle.
- Hide UI: new "Keep visible" choices (chat, minimap, unit frames, action bars, buffs, names, quest tracker), none ticked by default.

### Changed
- Hide UI now also hides the names above characters, other nameplates, the minimap with its buttons and addon icons (Questie...). Hidden frames are really removed, so nothing stays under the mouse. Everything comes back at the end, at once in combat, and after a crash or a disconnect. Works with ElvUI, GW2 UI, Bartender, Dominos, Chattynator and more; what another addon hides stays hidden.
- The font you choose now applies to every bubble, the game's bubbles included, right away.
- Bubble sync now uses Spoken's public API.

### Fixed
- Dialogue wheel: the choices no longer tremble while zooming.
- Changing theme or font during a dialogue now always updates the bubble.

---

**Français**

### Nouveautés
- Option d'affichage du texte : Avance manuelle. Le texte s'affiche en entier, sans surlignage, et reste jusqu'à ce que vous le tourniez, comme un livre : clic gauche sur la bulle ou « Texte : suite », clic droit ou « Texte : précédent » pour revenir. Les deux s'assignent à une touche ou à un bouton de manette (Raccourcis > AddOns > Storytale). Pour l'instant, la voix est coupée dans ce mode : Spoken ne sait pas encore reprendre une réplique au milieu.
- Cacher l'interface : nouvelles cases « Garder visibles » (discussion, mini-carte, portraits, barres d'action, effets, noms, suivi des quêtes), aucune cochée par défaut.

### Changements
- Cacher l'interface cache aussi les noms au-dessus des personnages, les autres barres de nom, la mini-carte avec ses boutons et les icônes d'addons (Questie...). Les éléments cachés sont vraiment retirés : plus rien sous la souris. Tout revient à la fin, tout de suite en combat, et après un plantage ou une déconnexion. Compatible ElvUI, GW2 UI, Bartender, Dominos, Chattynator et d'autres ; ce qu'un autre addon cache reste caché.
- La police choisie s'applique maintenant à toutes les bulles, celles du jeu comprises, tout de suite.
- La synchro des bulles passe par l'API publique de Spoken.

### Corrections
- Roue de dialogue : les choix ne tremblent plus pendant le zoom.
- Changer de thème ou de police pendant un dialogue met toujours la bulle à jour.

## 1.11.5

**English**

### Changed
- Quest preview: rewards your character cannot use (armour type, weapon, class, level) now have a red icon, like in the game's quest window, and a dimmed name, so you can tell at a glance what is useless to you. Thanks to the player who reported it!

---

**Français**

### Changements
- Aperçu des quêtes : les récompenses que votre personnage ne peut pas utiliser (type d'armure, arme, classe, niveau) ont maintenant l'icône en rouge, comme dans la fenêtre de quête du jeu, et le nom pâli : on voit d'un coup d'œil ce qui ne sert à rien. Merci au joueur qui l'a signalé !

## 1.11.4

**English**

### New
- GW2 UI theme (listed when GW2 UI is installed, after Amber): the NPC's bubble, the wheel choices and Spoken's player use GW2 UI's own bubbles, so Storytale's dialogues look like the bubbles of the NPCs around. The NPC's name sits above the bubble and the text is centered, like theirs. Without GW2 UI, the theme keeps a look of its own in the same spirit.

### Changed
- Immersion: when it is enabled together with Storytale, a line in the chat explains that both addons show the dialogues and that one of the two should be disabled.

### Fixed
- Dialogue wheel: the choices are now spaced by a whole number of screen pixels, so their thin edges no longer shimmer while the wheel follows the NPC (zooming, scrolling).

---

**Français**

### Nouveautés
- Thème GW2 UI (proposé quand GW2 UI est installé, après Ambre) : la bulle du PNJ, les choix de la roue et le lecteur de Spoken prennent les bulles de GW2 UI, pour que les dialogues de Storytale ressemblent aux bulles des PNJ autour. Le nom du PNJ s'affiche au-dessus de la bulle et le texte est centré, comme chez GW2 UI. Sans GW2 UI, le thème garde un dessin à lui, dans le même esprit.

### Changements
- Immersion : s'il est activé en même temps que Storytale, une ligne dans le chat explique que les deux addons affichent les dialogues et qu'il faut désactiver l'un des deux.

### Corrections
- Roue de dialogue : les choix sont maintenant espacés d'un nombre entier de pixels de l'écran, leurs bords fins ne scintillent plus quand la roue suit le PNJ (zoom, défilement).

## 1.11.3

**English**

### Fixed
- GW2 UI compatibility: no need to turn off GW2 UI's immersive questing anymore. While Storytale shows a dialogue, GW2 UI's full-screen quest view stays closed (it no longer flashes for an instant when a quest opens), and its 3D portrait on the dialogue window is hidden, then comes back afterwards.

---

**Français**

### Corrections
- Compatibilité avec GW2 UI : plus besoin de désactiver l'immersion des quêtes de GW2 UI. Tant que Storytale affiche un dialogue, la vue de quête plein écran de GW2 UI reste fermée (elle n'apparaît plus un instant à l'ouverture d'une quête), et son portrait 3D sur la fenêtre de dialogue est caché, puis revient ensuite.

## 1.11.2

**English**

### Fixed
- Profiles: switching to a profile with the Custom theme now shows that profile's own colours straight away (it showed the previous profile's colours until the theme was picked again).

---

**Français**

### Corrections
- Profils : en passant à un profil avec le thème Personnalisé, ses propres couleurs s'affichent tout de suite (on voyait celles du profil précédent jusqu'à ce qu'on resélectionne le thème).

## 1.11.1

**English**

### Fixed
- Profiles: each profile now keeps its own Custom colours. They used to be shared by every profile, so switching profiles could show another profile's Custom theme. Saved custom themes stay shared.

---

**Français**

### Corrections
- Profils : chaque profil garde maintenant ses propres couleurs Personnalisé. Elles étaient communes à tous les profils, si bien qu'en changeant de profil on pouvait retrouver le thème Personnalisé d'un autre. Les thèmes perso enregistrés restent communs.

## 1.11.0

**English**

### New
- Keys 1-9 (and the numpad) pick a choice directly while you talk to an NPC, like in DialogueUI. Each choice shows its number, in a soft shade of the theme's text colour. The keys go back to your action bars as soon as the conversation ends. Turn it off in Options > Keys and gamepad. (No numbers with a gamepad or in books.)
- Sub-options: "Numbers follow the scrolling (long lists)" (city guards and other long lists: the choices you see are always numbered 1 to 7; on by default, it only changes lists of more than 7 choices) and a "Number intensity" slider (darker or brighter numbers, up to the full text colour).

### Fixed
- Font and text size now apply live with a conversation open: the bubble, its text and the choices change at once.
- "Hide UI while talking or reading" and the Cinematic theme now apply live too, with a conversation open.
- Bubble tails: the inside of the tail now matches the bubble's background (no lighter patch under the bubble on Custom, Folio, Gilded Vellum and Old Parchment).
- The minimap button stays where you put it: Defaults and profile changes no longer move it, and it fits in with minimap addons that arrange buttons (such as OpenMap - MiniMap).

---

**Français**

### Nouveautés
- Les touches 1 à 9 (et le pavé numérique) choisissent directement une réponse pendant que vous parlez à un PNJ, comme dans DialogueUI. Chaque choix affiche son numéro, dans une teinte adoucie de la couleur du texte du thème. Les touches reviennent à vos barres d'action dès la fin de la conversation. Option à décocher dans Options > Touches et manette. (Pas de numéros à la manette ni dans les livres.)
- Sous-options : « Numéros qui suivent le défilement (longues listes) » (gardes et autres longues listes : les choix visibles sont toujours numérotés de 1 à 7 ; cochée par défaut, elle ne change que les listes de plus de 7 choix) et un curseur « Intensité des numéros » (numéros plus sombres ou plus clairs, jusqu'à la couleur du texte).

### Corrections
- La police et la taille du texte s'appliquent en direct pendant une conversation : la bulle, son texte et les choix changent aussitôt.
- « Cacher l'interface en dialogue et en lecture » et le thème Cinématique s'appliquent aussi en direct pendant une conversation.
- Pointes des bulles : l'intérieur de la pointe a maintenant la couleur du fond de la bulle (plus de tache plus claire sous la bulle avec Personnalisé, Folio, Vélin doré et Parchemin ancien).
- Le bouton de la mini-carte reste là où vous l'avez mis : ni « Par défaut » ni un changement de profil ne le déplacent plus, et il s'accorde avec les addons de mini-carte qui rangent les boutons (comme OpenMap - MiniMap).

## 1.10.1

**English**

### Improved
- Options: "Voice follows my pages" and "Stop the voice when closing a book" moved to the books page, under "Follow Spoken's voice". They are greyed out without Spoken, or when Blizzard or DialogueUI shows the books and plaques.
- Options: "Bubble display" (Typewriter / Whole page) moved to the General page, under the text sizes: it works with or without a voice, so it is no longer greyed out without Spoken.
- Options: "Hide UI while talking or reading" and the minimap button have their own "Interface" section at the bottom of the General page. The keys page points to the Bubble / Spoken key (on the Spoken page). The "Bubble above the NPC" tooltip says which themes are always bubbles.

---

**Français**

### Améliorations
- Options : « La voix suit mes pages » et « Couper la voix en fermant un livre » passent dans la page des livres, sous « Suivre la voix de Spoken ». Elles sont grisées sans Spoken, ou quand Blizzard ou DialogueUI affichent les livres et les plaques.
- Options : « Affichage de la bulle » (Écriture progressive / Page entière) passe dans la page Général, sous les tailles de texte : il marche avec ou sans voix, il n'est donc plus grisé sans Spoken.
- Options : « Cacher l'interface en dialogue et en lecture » et le bouton de la mini-carte ont leur propre section « Interface » en bas de la page Général. La page des touches indique où trouver la touche Bulle / Spoken (page Spoken). L'infobulle de « Bulle au-dessus du PNJ » dit quels thèmes restent toujours en bulle.

## 1.10.0

**English**

### New
- Options in their own window: the same pages with theme previews, one tab per page, and full gamepad support (D-pad to move, A to select, B to close, L1 / R1 to change tab). Open it with /storytale, the minimap button, a key (Keybindings > AddOns > Storytale), or the "Open Storytale options" button in the game's options menu. Click the minimap button again to close it.
- Keyboard and mouse: the game keeps all your keys while the options are open (move, jump, cast); only Escape closes the window.
- Themes apply live: click a theme with a conversation open and the bubble, its text and the choices change at once.
- New theme "Azeroth NPC Bubble": the game's bubble with the pale yellow text of talking NPCs. The original "Azeroth Bubble" keeps its white text.
- The window takes the colours of your theme (and of your Custom colours), with a little cat.
- "Hide UI while talking or reading" and the Cinematic theme also hide chat addons such as Chattynator.

### Fixed
- Gamepad: closing the game's options no longer triggers an "Interface action failed" error.
- Bubble tails: filled to their outline (no more see-through tail on the dark themes), joined to the bubble on every theme, redrawn on Folio and Night Folio, back to the game's look on Azeroth Bubble.
- No more lighter band above the tail on parchment themes (Gilded Vellum, Arcane, Sylvan).
- Bubbles no longer grow a line too tall for a moment when a page changes, and no longer flash empty between two pages.
- Gamepad: L1 / R1 alone no longer zoom the camera.
- Books options: "Follow Spoken's voice" and "Page-turn animation and sound" are greyed out when books and plaques are shown by Blizzard or DialogueUI (they only apply to Storytale's books).

---

**Français**

### Nouveautés
- Les options dans leur propre fenêtre : les mêmes pages avec l'aperçu des thèmes, un onglet par page, et la manette partout (croix pour se déplacer, A pour valider, B pour fermer, L1 / R1 pour changer d'onglet). On l'ouvre avec /storytale, le bouton de la mini-carte, une touche (Raccourcis > AddOns > Storytale) ou le bouton « Ouvrir les options Storytale » du menu d'options du jeu. Un second clic sur le bouton de la mini-carte la referme.
- Clavier et souris : le jeu garde toutes vos touches pendant les options (se déplacer, sauter, lancer des sorts) ; seule Échap ferme la fenêtre.
- Les thèmes s'appliquent en direct : cliquez sur un thème pendant une conversation, la bulle, son texte et les choix changent aussitôt.
- Nouveau thème « Bulle d'Azeroth (PNJ) » : la bulle du jeu avec le texte jaune pâle des PNJ qui parlent. La « Bulle d'Azeroth » d'origine garde son texte blanc.
- La fenêtre prend les couleurs de votre thème (et de vos couleurs Personnalisé), avec un petit chat.
- « Cacher l'interface en dialogue et en lecture » et le thème Cinématique cachent aussi les addons de chat comme Chattynator.

### Corrections
- Manette : fermer les options du jeu ne provoque plus d'erreur « Interface action failed ».
- Pointes des bulles : remplies jusqu'à leur contour (plus de pointe transparente sur les thèmes sombres), raccordées à la bulle sur tous les thèmes, redessinées sur Folio et Folio nocturne, de retour à l'allure du jeu sur la Bulle d'Azeroth.
- Plus de bande plus claire au-dessus de la pointe sur les thèmes parchemin (Vélin doré, Arcanes, Sylvain).
- Les bulles ne grandissent plus d'une ligne un instant au changement de page, et ne clignotent plus à vide entre deux pages.
- Manette : L1 / R1 seuls ne zooment plus la caméra.
- Options des livres : « Suivre la voix de Spoken » et « Animation et son des pages » sont grisées quand les livres et les plaques sont affichés par Blizzard ou DialogueUI (elles ne concernent que les livres de Storytale).

## 1.9.1

**English**

### Improved
- Bubbles: the typewriter writing is now fully smooth. Storytale draws its own fade instead of the game's, which froze for a moment after each pause of the voice (e.g. "one may find…"). Same look, no more stutter.
- Bubbles follow the voices more closely (steadier pace, pauses only on punctuation).
- "Highlight the word being read" works with the typewriter writing too.
- Bubbles fit their text exactly: no more empty space at the bottom.
- Without a voice, the bubble writes a bit slower (20 letters per second), easier to read.
- Open book: the page number shows as "(page/?)" until the last page is reached, then "(page/total)".

### Fixed
- Long books (e.g. "Translated Tale of I'lalai") no longer make the game lag, when reading or turning pages.
- A copy of the book no longer flashes for a moment when turning some pages.
- Library books no longer turn into troll steles (e.g. "Empires' Fall", which shares its title with a Zul'Gurub stele), and the stele look no longer sticks to the next books.
- A book no longer follows the last NPC you talked to: it stays in place when moving the camera, keeps its size and can be dragged again.
- A book reopened by the game while reading keeps its look and place.

---

**Français**

### Améliorations
- Bulles : l'écriture progressive est maintenant parfaitement fluide. Storytale dessine son propre fondu au lieu de celui du jeu, qui se figeait un instant après chaque pause de la voix (ex. « one may find… »). Même rendu, plus d'à-coups.
- Les bulles suivent mieux les voix (rythme plus régulier, arrêts seulement à la ponctuation).
- « Surligner le mot lu » fonctionne aussi avec l'écriture progressive.
- Les bulles s'ajustent exactement à leur texte : plus d'espace vide en bas.
- Sans voix, la bulle écrit un peu moins vite (20 lettres par seconde), plus agréable à lire.
- Livre ouvert : le numéro de page s'affiche « (page/?) » tant que la dernière page n'est pas atteinte, puis « (page/total) ».

### Corrections
- Les longs livres (ex. « Translated Tale of I'lalai ») ne font plus ramer le jeu, à la lecture comme en tournant les pages.
- Une copie du livre n'apparaît plus un instant en tournant certaines pages.
- Les livres de bibliothèque ne deviennent plus des stèles trolles (ex. « Empires' Fall », qui porte le même titre qu'une stèle de Zul'Gurub), et l'allure de stèle ne reste plus sur les livres suivants.
- Un livre ne suit plus le dernier PNJ à qui on a parlé : il reste en place quand on bouge la caméra, garde sa taille et se déplace de nouveau.
- Un livre rouvert par le jeu pendant la lecture garde son allure et sa place.

## 1.9.0

**English**

### New
- Voices without word timings now get them: about 2,000 English quest and gossip lines from Spoken, measured on the recordings. The bubble follows these voices word for word and waits during their pauses.
- "Highlight the word being read" option: in the bubble, the word the voice is saying is coloured, like in Spoken's window (off by default; needs "Highlight Words" in Spoken's options).
- "Bubble display" option while a voice reads: typewriter (default) or whole page, with the word being read coloured, like Spoken's narrator.
- Custom theme: colour of the word read in the bubble (shown when Spoken is installed; right-click for automatic).

### Improved
- Voices without word timings: the bubble's pace and pauses (commas, sentences, paragraphs) were tuned on about 20,000 Spoken lines.
- Page turns in the bubble: the next page appears at once, with its first word already highlighted.

### Fixed
- Gamepad: opening Storytale's options no longer blocks spells, targeting and talking to NPCs ("Interface action failed"). A rarer case after some gamepad conversations remains and will be fixed in a later version.
- With the same NPC, the choices move to the right place when the next dialogue page has fewer of them (e.g. city guards: "Goodbye" no longer stays at the bottom after choosing a place).

---

**Français**

### Nouveautés
- Les voix sans minutage des mots en ont maintenant un : environ 2 000 répliques anglaises de quêtes et de dialogues de Spoken, mesurées sur les enregistrements. La bulle suit ces voix mot à mot et attend pendant leurs pauses.
- Option « Surligner le mot lu » : dans la bulle, le mot que dit la voix est mis en couleur, comme dans la fenêtre de Spoken (désactivée par défaut ; nécessite « Highlight Words » dans les options de Spoken).
- Option « Affichage de la bulle » pendant une voix : écriture progressive (par défaut) ou page entière, avec le mot lu en couleur, comme le narrateur de Spoken.
- Thème personnalisé : couleur du mot lu dans la bulle (visible quand Spoken est installé ; clic droit pour l'automatique).

### Améliorations
- Voix sans minutage des mots : le rythme et les pauses de la bulle (virgules, phrases, paragraphes) ont été réglés sur environ 20 000 répliques de Spoken.
- Changement de page dans la bulle : la page suivante apparaît tout de suite, avec son premier mot déjà surligné.

### Corrections
- Manette : ouvrir les options de Storytale ne bloque plus les sorts, le ciblage ni la parole aux PNJ (« Interface action failed »). Un cas plus rare, après certaines conversations à la manette, reste à corriger dans une prochaine version.
- Avec un même PNJ, les choix se replacent quand la page de dialogue suivante en a moins (ex. gardes de ville : « Goodbye » ne reste plus en bas après avoir choisi un lieu).

## 1.8.2

**English**

### Fixed
- Talking to an NPC again after walking away from a quest: the bubble shows the NPC's greeting again instead of the quest text.
- Coming back while the voice is still reading the quest: the bubble keeps the quest text and joins the voice where it is, instead of starting over or showing the greeting.
- Once the voice has finished the quest and reads the NPC's greeting, the bubble shows the greeting too.
- Resetting the "quest preview width" and "already read" options now works.

---

**Français**

### Corrections
- Reparler à un PNJ après s'être éloigné d'une quête : la bulle affiche de nouveau la salutation du PNJ au lieu du texte de la quête.
- Revenir pendant que la voix lit encore la quête : la bulle garde le texte de la quête et reprend là où en est la voix, au lieu de repartir du début ou d'afficher la salutation.
- Quand la voix a fini la quête et lit la salutation du PNJ, la bulle affiche aussi la salutation.
- La remise à zéro des options « largeur de l'aperçu de quête » et « déjà lu » fonctionne de nouveau.

## 1.8.1

**English**

### Improved
- With Spoken, the bubble now follows the narrator much more closely: it pauses where the voice pauses (commas, sentences, paragraphs) and waits for the voice before turning to the next page.
- When a Spoken voice provides word timings, the bubble follows it word for word.
- The bubble starts writing smoothly as the voice begins, with no frozen first word.

### Fixed
- Gamepad: the wheel and bubble stay on the NPC when picking a quest from a quest list.

---

**Français**

### Améliorations
- Avec Spoken, la bulle suit le narrateur de bien plus près : elle marque les mêmes pauses que la voix (virgules, phrases, paragraphes) et attend la voix avant de passer à la page suivante.
- Quand une voix de Spoken fournit la durée de chaque mot, la bulle la suit mot par mot.
- La bulle commence à écrire en douceur dès que la voix démarre, sans premier mot figé.

### Corrections
- Manette : la roue et la bulle restent sur le PNJ quand on choisit une quête dans une liste de quêtes.

## 1.8.0

**English**

### New
- Options sorted into pages (Storytale, Books, Placement, Keys and gamepad, Spoken, Profiles), with a search across all of them.
- A "Defaults" button on each page resets only that page. Profiles and defaults apply at once, without reloading the interface.
- Gamepad: hold L1 + R1 and use the right stick to zoom during a conversation.

### Improved
- Shorter option labels, with details in their tooltips.
- The options can be browsed row by row with a gamepad.
- The bubble appears with its first letter: never empty, never showing the whole text first.

### Fixed
- Gamepad: the wheel and bubble stay on the NPC when a quest opens after a conversation.
- Gamepad: no more brief camera freezes during conversations.
- Gamepad: the chat no longer keeps the interface selected during a conversation.
- The bubble comes back if the game hides it during a conversation.

---

**Français**

### Nouveautés
- Options rangées en pages (Storytale, Livres, Placement, Touches et manette, Spoken, Profils), avec une recherche sur toutes les pages.
- Un bouton "Par défaut" sur chaque page ne remet que cette page. Les profils et les remises par défaut s'appliquent tout de suite, sans recharger l'interface.
- Manette : maintenez L1 + R1 et utilisez le stick droit pour zoomer pendant une conversation.

### Améliorations
- Libellés des options plus courts, avec les détails dans leurs infobulles.
- Les options se parcourent ligne par ligne à la manette.
- La bulle apparaît avec sa première lettre : jamais vide, jamais avec tout le texte d'abord.

### Corrections
- Manette : la roue et la bulle restent sur le PNJ quand une quête s'ouvre après une conversation.
- Manette : plus de petits blocages de la caméra pendant les conversations.
- Manette : la discussion ne garde plus l'interface sélectionnée pendant une conversation.
- La bulle revient si le jeu la cache pendant une conversation.

## 1.7.0

**English**

### New
- Option profiles: one per character if you like, with new, copy and delete. Read books and heard lines are shared by all profiles.
- A "Default options" button at the top of the options, and a way back to your profile.
- Engraved texts (tombstones, monuments, plaques, troll steles) now show on stone even without Spoken Readables.

### Improved
- Tall troll tablets repeat their glyphs instead of stretching them.
- No more line under the title of plaques, steles and tablets.

### Fixed
- With Spoken, the bubble text no longer runs ahead of the voice.
- With Spoken, handing in a quest no longer skips what the NPC says.
- The bubble no longer stops following NPCs until a /reload.

---

**Français**

### Nouveautés
- Profils d'options : un par personnage si vous voulez, avec nouveau, copier et supprimer. Les livres lus et les répliques entendues sont communs à tous les profils.
- Un bouton "Options par défaut" en haut des options, et de quoi revenir à votre profil.
- Les textes gravés (tombes, monuments, plaques, stèles trolles) s'affichent sur pierre même sans Spoken Readables.

### Améliorations
- Les grandes tablettes trolles répètent leurs glyphes au lieu de les étirer.
- Plus de trait sous le titre des plaques, stèles et tablettes.

### Corrections
- Avec Spoken, le texte de la bulle ne prend plus d'avance sur la voix.
- Avec Spoken, rendre une quête ne saute plus ce que dit le PNJ.
- La bulle ne cesse plus de suivre les PNJ jusqu'au /reload.

## 1.6.9

**English**

### Improved
- Type /storytale to open the options.

### Fixed
- Picking another line of the same NPC in Spoken's reading queue now plays it.
- The reading queue works with a gamepad again.
- No more empty Spoken window when you open an NPC's second quest.

---

**Français**

### Améliorations
- Tapez /storytale pour ouvrir les options.

### Corrections
- Choisir une autre réplique du même PNJ dans la file de lecture de Spoken la fait bien entendre.
- La file de lecture marche de nouveau à la manette.
- Plus de fenêtre Spoken vide quand on ouvre la deuxième quête d'un PNJ.

## 1.6.8

**English**

### New
- Khadgar's text in Dalaran now shows on its round stone stele.
- The options menu works with a gamepad.

### Improved
- With a gamepad, Y lights the bookmark ribbon (or the symbol on plaques) while its menu is open.
- Spoken's reading queue lists each NPC line on its own, so you can play or remove just one.

### Fixed
- Storytale no longer blocks the game's gamepad navigation ("Interface action failed because of an AddOn").
- No more empty Spoken window flashing when you open a quest.
- Talking to an NPC again plays their greeting, even when an older copy was waiting in the queue.
- Tooltips no longer flicker with a gamepad, stay at the mouse, stretch across the screen or flash on the left.

---

**Français**

### Nouveautés
- Le texte de Khadgar à Dalaran s'affiche sur sa stèle ronde en pierre.
- Le menu des options marche à la manette.

### Améliorations
- À la manette, Y allume le ruban (ou le symbole des plaques) tant que son menu est ouvert.
- La file de lecture de Spoken montre chaque réplique d'un PNJ séparément : on peut en écouter ou en retirer une seule.

### Corrections
- Storytale ne bloque plus la navigation manette du jeu ("Interface action failed because of an AddOn").
- Plus de fenêtre Spoken vide qui apparaît un instant à l'ouverture d'une quête.
- Reparler à un PNJ fait bien entendre sa salutation, même si une ancienne copie attendait dans la file.
- Les infobulles ne scintillent plus à la manette, ne restent plus à la souris, ne s'étirent plus et n'apparaissent plus à gauche de l'écran.

## 1.6.7

**English**

### New
- Troll tablets now get their own carved stone stele.

### Improved
- Quest text is easier to read on light themes.
- A slimmer, quieter scroll bar for the dialogue wheel.
- Spoken's highlighted word is now visible on light pages and plaques.

### Fixed
- Starting a fight with a book open no longer pops up the game's own window.
- Some plaques showed bits of code instead of their text.

---

**Français**

### Nouveautés
- Les tablettes trolles ont maintenant leur propre stèle de pierre gravée.

### Améliorations
- Le texte des quêtes se lit mieux sur les thèmes clairs.
- Une barre de défilement plus fine et plus discrète pour la roue.
- Le mot lu par Spoken se voit enfin sur les pages et plaques claires.

### Corrections
- Entrer en combat avec un livre ouvert ne fait plus apparaître la fenêtre du jeu.
- Certaines plaques affichaient des bouts de code au lieu de leur texte.

## 1.6.6

**English**

### Fixed
- Quest icons in the wheel are sharp again (some looked like a blur of pixels).
- A quest you just accepted no longer shows up as available when you talk to the NPC again.

---

**Français**

### Corrections
- Les icônes de quête de la roue sont de nouveau nettes (certaines ressemblaient à un amas de pixels).
- Une quête qu'on vient d'accepter n'apparaît plus comme disponible quand on reparle au PNJ.

## 1.6.5

**English**

### Fixed
- Gamepad: picking a quest reward no longer hands in the quest. Like Blizzard's controls, A picks the reward, then a second A on Complete Quest hands it in.

---

**Français**

### Corrections
- Manette : choisir une récompense ne rend plus la quête. Comme chez Blizzard, A choisit la récompense, puis un second A sur Terminer la quête la rend.

## 1.6.4

**English**

### New
- Spoken's place pictures now show in its small window, in every Storytale theme. Options to hide them or keep their painted paper edge.
- A minimap button to open the options (can be hidden).

### Improved
- Gamepad: rings, trinkets and one-hand weapons are compared with both items you wear.

---

**Français**

### Nouveautés
- Les illustrations des lieux de Spoken s'affichent dans sa petite fenêtre, avec tous les thèmes de Storytale. Options pour les masquer ou garder leur bord de papier peint.
- Un bouton sur la mini-carte pour ouvrir les options (masquable).

### Améliorations
- Manette : bagues, bijoux et armes à une main sont comparés aux deux objets que vous portez.

## 1.6.3

**English**

### Improved
- Gamepad: in a quest, left and right on the D-pad go through the items and rewards, with their full tooltip and comparison, just like with the mouse. Thanks to the player who reported it!

---

**Français**

### Améliorations
- Manette : dans une quête, gauche et droite sur la croix parcourent les objets et récompenses, avec leur fiche complète et la comparaison, comme à la souris. Merci au joueur qui l'a signalé !

## 1.6.2

**English**

### New
- New option: hide the game interface while you talk to an NPC or read a book. Off by default, and nothing is hidden in combat. Thanks to the player who suggested it!

---

**Français**

### Nouveautés
- Nouvelle option : cacher l'interface du jeu pendant les dialogues et les livres. Désactivée par défaut, et rien n'est caché en combat. Merci au joueur qui l'a proposée !

## 1.6.1

**English**

### Fixed
- Gamepad: you can loot again (the loot window lost the gamepad right after opening).

---

**Français**

### Corrections
- Manette : on peut de nouveau ramasser le butin (la fenêtre de butin perdait la manette à l'ouverture).

## 1.6.0

**English**

### New
- Custom theme: pick your own colors, save them under a name and switch between them in one click. Shared by all your characters.
- `/storytale lag` to tell a slow server from an addon problem.

### Improved
- The bubble / Spoken button now shows a book, so it can't be mistaken for Spoken's mute button.
- Spoken Quests' new buttons no longer float on screen while the wheel is open.

### Fixed
- Some settings were forgotten at every logout. They are now saved (settings lost before this update need to be set once more).

Note: restart the game after this update.

---

**Français**

### Nouveautés
- Thème personnalisé : choisissez vos couleurs, enregistrez-les sous un nom et passez de l'une à l'autre en un clic. Partagé par tous vos personnages.
- `/storytale lag` pour savoir si la lenteur vient du serveur ou de l'addon.

### Améliorations
- Le bouton bulle / Spoken affiche maintenant un livre, pour ne plus le confondre avec le bouton « couper » de Spoken.
- Les nouveaux boutons de Spoken Quests ne flottent plus à l'écran quand la roue est ouverte.

### Corrections
- Certains réglages étaient oubliés à chaque déconnexion. Ils sont maintenant sauvegardés (ceux perdus avant cette mise à jour sont à refaire une fois).

Note : relancez le jeu après cette mise à jour.

## 1.5.6

**English**

- Storytale now has its own icon in the AddOns list.
- "Reset all options" now also resets the Spoken player and book skins.

Note: restart the game after this update.

---

**Français**

- Storytale a maintenant sa propre icône dans la liste des AddOns.
- « Réinitialiser toutes les options » remet aussi à zéro le lecteur Spoken et l'habillage des livres.

Note : relancez le jeu après cette mise à jour.

## 1.5.5

**English**

### New
- DialogueUI is no longer needed: Spoken's small player can look like a card next to the NPC, with their portrait.
- Spoken's player follows your theme, with a separate look for NPCs, books, plaques and zone narration.
- Choose where the NPC's line shows: Storytale's bubble or Spoken's player, with an optional button to switch.

### Improved
- The opacity slider now applies to everything.
- Spoken's options are clearer.
- Gamepad: the list of choices wraps around, and left / right turn book pages.

### Fixed
- Gamepad camera getting stuck during conversations and books.
- A Lua error with some item tooltips, and a few leftovers of Spoken's hidden players.

Note: restart the game after this update.

---

**Français**

### Nouveautés
- DialogueUI n'est plus nécessaire : le petit lecteur de Spoken peut prendre l'allure d'une carte à côté du PNJ, avec son portrait.
- Le lecteur de Spoken suit votre thème, avec un habillage à part pour les PNJ, les livres, les plaques et la narration des zones.
- Choisissez où s'affiche la réplique du PNJ : bulle de Storytale ou lecteur de Spoken, avec un bouton facultatif pour basculer.

### Améliorations
- Le curseur d'opacité s'applique maintenant à tout.
- Les options de Spoken sont plus claires.
- Manette : la liste des choix fait le tour, et gauche / droite tournent les pages des livres.

### Corrections
- Caméra bloquée à la manette pendant les dialogues et les livres.
- Une erreur Lua sur certaines infobulles, et quelques restes des lecteurs cachés de Spoken.

Note : relancez le jeu après cette mise à jour.

## 1.5.4

**English**

### New
- Four gem themes: Emerald, Ruby, Sapphire and Amber.

Note: restart the game after this update.

---

**Français**

### Nouveautés
- Quatre thèmes pierres précieuses : Émeraude, Rubis, Saphir et Ambre.

Note : relancez le jeu après cette mise à jour.

## 1.5.3

**English**

### New
- New DialogueUI theme using DialogueUI's real parchment, with all the choices in Storytale's wheel.

### Fixed
- Books could not be moved when DialogueUI was installed.

Note: restart the game after this update.

---

**Français**

### Nouveautés
- Nouveau thème DialogueUI, qui utilise le vrai parchemin de DialogueUI, avec tous les choix dans la roue de Storytale.

### Corrections
- Les livres ne se déplaçaient plus quand DialogueUI était installé.

Note : relancez le jeu après cette mise à jour.

## 1.5.2

**English**

### New
- One-time gamepad hints for conversations, books and Spoken's player.
- DialogueUI's book gets Storytale's reading queue button.

### Improved
- Spoken's gamepad buttons also work during conversations and books.

### Fixed
- A few glitches with DialogueUI's parchment and the bookmark ribbon.

---

**Français**

### Nouveautés
- Des astuces manette, une seule fois, pour les dialogues, les livres et le lecteur de Spoken.
- Le livre de DialogueUI reçoit le bouton de file de lecture de Storytale.

### Améliorations
- Les boutons de Spoken à la manette marchent aussi pendant les dialogues et les livres.

### Corrections
- Quelques soucis avec le parchemin de DialogueUI et le ruban des livres.

## 1.5.1

**English**

### New
- A search bar in the options.
- Spoken's player has a sensible default place on screen.

### Fixed
- Gamepad: the right stick turns the camera again while a book is open.

---

**Français**

### Nouveautés
- Une barre de recherche dans les options.
- Le lecteur de Spoken a une place par défaut sensée à l'écran.

### Corrections
- Manette : le stick droit tourne de nouveau la caméra quand un livre est ouvert.

## 1.5.0

**English**

### New
- Gamepad support: D-pad to pick, A to confirm, B to close, and left / right to turn book pages.
- Control Spoken's player with the gamepad (Share to pause or skip, Share + Y for the reading queue).
- Lines that used to be cut now wait in the reading queue, so you can listen to them later.

---

**Français**

### Nouveautés
- Prise en charge de la manette : croix pour choisir, A pour valider, B pour fermer, et gauche / droite pour tourner les pages.
- Le lecteur de Spoken se pilote à la manette (Share pour pause ou passer, Share + Y pour la file de lecture).
- Les répliques qui étaient coupées attendent maintenant dans la file de lecture, pour les écouter plus tard.

## 1.4.0

**English**

### New
- Bookmarks: the book and the voice reopen at your page.
- Options so the voice follows the pages you turn, or stops when you close a book.

### Improved
- Muting the voice is remembered for the next books.

---

**Français**

### Nouveautés
- Marque-page : le livre et la voix se rouvrent à votre page.
- Options pour que la voix suive les pages que vous tournez, ou s'arrête quand vous fermez un livre.

### Améliorations
- La voix coupée le reste pour les livres suivants.

## 1.3.9

**English**

### New
- Words light up in books and plaques as Spoken reads them, and the page follows the voice.
- A page-turn animation and sound.
- Reading options right on the book: a ribbon, a scribe's signature or an engraving.
- `/storytale errors` to see if anything went wrong.

---

**Français**

### Nouveautés
- Les mots s'allument dans les livres et plaques pendant la lecture de Spoken, et la page suit la voix.
- Une animation et un bruit de page qui tourne.
- Les réglages de lecture directement sur le livre : un ruban, une signature de scribe ou une gravure.
- `/storytale errors` pour voir si quelque chose s'est mal passé.

## 1.3.8

**English**

### New
- Smart reading queue: Storytale decides who speaks first with Spoken. You can turn it off.

### Fixed
- Several cases where greetings or quest lines were skipped or waited too long.

---

**Français**

### Nouveautés
- File de lecture intelligente : Storytale décide qui parle en premier avec Spoken. Désactivable.

### Corrections
- Plusieurs cas où des salutations ou des répliques de quête étaient sautées ou attendaient trop.

## 1.3.7

**English**

### Fixed
- Quest lines are never cut, and Spoken's player no longer flickers when you close a conversation.

---

**Français**

### Corrections
- Les répliques de quête ne sont plus jamais coupées, et le lecteur de Spoken ne clignote plus à la fermeture d'un dialogue.

## 1.3.6

**English**

### New
- The quest preview fits its text, or you can size it yourself.
- Quest lines always play before greetings.
- Its own look for Spoken's zone narration window.

### Fixed
- An NPC could show the previous NPC's quest text.
- Item tooltips and reward clicks in the quest preview work again.

---

**Français**

### Nouveautés
- L'aperçu de quête s'adapte à son texte, ou se règle à la main.
- Les répliques de quête passent toujours avant les salutations.
- Un habillage à part pour la fenêtre de narration des zones de Spoken.

### Corrections
- Un PNJ pouvait afficher le texte de quête du précédent.
- Les infobulles et les clics sur les récompenses de l'aperçu de quête refonctionnent.

## 1.3.5

**English**

### New
- Book and plaque tooltips tell you whether you've read them.

### Improved
- A book you haven't heard in full keeps playing when you talk to an NPC.
- The wheel sits closer to the NPC and moves less.

---

**Français**

### Nouveautés
- L'infobulle des livres et plaques indique si vous les avez déjà lus.

### Améliorations
- Un livre pas encore écouté en entier continue quand vous parlez à un PNJ.
- La roue est plus proche du PNJ et bouge moins.

## 1.3.4

**English**

### Fixed
- The NPC's greeting no longer replaces the quest text while it is being read.

---

**Français**

### Corrections
- La salutation du PNJ ne remplace plus le texte de quête pendant sa lecture.

## 1.3.3

**English**

### Improved
- When an NPC has nothing to say, the bubble shows "..." instead of an error message.

---

**Français**

### Améliorations
- Quand un PNJ n'a rien à dire, la bulle affiche « ... » au lieu d'un message d'erreur.

## 1.3.2

**English**

### Improved
- Spoken's highlighted word matches each plaque's material.

### Fixed
- A long silence before an NPC spoke when a book was waiting in Spoken's queue.

---

**Français**

### Améliorations
- Le mot lu par Spoken est assorti à la matière de chaque plaque.

### Corrections
- Un long silence avant qu'un PNJ parle quand un livre attendait dans la file de Spoken.

## 1.3.1

**English**

### Fixed
- A book or plaque played later from Spoken's queue keeps its own look.

---

**Français**

### Corrections
- Un livre ou une plaque relancé plus tard depuis la file de Spoken garde son habillage.

## 1.3.0

**English**

### New
- Engraved plaques in stone, marble, bronze and silver.
- Choose which side of the NPC the wheel appears on.
- Plaques and single pages can be resized.

---

**Français**

### Nouveautés
- Des plaques gravées en pierre, marbre, bronze et argent.
- Choisissez de quel côté du PNJ s'affiche la roue.
- Les plaques et pages seules se redimensionnent.

## 1.2.0

**English**

### New
- Choice text size option.
- A button to reset all options.

### Improved
- Clearer options, better defaults, and a new speech-bubble icon.

---

**Français**

### Nouveautés
- Option de taille du texte des choix.
- Un bouton pour réinitialiser toutes les options.

### Améliorations
- Des options plus claires, de meilleurs réglages par défaut et une nouvelle icône en forme de bulle.

## 1.1.0

**English**

### New
- Two new themes: Folio and Night Folio.

### Improved
- A nicer scroll bar that matches the theme.

---

**Français**

### Nouveautés
- Deux nouveaux thèmes : Folio et Folio nocturne.

### Améliorations
- Une barre de défilement plus jolie, assortie au thème.

## 1.0.0

**English**

First release of Storytale (formerly DialogueWheelE).

- A dialogue wheel next to the NPC, and their words in a speech bubble above their head.
- A quest preview with objectives and rewards.
- Books, letters and plaques shown as an illustrated book or a single page.
- More than 12 themes.
- Works alone, or with DialogueUI and Spoken. Every game language.

Coming from DialogueWheelE: delete the old `DialogueWheelE` folder. To keep your settings, with the game closed, rename `DialogueWheelE.lua` to `Storytale.lua` in `WTF\Account\<your account>\SavedVariables`.

---

**Français**

Première version de Storytale (anciennement DialogueWheelE).

- Une roue de choix à côté du PNJ, et ses paroles dans une bulle au-dessus de sa tête.
- Un aperçu des quêtes avec objectifs et récompenses.
- Livres, lettres et plaques en livre illustré ou en page seule.
- Plus de 12 thèmes.
- Fonctionne seul, ou avec DialogueUI et Spoken. Toutes les langues du jeu.

Vous aviez DialogueWheelE : supprimez l'ancien dossier `DialogueWheelE`. Pour garder vos réglages, jeu fermé, renommez `DialogueWheelE.lua` en `Storytale.lua` dans `WTF\Account\<votre compte>\SavedVariables`.
