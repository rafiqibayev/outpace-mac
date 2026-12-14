# Outpace for Mac

**Turn the grind into a loading bar.** A native macOS version of the Outpace work tracker.

Most habit trackers only track *input*. Outpace tracks two things every day:

- **Input:** how many hours you worked (e.g. "Deep Work").
- **Output:** whether you shipped something (e.g. "Published a YouTube video").

Every work day fills in a square and moves the bar toward your next ship. When you ship, the square lights up in your accent color and a new build starts.

## Download

Go to **[Releases](../../releases/latest)** and download **Outpace.dmg**. Open it and drag Outpace into Applications.

On first launch macOS blocks the app because it isn't notarized by Apple. Open **System Settings → Privacy & Security**, scroll down, click **Open Anyway**, and confirm. You only do this once.

Requires macOS 14 (Sonoma) or newer. Runs natively on Apple Silicon and Intel.

## What's in it

- **Year grid:** GitHub-style calendar, Monday to Sunday, with today highlighted.
  - **Goal view:** black = goal met, gray = worked but under goal, accent = shipped.
  - **Intensity view:** shade scales with hours (1×, 2×, 3×, 4× your daily goal).
- **Day editor:** click any day. Use **↑/↓** to change hours by 0.5, **Space** to mark it shipped, add a note ("what did you ship?"), and press **↩** to save.
- **Stats:** goal-met days, outputs shipped, total hours for the year.
- **Next ship bar:** hours logged since your last ship, compared with your average build.
- **Trajectory chart:** daily, weekly, or build (hours accumulated until each ship).
- **Menu bar:** see today's hours, add or remove hours, and mark today as shipped without opening the window (can be turned off in Settings).
- **Six accent colors, plus light, dark, and system appearance.**
- **Import / export:** JSON in the same format as the web app, so you can move your data over. Use the web app's export (copied to the clipboard), then in Outpace choose **File → Import from Clipboard**.

## Your data

Everything stays on your Mac in `~/Library/Application Support/Outpace/outpace-data.json`. A daily backup goes into `Backups/` next to it, and the last 14 days are kept. No accounts, no cloud.

## Keyboard shortcuts

| Key | Action |
| --- | --- |
| Space / ↩ | Log today |
| ← / → | Previous / next year |
| T | Change accent color |
| G | Toggle goal / intensity view |
| ⇧I / ⇧E | Import from file / copy data to clipboard |
| ⌘L | Log today (from anywhere) |
| ? | Show all shortcuts |

## How it's built

SwiftUI + Swift Charts, packaged with Swift Package Manager. GitHub Actions builds the app on every push to `main` and publishes a new release with the `.dmg`. See `.github/workflows/build.yml` and `scripts/build-app.sh`.
