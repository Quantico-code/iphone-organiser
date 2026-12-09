# iPhone Organiser

A native SwiftUI organiser for your own iPhone: one Today screen, one Inbox for
every connector, Offline Focus rules, real Microsoft 365 and GitHub sign-in, and
a chat sheet that answers questions about your own data from a model on your Mac.

- SwiftUI, iOS 17 or later, iPhone first, iPad layout with a readable column.
- SwiftData for tasks, projects and inbox items. Keychain for tokens.
- Dark first, with a light option. Full Dynamic Type and VoiceOver labels.

```
iPhoneOrganiser/                 the Xcode project
iPhoneOrganiserTests/            unit tests (XCTest)
bridge/freebuff_bridge.py        small local bridge your Mac runs
scripts/make-ipa.sh              build an unsigned .ipa on a Mac with Xcode
.github/workflows/build-ipa.yml  the cloud build that makes the .ipa
```

---

## Build and the unsigned .ipa

The app is built on GitHub's macOS runners. Every push to `main` runs
`.github/workflows/build-ipa.yml`, which archives with signing switched off and
uploads `iphone-organiser-ipa` as a workflow artifact containing
`iPhoneOrganiser.ipa`.

The `.ipa` is **unsigned**. Sideloadly signs it with your own Apple ID when you
install it. Nothing in the repo sets a team, an entitlement or a certificate.

The last good cloud build is run 48410796084 (`macos-15`, Xcode 16.4):
https://github.com/Quantico-code/iphone-organiser/actions/runs/48410796084
Download `iphone-organiser-ipa` from the Artifacts box at the bottom of that
page and unzip it to get `iPhoneOrganiser.ipa`.

The Microsoft and GitHub client IDs in `iPhoneOrganiser/Config/AppConfig.swift`
are placeholders. The app runs on sample data until you add real ones.

---

## 1. What the app does

| Screen | What it is |
| --- | --- |
| **Today** | One scrolling screen: the Freebuff focus card, next deadlines, overdue work, today's events, and the unread items worth reading. |
| **Inbox** | Everything from every connector in one list. Swipe right to file as a task, swipe left to snooze or archive. Long press for more. |
| **Tasks** | Add, edit, complete, due dates, priorities, projects, tags and time estimates. Inline quick add at the top, and a floating **+** on every main screen. |
| **Focus** | The deeper view: the plan, the reason, the top three, and what the rules looked at. Works fully offline. |
| **Settings** | Appearance, Connectors, Freebuff bridge, assistant model, quick-add links, about. |
| **Ask** | A chat sheet. Answers "what is due this week", "summarise my unread mail" and so on. Uses Ollama on your Mac when it can reach it, and says clearly when it cannot. |

The tab bar is custom (five tabs), with haptics on tab changes, task completion,
filing and errors.

### Focus: the rules

`Services/FocusEngine.swift` is pure logic with no database and no network:

1. Every open task is scored: overdue 100+ (plus 5 per extra day), due today 78,
   tomorrow 58, this week 24–44, later 14, undated 10; plus priority (high +22,
   medium +11, low +3), a small-job bonus near a deadline, a "due within the
   hour" bonus, and a small nudge for anything Freebuff pushed.
2. The best task becomes the card. If there is a calendar gap of 20 minutes or
   more, the reason names it ("45 min free before Revision with Sam").
3. With nothing due today, an unread pile of five or more becomes a triage card.
4. With nothing at all, the card says so and suggests connecting something.

If a model is reachable, the app asks it for a better one-line "why" and marks
the card "Refined by your model". The decision itself never depends on the model.

---

## 2. Build it

You need a Mac with **Xcode 15 or later** (iOS 17 SDK) and **macOS 13.5+**.

```bash
open iPhoneOrganiser/iPhoneOrganiser.xcodeproj
```

In Xcode:

1. Pick the **iPhoneOrganiser** scheme.
2. Choose an iPhone simulator (or your iPhone).
3. Press **Run** (⌘R).

To run on your own iPhone from Xcode, select the app target → Signing &
Capabilities → Team → your Apple ID. The bundle identifier is
`com.lucasowen.iphoneorganiser`; change it in the target settings *and* in
`Config/AppConfig.swift` if you ever rename it.

