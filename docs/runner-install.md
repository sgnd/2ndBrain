# Install a runner

Reader: a person at a Linux machine (a server, a small board, a test device) who was asked to put one self-hosted
GitHub Actions runner on it. About ten minutes. The script is
[starter/tools/runner-install.sh](../starter/tools/runner-install.sh); it stands alone, so only that file goes on the
machine. The last section is for the owner of the GitHub organization, who does three things first.

## What it does

1. Checks the machine: Linux on x64 or arm64. Anything else is refused.
2. Asks for sudo once: root is needed to make a user and a systemd service. Nothing else runs as root.
3. Asks four things: the organization or repository address (`https://github.com/<org>` or
   `https://github.com/<org>/<repo>`), the runner name, the labels, and the registration token. The token is typed
   with the screen hidden.
4. Picks the runner release: the one you name with `--version X.Y.Z`, or else the newest release that is at least
   14 days old (a fresh release has had less time for a fault to be found).
5. Downloads it and compares its SHA-256 with the value GitHub prints in that release's notes. A mismatch, or no value,
   stops the script before anything is installed.
6. Makes the system user `ghrunner`, with no sudo rights and no login shell (an existing `ghrunner` with a login
   shell is refused), and unpacks the runner into
   `actions-runner` in its home folder.
7. Registers the runner with GitHub and installs it as a systemd service that runs as `ghrunner`, then starts it.
8. Prints the command that removes it again.

## What it does not do

- It changes nothing in GitHub besides adding this one runner: no runner group, no repository access, no secret.
- It gives `ghrunner` no sudo rights and no password. A job on this runner cannot become root through it.
- It never stores the token. The token is not an argument, not in a file, and not in your shell history. It reaches the
  runner's `config.sh` through the variable `ACTIONS_RUNNER_INPUT_TOKEN`, which `ps` does not show. Limit: a process
  running as `ghrunner` or as root during those seconds can read that variable. A registration token works for one
  hour only.
- It does not update the runner. The runner updates itself.

## Run it

Download the file at a fixed commit, read it, then run it. `<commit>` is the full commit the person who sent you here
names:

```sh
curl -fsSLO https://raw.githubusercontent.com/sgnd/2ndBrain/<commit>/starter/tools/runner-install.sh
less runner-install.sh
sh runner-install.sh --dry-run    # asks the questions, prints each step, changes nothing
sh runner-install.sh              # the install
```

The registration token comes from GitHub: Settings, Actions, Runners, New self-hosted runner, in the organization or
repository. Ask the owner for it when you cannot see that page. Name and labels follow your team's rules; a runner for
tests on a real device gets its own label (such as `device-test`), never a CI or CD label.

## Remove it

```sh
sudo sh runner-install.sh remove
```

It stops and removes the service, then deregisters the runner. That needs a removal token: GitHub, Settings, Actions,
Runners, the runner, Remove. It asks, hidden. Last it asks whether to delete the user `ghrunner` and its folder; only
`yes` deletes them.

## What stays on the machine

| After | What stays |
|---|---|
| The install | the user `ghrunner`, the folder `actions-runner` in its home (the runner, its settings, its work folder `_work`), the service `actions.runner.<org or repo>.<name>.service` |
| `remove` with `yes` | nothing of the runner |
| `remove` with any other answer | the user `ghrunner` and its folder, without the service and without the registration |

The download goes to a temporary folder, removed when the script ends.

## For the owner of the GitHub organization

Set these three in GitHub before anyone runs the script. The script changes none of them.

1. **A runner group limited to the repositories that need it.** Organization settings, Actions, Runner groups: make a
   group, choose "Selected repositories", and put the new runner in it. Any other repository cannot send a job there.
2. **No deploy or production secret reachable from that group.** A job on this machine can read every secret its
   workflow can read. Keep deploy keys and production secrets in environments whose workflows run elsewhere.
3. **Private repositories only.** A pull request from a fork of a public repository can run its own code on a
   self-hosted runner. Allow the group only for private repositories, and untick "Allow public repositories".

And: a runner that tests on a real device gets its own label, never a CI or CD label, so a build or deploy job never
lands on it.
