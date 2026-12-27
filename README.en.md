<p align="center"><img src="docs/icon.png" width="88" alt="Wireless clip-on microphone with a windscreen"></p>
<h1 align="center">MicRelay · Dictation remote for Mac</h1>
<p align="center"><strong>Tap to talk. Tap again to finish. Each app has its own send policy.</strong></p>
<p align="center"><a href="README.md">简体中文</a> · <strong>English</strong> · <a href="https://github.com/roanpy/MicRelay/releases/tag/v0.9.9-beta.38">Download 0.9.9 Beta 38 &amp; checksum</a> · <a href="SECURITY.md">Privacy</a> · <a href="LICENSE">MIT</a></p>

MicRelay is a macOS menu bar app. Control dictation in the current editor with a double tap of Fn, a DJI transmitter, a shortcut or a floating microphone. **No external mic required.** Your app or macOS handles audio and transcription.

<p align="center"><img src="docs/previews/comparison-en.png" width="680" alt="Build 38 simulated panels for automatic sending and manual review"></p>

## Install

Requires macOS 14 or later. The universal DMG includes Apple Silicon and Intel builds. This is a separate beta line. The [older 1.3.1 release](https://github.com/roanpy/MicRelay/releases/tag/v1.3.1) remains available. There is no Windows client.

**Ad hoc signed. Not notarized by Apple.** macOS may block the app. Download the DMG and matching checksum, then run the command below in the download directory. Stop if verification fails. If macOS blocks the app, review the source and build locally.

```sh
shasum -a 256 -c MicRelay-0.9.9-beta-build38-universal.dmg.sha256
```

Quit and back up the previous app. Open the image, drag MicRelay into Applications, eject the image and launch one copy. Settings carry over, so **check auto-send before dictating**. To roll back, quit the new copy and restore the backup.

## First use

1. Open **Settings → Controls**. Allow Accessibility under Privacy & Security. DJI button control also needs Input Monitoring. If the toggles are on but access is still denied, remove the stale entry, add the current copy and relaunch. Audio input and button control are independent.
2. Choose a trigger in **General**. Start with **Controls → Test without sending until quit**. Click an empty editor in the current chat. Speak, wait for the text to settle and repeat the gesture. Check that the waveform disappears and the text stays. Turn off test mode when finished. Quitting also ends this mode.
3. Open **App rules**, choose the target and select **Check setup**. Review shortcuts, permissions, the receiver and submission requirements. This check never launches an app, records or sends.

| Trigger | Setup and use |
| --- | --- |
| Double Fn / 🌐 | In Keyboard settings set a single press to Do Nothing and assign another shortcut to Dictation. Enable double Fn in MicRelay. Tap twice, releasing fully each time. If unavailable, choose a shortcut. |
| DJI Mic Mini 2 | Connect the USB receiver and enable DJI control. Tap the link button once per action. Rapid taps may switch devices. [Holding can start pairing](https://dl.djicdn.com/downloads/MIC_MINI_2/20260421/UM/MINI2_um_en2.pdf#page=12). If volume still increases, check Input Monitoring and the receiver selection. |
| Global or per-app shortcut | In General, record at least two modifiers plus a letter, digit or Space. Override it in App rules. Delete clears a binding and Esc cancels. Some third-party conflicts may go undetected. |
| Floating control | Click the mic to start. The square only stops. Drag to the screen edge to collapse into a droplet. Click to expand, right-click for the menu or Quit. Panel and icon opacity range from 40% to 100%. |

<p align="center"><img src="docs/previews/settings-en.png" width="48%" alt="General settings and triggers"> <img src="docs/previews/actions-en.png" width="48%" alt="Target, test mode, receiver and permissions"></p>

Screenshots use example preferences. Double Fn, DJI control and auto-send default to off. Option-click the menu bar icon to pause or resume. Shift-click to toggle the DJI button counter. Shortcuts pause while Settings has focus. Hiding the floating control keeps other triggers available.

## Send or steer in Codex

Open **Settings → App rules → Codex → Native (default)**. Enable auto-send here. Review important messages manually. Before recording, change the busy action from the menu bar or the floating control’s context menu.

| Choice | What happens after dictation |
| --- | --- |
| Auto-send off | Stops and keeps the draft. |
| Press again to send | After checks pass, repeat the original trigger within 20 seconds. |
| 5 or 10 second countdown | Starts after dictation stops and the transcript settles. Trigger again to cancel. |
| After checks | Requests one submission when the original editor, transcript and action pass all checks. |
| When busy | Manual, Queue or Steer applies to future dictation. Existing queued messages stay in place. |

<p align="center"><img src="docs/previews/codex-en.png" width="570" alt="Codex auto-send, steering and saved chat settings"></p>

- **Start and stop.** MicRelay prefers ⌘⇧D. If remapped, it can use an explicit Dictate button. A second trigger requests a stop with Esc. If the waveform persists, use the square Stop control in Codex. Dismissing the panel or quitting MicRelay does not stop a recording in another app.
- **Missing focus.** Build 38 briefly waits for two matching editor observations in the original Codex window. A recovered start requires manual sending. If prompted to focus the editor, check that recording is inactive and click the original chat editor. Dictation never creates a new chat.
- **Draft protection.** Start with an empty editor and no attachments. Repeat the same trigger at least 0.8 seconds later and within five minutes. Existing drafts, extra input, changing triggers, switching windows or opening the menu can block submission or end tracking. Accessibility cannot reliably identify all attachments or chat changes within one window.
- **One action.** After stopping, MicRelay waits up to five seconds for the recording toolbar to disappear, a text length above one to stabilize for at least 450 ms, and a unique enabled action. Normal sending requires explicit Enter-to-send and a clear binding. It uses one targeted Return. Queue and native Steer use the corresponding button. If Queue is the only action and Steer is selected, one ⌘Return is allowed only with verified Codex 26.1218.51550 Enter, Queue and shortcut settings. Failed checks leave the text in place. No retries.
- **Feedback.** “Requested” means the action was issued. “Editor cleared” describes local state only. If a toolbar button temporarily takes focus after steering, MicRelay keeps observing the original editor without refocusing or resending. For “Check the conversation” or “Text remains”, check the chat and queue before taking further action.

<p align="center"><img src="docs/previews/delivery-en.png" width="550" alt="How to distinguish a request, an empty editor and text remaining"></p>

## Configure another app

By default only enabled foreground apps respond. In **App rules → Add app**, select an installed app, choose **Use macOS Dictation** and enable Dictation in Keyboard settings. Browser rules apply to every site. Avoid terminals, password fields and sensitive conversations.

- For regular apps, MicRelay looks for a unique enabled Dictation command in Edit. Use system controls to finish if no clear stop command is available. You can also try experimental dictation button detection. **All apps outside Codex require manual sending**, including experimental native Antigravity dictation.
- Preview [example rules](Examples/assistants.json) and check bundle IDs before merging. Rules cannot grant send permission or overwrite shortcuts, targets or saved chats. App discovery alone does not establish live compatibility.
- In **Controls**, pin an app or lock the previous window. A pinned target can be recalled from other apps. After launch, select a chat before triggering again. Window locks expire on restart and cannot distinguish chats in the same window. Save a local chat link under Codex rules to open it separately from the menu. Confirm the destination before dictating.

<p align="center"><img src="docs/previews/manual-light-en.png" width="530" alt="Gemini as an example of a manual macOS Dictation rule"></p>

## Privacy and verification

MicRelay does not record audio, read the clipboard, store conversations or connect to the network in the background. Only when auto-send is enabled and the editor reports a length of one does it check locally for a newline. Target apps and macOS have their own privacy settings. Controls shows up to 15 in-memory events and lets you clear them. To uninstall, disable launch at login, quit, remove the app and revoke access.

DJI USB `2ca3:4011` is the primary receiver. `2ca3:4008` is experimental. Taking exclusive control of a consumer-control interface may affect other media keys. Disable DJI or quit to release it. Direct Bluetooth, generic headset buttons and physical Intel Macs remain unverified.

Build 37 passed start/stop, idle send and busy steering with Fn and DJI on Codex desktop 26.1218.51550. Each of the four submissions arrived once. **Build 38 still needs live hardware verification.** See [release notes](RELEASE.md), [test coverage](docs/COMPATIBILITY.md#build-38), [workflow notes](docs/WORKFLOWS.md) and [privacy details](SECURITY.md).

## Build from source

Use macOS and the Swift 6.2 toolchain. Review the scripts first. The local build writes `.build/MicRelay.app`. Run `./Tools/package.sh` in a clean checkout to produce a universal DMG and checksum.

```sh
git clone --branch v0.9.9-beta.38 https://github.com/roanpy/MicRelay.git
cd MicRelay
./build.sh test
./build.sh
./Tools/test-accessibility.sh arm64
./Tools/test-flow.sh arm64 synthetic
```

Isolated checks use synthetic controls. Read [AGENTS.md](AGENTS.md) before contributing. Report versions, device models and reproduction steps without private screenshots, conversation history or serial numbers.

## License and credits

[MIT](LICENSE). Retain the copyright and license notices when redistributing the software or substantial portions of it. The USB receiver code adapts [MicFlow](https://github.com/Lucas-learner/MicFlow/blob/75ca29a2a9c84d8db4403dfbefaeff70bc04291f/USBReceiver.swift) under its [original MIT license](ThirdParty/MicFlow-LICENSE). Changes include exclusive access, selectable product IDs, button filtering and tests. The legacy ID comes from [Handy DJI Mic Trigger](https://github.com/drpedapati/handy-dji-mic-trigger). Independent project with no vendor affiliation.
