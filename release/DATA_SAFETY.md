# Google Play Data safety — owner review draft

Alpha 0.1.2 draft updated December 16, 2026. Scope includes the local save system, external privacy link and unsigned Android bundle manifest. Confirm the final signed build separately.

## Code findings

- SaveStore writes progress locally, including relationship history, discoveries and room layout. No server account is required.
- The privacy button opens the public policy in a browser. Do not treat that website visit as offline play.
- The unsigned 0.1.2 AAB manifest declares no uses-permission entries and disables Android backup. Recheck the signed artifact.
- Godot may write local technical logs/cache. The game has no code to upload them. Local engine diagnostics are not a claim that no filesystem activity occurs.
- This is code/manifest inspection, not packet-capture testing or a source-level audit of every line of the compiled Godot engine. The iOS binary remains unbuilt and unaudited.

## Suggested Console answers — verify the final release AAB

| Question | Suggested answer | Basis |
| --- | --- | --- |
| Does the app collect or share required user data types? | **No** | No off-device data transmission by the game or embedded collection SDKs identified. |
| Data shared with third parties | **None** | No sharing path in game code. |
| Account creation methods | **App does not allow users to create an account** | No sign-in or account system. |
| Account deletion | Not applicable to in-app accounts | Local saves are independent of accounts. Do not create a fictitious deletion website. |
| Advertising ID | **Not used** | No ad SDK/ID access; no AD_ID permission. |
| Ads declaration | **No ads** | No advertisements or ad SDK. |
| In-app purchases | **None** | No billing implementation. Store purchase of the app itself, if chosen later, is separate. |
| Data encrypted in transit / deletion mechanisms | Follow the Console's no-collection branch; do not claim an encryption feature | The game has no data transit service. |
| Independent security review / certifications | Do not claim one | No external certification was obtained. |

Google still requires a Data safety form and privacy-policy URL for apps with no collection. The operator must verify declarations for the final release binary, all included libraries, and the selected business/audience model. If any SDK, crash reporting, login, monetization, or networking is later added, repeat the audit before release.

The support link is a separate GitHub website. Voluntary public issue content and GitHub-hosted website traffic are not silently treated as in-app collection; disclose the actual support/website practices in the policy.

Official guidance: [Data safety definitions and form](https://support.google.com/googleplay/android-developer/answer/10787469).
