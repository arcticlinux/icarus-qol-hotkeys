local UEHelpers = require("UEHelpers")
-- Your config.lua is not part of the download, so an update keeps it. What it leaves out comes from defaults.lua.
local config = require("defaults")
local found, own = pcall(require, "config")
if found then
    for name, value in pairs(own) do config[name] = value end
elseif not tostring(own):find("module 'config' not found", 1, true) then
    error(own) -- a mistake in config.lua: stop, so the screen cannot save over it
end
-- the game ignores capitals in item names (Firepit is FirePit in its data), so look them up that way
local uses = {}
for name, use in pairs(require("uses")) do uses[name:lower()] = use end
local names = require("names")
local make_screen = require("screen")

local function log(text) print("[QolHotkeys] " .. text .. "\n") end

local function valid(object) return object ~= nil and object.IsValid ~= nil and object:IsValid() end

local function child(object, name)
    if not valid(object) then return nil end
    local found = object[name]
    if valid(found) then return found end
    return nil
end

local function interface()
    return child(UEHelpers.GetPlayerController(), "UserInterface")
end

-- The open bench screen or character crafting tab and its kind, else nil.
local function crafting_screen()
    local player = UEHelpers.GetPlayerController()
    if not valid(player) or player.bShowMouseCursor ~= true then return nil end
    local ui = interface()
    local bench = child(ui, "CurrentDynamicWidget")
    if child(bench, "UMG_RecipeList") and child(bench:GetParent(), "Slot") and bench:IsVisible() then
        return bench, "bench"
    end
    local menu = child(ui, "UMG_MainMenu")
    local switcher = child(menu, "MenuSwitcher")
    local character = child(menu, "UMG_Crafting")
    -- tab 1 of the main menu is crafting
    if character and menu:IsVisible() and switcher and switcher:GetActiveWidgetIndex() == 1 then
        return character, "character"
    end
    return nil
end

local function search_box(screen)
    return child(child(screen, "UMG_RecipeList"), "SearchBox")
end

-- Focuses the search box of a screen of this kind. False when that screen is not open.
local function focus_search(wanted)
    local screen, kind = crafting_screen()
    if kind ~= wanted then return false end
    local box = search_box(screen)
    if not box then return false end
    box:SetKeyboardFocus()
    return true
end

local function in_game(action)
    ExecuteInGameThread(function()
        local ok, err = pcall(action)
        if not ok then log("error: " .. tostring(err)) end
    end)
end

-- The screen takes a moment to open, so try every 100 ms for 2 seconds.
local function focus_when_open(wanted, tries)
    ExecuteWithDelay(100, function()
        in_game(function()
            if focus_search(wanted) then return end
            if tries > 1 then return focus_when_open(wanted, tries - 1) end
            log("no " .. wanted .. " search box found")
        end)
    end)
end

local typed = {} -- action -> the letter its hotkey also types into a focused text box

-- Takes the letter a hotkey just typed back off the end of a text box.
local function remove_typed(box, name)
    local letter = typed[name]
    if not letter then return end
    ExecuteWithDelay(100, function()
        in_game(function()
            local text = box:GetText():ToString()
            if text:sub(-1):upper() == letter then box:SetText(FText(text:sub(1, -2))) end
        end)
    end)
end

-- True when the cursor is in the quantity box, after removing the typed letter from it.
local function in_amount_box(name)
    local amount = child(crafting_screen(), "CraftingAmount")
    if not (amount and amount:HasKeyboardFocus()) then return false end
    remove_typed(amount, name)
    return true
end

-- True when the cursor is already in the search box. Then only the typed letter is taken back out.
local function already_searching(name)
    local box = search_box(crafting_screen())
    if not (box and box:HasKeyboardFocus()) then return false end
    remove_typed(box, name)
    return true
end

local actions = {}

-- The game also reads Shift+T as T, and can close the open screen some time after the press. So look several
-- times over about a second, reopening or refocusing as needed.
local CHECKS = { 150, 250, 300, 300, 300 }

