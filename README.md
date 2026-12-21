<img src="brand/icon-1024.png" width="92" align="right" alt="Ripcord’s parachute icon">

# Ripcord for Mac

Ripcord is a Mac menu bar app that adds a wake word and an idle timer to ChatGPT Skydive. You can say **“Hey Computer”** to start a voice session hands-free and **“Goodbye Computer”** to end it. If you forget to say goodbye, Ripcord can hang up for you.

**[Download Ripcord.dmg](https://github.com/falling-duke/ripcord/releases/latest/download/Ripcord.dmg)** · [Release notes](https://github.com/falling-duke/ripcord/releases/latest) · [Website](https://ripcordlabs.app/) · [Privacy](https://ripcordlabs.app/privacy) · [Terms](https://ripcordlabs.app/terms)

You’ll need macOS 26 or later, English on-device speech recognition and [access to Skydive in ChatGPT for Mac](https://help.openai.com/en/articles/20001745-using-skydive-on-mac-and-windows). Ripcord is free for personal and work use. Your Skydive plan and usage limits still apply.

## How do I start Skydive with “Hey Computer”?

1. Open ChatGPT on your Mac. Select **Skydive** in the sidebar and finish setup.
2. Open the signed, notarized disk image. Drag Ripcord into Applications and open it there.
3. Allow Microphone and Speech Recognition. In **System Settings → Privacy & Security → Accessibility**, enable Ripcord so it can use Skydive’s Session menu.
4. Click the parachute in the menu bar. Under **Wake word**, choose **Hey Computer**.
5. Say “Hey Computer” and wait for Skydive to start listening. Try asking, “How do I make the text on my screen bigger?”

You can pick from [eight wake phrases](Sources/Ripcord/Model.swift). If you keep the default, say “Hey Skydive” to start and “Goodbye Skydive” to finish.

## Does Skydive use my allowance while I’m quiet?

Yes. If Skydive combines six posters into a PDF and keeps listening after the file opens, [that extra time counts toward your usage](https://help.openai.com/en/articles/20001745-using-skydive-on-mac-and-windows).

Ripcord’s **Save tokens** setting is on by default. It ends a session after about 30 seconds without recognized speech or a new Skydive command. The timer only applies to sessions Ripcord starts. Say your wake word again when you have another question.

Background voices can reset the timer. A long pause can also cut a task short. Turn off **Save tokens** for longer tasks, and check Skydive before walking away. When the timer runs out, Ripcord briefly mutes your Mac to silence the closing chime. This can interrupt music or a call.

## What happens to my audio?

[Ripcord detects the wake word on your Mac](Sources/Ripcord/Ear.swift) using Apple’s speech recognizer. It doesn’t store recordings or transcripts. The orange microphone indicator stays on while Ripcord listens. Click the parachute and turn off listening to stop Ripcord from using the microphone.

Ripcord uses [macOS Accessibility](Sources/Ripcord/Accessibility.swift) to start and stop voice sessions. Its [idle timer](Sources/Ripcord/Model.swift) checks event types and timestamps in Skydive’s local task history without reading prompt text. Changes to Skydive’s menus or database can affect these features. Once a session starts, Skydive handles your requests under your agreement with OpenAI.

## Which version am I getting?

The **0.1.0 installer** uses manual updates. To update, quit Ripcord and replace it in Applications with the [latest release](https://github.com/falling-duke/ripcord/releases/latest).

The **0.1.1 development build** on `main` adds [Check for Updates](Sources/Ripcord/UpdateChecker.swift). It asks GitHub for the latest release. Daily checks are off by default. You choose when to download and install an update.

## Build from source

On a Mac with Xcode 26 or later, run these commands from the repository root.

```sh
swift test
SIGN_ID=- ./build.sh
```

The script builds a universal app for Apple silicon and Intel at `dist/Ripcord.app`. The local build uses an ad hoc signature. For the Apple-notarized build, use the download above.

## Use and sharing

Ripcord is an independent project. OpenAI doesn’t sponsor or endorse it. The source is public for inspection. Please share the [download page](https://ripcordlabs.app/). The [terms of use](https://ripcordlabs.app/terms) require written permission to rehost, redistribute or sell the app or installer, including modified copies.
