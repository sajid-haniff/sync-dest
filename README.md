# Git synchronization POC — local-tested draft

Run `bash scripts/test-sync.sh` in Git Bash or Linux. Run `node --test` for the application. Before committing, run `npm install --package-lock-only --ignore-scripts`, commit the resulting lockfile, then `npm ci --ignore-scripts && npm test && npm run lint`. Registry DNS was unavailable in the authoring environment, so the lockfile and lint validation remain outstanding. Hosted workflows are drafts, not tested. Verify pinned action commits against upstream and organizational policy before deployment.

## Manual replication check

Compare the `develop` commit SHAs on `origin` (`sync-source`) and `destination` (`sync-dest`). After a source-only push, the source tip should advance by one commit while the destination stays at the previously shared commit. After replication, both tips should match again.

With both hosted `develop` branches at `3d06ad3`, manual runs of `scripts/sync.sh` confirmed two outcomes:

- `ALREADY_SYNCHRONIZED` for `3d06ad3`, which was already the destination tip.
- `SUPERSEDED` for `87c06e8`, an ancestor of the destination tip.

Both runs exited successfully and left the destination at `3d06ad3`.

## Hosted setup
Create two private independent repositories named sync-source and sync-destination. Initialize source develop, set it as default, and leave destination empty. Configure source repository variable SYNC_SOURCE_REPOSITORY to owner/sync-source. Create environment downstream-sync, restrict deployments to protected develop, place SYNC_APP_PRIVATE_KEY and SYNC_APP_ID there (secret and variable respectively). Install a dedicated App only on destination with Contents read/write and Workflows write. Protect all trusted workflow/script changes with required CODEOWNERS review and prevent unauthorized branches from accessing machine credentials. Restrict repository creation/update of destination develop via a ruleset bypass for only the App, with a second ruleset prohibiting force pushes and deletion without App bypass. Disable destination Actions. On source develop require PRs, review, merge queue, CI required-validation and no direct push/force/delete or routine bypass. Set merge queue build concurrency and min/max merge group size to 1, merge commit strategy, only merge non-failing PRs, and a suitable check timeout. Dispatch sync manually on develop with bootstrap true once; ordinary pushes do not authorize bootstrap.

## Limitations
The scripts assume SHA-1 Git, clean trusted local Git configuration, stable source history, and exclusive downstream writer. Local tests do not establish hosted authorization, workflow serialization or merge queue enforcement. Manual dispatch uses the immutable develop SHA captured by GitHub at dispatch time, not the branch tip at eventual job start. Older workflow revisions can be rerun; restrict secret access and review all historical trusted revisions. Do not treat this draft as production-ready. See docs for acceptance plan.
