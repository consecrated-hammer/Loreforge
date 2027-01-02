local addonName, ns = ...

-- Highlights for HammerCore's What's new page, newest first. Every
-- CurseForge release gets an entry, fixes included; HammerCore's
-- tools/whatsnew_check.py fails the release without one. A `page` adds a
-- link to that settings page.
ns.WHATS_NEW = {
    { version = "1.9.0", date = "2027-01-02", items = {
        { title = "Hall of Fame, with company", text = "See how your bests stack up against other Loreforge players in your party and guild. Change who sees yours under Interface > Sharing.", kind = "new", page = "Interface" },
        { title = "Share anything", text = "Right-click a record or a past game, or click its share icon, to post it to party or guild chat.", kind = "new" },
        { title = "A fuller History", text = "Flights, campfires, streaks and every other solo game are saved too, along with the ones that got away.", kind = "improved", page = "Games and records" },
        { title = "Sharing fixed", text = "The streak share menu opens again, and other players' streaks show up in chat.", kind = "fix" },
    } },
    { version = "1.8.0", date = "2027-01-01", items = {
        { title = "Streaks to 100", text = "The streak badge has ten looks now, all the way to 100 in a row. Your saved best gets its look too.", kind = "new" },
        { title = "Share a streak", text = "Click the badge, your best streak in the Hall of Fame, or Share after a game to post it to party or guild chat.", kind = "new" },
        { title = "Friendly rivalry", text = "You and other Loreforge players in your party and guild see each other's new badges. Change it under Interface > Sharing.", kind = "new", page = "Interface" },
        { title = "Windows stay put", text = "The host window, the reopen button and the quiz prompts remember where you left them.", kind = "improved" },
        { title = "Questions checked", text = "Corrected the Wind Blessed question and made the Primal Bite one clearer. Thanks, BuddySpike!", kind = "fix" },
        { title = "Theme gallery", text = "Pick your theme from pictures on the new Themes page, or have a random one from just one group.", kind = "new", page = "Themes" },
    } },
    { version = "1.7.0", date = "2026-12-31", items = {
        { title = "A proper binding", text = "Loreforge's settings come in twelve themes, from leafy Ivy to gnomish Cog. Pick one from Theme at the bottom of the window, or go Random for a new look every time. The quiz windows dress to match.", kind = "new" },
        { title = "Home colours", text = "Your window starts in your race's own theme, such as Moonwell for night elves or Zephyr for Skyborne. Any theme you pick replaces it.", client = "forever", kind = "new" },
        { title = "Fashionably late for Winter Veil", text = "Settings dress up in snow until 2 January, then your own theme comes back by itself. Bah humbug? Turn off Seasonal themes on Visibility.", kind = "new", page = "Visibility" },
        { title = "Meet the family", text = "Everything else from the same forge, on one page. Point at a card to flip it over, click it for the CurseForge link.", kind = "new", page = "More addons" },
    } },
    { version = "1.6.0", date = "2026-12-25", items = {
        { title = "'Tis the season to be quizzed", text = "Holiday questions turn up more often while their holiday is running, starting with Winter Veil. Change the boost, or show them all year, under Play > Categories.", kind = "new" },
        { title = "1,320 more ways to be wrong", text = "The question bank has grown to 2,320, with 18 new categories covering mounts, pets, professions, dragons, holidays and the quests that ruined your day.", kind = "new" },
        { title = "Fresh paint", text = "Every new category has its own painting, from a proud armoured ram to a cosy inn hearth.", kind = "new" },
    } },
    { version = "1.5.1", date = "2026-12-23", items = {
        { title = "A new page in the lore", text = "Loreforge is ready for Retail 12.1.7, so WoW stops calling it out of date. No, that will not be on the quiz.", client = "retail", kind = "improved" },
    } },
    { version = "1.5.0", date = "2026-11-19", items = {
        { title = "Gather round the questions", text = "Sit at a campfire for Quick play or Campfire challenge. The challenge gives you time for one last question when you stand. Choose Ask me, Auto-start or Off under Camping.", client = "forever", kind = "new", page = "Quick play", tab = "Camping" },
        { title = "A fireside bookmark", text = "Dismiss your campfire quiz to a movable book. Resume or start fresh while seated. Sleeping bag buff refreshes keep your place.", client = "forever", kind = "new", page = "Quick play", tab = "Camping" },
        { title = "Keeping up with the guild", text = "A chat reminder flags newer stable releases seen in your group or guild. Find the switch under Visibility > Updates.", kind = "new", page = "Visibility", tab = "Updates" },
    } },
    { version = "1.4.2", date = "2026-11-15", items = {
        { title = "This book refuses to stay shelved", text = "Drag the in-flight book to move it. It remembers its own spot; Reset flight book position on Quick play > Flights brings it home.", page = "Quick play", tab = "Flights", kind = "improved" },
        { text = "“Why is this settings input box not inputtable?” Excellent question. You can now type values beside settings sliders.", kind = "improved" },
    } },
    { version = "1.4.1", date = "2026-11-13", items = {
        { text = "The Daily question prompt no longer overlaps your streak when its message wraps.", kind = "fixed", page = "Quick play", tab = "Daily question" },
    } },
    { version = "1.4.0", date = "2026-11-13", items = {
        { title = "A little more reading room", text = "Quick play keeps ordinary answer buttons in place, with stable answer numbers, a large X on wrong picks, stronger correct-answer pops and bigger streak badges. The painting stays square, and Options opens on the side with space.", page = "Quick play", tab = "Card" },
        { title = "Choose your next game", text = "Solo Play leads with Quick play, Daily question and Practice. Hall of Fame leads with your personal bests, and records and Party settings share Games and records.", page = "Games and records" },
        { title = "A little less tavern chatter", text = "Choose Off, Every answer or Random under Card. Random is the default, around one ordinary reveal in three; Lightning stays quiet. More settings on the card opens these choices.", page = "Quick play", tab = "Card" },
        { title = "Find your favourite settings", text = "Quick play has Play, Card, Flights and Daily question tabs. Interface separates Presentation from Windows. Search finds hidden options and individual answer bindings.", page = "Quick play", tab = "Play" },
        { title = "A clearer host table", text = "Categories stays available with the lobby open. The game summary names the selected preset, or Custom after you change its question count or answer time." },
        { title = "Pick up where you left off", text = "Dismiss a quiz during a flight and a small book lets you resume it or start a new challenge. Effects stop when hidden, and personal bests celebrate once.", page = "Quick play", tab = "Flights" },
        { title = "Keep it quiet", text = "Animations also controls the Party restore-button pulse. Card animations remain a separate switch.", page = "Interface", tab = "Presentation" },
    } },
    { version = "1.3.0", date = "2026-11-10", items = {
        { title = "Quick play", text = "A little solo quiz card for idle moments. One click, no setup, nothing in chat. Try /lf quick, right-click the minimap button, or the button on the Play tab.",
            page = "Quick play" },
        { title = "Fancy a question?", text = "Take a flight path and Loreforge offers a quiz. Flight challenge: as many as you can before you touch down.",
            page = "Quick play" },
        { title = "Daily question", text = "One question a day, one try and no timer. Keep your daily streak going with /lf daily, the Play tab or the minimap menu.",
            page = "Quick play" },
        { title = "Personal bests", text = "Best streak, best Lightning, best flight and your daily streak, on the card and in the Hall of Fame." },
        { title = "Make yourself at home", text = "A welcome window helps you choose flights and daily offers. Run /lf setup to open it again. Quick play leads the Play tab when you're solo.",
            page = "Visibility" },
        { title = "Better with LibTaxiData", text = "Install the free LibTaxiData library and Flight challenge counts down from your first flight. Without it, Loreforge learns each route as you fly.",
            kind = "improved" },
    } },
    { version = "1.1.0", date = "2026-11-09", items = {
        { title = "Stop game in the quiz window", text = "Practising solo or hosting while you play? Stop game now sits right in the quiz window.",
            kind = "fixed" },
        { title = "Shorter names", text = "Players on your realm show without the realm, so no more CAMWOWAU-sized name tags.",
            kind = "fixed" },
        { title = "Auto-advance on", text = "Questions now roll on by themselves after a short gap. Prefer to call each one? Turn off Auto-advance under Pacing & chat.",
            kind = "improved" },
        { title = "A fresh coat of paint", text = "Settings got a new look: a cleaner header, switches, icons on every heading and this What's new page.",
            kind = "improved" },
        { title = "Answer keys", text = "Bind Answer 1 to 4 right in settings, no digging through the game's Key Bindings.",
            page = "Key Bindings" },
        { title = "Support links", text = "CurseForge, Discord and Buy me a coffee sit at the bottom of the settings window. Hide them on Visibility.",
            kind = "improved", page = "Visibility" },
        { title = "Game windows", text = "The main window and the player window match the new look, solid by default. The main window is roomier, with tabs across the top and game setup split into Game, Categories and Pacing & chat. Window opacity on Interface if you like a peek through.",
            kind = "improved", page = "Interface" },
        { title = "A bit more fun", text = "Storybook titles, lively answers, tavern banter and streak flames. Tone any of it down under Flair on Interface.",
            kind = "improved", page = "Interface" },
    } },
    { version = "1.0.0", date = "2026-11-01", history = true, items = {
        "Every category now has its own painting beside the question.",
        "Themed rounds open with their art and name.",
    } },
    { version = "0.3.4", date = "2026-11-01", history = true, items = {
        { text = "What's new: this window, shown once after an update that adds something worth knowing, with news from any other Consecrated Hammer addons you use. Reopen it with /lf whatsnew or from About, or turn it off on Visibility.",
            page = "Visibility" },
        "A simpler game window: the question, four answers, a timer and your score, in the style of the lore quiz on About. Hosts playing along answer in it too.",
        "Themed rounds: an optional setup where each round sticks to one category.",
        "Mis-clicked? Change your answer any time before the countdown ends.",
    } },
    { version = "0.3.3", history = true, items = {
        "Party questions open for everyone at the same moment, with clear Ready and answer feedback.",
        "A Game complete screen shows the winner, your result and the final standings.",
    } },
}
