<div align="center">

<img src="docs/previews/cover-en.png" width="100%" alt="MicRelay · Dictation control for Mac">

# MicRelay · Dictation control for Mac

[简体中文](README.md) · **English**　·　[**Download public DMG (Beta 56)**](https://github.com/roanpy/MicRelay/releases/download/v0.9.9-beta.56/MicRelay-0.9.9-beta-build56-universal.dmg)　·　[SHA-256](https://github.com/roanpy/MicRelay/releases/download/v0.9.9-beta.56/MicRelay-0.9.9-beta-build56-universal.dmg.sha256)　·　[Release notes](https://github.com/roanpy/MicRelay/releases/tag/v0.9.9-beta.56)

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-142630?logo=apple)
![Universal](https://img.shields.io/badge/Apple_Silicon_%2B_Intel-Universal-13665d)
![Beta 68](https://img.shields.io/badge/0.9.9-Beta_68-13665d)
[![MIT](https://img.shields.io/badge/license-MIT-142630)](LICENSE)

</div>

Start with the microphone you already use. Double-tap Fn in Codex, speak, then double-tap again. A DJI transmitter, a custom shortcut or a floating button works too. **Text stays in the editor by default.** You can enable automatic submission for Codex separately.

> **Before installing**　This beta is ad hoc signed and has not been notarized by Apple. Check the source and checksum first.

**Build 68 local candidate**　Select an enabled app in **App rules** and click **Pin this app**. Double-press Fn, tap DJI once or use the target app’s shortcut to switch back. Click **Follow active** to unpin it. If focus recovery is needed, send the text manually. The Beta 56 download above does not include this new button.

[Install](#install) · [First dictation](#start) · [Microphone](#input) · [Menu and panel](#menu) · [Codex](#codex) · [Other apps](#apps) · [FAQ](#faq)

| Goal | How to start | What happens next |
| --- | --- | --- |
| Dictate a request in Codex | Focus the empty editor in your existing chat | Keep the draft, confirm before sending or choose a countdown |
| Add context while Codex is working | Choose Queue or Steer from the menu before dictating | Request a follow-up or steer the current task when available |
| Write in Notes or another editor | Enable macOS Dictation for the app | Review, edit and send manually |
| Work away from the keyboard | Connect a DJI USB receiver and tap the link button once per action | Optionally switch the system input by trigger and follow the app’s send rule |

These previews use sample settings to show two ways to finish dictation.

<p align="center"><img src="docs/previews/comparison-en.png" width="680" alt="Automatic and manual completion examples"></p>

<a id="install"></a>

## Install

Requires macOS 14 or later. The universal DMG includes Apple Silicon and Intel builds. This is a separate beta line. The [older 1.3.1 release](https://github.com/roanpy/MicRelay/releases/tag/v1.3.1) remains available. There is no Windows client.

**Ad hoc signed. Not notarized by Apple.** macOS may block the app. Download the DMG and matching checksum, then run the command below in the download directory. Stop if verification fails. If macOS blocks the app, review the source and build locally.

```sh
shasum -a 256 -c MicRelay-0.9.9-beta-build56-universal.dmg.sha256
```

Quit and back up the previous app. Open the image, drag MicRelay into Applications, eject the image and launch one copy. Settings carry over, so **check auto-send before dictating**. To roll back, quit the new copy and restore the backup.

<a id="start"></a>

## First use

1. **Grant access.** In Settings → Access & keys, enable Accessibility. Input Monitoring is only needed for DJI buttons. Choose Open settings, drag the app from the helper into the list or use + to add the running copy. Enable it, return and choose Recheck. Relaunch if needed.
2. **Choose a trigger.** Try the floating button first or enable Double Fn in General. Select Test dictation to pause automatic sending. The DJI counter only tests button presses.
3. **Try a sentence.** Focus an empty editor in an existing chat. Trigger once, wait for the waveform, speak and repeat the same gesture after the transcript settles. The waveform should disappear and the text should stay. Check your saved send preferences before ending the test.
4. **Review the target.** Choose Check setup under App rules. Access & keys also shows Codex dictation, Return and steering bindings. Checks do not start recording or send a message.

<p align="center"><img src="docs/previews/settings-en.png" width="48%" alt="General"> <img src="docs/previews/access-light-en.png" width="48%" alt="Access and shortcuts"></p>

| Trigger | Setup and use |
| --- | --- |
| Double Fn / 🌐 | In Keyboard settings set a single press to Do Nothing and assign another shortcut to Dictation. Enable double Fn in MicRelay. Tap twice, releasing fully each time. If unavailable, choose a shortcut. |
| DJI Mic Mini 2 | Connect the USB receiver and enable DJI control. Tap the link button once per action. Rapid taps may switch devices. [Holding can start pairing](https://dl.djicdn.com/downloads/MIC_MINI_2/20260421/UM/MINI2_um_en2.pdf#page=12). If volume still increases, check Input Monitoring and the receiver selection. |
| Global or per-app shortcut | In General, record at least two modifiers plus a letter, digit or Space. Override it in App rules. Delete clears a binding and Esc cancels. Some third-party conflicts may go undetected. |
| Floating control | Click the mic to start. The square only stops. Drag to the screen edge to collapse into a droplet. Click to expand, right-click for the menu or Quit. Panel and icon opacity range from 40% to 100%. |

<a id="input"></a>

## Microphone

**Switched the transmitter to your phone but left the receiver plugged into your Mac?** Choose **Settings → Controls → Input policy → By trigger**. Double Fn uses the Mac’s built-in mic by default; choose **Preferred mic…** to select an input such as Apple EarPods. Once you reconnect the transmitter, tap DJI to use the receiver again.

<p align="center"><img src="docs/previews/actions-en.png" width="550" alt="By trigger selected in Controls"></p>

| Input policy | When dictation starts |
| --- | --- |
| Follow system (default) | Keep the current input, including a headset or audio interface. |
| By trigger | Use the receiver for a DJI press and the preferred mic for double Fn, shortcuts and the floating control. The built-in mic is used when no preference is saved. |
| Prefer DJI | Use the built-in mic if no recognized DJI input is available. |
| Built-in only | Use the Mac’s mic even when a DJI button controls dictation. |

Other modes ask for confirmation. **Changes to the default input persist and can affect other apps.** Your target app may have its own input setting. A visible receiver does not confirm a transmitter link. If a required input is missing or ambiguous, or switching cannot be confirmed, dictation will not start. [Device matching and limits](docs/WORKFLOWS.md#build-50)

**Using Apple EarPods or another headset**　In **Controls → Input policy**, choose **By trigger**, open **Preferred mic…**, select the headset and save. MicRelay switches the system input at dictation start and leaves it selected afterwards. If the headset is offline, startup is blocked by default; enable **Use built-in mic when unavailable** to fall back. On reconnection, the next dictation uses the preferred device again. Changing or unplugging the input during a recording triggers the existing device-change protection and cancels automatic submission for that session. Check the target app if it overrides the system input. Only a local device UID digest and the fallback choice are saved. MicRelay does not map the inline remote.

<a id="menu"></a>

## Menu bar and floating control

**Quick app controls**　Unconfigured apps show a plus sign and disabled apps show a hand. Neither expands on hover. If the foreground app is unavailable during a switch, the panel waits and a click cannot start dictation. A lost window lock has its own prompt.

When following the foreground app, click the plus sign and choose **Enable macOS Dictation** or **Disable and mute hover**. Enabling only saves a rule. Trigger again to dictate and send manually. Right-click the floating control to disable dictation in that app. Hovering no longer expands it. Click the droplet, then the hand to change the rule. To restore native Codex dictation, select **Native (default)** in **App rules**.

With **Collapse when idle** enabled, the off-for-this-app notice starts folding about 0.55 seconds after the pointer leaves. Near either side it folds into a droplet. Elsewhere it becomes a round button. Reduce Motion skips the animation.

Select **Monochrome menu icon** to follow the menu bar appearance. Three bars move when dictation is confirmed. They indicate state without measuring audio levels. Reduce Motion keeps them still.

<p align="center"><img src="docs/previews/menu-en.gif" width="490" alt="Ready and dictating in light and dark appearances"></p>

Screenshots use example preferences. Double Fn, DJI control and auto-send default to off. Option-click the menu bar icon to pause or resume. Shift-click to toggle the DJI button counter. Shortcuts pause while Settings has focus. Hiding the floating control keeps other triggers available.

<p align="center"><img src="docs/previews/surface-en.png" width="620" alt="Opacity and edge controls"></p>

<a id="codex"></a>

## Send or steer in Codex

Open **Settings → App rules → Codex → Native (default)**. Enable auto-send here. Review important messages manually. When Codex is in front or pinned as the target, use **Busy** in the menu bar or floating control’s context menu before recording.

<p align="center"><img src="docs/previews/busy-en.png" width="250" alt="Busy action picker"></p>

| Choice | What happens after dictation |
| --- | --- |
| Auto-send off | Stops and keeps the draft. |
| Press again to send | After checks pass, repeat the original trigger within 20 seconds. |
| 5 or 10 second countdown | Starts after dictation stops and the transcript settles. Trigger again to cancel. |
| After checks | Requests one submission when the original editor, transcript and action pass all checks. |
| When busy | Manual, Queue or Steer applies to future dictation. Existing queued messages stay in place. |

<p align="center"><img src="docs/previews/codex-en.png" width="570" alt="Codex auto-send, steering and saved chat settings"></p>

<details>
<summary>Start, focus and submission safeguards</summary>

- **Start and stop.** MicRelay prefers ⌘⇧D. If remapped, it can use an explicit Dictate button. A second trigger requests a stop with Esc. If the waveform persists, use the square Stop control in Codex. Dismissing the panel or quitting MicRelay does not stop a recording in another app.
- **Missing focus.** MicRelay briefly waits for two matching editor observations in the original Codex window. A recovered start requires manual sending. If prompted to focus the editor, check that recording is inactive and click the original chat editor. Dictation never creates a new chat.
- **[Changes during review](docs/WORKFLOWS.md#build-49).** MicRelay keeps the draft if it detects an edit during review, a change of default input or loss of the active DJI receiver. Reconnecting never resends. If the editor cannot be monitored, stopping leaves submission to you.
- **Draft protection.** Start with an empty editor and no attachments. Repeat the same trigger at least 0.8 seconds later and within five minutes. Existing drafts, extra input, changing triggers, switching windows or opening the menu can block submission or end tracking. If you open and dismiss the menu during confirmed recording and the same editor still matches, repeat the trigger to stop without submitting. Accessibility cannot reliably identify all attachments or chat changes within one window.
- **One action.** After stopping, MicRelay waits up to five seconds for the recording toolbar to disappear, a text length above one to stabilize for at least 450 ms, and a unique enabled action. Normal sending requires explicit Enter-to-send and a clear binding. It uses one targeted Return. Queue and native Steer use the corresponding button. If Queue is the only action and Steer is selected, one ⌘Return is allowed only with verified Codex 26.1218.51550 or 26.1218.102019 Enter, Queue and shortcut settings. Failed checks leave the text in place. No retries.
- **Feedback.** “Requested” means the action was issued. “Editor cleared” describes local state only. If a toolbar button temporarily takes focus after steering, MicRelay keeps observing the original editor without refocusing or resending. For “Check the conversation” or “Text remains”, check the chat and queue before taking further action.

<p align="center"><img src="docs/previews/delivery-en.png" width="550" alt="How to distinguish a request, an empty editor and text remaining"></p>

</details>

<a id="apps"></a>

## DeepSeek Harness (DSH)

**macOS Dictation** works in DSH and is the recommended mode in this build. Review and send manually. Turn on Dictation in System Settings → Keyboard, then choose **App rules → DeepSeek Harness → Use macOS Dictation** in MicRelay, or import the [DSH system dictation rule](Examples/deepseek-harness.json). Focus the DSH prompt, double-press Fn or tap DJI once to start, then repeat to finish. Watch for the macOS dictation indicator to disappear. If text remains, send it manually.

**Experimental:** **Dictation buttons (beta)** includes Chinese and English native-button profiles ([native button rule](Examples/deepseek-harness-native.json)). On DSH 0.4.0-rc.2, MicRelay can locate the recording button, but live testing did not start native recording. A single press may follow macOS **Press 🌐 key to** settings. Native-button rules do not enable auto-send or steering.

## Configure another app

By default only enabled foreground apps respond. In **App rules → Add app**, select an installed app, choose **Use macOS Dictation** and enable Dictation in Keyboard settings. Browser rules apply to every site. Avoid terminals, password fields and sensitive conversations.

- For regular apps, MicRelay looks for a unique enabled Dictation command in Edit. Use system controls to finish if no clear stop command is available. You can also try experimental dictation button detection. **All apps outside Codex require manual sending**, including experimental native Antigravity dictation.
- Preview [example rules](Examples/assistants.json) and check bundle IDs before merging. Rules cannot grant send permission or overwrite shortcuts, targets or saved chats. App discovery alone does not establish live compatibility.
- With Codex pinned, one trigger can bring it forward and start dictation when a single window and its chat editor are ready. After launch or if the window is ambiguous, select the chat, focus the editor and trigger again. Apps using macOS Dictation need another trigger after switching. Pinning an app does not pin a chat or enable auto-send.
- **Controls** also lets you select a target app or lock the previous window. Window locks expire on restart and cannot distinguish chats in the same window. To revisit a specific Codex chat, save its link under App rules and open it from the menu. Check the destination before dictating.

Use [grouped rules](Examples/groups.json) to configure several apps at once. Preview the merge and read the [migration guide](docs/WORKFLOWS.md#build-42) before rolling back.

<p align="center"><img src="docs/previews/manual-light-en.png" width="48%" alt="Gemini with macOS Dictation"> <img src="docs/previews/antigravity-en.png" width="48%" alt="Experimental Antigravity rule"></p>

<a id="faq"></a>

## FAQ

| Symptom | First check |
| --- | --- |
| Double Fn does nothing | Click Done and return to an enabled app. Access & keys distinguishes configuration, monitor failure and a double tap detected this run. MicRelay makes up to five recovery attempts. If macOS Dictation still owns the gesture, try a custom shortcut. |
| The DJI button still changes volume | Check Input Monitoring, receiver model and the tap counter. Audio can work independently of button control. |
| Permissions look enabled but still fail | Click the helper to reveal the running copy. Remove any stale entry, add the correct app and relaunch. |
| Dictation stopped but text remains | Check test mode, existing drafts, trigger source and the busy action. Look in Controls → Recent activity and check the queue before sending manually. |
| How do updates work? | Settings → Check for updates lets you download and verify a new beta or open GitHub Releases. Install manually. Weekly reminders are off by default. On Beta 45, download from the release page. [Update verification](docs/WORKFLOWS.md#build-47) |

## Privacy and verification

MicRelay does not record audio, read the clipboard or store conversations. Update requests are manual by default. Optional weekly checks contact GitHub when you open Settings. Only when auto-send is enabled and the editor reports a length of one does it check locally for a newline. Target apps and macOS have their own privacy settings. Controls shows up to 15 in-memory events and lets you clear them. To uninstall, disable launch at login, quit, remove the app and revoke access.

DJI USB `2ca3:4011` is the primary receiver. `2ca3:4008` is experimental. Taking exclusive control of a consumer-control interface may affect other media keys. Disable DJI or quit to release it. Direct Bluetooth, generic headset buttons and physical Intel Macs remain unverified.

**Build 68 coverage**　Policy checks, bilingual UI tests, isolated controls and simulated flows passed. Physical buttons, switching between live apps and message delivery still need hardware testing. [Results and rerun commands](docs/COMPATIBILITY.md#build-68) · [Hardware checks](docs/WORKFLOWS.md#build-68)

In Build 50 on an Apple Silicon Mac, both double Fn and DJI Mic Mini 2 taps switched the system input, started and stopped dictation, sent messages in idle Codex chats and steered active work. Rosetta test runs showed intermittent focus loss. See [release notes](RELEASE.md), [verification](docs/COMPATIBILITY.md#build-50), [workflows](docs/WORKFLOWS.md) and [privacy](SECURITY.md).

## Build from source

Use macOS and the Swift 6.2 toolchain. Review the scripts first. The local build writes `.build/MicRelay.app`. Run `./Tools/package.sh` in a clean checkout to produce a universal DMG and checksum.

```sh
git clone https://github.com/roanpy/MicRelay.git
cd MicRelay
./build.sh test
./build.sh
./Tools/test-accessibility.sh arm64
./Tools/test-flow.sh arm64 synthetic
```

Isolated checks use synthetic controls. Read [AGENTS.md](AGENTS.md) before contributing. Report versions, device models and reproduction steps without private screenshots, conversation history or serial numbers.

Run `./Tools/preview.sh` to regenerate UI previews, menu animations and covers in `.build`. All ten app icon representations share the [Mint Mic master](Resources/MintMic.png).

## License and credits

[MIT](LICENSE). Retain the copyright and license notices when redistributing the software or substantial portions of it. The USB receiver code adapts [MicFlow](https://github.com/Lucas-learner/MicFlow/blob/75ca29a2a9c84d8db4403dfbefaeff70bc04291f/USBReceiver.swift) under its [original MIT license](ThirdParty/MicFlow-LICENSE). Changes include exclusive access, selectable product IDs, button filtering and tests. The legacy ID comes from [Handy DJI Mic Trigger](https://github.com/drpedapati/handy-dji-mic-trigger). Independent project with no vendor affiliation.
