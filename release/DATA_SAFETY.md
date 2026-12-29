# Google Play Data safety — owner review draft

Alpha 0.2.0 draft updated December 29, 2026. Scope includes the duel save system and external privacy link. Confirm the final signed build separately.

## Code findings

- The duel keeps scores, unlocks, play patterns, daily challenges and preferences locally in separate rematch files. Earlier companion saves stay on the device. No server account is required.
- The privacy button opens the public policy in a browser. Do not treat that website visit as offline play.
- Inspect the signed manifest for permissions and backup settings. Check any vibration permission against the local haptics option.
- Godot may write local technical logs/cache. The game has no code to upload them. Local engine diagnostics are not a claim that no filesystem activity occurs.
- This review covers game code. Packet capture and an audit of the compiled engine are outside its scope. The Apple package has its own review.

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
