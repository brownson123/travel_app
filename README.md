# Elsewhere

![Discover, a trip page, a plan from the trip planner, the booking review and the trip pass](docs/images/hero.jpg)

Elsewhere is a travel app I built in Flutter to find out how far one codebase can go on motion, layout and platform feel. You browse 24 trips, check the weather and the best months to go, book one, and keep a trip pass on your phone. You can also describe a trip in your own words ("two weeks of street food and beaches in March, under $4k for the two of us") and the planner picks the trips that fit and sketches the days. Or let Gemini suggest a trip and say why you'd like it.

The app is connected to the `elsewhere-travel-app` Firebase project: accounts run on Firebase Auth, and saved trips, bookings and plans sync through Firestore. A Cloud Function that asks Claude to write the plans is included but not deployed yet, so plans are made on the device for now. Gemini suggestions go through Firebase AI Logic on the free plan. Demo mode needs no backend and keeps everything on the device.

## What's in it

- Discover opens on a featured carousel, then "Trending now", the trips at their best this month, and collections like Golden Hour and City Lights.
- Explore searches by place, country or mood, filters by kind of trip, and switches to a clustered map. On a tablet the list and the map sit side by side.
- Each trip page has a parallax photo header, the highlights, the route day by day, a full-screen gallery, reviews, a map, live weather, and a chart of what every month is like there.
- Booking goes through dates, travellers, a room tier and extras, and you hold a button to book. The confirmation prints a ticket with a QR code, which becomes your trip pass. You can add it to your calendar, share it, and get reminders a week before and the day before.
- A trip suggested by Gemini on Discover, with a reason and links to what people say about the place on Reddit and Facebook. It needs Firebase, so demo mode and the web leave it out.
- A trip planner, described below.
- Saved trips, upcoming and past bookings, and a profile with theme, currency (USD, EUR, GBP, NGN, JPY, CAD, AUD), units, reminders and an in-app Reduce Motion switch.
- Onboarding, then sign-in with email, Google or Apple, or carry on as a guest. A guest who signs up later keeps what they saved and booked.

![Onboarding, sign-in and profile](docs/images/onboarding.jpg)

## The trip planner

![Typing a request, the composing screen and the finished plan](docs/images/planner.jpg)

You type what you're after. While you type, the app picks out the month, length, budget, group size and interests it understood and lists them under the text, so you can see what it heard before you send it. The chips below the text override any of it.

With Firebase set up, the request goes to `planTrip`, a callable Cloud Function in `functions/`. It sends Claude a system prompt holding a digest of the whole catalog, which is cached between calls because it never changes, and it constrains the reply to a JSON schema in which trip ids can only be real catalog trips. The app checks the reply again and drops anything it doesn't recognise. Each signed-in user gets 20 plans a day.

In demo mode, or when the function can't be reached or the day's plans are used up, the app plans on the device instead. That planner scores every trip against the request (interests, season, length, budget and any place you named) and builds the days from the trip's own itinerary. Each plan says which of the two wrote it.

## One app, native on each platform

![The same screen on iOS and Android](docs/images/ios-android.jpg)

The brand and layouts are shared. Controls, page transitions, haptics and scroll physics follow the platform: an iOS tab bar and edge swipe back on iPhone, Material navigation and predictive back on Android. On wider screens (tablets, unfolded foldables, desktop browsers) the tab bar becomes a side rail, and screens like the planner and trip pages split into two panes.

![Trip page and explore map on iPad](docs/images/tablet.jpg)

A few details I cared about:

