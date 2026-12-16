# Google Play screenshots

Five phone screenshots per language (English and Hebrew), taken on a real phone with
[Maestro](https://maestro.dev), then framed with a caption at 1080 × 1920:

| # | Screen | Caption (en) |
|---|---|---|
| 01 | Share screen after sharing a link into Fwd:Me | Save from any app |
| 02 | Library, grid view | Sorted for you |
| 03 | A scrap: summary, category, comments | The gist at a glance |
| 04 | Search by meaning | Find it by meaning |
| 05 | Boards | Group it your way |

Captions are in `captions.json`, demo content in `demo.json`.

## Where it runs

- **On the Linux VM (no phone):** an Android emulator (Pixel 7, Android 15, 1080 × 2400).
  One-time: `store/screenshots/setup-emulator.sh` (Java, Android SDK in `~/android-sdk`, the
  `fwdme` emulator, Maestro in `~/.maestro`). It needs `/dev/kvm`: on Google Cloud, turn on nested
  virtualization for the VM (Intel machine types such as N4, not E2):
  `gcloud compute instances export VM --zone=ZONE --destination=vm.yaml`, add
  `advancedMachineFeatures: {enableNestedVirtualization: true}`, then
  `gcloud compute instances update-from-file VM --zone=ZONE --source=vm.yaml --most-disruptive-allowed-action=RESTART`.
  `capture.sh` starts the emulator when no phone is connected and stops it afterwards; it signs in
  to the demo account by itself. Install or update the app with `APK=path/to/build.apk`
  (a preview build's `.apk` from EAS).
- **On a real phone over USB:** `adb`, Java 17+, Maestro 2.7 or newer (older versions can't type
  Hebrew), Node and pnpm on that computer. USB debugging on, a current Fwd:Me build installed.
  The flows tap the sign-in fields by position for a 1080 × 2400 screen, so sign in to the demo
  account on the phone yourself first.

**Demo account:** an account just for this, for example `demo@fwdme.click`. The same account can be
the Play review login. **Every run deletes all of its scraps and boards.**

## Taking the screenshots

From `apps/app`:

```sh
DEMO_EMAIL=demo@fwdme.click DEMO_PASSWORD=… store/screenshots/capture.sh        # he, then en
DEMO_EMAIL=… DEMO_PASSWORD=… store/screenshots/capture.sh en                      # one language
APK=~/android-sdk/apks/fwdme.apk DEMO_EMAIL=… DEMO_PASSWORD=… store/screenshots/capture.sh  # install first
```

For each language this:

1. resets the demo account and fills it from `demo.json`, with comments and board names in that
   language. The profile language is set too, so the app opens in it (`seed.ts`). It waits until
   every link is organized, and names any link the worker couldn't read, so you can swap it.
2. turns on Android's status bar demo mode (12:00, full battery, no notifications),
3. drives the app through `flows/capture.yaml` (library, scrap, search, boards),
4. shares `demo.json`'s `share` link into the app from the home screen and catches the
   "Saved to Fwd:Me" screen. It closes itself 4 seconds after saving, too fast for Maestro on the
   emulator, so the script takes screenshots back to back and `pick-share-frame.cjs` keeps the
   one that shows it.

Raw screenshots land in `store/screenshots/raw/<lang>/` (gitignored). If Docker is installed,
`capture.sh` frames them right away (next section).

## Framing

From `apps/app`, in the Playwright container (any machine with Docker; copy `raw/` over if needed):

```sh
docker run --rm -u $(id -u):$(id -g) -e HOME=/tmp -v "$PWD/../..":/repo -w /repo/apps/app \
  mcr.microsoft.com/playwright:v1.64.1-noble node scripts/frame-screenshots.mjs
```

This writes `store/out/screenshots/<lang>/NN-name.png` (1080 × 1920, no alpha), ready for Play Console →
Main store listing → Phone screenshots. Upload the Hebrew set under the Hebrew translation of the listing.
To change a caption, edit `captions.json` and rerun the framing only. To change the look, edit
`store/screenshot-frame.html`.
