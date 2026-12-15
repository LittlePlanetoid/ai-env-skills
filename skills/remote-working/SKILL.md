---
name: remote-working
description: Starts a Claude Code Remote Control session and prints its link as a QR code in the terminal, so the user can pick up the work from a phone or another computer. Use when the user asks for a remote session, remote control, a remote link, a QR code to continue on their phone, or to work remotely.
---

# Remote working

## Steps

1. **Link.** If the user already gave a Remote Control link (they ran
   `/remote-control` themselves), use it. Otherwise you cannot run the
   built-in `/remote-control` command: run `claude remote-control` from the
   working directory with `run_in_background: true`, then read its output
   until a `https://` link appears. If no link appears within a minute, or
   it reports an error, stop the task, show the error and ask the user to
   run `/remote-control` and paste the link.
2. **QR code.** Run `scripts/qr.sh <link>` from this skill's folder.
3. **Print.** Your reply holds the QR code in a code block, copied exactly
   from the script's output, followed by the link. The user does not see
   tool output.
4. **Stop.** Say how to end it: stop the background task, or say "stop
   remote". Stop it only when the user asks.

## Rules

- Never put the link in a commit, issue, PR or comment: it opens this
  machine to whoever holds it.
