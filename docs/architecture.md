# ארכיטקטורה: איך RustDesk מציג את חלון החיבור

מסמך זה מסביר את המסלולים שגורמים לחלון ה-Connection Manager (CM) להופיע, כדי שיהיה ברור מה בדיוק נחסם.

## תהליכים

ב-Windows, RustDesk מורכב מכמה תהליכים:

| תהליך | ארגומנט | הרצה כ | תפקיד |
|---|---|---|---|
| שירות | `--service` | SYSTEM | מאזין לחיבורים נכנסים, מנהל הרשאות |
| CM | `--cm` | משתמש מחובר | חלון ניהול החיבורים (Flutter) |
| Tray | `--tray` | משתמש מחובר | אייקון במגש המערכת |
| Desktop | `--desktop` | משתמש מחובר | חלון ה-UI הראשי שנפתח ידנית |

השירות מפעיל את תהליכי ה-CM וה-Tray בתוך סשן המשתמש באמצעות `run_as_user`, עם `si.wShowWindow = SW_HIDE` — כלומר הם נולדים מוסתרים, אבל ה-Flutter מציג אותם בעצמו.

## מסלול ההצגה

```
חיבור נכנס
  └─ src/server/connection.rs
       ├─ approve_mode()  ──► Password / Click / Both
       │     └─ Click/Both: ממתין ללחיצה על חלון ה-CM
       └─ try_start_cm() / try_start_cm_ipc()
             ├─ מפעיל תהליך --cm  (src/server/connection.rs:6652 start_ipc)
             └─ מפעיל תהליך --tray (src/server/connection.rs:3007 try_start_cm_ipc)

תהליך --cm עולה
  └─ flutter/lib/main.dart  runConnectionManagerScreen()
       ├─ קורא bind.cmGetConfig(name: "hide_cm")
       │     └─ src/flutter_ffi.rs:2327 cm_get_config()
       │           └─ src/ipc.rs:1021  ──► hide_cm  (Pro/custom-client gate)
       ├─ hideCm == true  ──► hideCmWindow(isStartup: true)
       └─ hideCm == false ──► ממתין ל-showCmWindow()
```

## `hideCmWindow` / `showCmWindow`

`flutter/lib/main.dart`

```dart
Future<void> hideCmWindow({bool isStartup = false}) async {
  await windowManager.setOpacity(0);
  await windowManager.waitUntilReadyToShow(windowOptions, () async {
    await mainHideDock();
    await windowManager.minimize();
    await windowManager.hide();
    _isCmReadyToShow = true;
  });
}

Future<void> showCmWindow({bool isStartup = false}) async {
  await windowManager.waitUntilReadyToShow(windowOptions, () async {
    await windowManager.show();
    await windowManager.focus();
    await windowManager.setOpacity(1);
  });
}
```

`window_manager` הוא fork של RustDesk (`rustdesk-org/window_manager` @ `cf4aef05`, v0.3.6):

- `Show()` → `WS_VISIBLE` + `SetWindowPos(HWND_TOP)` + `ShowWindowAsync(SW_SHOW)` + `SetForegroundWindow`
- `Hide()` → `ShowWindow(SW_HIDE)`
- `Minimize()` → `PostMessage(WM_SYSCOMMAND, SC_MINIMIZE)`
- `SetOpacity()` → `WS_EX_LAYERED` + `SetLayeredWindowAttributes`

## כל נקודות ההצגה ב-Flutter

אלה כל המקומות בקוד שקוראים ל-`showCmWindow()`, `windowManager.show()` או `windowOnTop()`:

| קובץ | פונקציה | שורה (בסביבה) | מוגן? |
|---|---|---|---|
| `flutter/lib/main.dart` | `runConnectionManagerScreen()` | ~285 | קורא `hide_cm` |
| `flutter/lib/models/server_model.dart` | `timerCallback()` | ~175 | `if (!hideCm) showCmWindow()` — upstream |
| `flutter/lib/models/server_model.dart` | `addConnection()` | ~525 | `else if (!hideCm)` — upstream |
| `flutter/lib/models/server_model.dart` | `_addTab()` | ~589, ~594 | `if (!hideCm)` — upstream |
| `flutter/lib/models/server_model.dart` | `updateVoiceCallState()` | ~769 | **נוסף** `if (!hideCm)` |
| `flutter/lib/models/chat_model.dart` | `toggleCMSidePage()` | ~330, ~346 | **נוסף** `if (!hideCm)` |
| `flutter/lib/models/chat_model.dart` | `receive()` | ~392 | **נוסף** `&& !hideCm` |
| `flutter/lib/models/chat_model.dart` | `receive()` | ~435, ~456 | **נוסף** `if (!hideCm)` |
| `flutter/lib/common.dart` | `handleUriLink()` | ~2287 | **נוסף** `if (!hideCm)` |
| `flutter/lib/models/model.dart` | `onUrlSchemeReceived()` | ~762 | **נוסף** `if (!hideCm)` |

## מה לא מציג כלום (נבדק ואומת)

- **התראות Windows (toast)** — קיימות רק עבור `--update` ו-`--silent-install` (`src/core_main.rs:277`, `:309`). אין toast על חיבור נכנס.
- **צליל** — אין `Beep` / `MessageBeep` ב-`src/`.
- **`msgbox()`** (`src/flutter.rs:995`) — צד לקוח בלבד, לא בצד הנשלט.
- **`ForceChildRefresh()`** (`flutter/windows/runner/flutter_window.cpp`) — קורא `ShowWindow(child, SW_SHOWNA)` על **תת-החלון** של Flutter, לא על החלון העליון. לא חושף את ה-CM.
- **`ControlledSessionCount`** (`src/ipc.rs:437`, `:1241`; `src/tray.rs:252`, `:281-292`) — מזין רק את ה-tooltip של אייקון המגש. לא רלוונטי כשהאייקון מוסתר.
- **`WindowInjection.dll`** — משמש רק ל-privacy mode, לא לחיבור רגיל.

## מוטקסים ומניעת עותקים

`try_lock_tray_single_instance()` (`src/platform/windows.rs:3352`) מונע שני תהליכי tray. `check_process("--tray", ..)` בודק שהתהליך חי — ולכן חשוב שה-tray **לא ייצא** כשהוא מוסתר, אחרת נוצרים עותקים חוזרים. זה הבאג שתוקן ב-`src/tray.rs`.
