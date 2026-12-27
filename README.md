# Falname

An iOS app for Turkish coffee readings, dream interpretation, horoscopes and tarot. You photograph your coffee cup, and an AI model reads the shapes in the grounds the way a traditional fortune teller would.

Built with SwiftUI, SwiftData and StoreKit 2. The app itself is in Turkish. It is made for entertainment.

<img src="docs/screenshot.png" alt="The Falname welcome screen: a golden moon on a starry night sky" width="280">

## Features

| Tab | What it does |
|---|---|
| Kahve (coffee) | Reads a photo of your cup and answers in sections: love, work, energy, near future |
| Rüya (dream) | Interprets a dream you describe, symbol by symbol |
| Burç (horoscope) | Daily, weekly and monthly horoscopes, compatibility, birth chart |
| Tarot | One and three card spreads with 22 illustrated cards |
| Fallarım (my readings) | Keeps past readings on the device |

There are also two home screen widgets and a Live Activity that shows while a reading is being prepared.

## Run it

You need Xcode 26 and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
brew install xcodegen
cp Config/Secrets.example.xcconfig Config/Secrets.xcconfig
xcodegen generate
open Falname.xcodeproj
```

Put your own [Gemini API key](https://aistudio.google.com/apikey) in `Config/Secrets.xcconfig` before you run `xcodegen generate`. The app opens without a key, but it cannot create readings.

## Before you release an app with this

The API key is stored inside the app, which is fine on your own device and unsafe in the App Store, because anyone can extract it. Move the calls in [`GeminiService.swift`](Falname/Core/Networking/GeminiService.swift) to your own server first.

Coffee photos, dreams and the profile details used to personalize a reading are sent to the Gemini API. Say so in your privacy policy.

## Where things are

- [`Prompts.swift`](Falname/Core/Networking/Prompts.swift): the prompts for each type of reading
- [`docs/domain-reference.md`](docs/domain-reference.md): coffee symbols, dream symbols, zodiac signs and tarot meanings, in Turkish
- [`DesignSystem`](Falname/DesignSystem): colors, type, glass cards, starfield, haptics
- [`FalnameWidget`](FalnameWidget): widgets and the Live Activity

The card illustrations and the app icon were made with AI.

## License

[MIT](LICENSE). Made by [Ahmet Talha Kavaklı](https://github.com/Ahmet-Talha-Kavakli), founder of [Cantelia](https://cantelia.ai).
