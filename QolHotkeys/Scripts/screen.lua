-- The hotkey configuration screen, laid out like the game's Controls tab and worked with the mouse. The game's
-- input is blocked while it is open.
local ROWS = {
    {
        id = "search_character",
        label = "Character crafting search",
        follows = "Crafting",
        about = "Opens crafting at search."
    },
    {
        id = "search_bench",
        label = "Bench search",
        follows = "Interact",
        about = "Opens bench at search."
    },
    {
        id = "max_craft",
        label = "Craft max quantity",
        about = "Clicks Max Quantity and Craft."
    },
    {
        id = "craft",
        label = "Craft current quantity",
        about = "Clicks Craft at current quantity."
    },
    {
        id = "deploy",
        label = "Deploy or consume",
        about = "Deploys or consumes item under mouse cursor."
    },
    {
        id = "carry",
        label = "Store carried item",
        follows = "HotbarBackpack",
        action = "HotbarBackSlot",
        about = "Stores the carried item in a container, then closes it."
    },
    {
        id = "take_all",
        label = "Take all from fishing trap",
        about = "Clicks Take All on an open fishing trap, where the game's own key does nothing."
    },
    {
        id = "stack",
        label = "Add to stacks",
        about = "Opens the container or bench you look at and clicks Add To Stacks."
    },
    {
        id = "close_after_stack",
        label = "Close after adding to stacks",
        toggle = true,
        about = "Closes the screen after Add to stacks."
    },
    {
        id = "sort_inventory_after_stack",
        label = "Sort player inventory",
        toggle = true,
        about = "Also sorts your inventory after Add to stacks."
    },
    {
        id = "stack_sort",
        label = "Add to stacks and sort",
        about = "Opens it, clicks Add To Stacks, then sorts the container."
    },
    {
        id = "close_after_sort",
        label = "Close after stacks and sort",
        toggle = true,
        about = "Closes the screen after Add to stacks and sort."
    },
    {
        id = "sort_inventory_after_sort",
        label = "Sort player inventory",
        toggle = true,
        about = "Also sorts your inventory after Add to stacks and sort."
    },
    {
        id = "destroy",
        label = "Destroy item",
        about = "Destroys the stack under the mouse with confirmation dialog."
    },
    {
        id = "quick_save",
        label = "Quick save",
        about = "Saves the prospect now, without waiting for the game's own timer. Only in a session you host."
    },
    {
        id = "number_opens_bags",
        label = "Number keys open bags",
        toggle = true,
        alone = true,
        about = "Selecting a bag with 1 to 0 on the hotbar opens it. Pressing it again closes it,"
            .. " and another bag's key swaps to that bag."
    },
    {
        id = "heavy_ctrl_click",
        label = "Ctrl-Click heavy items",
        toggle = true,
        alone = true,
        about = "Ctrl-click moves heavy items (a mount's heavy slot, fuel and water tanks, oil barrels) to your heavy slot,"
            .. " and from your heavy slot into the open mount or container."
    },
    {
        id = "mount_sprint_cancel",
        label = "Sprint to cancel exhausted mount sprint",
        toggle = true,
        alone = true,
        about = "Stops an exhausted mount sprinting again as it regains stamina."
    },
    {
        id = "step_delay",
        label = "Add to stacks delay",
        slider = true,
        about = "Seconds to wait between the steps of Add to stacks, doubled in someone else's game."
            .. " Raise it if a step gets missed."
    }
}
-- the shipped hotkeys, for Restore Defaults
local DEFAULTS = {
    search_character = "Shift-Crafting",
    search_bench = "Shift-Interact",
    max_craft = "Shift-B",
    craft = "Alt-Shift-B",
    deploy = "Shift-D",
    carry = "Shift-HotbarBackpack",
    take_all = "Q",
    stack = "V",
    stack_sort = "Shift-V",
    destroy = "",
    quick_save = "F5",
    close_after_stack = false,
    close_after_sort = false,
    sort_inventory_after_stack = false,
    sort_inventory_after_sort = false,
    step_delay = 0.1,
    number_opens_bags = false,
    heavy_ctrl_click = true,
    mount_sprint_cancel = true
}
local MOVES = { MoveForward = true, MoveBack = true, MoveLeft = true, MoveRight = true }

