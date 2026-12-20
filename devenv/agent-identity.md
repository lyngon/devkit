# How to give your agents a GitHub identity of their own

In a repository that enables the Lyngon baseline, the agents of a Claude Code session act on GitHub as a GitHub App, not as you.
GitHub then tells their issues, commits and pull requests from yours, and you can approve their pull requests.
When git has a `user.name` and a `user.email` for you there, the baseline's commit hook names you as co-author of every commit that an agent makes as the App, so the commit still counts on your contribution graph.

Your machine declares the Apps it holds a key for, and the repository declares none.
When a session starts, the `repo` plugin asks the baseline's `agent-identity` which App serves the repository.
The answer is in the session's context, in one line that starts with "Agent identity:".
A session that a command of another session starts can get another answer, which [Know the limits](#know-the-limits) explains.

## Check what a session does now

In your own shell in the repository, run:

```sh
agent-identity session --root .
```

The command prints the lines it gives a session that you start, then its message.
It acts on nothing.

| Your machine and the repository | Agents act as |
| --- | --- |
| A declared App is installed on the repository | The App's bot, `<slug>[bot]` |
| Two declared Apps are installed on it | The App owned by the repository's owner, else the one declared first |
| No App is declared | You |
| The repository sets `lyngon.agentIdentity.enable = false` | You |
| `origin` is not on GitHub | You |
| Apps are declared, and none can serve the repository | Nobody: GitHub refuses the session, and the message says why |

The table answers for a session that you start.
Run in a command of a session, `agent-identity` prints the same answer.
A session that such a command starts keeps the identity of the first session wherever the table says "You", as [Know the limits](#know-the-limits) explains.

## Use an App that already exists

Lyngon's people use Lyngon Developer, and its key is on every Lyngon development machine.
In a client's repository, the client installs it on the repositories it chooses: <https://github.com/apps/lyngon-developer/installations/new>.

For any other App, get a key of your own, then [store the key](#store-the-key) and [declare the App](#declare-the-app).
To get a key, ask an owner of the App to generate a private key in the App's settings on GitHub, under **Private keys**.
Each machine gets its own key, so that a lost machine is revoked by deleting its key, with no change to the others.

## Create an App for your organization

Create one App per organization, once.
Its name is unique across GitHub, so pick one that names your organization, such as "Acme Developer".

1. In a shell of a repository that enables the baseline, run:

   ```sh
   agent-identity create-app --name "Acme Developer" --owner acme --key-file "$XDG_RUNTIME_DIR/acme-developer.pem"
   ```

   Add `--public` if accounts other than yours may install the App, as client organizations install Lyngon Developer.

2. In the browser page that opens, check the name and click **Create GitHub App**.
3. Open the install link that the command prints, and install the App on the repositories its agents work in.

The command fills the manifest template, `agent-app-manifest.json` beside this file, with the name and the `--public` choice.
The template grants what a contributor needs (contents, pull requests, issues and workflows to write; actions, checks and statuses to read) and never `administration`, so an agent cannot edit the rules that bind it.

## Store the key

Keep the key in a file that only you can read:

```sh
chmod 600 "$XDG_RUNTIME_DIR/acme-developer.pem"
```

`agent-identity` refuses a key file that anyone else can read.
On NixOS with sops-nix, encrypt the key for the one machine, and declare it as a secret that you own:

```nix
sops.secrets."acme-developer-key" = {
  sopsFile = ./secrets/hosts/your-host/acme-developer-key.pem;
  format = "binary";
  owner = "you";
  mode = "0400";
};
```

The key never goes into a repository or a repository's `secretspec.toml`.
It belongs to your machine and serves every repository on it.

## Declare the App

List each App in `~/.config/lyngon/agent-apps.toml`, or under `XDG_CONFIG_HOME` when you set it:

```toml
[[app]]
client_id = "Iv23li..."
key_file = "/run/secrets/acme-developer-key"
```

`create-app` prints this table for a new App.
The client id is also on the App's settings page.
When two declared Apps are installed on one repository, the App owned by the repository's owner acts, else the one declared first.

The declaration takes effect in the next session.

## Turn agent identity off in a repository

To let the agents of a session that you start act as you in a repository, set this in its `devenv.nix`:

```nix
lyngon.agentIdentity.enable = false;
```

A session that a command of another session starts there keeps the identity of the session that started it.

## Fix a session that cannot reach GitHub

Each message names its cause, and the fix takes effect in a new session.

- **No App this machine declares is installed**: the repository's owner installs one of the Apps from the link in the message.
  Or the repository turns agent identity off, and the agents of a session that you start then act as you.
- **Someone else than you can read the key file**: run `chmod 600` on the file the message names.
- **The App holds a permission that its manifest template does not grant**: an owner of the App takes the permission back in the App's settings. To grant it on purpose, change the template in the devkit first.
- **GitHub could not be reached**, or answered with an error: start a new session once GitHub answers.
- **`XDG_RUNTIME_DIR` is not set**: start Claude Code from a login session, which sets it.
- **The `agent-identity` command failed**: the message names the command by its path, says that it failed, and ends with what the command printed.
  The command fails for a `GITHUB_API_URL` or a `GITHUB_SERVER_URL` that is no http or https URL.
  The `repo` plugin then shuts `gh` and git for the session's commands.
  `gh` holds a token that GitHub rejects, and git gets no credentials and opens no ssh connection.
  That holds for every host, not for GitHub alone, because the command that knows which server is GitHub is the one that failed.
  A git command that asks for credentials or opens an ssh connection then ends with one of these lines:

  ```text
  fatal: credential helper '!agent_identity_failed() { echo quit=1; }; agent_identity_failed git-credential' told us to quit
  fatal: transport 'ssh' not allowed
  ```

  Fix what the command printed, and start a new session.
- **The session inherited a `GH_TOKEN` that GitHub rejects**: a command of another session started this one while the `gh` of that session could not reach GitHub.
  With a git credential helper that refuses beside the token, agents cannot reach GitHub at all.
  Where the `agent-identity` command of the first session failed, git also gets no credentials for any other host and opens no ssh connection.
  With an App's credential helper beside it, git still acts as the App's bot, and only `gh` is closed.
  With no git identity beside it, only `gh` is closed, and git uses your own credentials.
  Fix the first session by its own message, start a new one, and start this session again from there.
  When the message of the first session names an App that acts, its command could not get a token at that moment, so start this session again once `gh` works in the first session.

## Know the limits

- It is not a sandbox. An agent runs as you, and can read the App's key and your own token. The identity catches honest mistakes and records who did what.
- A command you run in the session with `!` runs in the session's shell, so it acts as the App.
- A session that a command of the session starts, such as a headless `claude` that an agent runs, inherits the session's identity, because an agent that an agent started stays an agent.
  Where its own start resolves an App, that App acts.
  Where the `agent-identity` command fails at its own start, the `repo` plugin shuts `gh` and git for it whatever it inherited, an App's identity included, as [Fix a session that cannot reach GitHub](#fix-a-session-that-cannot-reach-github) describes.
  Where its own start sets up no identity (a row that says "You" above, a repository without `devenv.nix`, a devenv evaluation that fails, a hook of the `repo` plugin that dies), it keeps what it inherited.
  When it loads the `repo` plugin, its "Agent identity:" line then says what it inherited:

  | The session inherited | Its line says |
  | --- | --- |
  | An App's git identity and a `GH_TOKEN` that GitHub rejects | Agents act as the bot of the first session's App through git, and `gh` cannot reach GitHub |
  | An App's git identity and no `GH_TOKEN`, or an empty one | Agents act as that bot through git only, and `gh` uses another login, which may be yours |
  | An App's git identity and any other `GH_TOKEN` | Agents act as that bot |
  | A git credential helper that refuses and a `GH_TOKEN` that GitHub rejects | Agents cannot reach GitHub |
  | No git identity and a `GH_TOKEN` that GitHub rejects | `gh` cannot reach GitHub, and git uses your own credentials |

  A session that does not load the plugin gets no such line, and its commands act the same.
  Neither does a session whose hook Claude Code ends at its timeout, as far as three sessions on Claude Code 2.1.337 with a stand-in hook showed.
- In a session whose `agent-identity` command failed, git gets no credentials for any host and opens no ssh connection, and the same holds in a session that a command of it starts.
  Where the start of that second session resolves an App, the App acts on GitHub, over https also for an ssh remote there, and git still gets no credentials for any other host and opens no ssh connection.
- In a session that keeps an inherited App, git still gets a new token from the App whenever it needs one.
  `gh` keeps the token that the session inherited, which nothing renews, so `gh` fails once that token expires.
  Without a `GH_TOKEN`, or with an empty one, `gh` uses an inherited `GITHUB_TOKEN` or the login stored on your machine.
  When the command of a token line cannot start, the line leaves a `GH_TOKEN` that GitHub rejects.
  The line of an older baseline leaves an empty one there, so a session can still inherit an empty `GH_TOKEN` from a session in a repository that pins such a baseline.
- The commits of such a session name you as co-author only in a repository where the baseline's commit hook runs.
  A repository without the baseline has no such hook, and neither has one that turned agent identity off.
- A token serves the repository's owner only. From a client's repository, an agent cannot reach a repository of another owner.