Command line build and tests:

```bash
xcodebuild -project iPhoneOrganiser/iPhoneOrganiser.xcodeproj \
           -scheme iPhoneOrganiser \
           -destination 'platform=iOS Simulator,name=iPhone 15' \
           build test
```

Unit tests cover the focus rules, the URL/clipboard parser, inbox filing and
snoozing, and the bridge wire format.

---

## 3. Make the unsigned `.ipa`

```bash
./scripts/make-ipa.sh              # tests, archive, package
./scripts/make-ipa.sh --no-tests   # skip the tests
```

The script archives with signing switched off and zips `Payload/`:

```
build/iPhoneOrganiser.ipa
```

It also prints the SHA-256. If the script says Xcode is missing, run
`sudo xcode-select -s /Applications/Xcode.app/Contents/Developer` after
installing Xcode.

---

## 4. Install with Sideloadly

1. Install Sideloadly on the Mac: <https://sideloadly.io>.
2. Plug the iPhone in with a cable. Unlock it and tap **Trust**.
3. Open Sideloadly. Your iPhone should appear in the **iDevice** box.
4. Drag `build/iPhoneOrganiser.ipa` into Sideloadly, or click the IPA icon and
   pick it.
5. In **Apple ID**, type the Apple ID you use for the App Store.
6. Click **Start**. Enter the Apple ID password (and the two-factor code when
   asked) in the pop-up.
7. On the iPhone, open **Settings → General → VPN & Device Management**, tap
   your Apple ID under Developer App, then **Trust**.
8. Open **Organiser** on the Home Screen.

Notes:

- A free Apple ID signs apps for **7 days**. After that, open Sideloadly and
  press **Start** again to re-sign. A paid developer account lasts a year.
- Free accounts can have three sideloaded apps at a time.
- The app keeps working between re-signs if you do not delete it; only the
  signature expires.
- Sideloadly can also install over Wi-Fi (Sideloadly → Advanced Options).

---

## 5. App registrations you must create

Both are optional: without them the app runs on sample data. With them, the app
reads your real mail, calendar, chats and GitHub work.

### 5.1 Microsoft 365 (Outlook, Calendar, Teams)

1. Go to <https://portal.azure.com> → **Microsoft Entra ID** →
   **App registrations** → **New registration**.
2. Name: `iPhone Organiser`. Supported account types:
   *Accounts in any organizational directory and personal Microsoft accounts*.
3. **Redirect URI**: platform **Public client/native (mobile & desktop)**, value

   ```
   msauth.com.lucasowen.iphoneorganiser://auth
   ```

   The scheme is your bundle identifier with `msauth.` in front. If you change
   the bundle identifier, change this value too.
4. Open **Authentication** → under *Advanced settings* set
   **Allow public client flows** to **Yes**. Save.
5. Open **API permissions** → **Add a permission** → **Microsoft Graph** →
   **Delegated permissions**. Add:

   | Permission | Why |
   | --- | --- |
   | `User.Read` | Show which account is connected. |
   | `Mail.Read` | Read your Outlook mail list and previews. |
   | `Calendars.Read` | Read today's and tomorrow's events. |
   | `Chat.Read` | Read your Teams chat list and last messages. |

   Then **Grant admin consent** if your school tenant requires it. School
   accounts often need an IT admin to approve `Chat.Read`; without it the app
   skips Teams and still reads mail and calendar.
6. Copy the **Application (client) ID** from the Overview page.
7. Paste it in `iPhoneOrganiser/Config/AppConfig.swift`:

   ```swift
   static let clientID = "00000000-0000-0000-0000-000000000000"
   ```

   Leave `tenant = "common"` for school + personal accounts, or put your school
   tenant ID to lock it to one organisation.

OAuth: the app uses **MSAL** when the package is in the project, and otherwise
the same **OAuth 2.0 authorisation-code flow with PKCE** through
`ASWebAuthenticationSession`. Both use the redirect URI above.

**To add MSAL (recommended):** in Xcode, **File → Add Package Dependencies…**,
paste `https://github.com/AzureAD/microsoft-authentication-library-for-objc`,
choose *Up to Next Major* from `1.2.0`, and add the **MSAL** product to the
iPhoneOrganiser target. The code switches over automatically (`#if canImport(MSAL)`).

