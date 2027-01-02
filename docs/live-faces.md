# Write a live face

A live face is a folder with a small script that draws a 64x64 picture. PowerShell is part of every Windows PC, so there is nothing to install.

## A clock in two minutes

Make a folder `Faces\my-clock` with these two files:

`face.json`
```json
{ "name": "My clock", "script": "clock.ps1", "every": 10 }
```

`clock.ps1`
```powershell
Add-Type -AssemblyName System.Drawing
$b = New-Object Drawing.Bitmap 64, 64
$g = [Drawing.Graphics]::FromImage($b)
$g.DrawString((Get-Date -Format 'HH:mm'), (New-Object Drawing.Font 'Arial', 14), [Drawing.Brushes]::Orange, 2, 20)
$b.Save($env:FACE_OUTPUT)
```

Choose **Open folder** in the app to get to your Faces folder. The face appears by itself as soon as both files are saved.

## face.json

The clock above uses the shortest form. A fuller one:

```json
{
  "name": "Weather",
  "description": "Today's weather for home",
  "script": "weather.ps1",
  "every": 600,
  "preview": "preview.png"
}
```

| Field | |
|---|---|
| `name`, `description` | Shown in the app |
| `category` | `Sports`, `Chat and social`, `Time and weather`, `Games`, `Art` or `Other` |
| `picture` *or* `script` | A picture or GIF, or a program: `.ps1`, `.bat`, `.cmd`, `.exe`, or `.py` (needs Python) |
| `every` | Seconds between runs. Leave it out if the script keeps itself running |
| `preview` | Picture for the grid until the script has run |
| `alertSeconds` | How long its alerts stay on, 1 to 60. Normally 8 |
| `settings` | What people can choose under **Set up**, see below |
| `keys` | Names of private keys it needs, like `["DISCORD_TOKEN"]`, or objects with `name`, `label` and `help` |
| `guide` | A `.txt` file with setup steps |

## What the script does

The script never talks to the Pixoo. It saves a picture to the path in the `FACE_OUTPUT` environment variable and the app sends it. It can print `problem: no internet` to show a message in the app, and `ok` to clear it. If it crashes, the app restarts it with growing waits.

For larger examples with live data, look in [faces](../faces).

## Let people choose

```json
"settings": [
  { "name": "CITY", "label": "City", "type": "text", "required": true },
  { "name": "UNITS", "label": "Units", "type": "choice", "default": "f",
    "options": [ { "value": "f", "label": "Fahrenheit" }, { "value": "c", "label": "Celsius" } ] }
]
```

`type` is `text`, `choice`, `number` or `switch`. The script gets each one as an environment variable: `FACE_SET_CITY`, `FACE_SET_UNITS`. A switch is `1` or `0`. A long list of options can sit in its own file: `"options": "teams.json"`.

An option can also have a picture from the face's folder. **Set up** then shows the choices as pictures, which suits different looks of a face:

```json
{ "value": "flip", "label": "Flip cards", "picture": "styles/flip.png" }
```

## Buttons under the preview

Up to eight buttons appear in the app while the face is on:

```json
"live": true,
"buttons": [
  { "label": "{NAME1}", "add": "POINTS1" },
  { "label": "Milk", "flip": "MILK" },
  { "label": "New game", "set": { "POINTS1": "0" } },
  { "label": "Feed", "press": "FEED" }
]
```

- `add` counts a `number` setting up and down. `by` changes the step.
- `flip` turns a `switch` setting on and off.
- `set` gives settings new values.
- `press` only tells the script, by name.

A name in braces shows the value of that setting. The button is hidden while it is empty.

Without `live`, the app starts the script again after a change. With `"live": true` it keeps running and reads the file in `FACE_LIVE` when that changes. The file is not there until the first press:

```json
{ "settings": { "POINTS1": "3" }, "presses": [ { "n": 1, "name": "FEED" } ] }
```

`n` counts up, so the script knows which presses are new.

## Alerts: pop up over any face

For messages, scores or reminders:

1. Choose **Run in background** in the face's **⋯** menu. The script then runs whenever the app does.
2. When something happens, the script saves a 64x64 picture with a new name in the folder from `FACE_ALERTS`:

   ```powershell
   $b.Save("$env:FACE_ALERTS\$([guid]::NewGuid()).png")
   ```

It covers the current face for a few seconds, then the face comes back. Several alerts take turns. Alerts are skipped while the Pixoo is off or its screen is off.

## Private keys

Never put passwords or tokens in a face's files. List their names in `keys`, then choose **Set up** on the face and type them. Windows encrypts them for your account on that PC, and only that face's script receives them, as environment variables.

## Only add scripts you trust

A script can do anything a program on your PC can. The app runs one only after you pick that face, make it the default or allow it in the background.

## Share it

Open the **⋯** menu of your face and choose **Share with the community**. See [how sharing works](../CONTRIBUTING.md) for what gets in.
