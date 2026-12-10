# NYX // RIVALS

A Rivals-focused script with a custom dark UI. Built for executors.

## Load

```lua
loadstring(game:HttpGet('https://raw.githubusercontent.com/nyxv4/nyxv2/main/loader.lua'))()
```

Toggle menu: `RightShift` or `Insert`

## Features

| Tab | Modules |
|-----|---------|
| combat | silent aim (FireServer packet rewrite), aim assist (camera lock), triggerbot, weapon mods (no recoil / no spread / full auto / firerate) |
| targeting | hitbox select, priority (cursor/distance/health), visible-only, deflect filter (katana/riot shield), prediction, lobby guard |
| visuals | esp box / name / health / distance |
| movement | infinite jump, speed, fly |
| misc | anti afk, unload |

## Files

- `loader.lua` — executor entrypoint, caches files to `nyxv2/` workspace folder
- `main.lua` — bootstrap + module loader
- `src/ui.lua` — custom menu library (top tabs, two-column sections)
- `src/util.lua` — services + Rivals internals (hitboxes, EnvironmentID, deflect check, `workspace.Characters` in-game check)
- `src/targeting.lua` — shared target acquisition + velocity prediction
- `src/silentaim.lua` — hooks `RemoteEvent.FireServer`, rewrites serialized shot packet
- `src/aimassist.lua` — camera lock with smoothing
- `src/triggerbot.lua` — crosshair auto-fire (mouse1click / VirtualInputManager)
- `src/weapons.lua` — recoil/spread/firerate tool-value mods
- `src/esp.lua` — Drawing-based ESP
- `src/movement.lua` — inf jump / speed / fly
- `src/settings.lua` — menu wiring