### 5.2 GitHub

1. Go to <https://github.com/settings/developers> → **OAuth Apps** → **New OAuth App**.
2. Application name: `iPhone Organiser`.
3. Homepage URL: anything, e.g. `https://github.com/`.
4. **Authorization callback URL**: `https://github.com/` (not used by the device
   flow, but the form needs a value).
5. Tick **Enable Device Flow**. Create the app.
6. Copy the **Client ID** (no client secret is needed).
7. Paste it in `Config/AppConfig.swift`:

   ```swift
   static let clientID = "Iv1.0123456789abcdef"
   ```

How sign-in works: the app asks GitHub for a device code, shows a short code
like `AB12-CD34`, and you type it at `github.com/login/device`. The app polls
until GitHub approves, then stores the token in the Keychain.

---

## 6. Freebuff orchestration

Freebuff can get things into the app four ways. All of them work offline.

### 6.1 Quick Add by URL scheme

```
iphoneorganiser://add?title=Essay%20plan&due=tomorrow&project=School&tags=essay,urgent&priority=high
```

| Key | Values | Notes |
| --- | --- | --- |
| `title` | text | Required. |
| `due` | `today`, `tomorrow`, `mon`…`sun`, `2026-12-14`, `14/12`, `17:30`, ISO 8601 | Any of these. `tomorrow 17:30` also works. |
| `notes` / `body` | text | Optional. |
| `project` | project name | Created if it does not exist. |
| `tags` | comma or space separated | Optional. |
| `priority` | `high`, `medium`, `low` | Optional. |
| `source` | text | Shown as the task's source. |
| `url` | link | Optional. |

The task is added immediately, with a toast, and a haptic. Test it from the Mac:

```bash
xcrun simctl openurl booted "iphoneorganiser://add?title=Essay%20plan&due=tomorrow"
```

Other links: `iphoneorganiser://inbox`, `iphoneorganiser://tasks`,
`iphoneorganiser://focus`, `iphoneorganiser://ask`.

### 6.2 Clipboard intake

Copy any text on the iPhone, open **Inbox**, tap the clipboard button. The app
reads the text, pulls out `#project`, `@tags`, `!!` priority and `by tomorrow`,
then opens Quick Add with the fields filled in. Nothing is read from the
clipboard until you tap that button.

### 6.3 Share sheet

iOS only shares into an app through an extension. Version 1 uses the URL scheme
instead: make a Shortcut with **Receive Text from Share Sheet** → **Open URLs**
→ `iphoneorganiser://add?title=` + *Shortcut Input*. Then "Share → Organiser
Quick Add" works from any app. A real share extension is on the to-do list in
section 9.

### 6.4 Local bridge (push and pull)

Run the bridge on your Mac:

```bash
python3 bridge/freebuff_bridge.py
```

It serves on port 7317. In the app: **Settings → Freebuff**, enter
`http://<your-mac>.local:7317` and tap **Save and check**. The status dot shows
whether the bridge is reachable, and **Pull now** (or the button in the Inbox)
brings items in.

Endpoints:

```
GET    /health   -> {"status": "ok", "name": "freebuff-bridge", "queued": 2}
GET    /items    -> {"items": [ ... ]}
POST   /items    -> add one item or {"items": [ ... ]}
DELETE /items    -> clear the queue
```

Push an item:

```bash
curl -X POST http://127.0.0.1:7317/items \
  -H 'Content-Type: application/json' \
  -d '{"title":"Two deadlines clash on Thursday",
       "body":"Move the UCAS draft by a day.",
       "kind":"signal",
       "due":"2026-12-10T17:00:00Z"}'
```

`kind` is one of `email`, `chat`, `meeting`, `issue`, `pullRequest`,
`notification`, `reminder`, `note`, `article`, `assignment`, `signal`. Duplicate
titles from Freebuff are skipped. The queue lives in `bridge/queue.json`.

The bridge is plain HTTP on your own network. `Info.plist` allows local
networking only (`NSAllowsLocalNetworking`), and iOS asks for local network
permission the first time the app talks to your Mac.

### 6.5 Asking the model

