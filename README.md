# Omu

Omu is a shared dinner calendar for a household, built with Flutter for the
web. Every authenticated Supabase account in the project sees the same
calendar and can assign a cook and optional dinner name to each date.

> The app is still connected to Supabase. Firebase Hosting, Authentication, and
> Firestore have not been configured yet.

## Household setup

Use one Supabase project for the household. The app currently has one shared
calendar for every authenticated account in that project; it does not support
separate households or member invitations.

1. In the Supabase dashboard, open **SQL Editor** and run the SQL files in
   `supabase/migrations` in timestamp order. This creates profiles for existing
   users, automatically creates a profile for each new account, and applies
   subsequent database updates.
2. Configure the app with the Supabase project URL and publishable/anon key.
   Never put the `service_role` key in the app.
3. While sign-ups are enabled, have each household member create an account
   using **Sign up** in Omu. Complete any email confirmation required by the
   project's Auth settings.
4. Verify the intended users have profiles in Supabase SQL Editor:

   ```sql
   select u.id, u.email, p.display_name
   from auth.users as u
   left join public.profiles as p on p.id = u.id
   order by u.created_at;
   ```

   Profiles initially use the display name in auth metadata or the email
   address's local part. Update `public.profiles.display_name` in SQL Editor if
   household-friendly names are needed.
5. After the household accounts are confirmed, turn off public account
   creation in the Supabase dashboard's **Authentication** settings. Existing
   members can still sign in.
6. Smoke-test sign-in with each account and confirm each can see the same
   calendar and save a dinner.

## Access and privacy

Row-level security currently allows every authenticated account in this
Supabase project to read all profiles and view or edit every dinner entry.
Turning off sign-ups limits future account creation; it is not household-level
authorization and does not revoke access from existing accounts. Keep the
project and app configuration limited to the household. For stronger
isolation or multiple households, add a household membership model and
corresponding row-level security policies before sharing more broadly.

Use **Refresh calendar** to fetch updates while the calendar is open; reopening
the app also reloads the data.

## Run and build for web

Install Flutter and Chrome, then run these commands from the project directory,
replacing the example values with your Supabase project's URL and
publishable/anon key:

```powershell
flutter run -d chrome --dart-define=SUPABASE_URL=https://your-project.supabase.co --dart-define=SUPABASE_ANON_KEY=your-publishable-or-anon-key
flutter build web --release --dart-define=SUPABASE_URL=https://your-project.supabase.co --dart-define=SUPABASE_ANON_KEY=your-publishable-or-anon-key
```

The web build is created in `build\web`. The publishable/anon key is intended
for app clients; never use or include the `service_role` key.
