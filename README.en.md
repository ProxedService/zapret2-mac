<p align="center"><img src="macos/icon/icon-1024.png" width="200" alt="Zapret2Mac"></p>

# Zapret2Mac

[Русский](README.md) · **English**

A free macOS menu bar app that restores access to YouTube, Discord and other sites that an ISP slows down or filters with DPI (deep packet inspection).
It bundles the official [zapret2](https://github.com/bol-van/zapret2) engine and the strategies from
[zapret-discord-youtube](https://github.com/Flowseal/zapret-discord-youtube). It is not a VPN: traffic goes directly, so there is no speed loss.

**macOS 14 or later, Apple Silicon (M1–M4) and Intel.**

## Installation

1. Download `Zapret2Mac-macOS-universal.zip` from the [latest release](../../releases/latest).
2. Unzip it and move `Zapret2Mac.app` to the Applications folder.
3. First launch: right-click the app → Open → Open.
   If macOS blocks it: System Settings → Privacy & Security → Open Anyway.
4. A **Z** icon appears in the menu bar. Click it → Start → enter your Mac password.

A green **Z** means it is working. A grey crossed-out **Z** means it is off or paused.

## If a site still does not open

**Z** menu → Strategy test: the app tries every strategy, checks YouTube, Discord and other sites,
and turns on the best one (5–8 minutes, no password needed).

Or pick one by hand: Choose strategy → try another one (for example `general (ALT9)` or `general (SIMPLE FAKE)`).
The strategy applies by itself in a couple of seconds.

## Lists

**Z** menu → Open lists:

| File | Purpose |
|---|---|
| `list-general-user.txt` | your own sites that should be unblocked |
| `list-exclude-user.txt` | sites the app must not touch |
| `bypass-user.txt` | IPs or domains the app never touches: your VPN servers, Telegram proxies, DNS |

Changes apply automatically after you save the file.

## VPN, proxy and DNS compatibility

- When a full VPN is on, the app pauses itself; when the VPN is off, it resumes.
- It does not touch local traffic (localhost), the local network or popular DNS servers (1.1.1.1, 8.8.8.8, Yandex and others).
- If it interferes with a proxy or VPN, add its address to `bypass-user.txt`.

## Updates

GitHub Actions checks for new zapret2 and Flowseal releases and builds a new version.
The app shows "update to …" in the menu — one click.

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
