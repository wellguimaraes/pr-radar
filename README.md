# PR Radar

PR Radar tracks GitHub pull requests from your macOS menu bar. You can watch any repository your GitHub CLI account can read, including private ones.

- **On your PRs**, get alerts for conversation comments, inline comments and replies, written reviews, and approvals.
- **On other people's PRs**, get alerts when someone mentions your `@username` in a comment or review, requests your review, or requests it again.

PR Radar ignores your own activity. An approval with a message produces one approval alert.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/events-dark.png">
    <img src="docs/screenshots/events-light.png" width="360" alt="Events tab with three unread events across an approval, a review request, and a mention">
  </picture>
  &nbsp;
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/pull-requests-dark.png">
    <img src="docs/screenshots/pull-requests-light.png" width="360" alt="Pull Requests tab with two stacked PRs, a merged PR ready to archive, and a draft">
  </picture>
</p>
<p align="center"><em>All screenshots use fictional accounts, repositories, and pull requests.</em></p>

## Install

PR Radar runs on Apple Silicon and Intel Macs with macOS 13 or later.

1. Install a recent [GitHub CLI](https://cli.github.com/) with `gh api --slurp` support. Sign in with `gh auth login --hostname github.com` or check your active account with `gh auth status`.
2. Download the signed and notarized `.dmg` from the [latest GitHub release](https://github.com/wellguimaraes/pr-radar/releases/latest).
3. Open the disk image, drag **PR Radar** to **Applications**, and launch it. Look for the radar icon in the menu bar. PR Radar has no Dock icon.

To update, quit PR Radar with the power button in its panel, then replace the app in Applications. Your watchlist and inbox stay on your Mac.

## Watch repositories

1. Click the radar icon. The first time you open the panel, you'll see **Repositories**. Later, use the folder icon in the footer to return here.
2. Browse **All** or search by account, repository name, or `owner/repo`. Accounts and repositories are sorted alphabetically. Click an account to collapse it, or use the reload button to refresh the list.
3. Click a repository to select it. If it's missing, paste its GitHub URL or enter `owner/repo` and click **Add**.
4. Review your choices under **Selected** and click **Save**. Allow notifications for banners and a short chime. The bell in the footer sends a test notification.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/repositories-dark.png">
    <img src="docs/screenshots/repositories-light.png" width="360" alt="Repositories grouped by account, with four selected and the Save button enabled">
  </picture>
</p>

**Events** starts collecting activity when you save a repository. On the first check, **Pull Requests** also shows your open PRs and those merged in the past week. It's normal for this tab to have cards while Events is still empty.

Unchecking a repository and saving clears its local events, PR list, and archive. It leaves the repository and your GitHub notification settings unchanged.

## Events and pull requests

### Events

Repeated events of the same type from the same person share a row on each PR. If someone leaves three comments, you'll see one row and three unread events. Clicking the row opens the newest comment on GitHub and marks all three as read in PR Radar.

The menu bar and the Events badge both count individual unread events. **Mark all read** keeps the entries in your inbox. Clicking a macOS notification opens the individual event. If banners or sound are disabled, use **Open Settings** in the panel. The inbox still works with notifications off.

### Pull Requests

This tab shows PRs you authored, are assigned to, have been asked to review, or have reviewed. PRs with inbox activity appear at the top, ordered by their newest event. Remaining PRs follow in order of their last GitHub update.

Each card shows your role, the PR author when it's someone else, and the current status. The review decision applies to the whole PR. Click the title to open the PR on GitHub.

**Stacked PRs** share one card in both tabs. When one PR targets another PR's branch in the same repository, the base PR appears first, with a dashed divider between them. The most recent visible activity determines where the stack appears. PRs that simply target the same default branch stay separate. If GitHub retargets a PR after a merge, the grouping follows the new branch relationship. Ambiguous matches stay separate.

Merged PRs stay in the list until you click **Archive**. Choose **Archived** and then **Restore** to bring one back. Archiving also hides the PR's events from **Events** and the unread count. Restoring it brings them back. GitHub is untouched, and new activity on an archived PR still sends a notification. PRs closed without merging drop off the list.

## How checks work

PR Radar runs read-only queries through the active `gh` account on GitHub.com. Keep the same account active while monitoring. The app looks for `gh` in the standard Homebrew directories and on its PATH.

PR Radar checks on launch and waits a minute between scans. The time beside refresh shows when the least recently checked repository last had a successful event scan. Click refresh to check sooner. If a check fails, click the warning to see details in **Repositories**.

PR Radar reads PR timelines and inline review comments, including activity on PRs merged or closed between checks. Each repository resumes from its last successful check after sleep, downtime, or an API error.

The watchlist, PR list and archive, check times, and latest 100 matching events are stored in local macOS preferences. Entries include PR titles, authors of events, and links. Comment bodies are processed in memory. Private PR titles may appear in notification previews.

Mentions are matched as text, so quoted text and code can match too. Team requests, team mentions, and edits to old comments are outside the scope of the monitor. GitHub API limits and delays can affect delivery.

## Run locally

In addition to the requirements above, you'll need Swift 5.9 or later from Xcode or the Command Line Tools. From the project directory, run

```sh
gh auth status --hostname github.com
./run.sh
```

The script builds and signs a local app bundle at `.build/PR Radar.app` and opens it. You can reopen the bundle directly or copy it to Applications. Before rebuilding, quit PR Radar using the power button in the footer or press ⌘Q with the panel open. Launch the bundle so macOS can associate notifications with PR Radar.

## Tests

Run the offline tests with `swift test`. To also exercise the GitHub reader against a repository you can access, run

```sh
RADAR_TEST_REPO=owner/repo swift test
```

Set `RADAR_EXPECT_LISTED=1` to also require the test repository to appear in the picker. The optional live test lists accessible repositories, checks your PRs, and reads the last three hours of activity without changing your watchlist or posting anything to GitHub.

## Icons

The app bundles [Lucide icons](https://github.com/lucide-icons/lucide/tree/bc51ac0a163097ffa144d17a99bde0e8c145f7fa/icons) as SVGs. See the [Lucide and Feather licenses](Resources/Lucide-LICENSE.txt).

## Release a build

Use a clean checkout on macOS with Xcode and an unlocked signing keychain. Set `CSC_NAME` to the Developer ID Application identity and `CSC_KEYCHAIN` to its keychain path. For notarization, export `APPLE_API_KEY` (path to the App Store Connect team key), `APPLE_API_KEY_ID` and `APPLE_API_ISSUER`. Keep these settings and the private key outside the repository.

Update the version and build number in `Resources/Info.plist`, commit, and push to `main`. Run `./release.sh X.Y.Z` to test, build a universal app, sign and notarize both the app and disk image, and verify them with Gatekeeper. The DMG and its SHA-256 checksum go into `.build/release/`.

For a public release, run `./release.sh X.Y.Z --publish` to perform the same checks, push the version tag, and upload both files to GitHub Releases. An optional final argument supplies a Markdown file with release notes.
