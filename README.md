<img src="docs/icon.png" width="88" align="right" alt="">

# Pixoo Faces

**Live scores, chats, clocks and your own pixel art on a Divoom Pixoo 64.** A free Windows app. No account, no ads.

![Five faces on a Pixoo: clock, football scores, aquarium, weather and Twitch chat](docs/faces.png)

### [Download for Windows](https://github.com/DaOrangeeee/pixoo-faces/releases/latest/download/PixooFaces.zip)

[How it works](#how-it-works) · [Install](#install) · [Get faces](#get-faces) · [Set up a live face](#set-up-a-live-face) · [Make your own](#make-your-own) · [Everyday use](#everyday-use) · [Help](#something-not-working)

## How it works

**Everything runs on your own PC.** There is no Pixoo Faces server in between.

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

**You need** a PC with Windows 10 or 11, and a Pixoo 64 that already works with the Divoom phone app. Both must be on the same Wi-Fi.

1. **[Download PixooFaces.zip](https://github.com/DaOrangeeee/pixoo-faces/releases/latest/download/PixooFaces.zip).**
2. Right-click the file and choose **Extract All**. Pick a place where it can stay, like Documents.
3. Open the new **Pixoo Faces** folder and double-click **Pixoo Faces**.
4. If Windows says it protected your PC, choose **More info**, then **Run anyway**. ([Why?](#why-does-windows-warn-me))
5. Follow the three-step tutorial. It finds your Pixoo and helps you put the first face on it.

![Step 2 of the tutorial: pick a face](docs/tutorial.png)

That's all. To have your face back every time you turn on the PC, choose **Make default** on it and turn on **Start with Windows** in the last step.

## Get faces

Open **Get faces**, pick a category and choose **Add**. The face is then under **My faces**, where **Show now** puts it on the Pixoo.

![The gallery with categories](docs/gallery.png)

| Category | Faces |
|---|---|
| **Sports** | NFL, NBA, MLB, NHL, college football, men's and women's college basketball |
| **Chat and social** | Discord, Twitch chat, YouTube live chat |
| **Time and weather** | Clock, weather |
| **Games** | Minecraft server: who's online, and a warning if it goes down |
| **Art** | Fireplace, aquarium, deep space, rainy city |

## Set up a live face

Some faces need to know something first, like your city. Their card shows **Set up**. To change it later, open the **⋯** menu on the card and choose **Set up**.

| Face | What it needs |
|---|---|
| Clock | Nothing. You can pick colors and 12 or 24 hours |
| Sports | Nothing. It shows all of today's games, or pick one team |
| Weather | Your city |
| Twitch chat | The channel's name. No Twitch account needed |
| Minecraft server | The server's address (Java Edition) |
| YouTube live chat | The channel and a free Google key. About 10 minutes |
| Discord | A free bot on a server you manage. About 10 minutes |

For YouTube and Discord, **Open the guide** in the Set up window takes you through every step.

### Get pop-ups over any face

New message? Final score? A live face can pop up for a few seconds, even while another one is showing. Open its **⋯** menu and choose **Run in background**. Under **Set up** you choose what is worth a pop-up.

## Make your own

**From a picture:** drop any PNG, JPG, BMP or GIF on the window. Square pictures of 64x64 look best.

**From scratch:** choose **Make a face**. Draw, write, place stamps, add frames to make it move, or let an effect like snow or scrolling text do that for you. Turn on **Show on Pixoo** to watch it on the real thing while you draw.

![The face maker](docs/maker.png)

**Share it:** open the **⋯** menu of your face and choose **Share with the community**. A person looks at every face before it appears in the gallery. [How sharing works](CONTRIBUTING.md)

**Can you program?** [Write a live face](docs/live-faces.md) that shows anything you can fetch.

## Everyday use

| To do this | Do this |
|---|---|
| Put a face on the Pixoo | **Show now** |
| Have it back at every start | **Make default** |
| Close the window but keep it running | Just close it. The app stays as an icon by the clock, sometimes behind the small arrow |
| Switch faces or dim the Pixoo quickly | Right-click that icon |
| Quit completely | Right-click that icon, **Quit** |
| Turn the Pixoo off at night | **Settings**, Turn the Pixoo screen off at night |
| Show a face to a friend | **⋯**, **Copy picture for sharing**, then paste it into a chat |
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
- **Gallery:** every script is read by a person before it is added, and the app checks each downloaded file against its fingerprint.
- **Check it yourself:** drop the zip on [virustotal.com](https://www.virustotal.com/gui/home/upload), which asks about 70 virus scanners. New free apps sometimes get a false alarm from one or two of them.

**Something else?** [Ask or report it here.](https://github.com/DaOrangeeee/pixoo-faces/issues)

## Privacy

No account and no tracking. The app talks to your Pixoo, to Divoom's server to find it, and to GitHub for updates and the gallery. You can turn the update check off in Settings.

Live faces ask the service they show: ESPN for scores, Open-Meteo for weather, and Twitch, YouTube, Discord or your Minecraft server if you add those. Keys you type are encrypted by Windows and stay on your PC. Sharing a face only makes a file; you send it yourself.

**Live faces are small programs.** Those in the gallery are read by a person first. Only add others from people you trust.

## For developers

[Write a live face](docs/live-faces.md) · [Build and test the app](docs/building.md) · [Share a face](CONTRIBUTING.md) · [MIT license](LICENSE)

A fan-made project, not connected to Divoom, ESPN, Discord, Twitch, YouTube, Mojang or any league or team. Those names belong to their owners.