```bash
ollama serve                 # on the Mac
ollama pull llama3.2         # once
```

In **Settings → Assistant model** (or in the Ask sheet's status panel) set the
host to `http://<your-mac>.local:11434` and the model name. Tap **Test**.

When the host answers, Ask sends your question plus a short briefing of your own
tasks, events and unread items to that host only, and returns the answer. When it
does not answer, the sheet says why, then answers from offline rules (for
example a list of what is due this week).

---

## 7. Connectors

| Connector | What it reads | Sign-in |
| --- | --- | --- |
| **Microsoft 365** | 20 newest Outlook messages, today's + tomorrow's Calendar events, 15 newest Teams chats with the last message | OAuth (MSAL or PKCE) |
| **GitHub** | Assigned issues, PRs to review, unread notifications | OAuth device flow |
| **Apple Reminders** | Incomplete reminders, and today's iPhone calendar events for Focus | iOS permission |
| **Notion** | Pages and rows shared with an integration | Integration token in the Keychain |
| **RSS** | Titles, links and summaries from feeds you add | None |
| **School assignments** | Assignment titles, courses and due dates from a school feed | None |

Every connector has a detail screen with **Connect**, **Disconnect** and a
"What data we read" / "What we do not read" panel. Until you connect, each shows
realistic sample rows, marked `sample`, so every screen works on day one. When a
connector connects, its sample rows are removed and real ones take their place.

### School assignments feed

Point the connector at a URL that returns JSON. Either a list:

```json
[
  { "title": "Biology write-up", "due": "2026-12-14T09:00:00Z",
    "course": "Year 13 Biology", "url": "https://school.example/task/12" },
  { "title": "Maths past paper 4", "due": "2026-12-10T17:00:00Z",
    "course": "Year 13 Maths" }
]
```

or an object with an `assignments` or `items` array. `name`/`subject`/`deadline`
are accepted as aliases. Ask your school's IT team to publish this, or keep a
JSON file on your own web space.

### RSS feeds

Add one URL per line in the connector, e.g.
`https://swiftbysundell.com/rss.xml`. RSS 2.0 and Atom both work.

---

## 8. Project layout

```
iPhoneOrganiser/
  App/            app entry, root shell, router
  Config/         AppConfig.swift — every client ID and address
  Design/         theme, components, haptics, custom tab bar
  Models/         SwiftData models and enums
  Services/       focus rules, intake, bridge, assistant, briefing, dates
  Connectors/     one file per connector + the manager
  Features/       Today, Inbox, Tasks, Focus, Ask, Settings, Connectors
  Resources/      asset catalogue and app icon
  Info.plist      URL schemes, local network, reminder/calendar usage
```

Design notes: `Palette` colours are dynamic (dark and light), type uses rounded
system styles so Dynamic Type scales everywhere, cards are 22 pt radius with a
1 pt hairline, and the tab bar is a hand-built capsule with a matched-geometry
indicator. On iPad the content column stops at 860 pt and the tab bar becomes a
centred pill, so nothing stretches.

---

## 9. What is not finished

- **Share extension.** The share sheet path is a documented Shortcut, not a real
  `ShareExtension` target. Clipboard intake is built in.
- **Microsoft sign-in is untested against a live tenant.** The MSAL and PKCE
  paths are written and compile behind `#if canImport(MSAL)`, but no live sign-in
  was run (no Xcode or device on the build machine).
- **Teams is read-only and shallow**: chats with last message only. Channel
  messages and attachments are not read.
- **INBOX/CONNECTOR sync is pull-only.** No background fetch, no push, no
  notifications. You sync by opening the app or tapping Sync now.
- **Focus is not calendar-write aware**: it finds gaps but cannot book time.
- **Notion is read-only** and shows pages/rows, not their blocks.
- **No widget, no Live Activity, no App Intents** yet. The URL scheme is the
  automation surface.

---

## 10. Privacy

Tasks, projects and inbox items stay in SwiftData on the iPhone. OAuth tokens and
integration tokens stay in the Keychain. The app sends data only to the
connectors you connect, to your Freebuff bridge, and to your model host, all of
which you configure yourself. There is no analytics and no account of ours.

<!-- build trigger 1796851281 -->
