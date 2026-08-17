# Friendship Loop Progress (Persistent State)

> This file is the durable, human-and-machine-readable state of the Hafsa
> Friendship Loop. `goal-loop.ps1` reads and appends to this file on every
> iteration. Do not delete history — use the **Reset procedure** in
> `README.md` to intentionally clear state. Do not hand-edit `status` or
> `resolution` to claim an outcome that real Gmail thread content does not
> support.

## Status

- **status:** `not_started`
- **attempt_count:** 0
- **last_checked:** _never_
- **thread_id:** _not yet assigned_
- **resolution:** _pending_

Valid `status` values: `not_started`, `sent`, `monitoring`, `awaiting_reply`,
`replied`, `following_up`, `resolved`, `max_attempts_reached`, `error`.

Valid `resolution` values: `pending`, `resolved`, `max_attempts_reached`.

## Message / state history

<!--
Each iteration should append a line in this format:
- [YYYY-MM-DD HH:mm:ss] iteration=<n> status=<status> thread_id=<id> attempt_count=<n> message_id=<gmail-message-id-or-none> notes="<short factual note, e.g. 'new reply detected' or 'no new messages'>"

Only record events that were actually observed via the Gmail MCP connection.
Do not record a message or reply that was not actually read from Gmail.
-->

_No entries yet._
