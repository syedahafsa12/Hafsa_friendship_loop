# Friendship Loop Goal

> This file is the single source of truth for *what* the Hafsa Friendship Loop
> automation is trying to accomplish. The polling wrapper (`goal-loop.ps1`)
> and any agent invoked by it must treat this file as the current objective.
> Edit it whenever the goal changes — do not hardcode goal text into scripts.

## Objective

Carry out a natural, low-pressure friendship introduction and casual human
conversation over Gmail, using only the configured private test Gmail
accounts, and continue that conversation across a bounded number of
follow-ups until it reaches a natural resolution or the follow-up limit is
reached.

## Workflow

```
SEND → MONITOR → DETECT → REPLY → FOLLOW UP → CONTINUE
```

1. **SEND** — Send an initial, casual, low-pressure friendship-introduction
   email from the configured sender test Gmail account to the configured
   recipient test Gmail account.
2. **MONITOR** — Poll the Gmail thread for the conversation (see
   `progress.md` for the tracked `thread_id`).
3. **DETECT** — Identify genuinely new incoming messages in that thread
   (i.e. messages not already recorded in `progress.md`'s message/state
   history). Do not react to messages already seen or already replied to.
4. **REPLY** — When a genuinely new incoming message is detected, read the
   real conversation/thread context (the actual Gmail thread, not an
   assumed or reconstructed one) before composing a reply. Reply casually,
   as one friend to another.
5. **FOLLOW UP** — If no reply has been received after an iteration, a
   follow-up may be sent, up to the maximum follow-up limit below.
6. **CONTINUE** — Persist all state after every iteration and repeat from
   MONITOR, until a terminal condition is reached.

## Scope constraints

- Only the configured private test Gmail accounts may be used as sender or
  recipient. No other accounts, real contacts, or production mailboxes.
- Only actual Gmail messages (read via the Gmail MCP connection) count as
  conversation state. Never fabricate emails, replies, timestamps, or
  events that were not actually observed in the mailbox.
- Always read the real thread context before responding — do not compose a
  reply based on assumption, memory, or a prior iteration's stale summary.
- The Gmail thread must be tracked by `thread_id` in `progress.md` across
  iterations. State must persist between iterations — the loop must not
  restart from a blank slate each run.
- Never send a duplicate response to a message that has already been
  replied to in a prior iteration.
- Detection of "new" must be based on genuinely new incoming messages
  (i.e. present in the thread but not yet recorded in `progress.md`).

## Success criteria / terminal states

The loop is considered resolved (and must stop) when either:

- **Resolved** — the conversation reaches a natural conclusion (e.g. mutual
  acknowledgement, a clear close to the exchange, or the recipient
  indicates no further conversation is wanted). Record this as
  `resolution: resolved` in `progress.md`.
- **Max follow-ups reached** — `attempt_count` for follow-ups reaches the
  maximum of **5** follow-up attempts with no reply. Record this as
  `resolution: max_attempts_reached` in `progress.md`.

Do not claim success (`resolution: resolved`) unless it is actually
demonstrated by real Gmail thread content — never mark the loop resolved
based on assumption or absence of evidence.

## Operational limits

- **Poll interval:** 1 minute, when run via `goal-loop.ps1`.
- **Maximum follow-up attempts:** 5. Once `attempt_count` reaches 5 without
  a resolution, the loop must stop and record `max_attempts_reached`.
- **Respect terminal/resolved states.** If `progress.md` already shows a
  terminal `status` (`resolved` or `max_attempts_reached`), the loop must
  not send further messages — it should detect the terminal state and stop.

## Out of scope / constraints

- No accounts other than the configured private test Gmail accounts.
- No production or real-world contacts.
- No fabricated conversation content — every claim about what was said must
  trace back to an actual Gmail message read via the Gmail MCP connection.
- No duplicate sends to a thread that already has a pending or answered
  message from this loop.
- No writes outside this project directory.
- No destructive git operations performed by the loop.

## Owner / contact

<!-- TODO: Who to notify if the loop needs to be paused or the goal needs revision. -->
- _Not yet defined._
