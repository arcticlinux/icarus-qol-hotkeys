# Installing QolHotkeys for Icarus

## Find the game folder

In Steam, right-click **Icarus**, then **Manage**, then **Browse local files**. Open `Icarus\Binaries\Win64`.

## 1. Install UE4SS

Skip this step if you already have UE4SS installed.

1. Close Icarus.
2. Download `UE4SS_v4.0.0.zip` from the [UE4SS 4.0.0 release](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0).
3. Unzip it into `Binaries\Win64`. You should now have `dwmapi.dll` and a `ue4ss` folder.

## 2. Install QolHotkeys

1. Close Icarus.
2. Copy the `ue4ss` folder from this zip into `Binaries\Win64`, merging it with the one already there.
3. Start Icarus.

### Install with Icarus Starlink

1. Install UE4SS from Starlink's **Library**.
2. Choose **Import > Import archive...**
3. Check **QolHotkeys**, then **Apply**.

## Change hotkeys

Shift and your Hotbar Backpack key (Shift-G by default) puts what you are carrying, such as a carcass, into a container and closes it.

Press F8 in game. Or copy `ue4ss\Mods\QolHotkeys\Scripts\defaults.lua` to `config.lua` to modify it, then restart
Icarus. Updating the mod preserves `config.lua`.

## Uninstall

Delete `ue4ss\Mods\QolHotkeys` or to remove UE4SS too, delete `dwmapi.dll` and the `ue4ss` folder.
