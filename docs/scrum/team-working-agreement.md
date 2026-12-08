# Team Working Agreement, Definition of Done and Roles (S1-SM-03)

This is a draft from the Scrum Master. The team can change anything through a PR review.

## Communication
- Main channel: Messenger group chat.
- Reply to messages within a few hours, the same day at the latest.
- If you are blocked or cannot do a task, tell the Scrum Master in the chat. It gets logged as an impediment.

## Meetings
- The team meets once a week during the subject schedule.
- Sprint planning: first meeting of each sprint (Day 1).
- Mid-sprint check: Day 5, done in the chat if there is no meeting.
- Sprint review and retrospective: last meeting of each sprint (Day 10).

## Pull requests and reviews
- One task = one PR. Put the task ID in the PR title (example: S1-DEV-02).
- Nobody pushes directly to main. Every PR needs 1 approval from a teammate.
- Review a PR the same day it is requested, 24 hours at most.
- You cannot approve your own PR.
- Never commit passwords or secret keys.

## Definition of Done
A task is Done only when all of these are true:
- [ ] The PR is merged into main with 1 approval.
- [ ] It meets the acceptance scope in the Sprint Task Plan.
- [ ] The author tested it before opening the PR.
- [ ] The PR description lists the task ID and how it was tested.
- [ ] The card on the board is moved to Done.

## Roles
| Role | Person | Focus |
|---|---|---|
| Scrum Master | Panlilio, Michael Angelo | Sprint board, meetings, impediments, reports |
| UI/UX Designer | Gervero, Zaki | Design system, wireframes, mockups, usability reviews |
| Developer | Herrero, Ricardo Gian | App screens, APIs, permission checks |
| DB Admin | Muyargas, John Raivair | Database, migrations, seed data, queries |
| Tester | Opriasa, Neo Carl | Odd-numbered test tasks |
| Tester | Donato, Eduardo | Even-numbered test tasks |