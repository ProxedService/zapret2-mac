<p align="center"><img src="macos/icon/icon-1024.png" width="200" alt="Zapret2Mac"></p>

# Zapret2Mac

**Русский** · [English](README.en.md)

> Free macOS menu bar app that restores YouTube and Discord when an ISP filters them with DPI. Not a VPN. [Read in English →](README.en.md)

Программа для macOS, которая открывает YouTube, Discord и другие сайты, заблокированные провайдером через DPI.
Внутри — официальный движок [zapret2](https://github.com/bol-van/zapret2) и стратегии из
[zapret-discord-youtube](https://github.com/Flowseal/zapret-discord-youtube). Это не VPN: трафик идёт напрямую, скорость не падает.

**macOS 14 и новее, Apple Silicon (M1–M4) и Intel.**

## Установка

1. Скачайте `Zapret2Mac-macOS-universal.zip` из [последнего выпуска](../../releases/latest).
2. Распакуйте и перенесите `Zapret2Mac.app` в папку «Программы».
3. Первый запуск: правый клик по приложению → «Открыть» → «Открыть».
   Если macOS не даёт: «Системные настройки» → «Конфиденциальность и безопасность» → «Всё равно открыть».
4. В верхней строке появится буква **Z**. Нажмите её → «Запустить» → введите пароль от Mac.

Зелёная **Z** — работает. Серая перечёркнутая — выключено или пауза.

## Если сайт не открывается

Меню **Z** → «Тест стратегий»: программа сама переберёт все стратегии, проверит YouTube, Discord и другие сайты
и включит лучшую (5–8 минут, пароль не нужен).

Или вручную: «Выбор стратегии» → попробуйте другую (например, `general (ALT9)`, `general (SIMPLE FAKE)`).
Стратегия применяется сама за пару секунд.

## Списки

Меню **Z** → «Открыть списки»:

| Файл | Что это |
|---|---|
| `list-general-user.txt` | свои сайты, которые нужно открывать |
| `list-exclude-user.txt` | сайты, которые не трогать |
| `bypass-user.txt` | IP или домены, которые программа никогда не трогает: свои VPN-серверы, Telegram-прокси, DNS |

Изменения применяются сами после сохранения файла.

## Совместимость с VPN, прокси и DNS

- Включили полный VPN — программа сама встаёт на паузу, выключили — продолжает работать.
- Не трогает трафик внутри Mac (localhost), локальную сеть и популярные DNS-серверы (1.1.1.1, 8.8.8.8, Яндекс и др.).
- Если мешает какому-то прокси или VPN — впишите его адрес в `bypass-user.txt`.

## Обновления

Каждые 6 часов GitHub сам проверяет новые выпуски zapret2 и стратегий Flowseal и собирает новую версию.
Программа показывает в меню «обновить до …» — одно нажатие.

## Ограничения

- Только IPv4 (у большинства провайдеров в России IPv6 нет).
- Режим «YouTube WS» из Windows-сборки не поддерживается: на macOS программа видит только исходящие пакеты.
- Работает через Wi-Fi и Ethernet; через USB-модем и iPhone-модем — не проверялось.

## Как это устроено (для разработчиков)

- `macos/zapret2-macos.patch` — маленькая заплатка к zapret2 (около 30 строк): цикл приёма пакетов для macOS.
- `macos/src/` — перехват через `utun` + `pf route-to`, отправка пакетов через BPF (идея — из
  [zapret-mac-discord-youtube](https://github.com/Flowseal/zapret-mac-discord-youtube)).
- `scripts/convert-flowseal.py` — переводит `.bat`-стратегии Flowseal в конфиги для macOS.
- `scripts/build-app.sh` — собирает приложение; `.github/workflows/build.yml` — автосборка.

Локальная сборка:

```bash
git clone --branch v1.0.8 https://github.com/bol-van/zapret2 upstream/zapret2
git clone https://github.com/Flowseal/zapret-discord-youtube upstream/flowseal-win
git clone --branch v2.1 https://github.com/LuaJIT/LuaJIT deps/luajit
./scripts/build-app.sh
```

## Благодарности и лицензия

- [bol-van/zapret2](https://github.com/bol-van/zapret2) — движок (MIT)
- [Flowseal/zapret-discord-youtube](https://github.com/Flowseal/zapret-discord-youtube) — стратегии и списки
- [Flowseal/zapret-mac-discord-youtube](https://github.com/Flowseal/zapret-mac-discord-youtube) — способ перехвата на macOS и основа приложения (MIT)

Лицензия: MIT.

---

## Другие проекты PROXED SERVICE

Пригодилась программа? Поставьте ⭐ — так её найдут другие. А ещё у нас есть:

- ⛊ **PROXED FREEDOM** — интернет без границ: мессенджеры, видео и сайты работают как надо на телефоне, компьютере и ТВ. [Бот](https://t.me/proxed_vpn_bot) · [Сайт](https://web.hotcloud.space)
- 🪼 **TELEGRAM PROXY** — Telegram снова открывается и работает быстро, подключение в одно нажатие. [Бот](https://t.me/proxed_service_bot) · [Сайт](https://tgpanel.hotcloud.space)
- 🖥 **PROXED CLEAN TV** — убирает рекламу с телевизора Android TV и Google TV. [Сайт](https://cleantv.hotcloud.space)
- 🆓 **[GamePing](https://github.com/ProxedService/gameping-mac)** — ещё одна бесплатная программа для Mac.

Все проекты: [github.com/ProxedService](https://github.com/ProxedService)
