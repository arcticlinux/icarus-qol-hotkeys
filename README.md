# QolHotkeys

Keyboard shortcuts for crafting and items in Icarus, as a [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) Lua mod.

## Keys

| Default key | What it does | When it works |
|---|---|---|
| Shift + your crafting key (Shift-O by default) | Opens character crafting, clears the recipe search and puts the cursor in it | |
| Shift + your interact key (Shift-F by default) | Opens the bench you are looking at and puts the cursor in the search box | Looking at bench or already open |
| Shift-B | Selects max quantity and crafts | Crafting screen open, recipe selected |
| Alt-Shift-B | Crafts the current quantity | Crafting screen open, recipe selected |
| Shift-D | Deploys or consumes the item under the mouse | Mouse over an item |
| Shift + Hotbar Backpack key (Shift-G by default) | Opens a container or bench and puts the hotbar backpack item in the first empty spot | Carrying, and looking at it or already open |
| V | Opens a container or bench and clicks Add To Stacks | Looking at it, or already open |
| Shift-V | Opens a container or bench, Adds to Stack and then sorts the container | Looking at it, or already open |
| 1 to 0 | Opens the hotbar item if it is a bag | `number_opens_bags` |

## Configuration

Press F8 to open the hotkey screen, on the startup screen or in game. Click a hotkey to change the keys, or
press Delete to unbind it. Changes apply at once. The default `menu_key` is F8 but can be changed in the config file.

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
    carry            = "Shift-HotbarBackpack",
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
or `+`. `Crafting`, `Interact` and `HotbarBackpack` stand for the keys you have bound to those in the game. `""` turns a hotkey
off. If two actions have the same hotkey, only one is bound.

## Shared keys

The mod can't capture keys completely, and they are still passed to the game, so it's possible to overload existing keys but they will still reach the game. It's possible to overload things like movement keys without many problems, but other keys can have unintended interactions. The configuration screen tries to warn about these.

The default hotkeys avoid the keys the game binds by default, with four exceptions:

- Shift-Crafting uses your crafting key (O by default), because both open crafting. The screen can flicker while the mod
  reopens it.
- Shift-Interact uses the interact key (F by default) and then interacts with the crafting bench.
- Shift-D for deploy, which deploys or uses items under the mouse cursor. The character will move slightly.
- Shift-HotbarBackpack uses the Hotbar Backpack key (G by default), which selects the same slot.

F8 opens the hotkey configuration screen. It reads your saved bindings when the game starts, and customizations are saved during updates.

## Limits

- Shift-D only handles items that have Deploy (place) or Consume in their menu. Let me know if you find any outliers.
- A list of item menu actions from the game data in `uses.lua` to detect the ability to deploy or consume an item. This is updated after new patch releases.

## Install

See [INSTALL.md](INSTALL.md).
