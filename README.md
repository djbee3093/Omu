# Omu

Omu is a shared household dinner calendar built with Flutter for the web. It
uses Firebase Authentication for email/password accounts, Cloud Firestore for
member profiles and dinners, and Firebase Hosting for the web app.

## Firebase setup

The Firebase project is `omu-household-manager`. The Flutter web app reads its
Firebase web app configuration from Dart defines at build time:

- `FIREBASE_API_KEY`
- `FIREBASE_APP_ID`
- `FIREBASE_MESSAGING_SENDER_ID`
- `FIREBASE_PROJECT_ID`

In Firebase Console, enable **Email/Password** under Authentication and create
the Cloud Firestore database. Deploy the Firestore security rules from the
repository:

```powershell
firebase deploy --only firestore:rules
```

The web app configuration values are client-side settings, not service-account
credentials. Never commit a service-account JSON key or embed one in the app.

## Accounts and member approval

Household members can create accounts with **Sign up** on the app. A new
account cannot access the calendar until the owner approves it. Users who
forget their password can select **Forgot your password?** on the sign-in screen
to request a reset link by email.

To approve a new account:
1. In Firebase Console, open **Authentication** and find the new user's UID.
2. In **Firestore Database**, create a document in the `members` collection
   whose document ID is that UID.
3. Add a string field named `displayName` with the name to show in the
   calendar.

Create the owner's `members/{uid}` document too. Approved members can view all
members and shared dinners, and can create, update, or delete dinner entries in
the app. The Suggestion Box is shared with approved members; they can add
suggestions and delete an item after confirmation. Signed-in users cannot
create or change member documents from the app. Approval is managed manually
in Firebase Console.

## Run and build for web

Install Flutter, Chrome, Node.js, and the Firebase CLI. Sign in to the CLI with
an account that has access to the Firebase project:

```powershell
firebase login
```

Run locally or create a release build, replacing the example values with the
Firebase web app configuration:

```powershell
flutter run -d chrome --dart-define=FIREBASE_API_KEY=your-api-key --dart-define=FIREBASE_APP_ID=your-app-id --dart-define=FIREBASE_MESSAGING_SENDER_ID=your-sender-id --dart-define=FIREBASE_PROJECT_ID=omu-household-manager
flutter build web --release --dart-define=FIREBASE_API_KEY=your-api-key --dart-define=FIREBASE_APP_ID=your-app-id --dart-define=FIREBASE_MESSAGING_SENDER_ID=your-sender-id --dart-define=FIREBASE_PROJECT_ID=omu-household-manager
```

The release build is written to `build/web`. Deploy it manually to Firebase
Hosting after building:

```powershell
firebase deploy --only hosting --project omu-household-manager
```

Hosting serves `build/web` and rewrites app routes to `index.html`. The default
Firebase project is also set in `.firebaserc`. Hosting sends no-cache headers
so browsers revalidate app files after a deployment.

## Deploy from GitHub

The GitHub Actions workflow in `.github/workflows/deploy-hosting.yml` runs when
commits are pushed to `main`. It analyzes the Flutter app, builds the web
release, and deploys it to the live Firebase Hosting site. It does not deploy
Firestore rules. The workflow pins Flutter 3.47.2 to match the locally
verified SDK.

Before the first push, configure the repository's **Settings → Secrets and
variables → Actions**:

1. Create a dedicated Google Cloud service account for deployment and grant it
   the **Firebase Hosting Admin** role on the `omu-household-manager` project.
   Generate a JSON key for that account and add the full JSON contents as the
   repository secret `FIREBASE_SERVICE_ACCOUNT_OMU_HOUSEHOLD_MANAGER`.
2. Add these repository Actions variables using the Firebase web app settings
   from Project settings → General:
   - `FIREBASE_API_KEY`
   - `FIREBASE_APP_ID`
   - `FIREBASE_MESSAGING_SENDER_ID`
   - `FIREBASE_PROJECT_ID` (`omu-household-manager`)

The web app settings are client-side configuration; the service-account JSON
is a deployment credential. Never commit the JSON key or expose it in logs.
After the variables and secret are configured, push a change to `main` and
confirm the **Deploy Firebase Hosting** workflow succeeds.

## Firestore rules tests

Install the Node.js development dependencies and run the Firestore rules tests
with the emulator:

```powershell
npm ci
npm run test:firestore-rules
```
