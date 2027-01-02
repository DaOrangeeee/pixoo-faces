<div align="center">

<img src="docs/icon.png" width="160" alt="The Pixoo Faces icon: a smiling face made of glowing squares">

# Pixoo Faces

**Live scores, chats, clocks and your own pixel art on a Divoom Pixoo 64.**<br>A free Windows app. No ads, and no account needed.

[![Latest version](https://img.shields.io/github/v/release/DaOrangeeee/pixoo-faces?label=version&color=ffc03a)](https://github.com/DaOrangeeee/pixoo-faces/releases/latest) [![Stars](https://img.shields.io/github/stars/DaOrangeeee/pixoo-faces?label=stars&color=ffc03a)](https://github.com/DaOrangeeee/pixoo-faces/stargazers) [![Discord](https://img.shields.io/badge/Discord-join-5865F2?logo=discord&logoColor=white)](https://discord.gg/GNHTNJZ9vy) [![License: MIT](https://img.shields.io/badge/license-MIT-ffc03a)](LICENSE)

</div>

![Five faces on a Pixoo: clock, football scores, aquarium, weather and Twitch chat](docs/faces.png)

### [Download for Windows](https://github.com/DaOrangeeee/pixoo-faces/releases/latest/download/PixooFaces.zip)

Don't have a Pixoo 64 yet? [See it on Amazon](https://www.amazon.com/dp/B09H3YWPCH).

[How it works](#how-it-works) · [Install](#install) · [Get faces](#get-faces) · [Set up a live face](#set-up-a-live-face) · [Make your own](#make-your-own) · [Share it](#share-your-faces) · [Everyday use](#everyday-use) · [Help](#something-not-working) · [Discord](https://discord.gg/GNHTNJZ9vy)

## How it works

**Everything runs on your own PC.** Your live faces go straight from the service they show to your PC, and from there to your Pixoo.

```mermaid
flowchart LR
    A["Scores, chat, weather..."] -->|internet| B["Your PC<br/>a small script draws the picture"]
    B -->|your Wi-Fi| C["Your Pixoo 64"]
```

1. A live face is a small script in your **Faces** folder. When you choose the face, your PC runs that script quietly in the background, without a window.
2. The script asks the service it shows, such as ESPN or Twitch, and draws a 64x64 picture.
3. The app sends the picture over your Wi-Fi to the Pixoo.

What that means for you:

- **You decide what runs.** A script starts only when you show its face, make it the default or allow it in the background. It ends when you switch faces or quit.
- **You can read every script.** Open the **⋯** menu of a face and choose **Open file location**.
- **The PC has to be on** for live faces to change. When it's off, the Pixoo keeps the last picture.
- Pictures and animations have no script at all.

## Install

**You need** a PC with Windows 10 or 11, and a [Pixoo 64](https://www.amazon.com/dp/B09H3YWPCH) that already works with the Divoom phone app. Both must be on the same Wi-Fi.

1. **[Download PixooFaces.zip](https://github.com/DaOrangeeee/pixoo-faces/releases/latest/download/PixooFaces.zip).**
2. Right-click the file and choose **Extract All**. Pick a place where it can stay, like Documents.
3. Open the new **Pixoo Faces** folder and double-click **Pixoo Faces**.
4. If Windows says it protected your PC, choose **More info**, then **Run anyway**. ([Why?](#why-does-windows-warn-me))
5. Follow the three-step tutorial. It finds your Pixoo and helps you put the first face on it.

![Step 2 of the tutorial: pick a face](docs/tutorial.png)

That's all. To have your face back every time you turn on the PC, choose **Make default** on it and turn on **Start with Windows** in the last step.

## Get faces

Open **Get faces**, pick a category and choose **Add**. The face is then under **My faces**, where **Show now** puts it on the Pixoo.

![Some of the useful faces](docs/useful.png)

![Night scenes and more useful faces](docs/useful-2.png)

![Games, a tiny world, pets and more](docs/useful-3.png)

Some faces have buttons right under the preview: count points, check off tasks, feed your pet or pause the timer.

![Buttons under the preview](docs/buttons.png)

![The gallery with categories](docs/gallery.png)

| Category | Faces |
|---|---|
| **Sports** | NFL, NBA, MLB, NHL, college football, men's and women's college basketball, standings, game day countdown |
| **Chat and social** | Discord, Twitch chat, YouTube live chat, who's live on Twitch, YouTube subscribers, Discord members |
| **Time and weather** | Clock, world clock, calendar, countdown, reminders, day counter, time flies, year in pixels, tiny world, weather, weather warnings, air and sun, moon and sun |
| **Games** | Pixel pet, scoreboard, Minecraft server, Steam players, free games of the week |
| **Other** | To-do list, focus timer, drink water, smart home, now playing, PC monitor, internet check, planes above, earthquakes, on this day, headlines, crypto and stock prices, exchange rates, GitHub stats, next rocket launch, space station |
| **Art** | Games that play themselves, old screensavers, pixel art club, campfire, night train, lighthouse, cat at the window, snowy cabin, night drive, northern lights, planets, a fireplace, an aquarium and more |

Faces from the community appear here too, with their maker's name. A person looks at each one before it is added. Something wrong with one? Open its **⋯** menu and choose **Report this face**.

## Set up a live face

Some faces need to know something first, like your city. Their card shows **Set up**. To change it later, open the **⋯** menu on the card and choose **Set up**.

| Face | What it needs |
|---|---|
| Clock | Nothing. You can pick colors and 12 or 24 hours |
| Sports | Nothing. It shows all of today's games, or pick one team |
| Tiny world, weather, weather warnings, air and sun, moon and sun, planes above, world clock | Your city |
| Countdown, day counter, reminders | The date, or what to remember |
| Pixel pet, scoreboard, to-do list, year in pixels, focus timer, drink water, time flies, now playing, PC monitor, internet check, headlines, crypto prices, exchange rates, on this day, earthquakes, free games, rocket launch, space station | Nothing |
| Steam players, GitHub stats, Discord members | The game, the project or an invite link |
| Smart home | The address of Home Assistant and a key from it |
| Pixel art club | A free key from makapix.club |
| Standings, game day | Your league or team |
| Who's live | The names of the streamers. No Twitch account needed |
| Calendar | The private link of your Google, Outlook or Apple calendar. About 2 minutes |
| Stock prices | Your symbols and a free Finnhub key. About 3 minutes |
| Twitch chat | The channel's name. No Twitch account needed |
| Minecraft server | The server's address (Java Edition) |
| YouTube live chat, YouTube subscribers | The channel and a free Google key. About 10 minutes |
| Discord | A free bot on a server you manage. About 10 minutes |

For the faces that need a link, key or bot, **Open the guide** in the Set up window takes you through every step.

### Pick a style

Most live faces come in several looks.

![Styles of the live faces](docs/styles.png)

Open **Set up** on a face, click the look you like and choose **Save**.

<img src="docs/set-up.png" width="380" alt="Choosing a style for the clock">

### Get pop-ups over any face

New message? Final score? A live face can pop up for a few seconds, even while another one is showing. Open its **⋯** menu and choose **Run in background**. Under **Set up** you choose what is worth a pop-up.

## Make your own

**From a picture:** drop any PNG, JPG, BMP or GIF on the window. Square pictures of 64x64 look best.

**From scratch:** choose **Make a face**. Draw, write, place stamps, add frames to make it move, or let an effect like snow or scrolling text do that for you. Turn on **Show on Pixoo** to watch it on the real thing while you draw.

![The face maker](docs/maker.png)

**Can you program?** [Write a live face](docs/live-faces.md) that shows anything you can fetch.

## Share your faces

![Logging in and sharing a face](docs/share.png)

1. Under **My faces**, open the **⋯** menu of your face and choose **Share with the community**.
2. Log in with **GitHub**, **Discord** or **Google**. Your browser opens for that, and the app never sees your password.
3. Give your face a name and a nickname, then choose **Share**.

A person looks at it first. After that, everyone finds it under **Get faces**. Under **Get faces**, **Account** you see what became of your faces, take one back, or delete your account.

You only need an account for sharing and reporting. [What gets in](CONTRIBUTING.md)

## Everyday use

| To do this | Do this |
|---|---|
| Put a face on the Pixoo | **Show now** |
| Have it back at every start | **Make default** |
| Close the window but keep it running | Just close it. The app stays as an icon by the clock, sometimes behind the small arrow |
| Switch faces or dim the Pixoo quickly | Right-click that icon |
| Quit completely | Right-click that icon, **Quit** |
| Fix white that looks blue on the Pixoo | **Settings**, **Color calibration**, **Calibrate**. It takes about a minute |
| Turn the Pixoo off at night | **Settings**, Turn the Pixoo screen off at night |
| Show a face to a friend | **⋯**, **Copy picture for sharing**, then paste it into a chat |
| See what became of a face you shared | **Get faces**, **Account** |
| See the tutorial again | **Settings**, **Show the tutorial** |

**Updates:** the app looks for a new version at every start and tells you. Nothing is installed until you choose **Update and restart**. Your faces and settings stay.

Live faces only change while the PC is on and the app is running.

## Something not working?

**The Pixoo isn't found**
1. Is it on, and does it show a picture?
2. Are the PC and the Pixoo on the same Wi-Fi? A guest network won't work.
3. Open the Divoom phone app once, then choose **Check again**.
4. Still nothing? Look up the Pixoo's address in your router's app and type it under **Settings**.

**A face says it has a problem.** The message says what to do. It often clears by itself, for example when the internet comes back.

**I used the Divoom app and my face is gone.** Choose **Show again** on its card.

**I want Divoom's own faces back.** Quit Pixoo Faces, then pick a face in the Divoom app.

**I want to remove the app.** Turn off **Start with Windows** in Settings, quit, and delete the folder.

### Why does Windows warn me?

Windows warns about apps without a paid certificate, and this one is free. The code is all here for anyone to read, GitHub builds the download from it, and every version is [scanned](#is-it-safe) before it goes out. Some PCs with Smart App Control turned on don't offer **Run anyway**; the app can't run there.

### Is it safe?

- **Virus scan:** GitHub scans every version with Microsoft Defender before publishing it. If anything is found, it isn't published. The result and the file's fingerprint (SHA-256) are in the [release notes](https://github.com/DaOrangeeee/pixoo-faces/releases/latest).
- **Code scan:** GitHub's CodeQL looks through the app's code for security holes after every change.
- **Gallery:** a person looks at every face and its script before it is added, and the app checks each download against its fingerprint.
- **Check it yourself:** drop the zip on [virustotal.com](https://www.virustotal.com/gui/home/upload), which asks about 70 virus scanners. New free apps sometimes get a false alarm from one or two of them.

**Something else, or an idea?** [Join the Discord](https://discord.gg/GNHTNJZ9vy) to ask questions and suggest new faces, or [report it here](https://github.com/DaOrangeeee/pixoo-faces/issues).

**Everything working?** If you like Pixoo Faces, give it a ⭐ with the **Star** button at the top of this page. It helps other Pixoo owners find it.

## Privacy

No tracking and no ads. The app talks to your Pixoo, to Divoom's server to find it, to GitHub for updates and the gallery, and to the sharing server for faces from the community. A live face also asks the service it shows, like a weather, news or sports site, and only while you use it. Like any website, those servers see your internet address. You can turn the update check off in Settings.

Live faces ask the service they show: ESPN for scores, Open-Meteo for weather, and Twitch, YouTube, Discord or your Minecraft server if you add those. Keys you type are encrypted by Windows and stay on your PC. They are never part of a face you share.

### If you log in

Logging in is optional, and only for sharing and reporting faces. The sharing server then keeps:

- **From GitHub, Discord or Google:** your account number there, name, email address and the address of your profile picture. This is only used to recognize you when you log in. The app asks for nothing else and can't see or do anything in that account.
- **From you:** your nickname, the faces you share, and reports you send.

Other people see your shared faces with the nickname you typed, and never your real name or email address. The owner of this project can see all of it, to look after the gallery. Nothing is sold or used for ads. The data is stored by [Supabase](https://supabase.com/privacy) in the United States.

**Deleting it:** **Get faces**, **Account**, **Delete account** removes your account and every face you shared. If someone was banned, their account number and the reason are kept, so that the ban keeps working.

Questions? Write to [pixoo-faces@googlegroups.com](mailto:pixoo-faces@googlegroups.com).

### Live faces are programs

They are small, but they can do what any program can. Those in the gallery are read by a person first. Only add others from people you trust.

## For developers

[Write a live face](docs/live-faces.md) · [Build and test the app](docs/building.md) · [Share a face](CONTRIBUTING.md) · [MIT license](LICENSE)

A fan-made project, not connected to Divoom, ESPN, Discord, Twitch, YouTube, Mojang or any league or team. Those names belong to their owners.
