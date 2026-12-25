# Build and test the app

There is nothing to install. The compiler is part of Windows (.NET Framework 4.8, C# 5).

```powershell
powershell -ExecutionPolicy Bypass -File tools\package.ps1 -Out build\release
```

This makes `build\release\Pixoo Faces`, the same folder people download: the program, its READ ME and the starter faces.

## Where things are

| Folder | |
|---|---|
| `src` | The engine: the Pixoo, scripts, gallery, updates. No windows in here |
| `src/App` | The windows |
| `src/Maker` | The face maker's drawing engine |
| `faces` | Sources of the live faces and the art |
| `gallery` | The faces that come with this project. Made by the tools below, not by hand |
| `server` | The rules of the sharing server, as SQL for Supabase, in the order they were applied |

## Tests

In Git Bash, from the project folder. No Pixoo is needed; the tests bring their own stand-in.

```sh
sh tests/all.sh build      # first
sh tests/all.sh logic      # everything without windows
sh tests/all.sh windows    # these open the app; leave the mouse alone
sh tests/all.sh alone
```

The tests of the live faces also need Python. `python tests/face_styles.py` draws every style of every live face, also with long names and odd weather, into one sheet: `build/faces-agent/styles.png`. With `--save` it also remakes the pictures the faces ship with.

## Faces people share

`src/Community.cs` logs people in and sends, lists and approves faces. The server is a free Supabase project. The key in that file is public on purpose: what someone may do is decided by the rules in `server`, not by the app.

An owner of the project sees **Review faces** under **Get faces**, **Account**: approve, decline, remove, ban. `.github/workflows/awake.yml` asks the server something twice a week, because free projects pause when nobody uses them.

The tests never reach the real server. To try the app against it with separate settings, start it with `--data some-folder --community-from real`.

## Look after this project's own gallery

| | |
|---|---|
| `tools/gallery-check.ps1 -Zip file.zip` | Checks a face someone sent and lists what to read closely in its script |
| `tools/gallery-add.ps1 -Zip file.zip` | Checks it, asks, and adds it |
| `tools/gallery-remove.ps1 -Id name` | Takes a face down |
| `tools/gallery-seed.ps1` | Puts this project's own faces in, after changing them |

Commit and push `gallery` afterwards. That is all it takes; the app reads it from there.

## Publish a version

Change `VERSION` and `CHANGELOG.md`, push, then push a tag with the same number, such as `v1.2.0`. GitHub tests it, builds it and makes the release. Then it posts the news in the Discord server, if the project has a `DISCORD_WEBHOOK` secret.
