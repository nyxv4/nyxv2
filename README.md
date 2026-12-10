# NYX // RIVALS

Rivals script — full feature set vendored from the kicia build (silent aim, aimbot, triggerbot, weapon mods, ESP suite, anti katana, auto weapon ban, auto queue/vote/respawn, subspace tripmines, loadouts, skyboxes, profiles), re-skinned to the dark/blue theme.

## Load

```lua
loadstring(game:HttpGet('https://raw.githubusercontent.com/nyxv4/nyxv2/main/loader.lua'))()
```

## Files

- `loader.lua` — executor entrypoint, caches files to `nyxv2/` workspace folder
- `src/kicia.lua` — the complete script (67k lines, self-contained: own UI lib, config store, features)
