<p align="center"><img src="docs/icon.png" width="88" alt="Wireless clip-on microphone with furry windscreen"></p>
<h1 align="center">MicRelay · Dictation remote for Mac</h1>
<p align="center"><strong>Tap once to dictate. Tap again to finish.</strong></p>
<p align="center"><a href="README.md">简体中文</a> · <strong>English</strong> · <a href="https://github.com/roanpy/MicRelay/releases/tag/v1.3.1">Download 1.3.1 &amp; checksum</a> · <a href="SECURITY.md">Security</a> · <a href="LICENSE">MIT</a></p>

<p align="center">macOS 14+　·　Apple Silicon &amp; Intel　·　English &amp; Simplified Chinese</p>

Use a **custom shortcut**, the floating microphone or optional double Fn to dictate in the current text field. No DJI receiver is required. With a DJI Mic Mini 2 USB receiver you can also use the transmitter’s link button.

- **Codex** uses the dictation button in your current conversation. Second-tap submission is optional and off by default.
- **Antigravity** uses macOS Dictation by default. An experimental native option is available for the desktop app. Send manually.
- **Audio input** stays under the control of macOS and the receiving app. MicRelay shows the default device in Settings without recording audio.

> **Not notarized by Apple.** macOS may block this download.

## MicRelay in action

<table>
<tr><th>Menu bar</th><th>Floating controls</th></tr>
<tr>
<td align="center"><img src="docs/menu-en.png" width="310" alt="Four menu actions"></td>
<td align="center"><img src="docs/compact.png" width="56" alt="Idle microphone"><br><br><img src="docs/panel-en.png" width="230" alt="Simulated stop control"><br><br><img src="docs/timer-en.png" width="274" alt="Simulated stop and send controls"></td>
</tr>
</table>

The preview shows the idle microphone and two simulated Codex sessions. Automatic submission is off by default.

## Floating button

- Click to dictate. Drag the microphone to move it. It snaps near screen edges and collapses after three idle seconds. To keep it expanded, turn off **Settings → Advanced → Collapse when idle**.
- The **square** requests a stop without sending. The **paper plane** appears only for a session started with the floating button when Codex submission is enabled and eligible. Each press rechecks the focused editor and toolbar. If the stop control is unavailable, finish in Codex.
- **Show floating button** only controls visibility. Uncheck **Enable voice control** to pause all MicRelay triggers, release the receiver and unregister the shortcut. Settings are retained. End any ongoing dictation in the original app.

Timing starts when the Codex dictation toolbar appears. If it remains undetected after about three seconds, check the composer and dictation button. Tracking and submission eligibility expire after five minutes. Check Codex for ongoing dictation. If the send result is uncertain, verify it there. MicRelay does not retry or issue a fallback shortcut after a failed submission.

The red dictation indicator requires a recognized Codex dictation toolbar in a session started by MicRelay. For macOS Dictation, the panel only reports the request. Panel clicks never open a new chat. Automatic submission remains off by default.

## Quick controls

| Action | Result |
| --- | --- |
| Click or right-click the menu bar microphone | See the selected receiver, status and preferences |
| ⌥ Option-click the icon | Pause or resume all triggers and leave test mode |
| ⇧ Shift-click the icon | Enter or leave button test mode. Only counts presses |
| Tap the transmitter link button | Start dictation. Tap again to finish |

The microphone adapts to the menu bar’s light or dark appearance while the status dot stays in color. Option-click and Shift-click work only on the menu bar icon. Opening its menu clears pending submission and blocks dictation triggers while the menu is open.

### Set your own shortcut

Open **Settings → General → Global shortcut** and click **Set shortcut**. Press two or more modifiers (Control, Option, Shift or Command) with a letter, digit or Space. Key labels use US physical positions. Click the shortcut again and press Delete to clear, or Esc to cancel. Reserved and unavailable shortcuts leave the previous binding intact. Some app-local bindings cannot be detected. No shortcut is assigned by default.

Use the same trigger to start and finish. Changing triggers during a tracked Codex session cancels submission. DJI test mode suspends keyboard triggers. Turning off the DJI button does not disable keyboard or floating controls. Pause voice control or quit to stop all triggers.

