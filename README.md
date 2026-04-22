# NutriLens – AI Food Scanner & Daily Tracker

A native iOS app that photographs food, identifies it via AI, fetches full nutritional data from public databases, and logs it to a daily meal diary with a calorie-budget dashboard.

---

## Requirements

| Item | Version |
|---|---|
| Xcode | 15.0+ |
| iOS Deployment Target | 17.0+ |
| Swift | 5.9+ |
| macOS (build host) | 14.0+ (Sonoma) |

---

## Setup

### 1. Clone & open

```bash
git clone <repo-url>
cd NutriLens
open NutriLens.xcodeproj
```

### 2. API Keys (optional for simulator, required for production)

Edit the `Info.plist` generated at build time by adding keys in the target's **Build Settings → Info.plist Values**:

| Key | Where to get it |
|---|---|
| `USDA_API_KEY` | https://fdc.nal.usda.gov/api-key-signup (free, instant) |
| `CLARIFAI_API_KEY` | https://clarifai.com (free tier available) |

In Xcode:
1. Select the `NutriLens` target → **Build Settings**
2. Search for `INFOPLIST_KEY`
3. Add `USDA_API_KEY` and `CLARIFAI_API_KEY` under the `Info.plist Values` section

Without keys the app still works: Open Food Facts requires no key, and the AI vision falls back to Apple's on-device Vision framework (`VNClassifyImageRequest`).

### 3. Build & run

Select the `NutriLens` scheme and any iOS 17 simulator (e.g. iPhone 17 Pro), then **⌘R**.

---

## Architecture

### MVVM with SwiftUI + SwiftData

```
NutriLensApp
└── ContentView (TabView: Scan | Dashboard | Settings)
    ├── CameraView
    │   ├── CameraViewModel       ← AVCaptureSession management
    │   ├── CameraPreviewView     ← UIViewRepresentable for AVPreviewLayer
    │   └── ResultsView (sheet)
    │       ├── ResultsViewModel  ← coordinates recognition + nutrition fetch
    │       ├── MacroDonutChart   ← Swift Charts animated donut
    │       ├── MicronutrientList ← scrollable daily-value rows
    │       └── MealLoggerSheet   ← bottom sheet to log the entry
    │           └── MealLogViewModel ← portion calc, SwiftData save
    ├── DashboardView
    │   ├── DashboardViewModel    ← daily aggregation, budget delta
    │   ├── BudgetRingView        ← animated circular progress ring
    │   ├── MealCardView          ← collapsible per-meal card
    │   └── ManualFoodSearchView  ← text-search add without camera
    └── SettingsView
        └── SettingsViewModel     ← @AppStorage + Mifflin-St Jeor TDEE
```

### Services

| Service | Responsibility |
|---|---|
| `FoodRecognitionService` | On-device Vision pass → Clarifai Food Model (actor) |
| `NutritionService` | Open Food Facts → USDA FoodData Central (actor) |
| `FoodLogRepository` | SwiftData CRUD abstraction for `FoodEntry` (@MainActor) |

### Data model

`FoodEntry` is a `@Model` class persisted with SwiftData:

```swift
FoodEntry {
  id, date, meal, foodName, thumbnailData,
  portionGrams, kcal, protein, carbs, sugar,
  fat, saturatedFat, fiber, sodium,
  nutriScore, source, loggedAt
}
```

---

## Feature Summary

### Camera Tab
- Full-screen live preview with detection overlay frame
- Shutter button with haptic feedback
- Flash toggle and front/rear flip
- Photo library import via `PhotosPicker`

### Results Sheet
- Animated scanning line while AI identifies the food
- Top-3 candidates with "Not this food?" correction
- Animated donut chart (Swift Charts) for macro breakdown
- Per-serving and per-100 g values
- Micronutrient list with % daily value progress bars
- Portion slider that recalculates all values in real time
- Nutri-Score badge (A–E, color coded)

