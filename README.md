# Ripcord for Mac

Give ChatGPT Skydive a wake word. Say “Hey Computer” to start a voice session, then tell Skydive what you want it to do. If you forget to say goodbye, Ripcord can hang up for you.

**[Download Ripcord.dmg](https://github.com/falling-duke/ripcord/releases/latest/download/Ripcord.dmg)** · [Release notes](https://github.com/falling-duke/ripcord/releases/latest) · [Terms](https://joeyrus.com/terms/ripcord) · [Privacy](https://joeyrus.com/work/ripcord#privacy)

Ripcord is free for personal and work use. You’ll need macOS 26 or later, English on-device speech recognition and access to Skydive in the ChatGPT Mac app. Your Skydive usage limits and charges still apply.

## Set it up

1. Open Skydive once from ChatGPT.
2. Open the signed, notarized disk image, drag Ripcord into Applications and launch it there.
3. Allow Microphone and Speech Recognition. In System Settings → Privacy & Security → Accessibility, enable Ripcord so it can use Skydive’s Session menu.
4. Click the parachute in the menu bar. The default wake word is “Hey Skydive.” To use “Hey Computer,” select it under **Wake word**. Say “Goodbye Computer” to end the session.

## When does it hang up?

With **Save tokens** on, Ripcord waits about 30 seconds after the last recognized speech or Skydive command. The timer only applies to sessions started by the wake word. Background speech can reset it and long pauses can end a task early. Check Skydive’s status before you leave.

## Updates

The download above always points to the latest stable release. To update, quit Ripcord, open the new disk image, and replace your copy in Applications.

This repository distributes the Mac installer. The app’s source code is private. Please share the release link. Rehosting, redistribution and resale require written permission under the [terms of use](https://joeyrus.com/terms/ripcord).

Ripcord is an independent project. OpenAI doesn’t sponsor or endorse it.
