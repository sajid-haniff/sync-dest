# Acceptance plan (not executed)
Record initial/final SHAs, run IDs, checks, expected/actual outcome and timestamps for each test.
A: enqueue compatible PRs; both merge and replica converges.
B: enqueue semantic conflict fixture; incompatible candidate fails; fix and merge.
C: non-bypass developer direct push/merge rejected.
D: overlapping post-merge validations, non-overlapping sync critical sections.
E: rerun older workflow after newer synchronization; SUPERSEDED.
F: approved disposable fixture causing post-merge-only failure; no destination mutation.
G: developer push rejected, App fast-forward permitted, App force push/deletion rejected, destination Actions disabled.
H: retry, manual reconciliation, source revert commit replicated.
If remote outcome unknown, inspect destination with git ls-remote, then dispatch reconciliation without bootstrap. Never force push to repair divergence. Escalate independent history or missing branch. Optional future scheduled reconciliation uses the same validation and concurrency group.
