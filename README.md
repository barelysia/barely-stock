# Barely Stock

Personal stock monitor GUI for Anime Pixel Legends. Read-only: it reads your own account inventory data and can send a snapshot to your own dashboard server. It fires no remotes and changes no game state.

## Load

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/barelysia/barely-stock/main/BarelyStock.lua"))()
```

## Setup

1. Run your dashboard server and tunnel on your PC.
2. Load the script in game.
3. Open the Monitor tab, fill in your server URL and token, then turn on Enable Monitoring.

The token is never stored in this repository. Keep your server URL and token private.
