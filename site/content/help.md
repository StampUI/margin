## The basics

### What is Margin for Mac?

Margin for Mac is a free, open source menu bar app. Click the clock in the menu bar and a side panel opens with your tasks, today's calendar, what is left of your AI limits, and your week. Everything it stores stays on your Mac.

### Is it free?

Yes. It is MIT licensed, with no paid plan and no account.

### Which Macs does it run on?

Any Mac with macOS {{macos}} or later. The build script makes an app for the Mac you build it on.

### Does it replace Notification Center?

No. It only takes a plain click on the clock. Shift-click the clock and Notification Center opens as before. You can turn the clock click off in Margin's settings.

### Can I open it without the clock?

Yes. Press Option+Shift+Space, or turn on "Hover over the clock". Neither needs a permission.

### Does it work with Google Calendar or Outlook?

Yes, if the account is in Apple's Calendar app. Margin shows the calendars your Mac already has. It cannot create or change events. For that it opens Calendar.

### Does it work with Apple Reminders and the iPhone?

Reminders that are due show under Today, and you can complete them there. There is no Margin app for iPhone. If you turn on the sync, your tasks also live in a Reminders list named Margin, so you can see them and add new ones on the phone. Steps stay on the Mac.

### Do I need Claude Code or Codex?

No. Tasks, calendar, focus timer and the rest work without them. You can hide the AI sections in settings.

## Install

### How do I install Margin?

[Download Margin.dmg](https://github.com/StampUI/margin/releases/latest/download/Margin.dmg), open it and drag Margin to Applications. It works on Apple silicon and Intel.

### Can I build it myself?

Yes. You need Xcode 16 or later, the full app and not only the Command Line Tools.

```sh
git clone https://github.com/StampUI/margin.git
cd margin
./scripts/build-app.sh --install
```

The script builds the app, copies it to Applications and opens it.

### Is it safe to open?

The download is signed and notarized: Apple scanned it for malware, and macOS checks that nobody changed it. The first time, macOS asks if you want to open an app from the internet. A copy you build yourself is not notarized.

### How do I update it?

Margin does it with you. Once a day it looks for a new version, and the panel shows one line when there is one. You see what is new and decide when to install. To look right now, open settings and press Check now. Your tasks and settings stay.

Version 0.1.0 could not do this yet. If you still have it, [download Margin](https://github.com/StampUI/margin/releases/latest/download/Margin.dmg) once more and replace the one in Applications.

If you built it yourself, run `git pull` and the script again. macOS may then ask for Accessibility again: remove Margin from the Accessibility list and add it back.

## Permissions

### Which permissions does Margin ask for?

None of them is needed to start. Each one has its own Allow button.

| Permission | What it is for | Without it |
| --- | --- | --- |
| Accessibility | Taking the click on the clock, and parking text | Open Margin with the shortcut or by hovering |
| Calendars | Events in Today and Calendar | Today shows no events, Calendar only your tasks |
| Reminders | Due reminders, and the iPhone sync | Tasks still work |
| Notifications | Telling you when an agent or a focus timer is done | No banner |

### Why Accessibility?

macOS asks for it before any app may take over a click. Margin looks at left clicks only, to see if they land on the clock. It does not read what you type, except the text you park yourself.

### The clock still opens Notification Center. What now?

Open System Settings, Privacy & Security, Accessibility, and check that Margin is on. If you just rebuilt it, remove it from the list and add it back. While an app is full screen, Margin leaves the clock alone.

## Privacy

### Does Margin send my data anywhere?

No. It has no server, no analytics and no account. Its only network request is a look at GitHub once a day for a new version, which sends nothing about you. You can turn it off in settings. To read your AI limits it starts the `claude`, `codex` and `agy` tools you installed, and those talk to their own makers under your own login.

### What does it read on my Mac?

- Your calendar and reminders, if you allow it.
- Claude Code's settings file, for your email, plan, recent folders and limits. It never reads a token or password.
- Claude Code and Codex session logs, to count steps per hour.
- Which app is in front, to show your week. You can turn this off.
- Which apps use the microphone, by name only, to blur the panel during a call. You can turn this off.
- When the display was on, from macOS's own log.

The full list is in [PRIVACY.md](https://github.com/StampUI/margin/blob/main/PRIVACY.md).

### Can people see my tasks when I share my screen?

You can blur the whole panel, one section or one row. By default the panel also blurs by itself when a call app or a browser starts using the microphone. That part needs macOS 14.2. The number of tasks and meetings stays visible.

### Where is my data?

In JSON files in `~/Library/Application Support/Margin`. Settings has a "Show in Finder" button.

## Remove

### How do I remove Margin?

1. In Margin's settings, turn off "Open at login".
2. Right-click the Margin icon in the menu bar and choose Quit Margin. The clock works as before from that moment.
3. Move Margin from Applications to the Trash.
4. To delete your data too, delete the folder `~/Library/Application Support/Margin`.
5. To delete the settings, run `defaults delete com.stampui.margin` in Terminal.

If you used the iPhone sync, the Reminders list named Margin stays. Delete it in Reminders if you no longer want it.
