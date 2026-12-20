# 14. Environment Setup

Check each tool's official install page for the current steps. Versions below are guidance, not requirements.

## 1. Tools
| Tool | Needed for | Notes |
|---|---|---|
| Git | Version control | Create a GitHub repository `trusttag` (private until submission) |
| Flutter SDK (stable) | App | Enable Windows desktop: `flutter config --enable-windows-desktop` |
| Android Studio | Android emulator, SDK | Create a Pixel-class emulator |
| Visual Studio with "Desktop development with C++" | Windows desktop builds for Flutter | Required for `flutter run -d windows` |
| Node.js 20 LTS | Cloud Functions | Use nvm-windows or the installer |
| Java (JDK 17 or newer) | Firebase emulators | Needed by Firestore emulator |
| Firebase CLI | Emulators and deploys | `npm install -g firebase-tools` |
| FlutterFire CLI | Connect app to Firebase | `dart pub global activate flutterfire_cli` |
| Antigravity | Agent-assisted development | Open the repository root |

Run `flutter doctor` until it is clean for Android and Windows.

## 2. Firebase project
1. Create a project in the Firebase console (name `trusttag-demo`).
2. Enable: Authentication (Phone, Email/Password), Firestore (production mode), Storage, Functions. Cloud Functions requires the pay-as-you-go (Blaze) plan; set a low budget alert.
3. In Authentication, add **test phone numbers** (for example `+919000000001` with code `123456`) so you can sign in without real SMS.
4. In the repo root: `firebase login`, then `firebase init` and select Firestore, Functions (TypeScript), Storage, Emulators. Keep the rules files from `firebase-config/`.
5. From `app/`: `flutterfire configure` to generate the Firebase options file. Commit the options file only if you are comfortable (the web/app keys are not secrets, but access is controlled by rules and App Check).

## 3. Gemini API key
1. Create a key in Google AI Studio.
2. Store it as a Firebase secret: `firebase functions:secrets:set GEMINI_API_KEY`.
3. For local emulation and the eval script, put it in `functions/.secret.local` or your shell environment (both ignored by Git). Never in the repo, never in the app.
4. Keep the model name in `functions/src/ai/config.ts` only.

## 4. Emulator ports (`firebase.json`)
| Emulator | Port |
|---|---|
| Auth | 9099 |
| Functions | 5001 |
| Firestore | 8080 |
| Storage | 9199 |
| Emulator UI | 4000 |

Android emulator reaches the host at `10.0.2.2`. Windows desktop uses `localhost`. The app has a `useEmulator` flag from a Dart define: `--dart-define=USE_EMULATOR=true`.

## 5. Daily commands
```
firebase emulators:start --import=./emulator-data --export-on-exit
cd app && flutter run -d windows --dart-define=USE_EMULATOR=true
cd app && flutter run -d <android-emulator-id> --dart-define=USE_EMULATOR=true
cd functions && npm run build:watch
```

## 6. Environment variables
See `firebase-config/.env.example`. Names only. Real values live in secrets or your local shell.

## 7. First-day checklist
- [ ] `flutter doctor` clean for Android and Windows
- [ ] `firebase emulators:start` runs and the UI opens at port 4000
- [ ] `npm test` passes in `functions/` (starter domain tests)
- [ ] `flutter test` passes in `app/`
- [ ] Test phone number signs in against the Auth emulator
- [ ] `.gitignore` contains `.env`, `.secret.local`, `*.log`, `emulator-data` (optional), `build/`, `node_modules/`
- [ ] Pre-commit secret scanning enabled
- [ ] Phase 0 verification of Firebase plugin support on Windows recorded in `docs/DECISIONS.md`

## 8. Troubleshooting
- Emulator cannot start: check Java is installed and ports are free.
- Android cannot reach emulators: use `10.0.2.2`, not `localhost`.
- Windows build fails: install the C++ desktop workload in Visual Studio.
- Functions cannot read the secret locally: use `.secret.local` or run with the emulator and an env file.
