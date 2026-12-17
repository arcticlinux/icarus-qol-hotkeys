# Installing QolHotkeys for Icarus

## Find the game folder

In Steam, right-click **Icarus**, then **Manage**, then **Browse local files**. Open `Icarus\Binaries\Win64`.

## 1. Install UE4SS

Skip this step if you already have it. QolHotkeys needs UE4SS, the Lua mod loader, which is not in this download.
It was made for version 4.0.0; other versions are untried.

1. Close Icarus.
2. Download `UE4SS_v4.0.0.zip` from the [UE4SS 4.0.0 release](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0).
3. Unzip it into `Binaries\Win64`. You now have `dwmapi.dll` and a `ue4ss` folder there.

## 2. Install QolHotkeys

1. Close Icarus.
2. Copy the `ue4ss` folder from this zip into `Binaries\Win64`, merging it with the one already there.
3. Start Icarus.

## Install with Icarus Starlink

This has not been tried yet.

1. Install UE4SS from Starlink's **Settings > UE4SS**.
2. Import this zip in Starlink's library.
3. Tick **QolHotkeys**, then choose **Apply UE4SS changes**.

## Hotkeys

| Key | What it does |
|---|---|
| Shift-O | Open character crafting and put the cursor in the recipe search. O stands for your crafting key. |
| Shift-F | Open the bench you are looking at and put the cursor in its recipe search. F stands for your interact key. |
| Shift-B | Set the maximum quantity and craft |
| Alt-Shift-B | Craft the current quantity |
| Shift-D | Deploy or consume the item under the mouse |
| V | Open the container or bench you look at (or use the open one) and add to stacks |
| Shift-V | Add to stacks, then sort the container |
| Ctrl-F2 | Troubleshooting only: set `QolHotkey_debug = true` in `config.lua` first |

## Change hotkeys

Press F8 in the game or on the startup screen. Or create `ue4ss\Mods\QolHotkeys\Scripts\config.lua` with the
settings you want to change (`defaults.lua` lists them), then restart Icarus. Updating the mod does not overwrite
`config.lua`.

## Uninstall

Delete `ue4ss\Mods\QolHotkeys`. To remove UE4SS too, delete `dwmapi.dll` and the `ue4ss` folder. That also removes
any other UE4SS mods.
