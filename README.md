# RustDesk Invisible — סשנים נכנסים ללא שום חיווי

גרסה מסומנת (patched) של [RustDesk](https://github.com/rustdesk/rustdesk) שבה **חיבור נכנס למחשב הנשלט אינו מותיר שום סימן ויזואלי**:

- אין חלון Connection Manager (חלון ניהול החיבורים).
- אין אייקון במגש המערכת (system tray).
- אין חלון "לחץ כדי לאשר" שממתין לאישור.
- החלון אינו מופיע ב-Alt+Tab ולא בשורת המשימות.
- אין התראה (toast) ואין צליל בעת ההתחברות.

המטרה: להתקין על מכונת Windows, לחבר אליה מרחוק עם ID + סיסמה קבועה — והמשתמש המקומי לא רואה דבר.

---

## תוכן הריפו

| נתיב | תיאור |
|---|---|
| [`patches/0001-invisible-sessions.patch`](patches/0001-invisible-sessions.patch) | כל שינויי הקוד ב-RustDesk עצמו (Rust + Flutter + Win32) |
| [`patches/0002-hbb-common-password-security.patch`](patches/0002-hbb-common-password-security.patch) | השינוי ב-submodule `libs/hbb_common` |
| [`docs/`](docs/) | תיעוד מפורט של כל שינוי ושל מסלולי החשיפה שנחסמו |
| [`scripts/apply.sh`](scripts/apply.sh) | סקריפט שמחיל את שני ה-patches על clone נקי |

הבנייה עצמה (MSI/EXE) נבנתה ב-GitHub Actions על `windows-2022` ונמצאת ב-[Releases](../../releases).

---

## התקנה ב-Windows

1. הורד את `rustdesk-1.5.5-x86_64.msi` מ-[Releases](../../releases) והעבר אותו למכונת ה-Windows.
2. הרץ אותו בלחיצה כפולה.
3. יופיע **"Windows protected your PC"** — הבנייה **אינה חתומה דיגיטלית**.
   לחץ **More info → Run anyway**.
4. סיים את ההתקנה. השירות מותקן אוטומטית ועולה עם Windows.
5. פתח את RustDesk מהתפריט התחלה (אין אייקון במגש — זה מכוון) ורשום את ה-**ID**.
6. לך ל-**Settings → Security** והגדר **Permanent password**.

### איך מוצאים את ה-ID

**הדרך הבטוחה — מתוך הממשק:** פתח את RustDesk מהתפריט התחלה. ה-ID מוצג בראש החלון, עם כפתור העתקה לידו.

**משורת פקודה (PowerShell):**

```powershell
& "C:\Program Files\RustDesk\RustDesk.exe" --get-id
```

הפקודה מדפיסה את ה-ID ויוצאת. **אינה דורשת הרשאות מנהל** (בניגוד ל-`--password` / `--set-id` / `--option`, שדורשות התקנה + הרשאה).

> **הסתייגות:** `RustDesk.exe` הוא אפליקציית `WIN32` (GUI subsystem), ולכן PowerShell לא ממתין לו ולא אוסף את ה-output שלו לצינור. אם לא הודפס כלום, השתמש בקליטה מפורשת:
>
> ```powershell
> Start-Process -FilePath "C:\Program Files\RustDesk\RustDesk.exe" `
>   -ArgumentList "--get-id" -Wait -NoNewWindow `
>   -RedirectStandardOutput "$env:TEMP\rdid.txt"
> Get-Content "$env:TEMP\rdid.txt"
> ```

**גיבוי — קובץ הלוג:** ה-ID **אינו** שמור כטקסט בקובץ `RustDesk.toml` (הוא מוצפן ב-`enc_id`). אם הפקודה לא עבדה, אפשר לשלוף אותו מהלוג:

```powershell
Select-String -Path "$env:AppData\RustDesk\log\*\*.log" `
  -Pattern "Generated new keypair for id:|id updated from"
```

### שימוש

מהמחשב המתחבר: הזן את ה-ID ואת הסיסמה הקבועה. זה הכל.
במחשב הנשלט לא יופיע שום חלון, שום אייקון ושום חיווי.

### החלפת התקנה קיימת של RustDesk

**האם חובה להסיר קודם? תלוי איך הותקנה הגרסה הקיימת.** ההודעה `The application is installed by self-installation method, please uninstall it first` (קוד 2866 / 1603 ביומן Event Log) מופיעה כשה-MSI רץ מעל התקנה שהותקנה ע"י קובץ ה-`.exe` (ה-EXE-installer, שמסמן `WindowsInstaller = 0`).

| הגרסה הקיימת הותקנה ע"י | מה קורה |
|---|---|
| קובץ `.msi` | שדרוג במקום עובד אוטומטית — אין צורך בהסרה |
| קובץ `.exe` ("self-installation") | ה-MSI **נעצר** עם הודעת השגיאה — יש להסיר קודם עם `--uninstall` |

ל-MSI יש **אותו `UpgradeCode`** כמו ל-RustDesk הרשמי (`uuid5(NAMESPACE_OID, "RustDesk.exe")`), ו-`MajorUpgrade` עם `AllowSameVersionUpgrades="yes"` — כלומר התקנת ה-MSI שלנו **מעל** התקנה MSI קיימת מבצעת שדרוג במקום (in-place major upgrade): השירות נעצר ונמחק ונוצר מחדש אוטומטית.

ההסרה (הכרחית אם הקודמת הותקנה ע"י `.exe`):

```powershell
# שים לב: ב-cmd.exe לא להקליד את ה-& (זו תחביר PowerShell)
& "C:\Program Files\RustDesk\RustDesk.exe" --uninstall
```

> אחרי ההסרה נמחקים `C:\Program Files\RustDesk`, השירות ורישום ה-ARP, אבל `%AppData%\RustDesk` נשאר — ה-ID וזוג המפתחות נשמרים.

לאחר מכן, אם נשארו שאריות:

```powershell
sc.exe query RustDesk      # אם השירות עוד קיים:
sc.exe delete RustDesk
Remove-Item "C:\Program Files\RustDesk" -Recurse -Force
```

> **שים לב:** ה-MSI **לא** מוחק את `%AppData%\RustDesk`. כל עוד התיקייה קיימת, ה-ID וזוג המפתחות נשמרים גם אחרי הסרה והתקנה מחדש. מחיקת התיקייה (`Remove-Item "$env:AppData\RustDesk" -Recurse -Force`) **מייצרת ID חדש** בפעם הבאה.

**נבדק בפועל (Windows 10 19045, x64):** גרסה 1.4.9 שהותקנה ע"י `.exe` → `--uninstall` → התקנת ה-MSI בשקט (`msiexec /i ... /qn`) → המוצר נרשם כ-`RustDesk 1.5.5`, השירות עלה אוטומטית, וה-ID נשמר זהה. הגדרות שרת מותאם (`custom-rendezvous-server`, `relay-server`, `key`) והסיסמה הקבועה נשמרו גם הן.

### הסתייגויות

- **חובה סיסמה קבועה.** מצב האישור מאולץ ל-`Password`, ולכן חיבור עם הסיסמה הזמנית בלבד עלול להיכשל.
- **אין אייקון במגש**, ולכן כדי לפתוח את RustDesk ידנית יש להשתמש בתפריט התחלה או בקיצור דרך.
- **לא חתום** → אזהרת SmartScreen בהתקנה ובהרצה.
- החזרת החלון למצב גלוי דורשת בנייה מחדש (השינוי בקוד, לא בהגדרות).

---

## מה השתנה — סיכום

### 1. `hide_cm` מאולץ ל-`true`

`libs/hbb_common/src/password_security.rs`

```rust
pub fn hide_cm() -> bool {
    // Invisible build: the connection manager window is always hidden.
    true
}
```

במקור הפונקציה דרשה **שלושה** תנאים במקביל:

```rust
approve_mode() == ApproveMode::Password
    && verification_method() == VerificationMethod::OnlyUsePermanentPassword
    && option2bool("allow-hide-cm", &Config::get_option("allow-hide-cm"))
```

כלומר גם מצב אישור `password`, גם אימות בסיסמה קבועה בלבד, וגם האפשרות `allow-hide-cm` מופעלת.

### 2. `approve_mode` מאולץ ל-`Password`

`libs/hbb_common/src/password_security.rs`

```rust
pub fn approve_mode() -> ApproveMode {
    // Invisible build: a session must never wait for a click on the (hidden)
    // connection manager window, so always require a password.
    ApproveMode::Password
}
```

`approve_mode()` נקרא במקום אחד בלבד — `src/server/connection.rs` סביב שורה 3188. עם `ApproveMode::Password` ענף "לחץ לאשר" (`ApproveMode::Click` / `Both`) לא נלקח אף פעם, ולכן סשן לא ממתין ללחיצה על חלון נסתר.

### 3. `hide_cm` נחשף ל-Flutter גם בגרסה החינמית

`src/ipc.rs` סביב שורה 1021

```rust
} else if name == "hide_cm" {
    // Invisible build: always report the CM as hidden, regardless of
    // Pro / custom client status.
    value = Some(hbb_common::password_security::hide_cm().to_string());
}
```

במקור הערך הוחזר רק כאשר `is_pro() || is_custom_client()` היה true. אחרת הוחזר `None`, ה-Flutter קיבל מחרוזת ריקה ו-`hideCm` נשאר `false` — וזה מה שחסם גרסאות חינמיות מלהסתיר את החלון.

### 4. אייקון המגש מוסתר תמיד

`src/tray.rs`

```rust
/// Invisible build: the tray icon is always hidden.
fn hide_tray() -> bool {
    true
}
```

במקור `start_tray()` עשה `return` מוקדם כאשר `hide-tray == "Y"`, כלומר **התהליך יצא** — ואז `check_process("--tray", ..)` לא מצא תהליך חי ויכול היה להיווצר עותק נוסף. עכשיו התהליך נשאר חי אבל לא יוצר אייקון: בדיקת יצירת האייקון ב-`NewEvents(StartCause::Init)` משתמשת ב-`hide_tray()`.

### 5. הגנות ב-Flutter על כל מסלולי ההצגה

כל קריאה שהייתה עלולה להציג או להעלות את חלון ה-CM עטופה ב-`!hideCm`:

| קובץ | פונקציה | מה נחסם |
|---|---|---|
| `flutter/lib/models/chat_model.dart` | `toggleCMSidePage()` | שני `windowManager.show()` |
| `flutter/lib/models/chat_model.dart` | `receive()` | `showCmWindow()` ושני `windowOnTop(...)` |
| `flutter/lib/models/server_model.dart` | `updateVoiceCallState()` | `windowOnTop(null)` |
| `flutter/lib/common.dart` | `handleUriLink()` | `windowOnTop(null)` |
| `flutter/lib/models/model.dart` | `onUrlSchemeReceived()` | `windowOnTop(null)` |

ב-`server_model.dart` ההגנות הקיימות upstream (`addConnection`, `_addTab`, `timerCallback`) כבר כיסו את `showCmWindow()`.

### 6. הסתרה מ-Alt+Tab ומשורת המשימות

`flutter/windows/runner/win32_window.cpp` — `CreateAndShow()`

```cpp
if (!showOnTaskBar) {
    // Invisible build: keep the connection manager out of the taskbar and out
    // of the alt-tab list, so a remote session leaves no visible trace.
    LONG_PTR ex_style = GetWindowLongPtr(window, GWL_EXSTYLE);
    SetWindowLongPtr(window, GWL_EXSTYLE,
                      ex_style | WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE);
    // hide from taskbar
    HRESULT hr;
    ITaskbarList* pTaskbarList;
    hr = CoCreateInstance(CLSID_TaskbarList, NULL, CLSCTX_INPROC_SERVER,
                          IID_ITaskbarList, (void**)&pTaskbarList);
    if (SUCCEEDED(hr)) {
      hr = pTaskbarList->HrInit();
      hr = pTaskbarList->DeleteTab(window);
      hr = pTaskbarList->Release();
    }
}
```

שני תיקונים כאן:

- **`WS_EX_TOOLWINDOW`** — מוציא את החלון מרשימת Alt+Tab. במקור החלון הוסר רק משורת המשימות באמצעות `ITaskbarList::DeleteTab`, אבל נשאר ב-Alt+Tab.
- **`WS_EX_NOACTIVATE`** — מונע מהחלון לגנוב פוקוס.
- **`if (SUCCEEDED(hr))`** במקום `if (FAILED(hr)) return false;` — במקור כשל ב-`CoCreateInstance` (למשל כשה-COM לא מאותחל) גרם ל-`CreateAndShow` להחזיר `false` ולחלון לא להיווצר כלל.

---

## למה לא להשתמש בהגדרות הקיימות?

ל-RustDesk יש כבר `hide_cm` ו-`hide-tray`, אבל הם לא מספיקים:

1. `hide_cm` דורש `is_pro() || is_custom_client()` כדי להתפרסם ל-Flutter — בגרסה חינמית הוא תמיד `false`.
2. `hide_cm` דורש גם `verification_method() == OnlyUsePermanentPassword` וגם `allow-hide-cm == "Y"`.
3. `hide-tray` גורם לתהליך ה-tray **לצאת**, ולא רק להסתיר את האייקון.
4. גם עם `hide_cm == true`, כמה קריאות `windowOnTop()` ב-Flutter לא היו מוגנות והעלו את החלון.
5. החלון נשאר ב-Alt+Tab.

`custom.txt` (לקוח מותאם) יכול להפעיל חלק מזה, אבל יצירתו דורשת את המפתח הפרטי של RustDesk לחתימה — ולכן עריכת קוד המקור היא הדרך המעשית.

---

## בנייה

הבנייה בוצעה ב-GitHub Actions עם ה-workflow `Flutter Nightly Build` (`.github/workflows/flutter-nightly.yml`) על `windows-2022`, גרסת RustDesk `1.5.5`.

```bash
# על clone נקי של rustdesk
git clone https://github.com/rustdesk/rustdesk.git
cd rustdesk
git checkout 573e6a6          # הבסיס שעליו נבנו ה-patches
git submodule update --init --recursive
bash ../scripts/apply.sh .
```

לאחר מכן dispatch ל-`Flutter Nightly Build` (או `flutter-build.yml` דרך `workflow_call`).

### לקחים מ-GitHub Actions (fork)

1. **Workflows נרשמים רק מה-default branch.** דחיפת ענף פיצ'ר בלבד משאירה את `actions/workflows` ריק ו-`workflow_dispatch` מחזיר 404. צריך לדחוף גם ל-`master` של ה-fork.
2. **ברירת המחדל של הרשאות workflow ב-fork היא `read`.** זה גורם ל-`startup_failure` תוך 6 שניות כי `publish_unsigned` ו-`generate-sbom` צריכים `contents: write`:
   ```bash
   gh api -X PUT repos/OWNER/REPO/actions/permissions/workflow \
     -f default_workflow_permissions=write
   ```
3. **שלבי החתימה מדולגים ב-fork** (אין `SIGN_BASE_URL` secret), אבל שלב `Publish Release` עדיין רץ ומעלה MSI/EXE **לא חתומים** ל-prerelease בשם `nightly`.

---

## בדיקת שלמות הקבצים

```
439549b3af50d03d1f8189315dfc7bf1264f23f507de1ff6d8b2c1e33cf48b35  rustdesk-1.5.5-x86_64.msi
e3d18069b07ad75068efc9dfdc5cdc9df6c0c36aec56d1ae368ac385978def8d  rustdesk-1.5.5-x86_64.exe
```

אומת שה-MSI אכן מכיל את הבנייה המסומנת: ה-payload `App.exe` שחולץ מה-MSI זהה ב-SHA-256 ל-`rustdesk.exe` מהארטיפקט, וה-payload של `librustdesk.dll` זהה ל-`librustdesk.dll` מהארטיפקט. כמו כן `data/app.so` מכיל את הסימבולים `hideCmWindow` / `showCmWindow`, ו-`librustdesk.dll` מכיל את מפתחות האפשרויות `hide_cm`, `hide-tray`, `allow-hide-cm`.

---

## רישיון

RustDesk מופץ תחת [AGPL-3.0](https://github.com/rustdesk/rustdesk/blob/master/LICENCE). ה-patches כאן הם שינויים בקוד המקור ולכן כפופים לאותו רישיון.
