# Hafsa Friendship Loop

A reproducible project structure for a private Gmail workflow test: a
low-pressure, casual friendship-introduction email exchange between
configured test Gmail accounts, monitored and continued by a polling loop
until the conversation is resolved or a follow-up limit is reached.

## Workflow

```
SEND → MONITOR → DETECT → REPLY → FOLLOW UP → CONTINUE
```

1. **SEND** — send an initial, casual, low-pressure friendship-introduction
   email between the configured private test Gmail accounts.
2. **MONITOR** — poll the Gmail thread (tracked by `thread_id` in
   `progress.md`).
3. **DETECT** — identify genuinely new incoming messages not already
   recorded in `progress.md`.
4. **REPLY** — read the real thread context via the Gmail MCP connection,
   then reply casually. Never reply to the same message twice.
5. **FOLLOW UP** — if there's no reply, send a follow-up, up to 5 attempts
   total.
6. **CONTINUE** — persist state and repeat from MONITOR until a terminal
   state (`resolved` or `max_attempts_reached`) is reached.

Full details, constraints, and terminal-state rules are defined in
[`friendship-loop-goal.md`](./friendship-loop-goal.md) — that file is the
source of truth for the goal, not this README.

## Architecture

```
┌──────────────────────────┐      read on each iteration
│ friendship-loop-goal.md    │ ───────────────────────────┐
└──────────────────────────┘                              │
                                                            ▼
┌──────────────────────────┐   read/append state   ┌───────────────────┐
│ progress.md                 │◀─────────────────────▶│  goal-loop.ps1      │
└──────────────────────────┘                        │ (1-min polling      │
                                                      │  wrapper)             │
                                                      └─────────┬───────────┘
                                                                │ invokes -Command
                                                                ▼
                                                     ┌─────────────────────────┐
                                                     │ Agent / runner process     │
                                                     │ configured by:               │
                                                     │  - opencode.json               │
                                                     │  - .claude/mcp.json (Gmail MCP) │
                                                     └─────────────────────────┘
```

- **`goal-loop.ps1`** is a dumb poller: it checks the stop condition and the
  follow-up cap, then invokes the configured agent command. It does not
  talk to Gmail itself.
- The **agent/runner command** (wired via `-Command` when invoking
  `goal-loop.ps1`, and configured by `opencode.json` / `.claude/mcp.json`)
  is responsible for the actual Gmail reads/writes — it performs SEND /
  MONITOR / DETECT / REPLY / FOLLOW UP and updates `progress.md` with real
  observed state.
- **`progress.md`** is the persistent state store shared between wrapper and
  agent across iterations and across restarts.

## Files

| File | Purpose |
|---|---|
| `README.md` | This file. |
| `friendship-loop-goal.md` | Source of truth for the goal: workflow, constraints, success/terminal criteria, follow-up limit. |
| `progress.md` | Persistent state: status, attempt_count, last_checked, thread_id, resolution, message/state history. |
| `goal-loop.ps1` | 1-minute polling wrapper enforcing stop conditions and the 5-follow-up cap. |
| `opencode.json` | Agent runner configuration (model, instructions, MCP servers) — credentials as env-var placeholders only. |
| `.claude/mcp.json` | Gmail MCP server configuration for Claude Code — credentials as env-var placeholders only. |
| `.gitignore` | Excludes `.env`, secrets, tokens, credentials, runtime artifacts, and archived local state. |

## State model

`progress.md` tracks:

- **status** — one of: `not_started`, `sent`, `monitoring`, `awaiting_reply`,
  `replied`, `following_up`, `resolved`, `max_attempts_reached`, `error`.
- **attempt_count** — number of follow-up attempts sent so far (capped at 5).
- **last_checked** — timestamp of the last poll.
- **thread_id** — the Gmail thread being tracked.
- **resolution** — one of: `pending`, `resolved`, `max_attempts_reached`.
- **message/state history** — an append-only log of what was actually
  observed in the Gmail thread on each iteration. Only real, observed Gmail
  messages may be recorded here — never fabricated content.

`resolved` and `max_attempts_reached` are terminal: once either `status` or
`resolution` reaches one of these, the loop must stop and must not send
further messages.

## Setup

1. Set the required Gmail credentials as environment variables (never in any
   tracked file):
   - `GMAIL_CLIENT_ID`
   - `GMAIL_CLIENT_SECRET`
   - `GMAIL_REFRESH_TOKEN`
2. Fill in the Gmail MCP launch command/args in `.claude/mcp.json` and
   `opencode.json` (currently `REPLACE_WITH_GMAIL_MCP_COMMAND` /
   `REPLACE_WITH_GMAIL_MCP_ARGS`).
3. Set `opencode.json`'s `model` field to the actual provider/model to use.
4. Enable the `gmail` MCP entry (set `"enabled": true`) once the command/args
   and credentials are in place.
5. Confirm PowerShell execution policy allows running local scripts:
   ```powershell
   Get-ExecutionPolicy
   # if needed: Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
   ```

## Usage

Run the polling wrapper with the actual agent/runner command once
configured:

```powershell
./goal-loop.ps1 -Command "<your agent/runner command>" -IntervalSeconds 60
```

- Default poll interval is 60 seconds (1 minute), per the goal spec.
- The wrapper stops on its own when `progress.md` shows a terminal `status`
  or `resolution`, or when `attempt_count` reaches the 5-attempt cap — it
  will not invoke the agent command again after that.

Stop the loop manually at any time:

```powershell
New-Item -ItemType File -Path .stop
```

Check current state at any time by reading `progress.md`.

## Reset procedure

1. Stop the loop: create `.stop`, wait for the running iteration to finish,
   then delete `.stop`.
2. Archive the current state instead of deleting it:
   ```powershell
   Move-Item progress.md ("progress.{0}.md" -f (Get-Date -Format "yyyyMMdd-HHmmss"))
   ```
   (archived `progress.*.md` files are excluded from git by `.gitignore`).
3. Recreate a fresh `progress.md` with `status: not_started`,
   `attempt_count: 0`, `resolution: pending`, and an empty history section.
4. Re-review `friendship-loop-goal.md` before restarting.
5. Restart the loop with `goal-loop.ps1`.

## Safety notes

- Credentials are never written to any tracked file — only
  `${ENV_VAR_NAME}` placeholders appear in `opencode.json` and
  `.claude/mcp.json`. Set real values via environment variables.
- The loop only ever reads/writes the private test Gmail accounts configured
  by those environment variables — no production or real-world accounts.
- No message, reply, or event may be recorded in `progress.md` unless it was
  actually observed via the Gmail MCP connection.
