# PR Radar

PR Radar is a native macOS menu bar app for GitHub.com. Pick the repositories you want to watch, including private ones your GitHub CLI account can read.

- **On your PRs**, get alerts for new conversation comments, inline comments and replies, written reviews, and approvals.
- **On other people's PRs**, get alerts when someone mentions your `@username` in a comment or review, or requests your review. Each direct re-request counts separately.

PR Radar ignores your own activity. A review that includes an approval and a message produces one approval alert.

## Run locally

You'll need macOS 13 or later, Swift 5.9 or later from Xcode or the Command Line Tools, and a recent [GitHub CLI](https://cli.github.com/) with `gh api --slurp` support.

From the project directory, run

```sh
gh auth status --hostname github.com
./run.sh
```

If you need to sign in first, run `gh auth login --hostname github.com`. PR Radar runs read-only queries through `gh` using its active account. Keep the same account active while monitoring. The app looks for `gh` in the standard Homebrew directories and on its PATH.

The script builds and signs a local app bundle at `.build/PR Radar.app` and opens it. You can reopen the bundle directly or copy it to Applications. Quit the running app before rebuilding. Launch the bundle so macOS can associate notifications with PR Radar.

## Watch repositories

1. Click the antenna icon in the menu bar. PR Radar has no Dock icon.
2. Enter `owner/repo` or paste a GitHub repository URL and click **Add**. Monitoring starts when you add the repository. Older activity stays out of the inbox.
3. Allow notifications for banners and sounds. The inbox also works with notifications disabled.
4. Use **Repositories** to add more projects. The minus button stops monitoring a repository and clears its local activity.

The menu bar shows the unread count. Click an entry or banner to open GitHub. **Mark all read** keeps the entries in the inbox. These actions only change local read status.

## How checks work

PR Radar checks on launch and waits a minute between scans. Click the refresh button to check sooner. It reads PR timelines and inline review comments, including activity on PRs merged or closed between checks. Each repository resumes from its last successful check after sleep, downtime, or an API error. A warning icon indicates a failed check. Open **Repositories** for details.

The watchlist, check times, and latest 100 matching entries are stored in local macOS preferences. Entries include PR titles, authors of events, and links. Comment bodies are processed in memory. Private PR titles may appear in notification previews.

Mentions are matched as text, so quoted text and code can match too. Team requests, team mentions, and edits to old comments are outside the scope of the monitor. GitHub API limits and delays can affect delivery.

## Tests

Run the offline tests with `swift test`. To also exercise the GitHub reader against a repository you can access, run

```sh
RADAR_TEST_REPO=owner/repo swift test
```

The optional live test reads the last three hours of activity without changing your watchlist or posting anything to GitHub.
