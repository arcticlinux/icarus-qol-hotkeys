local UEHelpers = require("UEHelpers")
-- config.lua is not part of the mod package, so should be preserved between updates. The F8 screen saves it beside
-- the Scripts folder, because UE4SS reloads the mod when a file inside Scripts changes. One left in Scripts by an
-- older version is still read, then the newer one's settings win.
local folder = debug.getinfo(1, "S").source:match("^@(.*[\\/])")
local settings_dir = folder .. "../"
local config = require("defaults")
local found, own = pcall(require, "config")
if found then
    for name, value in pairs(own) do
        config[name] = value
    end
elseif not tostring(own):find("module 'config' not found", 1, true) then
    error(own) -- a mistake in config.lua: stop, so the screen cannot save over it
end
local saved = io.open(settings_dir .. "config.lua", "r")
if saved then
    saved:close()
    local chunk, err = loadfile(settings_dir .. "config.lua")
    if not chunk then error(err) end -- a mistake in config.lua: stop, so the screen cannot save over it
    for name, value in pairs(chunk()) do
        config[name] = value
    end
end
-- the game ignores capitals in item names (Firepit is FirePit in its data), so look them up that way
local uses = {}
for name, use in pairs(require("uses")) do
    uses[name:lower()] = use
end
local names = require("names")
local make_screen = require("screen")

-- only when QolHotkey_debug is true, so the log stays empty otherwise
local function log(text)
    if config.QolHotkey_debug == true then print("[QolHotkeys] " .. text .. "\n") end
end

local function valid(object)
    return object ~= nil and object.IsValid ~= nil and object:IsValid()
end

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

-- True when this game joined someone else's session, where each step takes longer to come back. Not being able to
-- tell counts as local.
local session_logged = false
local function remote_session()
    local ok, server = pcall(function ()
        return StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):IsServer(UEHelpers.GetWorld())
    end)
    if not session_logged then
        session_logged = true
        log("session: IsServer " .. tostring(ok) .. " " .. tostring(server))
    end
    return ok and server == false
end

-- Focuses the search box of the open crafting screen of the wanted kind, "bench" or "character". False when that
-- screen is not open.
local function focus_search(wanted)
    local screen, kind = crafting_screen()
    if kind ~= wanted then return false end
    local box = search_box(screen)
    if not box then return false end
    box:SetText(FText("")) -- the same as a second press of the hotkey would do
    box:SetKeyboardFocus()
    return true
end

local function in_game(action)
    ExecuteInGameThread(function ()
        local ok, err = xpcall(action, debug.traceback)
        if not ok then log("error: " .. tostring(err)) end
    end)
end

-- The screen takes a moment to open, try every 100 ms for 2 seconds.
local function focus_when_open(wanted, tries)
    ExecuteWithDelay(100, function ()
        in_game(function ()
            if focus_search(wanted) then return end
            if tries > 1 then return focus_when_open(wanted, tries - 1) end
            log("no " .. wanted .. " search box found")
        end)
    end)
end

local typed = {} -- action -> the letter its hotkey also types into a focused text box

-- Attempts to delete letters inserted into the search box by hotkey usage
local function remove_typed(box, name, clear)
    local letter = typed[name]
    if not letter and not clear then return end
    ExecuteWithDelay(100, function ()
        in_game(function ()
            local text = box:GetText():ToString()
            if clear then return box:SetText(FText("")) end -- focus stays in the box
            if text:sub(-1):upper() == letter then box:SetText(FText(text:sub(1, -2))) end
        end)
    end)
end

-- Detect when the cursor is in the quantity box, and remove typed hotkey from it.
local function in_amount_box(name)
    local amount = child(crafting_screen(), "CraftingAmount")
    if not (amount and amount:HasKeyboardFocus()) then return false end
    remove_typed(amount, name)
    return true
end

-- Detect when the cursor is already in the search box and delete the typed hotkey from it, or all the text if clear.
local function already_searching(name, clear)
    local box = search_box(crafting_screen())
    if not (box and box:HasKeyboardFocus()) then return false end
    if clear then remove_typed(box, name, clear) end -- otherwise you are typing: leave the box alone
    return true
end

-- True while any text box (search, quantity, chat) has the keyboard, so a typed letter or number is just typing.
local function typing_in_box()
    for _, class in ipairs({ "EditableTextBox", "EditableText", "MultiLineEditableTextBox" }) do
        for _, box in ipairs(FindAllOf(class) or {}) do
            if valid(box) and box:HasKeyboardFocus() then return true end
        end
    end
    return false
end

local actions = {}

-- The game also reads Shift+T as T, and can close the open screen some time after the press. Check several times,
-- reopening or refocusing as needed.
local CHECKS = { 150, 250, 300, 300, 300 }

local function hold_character_search(step, cleared)
    ExecuteWithDelay(CHECKS[step], function ()
        in_game(function ()
            local screen, kind = crafting_screen()
            if kind ~= "character" then
                local ui = interface()
                -- disabled in the main menu
                if not child(ui, "UMG_MainMenu") then return log("search_character: no crafting here") end
                log("search_character: opening crafting (check " .. step .. ")")
                ui:TogglePlayerCrafting()
            else
                local box = search_box(screen)
                if not box then return log("no character search box found") end
                if not box:HasKeyboardFocus() then
                    -- the game can close and reopen the screen between checks: clear each new box once
                    local name = box:GetFullName()
                    if cleared ~= name then box:SetText(FText("")) end
                    cleared = name
                    box:SetKeyboardFocus()
                end
            end
            if step < #CHECKS then hold_character_search(step + 1, cleared) end
        end)
    end)
end