### Optional double Fn

macOS keeps its native shortcut by default. To let MicRelay handle double Fn instead, check other apps for conflicting shortcuts first.

1. In System Settings → Keyboard, assign Dictation a different shortcut and set a single Fn or Globe press to Do Nothing. MicRelay never edits these preferences.
2. Choose **Settings → General → Double Fn**. The app declines if macOS owns the shortcut or the preference state is unknown. It cannot detect every third-party binding.
3. Tap Fn twice by itself to trigger one action. A second pair can end dictation and may submit if Codex submission is separately enabled. Chords, holds and button test mode do not trigger this shortcut.

Turn off the MicRelay shortcut before restoring the original keyboard preferences. Physical keyboard support still needs testing across macOS versions.

## Compatibility

macOS 14+ only. The universal DMG contains arm64 and x86_64. Both test suites ran on Apple Silicon, with Rosetta for x86_64. Windows has no native build. On a PC keyboard connected to a Mac, use a custom shortcut if Fn is unavailable. Return and keypad Enter are never used to send. [Compatibility and test coverage](docs/COMPATIBILITY.md)

## Install

**Ad hoc signed. Not notarized by Apple.** macOS may block this build. Verify its origin and checksum. If blocked, review the source and build locally. Submission is off by default. Verify your setup in a non-sensitive conversation before relying on it.

Download the DMG and matching .sha256 file into the same folder. Run the following command there and check for OK. Quit and back up any previous version. Open the image, drag MicRelay to Applications and eject the image.

```sh
shasum -a 256 -c MicRelay-1.3.1-universal.dmg.sha256
```

### Build from source

Use macOS 14 or later and the Swift 6.2 toolchain. Review the source, build script and permission requirements first. These commands assume a fresh install.

```sh
git clone https://github.com/roanpy/MicRelay.git
cd MicRelay
./build.sh test
./build.sh
mkdir -p ~/Applications
test ! -e ~/Applications/MicRelay.app && ditto .build/MicRelay.app ~/Applications/MicRelay.app
open ~/Applications/MicRelay.app
```

Builds use an ad hoc signature by default and are not notarized. You can specify a stable signing identity with `SIGNING_IDENTITY`. To update, quit the app, back up the old bundle, and install the new build at the same path. macOS may require fresh permissions. To roll back, quit and restore the previous bundle.

## First use

**Without DJI**, focus a text field and click the floating microphone or use your shortcut. Grant Accessibility if requested and try again. If double Fn belongs to macOS, keep the system setting and choose another shortcut.

**With DJI**

