# Setup part 3 / Platform, Level 3

Starts from `m03-coins-count` (run in `m0-orientation/setup-3` once Rojo is connected).

Workspace.Gravity already lives in `default.project.json`. Player camera limits are the same kind of place data. They belong on StarterPlayer in that file, not in a script that only runs during Play.

Replace the `StarterPlayer` entry. Keep the Client path.

```json
"StarterPlayer": {
  "$className": "StarterPlayer",
  "$properties": {
    "CameraMinZoomDistance": 12,
    "CameraMaxZoomDistance": 80
  },
  "StarterPlayerScripts": {
    "Client": {
      "$path": "src/client"
    }
  }
},
```

12 and 80 are not the engine defaults. The minimum is how close the camera may sit. The maximum is how far it may scroll. Every character uses those limits. The server suite never reads them.

Sync. The properties are on StarterPlayer in edit mode. Play copies them. From the server command bar during Play:

```lua
game.ServerScriptService.RunGameTests:Invoke("platform")
```

Passing lines:

- `TEST PASS platform_zoom_min`
- `TEST PASS platform_zoom_max`

A value you set from the command bar during Play passes that one session and disappears on Stop. The project file is what the next Play still has.