function actions.search_character()
    if already_searching("search_character", true) then return end
    in_amount_box("search_character")
    hold_character_search(1, false)
end

function actions.search_bench()
    if already_searching("search_bench", true) then return end
    in_amount_box("search_bench")
    focus_when_open("bench", 20)
end

-- check if a button is clickable
local function clickable(button, label)
    local widgets = {
        button = button,
        ImageButton = child(button, "ImageButton"),
        ImageButtonRef = child(button, "ImageButtonRef")
    }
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
    if config.QolHotkey_debug == true then log(label .. " button " .. (#off == 0 and "clickable" or "greyed: " .. table.concat(off, ", "))) end
    return #off == 0
end

-- Calls use(screen, craft_button) unless there is no crafting screen.
local function with_craft_button(name, use)
    local screen = crafting_screen()
    if not screen then return end
    in_amount_box(name) -- the typed letter comes back out, then the build goes ahead with the quantity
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
    with_craft_button("craft", function (_, button)
        if not clickable(button, "craft") then return end
        log("craft: OnClicked")
        button:OnClicked()
    end)
end

function actions.max_craft()
    if already_searching("max_craft") then return end
    with_craft_button("max_craft", function (screen)
        local max = child(screen, "MaxButton")
        if not max then return log("no max button found") end
        -- Max and Craft grey out when the new maximum is below the old quantity, so go to the minimum first
        local min = child(screen, "MinButton")
        if min then
            log("max: min first")
            pcall(function () min:OnClicked() end)
        else
            local amount = child(screen, "CraftingAmount")
            if amount then
                log("max: no min button, quantity set to 1 first")
                pcall(function () amount:SetText(FText("1")) end)
            end
        end
        ExecuteWithDelay(150, function ()
            in_game(function ()
                if not clickable(max, "max") then return end
                log("max: OnClicked")
                max:OnClicked()
                -- let the quantity update before crafting
                ExecuteWithDelay(200, function () in_game(actions.craft) end)
            end)
        end)
    end)
end

local function row_name(item)
    local ok, name = pcall(function () return item.ItemStaticData.RowName:ToString() end)
    if ok and name ~= "" and name ~= "None" then return name end
    return nil
end

-- Check what is under the mouse: item name, inventory and slot number, or nil. A slot widget records these twice and
-- one set can be empty, so take the first set that names an item.
local function hovered_item()
    local player = UEHelpers.GetPlayerController()
    if not valid(player) or player.bShowMouseCursor ~= true then return nil end
    for _, slot in ipairs(FindAllOf("UMG_InventoryItem_C") or {}) do
        if valid(slot) and slot.ItemHovered and slot:IsVisible() then
            local sets = {
                { row_name(slot.Item), child(slot, "Inventory"), slot.CurrentLocation },
                { row_name(slot.CachedItem), child(slot, "CachedInventory"), slot.CachedLocation }
            }
            log(
                "hovered slot: Item " .. tostring(sets[1][1]) .. " at " .. tostring(sets[1][3]) .. ", CachedItem "
                    .. tostring(sets[2][1]) .. " at " .. tostring(sets[2][3])
            )
            for _, set in ipairs(sets) do
                if set[1] and set[2] and set[3] then return set[1], set[2], set[3], slot end
            end
        end
    end
    return nil
end

-- Items whose Transfer Resource (Pour) menu entry Shift-D runs
local POUR_ITEMS = { powerbank = true, meta_powerbank = true }

-- Values for if an item is deployable or consumeable. Remedies and tonics use Consume_From_Menu instead of Consume.
local USABLE = { Place = true, Consume = true, Consume_From_Menu = true }
-- the hotbar slot a carried item sits in: a carcass, scanner, radar and the like
local CARRY_SLOT = 10

local function carrying(pawn)
    if not valid(pawn) then return false end -- a property read on a destroyed pawn crashes the game
    local asked, has = pcall(function () return pawn.QuickbarInventory:HasValidItemInSlot(CARRY_SLOT) end)
    return asked and has == true
end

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
    local counted, bindings = pcall(function () return inner.OnClicked:GetBindings() end)
    log(label .. ": clicking, handlers " .. (counted and tostring(bindings and #bindings or 0) or "unknown"))
    inner.OnClicked:Broadcast()
end

local function close_container(screen)
    -- benches, storage boxes and mounts each name the button differently
    click(
        child(screen, "CloseButton") or child(screen, "UMG_BasicButton_2") or child(screen, "UMG_BasicButton_Close"),
        "close"
    )
end

-- Records what the game did with a deploy or consume.
local function log_outcome(item, location)
    if config.QolHotkey_debug ~= true then return end -- it reads every inventory widget, some of them stale
    ExecuteWithDelay(500, function ()
        in_game(function ()
            local player = UEHelpers.GetPlayerController()
            if not (valid(player) and valid(player.Pawn)) then return end
            local ok, focused = pcall(function () return player.Pawn.FocusedQuickbarSlot end)
            local held, left = "nothing", "nothing"
            for _, slot in ipairs(FindAllOf("UMG_InventoryItem_C") or {}) do
                if valid(slot) then pcall(function ()
                    local name = row_name(slot.Item)
                    if not name then return end
                    if name == item and slot.CurrentLocation == location then left = name end
                    if ok and slot.CurrentLocation == focused and slot:IsVisible() then held = name end
                end) end
            end
            log("deploy: afterwards selected slot " .. tostring(ok and focused)
                    .. " shows " .. held
                    .. ", slot " .. location
                    .. " still has " .. left
                    .. ", cursor " .. tostring(player.bShowMouseCursor))
        end)
    end)
end

-- The player character that owns an inventory. On a mount the controller's pawn is the mount, and the game's own
-- menu sends the use as the character.
local function owner_character(inventory, fallback)
    local found = fallback
    pcall(function ()
        local object = inventory
        for _ = 1, 8 do
            object = object:GetOuter()
            if not valid(object) then return end
            if object:GetClass():GetFName():ToString():find("PlayerCharacter", 1, true) then
                found = object
                return
            end
        end
    end)
    return found
end

-- Attempts to deploy or consume item under the cursor
function actions.deploy_or_consume()
    if already_searching("deploy") or in_amount_box("deploy") then return end
    local item, inventory, location, slot = hovered_item()
    if not item then return log("deploy: no item under the mouse") end
    -- Transfer Resource is the item menu's Pour entry, a separate action from the item's use
    if POUR_ITEMS[item:lower()] then
        local ok, err = pcall(function () slot:OnContextMenuPourClicked(FName("None"), 0) end)
        return log("deploy: transfer resource from " .. item .. " at " .. location .. (ok and "" or ": " .. tostring(err)))
    end
    local use = uses[item:lower()]
    if not USABLE[use] then
        return log("deploy: nothing to do for " .. item .. " (" .. tostring(use) .. ")")
    end
    local player = UEHelpers.GetPlayerController()
    if not (valid(player) and valid(player.Pawn)) then return end
    -- the game's own menu refuses to deploy while something is carried
    -- only a carcass blocks it: a mammoth tusk or sandhorn horn in the carry slot does not
    if use == "Place" and carrying(player.Pawn) then
        local seen, held = pcall(function () return row_name(player.Pawn.QuickbarInventory:GetItem(CARRY_SLOT)) end)
        log("deploy: carry slot holds " .. tostring(seen and held or "unreadable"))
        if seen and held and held:lower():find("carcass", 1, true) then return log("deploy: not while carrying a carcass") end
    end
    local user = owner_character(inventory, player.Pawn)
    if config.QolHotkey_debug == true then -- the names below cost calls: only for the log
        log(
            "deploy: " .. use .. " " .. item .. " from slot " .. location .. ", as " .. user:GetFullName() .. " (pawn "
                .. player.Pawn:GetFullName() .. ")"
        )
    end
    -- send Consume for these
    local sent = use
    if use == "Consume_From_Menu" then sent = "Consume" end
    player:OnServer_UseItem(inventory, location, { Value = FName(sent) }, user)
    log_outcome(item, location)
    -- after triggering deploy, close the currently open screen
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
actions.deploy = actions.deploy_or_consume -- the setting in config.lua is still called "deploy"

-- record which fonts labels on the current screen use
local function log_fonts()
    local seen, labels, failure = {}, 0, nil
    for _, block in ipairs(FindAllOf("TextBlock") or {}) do
        local ok, err = pcall(function ()
            if not block:IsVisible() then return end
            labels = labels + 1
            local font, text = block.Font, block:GetText():ToString()
            local style = string.format(
                "%s, face %s, size %s, spacing %s", font.FontObject:GetFullName(), font.TypefaceFontName:ToString(),
                tostring(font.Size), tostring(font.LetterSpacing)
            )
            if text ~= "" and not seen[style] then
                seen[style] = true
                log("font: " .. style .. ": " .. text:sub(1, 40))
            end
        end)
        failure = failure or (not ok and tostring(err)) or nil
    end
    log("font probe: " .. labels .. " visible labels" .. (failure and ", first error: " .. failure or ""))
end

-- pause before each step, from config: 0.05 to 0.5 seconds
local function after(action)
    local seconds = math.min(0.5, math.max(0.05, tonumber(config.step_delay) or 0.1))
    if remote_session() then seconds = seconds * 2 end
    ExecuteWithDelay(math.floor(seconds * 1000 + 0.5), function () in_game(action) end)
end

local function press_stack(screen, name, sort, inventory, close)
    -- storage boxes keep the Add To Stacks button in UMG_PlayerInventory, benches hold it on the screen itself
    local mine = child(screen, "UMG_PlayerInventory") or screen
    local add = child(mine, "TransferLikeButton")
    if not add then return log(name .. ": no Add To Stacks button on this screen") end
    click(add, "add to stacks")
    local steps = {}
    if sort then
        steps[#steps + 1] = function ()
            click(child(child(child(screen, "UMG_DeviceInventory"), "UMG_Sort"), "SortButton"), "sort")
        end
    end
    if inventory then
        steps[#steps + 1] = function () click(child(child(mine, "UMG_Sort"), "SortButton"), "sort inventory") end
    end
    if close then
        steps[#steps + 1] = function ()
            close_container(screen)
        end
    end
    local function run(number)
        if not steps[number] then return end
        after(function ()
            -- stop if the screen is already closed
            if not container_screen() then return end
            steps[number]()
            run(number + 1)
        end)
    end
    run(1)
end

-- The screen takes a moment to open, so look every 50 ms for 2 seconds.
local function when_open(name, use, tries)
    ExecuteWithDelay(50, function ()
        in_game(function ()
            local screen = container_screen()
            if screen then return after(function() if container_screen() then use(screen) end end) end
            if tries > 1 then return when_open(name, use, tries - 1) end
            log(name .. ": no container opened")
        end)
    end)
end

local TAP = 1 -- the interaction type the game passes for a tap of the Interact key
local HOLD = 2 -- and for a long press, which opens a mount

-- The actor and component the game says the player is looking at, else nil.
local function looked_at(pawn)
    local ok, actor, component = pcall(function ()
        local hit = pawn.CachedActiveInteractableHit
        return hit.Actor:get(), hit.Component:get()
    end)
    if ok and valid(actor) then return actor, component end
    return nil
end

-- True when the player is looking at a mount: a tap on it would ride it, a long press opens its screen.
local function looking_at_mount(pawn)
    local actor = looked_at(pawn)
    return actor ~= nil and actor:GetClass():GetFullName():find("/BP/Mounts/", 1, true) ~= nil
end

local function describe_look(pawn)
    local actor, component = looked_at(pawn)
    if not actor then return "nothing" end
    local part = valid(component) and component:GetFullName() or "none"
    return actor:GetClass():GetFullName() .. " | " .. actor:GetFullName() .. " | component " .. part
end

-- Uses the open container or bench, or opens what you are looking at. Clicks Add To Stacks, and sorts container
-- and/or player inventory and then closes the screen
local function stack(name, sort, inventory, close)
    if already_searching(name) or in_amount_box(name) then return end
    local function use(screen)
        press_stack(screen, name, sort, inventory, close)
    end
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

-- Selects the carry slot, closing and later reopening a container if the game will not select it with one open.
local function select_carry_slot(player, pawn, proceed)
    local function later(milliseconds, action)
        ExecuteWithDelay(milliseconds, function ()
            in_game(function ()
                -- the pawn can be gone by now (mounted, died, left the session), and reading one crashes the game
                if valid(player) and valid(pawn) then action() end
            end)
        end)
    end
    local function select()
        pcall(function () pawn:OnServer_FocusItem(pawn.QuickbarInventory, CARRY_SLOT) end)
        pcall(function () player:OnServer_SetFocusedSlot(CARRY_SLOT, true) end)
    end
    if pawn.FocusedQuickbarSlot == CARRY_SLOT then return proceed() end
    select()
    later(300, function ()
        local screen = container_screen()
        if pawn.FocusedQuickbarSlot == CARRY_SLOT or not screen then return proceed() end
        log("carry: not selected with the container open, closing it to select")
        close_container(screen)
        later(400, function ()
            select()
            later(300, proceed)
        end)
    end)
end

-- The open container's inventories that have an empty slot, as { inventory, first empty slot }, smallest inventory
-- first. A mount has several (saddle, heavy cargo, ordinary) and only the cargo takes a carried item. The player's own
-- inventories are left out.
local function empty_slots(pawn)
    local own = pawn:GetFName():ToString()
    local found, order = {}, {}
    for _, slot in ipairs(FindAllOf("UMG_InventoryItem_C") or {}) do
        local inventory = valid(slot) and slot:IsVisible() and child(slot, "Inventory")
        if inventory and not inventory:GetFullName():find(own, 1, true) then
            local name = inventory:GetFName():ToString()
            if not found[name] then
                found[name] = { inventory = inventory, size = 0 }
                order[#order + 1] = found[name]
            end
            local target = found[name]
            target.size = target.size + 1
            if not row_name(slot.Item) and (not target.first or slot.CurrentLocation < target.first) then
                target.first = slot.CurrentLocation
            end
        end
    end
    local targets = {}
    for _, target in ipairs(order) do
        if target.first then targets[#targets + 1] = target end
    end
    table.sort(targets, function (left, right) return left.size < right.size end)
    return targets
end

-- Heavy things that sit in ordinary slots, so no slot shows the bulky visual: Ctrl-click takes them to your carry slot.
local HEAVY_ITEMS = { portable_tank_biofuel = true, portable_tank_water = true, oil_barrel = true }

-- Moves what you carry into the open container's first empty slot, then tries its other inventories if one refuses.
local function store_carried(player, pawn, targets, index)
    if not (valid(player) and valid(pawn)) then return end -- this runs again 400 ms later
    targets, index = targets or empty_slots(pawn), index or 1
    if not carrying(pawn) then return end
    local target = targets[index]
    if not target then return log(index == 1 and "heavy: the container has no empty slot" or "heavy: refused") end
    if not (valid(target.inventory) and valid(pawn.QuickbarInventory)) then return end
    if config.QolHotkey_debug == true then log("heavy: carried item into slot " .. target.first .. " of " .. target.inventory:GetFullName()) end
    player:OnServer_ShiftItem(pawn.QuickbarInventory, CARRY_SLOT, target.inventory, target.first, 0)
    ExecuteWithDelay(400, function () in_game(function () store_carried(player, pawn, targets, index + 1) end) end)
end

-- Ctrl-click on a mount's heavy slot: moves that item to your own heavy slot. A heavy slot is one that shows the bulky
-- visual, or else the smallest of the open container's inventories, so a click elsewhere is left to the game.
function actions.heavy_to_player()
    local player = UEHelpers.GetPlayerController()
    if not valid(player) or not valid(player.Pawn) or not container_screen() then return end
    local item, inventory, location, hovered = hovered_item()
    if not item then return end
    local hotbar = player.Pawn.QuickbarInventory
    if valid(hotbar) and valid(inventory) and inventory:GetFullName() == hotbar:GetFullName() then
        -- your own carry slot: put what you carry into the open container or mount
        if location == CARRY_SLOT and carrying(player.Pawn) then store_carried(player, player.Pawn) end
        return
    end
    local own = player.Pawn:GetFName():ToString()
    local sizes, wanted, saddle = {}, inventory:GetFName():ToString(), {}
    for _, slot in ipairs(FindAllOf("UMG_InventoryItem_C") or {}) do
        local other = valid(slot) and slot:IsVisible() and child(slot, "Inventory")
        if other and not other:GetFullName():find(own, 1, true) then
            local name = other:GetFName():ToString()
            if not sizes[name] then
                local chain, current = {}, slot
                for _ = 1, 12 do
                    current = current:GetOuter()
                    if not valid(current) then break end
                    chain[#chain + 1] = current:GetClass():GetFName():ToString()
                    if chain[#chain]:find("Saddle", 1, true) then saddle[name] = true end
                end
                if config.QolHotkey_debug == true then log("heavy: " .. name .. " inside " .. table.concat(chain, " < ")) end
            end
            sizes[name] = (sizes[name] or 0) + 1
        end
    end
    local smallest, count = math.huge, 0
    for name, size in pairs(sizes) do
        if not saddle[name] then
            smallest, count = math.min(smallest, size), count + 1
        end
    end
    -- a heavy slot shows the bulky visual; the size limit guards against that visual being on every slot
    local bulky = hovered.Visual_BulkySlot == true
    local bulky_shown = bulky and (sizes[wanted] or 99) <= 5
    if config.QolHotkey_debug == true then
        log(
            "heavy: " .. item .. " in " .. wanted .. ", " .. tostring(sizes[wanted]) .. " slots, smallest " .. smallest
                .. ", Visual_BulkySlot " .. tostring(hovered.Visual_BulkySlot) .. ", Visual_LightSlot "
                .. tostring(hovered.Visual_LightSlot)
        )
    end
    if not (bulky_shown or HEAVY_ITEMS[item:lower()]) then
        if saddle[wanted] then return end
        if count < 2 or sizes[wanted] ~= smallest then return end
    end
    if carrying(player.Pawn) then return log("heavy: your heavy slot is full") end
    player:OnServer_ShiftItem(inventory, location, player.Pawn.QuickbarInventory, CARRY_SLOT, 0)
end

-- The mouse in screen pixels, which is what SetMouseLocation takes. Nil when it cannot be read.
local function mouse_pixels(player)
    local ok, x, y = pcall(function()
        local layout = StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary")
        local at, scale = layout:GetMousePositionOnViewport(player), layout:GetViewportScale(player)
        return at.X * scale, at.Y * scale
    end)
    if ok and x then return x, y end
    log("mouse position: " .. tostring(x))
    return nil
end

-- The middle of the popup's first button (Destroy) in screen pixels. The game gives no position for a widget, so this
-- works it out from the popup's layout: the popup is in the middle of the screen, its row of buttons is centred in it
-- and ends 60 above its bottom edge. The popup's sizes are screen pixels, not scaled. Nil when it cannot be worked out.
-- shortcut: the 60 is read off the game's layout, so fix it if the game changes the popup.
local function button_pixels(player, popup, button)
    local ok, x, y = pcall(function()
        local view = StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary"):GetViewportSize(player)
        local dialog = child(popup, "SizeBox_Main"):GetDesiredSize()
        local row, size = button:GetParent():GetDesiredSize(), button:GetDesiredSize()
        local left = view.X / 2 - row.X / 2 + button.Slot.Padding.Left + size.X / 2
        local top = view.Y / 2 + dialog.Y / 2 - 60 - row.Y / 2
        return left, top
    end)
    if ok then return x, y end
    log("button position: " .. tostring(x))
    return nil
end

-- The game's confirmation popup and its first button while it is showing, else nil.
local function open_popup()
    for _, popup in ipairs(FindAllOf("ConfirmationPopupBase") or {}) do
        if valid(popup) and popup:IsVisible() then
            local button = child(popup, "OptionAButton")
            if button and button:IsVisible() then return popup, button end
        end
    end
    return nil
end

-- Moves the mouse to the popup's button when it appears, and back to back_x, back_y when the popup closes.
-- waited counts the polls so far, 100 ms apart.
local function follow_popup(player, back_x, back_y, waited, state)
    ExecuteWithDelay(100, function()
        in_game(function()
            local popup, button = open_popup()
            if popup then
                state.seen = true
                local x, y = nil, nil
                if not state.moved then x, y = button_pixels(player, popup, button) end
                if not state.moved then state.moved = true end
                if x then
                    log("destroy: popup button at " .. x .. ", " .. y)
                    player:SetMouseLocation(math.floor(x), math.floor(y))
                end
                return follow_popup(player, back_x, back_y, waited + 1, state)
            end
            if not state.seen and waited < 30 then return follow_popup(player, back_x, back_y, waited + 1, state) end
            if not state.seen then return log("destroy: no confirmation appeared") end
            player:SetMouseLocation(math.floor(back_x), math.floor(back_y))
            log("destroy: mouse back to " .. back_x .. ", " .. back_y)
        end)
    end)
end

-- Destroys the stack under the mouse the way the right-click menu does: the game shows its own confirmation, with
-- what you get back, and destroys it with the refund when you confirm. The mouse goes to the confirmation's button and
-- comes back to where it was when that closes. Unbound until you pick a key on the F8 screen.
function actions.destroy()
    local item, _, location, slot = hovered_item()
    if not item then return end
    local player = UEHelpers.GetPlayerController()
    local back_x, back_y = mouse_pixels(player)
    local ok, err = pcall(function () slot:OnContextMenuDestroyItemClicked(FName("Destroy"), 0) end)
    log("destroy: " .. item .. " at " .. tostring(location) .. ", " .. tostring(ok) .. " " .. tostring(err))
    if ok and back_x then follow_popup(player, back_x, back_y, 0, {}) end
end

-- Saves the prospect now with the game's own immediate save, the way its timer does. Only the host has the game mode.
function actions.quick_save()
    local mode = nil
    for _, found in ipairs(FindAllOf("IcarusGameModeSurvival") or {}) do
        if valid(found) and not found:GetFullName():find("Default__", 1, true) then mode = found end
    end
    if not mode then return log("quick save: no game mode here, only the host can save") end
    local ok, err = pcall(function () mode:ForceImmediateProspectSave() end)
    log("quick save: " .. tostring(ok) .. " " .. tostring(err))
end

-- Diagnostic for a mount at zero stamina, which ignores the sprint key so a sprint cannot be switched off. Logs the
-- mount's own sprint input events (which one is the press is not known yet) and its state when they fire.
-- The hook runs for the key press and then for the key release, and for each of them once per hooked function, a few
-- milliseconds apart. So count events: the first of a close pair starts a new event, and events alternate.
-- shortcut: a missed event throws the count off until 10 seconds pass without a sprint key event.
local EXHAUSTED = 0.25 -- of the mount's stamina, below this it counts as out of stamina
local last_event, last_was_press, press_next = 0, false, true
-- bWantsToSprint after the previous event, and as it was when the current event began
local wants_after, wants_before = false, false

local function is_press()
    local now = os.clock()
    if now - last_event > 10 then press_next = true end
    if now - last_event > 0.02 then
        last_was_press = press_next
        press_next = not press_next
        wants_before = wants_after
    end
    last_event = now
    return last_was_press
end

local MOUNT_CLASS = "/Game/BP/Mounts/BP_Mount_Base.BP_Mount_Base_C"
local sprint_hooked = false

local function hook_sprint()
    if sprint_hooked then return end
    sprint_hooked = true
    for _, number in ipairs({ "2", "3" }) do
        local event = "InpActEvt_Sprint_K2Node_InputActionEvent_" .. number
        local ok, err = pcall(RegisterHook, MOUNT_CLASS .. ":" .. event, function (self)
            local mount = self:get()
            -- a mount being dismounted or destroyed has null parts, and a property read on one crashes the game
            if not valid(mount) then return end
            local movement = mount.CharacterMovement
            if not valid(movement) then return end
            if config.QolHotkey_debug == true then -- the text below reads many properties: only build it when logged
                local state = {}
                pcall(function () mount:GetDesiredMovementState(state) end)
                log(
                    "sprint input " .. number .. ": bIsSprinting " .. tostring(mount.bIsSprinting) .. ", movement state "
                        .. tostring(state.MovementState) .. ", SprintingMovementState "
                        .. tostring(mount.SprintingMovementState) .. ", MovementBehaviourState "
                        .. tostring(mount.MovementBehaviourState) .. ", speed " .. tostring(movement.MaxWalkSpeed)
                        .. ", bWantsToSprint " .. tostring(movement.bWantsToSprint)
                )
            end
            -- Exhausted: the game refuses the key but keeps wanting to sprint, so the mount sprints again at every bit of
            -- stamina it regains. A sprint key press that leaves it on, without sprinting, is a request to stop.
            local press = is_press()
            local wants = movement.bWantsToSprint == true
            local stamina, maximum = nil, nil
            pcall(function () stamina, maximum = mount.ActorState:GetStamina(), mount.ActorState:GetMaxStamina() end)
            if config.QolHotkey_debug == true then
                log("  that was the key " .. (press and "press" or "release")
                        .. ", wanted sprint before it: " .. tostring(wants_before)
                        .. ", stamina " .. tostring(stamina)
                        .. "/" .. tostring(maximum))
            end
            -- out of stamina: unknown stamina counts as not out, so the game is left alone
            local exhausted = stamina ~= nil and (maximum or 0) > 0 and stamina / maximum < EXHAUSTED
            -- The game's own input code has already set the flag when this runs, so a flag that is on proves nothing.
            -- On a press that turned it on, it was off before. Exhausted, the game refuses and leaves it on as it was.
            -- At any other time the hook only logs.
            local cancel = config.mount_sprint_cancel ~= false and press and wants and wants_before and exhausted
            if cancel and mount.bIsSprinting ~= true then
                movement.bWantsToSprint = false
                wants = false
                log("  exhausted sprint cancelled, bWantsToSprint now " .. tostring(movement.bWantsToSprint))
            end
            wants_after = wants
            if config.QolHotkey_debug == true then -- a timer for the log alone
                ExecuteWithDelay(250, function ()
                    in_game(function ()
                        log("  250 ms after " .. number .. ": bIsSprinting " .. tostring(mount.bIsSprinting))
                    end)
                end)
            end
        end)
        log("hook " .. number .. ": " .. tostring(ok) .. " " .. tostring(err))
        if not ok then sprint_hooked = false end
    end
end

-- the mount blueprint is not loaded when the mod starts, so hook it when the first mount appears
hook_sprint()
if not sprint_hooked then
    NotifyOnNewObject(MOUNT_CLASS, function () ExecuteWithDelay(500, function () in_game(hook_sprint) end) end)
end

-- Clicks Take All on the fishing trap, where the game's own key does nothing. Other containers and benches already
-- work with the game's key, so they are left to it.
function actions.take_all()
    if already_searching("take_all") or in_amount_box("take_all") then return end
    local screen
    for _, widget in ipairs(FindAllOf("UMG_Fishing_Trap_C") or {}) do -- closed ones can linger, so take the visible one
        if valid(widget) and widget:IsVisible() then screen = widget end
    end
    if not screen then return log("take all: no fishing trap open") end
    click(child(screen, "TakeAllButtonInput"), "take all")
end

-- Puts the carried item into the first empty slot of the open container, or the one you are looking at, then closes it.
function actions.carry()
    if already_searching("carry") or in_amount_box("carry") then return end
    local player = UEHelpers.GetPlayerController()
    if not valid(player) or not valid(player.Pawn) then return end
    local pawn = player.Pawn
    if not carrying(pawn) then return log("carry: nothing carried") end
    if not container_screen() and player.bShowMouseCursor == true then
        return log("carry: another screen is open")
    end
    -- the game leaves the item in your hands when an inventory refuses it, so try the next one
    local function shift(targets, index)
        -- this runs again 400 ms later: the player, pawn or container may be gone by then
        if not (valid(player) and valid(pawn)) then return end
        targets = targets or empty_slots(pawn)
        index = index or 1
        if not carrying(pawn) then
            -- stored: close the container. On the first try there is nothing to store and nothing to close.
            local screen = container_screen()
            if index > 1 and screen then close_container(screen) end
            return
        end
        local target = targets[index]
        if not target then return log(index == 1 and "carry: the container has no empty slot" or "carry: refused") end
        if not valid(target.inventory) or not valid(pawn.QuickbarInventory) then return log("carry: container gone") end
        if config.QolHotkey_debug == true then log("carry: into slot " .. target.first .. " of " .. target.inventory:GetFullName()) end
        player:OnServer_ShiftItem(pawn.QuickbarInventory, CARRY_SLOT, target.inventory, target.first, 0)
        ExecuteWithDelay(400, function () in_game(function () shift(targets, index + 1) end) end)
    end
    select_carry_slot(player, pawn, function ()
        if not (valid(player) and valid(pawn)) then return end
        if container_screen() then return shift() end
        if player.bShowMouseCursor == true then return log("carry: another screen is open") end
        pawn:OnInteract(looking_at_mount(pawn) and HOLD or TAP)
        when_open("carry", function () shift() end, 40)
    end)
end

-- Calls each(owner class name, class) for an object's class and every class it inherits from.
local function classes(object, each)
    pcall(function ()
        local class = object:GetClass()
        while valid(class) do
            each(class:GetFName():ToString(), class)
            class = class:GetSuperStruct()
        end
    end)
end

local watched = {} -- functions already being watched

-- Log every visible button and label, and the open screen's functions to find pressable buttons.
local function log_widgets()
    local open = child(interface(), "CurrentDynamicWidget")
    if open then
        log("open screen: " .. open:GetFullName())
        pcall(function ()
            open:GetClass():ForEachFunction(function (found) log("  function " .. found:GetFName():ToString()) end)
        end)
    end
    for _, class in ipairs({ "Button", "TextBlock" }) do
        for _, widget in ipairs(FindAllOf(class) or {}) do
            pcall(function ()
                if not widget:IsVisible() then return end
                local label = class == "TextBlock" and " = " .. widget:GetText():ToString() or ""
                log(class .. ": " .. widget:GetFullName() .. label)
            end)
        end
    end
end

-- Logs the functions and properties of an object, and of what it inherits from, whose names contain a word.
local function log_members(object, label, words)
    classes(object, function (owner, class)
        for _, kind in ipairs({ "Function", "Property" }) do
            pcall(function ()
                class["ForEach" .. kind](class, function (found)
                    local name = found:GetFName():ToString()
                    for _, word in ipairs(words) do
                        if name:lower():find(word, 1, true) then
                            return log(label .. " " .. owner .. " " .. kind:lower() .. " " .. name)
                        end
                    end
                end)
            end)
        end
    end)
end

local dumped = false

function actions.debug_key()
    -- once per game start: every class, function and property name, to find the game's own functions offline
    if not dumped and type(DumpAllObjects) == "function" then
        dumped = true
        log("object dump: " .. tostring(pcall(DumpAllObjects)) .. ", written to UE4SS_ObjectDump.txt")
    end
    local player = UEHelpers.GetPlayerController()
    if valid(player) and valid(player.Pawn) then
        log("looking at: " .. describe_look(player.Pawn))
        log("pawn: " .. player.Pawn:GetFullName())
        local words = { "destroy", "sprint", "stamina", "mount", "ride" }
        log_members(player.Pawn, "pawn", words)
        log_members(player, "controller", words)
        local out = {}
        local ok, err = pcall(function () player.Pawn:GetDesiredMovementState(out) end)
        log("movement state: " .. tostring(ok) .. " " .. tostring(err) .. " out=" .. tostring(out.MovementState))
    end
    log_widgets()
    local screen, kind = crafting_screen()
    if not screen then return log_fonts() end
    log(kind .. " screen: " .. screen:GetFullName())
    log("  SearchBox: " .. (search_box(screen) and "found" or "missing"))
    for _, name in ipairs({ "MinButton", "MaxButton", "CraftButton", "CraftButton2", "CraftingAmount" }) do
        log("  " .. name .. ": " .. (child(screen, name) and "found" or "missing"))
    end
end

-- the game's names for the mouse buttons a hotkey can use
local MOUSE_IN_GAME = { MIDDLEMOUSEBUTTON = "MOUSE3", THUMBMOUSEBUTTON = "MOUSE4", THUMBMOUSEBUTTON2 = "MOUSE5" }

-- Key -> the game actions bound to it, from the saved bindings. Empty if the file cannot be read.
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
local ACTION_ORDER = {
    "search_character", "search_bench", "max_craft", "craft", "deploy", "carry", "take_all", "stack", "stack_sort",
    "destroy", "quick_save", "menu_key", "debug_key"
}

local KEYS = {} -- every key a hotkey can use
for code = string.byte("A"), string.byte("Z") do
    KEYS[#KEYS + 1] = string.char(code)
end
for number = 1, 12 do
    KEYS[#KEYS + 1] = "F" .. number
end
for _, key in ipairs({ "INSERT", "MOUSE3", "MOUSE4", "MOUSE5" }) do
    KEYS[#KEYS + 1] = key
end
-- where UE4SS calls a key something else
local UE4SS_NAMES = { INSERT = "INS", MOUSE3 = "MIDDLE_MOUSE_BUTTON", MOUSE4 = "XBUTTON_ONE", MOUSE5 = "XBUTTON_TWO" }
local DISPLAY = { INSERT = "Insert", MOUSE3 = "Mouse3", MOUSE4 = "Mouse4", MOUSE5 = "Mouse5" }
local usable = {}
for _, key in ipairs(KEYS) do
    usable[key] = true
end

-- "Crafting", "Interact" and "HotbarBackpack" in a hotkey looks up the key set in the game keybindings.
local game_key = { CRAFTING = "O", INTERACT = "F", HOTBARBACKPACK = "G" }
for key, actions_on_key in pairs(bound_in_game) do
    for action in pairs(actions_on_key) do
        local word = action:upper()
        if word == "HOTBARBACKSLOT" then word = "HOTBARBACKPACK" end -- "Hotbar Backpack" in the game's menu
        if game_key[word] and usable[key:upper()] then game_key[word] = key:upper() end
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

-- Formats key and modifiers into the text for a hotkey, e.g. "Ctrl-Shift-C".
local function combo_text(held, key)
    local parts = {}
    for _, modifier in ipairs(MODIFIERS) do
        if held[modifier[1]] then parts[#parts + 1] = modifier[3] end
    end
    parts[#parts + 1] = DISPLAY[key] or key
    return table.concat(parts, "-")
end

local bound = {} -- hotkey id -> action

-- Works out what each hotkey does from the config. Runs again after the configuration screen changes.
local function apply()
    bound, typed = {}, {}
    for _, name in ipairs(ACTION_ORDER) do
        local combo = config[name] or (name == "menu_key" and "F8") or ""
        -- the debug key for troubleshooting and logging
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

local screen = make_screen({
    config = config,
    names = names,
    bound_in_game = bound_in_game,
    game_key = game_key,
    dir = settings_dir,
    parse = parse,
    combo = combo_text,
    apply = apply,
    log = log,
    valid = valid,
    player = function () return UEHelpers.GetPlayerController() end
})

-- A reload leaves the old copy's screen on the display, with the game's input blocked. Saving a hotkey reloads too, so
-- the screen comes back as a new one.
ExecuteWithDelay(500, function () in_game(function () if screen.remove_stale() then screen.show() end end) end)

-- While the screen is open every key goes to it. Otherwise a bound hotkey runs its action.
local function on_key(key, held)
    local id = identify(held, key)
    local heavy = id == "CTRL+MOUSE" and config.heavy_ctrl_click ~= false -- fixed key: see actions.heavy_to_player
    if not bound[id] and not heavy and not screen.flagged() then return end
    in_game(function ()
        if screen.is_open() then
            return screen.press(key, held)
        end
        if heavy then return actions.heavy_to_player() end
        local name = bound[id]
        if name == "menu_key" then return screen.show() end
        -- only plain keys are typing; the search hotkeys handle a focused box themselves
        if name and next(held) == nil and not name:find("^search_") and typing_in_box() then return end
        if name then
            actions[name]()
        end
    end)
end

-- the hotbar slot of the bag a number key opened last, and only while that screen is open
local opened_bag = nil

-- The hotbar and the name of the bag in hotbar slot `index` (0 to 9), else nil.
local function bag_in_slot(pawn, index)
    local hotbar = child(pawn, "QuickbarInventory")
    if not hotbar then return nil end
    local wanted = hotbar:GetFullName()
    for _, slot in ipairs(FindAllOf("UMG_InventoryItem_C") or {}) do
        local inventory = valid(slot) and (child(slot, "Inventory") or child(slot, "CachedInventory"))
        if inventory and slot.CurrentLocation == index and inventory:GetFullName() == wanted then
            local item = row_name(slot.Item) or row_name(slot.CachedItem)
            if item and uses[item:lower()] == "Open_Inventory" then return hotbar, item end
        end
    end
    return nil
end

-- Opens the bag in hotbar slot `index` (0 to 9) once the game has selected it. Other items are left alone.
-- If the game never selects it (the slot was already selected, and the key deselected it), the bag opens anyway.
local function open_bag(index, tries)
    ExecuteWithDelay(100, function ()
        in_game(function ()
            local player = UEHelpers.GetPlayerController()
            -- not from a menu or the chat, where a number is just typing
            if not valid(player) or player.bShowMouseCursor == true or not valid(player.Pawn) then return end
            if player.Pawn.FocusedQuickbarSlot ~= index and tries > 1 then return open_bag(index, tries - 1) end
            local hotbar, item = bag_in_slot(player.Pawn, index)
            if not hotbar then return end
            log("open bag: " .. item .. " in slot " .. index)
            opened_bag = index
            player:OnServer_UseItem(hotbar, index, { Value = FName("Open_Inventory") }, player.Pawn)
        end)
    end)
end

-- The game's hotbar keys, 1 to 9 and then 0. The game still selects the slot itself.
local NUMBER_KEYS = { "ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE", "ZERO" }
for number, name in ipairs(NUMBER_KEYS) do
    if Key[name] then
        RegisterKeyBind(Key[name], function ()
            if config.number_opens_bags ~= true or screen.flagged() then return end
            in_game(function ()
                if typing_in_box() then return end
                local open = container_screen()
                local player = UEHelpers.GetPlayerController()
                local index = number - 1
                if not open then opened_bag = nil end
                if open and valid(player) and bag_in_slot(player.Pawn, index) then
                    close_container(open)
                    if opened_bag == index then
                        opened_bag = nil
                        return
                    end
                    -- another bag: close this one, then open the one pressed
                    local wait = remote_session() and 200 or 100
                    return ExecuteWithDelay(wait, function () in_game(function () open_bag(index, 8) end) end)
                end
                open_bag(index, 8)
            end)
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
        local run = function () on_key(key, held) end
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
