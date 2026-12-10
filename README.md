# NYX // RIVALS

Rivals script — Unnamed Enhancements (UE) build, self-contained with its own UI, config store and feature set.

## Load

```lua
loadstring(game:HttpGet('https://raw.githubusercontent.com/nyxv4/nyxv2/main/loader.lua'))()
```

## Files

- `loader.lua` — executor entrypoint, caches files to `nyxv2/` workspace folder, raises thread identity for UE's Plugin-capability calls
- `src/ue.lua` — the complete script (self-contained VM build)

## Requirements

- Executor with `getgenv`, `loadstring`, `buffer`, `bit32`, file IO and `setthreadidentity` (UE needs Plugin-level capability)