- Photos paint their average colour first, then a BlurHash, then fade in the real image from the CDN at the size the box needs. Widths snap to a few sizes, so a photo shown as a card and then as a header is only downloaded once.
- Motion is saved for a few moments: a photo flying from its card into the trip page, the sun rising on the sign-in screen, the planner composing a plan. With Reduce Motion on, in the system settings or in the app, the decorative motion stops (entrances, drifting photos, the planner's slideshow) and the animations built on the motion tokens finish in a frame.
- Android phones run at their full refresh rate, and iPhones with ProMotion at 120 Hz.

## Run it

You need Flutter 3.44 or newer.

```bash
flutter pub get
```

```bash
flutter run
```

That runs on Firebase. For demo mode:

```bash
flutter run --dart-define=DEMO_MODE=true
```

In demo mode, sign in with any email and a password of six or more characters. Google and Apple sign in to a sample profile, and guest mode works too.

Another build flag helps with screenshots and testing:

- `--dart-define=PLATFORM=ios` (or `android`) renders the other platform's look, for example iOS styling in a web build.

## Connect Firebase

These steps connect a project of your own. `elsewhere-travel-app` already has steps 1 to 3 done for iOS (except Apple sign-in), and step 5.

1. Create a Firebase project. In Authentication, turn on Email/Password, Google, Apple and Anonymous (guests are anonymous users).
2. Run `flutterfire configure`. It replaces the placeholder `lib/firebase_options.dart` and adds the platform config files. The app id is `com.brownson.elsewhere` on both platforms.
3. For Google sign-in, add your Android signing SHA-1 and SHA-256 fingerprints in the Firebase console. On iOS, add the `REVERSED_CLIENT_ID` from `GoogleService-Info.plist` as a second URL scheme in `ios/Runner/Info.plist`, next to `elsewhere`.
4. For Apple sign-in, add the Sign in with Apple capability to the Runner target in Xcode.
5. Deploy the security rules with `firebase deploy --only firestore`.
6. Make yourself an admin by creating a document at `admins/{your uid}` in the Firestore console (it can be empty). Then open Profile in the app and use Publish catalog to copy the bundled trips and collections into Firestore. Until you do, the app uses the copy it ships with.

### Gemini suggestions

Discover asks Gemini for a suggestion through Firebase AI Logic. It works on the free Spark plan, and Firebase holds the key, so there is none in the app. Turn on AI Logic in the Firebase console. The request holds the catalog, the month and the titles of the traveller's saved trips.

App Check makes sure the requests come from this app:

- Debug builds print a debug token in the device log. Register it under App Check in the Firebase console, once per simulator or test phone. Keep it out of the repository.
- Release builds use App Attest (or DeviceCheck) on iOS and Play Integrity on Android. Set those up in App Check before you ship.

### The planner function

The function needs the Blaze plan, Node 22 and an Anthropic API key. The key lives in Secret Manager and never reaches the app.

```bash
cd functions && npm ci
```

```bash
firebase functions:secrets:set ANTHROPIC_API_KEY
```

```bash
npm run deploy
```

Then build the app with `--dart-define=CLAUDE_PLANNER=true`. Without it, plans are made on the device.

`npm run serve` runs it in the emulators. `npm run logs` shows its logs, including how much of each prompt was read from the cache.

## Deep links

The app registers the `elsewhere://` scheme on Android and iOS:

- `elsewhere://trip/tokyo-kyoto`
- `elsewhere://collection/golden-hour`
- `elsewhere://booking/<reference>`
- `elsewhere://plan?prompt=Japan%20in%20May`

A link opened before onboarding or sign-in waits until they're done, then opens. To try one:

```bash
adb shell am start -a android.intent.action.VIEW -d "elsewhere://trip/tokyo-kyoto"
```

```bash
xcrun simctl openurl booted "elsewhere://trip/tokyo-kyoto"
```

## Tests

```bash
flutter analyze && flutter test
```

```bash
cd functions && npm test
```

The widget tests in `test/app_flow_test.dart` run the whole app in demo mode with its real fonts and Reduce Motion on. One follows a deep link through onboarding and sign-in; the other types a trip into the planner and checks that a plan is saved and shown. The rest cover the prompt parser, the on-device planner, link handling and how Gemini's suggestions are checked, and in `functions/` the input checks, the prompts and how replies are cleaned up.

## Project layout

```
lib/
  app/        startup, router, the tab bar and rail
  core/       design tokens, theme, motion, breakpoints, shared widgets
  data/       models, demo and Firebase repositories, Gemini, weather, reminders, planner
  features/   one folder per area: discover, explore, trip, booking, planner...
functions/    the planTrip Cloud Function (TypeScript)
tool/         generators for the catalog, icons and brand assets
```

Some files are generated. To rebuild them:

- `assets/data/catalog.json`: run `python3 tool/catalog/build_catalog.py`. It reads `tool/catalog/source.py`, fetches photo sizes and BlurHashes from Unsplash and five years of daily weather per trip from the Open-Meteo archive, and caches what it fetched.
- `lib/core/design/phosphor.dart`: run `python3 tool/icons/generate_icons.py` after using a new Phosphor icon.
- App icons and launch screens: run `python3 tool/brand/generate_brand_assets.py`, then `dart run flutter_launcher_icons` and `dart run flutter_native_splash:create`. The splash tool rewrites `web/index.html` and `ios/Runner/Info.plist`, so check the diff.

## Brand

The mark is a low sun resting on the horizon, with its reflection breaking up on the water. The tagline is "Go elsewhere." Headlines are set in Instrument Serif and the interface in Geist, and the accent is a golden-hour gradient from amber to terracotta.

![Elsewhere brand board](docs/images/brand-board.jpg)

## Credits

- Photos from [Unsplash](https://unsplash.com/), credited in the gallery and under Profile > Credits.
- Weather forecasts and climate data from [Open-Meteo](https://open-meteo.com/).
- Map imagery from [NASA GIBS](https://www.earthdata.nasa.gov/engage/open-data-services-software/earthdata-developer-portal/gibs-api), with data © [OpenStreetMap](https://www.openstreetmap.org/copyright) contributors.
- Instrument Serif and Geist are under the SIL Open Font License, and Phosphor Icons under MIT. Their licences ship in `assets/fonts/licenses` and appear on the app's licences page.

## Contact

If you run into a problem or have a question, email me at omotoyebrownson@yahoo.com.
