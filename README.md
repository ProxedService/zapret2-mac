<p align="center"><img src="macos/icon/icon-1024.png" width="200" alt="Zapret2Mac"></p>

# Zapret2Mac

**English** · [🇷🇺 Русский](README.ru.md)

> 🇷🇺 **Описание на русском языке: [README.ru.md](README.ru.md)**

A free macOS menu bar app that restores access to YouTube, Discord and other sites that an ISP slows down or filters with DPI (deep packet inspection).
It bundles the official [zapret2](https://github.com/bol-van/zapret2) engine and the strategies from
[zapret-discord-youtube](https://github.com/Flowseal/zapret-discord-youtube). It is not a VPN: traffic goes directly, so there is no speed loss.

**macOS 14 or later, Apple Silicon (M1–M4) and Intel. English and Russian interface (follows your macOS language).**

## Installation

1. Download `Zapret2Mac-macOS-universal.zip` from the [latest release](../../releases/latest).
2. Unzip it and move `Zapret2Mac.app` to the Applications folder.
3. First launch: right-click the app → Open → Open.
   If macOS blocks it: System Settings → Privacy & Security → Open Anyway.
4. A **Z** icon appears in the menu bar. Click it → Start → enter your Mac password. That is it — from now on it runs by itself.

## How it works

**Click "Start" once — after that everything runs by itself.** You do not need to keep the app open or turn anything on each time.

1. After "Start", Zapret2Mac installs a small background service in macOS (a program that runs without a window). This needs your Mac password once.
2. The service starts automatically every time your Mac starts — even if the Zapret2Mac menu bar icon is closed. The icon is only for seeing the status and changing settings.
3. The service sends only traffic to the needed sites (YouTube, Discord and sites from the lists) through the zapret2 engine. The rest of your internet goes directly, as usual.
4. **Turn on a full VPN** and the service pauses by itself and touches nothing. **Turn the VPN off** and it resumes by itself. Same when the network drops: once it is back, the service works again.
5. **If the engine ever crashes**, a watchdog (a separate tiny process) removes the redirect within a fraction of a second so your internet never goes down. Then macOS restarts the service.
6. Strategy changes and list edits apply by themselves within a couple of seconds — no restart needed.

**Menu bar icon:** green **Z** — working; grey crossed-out **Z** — off, or paused because of a VPN.

## Menu

| Item | What it does |
|---|---|
| ● Working / ◐ Paused / ○ Off | Current state. "Paused: VPN is on, will resume" means the service is waiting for the VPN to be turned off |
| Start / Stop | Turn the service on or off completely. After "Stop" it does not start with your Mac until you click "Start" again |
| Choose strategy | The method used to get around throttling. Different ISPs need different strategies. Applies by itself in a couple of seconds |
| Switch IPSet | `none` — only sites from the lists (default, fits most people); `loaded` — also IP ranges from a list (helps Discord voice and some games); `any` — every address (last resort if nothing else helps) |
| Strategy test | The app tries every strategy, checks YouTube, Discord and other sites, and keeps the best one. 5–8 minutes, no password needed. Stop the test and the previous strategy comes back |
| zapret2 engine: … | Engine version inside (information only) |
| Open lists | Folder with your own site lists (see below) |
| Open log | Service log — useful if something does not work |
| Version … / update to … | When a new version is out, "update to …" appears here — one click |
| More apps by PROXED SERVICE… | A page with our other apps and services |
| Quit | Closes the icon. **The service keeps running** — click "Stop" to turn it off |

## If a site still does not open

1. **Z** menu → Strategy test, and wait 5–8 minutes. This fixes most problems.
2. Still not working — Choose strategy → try one by hand, for example `general (ALT9)` or `general (SIMPLE FAKE)`.
3. A specific site does not open — add it to `list-general-user.txt` (see Lists).
4. Discord voice or a game does not work — Switch IPSet → `loaded`.

## Lists

**Z** menu → Open lists. One address per line; save the file and changes apply automatically.

| File | Purpose |
|---|---|
| `list-general-user.txt` | your own sites that should be unblocked (for example `example.com`) |
| `list-exclude-user.txt` | sites the app must not touch |
| `bypass-user.txt` | IPs or domains the app never touches: your VPN servers, Telegram proxies, DNS |

## VPN, proxy and DNS compatibility

- Full VPN on — paused; off — resumes (see How it works).
- Never touches local traffic (localhost), the local network, VPN tunnels or popular DNS servers (1.1.1.1, 8.8.8.8, Yandex and others).
- If it interferes with a proxy or a split-tunnel VPN, add its address to `bypass-user.txt`.
- YouTube thumbnails: while running, Zapret2Mac adds a marked block (`# zapret2mac begin` … `# zapret2mac end`) to `/etc/hosts` that points `i.ytimg.com` and similar names to a working YouTube address. It is removed on stop or pause. If the Mac lost power while running and Zapret2Mac was then deleted, remove that block by hand: `sudo nano /etc/hosts`.

## Updates

- The app checks for updates every hour and when you open the menu. New version → "update to …" in the menu, one click.
- Before installing, the update is verified: checksum, code signature and a build for both Apple Silicon and Intel.
- New versions are built automatically when a new zapret2 engine or new Flowseal strategies are released.

## Limitations

- IPv4 only.
- The "YouTube WS" mode from the Windows build is not supported: on macOS the app sees outgoing packets only.
- Works over Wi-Fi and Ethernet; USB modems and iPhone tethering have not been tested.

## How it works (for developers)

- `macos/zapret2-macos.patch` — a small patch for zapret2 (about 30 lines): a packet receive loop for macOS.
- `macos/src/` — capture via `utun` + `pf route-to`, packet injection via BPF (idea from
  [zapret-mac-discord-youtube](https://github.com/Flowseal/zapret-mac-discord-youtube)).
- `scripts/convert-flowseal.py` — converts Flowseal `.bat` strategies into macOS configs.
- `scripts/build-app.sh` — builds the app; `.github/workflows/build.yml` — CI build.

Local build:

```bash
git clone --branch v1.0.8 https://github.com/bol-van/zapret2 upstream/zapret2
git clone https://github.com/Flowseal/zapret-discord-youtube upstream/flowseal-win
git clone --branch v2.1 https://github.com/LuaJIT/LuaJIT deps/luajit
./scripts/build-app.sh
```

## Credits and license

- [bol-van/zapret2](https://github.com/bol-van/zapret2) — engine (MIT)
- [Flowseal/zapret-discord-youtube](https://github.com/Flowseal/zapret-discord-youtube) — strategies and lists
- [Flowseal/zapret-mac-discord-youtube](https://github.com/Flowseal/zapret-mac-discord-youtube) — macOS capture method and app base (MIT)

License: MIT.

---

## More from PROXED SERVICE

Found it useful? Give it a ⭐ so others can find it too. We also make:

- ⛊ **PROXED FREEDOM** — internet without borders: messengers, video and websites just work on your phone, computer and TV. [Bot](https://t.me/proxed_vpn_bot) · [Website](https://web.hotcloud.space)
- 🪼 **TELEGRAM PROXY** — Telegram opens again and works fast, one tap to connect. [Bot](https://t.me/proxed_service_bot) · [Website](https://tgpanel.hotcloud.space)
- 🖥 **PROXED CLEAN TV** — removes ads from Android TV and Google TV. [Website](https://cleantv.hotcloud.space)
- 🆓 **[GamePing](https://github.com/ProxedService/gameping-mac)** — another free Mac app.

All projects: [github.com/ProxedService](https://github.com/ProxedService)