return function (api)
    local BRIGHT_TEXT = { R = 0.85, G = 0.85, B = 0.85, A = 1 }
    local GREEN_TEXT = { R = 0.65, G = 0.77, B = 0.41, A = 1 }
    local config, names = api.config, api.names
    config.menu_key = config.menu_key or "F8"
    local open, mode, row, had_cursor = false, "list", 0, false
    local widget, canvas, font, pending, question, message = nil, nil, nil, nil, "", ""
    local targets, hovered, panel = {}, nil, nil -- what the mouse can click, and the text on the right

    local function shown(action)
        return names[action] or action
    end

    local function row_label(id)
        for _, item in ipairs(ROWS) do
            if item.id == id then return item.label end
        end
        return "Diagnostics"
    end

    -- Writes config.lua beside this file, so changes survive a restart.
    local function save()
        local lines = {
            "-- Hotkeys for QolHotkeys, written by the configuration screen. Use \"\" to turn one off.",
            "-- Format: any of SHIFT, CTRL, ALT and then a key, joined by \"-\" or \"+\".",
            "-- Keys: A to Z, F1 to F12, Insert, Mouse3 (middle), Mouse4 and Mouse5 (side).",
            "-- \"Crafting\", \"Interact\" and \"HotbarBackpack\" mean the keys you have bound to those in the game.",
            "return {"
        }
        for _, name in ipairs({
            "search_character",
            "search_bench",
            "max_craft",
            "craft",
            "deploy",
            "carry",
            "take_all",
            "stack",
            "stack_sort",
            "destroy",
            "quick_save",
            "menu_key",
            "debug_key"
        }) do
            lines[#lines + 1] = string.format("    %s = %q,", name, config[name] or "")
        end
        for _, name in ipairs({
            "sort_inventory_after_stack",
            "close_after_stack",
            "sort_inventory_after_sort",
            "close_after_sort",
            "number_opens_bags",
            "heavy_ctrl_click",
            "mount_sprint_cancel"
        }) do
            lines[#lines + 1] = "    " .. name .. " = " .. tostring(config[name] == true) .. ","
        end
        lines[#lines + 1] = string.format("    step_delay = %.2f,", tonumber(config.step_delay) or 0.1)
        lines[#lines + 1] = "    QolHotkey_debug = " .. tostring(config.QolHotkey_debug == true)
            .. ", -- true turns on the debug key"
        lines[#lines + 1] = "}\n"
        local file = api.dir and io.open(api.dir .. "config.lua", "w")
        if not file then
            message = "Could not write config.lua. The change lasts until you quit."
            return api.log("cannot write config.lua")
        end
        file:write(table.concat(lines, "\n"))
        file:close()
    end

    -- Game actions on a key that this row's hotkey would also set off: movement ones apart from the rest.
    local function game_uses(item, key)
        local others, moves = {}, {}
        for action in pairs(api.bound_in_game[key] or {}) do
            if MOVES[action] then
                moves[#moves + 1] = shown(action)
            elseif action ~= (item.action or item.follows) then
                others[#others + 1] = shown(action)
            end
        end
        table.sort(others)
        table.sort(moves)
        return others, moves
    end

    -- A row's hotkey, what to say about it, the key, and what else that key does in the game.
    local function describe(item)
        if item.slider then return "", { item.about }, nil, {} end
        if item.toggle then return config[item.id] == true and "ON" or "OFF", { item.about }, nil, {} end
        local id, key, held = api.parse(config[item.id] or "")
        if not id then return "-", { item.about }, nil, {} end
        local about = { item.about }
        for _, other in ipairs(ROWS) do
            if not other.toggle and not other.slider and other.id ~= item.id and api.parse(config[other.id] or "") == id then
                about[#about + 1] = "Same as " .. other.label
            end
        end
        local conflicts, moves = game_uses(item, key)
        for _, name in ipairs(moves) do
            conflicts[#conflicts + 1] = name
        end
        return api.combo(held, key), about, key, conflicts, #moves > 0
    end

    -- Colours and places are taken from the game's Controls tab. Positions are on a 1920 x 1080 page.
    local function colour(r, g, b, a)
        return { R = r, G = g, B = b, A = a or 1 }
    end
    local BACK, ROW, ALT = colour(0.0103, 0.0103, 0.0103), colour(0.019, 0.019, 0.019), colour(0.013, 0.013, 0.013)
    local HOVER, AMBER, BUTTON = colour(0.21, 0.21, 0.21), colour(0.65, 0.36, 0.002), colour(0.036, 0.042, 0.027)
    local BUTTON_HOVER = colour(0.12, 0.14, 0.08)
    local GREEN, DARK, WHITE = colour(0.65, 0.77, 0.41), colour(0.008, 0.008, 0.008), colour(0.8, 0.8, 0.8)
    local DIM = colour(0.2, 0.2, 0.2)
    local CENTRE = { X = 0.5, Y = 0.5 }
    local SPACING = 100 -- thousandths of the font size
    local KEY_TEXT = 7 -- from a key box's top to its text, which centres size 13 in a box 38 high
    local BLOCKS, PASSES = 0, 3 -- widget visibility: takes the mouse, or lets it through to what is below

    local function new(class, owner)
        return StaticConstructObject(StaticFindObject("/Script/UMG." .. class), owner)
    end
    -- the screen's widget is named, so a reloaded script can find the one its old copy left on the display
    local WIDGET_NAME = "QolHotkeysScreen"

    -- The font of the game's Controls tab, asked for by name. Its style is the one most of the game's labels use,
    -- never an italic one.
    local FONT = "/Game/Fonts/Font_Industry.Font_Industry"

    local function find_font()
        local object = StaticFindObject(FONT)
        if not api.valid(object) then return nil end
        local count, faces = {}, {}
        for _, block in ipairs(FindAllOf("TextBlock") or {}) do
            local used = api.valid(block) and block.Font.FontObject
            if used and api.valid(used) and used:GetFullName():find(FONT, 1, true) then
                local name = block.Font.TypefaceFontName:ToString()
                count[name] = (count[name] or 0) + 1
                faces[name] = block.Font.TypefaceFontName
            end
        end
        local names = {}
        for name in pairs(count) do
            names[#names + 1] = name
        end
        table.sort(names, function (x, y)
            if count[x] ~= count[y] then return count[x] > count[y] end
            return x < y
        end)
        local plain, heavy, seen = nil, nil, {}
        for _, name in ipairs(names) do
            seen[#seen + 1] = name .. " x" .. count[name]
            if not name:find("Italic") then
                plain = plain or name
                -- key boxes use a heavier style when the game has one loaded
                if not heavy and (name:find("Medium") or name:find("Demi") or name:find("Bold")) then heavy = name end
            end
        end
        api.log("screen font: " .. object:GetFullName()
                .. ", style " .. tostring(plain)
                .. ", keys " .. tostring(heavy or plain)
                .. ", loaded: " .. table.concat(seen, ", "))
        return { object = object, face = faces[plain], heavy = faces[heavy] or faces[plain] }
    end

    local function add(child, x, y, width, height)
        local slot = canvas:AddChildToCanvas(child)
        slot:SetAnchors({ Minimum = CENTRE, Maximum = CENTRE })
        slot:SetPosition({ X = x - 960, Y = y - 540 })
        slot:SetSize({ X = width, Y = height })
        return slot
    end

    local function rect(x, y, width, height, fill, visibility)
        local image = new("Image", canvas)
        image:SetColorAndOpacity(fill)
        image:SetVisibility(visibility or PASSES)
        return image, add(image, x, y, width, height)
    end

    -- The engine has no rounded box and does not smooth a rectangle's edges, so the corners are drawn a screen
    -- pixel at a time, each as solid as the share of it that the curve covers.
    local pixel, radius = 0.5, 3 -- one screen pixel in interface units, and the radius in pixels, for a 4K screen

    local function measure_pixels(player)
        local ok, scale = pcall(function ()
            return StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary"):GetViewportScale(player)
        end)
        if ok and type(scale) == "number" and scale > 0 then
            pixel, radius = 1 / scale, math.max(2, math.floor(1.5 * scale + 0.5))
        end
    end

    local function covered(column, line)
        local inside = 0
        for i = 0.125, 1, 0.25 do
            for j = 0.125, 1, 0.25 do
                if (radius - column - i) ^ 2 + (radius - line - j) ^ 2 <= radius ^ 2 then inside = inside + 1 end
            end
        end
        return inside / 16
    end

    -- { x, y, width, height, solidness } for each piece of a rounded box
    local function pieces(x, y, width, height)
        local edge = radius * pixel
        local list = {
            { x, y + edge, width, height - 2 * edge, 1 }, { x + edge, y, width - 2 * edge, edge, 1 },
            { x + edge, y + height - edge, width - 2 * edge, edge, 1 }
        }
        for line = 0, radius - 1 do
            for column = 0, radius - 1 do
                local share = covered(column, line)
                local left, top = x + column * pixel, y + line * pixel
                local right, bottom = x + width - (column + 1) * pixel, y + height - (line + 1) * pixel
                for _, corner in ipairs({ { left, top }, { right, top }, { left, bottom }, { right, bottom } }) do
                    list[#list + 1] = { corner[1], corner[2], pixel, pixel, share }
                end
            end
        end
        return list
    end

    local function rounded(x, y, width, height, fill)
        local images, slots = {}, {}
        for number, part in ipairs(pieces(x, y, width, height)) do
            images[number], slots[number] = rect(
                part[1], part[2], part[3], part[4], colour(fill.R, fill.G, fill.B, fill.A * part[5])
            )
        end
        return images, slots
    end

    -- justify: 0 left, 1 centred, 2 right
    local function text(value, x, y, width, fill, size, justify, heavy)
        local block = new("TextBlock", canvas)
        local style = block.Font
        style.Size = size or 11
        style.LetterSpacing = SPACING
        if font then
            style.FontObject = font.object
            local face = heavy and font.heavy or font.face
            if face then style.TypefaceFontName = face end
        end
        block:SetFont(style)
        block:SetColorAndOpacity({ SpecifiedColor = fill, ColorUseRule = 0 })
        block:SetJustification(justify or 0)
        block:SetText(FText(value))
        block:SetVisibility(PASSES)
        local _, breaks = value:gsub("\n", "")
        return block, add(block, x, y, width, (breaks + 1) * (size or 11) * 1.8)
    end

    local function wrap(value, limit)
        local lines = {}
        for paragraph in (value .. "\n"):gmatch("([^\n]*)\n") do
            local line = ""
            for word in paragraph:gmatch("%S+") do
                if line == "" then
                    line = word
                elseif #line + #word < limit then
                    line = line .. " " .. word
                else
                    lines[#lines + 1], line = line, word
                end
            end
            lines[#lines + 1] = line
        end
        return table.concat(lines, "\n")
    end

    -- A rectangle the mouse can hover and click.
    local function target(x, y, width, height, normal, hover, click, number)
        local image = rect(x, y, width, height, normal, BLOCKS)
        targets[#targets + 1] = { image = image, normal = normal, hover = hover, click = click, row = number }
    end

    local function button(value, x, y, width, click)
        rect(x, y, width, 38, DIM)
        target(x + 1, y + 1, width - 2, 36, BUTTON, BUTTON_HOVER, click)
        text(value, x, y + 10, width, GREEN, 10, 1)
    end

    -- About 11 units a letter at size 13, padded like the game's boxes. One letter gets a square.
    local function key_width(name)
        return math.max(38, 24 + 11 * #name)
    end

    -- One box per key, centred, as the game draws a binding.
    local function key_boxes(combo, centre, y, left)
        local parts, widths, total = {}, {}, -6
        for part in combo:gmatch("[^-]+") do
            parts[#parts + 1] = part:upper()
            widths[#parts] = key_width(part)
            total = total + widths[#parts] + 6
        end
        local x = left or centre - total / 2
        for number, part in ipairs(parts) do
            rounded(x, y, widths[number], 38, GREEN)
            text(part, x, y + KEY_TEXT, widths[number], DARK, 13, 1, true)
            x = x + widths[number] + 6
        end
        return x
    end

    -- The menu key in a key box, then how to change it. 420 centres the line, going by the game font's width.
    local function opener_note()
        local _, key, held = api.parse(config.menu_key or "F8")
        local after = key_boxes(key and api.combo(held, key) or "-", nil, 64, 420)
        text(
            "OPENS THIS SCREEN. TO CHANGE IT, EDIT MENU_KEY IN UE4SS\\MODS\\QOLHOTKEYS\\CONFIG.LUA " .. "AND RESTART ICARUS.",
            after + 4, 73, 1400, GREEN, 11
        )
    end

    -- The right-hand side: about the row under the mouse, then what its key does in the game.
    local RIGHT, LINE = 1394, 20

    local function make_panel()
        local made = {}
        made.about = text("", RIGHT, 260, 480, GREEN, 12)
        made.title, made.title_slot = text("", RIGHT, 260, 480, WHITE, 12)
        made.name, made.name_slot = text("", RIGHT, 260, 480, GREEN, 12)
        made.boxes, made.box_slots = rounded(RIGHT, 260, 38, 38, GREEN)
        made.letter, made.letter_slot = text("", RIGHT, 260, 38, DARK, 13, 1, true)
        made.warning, made.warning_slot = text("", RIGHT, 260, 480, GREEN, 12)
        return made
    end

    local function fill_panel()
        local number = hovered and hovered.row
        local parts, key, conflicts, moves = {}, nil, {}, false
        if message ~= "" then parts[#parts + 1] = message end
        if number then
            local _, about, used, others, moved = describe(ROWS[number])
            key, conflicts, moves = used, others, moved
            for _, line in ipairs(about) do
                parts[#parts + 1] = line
            end
            local item = ROWS[number]
            parts[#parts + 1] = item.slider and "Click the bar to set it." or item.toggle and "Click to turn on or off."
                or "Click to change. Delete turns it off."
        end
        local said = wrap(table.concat(parts, "\n\n"):upper(), 38)
        panel.about:SetText(FText(said))

        local shown = #conflicts > 0
        local name = table.concat(conflicts, ", "):upper()
        for _, image in ipairs(panel.boxes) do
            image:SetVisibility(shown and PASSES or 1)
        end -- 1 is collapsed
        panel.title:SetText(FText(shown and "ICARUS HOTKEY CONFLICT" or ""))
        panel.name:SetText(FText(name))
        panel.letter:SetText(FText(shown and key or ""))
        panel.warning:SetText(FText(moves and "CHARACTER MAY MOVE SLIGHTLY" or ""))
        if not shown then return end
        local _, breaks = said:gsub("\n", "")
        -- a blank line and one more below the description
        local y = 260 + (breaks + 3) * LINE
        local width = key_width(key)
        local beside = RIGHT + 10 * #name + 16 -- the game font is about 10 units a letter at this size
        local function move(slot, x, top)
            slot:SetPosition({ X = x - 960, Y = top - 540 })
        end
        move(panel.title_slot, RIGHT, y)
        move(panel.name_slot, RIGHT, y + 41)
        for number, part in ipairs(pieces(beside, y + 32, width, 38)) do
            move(panel.box_slots[number], part[1], part[2])
            panel.box_slots[number]:SetSize({ X = part[3], Y = part[4] })
        end
        move(panel.letter_slot, beside, y + 32 + KEY_TEXT)
        panel.letter_slot:SetSize({ X = width, Y = 30 })
        move(panel.warning_slot, RIGHT, y + 70 + LINE)
    end

    local function close()
        open = false
        if api.valid(widget) then widget:RemoveFromParent() end
        widget, canvas, targets, hovered = nil, nil, {}, nil
        local player = api.player()
        player.bShowMouseCursor = had_cursor
        local library = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
        if had_cursor then
            library:SetInputMode_GameAndUIEx(player, nil, 0, false)
        else
            library:SetInputMode_GameOnly(player)
        end
    end

    local render, commit

    local function start_capture(number)
        mode, row, message = "capture", number, ""
    end

    local function ask_restore()
        mode, question, message = "prompt", { ask = "Restore the default QoL hotkeys?" }, ""
        pending = function ()
            for name, combo in pairs(DEFAULTS) do
                config[name] = combo
            end
            mode = "list"
            api.apply()
            save()
        end
    end

    local CHIP, PANEL = colour(0.006, 0.006, 0.006), colour(0.019, 0.019, 0.019)
    local CHIP_TEXT, BRIGHT = colour(0.2, 0.2, 0.2), colour(0.85, 0.85, 0.85)

    -- a thin bar turned to an angle, for the tick and the cross
    local function stroke(x, y, width, angle, fill)
        rect(x, y, width, 3, fill):SetRenderTransformAngle(angle)
    end

    local function outline(x, y, width, height, fill)
        rect(x, y, width, 1, fill)
        rect(x, y + height - 1, width, 1, fill)
        rect(x, y, 1, height, fill)
        rect(x + width - 1, y, 1, height, fill)
    end

    -- One centred line made of words, green names and key boxes, side by side whatever the font's widths are.
    -- Each part is { value, colour } or { value, box = true }.
    local function sentence(y, parts)
        local row = new("HorizontalBox", canvas)
        row:SetVisibility(PASSES)
        for _, part in ipairs(parts) do
            local owner = row
            if part.box then
                owner = new("Border", row)
                owner:SetBrushColor(GREEN)
                owner:SetPadding({ Left = 12, Top = 5, Right = 12, Bottom = 5 })
            end
            local block = new("TextBlock", owner)
            local style = block.Font
            style.Size = part.box and 13 or 17
            style.LetterSpacing = SPACING
            if font then
                style.FontObject = font.object
                local face = part.box and font.heavy or font.face
                if face then style.TypefaceFontName = face end
            end
            block:SetFont(style)
            block:SetColorAndOpacity({ SpecifiedColor = part.box and DARK or part[2], ColorUseRule = 0 })
            block:SetText(FText(part[1]))
            if part.box then owner:SetContent(block) end
            row:AddChildToHorizontalBox(part.box and owner or block):SetVerticalAlignment(2) -- centred
        end
        local slot = add(row, 960, y, 0, 0)
        slot:SetAutoSize(true)
        slot:SetAlignment({ X = 0.5, Y = 0 })
    end

    -- question = { key, name, ask } for a clash, or { ask } alone
    local function dialog()
        targets = {}
        local blur = new("BackgroundBlur", canvas)
        blur:SetBlurStrength(6)
        blur:SetVisibility(PASSES)
        add(blur, 0, 0, 1920, 1080)
        rect(-960, -540, 3840, 2160, colour(0, 0, 0, 0.6), BLOCKS)
        rect(560, 408, 800, 264, PANEL)
        for _, corner in ipairs({
            { 560, 408, 1, 1 },
            { 1360, 408, -1, 1 },
            { 560, 672, 1, -1 },
            { 1360, 672, -1, -1 }
        }) do
            local x, y, right, down = corner[1], corner[2], corner[3], corner[4]
            rect(math.min(x, x + right * 20), math.min(y, y + down * 2), 20, 2, BRIGHT)
            rect(math.min(x, x + right * 2), math.min(y, y + down * 20), 2, 20, BRIGHT)
        end

        if question.key then
            sentence(454, question.parts)
            text(question.ask, 580, 504, 760, BRIGHT, 17, 1)
        else
            text(question.ask, 580, 476, 760, BRIGHT, 17, 1)
        end

        target(680, 572, 270, 60, BUTTON, BUTTON_HOVER, function ()
            mode = "list"
            pending()
        end)
        outline(680, 572, 270, 60, GREEN)
        stroke(776, 604, 10, 45, GREEN)
        stroke(781, 600, 20, -45, GREEN)
        text("OK", 812, 586.5, 60, GREEN, 17)
        target(970, 572, 270, 60, PANEL, HOVER, function () mode = "list" end)
        outline(970, 572, 270, 60, CHIP_TEXT)
        stroke(1046, 600.5, 24, 45, BRIGHT)
        stroke(1046, 600.5, 24, -45, BRIGHT)
        text("CANCEL", 1086, 586.5, 130, BRIGHT, 17)
    end

    -- Ten notches, 0.05 to 0.50. The clicked one and those before it are lit.
    local function slider(item, number, y, fill)
        rect(729, y, 572, 41, fill)
        local notches = math.floor((tonumber(config[item.id]) or 0.1) * 20 + 0.5)
        for notch = 1, 10 do
            local x = 749 + (notch - 1) * 44
            target(x, y, 44, 41, fill, HOVER, function ()
                config[item.id] = notch / 20
                message = ""
                commit()
            end, number
            )
            rect(x + 2, y + 13, 40, 16, notch <= notches and GREEN or DIM)
        end
        text(string.format("%.2f S", notches / 20), 1200, y + 11, 90, WHITE, 11, 2)
    end

    function render()
        canvas:ClearChildren()
        targets, hovered = {}, nil
        rect(-960, -540, 3840, 2160, BACK, BLOCKS)
        rect(855, 20, 210, 32, ROW)
        text("QOL HOTKEYS", 855, 24, 210, WHITE, 13, 1)
        rect(16, 52, 1888, 1, DIM)
        opener_note()
        text("KEYBINDINGS", 155, 135, 400, WHITE, 12)
        rect(155, 160, 1148, 1, WHITE)
        text("CRAFTING AND ITEMS", 900, 215, 395, GREEN, 11, 2)
        rect(157, 238, 1144, 1, GREEN)
        for number, item in ipairs(ROWS) do
            local y = 250 + (number - 1) * 42 -- 18 rows have to end above the buttons at 1025
            local fill = number % 2 == 1 and ROW or ALT
            local indent = item.toggle and not item.alone and 30 or 0
            rect(157 + indent, y, 572 - indent, 41, fill)
            -- an option belonging to the row above sits further in
            text(item.label:upper(), 177 + indent, y + 11, 520, WHITE)
            if item.slider then
                slider(item, number, y, fill)
            elseif mode == "capture" and number == row then
                rect(749, y, 552, 41, AMBER)
                text("PRESS NEW KEY:", 749, y + 11, 552, DARK, 11, 1)
            else
                target(729, y, 572, 41, fill, HOVER, function ()
                    if not item.toggle then return start_capture(number) end
                    config[item.id] = config[item.id] ~= true
                    message = ""
                    commit()
                end, number
                )
                local hotkey = describe(item)
                if hotkey == "-" or hotkey == "OFF" then
                    rounded(983, y + 2, 84, 38, CHIP)
                    text(hotkey == "OFF" and "OFF" or "UNBOUND", 983, y + 12, 84, DIM, 10, 1)
                else
                    key_boxes(hotkey, 1025, y + 2)
                end
            end
        end
        button("RESTORE DEFAULTS", 1458, 1025, 225, ask_restore)
        button("BACK", 1703, 1025, 201, close)
        panel = make_panel()
        fill_panel()

        if mode == "prompt" then dialog() end
    end

    -- The mouse position is not asked for: each clickable rectangle knows whether it is under the pointer.
    local function under_mouse()
        for _, item in ipairs(targets) do
            if item.image:IsHovered() then return item end
        end
    end

    local function hover()
        local now = under_mouse()
        if now == hovered then return end
        if hovered then
            hovered.image:SetColorAndOpacity(hovered.normal)
        end
        hovered = now
        if now then
            now.image:SetColorAndOpacity(now.hover)
        end
        fill_panel()
    end

    local function is_open()
        if open and not api.valid(widget) then open = false end
        return open
    end

    -- The loop runs on the game thread. Two threads in Lua at once can crash the game.
    local function watch_mouse()
        local watched, handle = widget, nil
        handle = LoopInGameThreadWithDelay(50, function ()
            if not is_open() or widget ~= watched then
                CancelDelayedAction(handle)
                return true
            end
            pcall(hover)
            return false
        end)
    end

    local function show()
        local player = api.player()
        had_cursor = player.bShowMouseCursor == true
        measure_pixels(player)
        mode, row, message = "list", 0, ""
        if not font then
            local ok, found = pcall(find_font)
            font = ok and found or nil
        end
        local named, made = pcall(function ()
            return StaticConstructObject(
                StaticFindObject("/Script/UMG.UserWidget"), player, FName(WIDGET_NAME .. math.floor(os.clock() * 1000))
            )
        end)
        widget = named and api.valid(made) and made or new("UserWidget", player)
        widget.WidgetTree = new("WidgetTree", widget)
        canvas = new("CanvasPanel", widget.WidgetTree)
        widget.WidgetTree.RootWidget = canvas
        render()
        widget:AddToViewport(100)
        open = true
        player.bShowMouseCursor = true
        local library = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
        library:SetInputMode_UIOnlyEx(player, widget, 0)
        watch_mouse()
    end

    -- Removes a screen an earlier copy of this script left open when it was reloaded, and gives the game its input back.
    -- True when there was one.
    local function remove_stale()
        local removed = false
        for _, found in ipairs(FindAllOf("UserWidget") or {}) do
            local ours = api.valid(found) and found:GetFName():ToString():find(WIDGET_NAME, 1, true) == 1
            if ours and found:IsInViewport() then -- a closed one lingers until the game collects it
                found:RemoveFromParent()
                removed = true
            end
        end
        if not removed then return false end
        local player = api.player()
        player.bShowMouseCursor = false
        StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary"):SetInputMode_GameOnly(player)
        api.log("screen: removed the one left open by a reload")
        return true
    end

    local function ask(parts, on_ok)
        mode, question, pending = "prompt", parts, on_ok
    end

    function commit()
        mode = "list"
        api.apply()
        save()
    end

    -- A captured key press for the selected row. Nothing changes until every question is answered with OK.
    local function choose(key, held)
        local item = ROWS[row]
        if item.follows and key == api.game_key[item.follows:upper()] then key = item.follows end
        local combo = api.combo(held, key)
        local id, real_key = api.parse(combo)
        mode = "list"
        if id == api.parse(config[item.id] or "") then
            config[item.id] = combo
            return commit()
        end
        if id == api.parse(config.menu_key or "F8") then
            message = combo .. " opens this screen. Pick another."
            return
        end
        local taken
        for _, name in ipairs({
            "search_character",
            "search_bench",
            "max_craft",
            "craft",
            "deploy",
            "carry",
            "take_all",
            "stack",
            "stack_sort",
            "destroy",
            "quick_save",
            "debug_key"
        }) do
            local off = name == "debug_key" and config.QolHotkey_debug ~= true
            if name ~= item.id and not off and api.parse(config[name] or "") == id then taken = name end
        end
        local function apply_choice()
            if taken then config[taken] = "" end
            config[item.id] = combo
            commit()
        end
        local function check_game()
            local others = game_uses(item, real_key)
            if #others == 0 then return apply_choice() end
            ask({
                key = real_key,
                ask = "Do you want to use it anyway?",
                parts = {
                    { "Conflicts with the game's hotkey  ", BRIGHT_TEXT },
                    { real_key, box = true },
                    { "  for ", BRIGHT_TEXT },
                    { table.concat(others, ", "), GREEN_TEXT },
                    { ".", BRIGHT_TEXT }
                }
            }, apply_choice)
        end
        if not taken then return check_game() end
        ask({
            key = combo,
            ask = "Do you want to rebind?",
            parts = {
                { combo:upper(), box = true },
                { "  is already assigned to ", BRIGHT_TEXT },
                { row_label(taken), GREEN_TEXT }
            }
        }, check_game)
    end

    local function unbind(index)
        api.log("screen: turning off " .. ROWS[index].id)
        local off = ""
        if ROWS[index].toggle then off = false end
        if ROWS[index].slider then off = DEFAULTS.step_delay end
        config[ROWS[index].id] = off
        commit()
    end

    local function press(key, held)
        local plain = not (held.CTRL or held.SHIFT or held.ALT)
        if key == "MOUSE" then
            if mode == "capture" then
                mode = "list"
            else
                local clicked = under_mouse()
                if not clicked then return end
                message = ""
                clicked.click()
            end
        elseif mode == "prompt" then
            if plain and key == "ENTER" then
                mode = "list"
                pending()
            elseif plain and key == "ESCAPE" then
                mode = "list"
            end
        elseif mode == "capture" then
            if plain and key == "ESCAPE" then
                mode = "list"
            elseif plain and key == "DELETE" then
                unbind(row) -- as on the game's Controls tab
            elseif api.parse(api.combo(held, key)) then
                message = ""
                choose(key, held)
            end
        elseif plain and key == "ESCAPE" then
            return close()
        elseif plain and key == "DELETE" then
            local under = under_mouse()
            if not (under and under.row) then return end
            unbind(under.row)
        else
            return
        end
        if open then
            render()
            api.log("screen: redrawn after " .. key)
        end
    end

    return {
        show = show,
        press = press,
        -- false once closed, including when the game threw the widgets away with the level
        is_open = is_open,
        -- safe to ask from the key thread: touches no game object
        flagged = function () return open end,
        remove_stale = remove_stale,
        defaults = DEFAULTS
    }
end
