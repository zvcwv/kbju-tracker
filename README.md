# KBJU Tracker

[![check](https://github.com/zvcwv/kbju-tracker/actions/workflows/check.yml/badge.svg)](https://github.com/zvcwv/kbju-tracker/actions/workflows/check.yml)
![Version 1.0.0, phase 7 of 7 done](https://img.shields.io/badge/version_1.0.0-phase%207%20of%207%20done-2F6BFF)
![iOS 26+](https://img.shields.io/badge/iOS-26%2B-171A1F)
![Swift 6](https://img.shields.io/badge/Swift-6-FF7A45)
![No third-party dependencies](https://img.shields.io/badge/dependencies-none-55C2FF)

A personal iPhone food diary. Take a photo of a meal or a nutrition label, scan a barcode, or type "rice 200 g and kimchi", and the calories and macros are filled in for you. You check the numbers and tap save.

KBJU (КБЖУ) is the Russian abbreviation for calories, protein, fat and carbs.

> [!IMPORTANT]
> ### 📍 Where the project is now
>
> **✅ Phase 7 is done and committed** (January 2, 2027). The code for version 1.0.0 is complete. A photo taken without a connection now waits in a queue and is recognised later.
>
> **⏭️ Next: checks on a real iPhone.** They are listed in [NOTES.md](NOTES.md). Version 2 isn't started.
>
> **Not verified yet:** the camera, barcode scanner, haptics, animation smoothness and airplane mode on a real iPhone, and live Gemini answers. So far recognition has only run on recorded and fake responses.
>
> The full task list is in [TODO.md](TODO.md).

<p align="center">
  <img src="docs/screens/today.png" width="230" alt="Today screen: calorie and protein rings, carb and fat bars, meals of the day">
  <img src="docs/screens/menu.png" width="230" alt="Add menu: text and recent, barcode, label, meal photo">
  <img src="docs/screens/confirm.png" width="230" alt="Confirmation: rice, 200 g, 260 kcal, marked as approximate">
  <img src="docs/screens/queue.png" width="230" alt="Today screen with a card of waiting photos: one ready to check, one waiting for a connection, one not recognised">
  <img src="docs/screens/month.png" width="230" alt="Month: calendar with small rings, averages and days on goal">
  <img src="docs/screens/weight.png" width="230" alt="Weight: chart for three months and advice to add 150 kcal">
</p>

<p align="center"><sub>Demo data. The interface is in Russian.</sub></p>

## Contents

- [Why it exists](#why-it-exists)
- [What works today](#what-works-today)
- [How it works](#how-it-works)
- [Goals and rings](#goals-and-rings)
- [When something goes wrong](#when-something-goes-wrong)
- [Backup](#backup)
- [Privacy and security](#privacy-and-security)
- [Architecture](#architecture)
- [Getting started](#getting-started)
- [Tests](#tests)
- [Roadmap](#roadmap)
- [Documentation](#documentation)

## Why it exists

Counting calories by hand every day is tedious. This app is built for one person who is gaining weight, works all day and eats three times a day, so logging a meal has to take seconds. The target is 15 seconds from opening the app to a saved meal, and 5 seconds to repeat something eaten before.

Version 1 is free to run and has no server:

- The diary lives on the iPhone, in SwiftData.
- Recognition uses the Gemini API free tier with your own key.
- Barcodes are looked up in [Open Food Facts](https://world.openfoodfacts.org).

## What works today

| Feature | Logic | In the app |
|---|:---:|:---:|
| Today screen with calorie and protein rings | ✅ | ✅ |
| Daily goals; past days keep the goal they had | ✅ | ✅ |
| Gemini key: save, check, delete | ✅ | ✅ |
| Backup: JSON export and import with a preview | ✅ | ✅ |
| Meal photo, with optional kitchen scale weight | ✅ | ✅ |
| Nutrition label photo | ✅ | ✅ |
| Free text in Russian, Korean or both | ✅ | ✅ |
| Barcode lookup | ✅ | ✅ |
| Manual entry | ✅ | ✅ |
| Recent foods in two taps, history search | ✅ | ✅ |
| Edit an entry, delete it, undo | ✅ | ✅ |
| Month calendar, averages, days on goal | ✅ | ✅ |
| Past days: open, edit, add forgotten food | ✅ | ✅ |
| Weight chart and goal advice | ✅ | ✅ |
| CSV export through the share sheet | ✅ | ✅ |
| Animations, VoiceOver, Reduce Motion, large text | ✅ | ✅ |
| Photo queue for when there is no connection | ✅ | ✅ |

"Logic" means the code is written and covered by tests. The camera and scanner screens exist but haven't been tried on a real iPhone. Gemini has only been tested on responses built from its documentation, **not on live requests yet**. The Open Food Facts parser is tested on real recorded responses.

## How it works

```mermaid
flowchart TD
  P[Meal photo or text] -->|Gemini: dishes and grams| R{Where are the numbers from?}
  B[Barcode] --> R
  R -->|eaten before| H[(Your history)]
  R -->|barcode| O[(Open Food Facts)]
  R -->|nothing found| E[Model estimate]
  L[Label photo] -->|Gemini: label numbers| C
  H --> C[You check and confirm]
  O --> C
  E --> C
  M[Manual entry] --> C
  C --> D[(Diary on iPhone)]
```

### The model identifies food, code does the maths

The model answers two questions: what is this, and roughly how many grams. Numbers per 100 g come from the best available source, in this order:

1. **Your own history.** A dish you have confirmed or corrected before.
2. **Open Food Facts.** Only for a scanned barcode.
3. **The model's estimate.** Only when nothing else is found, and always marked "approximate".

Calories for a portion are then calculated in code. Every entry shows where its numbers came from.

### Nothing is saved without you

Recognition produces suggestions, not diary entries. An entry is created only after you confirm it.

### It learns from corrections

Fix the calories of a dish once and the next time the app uses your number. Past entries don't change, because each entry stores its own copy of the values. The usual portion is the median of the last five, so one holiday dinner doesn't shift it.

### Repeating a meal takes two taps

Recent foods are on the Today screen with their usual portion: tap one, then tap save.

### Labels: the app asks instead of guessing

Korean packages may list values per 100 g, per serving or per package. If the basis or the weight is unclear, the app asks. Fields that can't be read stay empty: you copy the number from the package and the app converts it.

### Every answer is checked

- Impossible values, such as more than 900 kcal per 100 g, are rejected.
- Calories that don't match the macros by more than 20 % get a warning. It isn't an error, because fibre and alcohol cause honest differences.
- Nutrition that Open Food Facts itself estimated from ingredients isn't used.
- A barcode's check digit is verified before any request is sent.

### A photo can wait for a connection

```mermaid
stateDiagram-v2
  direction LR
  [*] --> Waiting: no connection
  Waiting --> Ready: online, recognised
  Waiting --> Paused: daily limit used up
  Paused --> Waiting: limit resets
  Waiting --> Stopped: any other error
  Stopped --> Waiting: you try again
  Ready --> [*]: you confirm
  Stopped --> [*]: manual entry or delete
```

With no connection, one tap puts the photo in a queue on the Today screen. The app recognises it when the phone is back online and the app is open.

- **One photo is one request.** The answer is stored next to the photo, so a restart doesn't spend the free limit again.
- **The queue never writes to the diary.** You still check the result and tap save.
- **The meal is saved for the time of the photo**, even if it is recognised the next day.
- **Saving and leaving the queue is one database operation**, so a crash can't produce a duplicate.

## Goals and rings

The outer ring is calories, the inner one is protein. Tap them to switch the centre between remaining, eaten and percent.

Defaults are 2600 kcal, 120 g protein, 370 g carbs and 70 g fat. You can change them in settings. Going over the calorie goal isn't treated as a mistake, since the goal is to gain weight.

Goal advice compares the average weight of the last 7 days with the 7 days before:

| Weekly change | Suggestion |
|---|---|
| Less than 0.2 kg | +150 kcal |
| 0.2 to 0.5 kg | Keep the goal |
| More than 0.5 kg | −100 kcal |

It needs at least three weigh-ins in each week and never changes the goal by itself.

## When something goes wrong

The diary must not depend on AI, so manual entry is always the way out.

| Situation | What the app does |
|---|---|
| Free daily limit used up | Says when it resets, in your time zone; what you typed moves to manual entry |
| Gemini overloaded | Retries once after 2 seconds, then shows an error |
| Wrong key | Explains that a new key may need a minute to start working |
| No connection | A photo can wait in the queue. The diary, recent foods, manual entry, goals and backup still work, as do products scanned before |
| Product not in the database | Suggests taking a photo of the label |
| Database doesn't open | Shows an error, offers to save a copy of the files, never deletes them |

## Backup

The diary exists on one phone, so version 1 has a full backup: one readable JSON file saved through the system Files dialog.

- The whole file is checked before anything is written. A damaged file changes nothing.
- A preview shows what will be added and updated.
- If an entry exists in both places, the later edit wins. Importing the same file twice changes nothing.
- The Gemini key, photos and the request log are never included.

If the last export is more than 7 days old, settings show a reminder.

## Privacy and security

- **The Gemini key** is typed into the app and stored in the iOS Keychain, on that device only. It isn't in the code, the logs or the backup.
- **On the free tier, Google may use requests to improve its products, and people may read them.** The app says so before you enter a key.
- **What is sent to Gemini:** the photo or text of a meal and the names of your frequent dishes. Weight, goals and the diary stay on the phone.
- **Photos** are shrunk to 1280 px and stripped of metadata, including location, before sending.
- **Redirects are refused**, so the key can't be forwarded to another address.

> [!WARNING]
> A key stored on the device is fine for a personal build with your own key. A public App Store release would need a server that holds the key.

## Architecture

Screens display, stores decide, `DiaryStore` saves. Screens only know protocols, so they can't tell a real service from a fake one.

| Protocol | Version 1 | Tests and previews | Version 2 |
|---|---|---|---|
| `FoodVision` | `GeminiVision` | `FakeVision` | Own backend |
| `ProductCatalog` | `OpenFoodFacts` | `FakeCatalog` | Own backend |
| `DiaryStore` | `LocalDiaryStore` (SwiftData) | Same, in memory | Same, plus sync |
| `SecretStore` | `KeychainStore` | `InMemorySecretStore` | Also stores a server token |

```text
ios/
  App/                 entry point, tabs, dependency assembly, demo mode
  Features/            Today, AddFood, Month and Settings screens with their stores
  DesignSystem/        colours, animations, rings, animated headings
  Storage/             SwiftData models and the diary store
  Tests/  UITests/     tests that run in the simulator
  Packages/KBJUCore/   all logic, no UI and no SwiftData
docs/                  product, architecture, recognition and design notes
eval/                  examples for measuring recognition quality
```

A few decisions behind the code:

- **`Decimal`, not `Double`**, for grams and calories. Sums don't pick up rounding tails.
- **The day of an entry is stored, not recalculated.** Changing time zones doesn't move past meals to another day.
- **Deletion is soft.** An entry can be restored, and an old backup can't bring back something you deleted later.
- **The database schema is versioned from the start**, because the phone holds the only copy of the diary.
- **No third-party libraries.** Networking is plain `URLSession`.

## Getting started

You need a Mac with an Xcode that supports iOS 26 or later, and [XcodeGen](https://github.com/yonaskolb/XcodeGen):

```bash
brew install xcodegen
git clone https://github.com/zvcwv/kbju-tracker.git
cd kbju-tracker
make project
open ios/KBJU.xcodeproj
```

Choose an iPhone simulator and press Run. No key or account is needed.

**Demo data.** Debug builds accept a launch argument that opens a sample day with an in-memory database and no network. Add it in Xcode under Product → Scheme → Edit Scheme → Run → Arguments:

```text
--demo=day
```

Other values are `full`, `empty`, `month` (60 days of food and weight), `many` (200 entries in one day), `limit` (daily limit used up), `nokey`, `label` (unclear label) `offline` (no connection), `queue` (photos waiting) and `broken`. The simulator has no working camera, so photo screens there have a sample picture button.

**On your iPhone.** A free Apple ID is enough. Copy the example config and fill in your team and bundle ID:

```bash
cp -n ios/Config/Local.example.xcconfig ios/Config/Local.xcconfig
```

The file is ignored by git. With a free Apple ID the app has to be run from Xcode again every 7 days; the diary is kept. Step-by-step instructions, in Russian, including updates and restoring a backup: [RUN_ON_IPHONE.md](docs/RUN_ON_IPHONE.md).

**Recognition.** Create a free key in [Google AI Studio](https://aistudio.google.com/apikey) and enter it in the app's settings. Never put it in a file in this repository.

## Tests

| Command | What it does | Tests |
|---|---|---:|
| `make check` | Formatting and logic, on the Mac, in seconds | 260 |
| `make ios-check` | App and database, in the simulator | 126 |
| `make ui-check` | Whole screens and an accessibility audit, in the simulator, about 15 minutes | 33 |

Tests never call Gemini or Open Food Facts. One app test opens a diary file written by the first database version, so an update that can no longer read old data fails the tests. Another suite goes through the offline table in [ARCHITECTURE.md](docs/ARCHITECTURE.md) row by row. One UI test exports the diary through the real Files dialog, opens an empty database, imports the file and compares the totals.

`make eval` measures recognition quality on your own photos. It uses the real Gemini API and spends your daily limit, so run it only on purpose.

## Roadmap

| Phase | What | Status |
|---:|---|---|
| 0 | Empty app running on an iPhone | ✅ Done |
| 1 | Diary, goals, weight and backup logic | ✅ Done |
| 2 | Recognition, labels, barcodes, food memory | ✅ Done |
| 3 | Today screen, settings, export and import | ✅ Done |
| 4 | Adding food: camera, label, barcode, text, manual | ✅ Done |
| 5 | Month calendar and weight chart | ✅ Done |
| 6 | Animations and accessibility | ✅ Done |
| **7** | **Offline photo queue, version 1.0.0** | **✅ Done, project is here** |
| – | Checks on a real iPhone | ⏭️ Next |

Version 2 is a possible FastAPI backend with sync. It is only a design for now, kept in [docs/v2](docs/v2/).

## Documentation

The documents are in Russian:

- [PRODUCT.md](docs/PRODUCT.md): what the app does and what it doesn't
- [ARCHITECTURE.md](docs/ARCHITECTURE.md): layers, data models, backup format
- [AI_FOOD.md](docs/AI_FOOD.md): Gemini, its errors and limits, labels, Open Food Facts
- [DESIGN.md](docs/DESIGN.md): colours, rings, motion
- [NOTES.md](NOTES.md): decisions made in each phase
- [CLAUDE.md](CLAUDE.md): project rules for Claude Code

## Credits

Product data comes from [Open Food Facts](https://world.openfoodfacts.org), available under the [Open Database License](https://opendatacommons.org/licenses/odbl/1-0/). The test fixtures include a few of its recorded responses.

The nutrition values are estimates for personal use, not medical advice.