local function hold_character_search(step, cleared)
    ExecuteWithDelay(CHECKS[step], function()
        in_game(function()
            local screen, kind = crafting_screen()
            if kind ~= "character" then
                local ui = interface()
                -- the startup screen has its own interface, with no crafting
                if not child(ui, "UMG_MainMenu") then return log("search_character: no crafting here") end
                log("search_character: opening crafting (check " .. step .. ")")
                ui:TogglePlayerCrafting()
            else
                local box = search_box(screen)
                if not box then return log("no character search box found") end
                if not box:HasKeyboardFocus() then
                    if not cleared then box:SetText(FText("")) end
                    cleared = true
                    box:SetKeyboardFocus()
                end
            end
            if step < #CHECKS then hold_character_search(step + 1, cleared) end
        end)
    end)
end

function actions.search_character()
    if already_searching("search_character") then return end
    in_amount_box("search_character")
    hold_character_search(1, false)
end

function actions.search_bench()
    if already_searching("search_bench") then return end
    in_amount_box("search_bench")
    focus_when_open("bench", 20)
end

-- Whether a mouse click would work. The game can grey out the button, the button inside it, or a panel around it.
local function clickable(button, label)
    local widgets = { button = button, ImageButton = child(button, "ImageButton"),
                      ImageButtonRef = child(button, "ImageButtonRef") }
    local parent, depth = button:GetParent(), 1
    while valid(parent) and depth <= 8 do
        widgets["parent" .. depth] = parent
        parent, depth = parent:GetParent(), depth + 1
    end
    local off = {}
    for name, widget in pairs(widgets) do
        if not widget:GetIsEnabled() then off[#off + 1] = name end
    end
    if not button:IsVisible() then off[#off + 1] = "hidden" end
    table.sort(off)
    log(label .. " button " .. (#off == 0 and "clickable" or "greyed: " .. table.concat(off, ", ")))
    return #off == 0
end

-- Calls use(screen, craft_button) unless there is no crafting screen or the cursor is in a text box.
local function with_craft_button(name, use)
    local screen = crafting_screen()
    if not screen then return end
    if in_amount_box(name) then return end
    local button = child(screen, "CraftButton") or child(screen, "CraftButton2")
    if not button then return log("no craft button found") end
    -- the button stays enabled with nothing selected, so ask the preview panel
    local empty = child(child(screen, "UMG_CraftingPreview"), "NoRecipeSelected")
    log("no-recipe panel " .. (empty and tostring(empty:IsVisible()) or "not found"))
    if empty and empty:IsVisible() then return end
    use(screen, button)
end

function actions.craft()
    if already_searching("craft") then return end
    with_craft_button("craft", function(_, button)
        if not clickable(button, "craft") then return end
        log("craft: OnClicked")
        button:OnClicked()
    end)
end

function actions.max_craft()
    if already_searching("max_craft") then return end
    with_craft_button("max_craft", function(screen)
        local max = child(screen, "MaxButton")
        if not max then return log("no max button found") end
        if not clickable(max, "max") then return end
        log("max: OnClicked")
        max:OnClicked()
        -- let the quantity update before crafting
        ExecuteWithDelay(200, function() in_game(actions.craft) end)
    end)
end

local function row_name(item)
    local ok, name = pcall(function() return item.ItemStaticData.RowName:ToString() end)
    if ok and name ~= "" and name ~= "None" then return name end
    return nil
end

-- What is under the mouse: item name, inventory and slot number, or nil. A slot widget records these twice and
-- one set can be empty, so take the first set that names an item.
local function hovered_item()
    local player = UEHelpers.GetPlayerController()
    if not valid(player) or player.bShowMouseCursor ~= true then return nil end
    for _, slot in ipairs(FindAllOf("UMG_InventoryItem_C") or {}) do
        if valid(slot) and slot.ItemHovered and slot:IsVisible() then
            local sets = {
                { row_name(slot.Item), child(slot, "Inventory"), slot.CurrentLocation },
                { row_name(slot.CachedItem), child(slot, "CachedInventory"), slot.CachedLocation },
            }
            log("hovered slot: Item " .. tostring(sets[1][1]) .. " at " .. tostring(sets[1][3])
                .. ", CachedItem " .. tostring(sets[2][1]) .. " at " .. tostring(sets[2][3]))
            for _, set in ipairs(sets) do
                if set[1] and set[2] and set[3] then return set[1], set[2], set[3] end
            end
        end
    end
    return nil
end

-- The first right-click menu options the mod carries out. Remedies and tonics are Consume_From_Menu.
local USABLE = { Place = true, Consume = true, Consume_From_Menu = true }

-- The open container or bench screen, else nil.
local function container_screen()
    local player = UEHelpers.GetPlayerController()
    if not valid(player) or player.bShowMouseCursor ~= true then return nil end
    local screen = child(interface(), "CurrentDynamicWidget")
    if screen and child(screen:GetParent(), "Slot") and screen:IsVisible() then return screen end
    return nil
end

local function click(button, label)
    if not button then return log("no " .. label .. " button found") end
    if not clickable(button, label) then return end
    -- the game's usual button has OnClicked; for the others, fire the click of the plain button inside it
    if pcall(function() button:OnClicked() end) then return log(label .. ": OnClicked") end
    local inner = child(button, "ImageButton")
    if not inner then return log(label .. ": no button inside") end
    local counted, bindings = pcall(function() return inner.OnClicked:GetBindings() end)
    log(label .. ": clicking, handlers " .. (counted and tostring(bindings and #bindings or 0) or "unknown"))
    inner.OnClicked:Broadcast()
end

local function close_container(screen)
    -- benches, storage boxes and mounts each name the button differently
    click(child(screen, "CloseButton") or child(screen, "UMG_BasicButton_2")
        or child(screen, "UMG_BasicButton_Close"), "close")
end

-- Records what the game did with a deploy or consume, to tell a failed one from a good one.
local function log_outcome(item, location)
    ExecuteWithDelay(500, function()
        in_game(function()
            local player = UEHelpers.GetPlayerController()
            if not valid(player) then return end
            local ok, focused = pcall(function() return player.Pawn.FocusedQuickbarSlot end)
            local held, left = "nothing", "nothing"
            for _, slot in ipairs(FindAllOf("UMG_InventoryItem_C") or {}) do
                pcall(function()
                    local name = row_name(slot.Item)
                    if not name then return end
                    if name == item and slot.CurrentLocation == location then left = name end
                    if ok and slot.CurrentLocation == focused and slot:IsVisible() then held = name end
                end)
            end
            log("deploy: afterwards selected slot " .. tostring(ok and focused) .. " shows " .. held
                .. ", slot " .. location .. " still has " .. left .. ", cursor " .. tostring(player.bShowMouseCursor))
        end)
    end)
end

-- Does what the first right-click menu option would do.
function actions.deploy()
    if already_searching("deploy") or in_amount_box("deploy") then return end
    local item, inventory, location = hovered_item()
    if not item then return log("deploy: no item under the mouse") end
    local use = uses[item:lower()]
    if not USABLE[use] then
        return log("deploy: nothing to do for " .. item .. " (" .. tostring(use) .. ")")
    end
    local player = UEHelpers.GetPlayerController()
    log("deploy: " .. use .. " " .. item .. " from slot " .. location)
    -- the right-click menu sends Consume for these; the game ignores their data name
    local sent = use
    if use == "Consume_From_Menu" then sent = "Consume" end
    player:OnServer_UseItem(inventory, location, { Value = FName(sent) }, player.Pawn)
    log_outcome(item, location)
    -- after placing, close the screen, as choosing Deploy from the menu does
    if use == "Place" then
        local container = container_screen() -- a storage box or a bench
        if container then return close_container(container) end
        local ui = interface()
        local menu = child(ui, "UMG_MainMenu")
        if not (menu and menu:IsVisible()) then return end
        -- each toggle closes only its own tab: from the crafting tab, the inventory one just switches tabs
        local switcher = child(menu, "MenuSwitcher")
        if switcher and switcher:GetActiveWidgetIndex() == 1 then return ui:TogglePlayerCrafting() end
        ui:ToggleInventory()
    end
end

-- Which fonts the labels on screen use, one line for each different style, with a sample of its text.
local function log_fonts()
    local seen, labels, failure = {}, 0, nil
    for _, block in ipairs(FindAllOf("TextBlock") or {}) do
        local ok, err = pcall(function()
            if not block:IsVisible() then return end
            labels = labels + 1
            local font, text = block.Font, block:GetText():ToString()
            local style = string.format("%s, face %s, size %s, spacing %s", font.FontObject:GetFullName(),
                font.TypefaceFontName:ToString(), tostring(font.Size), tostring(font.LetterSpacing))
            if text ~= "" and not seen[style] then
                seen[style] = true
                log("font: " .. style .. ": " .. text:sub(1, 40))
            end
        end)
        failure = failure or (not ok and tostring(err)) or nil
    end
    log("font probe: " .. labels .. " visible labels" .. (failure and ", first error: " .. failure or ""))
end

-- The pause before each further step, from config: 0.05 to 0.5 seconds. Read each time, so a change applies at once.
local function after(action)
    local seconds = math.min(0.5, math.max(0.05, tonumber(config.step_delay) or 0.1))
    ExecuteWithDelay(math.floor(seconds * 1000 + 0.5), function() in_game(action) end)
end

local function press_stack(screen, name, sort, inventory, close)
    -- a bench holds the player's buttons itself, a storage box keeps them in its player side
    local mine = child(screen, "UMG_PlayerInventory") or screen
    local add = child(mine, "TransferLikeButton")
    if not add then return log(name .. ": no Add To Stacks button on this screen") end
    click(add, "add to stacks")
    local steps = {}
    if sort then
        steps[#steps + 1] = function()
            click(child(child(child(screen, "UMG_DeviceInventory"), "UMG_Sort"), "SortButton"), "sort")
        end
    end
    if inventory then
        steps[#steps + 1] = function() click(child(child(mine, "UMG_Sort"), "SortButton"), "sort inventory") end
    end
    if close then
        steps[#steps + 1] = function()
            close_container(screen)
        end
    end
    local function run(number)
        if not steps[number] then return end
        after(function()
            -- not if the screen has been closed in the meantime
            if not container_screen() then return end
            steps[number]()
            run(number + 1)
        end)
    end
    run(1)
end

-- The screen takes a moment to open and fill, so look every 50 ms for 2 seconds.
local function when_open(name, use, tries)
    ExecuteWithDelay(50, function()
        in_game(function()
            local screen = container_screen()
            if screen then return after(function() if container_screen() then use(screen) end end) end
            if tries > 1 then return when_open(name, use, tries - 1) end
            log(name .. ": no container opened")
        end)
    end)
end

local TAP = 1 -- the interaction type the game passes for a tap of the Interact key

-- Uses the open container or bench, else opens what you are looking at. Then clicks Add To Stacks, and if asked
-- the container's Sort, your inventory's Sort and the close button.
local function stack(name, sort, inventory, close)
    if already_searching(name) or in_amount_box(name) then return end
    local function use(screen) press_stack(screen, name, sort, inventory, close) end
    local screen = container_screen()
    if screen then return use(screen) end
    local player = UEHelpers.GetPlayerController()
    -- with some other screen or the chat open, do nothing
    if not valid(player) or player.bShowMouseCursor == true or not valid(player.Pawn) then
        return log(name .. ": no container screen open")
    end
    log(name .. ": interacting")
    player.Pawn:OnInteract(TAP)
    when_open(name, use, 40)
end

function actions.stack()
    stack("stack", false, config.sort_inventory_after_stack == true, config.close_after_stack == true)
end

function actions.stack_sort()
    stack("stack_sort", true, config.sort_inventory_after_sort == true, config.close_after_sort == true)
end

-- Calls each(owner class name, class) for an object's class and every class it inherits from.
local function classes(object, each)
    pcall(function()
        local class = object:GetClass()
        while valid(class) do
            each(class:GetFName():ToString(), class)
            class = class:GetSuperStruct()
        end
    end)
end

local watched = {} -- functions already being watched

-- Every visible button and label, and the open screen's own functions: how to find a new button to press.
local function log_widgets()
    local open = child(interface(), "CurrentDynamicWidget")
    if open then
        log("open screen: " .. open:GetFullName())
        pcall(function()
            open:GetClass():ForEachFunction(function(found) log("  function " .. found:GetFName():ToString()) end)
        end)
    end
    for _, class in ipairs({ "Button", "TextBlock" }) do
        for _, widget in ipairs(FindAllOf(class) or {}) do
            pcall(function()
                if not widget:IsVisible() then return end
                local label = class == "TextBlock" and " = " .. widget:GetText():ToString() or ""
                log(class .. ": " .. widget:GetFullName() .. label)
            end)
        end
    end
end

function actions.debug_key()
    log_widgets()
    local screen, kind = crafting_screen()
    if not screen then return log_fonts() end
    log(kind .. " screen: " .. screen:GetFullName())
    log("  SearchBox: " .. (search_box(screen) and "found" or "missing"))
    for _, name in ipairs({ "MaxButton", "CraftButton", "CraftButton2", "CraftingAmount" }) do
        log("  " .. name .. ": " .. (child(screen, name) and "found" or "missing"))
    end
end

-- the game's names for the mouse buttons a hotkey can use
local MOUSE_IN_GAME = { MIDDLEMOUSEBUTTON = "MOUSE3", THUMBMOUSEBUTTON = "MOUSE4", THUMBMOUSEBUTTON2 = "MOUSE5" }

-- Key -> the game actions bound to it, from your saved bindings. Empty if the file cannot be read.
local function game_bindings()
    local found = {}
    local file = io.open((os.getenv("LOCALAPPDATA") or "") .. "/Icarus/Saved/Config/WindowsNoEditor/Input.ini", "r")
    if not file then
        log("cannot read Input.ini, so the game's bindings are unknown")
        return found
    end
    local text = file:read("a")
    file:close()
    for entry in text:gmatch("%(([^()]*)%)") do
        local action, key = entry:match('%a+Name="([^"]*)"'), entry:match("Key=([%w_]+)")
        if action and key then
            -- the two other directions are the same axis, scaled by -1
            if entry:find("Scale=-1", 1, true) then
                action = ({ MoveRight = "MoveLeft", MoveForward = "MoveBack" })[action] or action
            end
            key = MOUSE_IN_GAME[key:upper()] or key:upper()
            found[key] = found[key] or {}
            found[key][action] = true
        end
    end
    return found
end

local bound_in_game = game_bindings()

local MODIFIERS = { { "CTRL", "CONTROL", "Ctrl" }, { "SHIFT", "SHIFT", "Shift" }, { "ALT", "ALT", "Alt" } }
local ACTION_ORDER = { "search_character", "search_bench", "max_craft", "craft", "deploy", "stack", "stack_sort",
                       "menu_key", "debug_key" }

local KEYS = {} -- every key a hotkey can use
for code = string.byte("A"), string.byte("Z") do KEYS[#KEYS + 1] = string.char(code) end
for number = 1, 12 do KEYS[#KEYS + 1] = "F" .. number end
for _, key in ipairs({ "INSERT", "MOUSE3", "MOUSE4", "MOUSE5" }) do KEYS[#KEYS + 1] = key end
-- where UE4SS calls a key something else
local UE4SS_NAMES = { INSERT = "INS", MOUSE3 = "MIDDLE_MOUSE_BUTTON", MOUSE4 = "XBUTTON_ONE", MOUSE5 = "XBUTTON_TWO" }
local DISPLAY = { INSERT = "Insert", MOUSE3 = "Mouse3", MOUSE4 = "Mouse4", MOUSE5 = "Mouse5" }
local usable = {}
for _, key in ipairs(KEYS) do usable[key] = true end

-- "Crafting" and "Interact" in a hotkey mean the key the game uses for that. Each starts as the game's default.
local game_key = { CRAFTING = "O", INTERACT = "F" }
for key, actions_on_key in pairs(bound_in_game) do
    for action in pairs(actions_on_key) do
        if game_key[action:upper()] and usable[key:upper()] then game_key[action:upper()] = key:upper() end
    end
end

local function identify(held, key)
    local parts = {}
    for _, modifier in ipairs(MODIFIERS) do
        if held[modifier[1]] then parts[#parts + 1] = modifier[1] end
    end
    parts[#parts + 1] = key
    return table.concat(parts, "+")
end

-- A hotkey's id, key and held modifiers, or nil when the text cannot be read.
local function parse(combo)
    local held, key = {}, nil
    for word in combo:upper():gmatch("[^+%-%s]+") do
        local part = game_key[word] or word
        if part == "CTRL" or part == "SHIFT" or part == "ALT" then
            held[part] = true
        elseif not key and usable[part] then
            key = part
        else
            return nil
        end
    end
    if not key then return nil end
    return identify(held, key), key, held
end

-- "Ctrl-Shift-C". The key may be a word standing for a game key.
local function combo_text(held, key)
    local parts = {}
    for _, modifier in ipairs(MODIFIERS) do
        if held[modifier[1]] then parts[#parts + 1] = modifier[3] end
    end
    parts[#parts + 1] = DISPLAY[key] or key
    return table.concat(parts, "-")
end

local bound = {} -- hotkey id -> action

-- Works out what each hotkey does from the config. Run again after the configuration screen changes one.
local function apply()
    bound, typed = {}, {}
    for _, name in ipairs(ACTION_ORDER) do
        local combo = config[name] or (name == "menu_key" and "F8") or ""
        -- the debug key exists only for troubleshooting
        if name == "debug_key" and config.QolHotkey_debug ~= true then combo = "" end
        local id, key, held = parse(combo)
        if combo == "" then
            -- turned off
        elseif not id then
            log(name .. ": cannot read \"" .. combo .. "\", not bound")
        elseif bound[id] then
            log(name .. ": " .. combo .. " is already used by " .. bound[id] .. ", not bound")
        else
            bound[id] = name
            -- a plain or Shift hotkey also types its letter into a focused text box
            if #key == 1 and not held.CTRL and not held.ALT then typed[name] = key end
            log(name .. " bound to " .. combo .. " (key " .. key .. ")")
        end
    end
end

local folder = debug.getinfo(1, "S").source:match("^@(.*[\\/])")
local screen = make_screen({
    config = config, names = names, bound_in_game = bound_in_game, game_key = game_key, dir = folder,
    parse = parse, combo = combo_text, apply = apply, log = log, valid = valid,
    player = function() return UEHelpers.GetPlayerController() end,
})

-- While the screen is open every key goes to it. Otherwise a bound hotkey runs its action.
local function on_key(key, held)
    local id = identify(held, key)
    if not bound[id] and not screen.flagged() then return end
    in_game(function()
        if screen.is_open() then
            return screen.press(key, held)
        end
        local name = bound[id]
        if name == "menu_key" then return screen.show() end
        if name then
            actions[name]()
        end
    end)
end

-- Opens the bag in hotbar slot `index` (0 to 9) once the game has selected it. Other items are left alone.
local function open_bag(index, tries)
    ExecuteWithDelay(100, function()
        in_game(function()
            local player = UEHelpers.GetPlayerController()
            -- not from a menu or the chat, where a number is just typing
            if not valid(player) or player.bShowMouseCursor == true or not valid(player.Pawn) then return end
            local pawn = player.Pawn
            if pawn.FocusedQuickbarSlot ~= index then
                if tries > 1 then return open_bag(index, tries - 1) end
                return
            end
            local hotbar = child(pawn, "QuickbarInventory")
            if not hotbar then return log("open bag: no hotbar found") end
            local wanted = hotbar:GetFullName()
            for _, slot in ipairs(FindAllOf("UMG_InventoryItem_C") or {}) do
                local inventory = valid(slot) and (child(slot, "Inventory") or child(slot, "CachedInventory"))
                if inventory and slot.CurrentLocation == index and inventory:GetFullName() == wanted then
                    local item = row_name(slot.Item) or row_name(slot.CachedItem)
                    if item and uses[item:lower()] == "Open_Inventory" then
                        log("open bag: " .. item .. " in slot " .. index)
                        player:OnServer_UseItem(hotbar, index, { Value = FName("Open_Inventory") }, pawn)
                        return
                    end
                end
            end
        end)
    end)
end

-- The game's hotbar keys, 1 to 9 and then 0. The game still selects the slot itself.
local NUMBER_KEYS = { "ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE", "ZERO" }
for number, name in ipairs(NUMBER_KEYS) do
    if Key[name] then
        RegisterKeyBind(Key[name], function()
            if config.number_opens_bags == true and not screen.flagged() then open_bag(number - 1, 8) end
        end)
    end
end

-- every combination is registered once, so a changed hotkey works without a restart
local function register(code, key)
    for set = 0, 7 do
        local held, modifiers = {}, {}
        for number, modifier in ipairs(MODIFIERS) do
            if set & (1 << (number - 1)) ~= 0 then
                held[modifier[1]] = true
                modifiers[#modifiers + 1] = ModifierKey[modifier[2]]
            end
        end
        local run = function() on_key(key, held) end
        if #modifiers > 0 then
            RegisterKeyBind(code, modifiers, run)
        else
            RegisterKeyBind(code, run)
        end
    end
end

apply()
for _, key in ipairs(KEYS) do
    local code = Key[UE4SS_NAMES[key] or key]
    if code then register(code, key) end
end
local SCREEN_KEYS = { ESCAPE = "ESCAPE", ENTER = "RETURN", DELETE = "DEL", MOUSE = "LEFT_MOUSE_BUTTON" }
for key, name in pairs(SCREEN_KEYS) do
    if Key[name] then register(Key[name], key) end
end
