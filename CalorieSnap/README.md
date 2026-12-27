# CalorieSnap

An iPhone app (SwiftUI + SwiftData, iOS 17+) for tracking calories. You can
scan a product's barcode, take a photo of a meal for an AI estimate, or add
food by hand.

## Features

- **Barcode scanning.** A live camera scanner (VisionKit `DataScannerViewController`)
  reads EAN/UPC barcodes and looks the product up in
  [Open Food Facts](https://world.openfoodfacts.org), a free, open database
  that needs no API key. You can pick an amount in grams or servings, and
  calories and macros are worked out from the label data. If no camera is
  available, you can type the barcode instead.
- **Photo estimates.** Take a photo or choose one from your library. The app
  sends it to Anthropic's Claude API (`claude-opus-5-5`), which lists each item
  on the plate with its portion size, calories, protein, carbs, fat and a
  confidence level. Before logging you can edit names and calories, untick
  items, or add details such as "large portion, fried in butter" and run it again.
- **Daily diary.** A calorie ring tracks progress against your daily goal,
  shows macro totals and groups entries by meal (breakfast, lunch, dinner,
  snack). You can step back through previous days, tap an entry to edit it,
  or swipe to delete it.
- **History.** A bar chart covers 7, 30 or 90 days against your goal, with
  your average intake, number of days logged and days under goal.
- **Settings.** Set your daily calorie goal and your Anthropic API key. The
  key is stored in the iOS Keychain.

## Web version (no install)

`web/index.html` is a single-page version of the app that runs inside claude.ai,
so you can add it to your iPhone home screen without Xcode. Open its claude.ai
link in Safari, tap **Share → Add to Home Screen**, and sign in. Photo
estimates run through Claude on your claude.ai account, so no API key is
needed. Your diary is saved privately to your account, or to the device when
you're signed out.

The web version also has a **Training** tab with the 12-week Back to Running
plan, which used to be a separate page. It shows sessions with pace targets,
warm-ups, an estimated fitness level from 5k tests and heart rate, and one run log shared with
the food diary, so each run raises that day's calorie target. Runs and plan
settings are saved privately to your account with the diary.

A **Strength** tab has three no-equipment home workouts (legs and core, upper
body and core, and a fat-burn circuit) at three levels, with a tick-off
checklist, a workout log, and calories that raise the day's target like a run.

Pages hosted on claude.ai can't reach outside services or the camera stream,
so the web version can't look up barcodes in Open Food Facts. Its **Scan
label** button takes a photo of the nutrition label or the front of the pack
instead, and Claude reads the values from it. The native app above keeps live
barcode scanning.

## Setup

1. Open `CalorieSnap.xcodeproj` in Xcode 15 or later.
2. Select your development team under *Signing & Capabilities*. Barcode
   scanning and the camera need a real iPhone. In the simulator, use
   "Choose photo" and type barcodes by hand.
3. Run the app (⌘R).
4. Photo estimates need an Anthropic API key. Create one at
   [console.anthropic.com](https://console.anthropic.com) and paste it under
   **Settings → Photo estimates**. Barcode lookup and manual entry work
   without a key.

## How the photo estimate works

`Services/ClaudeFoodEstimator.swift` calls the Messages API directly with
`URLSession`, because Swift has no official Anthropic SDK:

- The photo is scaled down so its longest edge is at most 1568 px, then sent
  as a base64 JPEG image block.
- **Structured outputs** (`output_config.format` with a JSON schema) mean the
  reply is always valid JSON in the shape the app expects: `contains_food`,
  `items[]` (name, portion, calories, protein_g, carbs_g, fat_g, confidence)
  and `notes`.
- The system prompt asks Claude to judge portion size from visual cues, count
  hidden calories such as oil and sauces, and use a nutrition label if one is
  visible.
- Server-side refusal fallbacks (`fallbacks: "default"`) are turned on. If a
  safety classifier declines the request, the API retries on a suitable
  fallback model in the same call. Any refusal that still comes back is shown
  as a friendly error.

Each photo estimate costs a small amount of API usage, billed to your
Anthropic account. Estimates are approximate. Check and adjust them before
logging.

## Project structure

```
CalorieSnap/
  CalorieSnapApp.swift          App entry + SwiftData container
  Models/
    FoodEntry.swift             Logged food entry, meal types
  Services/
    ClaudeFoodEstimator.swift   Photo → calorie estimate (Claude API)
    OpenFoodFactsClient.swift   Barcode → product nutrition
    KeychainStore.swift         API key storage
  Views/
    ContentView.swift           Tabs: Diary / History / Settings
    TodayView.swift             Daily diary, calorie ring, add flows
    BarcodeScanView.swift       Scanner + product amount/log screen
    PhotoEstimateView.swift     Photo estimate review and logging
    CameraPicker.swift          System camera wrapper
    ManualEntryView.swift       Manual add / edit entry
    HistoryView.swift           Charts and daily totals
    SettingsView.swift          Goal and API key
```
