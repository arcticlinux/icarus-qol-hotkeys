# QolHotkeys

Keyboard shortcuts for crafting and items in Icarus, as a [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) Lua mod. It
works on the game's own buttons and boxes, not on screen positions, so it does not need a calibration for your
resolution or UI scale.

## Keys

| Default key | What it does | When it works |
|---|---|---|
| Shift + your crafting key (Shift-O by default) | Opens character crafting, clears the recipe search and puts the cursor in it | |
| Shift + your interact key (Shift-F by default) | Opens the bench you are looking at and puts the cursor in the search box | Looking at bench or already open |
| Shift-B | Selects max quantity and crafts | Crafting screen open, recipe selected |
| Alt-Shift-B | Crafts the current quantity | Crafting screen open, recipe selected |
| Shift-D | Deploys or consumes the item under the mouse | Mouse over an item |
| V | Opens a container or bench and clicks Add To Stacks | Looking at it, or already open |
| Shift-V | Opens a container or bench, Adds to Stack and then sorts the container | Looking at it, or already open |
| 1 to 0 | Opens the hotbar item if it is a bag | `number_opens_bags` |

## Configuration

Press F8 to open the hotkey screen, on the startup screen or in game. Click a hotkey to change the keys, or
press Delete to unbind it. Changes apply at once and are saved. The key that opens the screen is `menu_key` in
the file below.

Your settings are in `ue4ss\Mods\QolHotkeys\Scripts\config.lua` under the game's `Icarus\Binaries\Win64` folder. The
F8 screen creates it. Updating the mod does not overwrite it. To edit by hand, create the file with only the settings
you want to change, then restart Icarus. These are the defaults, from `defaults.lua`:

```lua
return {
    search_character = "Shift-Crafting",
    search_bench     = "Shift-Interact",
    max_craft        = "Shift-B",
    craft            = "Alt-Shift-B",
    deploy           = "Shift-D",
    stack            = "V",
    stack_sort       = "Shift-V",
    sort_inventory_after_stack = false,
    sort_inventory_after_sort  = false,
    close_after_stack = false,
    close_after_sort  = false,
    number_opens_bags = false,
    step_delay       = 0.10,
    menu_key         = "F8",
    QolHotkey_debug  = false,
    debug_key        = "Ctrl-F2",
}
```

A hotkey can be A to Z, F1 to F12, Insert, or Mouse3, Mouse4 or Mouse5, optionally preceded by any of Shift, Ctrl and Alt, joined by `-`
or `+`. `Crafting` and `Interact` stand for the keys you have bound to those in the game. `""` turns a hotkey
off. If two actions have the same hotkey, only one is bound.

## Shared keys

The mod cannot hide a key from the game, so the game still acts on the key in your hotkey.

The default hotkeys avoid the keys the game binds by default, with three exceptions:

- Shift-O uses your crafting key (O by default), because both open crafting. The screen can flicker while the mod
  reopens it.
- Shift-F uses your interact key (F by default), so that one press opens the bench. If you press F at a bench while
  holding Shift to sprint, the cursor also goes to the search box.
- Shift-D uses D, which moves you right. It only does something with an item under the mouse.

If you have changed your game bindings, the F8 screen shows what else each key does. It reads your saved bindings
when the game starts.

## Limits

- Shift-D only handles items whose first menu option is Deploy (place) or Consume. It does not use bandages from the
  menu, repair or split stacks.
- The list of what each item does is in `uses.lua`, generated from the game's data. After a game update, new items
  need a new build of the mod.

## Install

See [INSTALL.txt](INSTALL.txt).
