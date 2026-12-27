# Install a runner

Reader: a person at a Linux machine (a server, a small board, a test device) who was asked to put one self-hosted
GitHub Actions runner on it. About ten minutes. The script is
[starter/tools/runner-install.sh](../starter/tools/runner-install.sh); it stands alone, so only that file goes on the
machine. The last section is for the owner of the GitHub organization, who does three things first.

## What it does

1. Checks the machine: Linux on x64 or arm64. Anything else is refused.
2. Asks for sudo once: root is needed for the system packages, the user and the systemd service (the table under
   "Who runs what" says which step runs as whom).
3. Asks five things: the organization or repository address (`https://github.com/<org>` or
   `https://github.com/<org>/<repo>`), the runner name, the labels and the runner group at the start, and the
   registration token last, right before step 8. The token is typed with the screen hidden. A repository address has
   no runner group, so that question is skipped.
4. Picks the runner release: the one you name with `--version X.Y.Z`, or else the newest release that is at least
   14 days old (a fresh release has had less time for a fault to be found).
5. Downloads it and compares its SHA-256 with the value GitHub prints in that release's notes. A mismatch, or no value,
   stops the script before anything is installed. This catches a broken or changed download; it cannot catch a
   release that was bad when GitHub published it.
6. Waits while the system's package manager is busy (often automatic updates right after a machine starts), with a
   line every 10 seconds, for up to 15 minutes (`--apt-wait <minutes>` changes that). It never removes a lock and
   never stops the process that holds it. Then it unpacks the runner in a temporary folder and runs its own `bin/installdependencies.sh`, which installs the system
   packages the runner needs (ICU and others; a minimal system often lacks them). A failure stops the script before a
   user is made.
7. Makes the system user `ghrunner`, with no sudo rights and no login shell, closes its home folder to other users
   (`chmod 700`), and copies the runner into `actions-runner` there. An existing `ghrunner` with a login shell, or in
   one of the groups `sudo`, `wheel`, `admin`, `docker`, `lxd`, `adm`, `disk`, `shadow` or `kvm`, or with any
   sudo rights, is refused. The script accepts it only when `sudo -l` says in plain words that the user is not allowed
   to run sudo; any other answer refuses it.
8. Asks for the registration token, registers the runner with GitHub and installs it as a systemd service that runs as `ghrunner`, then starts it.
9. Prints the command that removes it again.

## Who runs what

| As root | As `ghrunner` |
|---|---|
| the download and the SHA-256 check, unpacking, `installdependencies.sh`, making the user, `svc.sh install` and `svc.sh start` during the install (fresh from the checked download, before any job ran); at removal `systemctl` and nothing from the runner's folder | `config.sh` (registers and deregisters), the runner itself and every job it runs |

## What it does not do

- It changes nothing in GitHub besides adding this one runner: no runner group, no repository access, no secret.
- It gives `ghrunner` no sudo rights and no password, and `remove` runs no file from the runner's folder as root
  (a job can change those files). A job on this runner cannot become root through the runner or this script.
- It does not fence the machine off. A job runs any code from the repositories allowed to use this runner, as
  `ghrunner`, and reaches what that user reaches: the internet, the local network (the router, a NAS, other devices
  in the house or office) and every file on the machine that other users may read. If the local network matters, put
  the machine on a network of its own, or block the local network in its firewall.
- It never stores the token. The token is not an argument, not in a file, and not in your shell history. It reaches the
  runner's `config.sh` through the variable `ACTIONS_RUNNER_INPUT_TOKEN`, set only for that one command, which
  `ps` does not show. Limit: a process
  running as `ghrunner` or as root during those seconds can read that variable. A registration token works for one
  hour only.
- It does not update the runner. The runner updates itself after the install, so the 14-day rule holds for the first
  install only. The runner's `config.sh` takes `--disableupdate` to stop that; then you update it by hand, and GitHub
  stops sending jobs to a runner that is too old.

## Run it

The script asks five questions, in this order:

1. Organization or repository address (`https://github.com/<org>` or `https://github.com/<org>/<repo>`).
2. Runner name (letters, digits, `.`, `_` and `-`).
3. Labels, comma-separated.
4. Runner group, for an organization address only (letters, digits, spaces, `.`, `_` and `-`). The owner names it; it
   must exist in GitHub first ("For the owner of the GitHub organization", item 1). The group `Default` is refused,
   because it may serve every repository of the organization, public ones too; only typing the exact sentence
   `I understand Default may serve every repository` at the next question lets it through. After the registration
   the script reads the group back from the runner's settings (letter case does not count). When it differs or cannot be
   read, it installs no service, offers to deregister the runner with a removal token (Enter skips), and deletes the
   runner's credentials on this machine. Before the token it asks you to check in GitHub that the group lists only
   the repositories this device should serve.
5. Registration token. Type or paste it at this last question: nothing shows on the screen while you type. Then press
   Enter. `--dry-run` asks the first four only.

Download the file at a fixed commit, read it, then run it. `<commit>` is the full commit the person who sent you here
names:

```sh
curl -fsSLO https://raw.githubusercontent.com/sgnd/2ndBrain/<commit>/starter/tools/runner-install.sh
less runner-install.sh
sh runner-install.sh --dry-run    # asks the questions but not the token, prints each step, changes nothing
sh runner-install.sh              # the install
```

