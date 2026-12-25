# WinPlusSettingKde

A Settings app for KDE Plasma 6 that looks like the Windows 11 Settings app. Personal project.

Built with **PySide6 + QML**. It doesn't reimplement Plasma's settings: it changes the real
Plasma config through the tools Plasma already ships (`kwriteconfig6`, `plasma-apply-*`,
`kscreen-doctor`, D-Bus). Every section has native pages; the only hand-off left to a KDE
settings window is adding an online account.

## Install

```bash
sudo apt install python3-pyside6.qtquick python3-pyside6.qtquickcontrols2 python3-pyside6.qtqml   # Kubuntu/Debian
git clone https://github.com/patchon-t/WinPlusSettingKde
cd WinPlusSettingKde
./install.sh
```

Then open the app launcher and search **Settings 11**. You can pin it to the taskbar from there.
No terminal needed after that.

- **Update:** `git pull && ./install.sh`
- **Uninstall:** `./uninstall.sh`
- **Run without installing:** `./run.sh`

It installs to `~/.local/share/WinPlusSettingKde` (no root).

## What works

| Section | Native pages |
|---|---|
| **Home** | wallpaper picker, light/dark mode, Bluetooth toggle, rename PC, disk usage, OS info, network status |
| **System** | Display (night light, HDR, advanced display, graphics, custom scaling), Sound (devices, volume mixer), Notifications, Focus, Power & battery, Storage (temporary files, disks, save locations), Nearby sharing, Multitasking (window behavior, title bar actions, task switcher, screen edges, window rules, window scripts, activities), For developers, Remote Desktop, Clipboard, About |
| **Bluetooth & devices** | Devices (including pairing a new one), Printers & scanners, Mobile devices, Cameras, Mouse, Touchpad, Pen, AutoPlay (device actions), Touchscreen, USB |
| **Network & internet** | Wi-Fi (known networks, properties), Ethernet, VPN, Cellular, Mobile hotspot, Airplane mode, Proxy, Advanced network settings |
| **Personalization** | Background, Colors, Desktop effects, Themes (Plasma style, window decorations, icons, cursors, splash screen, application style), Dynamic Lighting, Lock screen, Text input, Start, Taskbar, Fonts |
| **Apps** | Installed apps, Default apps, Startup |
| **Accounts** | Your info, Email & accounts, Sign-in options, Login screen, Sign out & restore, Other users, Plasma Wallet |
| **Time & language** | Date & time, Language & region, Typing, Keyboard shortcuts, Touch keyboard |
| **Gaming** | Game Bar, Captures, Game Mode, Game controllers |
| **Accessibility** | Text size, Visual effects, Mouse pointer and touch, Magnifier, Color filters, Contrast themes, Narrator, Audio, Keyboard, Mouse |
| **Privacy & security** | Windows Security, Firewall, Device encryption, Diagnostics & feedback, Activity history, Search permissions, Searching Windows, Plasma search, Legacy X11 apps, app permissions |
| **System updates** | check and install, Update history, Advanced options |

Only **Accounts → Email & accounts → Add an account** still opens a KDE window (KDE's Online Accounts).
Options with no Plasma equivalent are hidden, disabled or explained on the page. `SITEMAP.md` lists how each setting maps to Plasma.

**Motion** follows WinUI: section switch slides the new page up, opening a sub page slides the old one left and fades the new one in (Back goes right), the page title switches instantly, the nav pill stretches between items, combo lists unroll from the selected item, dialogs zoom in, and hover states fade (83 ms). Timings live in `Theme.qml` (`dur*`, `entranceOffset`, curves).

Search (Ctrl+F) covers the nav, every list entry and the settings inside the custom pages.

## Known limits / best-effort

- **Light/Dark** switches to **Breeze Light / Breeze Dark**. If you use a different color
  scheme, change the names in `Backend.setDark`.
- **Screen/sleep timeouts** write Plasma 6's `powerdevilrc` keys directly; if PowerDevil doesn't pick them up right away, log out and back in.
- **Brightness** uses the PowerDevil D-Bus API. If your Plasma version doesn't expose it, the card hides itself.
- **Automatic accent** writes `accentColorFromWallpaper`; Plasma may need a re-login to pick it up.
- **Mica** is faked with a tinted gradient. There's no real KWin blur-behind yet.
- **Rounded corners** are drawn by the app (transparent window). KWin doesn't add a shadow to it.
- The window is frameless (own title bar). Resizing works from the edges.

## Making it look more 1:1

- **Font:** put Segoe UI Variable in `fonts/` (see `fonts/README.md`).
- **Icons:** the app ships Microsoft's [Fluent UI System Icons](https://github.com/microsoft/fluentui-system-icons)
  (MIT) in `qml/icons/`, so it looks the same whatever icon theme you use. Use one in QML as
  `"fl:<file name without .svg>"`, optionally with a fixed tint: `"fl:bluetooth_20_filled@0078d4"`.
  Mono icons follow light/dark automatically.

## Layout

```
main.py                 app entry, font pick, QML engine
backend/                all Plasma integration (properties + slots for QML)
  __init__.py           Backend = CoreMixin + one mixin per section
  core.py / util.py     async processes, debounce, polling, kread/kwrite/dbus helpers
  system.py, bluetooth.py, network.py, ...   one file per Settings section
qml/
  Main.qml              window, title bar, nav, page stack
  Theme.qml             Fluent design tokens, light + dark
  Data.js               merges data/<section>.js (nav entries + search keywords)
  SettingsCard / ExpanderCard / HomeCard / Fluent*   reusable Win11 components
  pages/<section>/      the pages of each section (home, system, bluetooth, ...)
```

Adding a page: create `qml/pages/<section>/MyPage.qml` starting with `import "../.."` and
`SettingsPage { crumbs: ["System", "My page"] ... }`, then point an entry in
`qml/data/<section>.js` at it with `page: P + "MyPage.qml"`.

## License

MIT
