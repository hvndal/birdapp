# Sending a build to TestFlight

The **iOS build** workflow does the upload. It needs a paid
[Apple Developer Program](https://developer.apple.com/programs/enroll/) membership and four secrets.
**Never put these values in a file, an issue or a chat: this repository is public.**

## Once

1. Join the Apple Developer Program.
2. Register the bundle ID `com.mander.wildear` under
   [Identifiers](https://developer.apple.com/account/resources/identifiers/list).
3. In [App Store Connect](https://appstoreconnect.apple.com/apps), add a new iOS app with that
   bundle ID.
4. Under [Users and Access, Integrations](https://appstoreconnect.apple.com/access/integrations/api),
   create a team API key with the **Admin** role (cloud signing needs it). Download the `.p8` file;
   Apple offers it only once.
5. Add these under
   [repository secrets](https://github.com/hvndal/birdapp/settings/secrets/actions):

| Secret | Value |
|---|---|
| `APPLE_TEAM_ID` | Team ID, from the Membership details page of your developer account |
| `ASC_KEY_ID` | Key ID of the API key |
| `ASC_ISSUER_ID` | Issuer ID, shown above the list of keys |
| `ASC_KEY_P8` | The whole text of the `.p8` file, including the BEGIN and END lines |

## Each time

Run **iOS build** by hand with **testflight** ticked. It runs the tests, builds with Xcode 26 and
uploads. The build number is the workflow run number. Apple then processes the build before it shows
under TestFlight, where you add yourself as a tester and install it with the TestFlight app.