### Meal Logger Sheet
- 4 meal tiles: Breakfast / Lunch / Dinner / Snack
- Date picker (up to 30 days back)
- Portion & kcal confirmation
- Success toast + haptic on save

### Dashboard Tab
- Date navigation (prev/next day, calendar picker)
- Circular budget ring: green → amber → orange → red as budget fills; shake + haptic on overflow
- Macro pills: Protein / Carbs / Fat totals for the day
- Collapsible meal cards with swipe-to-delete and "+ Add manually" per meal

### Settings Tab
- Daily calorie budget (800–9,999 kcal)
- Macro split targets with live kcal-equivalent helper
- Profile form (age, sex, weight, height, activity) with Mifflin-St Jeor TDEE calculator
- Unit preference (metric / imperial)
- Dark / Light / System appearance
- CSV export via share sheet
- Clear data for a date range

---

## API Integration

### Open Food Facts (no key)
```
GET https://world.openfoodfacts.org/cgi/search.pl?search_terms={query}&json=true
```
Used as primary nutrition source. Per-100 g macros + micros + Nutri-Score.

### USDA FoodData Central (free key)
```
GET https://api.nal.usda.gov/fdc/v1/foods/search?query={query}&api_key={KEY}
```
Fallback when Open Food Facts returns no usable result.

### Clarifai Food Model (free tier)
```
POST https://api.clarifai.com/v2/models/food-item-recognition/outputs
Body: { inputs: [{ data: { image: { base64: "..." } } }] }
Authorization: Key {CLARIFAI_API_KEY}
```
Higher-accuracy food identification. Falls back to on-device Vision if key not set.

---

## Running Tests

```bash
xcodebuild test \
  -project NutriLens.xcodeproj \
  -scheme NutriLens \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

### Test coverage

| Suite | Tests | What is covered |
|---|---|---|
| `NutritionServiceTests` | 5 | `NutritionData` scaling helpers, nil micros, source raw values |
| `DashboardViewModelTests` | 9 | Budget delta, progress clamping, macro totals, date navigation, ring color |
| `FoodLogRepositoryTests` | 8 | CRUD, daily totals, date filtering, CSV export, daysWithEntries |

All 22 tests pass on a fresh build.

---

## SwiftData Migration Stub

Future schema changes should be handled via `SchemaMigrationPlan`. Stub location:

```swift
// In NutriLensApp.swift, replace:
.modelContainer(for: FoodEntry.self)

// With a versioned container once a V2 schema is defined:
.modelContainer(
    for: FoodEntry.self,
    migrationPlan: NutriLensMigrationPlan.self
)
```

---

## Project Structure

```
NutriLens/
├── NutriLens.xcodeproj/
├── NutriLens/
│   ├── NutriLensApp.swift
│   ├── ContentView.swift
│   ├── Models/
│   │   ├── FoodEntry.swift        — SwiftData @Model
│   │   ├── FoodCandidate.swift    — AI recognition result
│   │   ├── Meal.swift             — enum + colors + icons
│   │   └── NutritionData.swift    — per-100 g nutritional values
│   ├── Services/
│   │   ├── FoodRecognitionService.swift
│   │   ├── NutritionService.swift
│   │   └── FoodLogRepository.swift
│   ├── ViewModels/
│   │   ├── CameraViewModel.swift
│   │   ├── DashboardViewModel.swift
│   │   ├── MealLogViewModel.swift
│   │   └── SettingsViewModel.swift
│   ├── Views/
│   │   ├── Camera/  CameraView + CameraPreviewView
│   │   ├── Results/ ResultsView (+ sub-components)
│   │   ├── MealLogger/ MealLoggerSheet
│   │   ├── Dashboard/ DashboardView + BudgetRingView + MealCardView
│   │   └── Settings/ SettingsView
│   └── Assets.xcassets/
└── NutriLensTests/
    ├── NutritionServiceTests.swift
    ├── DashboardViewModelTests.swift
    └── FoodLogRepositoryTests.swift
```
