<p align="center"><img src="docs/icon.png" width="88" alt="Wireless clip-on microphone with furry windscreen"></p>
<h1 align="center">MicRelay · Dictation remote for Mac</h1>
<p align="center"><strong>Tap once to dictate. Tap again to finish.</strong></p>
<p align="center"><a href="README.md">简体中文</a> · <strong>English</strong> · <a href="https://github.com/roanpy/MicRelay/releases/tag/v0.9.4-beta.29">Download 0.9.4 Beta 29 &amp; checksum</a> · <a href="SECURITY.md">Security</a> · <a href="LICENSE">MIT</a></p>

<p align="center">macOS 14+　·　Apple Silicon &amp; Intel　·　English &amp; Simplified Chinese</p>

**0.9.4 Beta · Build 29** is a prerelease. [1.3.1 remains available](https://github.com/roanpy/MicRelay/releases/tag/v1.3.1). This build is not notarized by Apple. Quit and back up the previous copy first. Settings carry over and permissions may need renewal.

## 0.9.7 Beta · Build 35 (source preview)

The download above and the instructions below this section refer to Build 29. This candidate uses the same local preferences. Back up and quit the previous copy before switching. macOS may require permission again.

- **Find apps** in App rules → Add app. The directory shows locally matched assistants, writing tools, messengers, browsers and developer tools. Use Browse other apps for anything else. Choose Use macOS Dictation to set a rule for that app. This does not change system permissions or turn on Dictation in macOS.
- **Dictate** after enabling Dictation in Keyboard settings. Focus an editable field and trigger with Fn, DJI, a shortcut or the floating button. MicRelay prefers one explicit, enabled Edit menu command. Use the system controls to finish when no clear stop action is available. Review and send manually. Browser rules apply across sites. Avoid embedded terminals.
- **Import rules** with the [four-assistant example](Examples/assistants.json). Review the bundle IDs before merging. Detection does not establish live compatibility. See [coverage](docs/COMPATIBILITY.md#build-35).
- **Request feedback** shows the action sent to Codex once. “Editor cleared” describes the local editor only. “Clear unknown” means you should check the conversation and queue first. MicRelay never retries. If text remains, review it before sending manually.
- **Control target** shows the active app when Settings opened or your fixed target. “Fn / DJI” means both triggers are configured. Check Controls for permissions and receiver availability. Click the floating control when an app is off to review rules or target settings.
- All three settings pages share aligned controls. Find Recent activity beside Devices and access. On either screen edge, Stop stays on the side closest to the original microphone.
- **General** summarizes the configured trigger, target and send policy. Click the target or policy to adjust it. The opacity slider now affects the floating microphone and edge droplet (40–100%, default 88%). Text backgrounds retain at least 70% opacity. Recording controls remain clear. Click the droplet to expand without starting dictation. Right-click for the menu.
- **App rules** shows only the selected app’s capabilities. Choose default native Codex to manage auto-send, timing, busy mode and the saved chat. Antigravity and generic apps keep manual send. App shortcuts only change the trigger. Import and export rules here. Preview additions and updates before merging. Rules cannot grant send permission.
- **Controls** holds target and window selection, stop-only testing, receiver and permissions. The alternate steering shortcut requires a verified Codex version and matching settings.
- **Settings** can stay open. Dictation triggers pause while Settings has focus. Return to the target app to use them. Fn and DJI can stop each other's dictation in the same editor. Switching triggers always leaves submission to you.
- **Controls** also shows up to 15 recent events in memory, with a Clear action and optional DJI sounds (off by default). A possible default input mismatch on DJI activation shows a reminder. MicRelay leaves your microphone selection unchanged.
- macOS 26+ uses native glass with a compatibility layout on older systems. The floating artwork uses vector highlights. No desktop capture. Intel remains a compatibility target. [Windows feasibility and optional HID probe](docs/COMPATIBILITY.md#build-30).

## Choose the app and action

| Goal | Setting |
| --- | --- |
| Send only while Codex is idle | Enable Codex auto-send in General. Set the busy action to Manual |
| Add guidance while Codex is working | Right-click the floating button before dictating and choose Steer. Existing drafts require manual submission |
| Dictate in other apps | Advanced → Add app → macOS Dictation. Optionally set an App shortcut. Send manually |
| Return to a conversation | Actions → Saved Codex chat. Save a local chat link, open it from the menu and verify the destination before dictating |

Preview and merge the [system dictation example](Examples/system.json) under Actions → Import app rules. It sets Notes and TextEdit to system dictation while preserving existing Codex settings. Review both app rules before merging.

## Test the controls

Start with **Settings → Actions → Test without sending until quit**. Dictation still runs in the selected app. For a button counter with no dictation, use the separate DJI test in Advanced.

| Goal | Setting |
| --- | --- |
| Follow the active editor | Leave **Follow active app** selected and enable apps in Advanced |
| Reach Codex from other apps | Select Codex as the target. Enabled triggers now work across apps. A cold launch only opens the app. Select an editor and trigger again |
| Pick one of several windows | Open settings from that window and choose **Lock previous window**. Re-lock after quitting or closing it. The chat inside the window can still change |
| Review before submitting | Leave test mode, enable Codex auto-send in General and select **Press again to send**. Repeat the same trigger within 20 seconds of the prompt or keep the draft |
| Leave time for corrections | Choose a 5- or 10-second countdown. Timing starts after stop and stability checks. Trigger again to cancel and keep the text. The menu bar shows time remaining |
| Minimize delay | Choose **After checks**. Existing opt-ins without a timing preference retain this behavior. New installations start with sending disabled and default to confirmation upon first opt-in |

![Target and timing settings](docs/previews/actions-en.png)

Both native presets offer **Button · Manual send**. Codex still stops via Esc. Antigravity uses the identified controls. Import or export explicit app rules in Actions. The [manual example](Examples/manual.json) selects button mode for Codex. Remove that Codex rule in Advanced to test submission. Rule files never set triggers, hardware, window locks, fixed targets or auto-send permissions.

Use a **custom shortcut**, the floating microphone or optional double Fn to dictate in the current text field. No DJI receiver is required. With a DJI Mic Mini 2 USB receiver you can also use the transmitter’s link button.

- **Codex** prefers ⌘⇧D after checking the current composer’s dictation button. Submission after stopping is optional and off by default.
- **Antigravity** is inactive until enabled. Choose macOS Dictation to opt in. An experimental native option is available for the desktop app. Send manually.
- **Audio input** stays under the control of macOS and the receiving app. MicRelay shows the default device in Settings without recording audio.

> **Not notarized by Apple.** macOS may block this download.

[Workflow and validation plan (Chinese)](docs/WORKFLOWS.md) · Recognized standalone terminals block dictation triggers.

[Candidate interaction preview](docs/previews/comparison-en.png)

## MicRelay in action

<img src="docs/previews/clip-mic.png" width="76" align="left" alt="Floating microphone control">

**Settings → Advanced → Panel opacity** adjusts the background from 70% to 100% (default 88%). Text and controls stay clear. macOS Reduce Transparency keeps the background opaque.

<br clear="left">

<table>
<tr><th>Menu bar</th><th>Floating controls</th></tr>
<tr>
<td align="center"><img src="docs/menu-en.png" width="310" alt="Four menu actions"></td>
<td align="center"><img src="docs/compact.png" width="44" alt="Idle microphone"> &nbsp; <img src="docs/edge.png" width="14" alt="Edge handle"><br><br><img src="docs/panel-en.png" width="230" alt="Simulated stop control"><br><br><img src="docs/timer-en.png" width="274" alt="Simulated stop and send controls"></td>
</tr>
</table>

The preview shows the idle microphone and two simulated Codex sessions. Automatic submission is off by default.

## Floating button

- Click to dictate. Hover for the settings gear. Right-click or Control-click for the menu and Quit. Drag to the left or right edge and move away to tuck the microphone into a small handle. Hover to reveal it or click the handle for settings. To keep it expanded, turn off **Settings → Advanced → Collapse when idle**.
- The **square** requests a stop without sending. The **paper plane** appears only for a session started with the floating button when Codex submission is enabled and eligible. Each press rechecks the focused editor and toolbar. If the stop control is unavailable, finish in Codex.
- **Show floating button** only controls visibility. Uncheck **Enable voice control** to pause all MicRelay triggers, release the receiver and unregister the shortcut. Settings are retained. End any ongoing dictation in the original app.

If a short DJI tap still raises volume, check **Advanced → Input Monitoring**. If macOS shows it enabled but the app reports no access, reveal the running copy from the menu, remove only the old MicRelay entry in Input Monitoring, add this copy and reopen. Test with one short tap. A double tap may switch devices and holding may start pairing.

Follow the prompt to repeat the same trigger. **Stop only** means you need to review and send manually. If a blank line is indistinguishable from a one-character draft, review and send manually. Only a verified normal Send uses one Return targeted to the original Codex process.

The timer starts when the dictation toolbar or a unique Stop dictation button appears next to the composer. A stop-only session cannot submit. After about three seconds without confirmation, the panel stays open. The × dismisses an unconfirmed recording notice. During review it cancels submission. Tracking and submission eligibility expire after five minutes. Check Codex for ongoing dictation. If the send result is uncertain, verify it there. MicRelay does not retry or issue a fallback shortcut after a failed submission.

The red dictation indicator requires a recognized recording control in a session started by MicRelay. For macOS Dictation, the panel only reports the request. Panel clicks never open a new chat. Automatic submission remains off by default.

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

### Per-app controls

<img src="docs/previews/busy-en.png" width="274" alt="Manual, Queue and Steer while Codex is busy">

- **App shortcut** — Select and enable an app in **Settings → Advanced**, then record its trigger. Follow mode registers only the current app’s shortcut. A fixed target uses its own shortcut across apps. Delete restores inheritance. Remove rule also clears the override. Double Fn and single DJI taps still work.
- **Codex busy** — With native Codex dictation and auto-send enabled, click the menu bar icon or right-click the floating button to select Manual, Queue or Steer for future dictation. This leaves idle sends and existing queued messages alone. Test mode hides the picker. Set it before dictation. Opening the menu cancels pending automatic submission.
- **Saved Codex chat** — In **Settings → Actions**, enter a local chat UUID or `codex://threads/UUID`. Open it from the menu and check the chat before triggering dictation. Window locks, another fixed app or disabled native Codex routing hide this action. Select the chat manually if the link fails. App shortcuts and chat IDs stay local and are excluded from rule exports.

Other apps support custom triggers with manual submission. If recalling Codex requires recovering an editor from page focus, that session also requires manual submission.

### Optional double Fn

macOS keeps its native shortcut by default. To let MicRelay handle double Fn instead, check other apps for conflicting shortcuts first.

1. In System Settings → Keyboard, assign Dictation a different shortcut and set a single Fn or Globe press to Do Nothing. MicRelay never edits these preferences.
2. Choose **Settings → General → Double Fn**. The app declines if macOS owns the shortcut or the preference state is unknown. It cannot detect every third-party binding.
3. Tap Fn twice by itself to trigger one action. A second pair can end dictation and may submit if Codex submission is separately enabled. Chords, holds and button test mode do not trigger this shortcut.

Turn off the MicRelay shortcut before restoring the original keyboard preferences. Physical keyboard support still needs testing across macOS versions.

## Compatibility

macOS 14+ only. The universal DMG contains arm64 and x86_64. Both test suites ran on Apple Silicon, with Rosetta for x86_64. Windows has no native build. On a PC keyboard connected to a Mac, use a custom shortcut if Fn is unavailable. Keypad Enter is never used. [Compatibility and test coverage](docs/COMPATIBILITY.md)

## Install

**Ad hoc signed. Not notarized by Apple.** macOS may block this build. Verify its origin and checksum. If blocked, review the source and build locally. Submission is off by default. Verify your setup in a non-sensitive conversation before relying on it.

Download the DMG and matching .sha256 file into the same folder. Run the following command there and check for OK. Quit and back up any previous version. Open the image, drag MicRelay to Applications and eject the image.

```sh
shasum -a 256 -c MicRelay-0.9.4-beta-build29-universal.dmg.sha256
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
3. Choose **Settings → General → DJI microphone button** to enable control and grant Accessibility. Reopen the app if requested. MicRelay checks for each requested permission for up to two minutes. Right-click the microphone and choose **Allow Accessibility…** to open the privacy pane. Approve MicRelay yourself. If missing, add the running app with the plus button. On macOS 27.3 or later, try Choose Apps with Codex alone first. The current global trust check may not recognize app-specific grants. **Settings → Advanced** shows both permissions and links to each pane.
4. Tap and release in your current conversation. Speak, then tap again. [Holding the button for about two seconds can start hardware pairing](https://dl.djicdn.com/downloads/MIC_MINI_2/20260421/UM/MINI2_um_en2.pdf#page=12). MicRelay ignores signals held for at least 0.8 seconds and repeats less than 0.35 seconds apart. It cannot prevent hardware pairing.

A brief ✓ indicates an action request. An ! means you should check the menu. Verify recording and delivery in the receiving app. Reopening MicRelay displays its menu. **Launch at login** controls launch at login independently of receiver control. Disabling control or quitting releases the receiver. End any ongoing dictation in the original app. To uninstall, turn off launch at login, quit, remove the app and revoke its permissions.

## Dictation and submission

The screenshots use sample preferences. Auto-send and busy actions apply only to default native Codex dictation. An app shortcut triggers MicRelay and cannot inject arbitrary keys into another app.

<img src="docs/settings-en.png" width="332" alt="General settings">
<img src="docs/previews/rules-en.png" width="426" alt="Example macOS Dictation rule for Writer">

1. Open **Settings → Advanced → App rules**. Choose a preset, a saved app or the previously active app. **Add app…** also accepts a Mac application that is not running. Selecting an app neither launches it nor changes its rules.
2. Choose **macOS Dictation** for normal editable fields. For apps with native dictation, try **Dictation buttons (beta)**. This mode needs one enabled Start or Stop dictation button with a recognized English or Chinese label near the focused editor. It never sends a shortcut or Return. Use the app directly if the control cannot be identified.
3. Use the same double Fn, single DJI tap, custom shortcut or floating button to start and stop. Review and send manually. **Disabled** blocks the selected app. **Remove rule** restores the default. Rules stay local and match bundle identifiers. Browser rules apply across sites.

**Enabled apps only** is the default, with Codex initially enabled. **Automatic** allows other unconfigured apps to use system dictation. **macOS Dictation only** overrides native modes. Explicit blocks still apply. In follow mode, outside the enabled apps MicRelay releases its shortcut and DJI controls except during device tests.

Sleep and user session changes release the receiver and clear pending submission. MicRelay reconnects on wake using saved settings. **Settings… → Help and updates…** can open the GitHub release history in your browser. No automatic downloads or installation.

| Mode | Behavior |
| --- | --- |
| **Automatic (all apps)** | In the Codex desktop app (`com.openai.codex`), prefer ⌘⇧D to start dictation. Antigravity and other apps use macOS Dictation with manual submission. |
| **macOS Dictation only** | Use macOS Dictation everywhere. Submit manually. |
| **Auto-send after dictation in Codex** | Opt in once to request submission on the second tap in Codex. Off by default. |

Under **Settings → General**, **Queue or Steer** defaults to Manual. Choose Queue to use a matching button. Steer uses an explicit Steer button. If only Queue is available, Steer can instead issue one targeted ⌘Return on Codex desktop 26.1218.51550 with verified Enter and Queue settings and no detected shortcut conflict. Unknown settings leave the text for manual review. The floating panel follows the system appearance. A normal Send button follows Codex defaults. MicRelay never changes those defaults or promotes a previously queued message. Use the same trigger to start and stop.

Extra physical key presses or clicks during recording block auto-send. Check the original window after switching apps or opening a dialog. The editor must appear empty for at least 250 ms before the panel reports a reset.

**Reading the panel.** “Not sent” means a check blocked submission. “Steer requested” or “Send requested” means the action was issued. If you see “Check chat first”, verify the conversation before trying again. MicRelay never retries. During review, × cancels the pending submission.

**Live coverage.** On Codex desktop 26.1218.51550, Build 29 passed one start/stop-only, idle send and busy steering test per trigger (double Fn and single DJI taps). The conversation received each of the four messages once. The DJI button does not determine the audio input. Longer runs, additional apps and other versions need separate testing. [Verification scope](docs/COMPATIBILITY.md)

For **Antigravity desktop**, choose **Settings → Advanced → Antigravity → Native (experimental)**. Use the same trigger twice in a chat input. A unique, enabled dictation control must be present. MicRelay targets Control-M to that process only if the control explicitly advertises it and a single ordinary Send action is nearby. Otherwise it invokes the recognized dictation control once. No fallback after dispatch. Check the original window if stop is unconfirmed. Send manually even if Codex submission is enabled. Live testing is pending. [App shortcuts](https://antigravity.google/docs/features/#voice-transcription)

For Codex, a shortcut override or unreadable configuration selects the dictation button for starting. Each start uses a single method. Arbitrary shortcuts from files are never executed.

Enable [Dictation](https://support.apple.com/guide/mac-help/mh40584/mac) in Keyboard settings. MicRelay tries the Edit menu first. It only simulates double Fn when macOS still uses that binding. Custom shortcuts, unsupported languages, permissions and some editors can affect recognition. Use ordinary editable fields only.

Dictation triggers never create chats. A separate menu command can request a new chat in the active native preset when its File menu exposes one unique enabled action. Otherwise create it manually. At startup of a dictation session, page focus allows a search for a unique composer in the current window. Later, if focus moves to an ancestor of the original editor, only that same editor can regain focus. Click your intended text field if it cannot identify one.

- On the first tap, character count and button labels help detect an empty composer. Auto-submit requires a writable empty editor with a single Dictate control. No specific voice chat label is required. A single explicitly disabled Send is allowed. Active Send, Queue, Steer and recognized attachment removal controls block submission. Only if its length is one, MicRelay checks that single character locally for LF or CR without storing or uploading it. Other characters and unknown values require manual submission.
- The second tap must occur at least 0.8 seconds and less than five minutes later. The process, window and editor must match. The adjacent toolbar must expose a dedicated dictation submit action or the exact Cancel dictation, Stop dictation and Send (or Queue or Steer) button group with an optional transcript visibility toggle. Only selected Chinese and English labels are supported.
- MicRelay sends Escape once to Codex and waits up to five seconds. It requires the same editable composer, the dictation start control back, no recording toolbar, a count above one stable for 450 ms, and one enabled, permitted send action. Confirmation and countdown modes keep checking the editor, count and button before acting. Normal Send uses one targeted Return. Busy actions use the matching button or the guarded Steer shortcut described above. No retries. Opening the menu, changing apps or modes and sleep clear pending submission. Receiver disconnection cancels a receiver-triggered submission. Use the app's own controls if the toolbar is unrecognized.
- Accessibility cannot verify conversation identity, attachments or draft contents. Anything added during dictation may be submitted with the transcript.

## Devices, privacy and testing

Use `./Tools/test-flow.sh arm64 synthetic` and `./Tools/test-flow.sh x86_64 synthetic` for isolated flows. They use synthetic AppKit controls in a child process. Live client delivery and physical trigger tests are separate.

The primary DJI USB ID is `2ca3:4011`. **DJI 4008 (experimental)** selects the experimental `2ca3:4008` profile. All matching receivers can be affected. Exclusive access to their consumer controls may suppress other media buttons. Only volume-up reports trigger actions. Direct Bluetooth, other vendors and battery readings are unsupported.

MicRelay does not capture audio, make background network requests, store conversations or use the clipboard. The receiving app or OS handles speech and may use online services. See [Security](SECURITY.md).

[0.9.4 Beta 29 release notes and verification scope](RELEASE.md) · Run `./Tools/package.sh` from a clean checkout to build and check the universal DMG.

Run `./build.sh test` for policy and isolated menu checks, then `./build.sh` to build and verify the app signature. Test unplugging, reconnecting, normal keyboard volume keys, disabling control, launch at login, permission revocation and focus changes on real hardware. Use an authorized test conversation for submission. Report device IDs, versions, steps and observed results without private data. See [contribution guidelines](AGENTS.md).

## License and credits

[MIT](LICENSE). Retain the copyright and license notices when redistributing the software or substantial portions of it. The USB receiver code adapts [MicFlow](https://github.com/Lucas-learner/MicFlow/blob/75ca29a2a9c84d8db4403dfbefaeff70bc04291f/USBReceiver.swift) under its [original MIT license](ThirdParty/MicFlow-LICENSE). Changes include exclusive access, selectable product IDs, button filtering and tests. The legacy ID comes from [Handy DJI Mic Trigger](https://github.com/drpedapati/handy-dji-mic-trigger). Independent project with no vendor affiliation.
