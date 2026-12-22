# Ripcord adds a wake word to ChatGPT Skydive on Mac

<img src="brand/icon-1024.png" width="88" align="right" alt="Ripcord’s parachute icon">

Ripcord is a free macOS menu bar app for hands-free voice control. [Set your wake word to “Hey Computer”](https://ripcordlabs.app/skydive-wake-word) and say it to start Skydive without a keyboard shortcut. Say **“Goodbye Computer”** to end the voice session. If you forget, Ripcord’s idle timer can hang up for you.

**[Download Ripcord.dmg](https://github.com/falling-duke/ripcord/releases/latest/download/Ripcord.dmg)** · [Release notes](https://github.com/falling-duke/ripcord/releases/latest) · [Website](https://ripcordlabs.app/) · [Privacy](https://ripcordlabs.app/privacy) · [Terms](https://ripcordlabs.app/terms)

Ripcord is free for personal and work use. You’ll need macOS 26 or later, on-device speech recognition in English and [access to Skydive in ChatGPT for Mac](https://help.openai.com/en/articles/20001745-using-skydive-on-mac-and-windows). Your plan’s usage limits still apply.

## How do I start Skydive with “Hey Computer”?

1. In the ChatGPT sidebar, select **Skydive**. Finish setup and allow microphone access for voice commands.
2. Open the signed, Apple-notarized `Ripcord.dmg`. Drag Ripcord into Applications and open it there.
3. Give Ripcord access to Microphone and Speech Recognition. In **System Settings → Privacy & Security → Accessibility**, turn on Ripcord.
4. Click the parachute in the menu bar. Under **Wake word**, change **Hey Skydive** to **Hey Computer**.

Try it in Finder. Select a few images, say “Hey Computer” and wait for Skydive to start listening. Then ask, “Can you combine these into one PDF and open it?”

## Which wake words can I use?

Pick one of [eight wake phrases](Sources/Ripcord/Model.swift) in the menu bar. Ripcord listens for the selected hotword.

| Say this to start | Say this to stop |
| --- | --- |
| Hey Skydive (default), OK Skydive, Yo Skydive or Wake up Skydive | Goodbye Skydive |
| Hey Computer | Goodbye Computer |
| Hey Jarvis | Goodbye Jarvis |
| Hey Sky | Goodbye Sky |
| Hey Diver | Goodbye Diver |

## How do I stop Skydive from using credits while idle?

Say your goodbye phrase when you’re done. In the Finder example, the PDF can be open while Skydive still says “Listening.” [That time counts toward your usage](https://help.openai.com/en/articles/20001745-using-skydive-on-mac-and-windows), even in a quiet room.

**Save tokens** is on by default. It automatically ends a voice session about 30 seconds after the last recognized speech or Skydive command, whichever came later. The idle timer only applies to sessions Ripcord starts.

If you’ve used up your allowance and are paying with credits, [OpenAI’s Default rate](https://help.openai.com/en/articles/12642688-chatgpt-rate-card-for-plus-pro-and-business) is 50 credits per minute. Ten minutes of idle listening costs **500 credits**. At 30 seconds, it’s **25 credits**. Both figures exclude the task itself.

Use the [Skydive credit calculator](https://ripcordlabs.app/skydive-credits) to try a different speed or see what a longer break would cost.

Background voices can reset the timer, so check Skydive before walking away. When the timer expires, Ripcord briefly mutes your Mac to silence the closing chime. This can interrupt music or a call. For tasks with long pauses, turn off **Save tokens** so the timer won’t cut them short.

## Troubleshooting

- **“Hey Computer” doesn’t work.** Click the parachute and check the selected phrase. If Ripcord says “Paused,” turn on the switch at the top.
- **Skydive is still listening.** Click **Close Skydive** in Ripcord. Sessions you start with Skydive’s own shortcut don’t use Ripcord’s timer.
- **The orange microphone dot is still on.** Ripcord listens for your next wake word after Skydive stops. Turn off the top switch to release the microphone.

## Does Ripcord record my voice?

[Apple’s speech recognizer detects the wake word on your Mac](Sources/Ripcord/Ear.swift). Ripcord doesn’t save recordings or transcripts. Once a session starts, Skydive handles your requests under your agreement with OpenAI.

Ripcord uses [macOS Accessibility](Sources/Ripcord/Accessibility.swift) to start and stop voice sessions through Skydive’s Session menu. Its [idle timer](Sources/Ripcord/Model.swift) checks event types and timestamps in Skydive’s local task history without reading prompt text. Changes to Skydive’s menus or database can affect these features.

## Which version am I getting?

The **0.1.0 installer** uses manual updates. Quit Ripcord and replace it in Applications with the [latest release](https://github.com/falling-duke/ripcord/releases/latest).

The **0.1.1 development build** on `main` adds [Check for Updates](Sources/Ripcord/UpdateChecker.swift). Daily checks with GitHub are off by default. You choose when to download and install an update.

## Build from source

With Xcode 26 or later, run these commands from the repository root.

```sh
swift test
SIGN_ID=- ./build.sh
```

The script creates `dist/Ripcord.app` for Apple silicon and Intel with an ad hoc signature. Use the download above for the Apple-notarized build.

## Use and sharing

Ripcord is an independent project. OpenAI doesn’t sponsor or endorse it. The source is public for inspection. Please share the [download page](https://ripcordlabs.app/). The [terms of use](https://ripcordlabs.app/terms) require written permission to rehost, redistribute or sell the app or installer, including modified copies.
