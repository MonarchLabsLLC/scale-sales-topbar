<p align="center"><img src="docs/icon.png" width="56" alt="Scale Sales icon"></p>

<h1 align="center">Scale Sales</h1>

<p align="center">Your <a href="https://scale.gg">Scale.gg</a> sales, one click away in the Mac menu bar or the Windows system tray.</p>

Scale Sales puts the **Sales Overview** from the Scale.gg dashboard in a small pop-up. Click the icon and you see the same thing the dashboard shows:

- **Sales Overview**: Today, Yesterday, Last 7, 14 and 30 days, with the totals and the hourly or daily bar chart.
- **Recent Transactions** for the past 30 days, colored by sale, rebill, refund and plan change.
- **Forecast**: scheduled and expected GrooveSell recurring revenue for the next 7, 30 or 90 days.
- The same source picker: **Groove.cm — GrooveSell**, **ScalePay — Affiliate Marketplace**, or **Combined** (both added together).

Sign in once with your Scale.gg account. You stay signed in for 30 days, even when you restart your computer or update the app.

| Mac menu bar | Windows system tray |
| --- | --- |
| <img src="docs/mac-groove.png" width="420" alt="Mac pop-up with GrooveSell sales"> | <img src="docs/windows-groove.png" width="420" alt="Windows pop-up with GrooveSell sales"> |

<sub>Screenshots use made-up sample data.</sub>

## Download

Get the latest build from [Releases](../../releases):

| System | File |
| --- | --- |
| macOS 14 Sonoma or later (Apple Silicon) | `Scale-Sales-mac.zip` |
| Windows 10 or 11 (installer) | `Scale-Sales-Setup-<version>-x64.exe` |
| Windows 10 or 11 (no install) | `Scale-Sales-Portable-<version>-x64.exe` |

**Mac:** unzip, drag **Scale Sales** to Applications, and open it. The builds are not notarized yet, so the first time macOS may refuse to open it: right-click the app, choose **Open**, then **Open** again.

**Windows:** run the installer. Windows SmartScreen may say "Windows protected your PC" because the build is not code-signed yet: click **More info**, then **Run anyway**. Look for the icon in the system tray at the bottom right, next to the clock. If you do not see it, click the **^** arrow to show hidden icons, and drag the Scale Sales icon onto the taskbar to keep it visible.

## Using it

1. Open Scale Sales. The pop-up asks you to sign in.
2. Click **Sign in to Scale.gg** and sign in on the normal Scale.gg sign-in page (email and password, or Google). If you use two-factor authentication, you enter the code here, once.
3. Click the icon any time to see your sales. Click outside the pop-up to close it.

**Preferences**

- **Show sales from:** GrooveSell, ScalePay, or Both (Combined). The pop-up's drop-down changes the same setting.
- **Show today's revenue:** next to the menu bar icon on Mac, or when you point at the tray icon on Windows.
- **Refresh sales every** 1, 5, 15 or 30 minutes, or only when you open the pop-up.
- **Open Scale Sales when I log in.**
- **Sign out.**

On Mac, open Preferences from the gear button in the pop-up. On Windows, use the gear button in the pop-up or right-click the tray icon.

## How it works

Scale Sales opens the normal Scale.gg sign-in page in its own window. After you sign in, the dashboard gives this computer a pass that lasts 30 days. The app then reads the same reports the dashboard reads:

| Report | Endpoint |
| --- | --- |
| GrooveSell sales and transactions | `GET /api/stats/groove` |
| ScalePay sales and transactions | `GET /api/stats/scalegg?timeZone=<your time zone>` |
| GrooveSell forecast | `GET /api/stats/groove/projections` |

Combined totals are added up in the app with the same rules the dashboard uses.

**Staying signed in.** The pass lasts 30 days from the day you sign in. It does not depend on Chrome or any other browser. A lost connection, sleep, a restart or an app update does not sign you out. The pass ends early if you choose **Sign Out**, if your password or sign-in email changes, or if Scale.gg ends your sessions because your access changes.

**Privacy and security**

- Your password is typed into the real Scale.gg sign-in page. The app does not read or store it.
- The pass can only read your sales reports. It cannot open billing, settings or admin pages.
- The pass is stored only on your computer: in a file only your Mac user can read, or encrypted for your Windows user. It is sent only to the Scale.gg dashboard. The app deletes the website cookies after sign-in.
- **Sign Out** ends the pass on Scale.gg and deletes it from your computer.
- No analytics, no tracking, no other servers.

## Build it yourself

### Mac (Swift, SwiftUI)

Needs macOS 14 or later and the Xcode Command Line Tools (`xcode-select --install`). Full Xcode is not required.

```bash
./scripts/build-mac-app.sh            # → dist/Scale Sales.app and dist/Scale-Sales-mac.zip
open "dist/Scale Sales.app"
```

Developer commands:

```bash
swift build --build-system native
.build/debug/ScaleSalesTopbar --self-test                      # core checks, no XCTest needed
.build/debug/ScaleSalesTopbar --snapshot out.png --source combined   # render the pop-up with sample data
.build/debug/ScaleSalesTopbar --preview-window                 # also show the pop-up as a normal window
```

Set `SCALE_BASE_URL=http://localhost:3000` to point the app at a local copy of the dashboard.

Source map (`Sources/ScaleSalesTopbar`):

| File | What it does |
| --- | --- |
| `ScaleSalesApp.swift` | Menu bar app, scenes and command-line helpers |
| `Auth.swift` | Sign-in window, silent renewal, sign-out |
| `SalesStore.swift` | Loads the reports and keeps them fresh |
| `CombinedStats.swift` | Combined ScalePay + Groove.cm totals |
| `PopoverView.swift`, `WidgetViews.swift`, `ForecastView.swift` | The pop-up |
| `PreferencesView.swift` | Preferences window |
| `MenuBarIcon.swift` | The one-color Scale.gg mark for the menu bar |

### Windows (Electron)

Needs Node.js 20 or later. It runs on Mac and Linux too, which is handy for development.

```bash
cd windows
npm install
npm test                 # unit tests
npm start                # run the tray app
npm run snapshot         # render the pop-up with sample data into windows/snapshots/
npm run dist:win         # build the installer and portable .exe into windows/dist/
```

### Releases

Push a tag like `v1.0.1`. The [release workflow](.github/workflows/release.yml) builds the Mac app on macOS and the Windows installer on Windows, and attaches them to a GitHub release.

To sign the builds, add these repository secrets: `MAC_SIGN_IDENTITY` (a Developer ID Application certificate in the runner keychain) and `CSC_LINK` / `CSC_KEY_PASSWORD` (a Windows code-signing certificate for electron-builder).

## The icon

The color Scale.gg mark is four rounded squares, turned slightly. The menu bar and tray need one color, so the three light squares are solid and the dark square is an outline. macOS colors it to match a light or dark menu bar; on Windows the app picks a black or white icon to match the taskbar.

## License

[MIT](LICENSE)
