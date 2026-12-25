"""Plasma workspace settings that System Settings has and Windows doesn't:
global shortcuts, desktop effects, KWin scripts, screen edges, window rules,
task switcher, activities, search plugins, login screen, device actions,
touchscreens, game controllers and mobile broadband.

Names start with `plm`. Every key and D-Bus call is listed in SITEMAP.md
(section 12) with the KDE 6.7 source file it comes from.
"""
from __future__ import annotations

import glob
import json
import os
import pwd
import re
import shlex
import sqlite3
import struct
import uuid
from pathlib import Path

from PySide6.QtCore import (QCoreApplication, QKeyCombination, QLocale, QPluginLoader, QSocketNotifier, QTimer, QUrl,
                            Signal, Slot)
from PySide6.QtGui import QKeySequence

from .plasma_shortcuts import PLM_STD_SHORTCUTS
from .system import sys_parse_ini
from .util import HOME, dbus, kwin_reconfigure, prop, spawn

_ACCEL = ("org.kde.kglobalaccel", "/kglobalaccel", "org.kde.KGlobalAccel")
_ACT = ("org.kde.ActivityManager", "/ActivityManager/Activities", "org.kde.ActivityManager.Activities")
_FEATURES = ("org.kde.ActivityManager", "/ActivityManager/Features", "org.kde.ActivityManager.Features")
_MODS = 0xFE000000

# ElectricBorder order (kwin src/effect/globals.h)
_EDGES = ["Top", "TopRight", "Right", "BottomRight", "Bottom", "BottomLeft", "Left", "TopLeft"]
_EDGE_NONE = "9"                       # ElectricNone
# id -> action name in [ElectricBorders] / [TouchEdges], or (group, key) of an edge list
_EDGE_STD = ["ShowDesktop", "LockScreen", "KRunner", "ActivityManager", "ApplicationLauncher"]
_EDGE_LIST = {
    "windowsAll": ("Effect-windowview", "BorderActivateAll"),
    "windowsCurrent": ("Effect-windowview", "BorderActivate"),
    "windowsClass": ("Effect-windowview", "BorderActivateClass"),
    "overview": ("Effect-overview", "BorderActivate"),
    "grid": ("Effect-overview", "GridBorderActivate"),
    "tabbox": ("TabBox", "BorderActivate"),
    "tabboxAlt": ("TabBox", "BorderAlternativeActivate"),
}


