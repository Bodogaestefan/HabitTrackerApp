<img src="HabitTracker/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png" width="96" alt="App icon">

# HabitTracker

An iPhone habit tracker with a companion whose mood follows your day. It is written in SwiftUI and SwiftData, and it uses Apple Intelligence to suggest habits and to draw new companions.

This is a personal project. It is not on the App Store.

## What it does

- **Habits.** Track simple habits or counters such as "3 of 8 glasses", on every day or on chosen weekdays, with reminders and streaks.
- **Companion.** Everyone starts with Sprout. It is happy when at least 80% of today's habits are done, and sad below 40%.
- **Companion studio.** Describe a character, or start from a photo or a sketch. The app designs it and draws it in three moods.
- **Habit coach.** Chat about a goal and get habits that you can add to your list.
- **Stats.** See completion over 30 days, 90 days or a year, with trends, weekday rates and a heatmap.
- **Widgets.** Today's habits on the home and lock screens, and the companion on the home screen.
- **Pro plan.** Monthly, yearly and lifetime purchases through StoreKit 2. The repository includes a test configuration.

## How it works

- The app and the widgets share one SwiftData store through an app group (`Shared/SharedModelContainer.swift`).
- The coach and the character designer use the Foundation Models framework with `@Generable` types, so the model returns typed Swift values.
- Image Playground draws each mood. Vision then lifts the character off its background. Where the model can read images (iOS 27), the app checks each pose and can redraw it.
- A Metal shader makes the companion breathe and sway (`HabitTracker/Shaders/CompanionShaders.metal`).

## Code structure

| Folder | Contents |
|---|---|
| `HabitTracker` | Models and statistics |
| `HabitTracker/Views` | SwiftUI screens |
| `HabitTracker/Services` | Coach, companion design and artwork, purchases, notifications |
| `HabitWidget` | Home and lock screen widgets |
| `Shared` | Code used by both the app and the widgets |

## Run it

You need Xcode 27 with the Metal Toolchain component. The app runs on iOS 26 or later.

1. Open `HabitTracker.xcodeproj`.
2. Set your own team, bundle identifiers and app group for the app and the widget. The app group is also set in `Shared/SharedModelContainer.swift`.
3. Run the `HabitTracker` scheme.

The coach and the companion studio need a device with Apple Intelligence.