The registration token comes from GitHub: Settings, Actions, Runners, New self-hosted runner, in the organization or
repository. Ask the owner for it when you cannot see that page. Name and labels follow your team's rules; a runner for
tests on a real device gets its own label (such as `device-test`), never a CI or CD label.

The token question comes after the system packages are installed and the user is made, so it can take a few minutes
to appear, longer when the system is installing updates. Get the token when the question shows: it works for one
hour, and a wait before it no longer uses it up.

## Troubleshooting

| You see | What it means | What to do |
|---|---|---|
| `Http response code: NotFound from 'POST https://api.github.com/actions/runner-registration'`, with the line "the token does not belong to this address, or it is older than one hour" | GitHub did not accept the registration token for this address | Make a new token on the page of exactly the address you typed (the organization's page for an organization address, the repository's page for a repository address), and run the script again within the hour. The user `ghrunner` and the runner files stay on the machine, with no service; running again is safe |
| The script says the runner's settings do not name its group, or names another group | The group the runner got cannot be confirmed as the one you typed (letter case does not count). The script stopped before the service, deleted the runner's settings and credentials on this machine, and offered to deregister it with a removal token | If you skipped that, delete the runner in GitHub (Settings, Actions, Runners, the runner, Remove). Ask the owner which group to use, check in GitHub that it exists and is not the organization's default group, and run the script again with a new registration token |
| `Could not get lock /var/lib/dpkg/lock-frontend. It is held by process N (unattended-upgr)` | The system is installing its own updates (`unattended-upgrades`), and only one program may install packages at a time. The script waits for it, up to `--apt-wait` minutes | Wait. If the script stopped with "the system is still installing updates", let the updates end (`ps -p N` shows whether the process still runs) and run the script again, or give a longer wait: `--apt-wait 30`. Do not remove the lock file and do not stop the process: a package install cut off halfway can break the system |

## Remove it

```sh
sudo sh runner-install.sh remove
```

It stops and removes the service, then deregisters the runner. That needs a removal token: GitHub, Settings, Actions,
Runners, the runner, Remove. It asks, hidden. It reads the service name the runner recorded in `.service`,
checks its form and that the unit runs as `ghrunner` from this runner's folder (another runner's service is refused,
to be removed by hand), and stops, disables and deletes that systemd unit with `systemctl`; it runs nothing from the runner's
folder as root. When `.service` is gone or names no service, it looks
for the unit of this runner among the systemd units: one match is used, several are listed and refused, none is
noted. A service that was never installed (a half-finished install) is noted and passed over. When GitHub does not confirm the removal, the script deletes the runner's settings and credentials on
this machine (`.runner`, `.credentials`, `.credentials_rsaparams`), says so, and ends with an error: then delete the
runner in GitHub yourself (Settings, Actions, Runners, the runner, Remove). Last it asks whether to delete the user `ghrunner` and its folder; only
`yes` deletes them.

## What stays on the machine

| After | What stays |
|---|---|
| The install | the user `ghrunner`, the folder `actions-runner` in its home (the runner, its settings, its work folder `_work`), the service `actions.runner.<org or repo>.<name>.service` |
| `remove` with `yes` | nothing of the runner |
| `remove` with any other answer | the user `ghrunner` and its folder, without the service and without the registration |

The download goes to a temporary folder, removed when the script ends.

## For the owner of the GitHub organization

Set these in GitHub before anyone runs the script. The script changes none of them.

First, a check of the default group: open Organization settings, Actions, Runner groups, `Default` (or whichever group
is the default). It must NOT be set to "All repositories" and must NOT allow public repositories. "Selected
repositories" (or none) with public repositories off is safe: a runner registered without a group then serves nothing
until someone places it.

1. **A runner group limited to the repositories that need it.** Organization settings, Actions, Runner groups: make a
   group, choose "Selected repositories" and only private ones, and give its name to the person at the machine. The
   script asks for it and registers the runner there. Without a group, GitHub puts a runner in `Default`, which often
   serves every repository and allows public ones; the script refuses `Default` unless the person types a sentence
   that names that risk. The group must not be the organization's default group, whatever it is called: GitHub marks
   the default group by a setting, not by its name, so a renamed default group passes the script's name check. Any other repository cannot send a job to the group.
2. **No deploy or production secret reachable from that group.** A job on this machine can read every secret its
   workflow can read. Keep deploy keys and production secrets in environments whose workflows run elsewhere.
3. **Private repositories only.** A pull request from a fork of a public repository can run its own code on a
   self-hosted runner. Allow the group only for private repositories, and untick "Allow public repositories".
4. **No fork pull requests.** In those private repositories keep "Run workflows from fork pull requests" off, or
   require approval for them.
5. **One repository per runner group, or "Selected workflows".** The runner is persistent: its `_work` folder, its
   caches and any process a job leaves behind carry over to the next job, from any repository in the group. The
   stricter choice is to register with `--ephemeral`: the runner takes one job and is then removed, so someone must
   register it again (with a new token) for every job. A middle way is a job-completed hook
   (`ACTIONS_RUNNER_HOOK_JOB_COMPLETED`) that empties `_work`.

Trust the person who owns the machine. They have root on it, so they can read the runner's credentials, every secret
sent to a job of this group, the `GITHUB_TOKEN` of each job, and the private source it checks out. Give them only what
you would give them directly, and set `permissions: contents: read` (or less) in the workflows that run here, so a
`GITHUB_TOKEN` read on the machine can change nothing.

And: a runner that tests on a real device gets its own label, never a CI or CD label, so a build or deploy job never
lands on it.
