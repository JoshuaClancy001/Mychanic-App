🔐 1. Token-based auth (access + refresh)

When the user first signs in, the server issues:

- A short-lived access token (e.g., 1 hour)

- A long-lived refresh token (e.g., 30–90 days)

The access token authorizes API calls.

When it expires, the app uses the refresh token to get a new one silently.

🗝️ 2. Persist refresh token securely

The refresh token is stored in the iOS Keychain (Android uses EncryptedSharedPrefs/Keystore).

Keychain data survives:

- App updates

- App restarts

- Device restarts

It’s tied to the app’s bundle ID + Team ID (so don’t change those between builds).

🚀 3. Silent re-authentication on launch

When the app launches:

1. Read refresh token from Keychain

2. Send it to the backend → receive new access token (+ possibly new refresh token)

3. Save the new refresh token back to Keychain

4. Continue straight into the app

If the refresh token is missing or invalid → show login.