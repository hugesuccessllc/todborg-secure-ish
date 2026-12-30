# Sharing secrets with the agent

The agent needs some secrets to do its work, such as an API token for a test service. This page describes how to get them into the VM without typing them into a chat.

## What this does and does not do

This is harm reduction. It does not keep the secret from the agent. Once a bundle is in the VM, the agent can read it, and so can any code the agent runs. A prompt injection can make the agent print or send it. File permissions only keep out other accounts and are not a security boundary against the agent.

What it does do is keep the secret out of your chat, the command arguments and your shell history when you send it. The secret reaches Anthropic only if the agent reads it into the transcript, for example by printing it or including it in an error message. The rule against printing the files lowers that risk and does not remove it.

## What the agent can see

The agent has root in the VM and open internet access. Any file in the VM can be read and sent anywhere by the agent or by code it runs. Anything the agent prints lands in the chat transcript and goes to Anthropic. File permissions do not hide a file from the agent, because it runs as the same user.

The control is therefore the size of the secret. Give the agent only credentials you can revoke and that reach only what the task needs. Create a separate test account or a restricted token. Do not give it passwords for accounts that hold billing, other projects or the ability to mint new tokens.

## What not to share

Keep these in your password manager and never send them to the VM:

- Account passwords and recovery codes.
- Tokens that reach production data.
- Anything the task can be done without.

## Source of truth

The VM can disappear at any moment (see "Rebuild" in the README). Your password manager on the Mac is the only copy that counts. The copy in the VM is disposable.

## Bundle format

One bundle is one file and holds everything a task needs from one service. The file is free text, and the lines that programs read are `KEY=value` lines. Lines that do not match `^[A-Z][A-Z0-9_]*=` are ignored, so you can paste a note with context around the values:

```
Buzzsprout test podcast, created 2026-12-30 under a separate account.
BUZZSPROUT_PODCAST_ID=1234567
BUZZSPROUT_API_TOKEN=...
Rotate after the spike in issue 1.
```

A bundle name uses letters, digits, `.`, `_` and `-`. Examples are `buzzsprout-test` and `github-readonly`.

## Sending a bundle

Copy the bundle from your password manager, then run this on your Mac, from the shared copy of this repo:

```sh
pbpaste | /Users/Shared/agent-vm/send-secret.sh buzzsprout-test
```

Without a pipe, the script asks you to paste the bundle and press Ctrl-D. Nothing is echoed. The script reads the bundle from stdin, so it never appears in the process list or in your shell history. It refuses to send anything with no `KEY=value` line. On success it prints the bundle name and the key names, and never the values.

The bundle is written over SSH to `~/.config/agent-secrets/NAME` in the VM, in a directory with mode 700 and a file with mode 600. Sending a bundle with an existing name replaces it. To use another SSH host name, set `AGENT_HOST`.

After a rebuild the VM has no bundles. Send them again with the same command.

## Using a bundle in a script

Read the file inside the script and keep the values out of the environment of other programs. Ruby example:

```ruby
path = File.join(Dir.home, ".config", "agent-secrets", "buzzsprout-test")
secrets = File.readlines(path, chomp: true)
              .filter_map { |line| line.match(/\A([A-Z][A-Z0-9_]*)=(.*)\z/)&.captures }
              .to_h
token = secrets.fetch("BUZZSPROUT_API_TOKEN")
```

Scripts must never print the values, log request headers or include them in error messages.

## Rules for the agent

- Never `cat`, print, log or paste the contents of files under `~/.config/agent-secrets`.
- Check that a bundle exists with `test -s`, and list names with `ls`.
- Never put secret values in code, commits, issues, pull requests or chat.
- Tell the human when a secret looks like it was exposed, so they can rotate it.

## Rotation

Rotate a secret when the task ends, when it appears anywhere it should not, or when you rebuild the VM after something went wrong. Revoke the old value at the service first, then update your password manager, then send the new bundle.
