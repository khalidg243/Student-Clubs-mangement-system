# Digital Club Management

**Digital Club Management** is a Flutter app to manage student clubs, members, documents, and events. This repository contains the full Flutter project for Android, iOS, web, macOS, Windows, and Linux targets.

## Key features
- Club membership management
- Document upload and viewing
- Authentication screens (signup/login/reset password)
- Responsive UI and platform builds (Android/iOS/web/desktop)

## Tech stack
- Flutter (Dart)
- Android & iOS native build tooling

## Repository layout
- `lib/` — main Flutter source code (screens, components, models, services)
- `android/`, `ios/`, `macos/`, `windows/`, `linux/`, `web/` — platform folders
- `test/` — widget/unit tests

## Prerequisites
- Flutter SDK (stable channel) — https://flutter.dev/docs/get-started/install
- Android SDK and Android Studio (for Android builds)
- Xcode (for iOS builds on macOS)
- Optional: Git and a GitHub account

## Setup (local development)
1. Clone the repo (or after we add the remote, run `git clone <repo-url>`).
2. From the project root, fetch dependencies:

```powershell
flutter pub get
```

3. Run the app on an attached device or emulator:

```powershell
# Android
flutter run -d emulator-5554
# iOS (macOS only)
flutter run -d <device-id>
# Web
flutter run -d chrome
```

4. To run tests:

```powershell
flutter test
```

## Build
- Android release:

```powershell
flutter build apk --release
```

- iOS release (macOS):

```powershell
flutter build ios --release
```

- Web release:

```powershell
flutter build web --release
```

## Environment variables & secrets
This project should not contain secrets or private API keys. Common places where secrets may be stored:
- `android/key.properties` or `key.properties`
- `local.properties`
- `google-services.json` / `GoogleService-Info.plist`
- Any `.env` files

Best practices:
- Never commit API keys, client secrets, or keystore passwords. Add them to environment variables, encrypted CI secrets, or local files excluded by `.gitignore` (e.g. `local.properties`, `key.properties`).
- If you accidentally commit secrets, rotate them immediately and remove them from git history (tools: `git filter-repo`, `bfg-repo-cleaner`).

## Code structure highlights
- `lib/main.dart` — application entrypoint
- `lib/Screens/` — UI screen widgets
- `lib/components/` — reusable UI components
- `lib/models/` — data models
- `lib/services/` — backend/HTTP/auth services
- `lib/state/` — app state management

## Contributing
1. Fork the repository.
2. Create a feature branch: `git checkout -b feat/your-feature`
3. Make changes and commit with clear messages.
4. Run tests and ensure the app builds.
5. Open a pull request with a summary of changes.

## Creating a GitHub repo and pushing (example)
If you want me to create the remote repo for you, tell me the desired repository name and whether it should be public or private. Otherwise, after you create a GitHub repo, add the remote and push:

```powershell
# add remote (replace <url> with your repository url)
git remote add origin https://github.com/<username>/<repo>.git
# push the initial commit
git push -u origin main
```

If your default branch is `master` instead of `main`, replace `main` with `master`.

## Notes about this commit
- I verified common high-risk files (`android/gradle.properties`, `ios/Runner/Info.plist`, `web/manifest.json`) and did not find clear API keys or private key blocks.
- If you want a deeper scan (history or base64-like secrets), I can run a secrets scanner locally or search git history before pushing.

## License
Add your license here (e.g., MIT). If you want me to add a `LICENSE` file, tell me which license to use.

---

If you'd like, I can now initialize the repository, make an initial commit (I will not add a remote yet), and push if you provide a remote URL or ask me to create the GitHub repo for you.
