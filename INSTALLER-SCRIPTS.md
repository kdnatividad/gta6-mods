# What the installers do

The scripts in the zips can be read here. They are exact copies, one folder for each mod:

- [Principe Multivia 1200](multivia/installer-scripts/)
- [Principe Corse Racer Jacket](principe-corse-jacket/installer-scripts/)
- [Leather Racing Boots](leather-racing-boots/installer-scripts/)

They are here for reading. To install a mod, use its zip: the scripts need the other files in there.

## Where to look

| File | What it does |
|---|---|
| `Install.bat`, `Check.bat`, `Uninstall.bat` | Only start the PowerShell script of the same name in `files` |
| `files/install.ps1` | The install, step by step |
| `files/check.ps1` | Looks for problems. Does not change the game or the mods |
| `files/uninstall.ps1` | Takes the mod out again |
| `files/common.ps1` | Finds the game folder and the mods folder, writes the log |
| `files/lists.ps1`, `files/lists.cs` | Make the shop lists that the mods share |
| `files/package.ps1` | What is different for each mod: name, version, files, how it is built |
| the other `.ps1` and `.cs` files | Build the mod from its own data and parts of your copy of the game |
| `Optional/` (Multivia) | Scripts for VISE and names for Kerosene |

## Your game folder

The scripts only read it. They write nothing there and delete nothing there.

## Your mods folder

This is the `mods` folder of VODKA, or the extra mods folder set in VODKA. The installer puts these in:

- the mod itself, in `rpf` and `loose`, with the list of installed mods in `vicerpf`
- the shop lists, in `loose\00-kennys-garage`, and a note about them in `kennys-garage.txt`
- the mod loader `vicerpf_mods.dll`, only if there is none or it is older than 0.2.6. An older one is kept next to it as `vicerpf_mods.dll.before-...`

Uninstall takes out the mod and its shop lists. The mod loader stays, because other mods may use it.

## Other places

- A temporary folder for building, deleted at the end
- A log file next to the `.bat` files, or in the temporary folder of Windows if that is not possible. The Windows user name is left out
- Multivia only, if VISE is installed: `mammoth_driving_lights.luau` in the `scripts` folder of VODKA. Uninstall takes it out again

The scripts download nothing and do not change the registry. They read one registry value to find VODKA. The `.bat` files start PowerShell with `-ExecutionPolicy Bypass`, for that one run only, because Windows may otherwise refuse to run the scripts.

## The two programs in the zips

These are not scripts, so they are not in these folders. Both are by Ethan Aldrich (MIT licence), with their source on GitHub:

- `files/vicerpf/vicerpf.exe`: [vicerpf](https://github.com/0x000NULL/vicerpf), reads the game archives and puts the mod into the mods folder
- `files/loader/vicerpf_mods.dll`: [the mod loader](https://github.com/0x000NULL/vicerpf-modloader)