def _plm_data_dirs() -> list:
    dirs = [Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share")]
    dirs += [Path(d) for d in (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":") if d]
    out = []
    for d in dirs:
        if d not in out:
            out.append(d)
    return out


def _plm_user_data() -> Path:
    return _plm_data_dirs()[0]


def _plm_json(text: str):
    """busctl --json=short prints {"type":..., "data":...}; return data ([] on failure)."""
    try:
        return json.loads(text).get("data", [])
    except (ValueError, AttributeError):
        return []


def _plm_local(d: dict, key: str) -> str:
    """KPlugin metadata string in the user's language."""
    loc = QLocale().name()
    return d.get(f"{key}[{loc}]") or d.get(f"{key}[{loc.split('_')[0]}]") or d.get(key) or ""


def _plm_metadata(kinds: list) -> list:
    """[(id, metadata dict, path)] for KPackages below <datadir>/<kind>/; user copies win."""
    out, seen = [], set()
    for d in _plm_data_dirs():
        for kind in kinds:
            for f in sorted(glob.glob(str(d / kind / "*" / "metadata.json"))):
                try:
                    meta = json.loads(Path(f).read_text(errors="replace"))
                except (OSError, ValueError):
                    continue
                pid = meta.get("KPlugin", {}).get("Id") or Path(f).parent.name
                if pid not in seen:
                    seen.add(pid)
                    out.append((pid, meta, f))
    return out


def _plm_bool(v, default=False) -> bool:
    return default if v in (None, "") else str(v).lower() in ("true", "1", "yes", "on")


def _plm_desktop(path: Path) -> dict:
    return sys_parse_ini(path)


def _plm_quote(cmd: str) -> str:
    """Escape % so a .desktop Exec line keeps it literally."""
    return cmd.replace("%%", "%").replace("%", "%%")


class PlasmaMixin:
    plmEffectsChanged = Signal()
    plmScriptsChanged = Signal()
    plmShortcutsChanged = Signal()
    plmRulesChanged = Signal()
    plmActivitiesChanged = Signal()
    plmRunnersChanged = Signal()
    plmLoginChanged = Signal()
    plmActionsChanged = Signal()
    plmPadsChanged = Signal()
    plmPadStateChanged = Signal()
    plmModemsChanged = Signal()
    plmHistoryAppsChanged = Signal()
    plmDisksChanged = Signal()
    plmWindowDetected = Signal("QVariantMap")   # {} when nothing was picked
    plmResult = Signal(bool, str)               # outcome of an explicit action, for info bars

    def _init_plasma(self):
        self._plm_effects = []
        self._plm_scripts = []
        self._plm_shortcuts = []
        self._plm_shortcuts_loading = False
        self._plm_shortcuts_ok = False
        self._plm_blocked = False
        if QCoreApplication.instance():        # never leave the desktop with its shortcuts off
            QCoreApplication.instance().aboutToQuit.connect(self._plm_unblock)
        self._plm_rules = []
        self._plm_activities = []
        self._plm_activity = ""
        self._plm_runners = []
        self._plm_login = {"kind": "", "sessions": [], "themes": []}
        self._plm_login_busy = False
        self._plm_actions = []
        self._plm_pads = []
        self._plm_pad_state = {"axes": [], "buttons": []}
        self._plm_pad_fd = -1
        self._plm_pad_notifier = None
        self._plm_pad_emit = QTimer(self, singleShot=True, interval=16)
        self._plm_pad_emit.timeout.connect(self.plmPadStateChanged)
        self._plm_modems = []
        self._plm_mobile = []
        self._plm_wwan = False
        self._plm_history_apps = []
        self._plm_disks = {}

    plmEffects = prop("plm_effects", "QVariantList", plmEffectsChanged)
    plmScripts = prop("plm_scripts", "QVariantList", plmScriptsChanged)
    plmShortcuts = prop("plm_shortcuts", "QVariantList", plmShortcutsChanged)
    plmShortcutsLoading = prop("plm_shortcuts_loading", bool, plmShortcutsChanged)
    plmShortcutsAvailable = prop("plm_shortcuts_ok", bool, plmShortcutsChanged)
    plmRules = prop("plm_rules", "QVariantList", plmRulesChanged)
    plmActivities = prop("plm_activities", "QVariantList", plmActivitiesChanged)
    plmActivity = prop("plm_activity", str, plmActivitiesChanged)
    plmRunners = prop("plm_runners", "QVariantList", plmRunnersChanged)
    plmLogin = prop("plm_login", "QVariantMap", plmLoginChanged)
    plmLoginBusy = prop("plm_login_busy", bool, plmLoginChanged)
    plmDeviceActions = prop("plm_actions", "QVariantList", plmActionsChanged)
    plmPads = prop("plm_pads", "QVariantList", plmPadsChanged)
    plmPadState = prop("plm_pad_state", "QVariantMap", plmPadStateChanged)
    plmModems = prop("plm_modems", "QVariantList", plmModemsChanged)
    plmMobileProfiles = prop("plm_mobile", "QVariantList", plmModemsChanged)
    plmWwan = prop("plm_wwan", bool, plmModemsChanged)
    plmHistoryApps = prop("plm_history_apps", "QVariantList", plmHistoryAppsChanged)

    plmDiskHealth = prop("plm_disks", "QVariantMap", plmDisksChanged)

    # ================================================================ config writes
    def _plm_write(self, items: list, done=None):
        """Write [(file, group, key, value or None to reset)] one after another, then call done(ok)."""
        for f, g, k, v in items:
            self._sys_over[(f, g, k)] = v
        self._sys_bump()
        queue, state = list(items), {"ok": True}

        def step(ok=True, _out=""):
            state["ok"] = state["ok"] and ok
            if not queue:
                for f, g, k, v in items:
                    if self._sys_over.get((f, g, k), v) == v:
                        self._sys_over.pop((f, g, k), None)
                self._sys_bump()
                if done:
                    done(state["ok"])
                return
            f, g, k, v = queue.pop(0)
            args = ["kwriteconfig6", "--file", f]
            for part in g.split("/"):
                args += ["--group", part]
            args += ["--key", k, "--notify"]
            self._async(args + (["--delete"] if v is None else ["--", str(v)]), step)
        step()

    @Slot(str, str, str, str, str)
    def plmSet(self, file: str, group: str, key: str, value: str, after: str = ""):
        """Write one key, then tell the program that reads it. after:
        "" | "kwin" | "effect:<id>" | "style" | "mouse" | "toolbar" | "smooth" """
        self._plm_write([(file, group, key, value)], lambda ok: self._plm_after(after, value))

    @Slot("QVariantList", str)
    def plmSetMany(self, items: list, after: str = ""):
        """plmSet for settings stored in several keys: items = [[file, group, key, value], ...]."""
        self._plm_write([tuple(str(x) for x in i) for i in items], lambda ok: self._plm_after(after))

    @Slot(str, str, str, str)
    def plmReset(self, file: str, group: str, key: str, after: str = ""):
        self._plm_write([(file, group, key, None)], lambda ok: self._plm_after(after, "true"))

    def _plm_signal(self, path: str, name: str, *args: str):
        spawn(["dbus-send", "--session", "--type=signal", path, name, *args])

    def _plm_reconfigure_effect(self, effect: str):
        dbus("org.kde.KWin", "/Effects", "org.kde.kwin.Effects.reconfigureEffect", f"string:{effect}")

    def _plm_after(self, after: str, value: str = ""):
        if after == "kwin":
            kwin_reconfigure()
        elif after.startswith("effect:"):
            self._plm_reconfigure_effect(after[7:])
        elif after in ("style", "mouse"):      # KGlobalSettings: SettingsChanged = 3, category
            self._plm_signal("/KGlobalSettings", "org.kde.KGlobalSettings.notifyChange",
                             "int32:3", "int32:7" if after == "style" else "int32:0")
        elif after == "toolbar":
            self._plm_signal("/KToolBar", "org.kde.KToolBar.styleChanged")
        elif after == "smooth":
            self._plm_signal("/SmoothScroll", "org.kde.SmoothScroll.notifyChange", f"boolean:{value}")

    def _plm_plugin_on(self, file: str, pid: str, default: bool) -> bool:
        return _plm_bool(self.sysCfg(file, "Plugins", pid + "Enabled", ""), default)

    # ================================================================ desktop effects
    @Slot()
    def refreshPlmEffects(self):
        self.sysCfgReload()
        found = []
        for d in _plm_data_dirs():                             # C++ effects
            for f in sorted(glob.glob(str(d / "kwin-wayland/builtin-effects/*.json"))):
                try:
                    found.append((Path(f).stem, json.loads(Path(f).read_text(errors="replace")), f))
                except (OSError, ValueError):
                    continue
        found += _plm_metadata(["kwin-wayland/effects", "kwin/effects"])
        out, seen = [], set()
        for pid, meta, path in found:
            k = meta.get("KPlugin", {})
            old = meta.get("org.kde.kwin.effect", {})
            if pid in seen or not k.get("Name"):
                continue
            seen.add(pid)
            default = bool(k.get("EnabledByDefault"))
            out.append({
                "id": pid, "name": _plm_local(k, "Name"), "desc": _plm_local(k, "Description"),
                "category": k.get("Category") or "Other", "default": default,
                "enabled": self._plm_plugin_on("kwinrc", pid, default),
                "exclusive": meta.get("X-KWin-Exclusive-Category") or old.get("exclusiveGroup") or "",
                "internal": bool(meta.get("X-KWin-Internal") or old.get("internal")),
                "edge": _plm_bool(meta.get("X-KWin-Border-Activate")),
                "user": path.startswith(str(_plm_user_data())),
            })
        out.sort(key=lambda e: (e["category"], e["name"].lower()))
        self._plm_effects = out
        self.plmEffectsChanged.emit()

    @Slot(str, bool)
    def plmSetEffect(self, effect: str, on: bool):
        """Turn an effect on/off. Like the KCM: only one effect per exclusive group stays on."""
        me = next((e for e in self._plm_effects if e["id"] == effect), None)
        if not me:
            return
        changes = {effect: on}
        if on and me["exclusive"]:
            changes.update({e["id"]: False for e in self._plm_effects
                            if e["exclusive"] == me["exclusive"] and e["id"] != effect and e["enabled"]})
        self._plm_effects = [{**e, "enabled": changes.get(e["id"], e["enabled"])} for e in self._plm_effects]
        self.plmEffectsChanged.emit()
        default = {e["id"]: e["default"] for e in self._plm_effects}
        items = [("kwinrc", "Plugins", i + "Enabled", None if v == default[i] else str(v).lower())
                 for i, v in changes.items()]

        def done(ok):
            for i, v in changes.items():
                dbus("org.kde.KWin", "/Effects",
                     "org.kde.kwin.Effects." + ("loadEffect" if v else "unloadEffect"), f"string:{i}")
        self._plm_write(items, done)

    # ================================================================ KWin scripts
    @Slot()
    def refreshPlmScripts(self):
        self.sysCfgReload()
        user = str(_plm_user_data())
        out = []
        for pid, meta, path in _plm_metadata(["kwin-wayland/scripts", "kwin/scripts"]):
            k = meta.get("KPlugin", {})
            out.append({"id": pid, "name": _plm_local(k, "Name") or pid, "desc": _plm_local(k, "Description"),
                        "enabled": self._plm_plugin_on("kwinrc", pid, bool(k.get("EnabledByDefault"))),
                        "user": path.startswith(user)})
        out.sort(key=lambda s: s["name"].lower())
        self._plm_scripts = out
        self.plmScriptsChanged.emit()

    @Slot(str, bool)
    def plmSetScript(self, script: str, on: bool):
        self._plm_scripts = [{**s, "enabled": on} if s["id"] == script else s for s in self._plm_scripts]
        self.plmScriptsChanged.emit()

        def done(ok):
            if not on:
                dbus("org.kde.KWin", "/Scripting", "org.kde.kwin.Scripting.unloadScript", f"string:{script}")
            dbus("org.kde.KWin", "/Scripting", "org.kde.kwin.Scripting.start")
        self._plm_write([("kwinrc", "Plugins", script + "Enabled", str(on).lower())], done)

    @Slot(QUrl)
    def plmInstallScript(self, url: QUrl):
        path = url.toLocalFile()

        def done(ok, _out):
            self.plmResult.emit(ok, "Script installed" if ok else "This file isn't a KWin script")
            self.refreshPlmScripts()
        self._async(["kpackagetool6", "--type", "KWin/Script", "--install", path], done, 30000)

    @Slot(str)
    def plmRemoveScript(self, script: str):
        def done(ok, _out):
            self.plmResult.emit(ok, "Script removed" if ok else "Couldn't remove the script")
            self.refreshPlmScripts()
        self._async(["kpackagetool6", "--type", "KWin/Script", "--remove", script], done, 30000)

    # ================================================================ screen edges
    def _plm_edge_lists(self) -> dict:
        lists = dict(_EDGE_LIST)
        for e in self._plm_effects:
            if e["edge"]:
                lists["effect:" + e["id"]] = ("Effect-" + e["id"], "BorderActivate")
        return lists

    @staticmethod
    def _plm_edge_key(key: str, touch: bool) -> str:
        if not touch:
            return key
        return "GridTouchBorderActivate" if key == "GridBorderActivate" else "Touch" + key

    def _plm_edge_values(self, group: str, key: str) -> list:
        # Overview is on the top left corner until the user changes it (overviewconfig.kcfg)
        default = "7" if (group, key) == ("Effect-overview", "BorderActivate") else ""
        raw = self.sysCfg("kwinrc", group, key, default)
        return [v.strip() for v in raw.split(",") if v.strip().isdigit() and v.strip() != _EDGE_NONE]

    @Slot(int, bool, result=str)
    def plmEdgeAction(self, edge: int, touch: bool) -> str:
        """Action id of an edge (index in ElectricBorder order), "" = nothing."""
        for aid, (g, k) in self._plm_edge_lists().items():
            if str(edge) in self._plm_edge_values(g, self._plm_edge_key(k, touch)):
                return aid
        std = self.sysCfg("kwinrc", "TouchEdges" if touch else "ElectricBorders", _EDGES[edge], "None")
        return std if std in _EDGE_STD else ""

    @Slot(int, str, bool)
    def plmSetEdgeAction(self, edge: int, action: str, touch: bool):
        items = [("kwinrc", "TouchEdges" if touch else "ElectricBorders", _EDGES[edge],
                  action if action in _EDGE_STD else "None")]
        touched = set()
        for aid, (g, base) in self._plm_edge_lists().items():
            k = self._plm_edge_key(base, touch)
            now = self._plm_edge_values(g, k)
            want = [v for v in now if v != str(edge)] + ([str(edge)] if aid == action else [])
            if want != now:
                items.append(("kwinrc", g, k, ",".join(want) or _EDGE_NONE))
                if g.startswith("Effect-"):
                    touched.add(g[7:])

        def done(ok):
            kwin_reconfigure()
            for e in touched:
                self._plm_reconfigure_effect(e)
        self._plm_write(items, done)

    # ================================================================ task switcher
    @Slot(result="QVariantList")
    def plmSwitcherLayouts(self) -> list:
        out = [{"id": pid, "name": _plm_local(meta.get("KPlugin", {}), "Name") or pid}
               for pid, meta, path in _plm_metadata(["kwin-wayland/tabbox", "kwin/tabbox"])
               if (Path(path).parent / "contents/ui/main.qml").exists()]
        for pid, meta, path in _plm_metadata(["plasma/look-and-feel"]):
            if (Path(path).parent / "contents/windowswitcher/WindowSwitcher.qml").exists():
                out.append({"id": pid, "name": _plm_local(meta.get("KPlugin", {}), "Name") or pid})
        return sorted(out, key=lambda x: x["name"].lower())

    # ================================================================ global shortcuts
    @staticmethod
    def _plm_combo_text(combo: int) -> str:
        return QKeySequence(QKeyCombination.fromCombined(combo)).toString(QKeySequence.SequenceFormat.NativeText)

    @staticmethod
    def _plm_combo_from(text: str) -> int:
        seq = QKeySequence.fromString(text, QKeySequence.SequenceFormat.PortableText)
        return seq[0].toCombined() if seq.count() else 0

    def _plm_keys(self, combos: list) -> list:
        return [{"combo": str(c), "text": self._plm_combo_text(c)} for c in combos if c]

    def _plm_standard(self) -> list:
        """Shortcuts shared by every KDE app (KStandardShortcut), kdeglobals [Shortcuts]."""
        groups: dict = {}
        for cat, name, label, default in PLM_STD_SHORTCUTS:
            raw = self.sysCfg("kdeglobals", "Shortcuts", name, default)
            keys = [self._plm_combo_from(p) for p in raw.split("; ")] if raw and raw != "none" else []
            base = [self._plm_combo_from(p) for p in default.split("; ")] if default else []
            groups.setdefault(cat, []).append({"id": name, "name": label, "keys": self._plm_keys(keys),
                                               "defaults": self._plm_keys(base)})
        return [{"id": "std:" + c, "name": c, "kind": "standard", "icon": "", "actions": a}
                for c, a in groups.items()]

    @Slot()
    def refreshPlmShortcuts(self):
        """Every component KGlobalAccel knows, with its actions and their keys."""
        self._plm_shortcuts_loading = True
        self.plmShortcutsChanged.emit()
        std = self._plm_standard()
        result, pending = [], [0]

        def finish():
            order = {"system": 0, "app": 1, "command": 2, "standard": 3}
            result.sort(key=lambda c: (order[c["kind"]], c["name"].lower()))
            self._plm_shortcuts = result + std
            self._plm_shortcuts_loading = False
            self.plmShortcutsChanged.emit()

        def got_component(ok, out):
            rows = _plm_json(out) if ok else []
            rows = rows[0] if rows else []
            if rows:
                cid, cname = rows[0][2], rows[0][3]
                kind, icon = self._plm_component_kind(cid)
                actions = [{"id": r[0], "name": r[1] or r[0], "keys": self._plm_keys(r[6]),
                            "defaults": self._plm_keys(r[7])} for r in rows]
                actions.sort(key=lambda a: a["name"].lower())
                result.append({"id": cid, "name": cname or cid, "kind": kind, "icon": icon, "actions": actions})
            pending[0] -= 1
            if pending[0] == 0:
                finish()

        def got_list(ok, out):
            data = _plm_json(out) if ok else []
            paths = data[0] if data else []
            self._plm_shortcuts_ok = bool(ok)
            if not paths:
                finish()
                return
            pending[0] = len(paths)
            for p in paths:
                self._async(["busctl", "--user", "--json=short", "call", _ACCEL[0], p,
                             "org.kde.kglobalaccel.Component", "allShortcutInfos"], got_component)
        self._async(["busctl", "--user", "--json=short", "call", *_ACCEL, "allComponents"], got_list)

    def _plm_component_kind(self, cid: str) -> tuple:
        if not cid.endswith(".desktop"):
            return "system", ""
        for d in _plm_data_dirs():
            for sub in ("applications", "kglobalaccel"):
                p = d / sub / cid
                if p.exists():
                    e = _plm_desktop(p).get("Desktop Entry", {})
                    if _plm_bool(e.get("X-KDE-GlobalAccel-CommandShortcut")):
                        return "command", e.get("Icon", "")
                    return ("app" if sub == "applications" else "system"), e.get("Icon", "")
        return "system", ""

    @Slot(int, int, result="QVariantMap")
    def plmKeyCombo(self, key: int, modifiers: int) -> dict:
        """What the shortcut dialog recorded -> {combo, text, done}. done = a full shortcut."""
        mods = modifiers & 0x1E000000            # Shift, Ctrl, Alt, Meta (not Keypad)
        only_mod = key in (0, 0x01000020, 0x01000021, 0x01000022, 0x01000023, 0x01001103, 0x01000053, 0x01000054,
                           0x01ffffff)
        if only_mod:
            text = "".join(n + "+" for m, n in ((0x10000000, "Meta"), (0x04000000, "Ctrl"),
                                                (0x08000000, "Alt"), (0x02000000, "Shift")) if mods & m)
            return {"combo": "0", "text": text, "done": False}
        if key == 0x01000002:                    # Backtab is Shift+Tab
            key = 0x01000001
        special = key >= 0x01000000 or key == 0x20 or chr(key).isalpha()
        if mods & 0x02000000 and not special:    # Shift+1 arrives as "!", which already contains Shift
            mods &= ~0x02000000
        combo = key | mods
        return {"combo": str(combo), "text": self._plm_combo_text(combo), "done": True}

    @Slot(str, str, str, result="QVariantMap")
    def plmShortcutOwner(self, component: str, action: str, combo: str) -> dict:
        """Another action that already uses these keys ({} if free)."""
        std = component.startswith("std:")
        for c in self._plm_shortcuts:
            if (c["kind"] == "standard") != std:
                continue
            for a in c["actions"]:
                if (c["id"], a["id"]) != (component, action) and any(k["combo"] == combo for k in a["keys"]):
                    return {"component": c["id"], "componentName": c["name"], "action": a["id"], "name": a["name"]}
        return {}

    def _plm_find_action(self, component: str, action: str):
        c = next((c for c in self._plm_shortcuts if c["id"] == component), None)
        a = next((a for a in c["actions"] if a["id"] == action), None) if c else None
        return c, a

    @Slot(str, str, "QVariantList")
    def plmSetShortcut(self, component: str, action: str, combos: list):
        """Replace all keys of an action; keys taken from another action are removed there first."""
        combos = list(dict.fromkeys(str(int(c)) for c in combos))
        c, a = self._plm_find_action(component, action)
        if not a:
            return
        jobs = []
        for combo in combos:
            owner = self.plmShortcutOwner(component, action, combo)
            if owner:
                oc, oa = self._plm_find_action(owner["component"], owner["action"])
                jobs.append((oc, oa, [k["combo"] for k in oa["keys"] if k["combo"] not in combos]))
        jobs.append((c, a, combos))
        self._plm_apply_shortcuts(jobs)

    def _plm_apply_shortcuts(self, jobs: list):
        """Run [(component, action, combos)] in order, updating the shown list at once."""
        for c, a, combos in jobs:
            a["keys"] = self._plm_keys([int(x) for x in combos])
        self._plm_shortcuts = list(self._plm_shortcuts)
        self.plmShortcutsChanged.emit()
        queue = list(jobs)

        def step(ok=True, _out=""):
            if not ok:
                self.plmResult.emit(False, "KDE didn't accept this shortcut")
                self.refreshPlmShortcuts()
                return
            if not queue:
                return
            c, a, combos = queue.pop(0)
            if c["kind"] == "standard":
                text = "; ".join(QKeySequence(QKeyCombination.fromCombined(int(x))).toString() for x in combos)
                same = [k["combo"] for k in a["defaults"]] == combos
                self._plm_write([("kdeglobals", "Shortcuts", a["id"], None if same else text)],
                                lambda good: step(good))
                return
            args = ["busctl", "--user", "call", *_ACCEL, "setForeignShortcutKeys", "asa(ai)",
                    "4", c["id"], a["id"], c["name"], a["name"], str(len(combos))]
            for x in combos:                      # one QKeySequence = four key codes; ints are signed
                v = int(x)
                args += ["4", str(v - (1 << 32) if v >= 1 << 31 else v), "0", "0", "0"]
            self._async(args, step)
        step()

    @Slot(str, str)
    def plmResetShortcut(self, component: str, action: str):
        _c, a = self._plm_find_action(component, action)
        if a:
            self.plmSetShortcut(component, action, [k["combo"] for k in a["defaults"]])

    @Slot(str)
    def plmResetComponent(self, component: str):
        c = next((c for c in self._plm_shortcuts if c["id"] == component), None)
        if c:
            self._plm_apply_shortcuts([(c, a, [k["combo"] for k in a["defaults"]]) for a in c["actions"]
                                       if a["keys"] != a["defaults"]])

    @Slot(bool)
    def plmBlockShortcuts(self, block: bool):
        """While a shortcut is recorded, keys must reach this window instead of running their action."""
        if block == self._plm_blocked:
            return
        self._plm_blocked = block
        dbus(_ACCEL[0], _ACCEL[1], _ACCEL[2] + ".blockGlobalShortcuts", f"boolean:{str(block).lower()}")

    def _plm_unblock(self):
        self.plmBlockShortcuts(False)

    @Slot(str, str)
    def plmAddCommand(self, command: str, name: str):
        """Same as the KCM: a hidden .desktop file whose launch action can get a shortcut."""
        command = command.strip().replace("\n", " ")
        try:
            exe = Path(shlex.split(command)[0]).name
        except (ValueError, IndexError):
            self.plmResult.emit(False, "Enter a valid command")
            return
        exe = re.sub(r"[^A-Za-z0-9_.-]", "_", exe)
        name = (name.strip() or command).replace("\n", " ")
        folder = _plm_user_data() / "applications"
        n, path = 1, folder / f"net.local.{exe}.desktop"
        while path.exists():
            n += 1
            path = folder / f"net.local.{exe}-{n}.desktop"
        try:
            folder.mkdir(parents=True, exist_ok=True)
            path.write_text("[Desktop Entry]\nType=Application\n"
                            f"Name={name.replace(chr(92), chr(92) * 2)}\n"
                            f"Exec={_plm_quote(command).replace(chr(92), chr(92) * 2)}\nNoDisplay=true\n"
                            "StartupNotify=false\nX-KDE-GlobalAccel-CommandShortcut=true\n")
        except OSError:
            self.plmResult.emit(False, "Couldn't save the command")
            return
        self.plmAddShortcutApp(path.name, name)

    @Slot(result="QVariantList")
    def plmApps(self) -> list:
        """Installed apps [{id, name}] for pickers."""
        out = {}
        for d in _plm_data_dirs():
            for f in glob.glob(str(d / "applications/*.desktop")):
                if Path(f).name in out:
                    continue
                e = _plm_desktop(Path(f)).get("Desktop Entry", {})
                hidden = _plm_bool(e.get("NoDisplay")) or _plm_bool(e.get("Hidden")) or e.get("Type") != "Application"
                out[Path(f).name] = "" if hidden else e.get("Name", "")
        return sorted(({"id": i, "name": n} for i, n in out.items() if n), key=lambda a: a["name"].lower())

    @Slot(str, str)
    def plmAddShortcutApp(self, desktop: str, name: str):
        """Register an app with KGlobalAccel (register + unregister a dummy action, like the KCM)."""
        def registered(ok, _out):
            self._async(["busctl", "--user", "call", *_ACCEL, "unregister", "ss", desktop, ""],
                        lambda ok2, _o: self.refreshPlmShortcuts())
            if not ok:
                self.plmResult.emit(False, "Couldn't add this to your shortcuts")
        self._async(["busctl", "--user", "call", *_ACCEL, "doRegister", "as", "4", desktop, "", name, ""], registered)

    @Slot(str)
    def plmRemoveComponent(self, component: str):
        """Remove a command (and its .desktop file) or forget an app's shortcuts."""
        c = next((c for c in self._plm_shortcuts if c["id"] == component), None)
        if not c or c["kind"] not in ("command", "app"):
            return
        if c["kind"] == "command":
            f = _plm_user_data() / "applications" / Path(component).name
            try:
                f.unlink(missing_ok=True)
            except OSError:
                self.plmResult.emit(False, "Couldn't remove the command")
                return
        self._plm_shortcuts = [x for x in self._plm_shortcuts if x["id"] != component]
        self.plmShortcutsChanged.emit()

        def got_path(ok, out):
            data = _plm_json(out) if ok else []
            if data:
                self._async(["busctl", "--user", "call", _ACCEL[0], data[0], "org.kde.kglobalaccel.Component",
                             "cleanUp"], lambda ok2, _o: self.refreshPlmShortcuts())
        # Clear the keys first so the app's shortcuts stop working, then drop the component.
        queue = [(c, a, []) for a in c["actions"] if a["keys"]]

        def step(ok=True, _out=""):
            if queue:
                cc, a, _k = queue.pop(0)
                self._async(["busctl", "--user", "call", *_ACCEL, "setForeignShortcutKeys", "asa(ai)", "4",
                             cc["id"], a["id"], cc["name"], a["name"], "0"], step)
            else:
                self._async(["busctl", "--user", "--json=short", "call", *_ACCEL, "getComponent", "s", component],
                            got_path)
        step()

    # ================================================================ window rules
    @Slot()
    def refreshPlmRules(self):
        self.sysCfgReload()
        ini = self._sys_ini("kwinrulesrc")
        gen = ini.get("General", {})
        ids = [r for r in gen.get("rules", "").split(",") if r]
        if not ids and gen.get("count", "").isdigit():        # files written before Plasma 5.27
            ids = [str(i) for i in range(1, int(gen["count"]) + 1)]
        self._plm_rules = [{"id": r, "name": ini.get(r, {}).get("Description") or
                            ini.get(r, {}).get("description") or "Unnamed rule",
                            "enabled": _plm_bool(ini.get(r, {}).get("Enabled"), True),
                            "data": dict(ini.get(r, {}))} for r in ids]
        self.plmRulesChanged.emit()

    def _plm_rules_index(self) -> list:
        ids = [r["id"] for r in self._plm_rules]
        return [("kwinrulesrc", "General", "count", str(len(ids))),
                ("kwinrulesrc", "General", "rules", ",".join(ids) or None)]

    def _plm_rules_done(self, _ok):
        kwin_reconfigure()
        self.refreshPlmRules()

    @Slot("QVariantMap", result=str)
    def plmAddRule(self, values: dict) -> str:
        rid = str(uuid.uuid4())
        data = {k: str(v) for k, v in values.items()}
        self._plm_rules = self._plm_rules + [{"id": rid, "name": data.get("Description", "New rule"),
                                              "enabled": True, "data": data}]
        self.plmRulesChanged.emit()
        self._plm_write([("kwinrulesrc", rid, k, v) for k, v in data.items()] + self._plm_rules_index(),
                        self._plm_rules_done)
        return rid

    @Slot(str, "QVariantMap")
    def plmSetRule(self, rid: str, values: dict):
        """Change some keys of a rule; an empty string removes the key."""
        new = {k: (None if v in (None, "") else str(v)) for k, v in values.items()}
        out = []
        for r in self._plm_rules:
            if r["id"] == rid:
                data = {**r["data"], **new}
                data = {k: v for k, v in data.items() if v is not None}
                r = {**r, "data": data, "name": data.get("Description") or r["name"],
                     "enabled": _plm_bool(data.get("Enabled"), True)}
            out.append(r)
        self._plm_rules = out
        self.plmRulesChanged.emit()
        self._plm_write([("kwinrulesrc", rid, k, v) for k, v in new.items()], self._plm_rules_done)

    @Slot(str)
    def plmRemoveRule(self, rid: str):
        rule = next((r for r in self._plm_rules if r["id"] == rid), None)
        if not rule:
            return
        self._plm_rules = [r for r in self._plm_rules if r["id"] != rid]
        self.plmRulesChanged.emit()
        # the index goes first: KWin must never see a listed rule with no keys (it would match everything)
        self._plm_write(self._plm_rules_index() + [("kwinrulesrc", rid, k, None) for k in rule["data"]],
                        self._plm_rules_done)

    @Slot(str, int)
    def plmMoveRule(self, rid: str, delta: int):
        rules = list(self._plm_rules)
        i = next((i for i, r in enumerate(rules) if r["id"] == rid), -1)
        j = i + delta
        if i < 0 or not 0 <= j < len(rules):
            return
        rules[i], rules[j] = rules[j], rules[i]
        self._plm_rules = rules
        self.plmRulesChanged.emit()
        self._plm_write(self._plm_rules_index(), self._plm_rules_done)

    @Slot()
    def plmDetectWindow(self):
        """KWin turns the pointer into a crosshair; click a window to read its properties."""
        def done(ok, out):
            data = _plm_json(out) if ok else []
            info = {k: v.get("data") for k, v in data[0].items()} if data else {}
            self.plmWindowDetected.emit({k: v for k, v in info.items() if isinstance(v, (str, int, float, bool))})
        self._async(["busctl", "--user", "--json=short", "--timeout=60", "call", "org.kde.KWin", "/KWin",
                     "org.kde.KWin", "queryWindowInfo"], done, 62000)

    @Slot(result="QVariantList")
    def plmColorSchemes(self) -> list:
        out = {}
        for d in _plm_data_dirs():
            for f in glob.glob(str(d / "color-schemes/*.colors")):
                out.setdefault(Path(f).stem, sys_parse_ini(Path(f)).get("General", {}).get("Name") or Path(f).stem)
        return sorted(({"id": i, "name": n} for i, n in out.items()), key=lambda c: c["name"].lower())

    # ================================================================ activities
    @Slot()
    def refreshPlmActivities(self):
        self.sysCfgReload()

        def got_current(ok, out):
            data = _plm_json(out) if ok else []
            self._plm_activity = data[0] if data else ""
            self.plmActivitiesChanged.emit()

        def got(ok, out):
            data = _plm_json(out) if ok else []
            old = {a["id"]: a["private"] for a in self._plm_activities}
            self._plm_activities = [{"id": a[0], "name": a[1], "desc": a[2], "icon": a[3],
                                     "private": old.get(a[0], False)} for a in (data[0] if data else [])]
            self.plmActivitiesChanged.emit()
            for a in self._plm_activities:
                self._plm_read_private(a["id"])
        self._async(["busctl", "--user", "--json=short", "call", *_ACT, "ListActivitiesWithInformation"], got)
        self._async(["busctl", "--user", "--json=short", "call", *_ACT, "CurrentActivity"], got_current)

    def _plm_private_path(self, aid: str) -> str:
        return f"org.kde.ActivityManager.Resources.Scoring/isOTR/{aid}"

    def _plm_read_private(self, aid: str):
        def got(ok, out):
            data = _plm_json(out) if ok else []
            v = data[0].get("data") if data and isinstance(data[0], dict) else False
            self._plm_activities = [{**a, "private": bool(v)} if a["id"] == aid else a for a in self._plm_activities]
            self.plmActivitiesChanged.emit()
        self._async(["busctl", "--user", "--json=short", "call", *_FEATURES, "GetValue", "s",
                     self._plm_private_path(aid)], got)

    def _plm_act_call(self, *args):
        self._async(["busctl", "--user", "call", *_ACT, *args], lambda ok, _o: self.refreshPlmActivities())

    @Slot(str)
    def plmAddActivity(self, name: str):
        self._plm_act_call("AddActivity", "s", name)

    @Slot(str)
    def plmRemoveActivity(self, aid: str):
        self._plm_act_call("RemoveActivity", "s", aid)

    @Slot(str)
    def plmSwitchActivity(self, aid: str):
        self._plm_act_call("SetCurrentActivity", "s", aid)

    @Slot(str, str, str)
    def plmSetActivity(self, aid: str, field: str, value: str):
        method = {"name": "SetActivityName", "desc": "SetActivityDescription", "icon": "SetActivityIcon"}.get(field)
        if method:
            self._plm_act_call(method, "ss", aid, value)

    @Slot(str, bool)
    def plmSetActivityPrivate(self, aid: str, on: bool):
        self._plm_activities = [{**a, "private": on} if a["id"] == aid else a for a in self._plm_activities]
        self.plmActivitiesChanged.emit()
        self._async(["busctl", "--user", "call", *_FEATURES, "SetValue", "sv", self._plm_private_path(aid),
                     "b", str(on).lower()])

    # ================================================================ search (KRunner) plugins
    @Slot()
    def refreshPlmRunners(self):
        self.sysCfgReload()
        found = {}
        for base in QCoreApplication.libraryPaths():
            for f in glob.glob(os.path.join(base, "kf6", "krunner", "*.so")):
                k = (QPluginLoader(f).metaData().get("MetaData") or {}).get("KPlugin") or {}
                pid = k.get("Id") or Path(f).stem
                if k.get("Name"):
                    found.setdefault(pid, {"id": pid, "name": _plm_local(k, "Name"), "desc": _plm_local(k, "Description"),
                                           "icon": k.get("Icon", ""), "default": bool(k.get("EnabledByDefault"))})
        for d in _plm_data_dirs():
            for f in glob.glob(str(d / "krunner/dbusplugins/*.desktop")):
                e = _plm_desktop(Path(f)).get("Desktop Entry", {})
                pid = e.get("X-KDE-PluginInfo-Name") or Path(f).stem
                if e.get("Name"):
                    found.setdefault(pid, {"id": pid, "name": e["Name"], "desc": e.get("Comment", ""),
                                           "icon": e.get("Icon", ""),
                                           "default": _plm_bool(e.get("X-KDE-PluginInfo-EnabledByDefault"))})
        favs = self._plm_favorites()
        out = [{**r, "enabled": self._plm_plugin_on("krunnerrc", r["id"], r["default"]), "favorite": r["id"] in favs}
               for r in found.values()]
        out.sort(key=lambda r: (favs.index(r["id"]) if r["favorite"] else 99, r["name"].lower()))
        self._plm_runners = out
        self.plmRunnersChanged.emit()

    def _plm_favorites(self) -> list:
        raw = self.sysCfg("krunnerrc", "Plugins/Favorites", "plugins",
                          "krunner_sessions,krunner_powerdevil,krunner_services,krunner_systemsettings")
        return [p for p in raw.split(",") if p]

    @Slot(str, bool)
    def plmSetRunner(self, runner: str, on: bool):
        self._plm_runners = [{**r, "enabled": on} if r["id"] == runner else r for r in self._plm_runners]
        self.plmRunnersChanged.emit()
        self._plm_write([("krunnerrc", "Plugins", runner + "Enabled", str(on).lower())])

    @Slot(str, bool)
    def plmSetRunnerFavorite(self, runner: str, on: bool):
        favs = [f for f in self._plm_favorites() if f != runner] + ([runner] if on else [])
        self._plm_runners = [{**r, "favorite": r["id"] in favs} for r in self._plm_runners]
        self.plmRunnersChanged.emit()
        self._plm_write([("krunnerrc", "Plugins/Favorites", "plugins", ",".join(favs))])

    # ================================================================ login screen
    @Slot()
    def refreshPlmLogin(self):
        """Which display manager runs, and its automatic sign-in settings."""
        unit = Path(os.path.realpath("/etc/systemd/system/display-manager.service")).name
        kind = {"plasmalogin.service": "plasma", "sddm.service": "sddm"}.get(unit, "")
        name = {"plasma": "plasmalogin", "sddm": "sddm"}.get(kind, "")
        cfg: dict = {}
        if name:
            files = sorted(glob.glob(f"/usr/lib/{name}/{name}.conf.d/*.conf"))
            files += sorted(glob.glob(f"/etc/{name}.conf.d/*.conf")) + [f"/etc/{name}.conf"]
            for f in files:
                for g, kv in sys_parse_ini(Path(f)).items():
                    cfg.setdefault(g, {}).update(kv)
        sessions, seen = [], set()
        for d in ("/usr/share/wayland-sessions", "/usr/share/xsessions"):
            for f in sorted(glob.glob(d + "/*.desktop")):
                e = _plm_desktop(Path(f)).get("Desktop Entry", {})
                fid = Path(f).name if kind == "plasma" else Path(f).stem
                if e.get("Name") and not _plm_bool(e.get("Hidden")) and fid not in seen:
                    seen.add(fid)
                    sessions.append({"id": fid, "name": e["Name"]})
        themes = []
        if kind == "sddm":
            for f in sorted(glob.glob("/usr/share/sddm/themes/*/metadata.desktop")):
                e = _plm_desktop(Path(f)).get("SddmGreeterTheme", {})
                themes.append({"id": Path(f).parent.name, "name": e.get("Name") or Path(f).parent.name})
        auto = cfg.get("Autologin", {})
        self._plm_login = {
            "kind": kind, "sessions": sessions, "themes": themes,
            "user": auto.get("User", ""), "session": auto.get("Session", ""),
            "relogin": _plm_bool(auto.get("Relogin")),
            "theme": cfg.get("Theme", {}).get("Current", ""),
            "clock": _plm_bool(cfg.get("Greeter", {}).get("ShowClock"), True),
        }
        self.plmLoginChanged.emit()

    @Slot(result=str)
    def plmUserName(self) -> str:
        return pwd.getpwuid(os.getuid()).pw_name

    @Slot("QVariantMap")
    def plmSetLogin(self, values: dict):
        """values: user, session, relogin, theme, clock. Asks for the administrator password once."""
        where = {"user": ("Autologin", "User"), "session": ("Autologin", "Session"), "relogin": ("Autologin", "Relogin"),
                 "theme": ("Theme", "Current"), "clock": ("Greeter", "ShowClock")}
        kind = self._plm_login["kind"]
        args = []
        for k, v in values.items():
            if k in where:
                args += [*where[k], str(v).lower() if isinstance(v, bool) else str(v)]
        if not kind or not args or self._plm_login_busy:
            return
        # Values are positional parameters, never part of the script text.
        script = ('set -e; f="$1"; old="$2"; shift 2; mkdir -p "$(dirname "$f")"; '
                  'while [ $# -ge 3 ]; do '
                  'kwriteconfig6 --file "$f" --group "$1" --key "$2" -- "$3"; '
                  'if [ -n "$old" ] && [ -f "$old" ]; then kwriteconfig6 --file "$old" --group "$1" --key "$2" --delete; fi; '
                  'shift 3; done; chmod 644 "$f"')
        target, old = (("/etc/plasmalogin.conf", "") if kind == "plasma"
                       else ("/etc/sddm.conf.d/kde_settings.conf", "/etc/sddm.conf"))
        self._plm_login_busy = True
        self.plmLoginChanged.emit()

        def done(ok, _out):
            self._plm_login_busy = False
            self.refreshPlmLogin()
            self.plmResult.emit(ok, "Login screen settings saved" if ok else "Nothing was changed")
        self._async(["pkexec", "sh", "-c", script, "sh", target, old, *args], done, 120000)

    # ================================================================ device actions
    @Slot()
    def refreshPlmDeviceActions(self):
        user = _plm_user_data() / "solid/actions"
        out, seen = [], set()
        for d in _plm_data_dirs():
            for f in sorted(glob.glob(str(d / "solid/actions/*.desktop"))):
                p = Path(f)
                if p.name in seen:
                    continue
                seen.add(p.name)
                ini = _plm_desktop(p)
                main = ini.get("Desktop Entry", {})
                for act in [a for a in main.get("Actions", "").split(";") if a]:
                    e = ini.get("Desktop Action " + act, {})
                    if e.get("Name"):
                        out.append({"id": p.name, "action": act, "name": e["Name"], "icon": e.get("Icon", ""),
                                    "exec": e.get("Exec", ""), "predicate": main.get("X-KDE-Solid-Predicate", ""),
                                    "custom": p.parent == user and _plm_bool(main.get("X-KDE-Action-Custom"))})
        out.sort(key=lambda a: a["name"].lower())
        self._plm_actions = out
        self.plmActionsChanged.emit()

    @Slot(str, str, str)
    def plmAddDeviceAction(self, name: str, command: str, predicate: str):
        name, command = name.strip().replace("\n", " "), command.strip().replace("\n", " ")
        folder = _plm_user_data() / "solid/actions"
        base = re.sub(r"[^\w.-]", "-", name) or "action"
        n, path = 1, folder / f"{base}.desktop"
        while path.exists():
            n += 1
            path = folder / f"{base}-{n}.desktop"
        esc = lambda s: s.replace("\\", "\\\\")  # noqa: E731
        try:
            folder.mkdir(parents=True, exist_ok=True)
            path.write_text(f"[Desktop Entry]\nActions=open;\nType=Service\nX-KDE-Action-Custom=true\n"
                            f"X-KDE-Solid-Predicate={predicate}\n\n[Desktop Action open]\n"
                            f"Name={esc(name)}\nIcon=system-run\nExec={esc(command)}\n")
        except OSError:
            self.plmResult.emit(False, "Couldn't save the action")
        self.refreshPlmDeviceActions()

    @Slot(str)
    def plmRemoveDeviceAction(self, file: str):
        if any(a["id"] == file and a["custom"] for a in self._plm_actions):
            try:
                (_plm_user_data() / "solid/actions" / Path(file).name).unlink(missing_ok=True)
            except OSError:
                self.plmResult.emit(False, "Couldn't remove the action")
        self.refreshPlmDeviceActions()

    # ================================================================ game controllers (Linux joystick API)
    @Slot()
    def refreshPlmPads(self):
        out = []
        for d in sorted(glob.glob("/sys/class/input/js*")):
            try:
                name = Path(d, "device/name").read_text().strip()
            except OSError:
                name = "Game controller"
            out.append({"id": Path(d).name, "name": name})
        if out != self._plm_pads:
            self._plm_pads = out
            self.plmPadsChanged.emit()

    @Slot(str)
    def plmOpenPad(self, pad: str):
        """Start reading a controller for the test page ("" stops)."""
        self._plm_close_pad()
        self._plm_pad_state = {"axes": [], "buttons": []}
        if re.fullmatch(r"js\d+", pad):
            try:
                self._plm_pad_fd = os.open(f"/dev/input/{pad}", os.O_RDONLY | os.O_NONBLOCK)
            except OSError:
                self._plm_pad_fd = -1
            if self._plm_pad_fd >= 0:
                self._plm_pad_notifier = QSocketNotifier(self._plm_pad_fd, QSocketNotifier.Type.Read, self)
                self._plm_pad_notifier.activated.connect(self._plm_read_pad)
        self.plmPadStateChanged.emit()

    def _plm_close_pad(self):
        if self._plm_pad_notifier:
            self._plm_pad_notifier.setEnabled(False)
            self._plm_pad_notifier.deleteLater()
            self._plm_pad_notifier = None
        if self._plm_pad_fd >= 0:
            os.close(self._plm_pad_fd)
            self._plm_pad_fd = -1

    def _plm_read_pad(self, *_):
        try:
            data = os.read(self._plm_pad_fd, 8 * 64)
        except BlockingIOError:
            return
        except OSError:                            # unplugged
            data = b""
        if not data:
            self._plm_close_pad()
            self.refreshPlmPads()
            return
        self._plm_pad_events(data)

    def _plm_pad_events(self, data: bytes):
        axes, buttons = list(self._plm_pad_state["axes"]), list(self._plm_pad_state["buttons"])
        for _t, value, kind, num in struct.iter_unpack("IhBB", data[:len(data) // 8 * 8]):
            kind &= 0x7F                           # drop JS_EVENT_INIT
            target = buttons if kind == 1 else axes if kind == 2 else None
            if target is None:
                continue
            target.extend([0] * (num + 1 - len(target)))
            target[num] = value if kind == 1 else round(value / 32767, 3)
        self._plm_pad_state = {"axes": axes, "buttons": buttons}
        if not self._plm_pad_emit.isActive():
            self._plm_pad_emit.start()

    # ================================================================ drive health (UDisks2)
    @Slot()
    def refreshPlmDisks(self):
        """Self-check result and temperature of each drive, by block device name ("sda", "nvme0n1")."""
        def got(ok, out):
            data = _plm_json(out) if ok else []
            objects = data[0] if data else {}
            get = lambda i, k: (i.get(k) or {}).get("data")  # noqa: E731
            drives = {}
            for path, ifaces in objects.items():
                ata = ifaces.get("org.freedesktop.UDisks2.Drive.Ata", {})
                nvme = ifaces.get("org.freedesktop.UDisks2.NVMe.Controller", {})
                if get(ata, "SmartSupported") and get(ata, "SmartUpdated"):
                    drives[path] = {"bad": bool(get(ata, "SmartFailing")), "kelvin": get(ata, "SmartTemperature")}
                elif get(nvme, "SmartUpdated"):
                    drives[path] = {"bad": bool(get(nvme, "SmartCriticalWarning")), "kelvin": get(nvme, "SmartTemperature")}
            health = {}
            for path, ifaces in objects.items():
                d = drives.get(get(ifaces.get("org.freedesktop.UDisks2.Block", {}), "Drive"))
                if d:
                    c = round(d["kelvin"] - 273.15) if d["kelvin"] else 0
                    health[path.rsplit("/", 1)[-1]] = {"bad": d["bad"], "celsius": c}
            self._plm_disks = health
            self.plmDisksChanged.emit()
        self._async(["busctl", "--system", "--json=short", "call", "org.freedesktop.UDisks2", "/org/freedesktop/UDisks2",
                     "org.freedesktop.DBus.ObjectManager", "GetManagedObjects"], got)

    # ================================================================ mobile broadband
    @Slot()
    def refreshPlmModems(self):
        def got_list(ok, out):
            try:
                paths = json.loads(out).get("modem-list", []) if ok else []
            except ValueError:
                paths = []
            if not paths:
                self._plm_modems = []
                self.plmModemsChanged.emit()
                return
            result = {}

            def one(path):
                def got(ok2, out2):
                    try:
                        m = json.loads(out2).get("modem", {}) if ok2 else {}
                    except ValueError:
                        m = {}
                    g, tg = m.get("generic", {}), m.get("3gpp", {})
                    clean = lambda v: "" if v in (None, "--") else str(v)  # noqa: E731
                    result[path] = {"id": path, "name": " ".join(x for x in (clean(g.get("manufacturer")),
                                                                            clean(g.get("model"))) if x) or "Modem",
                                    "state": clean(g.get("state")), "operator": clean(tg.get("operator-name")),
                                    "imei": clean(tg.get("imei")),
                                    "signal": clean((g.get("signal-quality") or {}).get("value")),
                                    "tech": ", ".join(g.get("access-technologies") or [])}
                    if len(result) == len(paths):
                        self._plm_modems = [result[p] for p in paths]
                        self.plmModemsChanged.emit()
                self._async(["mmcli", "-J", "-m", path], got)
            for p in paths:
                one(p)

        def got_radio(ok, out):
            self._plm_wwan = ok and out.strip() == "enabled"
            self.plmModemsChanged.emit()

        def got_profiles(ok, out):
            rows = []
            for line in out.splitlines() if ok else []:
                parts = [p.replace("\\:", ":") for p in re.split(r"(?<!\\):", line)]
                if len(parts) >= 4 and parts[2] == "gsm":
                    rows.append({"uuid": parts[0], "name": parts[1], "active": parts[3] == "yes",
                                 "apn": "", "roaming": True})
            self._plm_mobile = rows
            self.plmModemsChanged.emit()
            for r in rows:
                self._plm_read_mobile(r["uuid"])
        self._async(["mmcli", "-J", "-L"], got_list)
        self._async(["nmcli", "radio", "wwan"], got_radio)
        self._async(["nmcli", "-t", "-f", "UUID,NAME,TYPE,ACTIVE", "connection", "show"], got_profiles)

    def _plm_read_mobile(self, uid: str):
        def got(ok, out):
            v = dict(line.split(":", 1) for line in out.splitlines() if ":" in line) if ok else {}
            self._plm_mobile = [{**r, "apn": v.get("gsm.apn", ""), "roaming": v.get("gsm.home-only") != "yes"}
                                if r["uuid"] == uid else r for r in self._plm_mobile]
            self.plmModemsChanged.emit()
        self._async(["nmcli", "-t", "-f", "gsm.apn,gsm.home-only", "connection", "show", uid], got)

    def _plm_nm(self, args: list, fail: str):
        def done(ok, _out):
            if not ok:
                self.plmResult.emit(False, fail)
            self.refreshPlmModems()
        self._async(["nmcli", *args], done, 45000)

    @Slot(bool)
    def plmSetWwan(self, on: bool):
        self._plm_wwan = on
        self.plmModemsChanged.emit()
        self._plm_nm(["radio", "wwan", "on" if on else "off"], "Couldn't change the cellular radio")

    @Slot(str, str)
    def plmAddMobile(self, name: str, apn: str):
        self._plm_nm(["connection", "add", "type", "gsm", "ifname", "*", "con-name", name, "apn", apn],
                     "Couldn't add this APN")

    @Slot(str, bool)
    def plmConnectMobile(self, uid: str, on: bool):
        self._plm_nm(["connection", "up" if on else "down", uid], "Couldn't connect")

    @Slot(str, bool)
    def plmSetRoaming(self, uid: str, on: bool):
        self._plm_nm(["connection", "modify", uid, "gsm.home-only", "no" if on else "yes"], "Couldn't change roaming")

    @Slot(str)
    def plmRemoveMobile(self, uid: str):
        self._plm_nm(["connection", "delete", uid], "Couldn't remove this APN")

    # ================================================================ activity history: apps
    _PLM_SCORING = "Plugin-org.kde.ActivityManager.Resources.Scoring"

    @Slot()
    def refreshPlmHistoryApps(self):
        """Apps that have recent items, and whether Plasma may remember what they open."""
        self.sysCfgReload()
        get = lambda k: [x for x in self.sysCfg("kactivitymanagerd-pluginsrc", self._PLM_SCORING, k, "").split(",") if x]  # noqa: E731
        blocked, allowed = set(get("blocked-applications")), set(get("allowed-applications"))
        by_default = _plm_bool(self.sysCfg("kactivitymanagerd-pluginsrc", self._PLM_SCORING, "blocked-by-default", ""))
        names = blocked | allowed
        db = _plm_user_data() / "kactivitymanagerd/resources/database"
        if db.exists():
            try:
                con = sqlite3.connect(f"file:{db}?mode=ro", uri=True, timeout=0.5)
                names |= {r[0] for r in con.execute("SELECT DISTINCT initiatingAgent FROM ResourceScoreCache") if r[0]}
                con.close()
            except sqlite3.Error:
                pass
        out = []
        for n in names:
            e = {}
            for d in _plm_data_dirs():
                p = d / "applications" / f"{n}.desktop"
                if p.exists():
                    e = _plm_desktop(p).get("Desktop Entry", {})
                    break
            out.append({"id": n, "name": e.get("Name") or n, "icon": e.get("Icon", ""),
                        "allowed": n in allowed or (n not in blocked and not by_default)})
        out.sort(key=lambda a: a["name"].lower())
        self._plm_history_apps = out
        self.plmHistoryAppsChanged.emit()

    @Slot(str, bool)
    def plmSetHistoryApp(self, app: str, allow: bool):
        self._plm_history_apps = [{**a, "allowed": allow} if a["id"] == app else a for a in self._plm_history_apps]
        self.plmHistoryAppsChanged.emit()
        pick = lambda want: ",".join(a["id"] for a in self._plm_history_apps if a["allowed"] == want)  # noqa: E731
        f = "kactivitymanagerd-pluginsrc"
        # 1 = "only for specific applications" (ApplicationsPolicy in kcm_recentFiles.h)
        self._plm_write([(f, self._PLM_SCORING, "blocked-applications", pick(False)),
                         (f, self._PLM_SCORING, "allowed-applications", pick(True)),
                         (f, self._PLM_SCORING, "what-to-remember", "1" if pick(False) else "0")])