1. Connect the USB receiver and pair the transmitter over 2.4 GHz. Select your audio input in macOS or the target app. MicRelay does not switch microphones.
2. Choose **Settings → Advanced → Test DJI button** and grant Input Monitoring. Tap the link button. The counter should increase without changing system volume. Choose **End test** to restore the previous mode.
3. Choose **Settings → General → DJI microphone button** to enable control and grant Accessibility. Reopen the app if requested. It checks for each requested permission for up to two minutes. If access or connection fails, choose **Settings → Advanced → Check access**.
4. Tap and release in your current conversation. Speak, then tap again. [Holding the button for about two seconds can start hardware pairing](https://dl.djicdn.com/downloads/MIC_MINI_2/20260421/UM/MINI2_um_en2.pdf#page=12). MicRelay ignores signals held for at least 0.8 seconds and repeats less than 0.35 seconds apart. It cannot prevent hardware pairing.

A brief ✓ indicates an action request. An ! means you should check the menu. Verify recording and delivery in the receiving app. Reopening MicRelay displays its menu. **Launch at login** controls launch at login independently of receiver control. Disabling control or quitting releases the receiver. End any ongoing dictation in the original app. To uninstall, turn off launch at login, quit, remove the app and revoke its permissions.

## Dictation and submission

<img src="docs/settings-en.png" width="332" alt="General settings">
<img src="docs/advanced-en.png" width="332" alt="Advanced settings">

Bring an app to the front and open **Settings → Advanced**. Find the app name under Dictation and display. Keep the global setting, force macOS Dictation or disable triggering in that app. Disabling triggers leaves the receiver under MicRelay control. Turn off the DJI switch to restore the original volume button. Select **Automatic** under **Default mode** to restore automatic routing.

Sleep and user session changes release the receiver and clear pending submission. MicRelay reconnects on wake using saved settings. **Settings… → Help and updates…** can open the GitHub release history in your browser. No automatic downloads or installation.

| Mode | Behavior |
| --- | --- |
| **Automatic (default)** | In the Codex desktop app (`com.openai.codex`), prefer the native dictation button. Antigravity and other apps use macOS Dictation with manual submission. |
| **macOS Dictation only** | Use macOS Dictation everywhere. Submit manually. |
| **Second tap submits in Codex** | Opt in once to request submission on the second tap in Codex. Off by default. |

For **Antigravity desktop**, bring it to the front, open **Settings → Advanced**, and choose **Native (experimental)** beside the app name in Automatic mode. Only one clearly labeled dictation button next to the focused text area qualifies. If unavailable, use the app directly or restore the default. MicRelay never sends Control-M to a terminal. For Codex, the default ⌘⇧D stop fallback is skipped if a shortcut override or unreadable configuration is detected. Arbitrary shortcuts from files are never executed.

Enable [Dictation](https://support.apple.com/guide/mac-help/mh40584/mac) in Keyboard settings. MicRelay tries the Edit menu first. It only simulates double Fn when macOS still uses that binding. Custom shortcuts, unsupported languages, permissions and some editors can affect recognition. Use ordinary editable fields only.

MicRelay never opens or switches chats. Only when starting dictation, if focus is on the page, it looks for a single recognizable composer in the current window. Click your intended text field if it cannot identify one.

- On the first tap, character count and button labels help detect an empty composer. Automatic submission requires a writable editor with a confirmed character count of zero. Even a single newline reported by the app requires manual submission.
- The second tap must occur at least 0.8 seconds and less than five minutes later. The process, window and editor must match. The adjacent toolbar must expose a dedicated dictation submit action or the exact Cancel dictation, Stop dictation and Send button group with an optional transcript visibility toggle. Only selected Chinese and English labels are supported.
- A standalone Send button never qualifies. MicRelay does not simulate Return. Opening the menu, changing apps or modes, sleep and receiver disconnection clear pending submission. Use the app's own controls if the toolbar is unrecognized.
- Accessibility cannot verify conversation identity, attachments or draft contents. Anything added during dictation may be submitted with the transcript.

## Devices, privacy and testing

The primary DJI USB ID is `2ca3:4011`. **DJI 4008 (experimental)** selects the experimental `2ca3:4008` profile. All matching receivers can be affected. Exclusive access to their consumer controls may suppress other media buttons. Only volume-up reports trigger actions. Direct Bluetooth, other vendors and battery readings are unsupported.

MicRelay does not capture audio, make background network requests, store conversations or use the clipboard. The receiving app or OS handles speech and may use online services. See [Security](SECURITY.md).

[1.3.1 release notes and verification scope](RELEASE.md) · Run `./Tools/package.sh` from a clean checkout to build and check the universal DMG.

Run `./build.sh test` for policy and isolated menu checks, then `./build.sh` to build and verify the app signature. Test unplugging, reconnecting, normal keyboard volume keys, disabling control, launch at login, permission revocation and focus changes on real hardware. Use an authorized test conversation for submission. Report device IDs, versions, steps and observed results without private data. See [contribution guidelines](AGENTS.md).

## License and credits

[MIT](LICENSE). Retain the copyright and license notices when redistributing the software or substantial portions of it. The USB receiver code adapts [MicFlow](https://github.com/Lucas-learner/MicFlow/blob/75ca29a2a9c84d8db4403dfbefaeff70bc04291f/USBReceiver.swift) under its [original MIT license](ThirdParty/MicFlow-LICENSE). Changes include exclusive access, selectable product IDs, button filtering and tests. The legacy ID comes from [Handy DJI Mic Trigger](https://github.com/drpedapati/handy-dji-mic-trigger). Independent project with no vendor affiliation.
