# Sharing secrets with the agent

The agent sometimes needs a secret to do its work, such as an API token. This page describes how to get one into the VM without typing it into a chat.

## What this does and does not do

This is harm reduction. It does not keep the secret from the agent. Once a bundle is in the VM, the agent can read it, and so can any code the agent runs. A prompt injection can make the agent print or send it. File permissions only keep out other accounts and are not a security boundary against the agent.

What it does do is keep the secret out of your chat, the command arguments and your shell history when you send it. The secret reaches Anthropic only if the agent reads it into the transcript, for example by printing it or including it in an error message. The rule against printing the files lowers that risk and does not remove it.

## What the agent can see

The agent has root in the VM and open internet access. Any file in the VM can be read and sent anywhere by the agent or by code it runs. Anything the agent prints lands in the chat transcript and goes to Anthropic. File permissions do not hide a file from the agent, because it runs as the same user.

## Deciding what to send

The operator decides what the agent gets, including production credentials when the job needs them. The things that limit the damage if a secret leaks are credentials that you can revoke, that reach only what the job needs, and that you rotate when the job ends. Keep the original in your password manager, because the VM can disappear at any moment (see "Rebuild" in the README) and the copy in the VM is disposable.

## Bundle format

A bundle is one file of text. The lines that programs read are `KEY=value` lines, where `KEY` is upper case letters, digits and `_`. Every other line is ignored, so you can paste descriptive text around the values:

```
Buzzsprout test podcast, created 2026-12-30 under a separate account.
BUZZSPROUT_PODCAST_ID=1234567
BUZZSPROUT_API_TOKEN=...
Rotate after the spike in issue 1.
```

The format exists so that the agent can write a script that reads a value by key and uses it without ever displaying the file. Without it, the agent would have to read the file to learn its layout, and that puts the secret in the transcript. The agent learns the key names from your chat, and the script never prints the values. If the agent does need to look at a file, it asks first.

A bundle name uses letters, digits, `.`, `_` and `-`. Examples are `buzzsprout-test` and `github-readonly`.

## Sending a bundle

Copy the bundle from your password manager, then run this on your Mac, from the shared copy of this repo:

```sh
pbpaste | /Users/Shared/agent-vm/send-secret.sh buzzsprout-test
```


`buzzsprout-test` is a label you choose. It becomes the file name in the VM, so use something that tells you what the bundle is for. `KEY` in `KEY=value` is a placeholder for any name you pick. For example, if the clipboard holds the single line `API=dead-beef-123456`, this works as is:

```sh
pbpaste | /Users/Shared/agent-vm/send-secret.sh BuzzsproutAPI
```

The VM then has `~/.config/agent-secrets/BuzzsproutAPI`, and the agent is told to read the key `API`. Keys must be upper case letters, digits and `_`, and start with a letter, so `API` is valid and `api` is not.

Without a pipe, the script asks you to paste the bundle and press Ctrl-D. Nothing is echoed. The script reads the bundle from stdin, so it never appears in the process list or in your shell history. It refuses to send anything with no `KEY=value` line. On success it prints the bundle name and the key names, and never the values.

The bundle is written over SSH to `~/.config/agent-secrets/NAME` in the VM, in a directory with mode 700 and a file with mode 600. Sending a bundle with an existing name replaces it. To use another SSH host name, set `AGENT_HOST`.

After a rebuild the VM has no bundles. Send them again with the same command.

## Using a bundle in a script

Read the file inside the script and keep the values out of the environment of other programs. Scripts must never print the values, log request headers or include them in error messages.

## Rules for the agent

- Never `cat`, print, log or paste the contents of files under `~/.config/agent-secrets`, unless the operator has said to.
- Check that a bundle exists with `test -s`, and list names with `ls`.
- Never put secret values in code, commits, issues, pull requests or chat.
- Tell the operator when a secret looks like it was exposed.

## Rotation

Rotation is the operator's job. The agent does not rotate secrets or use one secret to change another. Rotate when the job ends, when a secret appears anywhere it should not, or after a rebuild that followed something going wrong. Revoke the old value at the service first, then update your password manager, then send the new bundle.
