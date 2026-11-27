# 📱 Run Riddim on your iPhone

Uses a **free Apple ID**. The app keeps working for **7 days**, then iOS won't open it until you install it again from Xcode (step 6). Your data stays on the phone between reinstalls.

## One-time setup

1. **Add your Apple ID to Xcode.** Xcode → Settings (⌘,) → Accounts → **+** → Apple ID → sign in. A "Personal Team" appears.
2. **Tell the project your team.**
   ```bash
   cp Config/Local.xcconfig.example Config/Local.xcconfig
   ```
   Open `Config/Local.xcconfig` and set `DEVELOPMENT_TEAM` to your Team ID.
   Find it in Xcode → Settings → Accounts → select the team, or in the project's *Signing & Capabilities* tab after picking the team there once. (`Local.xcconfig` is git-ignored, so it never lands in the repo.)
   *Shortcut:* you can also just pick your team in **Riddim target → Signing & Capabilities → Team**. That works too, but `xcodegen generate` would reset it.
3. **Bundle ID clash?** If Xcode says the bundle identifier isn't available, uncomment the `PRODUCT_BUNDLE_IDENTIFIER` line in `Config/Local.xcconfig` and give it a unique suffix.
4. **Connect the iPhone** with a USB-C cable. Unlock it and tap **Trust This Computer**.
5. **Turn on Developer Mode** on the iPhone: Settings → Privacy & Security → **Developer Mode** → on → restart → confirm. (It only shows up after the phone has been connected to Xcode once.)

## Install

6. In Xcode, pick your iPhone in the device menu at the top, then press **▶︎ Run** (⌘R).
7. The first time, iOS blocks the app: on the iPhone go to Settings → General → **VPN & Device Management** → your Apple ID → **Trust**. Run again.
8. Enter your name and tap your first beats.

## Every 7 days

When the app stops opening, plug in the phone and press ▶︎ in Xcode again. That's it.

## Wireless (optional)

After one cable install: Xcode → Window → Devices and Simulators → select the iPhone → tick **Connect via network**. Phone and Mac need the same Wi-Fi.

## Troubleshooting

| Problem | Fix |
|:--|:--|
| "Signing for Riddim requires a development team" | Step 2 |
| "Failed to register bundle identifier" | Step 3 |
| "Could not launch… untrusted developer" | Step 7 |
| Device shows as "unavailable" / "preparing" | Keep it unlocked and wait. Xcode is copying debug symbols the first time. |
| Free account limit | A free Apple ID can have 3 sideloaded apps at a time. Delete an old one. |
