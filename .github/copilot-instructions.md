# Omu project guidance

## What this app is

Omu is a simple, shared dinner calendar for one household. Members use it to
see who is cooking and what dinner is planned for each date. Keep the experience
approachable for a small household rather than adding multi-household or
invitation-management systems without being asked.

## Product scope and direction

- The app is a Flutter web app backed by Firebase Authentication and Cloud
  Firestore.
- Sign-in uses email and password. New accounts need manual owner approval:
  the owner adds a `members/{uid}` document in Firestore.
- The calendar and member list are shared among approved household members.
- Supabase is no longer used; do not add Supabase code or migration steps.
- Keep the interface friendly, clear, and easy to use on phones. Omu's visual
  identity is omurice: warm rice-cream backgrounds, egg-yolk yellow, and subtle
  ketchup-red accents. The logo asset is
  `assets/branding/omurice_logo.png`.

## Where to look

- Main UI and Firebase authentication: `lib/main.dart`
- Calendar data access and Firestore document mapping:
  `lib/data/dinner_calendar_repository.dart`
- Firestore authorization: `firestore.rules`
- Firebase Hosting and other Firebase CLI settings: `firebase.json`
- Human setup and deployment instructions: `README.md`

Read the relevant code and documentation before changing behavior. Follow
existing patterns and keep changes focused.

## Build and deployment

- GitHub Actions is configured in
  `.github/workflows/deploy-hosting.yml`. A push to `main` analyzes the app,
  builds the Flutter web release, and deploys Firebase Hosting for project
  `omu-household-manager`.
- The workflow pins Flutter 3.47.2. Change that version deliberately and
  validate the analyzer and web build before upgrading it.
- The web build receives `FIREBASE_API_KEY`, `FIREBASE_APP_ID`,
  `FIREBASE_MESSAGING_SENDER_ID`, and `FIREBASE_PROJECT_ID` from GitHub Actions
  variables. The Firebase deployment service-account JSON is stored as the
  `FIREBASE_SERVICE_ACCOUNT_OMU_HOUSEHOLD_MANAGER` GitHub Actions secret.
- Never ask the user to paste a service-account key, print one in logs, or add
  credentials to the repository. Do not claim a change is live until its
  GitHub Actions deployment succeeds.
- The Hosting workflow deploys the web app, not Firestore rules. See
  `README.md` for the manual rules deployment instructions.

## Working with the developer

The developer is a beginner and is learning Flutter, GitHub, and deployment.
Use brief explanations, define unfamiliar terms, and give more step-by-step
instructions than you would for an experienced developer, especially for VS
Code and GitHub tasks. Keep explanations concise, but do not skip steps they
need to follow safely.

When changing code, run `flutter analyze` and build the web app when practical.
Report test failures clearly; do not silently ignore them or imply that a
failed check passed.
