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

The script builds and signs a local app bundle at `.build/PR Radar.app` and opens it. You can reopen the bundle directly or copy it to Applications. Before rebuilding, quit PR Radar using the power button in the footer or press ⌘Q with the panel open. Launch the bundle so macOS can associate notifications with PR Radar.

## Watch repositories

1. Click the antenna icon in the menu bar. PR Radar has no Dock icon.
2. Browse **All** repositories you own or can access through organizations and collaborations. Accounts and their repositories are sorted alphabetically. Click an account name to collapse or expand it. Search by account, repository name, or `owner/repo`.
3. Click a row to select a repository. For a project outside the list, paste its GitHub URL or enter `owner/repo` and click **Add**. Filtering keeps your choices. Review them under **Selected**, then click **Save** to start watching. The Events tab starts with new activity.
4. Allow notifications to get a macOS banner and a short two-note chime for each new event. Click the bell in the footer to send a test notification. If alerts or sounds are off, use **Open Settings** to change them for PR Radar. The inbox still works when notifications are disabled.
5. Click the folder icon next to the bell in the footer to open **Repositories** and change your selection. Use the reload button to fetch the latest list. Unchecking a project and saving stops monitoring it and clears its local activity, PR list, and archive.

## Events and pull requests

**Events** groups notifications by repository and PR. Each event type and actor appears once per card. Click the row to open the newest matching event and mark the group read. The menu bar and the Events badge count individual unread events. Banners still link to individual events. **Mark all read** keeps the entries in the inbox. These actions only change local read status.

**Pull Requests** includes PRs you authored, are assigned to, have been asked to review, or have reviewed. Cards are ordered by the latest event in the inbox, including merged PRs. PRs without a recorded event follow in order of their last GitHub update. Each row shows your role and the PR’s current status, including draft, review required, changes requested, approved, or merged. The review decision applies to the whole PR. Click a PR title to open it in GitHub.

**Stacked PRs** share one card in both tabs. PR Radar follows branch dependencies within a repository. When one PR targets another PR’s branch, the base PR appears first, with a separator between PRs. The most recent visible activity determines where the whole stack appears. Each tab keeps its own filters and each PR keeps its own status, events, and archive action.

PRs that simply target the same default branch stay separate. If GitHub retargets a PR after a merge, the grouping follows the new branch relationship. Ambiguous matches stay separate.

The first check includes open work and merges from the past week. Merged PRs stay in the list until you click **Archive**. Choose **Archived** and then **Restore** to bring one back. Archiving affects only the local PR list and leaves event history and GitHub untouched. PRs closed without merging drop off the list.

## How checks work

PR Radar checks on launch and waits a minute between scans. The header shows the last check time beside the refresh button. Click refresh to check sooner. If a check fails, click the warning beside refresh to see details in **Repositories**.

PR Radar reads PR timelines and inline review comments, including activity on PRs merged or closed between checks. Each repository resumes from its last successful check after sleep, downtime, or an API error.

The watchlist, PR list and archive, check times, and latest 100 matching events are stored in local macOS preferences. Entries include PR titles, authors of events, and links. Comment bodies are processed in memory. Private PR titles may appear in notification previews.

Mentions are matched as text, so quoted text and code can match too. Team requests, team mentions, and edits to old comments are outside the scope of the monitor. GitHub API limits and delays can affect delivery.

## Tests

Run the offline tests with `swift test`. To also exercise the GitHub reader against a repository you can access, run

```sh
RADAR_TEST_REPO=owner/repo swift test
```

Set `RADAR_EXPECT_LISTED=1` to also require the test repository to appear in the picker. The optional live test lists accessible repositories, checks your PRs, and reads the last three hours of activity without changing your watchlist or posting anything to GitHub.

## Icons

The app bundles [Lucide icons](https://github.com/lucide-icons/lucide/tree/bc51ac0a163097ffa144d17a99bde0e8c145f7fa/icons) as SVGs. See the [Lucide and Feather licenses](Resources/Lucide-LICENSE.txt).
