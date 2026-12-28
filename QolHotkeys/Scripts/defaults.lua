-- Default settings. An update replaces this file, so make your changes in config.lua beside it (or with F8).
-- config.lua needs only the settings you want different. Use "" to turn a hotkey off.
-- Format: any of SHIFT, CTRL, ALT and then a key, joined by "-" or "+". Keys: A to Z, F1 to F12, Insert,
-- Mouse3 (middle button), Mouse4 and Mouse5 (side buttons).
-- "Crafting", "Interact" and "HotbarBackpack" mean the keys you have bound to those in the game.
return {
    search_character           = "Shift-Crafting",
    search_bench               = "Shift-Interact", -- looking at a bench: the game opens it, then the cursor goes to its search
    max_craft                  = "Shift-B",
    craft                      = "Alt-Shift-B",
    deploy                     = "Shift-D", -- with the mouse over an item: deploy or consume it
    carry                      = "Shift-HotbarBackpack", -- puts the carried item in the open or looked-at container
    take_all                   = "Q", -- clicks Take All on an open fishing trap (the game's own key misses it)
    stack                      = "V", -- opens the container or bench you look at: Add To Stacks
    stack_sort                 = "Shift-V", -- the same, then sort the container
    destroy                    = "", -- with the mouse over an item: the game's own Destroy, with its confirmation and refund
    quick_save                 = "F5", -- saves the prospect now (your own session only)
    sort_inventory_after_stack = false, -- true also sorts your inventory
    sort_inventory_after_sort  = false,
    close_after_stack          = false, -- true closes the screen afterwards
    close_after_sort           = false,
    number_opens_bags          = false, -- true: a bag selected with 1 to 0 opens; again closes it; another bag swaps
    heavy_ctrl_click           = true, -- Ctrl-click on a mount's heavy slot moves the item to your heavy slot
    mount_sprint_cancel        = true, -- an exhausted mount stops sprinting again when you press sprint
    step_delay                 = 0.10, -- seconds between the steps of Add To Stacks, 0.05 to 0.5; doubled in someone else's game
    menu_key                   = "F8", -- opens the hotkey screen
    QolHotkey_debug            = false, -- true turns on logging to UE4SS.log and the debug key, for troubleshooting
    debug_key                  = "Ctrl-F2" -- writes what is on screen to UE4SS.log
}
