# Project: Concurrency-Safe GitHub Enterprise Repository Synchronization POC

## 1. Role and Objective

Act as a senior DevSecOps engineer, Git internals expert and distributed systems architect.

Design and implement a minimal, fully functional proof of concept demonstrating secure, automated, quality-gated, unidirectional Git repository synchronization between two private repositories within the same GitHub Enterprise Cloud organization.

The principal objective is to establish correctness under:

- Concurrent pull request submissions.
- Concurrent pull request merge requests.
- Semantic integration conflicts between independently validated PRs.
- Concurrent GitHub Actions workflows.
- Out-of-order workflow completion.
- Stale synchronization requests.
- Duplicate executions.
- Time-of-check to time-of-use race conditions.
- Synchronization failures and retries.

The POC must address both source integration concurrency and downstream replication concurrency.

Prioritize elegance, simplicity, correctness, maintainability, deterministic behavior and independently verifiable results.

The solution will subsequently evolve into GitHub-to-Bitbucket synchronization. Preserve the portability of the core Git synchronization algorithm.

## 2. Repository Topology

Use two independent private repositories within the same GitHub Enterprise organization:

- `sync-source`: authoritative development repository.
- `sync-destination`: passive downstream replica.

Synchronize exclusively:

`sync-source/develop → sync-destination/develop`

Requirements:

- All development originates in the source repository.
- All ordinary source changes enter `develop` through pull requests and the merge queue.
- Preserve exact commit identity and reachable Git history.
- Initialize the destination as an empty repository.
- Disable GitHub Actions on the destination.
- Prevent independent downstream development.
- Never push changes from the destination to the source.

Use independent repositories rather than GitHub forks.

## 3. Explicit Non-Goals

Do not implement:

- Bitbucket integration.
- Git LFS synchronization.
- Bidirectional synchronization.
- Tag synchronization.
- Multi-branch synchronization.
- External webhook receivers.
- AWS infrastructure.
- External message queues.
- External databases.
- Distributed locking services.
- Terraform.
- Custom synchronization servers.

Use native GitHub Enterprise capabilities wherever practical.

## 4. Dual Concurrency Control Architecture

Implement two independent concurrency control mechanisms.

### Queue 1 — GitHub Merge Queue

Protect the authoritative `develop` branch against integration races between concurrently submitted pull requests.

### Queue 2 — GitHub Actions concurrency group

Protect the destination repository against overlapping synchronization operations and out-of-order workflow execution.

Conceptual architecture:

```text
Concurrent pull requests
          |
          v
GitHub Merge Queue
          |
          v
Validate candidate integration state
          |
          v
Required checks successful?
     |            |
    Yes           No
     |            +--> Reject or remove PR from queue
     v
Source develop updated
          |
          v
Native GitHub push event
          |
          v
Parallel post-merge validation
          |
          v
Immutable validated commit SHA
          |
          v
GitHub Actions concurrency queue
          |
          v
Serialized synchronization critical section
          |
          v
Git ancestry validation
          |
          v
Fast-forward / No-op / Reject
          |
          v
Independent remote verification
          |
          v
Destination develop
```

Explain why the two queues address different consistency boundaries.

Neither queue replaces the other.

## 5. Minimal Demonstration Application

Create a small JavaScript application specifically designed to demonstrate integration correctness.

Use:

- Modern JavaScript with ES modules.
- Node.js LTS.
- Arrow functions and pure functions.
- Native Node.js test runner.
- ESLint.
- Minimal dependencies.
- A committed dependency lockfile.

Include meaningful unit and integration tests.

Design the application so that two PRs can independently pass CI against the same baseline while their combined changes fail integration validation.

For example:

- PR A modifies a shared interface.
- PR B introduces functionality that depends on the original interface.
- Both PRs independently pass validation.
- Their combined integration state fails a test without necessarily creating a textual Git merge conflict.

Keep the application small. Its purpose is to demonstrate the concurrency mechanisms.

## 6. Source-Side PR Race Prevention

Configure GitHub Enterprise Merge Queue for the exact `develop` branch.

Require all ordinary PR merges to pass through the merge queue.

Configure the initial POC with:

- Build concurrency: 1.
- Minimum PRs merged at a time: 1.
- Maximum PRs merged at a time: 1.
- Only merge non-failing pull requests: enabled.
- An appropriate status check timeout.
- Merge commit strategy, unless another strategy is explicitly justified.

These settings establish an easily observable baseline.

Explain how build concurrency can subsequently be increased while preserving integration correctness.

Do not implement custom PR locking, custom merge orchestration or arbitrary sleep-based merge coordination.

### Source branch protection

Configure active branch protection rules or rulesets requiring:

- Pull requests.
- Merge queue.
- Required CI checks.
- Appropriate review approvals.
- Review of workflow and synchronization script changes.
- Prevention of direct unauthorized pushes.
- Prevention of force pushes.
- Prevention of branch deletion.
- No routine administrative bypass.

Ensure initial repository setup is completed before enforcing rules that would otherwise prevent initialization.

Document the exact GitHub Enterprise configuration steps.

## 7. Pre-Merge CI Workflow

Create:

`.github/workflows/ci.yml`

Support both events:

```yaml
name: CI

on:
  pull_request:
    branches:
      - develop

  merge_group:
    types:
      - checks_requested

permissions:
  contents: read
```

Run the same required validation checks for ordinary PRs and merge-group candidates.

Validate the actual event-specific integration SHA rather than the individual feature branch HEAD.

Execute:

- Unit tests.
- Integration tests.
- Linting.

Use stable, unambiguous required check names.

Do not configure path filters or conditional skips that prevent required merge-group checks from reporting.

Do not expose downstream write credentials to either PR validation or merge-group validation.

Do not configure a shared CI concurrency group that accidentally cancels validation for unrelated pull requests or merge groups.

Explain:

- PR validation versus merge-group validation.
- Temporary merge-queue references.
- The significance of `merge_group.checks_requested`.
- Why two independently successful PRs may fail combined integration validation.
- Why merge-queue validation depends on adequate test coverage.

Never synchronize temporary merge-queue references.

## 8. Post-Merge Synchronization Workflow

Create:

`.github/workflows/sync.yml`

Trigger exclusively through:

```yaml
on:
  push:
    branches:
      - develop

  workflow_dispatch:
```

For ordinary push events, capture the immutable triggering SHA.

For manual reconciliation, explicitly resolve the current authoritative `develop` SHA and validate that exact commit.

Use trusted workflow revisions and restrict manual synchronization to the authoritative source repository and trusted branch.

Configure `develop` as the default branch for the POC unless a different configuration is justified.

The workflow must contain separate validation and synchronization jobs.

The synchronization job must depend on successful validation through `needs`.

Even though the merge queue performs integration validation, retain post-merge validation for the POC.

Explain that the actual committed SHA may differ from the temporary merge-group validation SHA.

The downstream quality gate must apply to the exact commit being replicated.

## 9. Formal Synchronization Invariants

Define:

- `H`: Current observed authoritative `develop` HEAD.
- `S`: Immutable source commit that successfully passed validation.
- `B`: Current observed destination `develop` HEAD.
- `A ⪯ C`: A is an ancestor of or equal to C.

Enforce the following invariants.

### Source authority

`S ⪯ H`

### Validation identity

`validated_sha = synchronization_target_sha`

### Monotonic destination history

`B_old ⪯ B_new`

### Exact commit identity

Following successful replication:

`B_new = S`

### Quality gate

Failed validation must not result in replication of the failed snapshot by that workflow.

### Direction isolation

No synchronization operation may modify the authoritative source repository.

### Reference isolation

Only the destination `refs/heads/develop` reference may be created or updated.

### Idempotency

Repeated synchronization of the same eligible commit must be harmless.

Document the assumptions necessary for these guarantees, particularly protected source history and exclusive downstream write access.

## 10. Downstream Workflow Concurrency

Consider three successive authoritative commits:

```text
C0 --> C1 --> C2 --> C3
```

Their corresponding workflows may complete in any order.

For example:

```text
W2 --> W3 --> W1
```

The algorithm must remain correct regardless of execution order.

### Parallel validation

Allow post-merge validation jobs to run concurrently.

### Serialized synchronization

Configure job-level concurrency:

```yaml
concurrency:
  group: destination-develop-sync
  cancel-in-progress: false
  queue: max
```

Verify current GitHub Enterprise Cloud support for these settings.

All workflows capable of modifying the destination must share the same concurrency group in the authoritative source repository.

The concurrency-protected critical section must include:

1. Refreshing authoritative source state.
2. Refreshing destination state.
3. Performing ancestry checks.
4. Classifying synchronization state.
5. Executing the push or no-op.
6. Independently verifying the destination.
7. Recording the result.

Do not assume:

- Commit-order execution.
- Exactly-once event processing.
- Unlimited queue capacity.
- Guaranteed execution of every pending job.
- That concurrency groups provide locks across different repositories.

Do not cancel active synchronization jobs merely because a newer source commit exists.

Handle canceled or missed jobs through reconciliation.

## 11. Immutable Commit Selection and TOCTOU

Prevent the following unsafe pattern:

```bash
npm test
git pull origin develop
git push destination develop
```

This can validate one commit and synchronize another.

Instead:

1. Capture the immutable source SHA.
2. Check out that exact SHA.
3. Verify checkout identity.
4. Execute validation.
5. Pass the validated SHA explicitly to the synchronization job.
6. Fetch fresh remote histories for ancestry analysis.
7. Push the exact validated SHA.
8. Independently verify the remote destination reference.

Fetching the latest source HEAD must never silently change the synchronization target.

## 12. Portable Git Synchronization Script

Implement the core algorithm in:

`scripts/sync.sh`

Use Bash and native Git commands.

Use:

- `origin`: authoritative repository.
- `destination`: downstream replica.

Parameterize repository URLs so that the destination can subsequently be replaced with Bitbucket.

Keep platform-specific authentication and GitHub Actions configuration outside the core Git ancestry algorithm.

Use small, readable functions and explicit error handling.

Use strict shell settings where appropriate:

```bash
set -Eeuo pipefail
```

Do not use unnecessary working-tree checkouts, local synchronization branches, merges, rebases or `git pull`.

### Git primitives

Use the appropriate combination of:

```bash
git remote add destination "$DESTINATION_URL"

git fetch --no-tags origin \
    refs/heads/develop:refs/remotes/origin/develop

git ls-remote --exit-code destination refs/heads/develop

git fetch --no-tags destination \
    refs/heads/develop:refs/remotes/destination/develop

git rev-parse HEAD

git merge-base --is-ancestor "$DEST_SHA" "$SOURCE_SHA"
```

These commands illustrate the required operations, not an unconditional execution sequence.

Ensure sufficient Git ancestry is available.

Never continue using stale remote-tracking references when refreshing the remote fails.

Validate both remote identities and the actual destination push URL.

### Exit status handling

For `git ls-remote --exit-code`:

- 0: Reference exists.
- 2: Matching reference absent.
- Other nonzero: Operational error.

For `git merge-base --is-ancestor`:

- 0: Ancestor relationship exists.
- 1: Ancestor relationship does not exist.
- Other nonzero: Operational error.

Handle expected nonzero exit statuses explicitly.

Never mistake network or authentication failures for a missing branch.

## 13. Synchronization State Machine

First verify that the immutable validated source SHA belongs to the authoritative source history.

Then classify the destination state.

| State | Condition | Action |
|---|---|---|
| Bootstrap | Destination absent and initialization explicitly authorized | Create destination branch |
| Already synchronized | B = S | Verified no-op |
| Destination behind | B is a strict ancestor of S | Fast-forward push |
| Superseded workflow | S is a strict ancestor of B, and B belongs to authoritative history | Verified no-op |
| Diverged | Destination contains independent history or cannot be safely ordered | Reject |
| Source history invalid | S is not reachable from H | Reject |
| Operational failure | Remote or Git command failure | Fail safely |

Bootstrap authorization must default to false.

Unexpected destination branch deletion during ordinary synchronization must be rejected.

A superseded workflow must not claim that it synchronized its original target.

Ancestry alone does not prove that a destination commit passed CI. That guarantee depends on the controlled downstream writer.

## 14. Fast-Forward-Only Replication

Use an explicit refspec:

```bash
git push --no-follow-tags destination \
    "$SOURCE_SHA:refs/heads/develop"
```

Never use:

- Force pushes.
- Force-with-lease.
- Forced push refspecs.
- Mirror pushes.
- All-branch pushes.
- Tag pushes.
- Automatic downstream merges.
- Destination branch deletion.
- Reverse pushes to the source repository.

Ensure remote configuration cannot implicitly enable mirror pushing or redirect writes to an unintended repository.

Explain how ordinary Git push semantics protect against non-fast-forward updates if the destination advances between the ancestry check and the push.

Explain why this protection does not replace exclusive downstream write access.

## 15. Mathematical Concurrency Correctness

Model the synchronization operation conceptually as:

`B_new = max_ancestry(B, S)`

Restrict this operation to eligible commits on the authoritative branch's ordered sequence of states.

Explain:

- Idempotency.
- Commutativity.
- Associativity.
- Monotonicity.
- Conditional eventual convergence.
- Safety versus liveness.

Relate the operation to a join-semilattice.

Show why all six execution permutations of three validated authoritative commits converge to the same final destination state, assuming successful processing and protected history.

Do not assume every intermediate commit must be independently replicated.

Explain that the validation guarantee applies to the replicated snapshot, not necessarily to every individual historical commit reachable from it.

## 16. Divergence Diagnostics

Use:

```bash
git log --graph --oneline --left-right \
    "$DEST_SHA...$SOURCE_SHA"

git rev-list --left-right --count \
    "$DEST_SHA...$SOURCE_SHA"
```

Provide concise diagnostics showing:

- Source-only commits.
- Destination-only commits.
- Legitimate superseded workflows.
- Independent downstream history.
- Unrelated histories.

Compare against current authoritative HEAD where necessary.

Bound diagnostic output.

## 17. Independent Remote Verification

After successful synchronization, independently query:

```bash
git ls-remote --exit-code destination refs/heads/develop
```

Validate the returned SHA and reference.

Require exact equality with the immutable validated source SHA following a successful push.

For already-synchronized and superseded outcomes, independently verify the relevant state-machine condition.

Do not compare against a moving source branch HEAD.

Perform verification inside the serialized critical section.

## 18. GitHub Enterprise Authentication

Prefer a dedicated GitHub App as the synchronization machine identity.

Install it exclusively on `sync-destination`.

Grant only the required repository permissions:

- Contents: Read and write.
- Workflows: Read and write where necessary to replicate commits containing workflow files.
- Mandatory metadata access.

Verify the current GitHub permission requirements.

Use short-lived installation access tokens.

Generate the installation token only inside the trusted synchronization job.

Store the App ID and private key securely using appropriate GitHub repository variables and secrets.

Use the built-in source repository `GITHUB_TOKEN` with read-only contents permissions for source operations.

Do not assume that the built-in token has cross-repository write access.

Use repository-specific or operation-specific credential handling because both repositories share the same GitHub hostname.

Do not persist credentials in remote URLs or repository configuration.

Never expose downstream credentials to application validation or untrusted PR content.

Pin external GitHub Actions to verified immutable revisions.

If organization policy prevents GitHub App creation, document a fine-grained PAT owned by a dedicated synchronization account as a fallback.

Do not silently substitute a personal developer identity and claim exclusive machine-writer enforcement.

## 19. Destination Repository Protection

Configure GitHub Enterprise rulesets to enforce the single-writer model.

### Ruleset A — Authorized updates

Restrict creation and updates of `develop` to the synchronization App through the appropriate bypass configuration.

### Ruleset B — History integrity

Independently prohibit:

- Force pushes.
- Branch deletion.

Do not grant the synchronization App bypass privileges for this history-integrity ruleset.

Separate the rulesets so that the authorized writer can perform ordinary fast-forward updates without being permitted to rewrite history.

Do not require downstream PRs or downstream merge queues because the destination must receive exact source commits without generating new commit identities.

Disable GitHub Actions on the destination repository.

Add a source repository identity guard to the synchronization workflow.

Ensure that replicated workflow files cannot initiate reverse or recursive synchronization.

Verify the effective rules and permissions rather than assuming the intended configuration is enforced.

## 20. Failure Handling and Reconciliation

Implement fail-closed behavior.

Distinguish:

- Validation failure.
- Invalid source SHA.
- Unauthorized bootstrap.
- Divergence.
- Authentication failure.
- Network failure.
- Push rejection.
- Verification failure.
- Unknown remote state.

A failed client push response does not necessarily mean the remote update failed.

When a push outcome is ambiguous:

1. Independently re-query destination state.
2. Reclassify the result.
3. Report whether the intended update occurred.
4. Report uncertainty when the state cannot be established.
5. Permit safe idempotent retry.

Implement manual reconciliation through `workflow_dispatch`.

Manual reconciliation must validate the exact selected authoritative commit before synchronization.

All reconciliation operations must use the same concurrency group and synchronization state machine.

Implement rollback through validated source revert commits, never downstream history rewriting.

Document optional scheduled reconciliation without implementing additional infrastructure.

## 21. Minimal Audit Logging

Generate structured or consistently formatted logs and a GitHub Actions job summary containing:

- UTC timestamp.
- Source and destination repositories.
- Trigger type.
- Validated source SHA.
- Observed authoritative HEAD.
- Destination SHA before and after synchronization.
- Workflow run ID and attempt.
- Synchronization classification.
- Failure classification.

Use meaningful outcomes:

- `BOOTSTRAPPED`
- `SYNCHRONIZED`
- `ALREADY_SYNCHRONIZED`
- `SUPERSEDED`
- `VALIDATION_FAILED`
- `DIVERGED`
- `SOURCE_HISTORY_INVALID`
- `DESTINATION_MISSING`
- `PUSH_REJECTED`
- `VERIFICATION_FAILED`
- `REMOTE_STATE_UNKNOWN`

Keep audit logging lightweight.

Never log authentication credentials.

## 22. Repository Structure

Use a small, cohesive structure:

```text
sync-source/
├── .github/
│   └── workflows/
│       ├── ci.yml
│       └── sync.yml
├── src/
│   └── calculator.js
├── tests/
│   └── calculator.test.js
├── scripts/
│   ├── sync.sh
│   └── test-sync.sh
├── docs/
│   ├── architecture.md
│   ├── concurrency.md
│   └── runbook.md
├── package.json
├── package-lock.json
├── eslint.config.js
├── .gitignore
└── README.md
```

Avoid unnecessary frameworks, abstractions and documentation fragmentation.

## 23. Mandatory Local Algorithm Tests

Create an automated integration test harness using temporary Git repositories and bare repositories.

Exercise the actual synchronization script.

Test:

- Authorized and unauthorized bootstrap.
- Normal fast-forward synchronization.
- Identical source and destination.
- Independent downstream commits.
- Unrelated histories.
- Invalid source SHA.
- Source commit outside authoritative history.
- Unexpected destination deletion.
- Duplicate execution.
- Invalid remote.
- Branch isolation.
- Tag isolation.
- Source repository immutability.
- Safe rejection of non-fast-forward updates.

Execute all six processing permutations of three validated source commits.

For each permutation, assert:

1. Destination history never moves backwards.
2. Older workflows become safe no-ops.
3. The final destination equals the newest successfully processed eligible commit.
4. No unrelated references are modified.

Demonstrate the immutable SHA property by advancing source HEAD after selecting the synchronization target.

Do not introduce elaborate race simulation infrastructure.

Prefer deterministic ordering and controlled test fixtures.

## 24. Mandatory GitHub Enterprise Acceptance Tests

Unlike a basic synchronization demonstration, this POC is not considered complete until both concurrency boundaries have been verified.

### Test A — Concurrent compatible PRs

Submit two independently valid and compatible PRs based on the same source baseline.

Add both to the merge queue in rapid succession.

Verify:

- Required merge-group checks execute.
- Both PRs eventually merge.
- Source history remains valid.
- Destination eventually converges to the final validated source snapshot.

### Test B — Semantic integration race

Create two individually valid PRs whose combined changes fail integration validation.

Confirm both initially pass independent PR checks.

Add both to the merge queue.

Verify that the incompatible combined integration state fails required validation and does not enter authoritative `develop`.

Record the merge-group check results and resulting source state.

Correct the incompatible PR and demonstrate successful integration.

### Test C — Merge queue enforcement

Attempt an ordinary direct merge or unauthorized direct push that bypasses the configured merge queue.

Verify that branch protection rejects the attempted bypass.

Use a non-bypass identity for the test.

### Test D — Concurrent synchronization workflows

Merge multiple compatible PRs in rapid succession.

Confirm that multiple post-merge workflow executions exist.

Verify that validation can overlap but downstream synchronization critical sections do not overlap.

### Test E — Out-of-order workflow execution

Use deterministic local tests for all six execution permutations.

Additionally, verify hosted superseded-workflow handling by rerunning an older successful push workflow after a newer commit has synchronized.

Confirm:

- Older validated SHA remains immutable.
- Destination does not regress.
- Older run reports `SUPERSEDED`.
- Final destination SHA remains unchanged.

Do not introduce artificial delays into the permanent synchronization implementation.

### Test F — Validation failure

Using disposable test state or a controlled post-merge-only test fixture, cause post-merge validation to fail without weakening the permanent merge queue protections.

Verify that the failed workflow does not mutate the destination.

Distinguish this test from a PR rejected before merging.

### Test G — Destination access controls

Verify that:

- Ordinary developers cannot update destination `develop`.
- The synchronization App can perform ordinary fast-forward updates.
- The synchronization App cannot force push.
- The synchronization App cannot delete the protected branch.
- Destination workflows do not execute.

Perform destructive negative tests only against approved disposable POC state.

### Test H — Recovery and reconciliation

Demonstrate:

- Idempotent retry.
- Recovery from failed synchronization.
- Manual reconciliation.
- Source-driven rollback using a revert commit.

For every hosted test, record:

- Initial source and destination SHAs.
- Triggering events.
- Workflow run IDs.
- Required check results.
- Expected outcome.
- Actual outcome.
- Final source and destination SHAs.

Clearly distinguish tests actually executed from tests awaiting hosted access.

Do not claim that the POC is fully verified until the mandatory acceptance tests have passed.

## 25. Pedagogical Documentation

Explain the architecture and underlying mechanisms from first principles.

Cover:

- Git commits, references and content-addressed objects.
- Directed acyclic graphs.
- Reachability and ancestry.
- Fast-forward semantics.
- Semantic versus textual merge conflicts.
- GitHub Merge Queue.
- Merge-group validation.
- Native GitHub Actions events.
- Immutable commit selection.
- TOCTOU races.
- Parallel validation.
- Serialized critical sections.
- Idempotency.
- Monotonicity.
- State replication versus event replication.
- Safety versus liveness.
- Conditional eventual consistency.

Explain specifically:

1. Why independently passing PRs can produce a failing combined state.
2. How GitHub Merge Queue addresses this integration race.
3. Why a merge queue does not eliminate downstream workflow races.
4. Why workflow serialization alone is insufficient.
5. Why ancestry-aware synchronization remains correct under out-of-order execution.
6. Why exclusive downstream write access is necessary.
7. Why validation and synchronization must use the same immutable commit SHA.

Provide Mermaid architecture, sequence and concurrency diagrams.

Use compact Git commit graphs and carefully selected examples.

## 26. Implementation Phases

### Phase 1 — Git algorithm

Implement the portable synchronization script and local test harness.

Execute all ancestry, idempotency and processing-permutation tests.

### Phase 2 — Source integration controls

Implement the demonstration application, PR CI workflow, merge-group validation and GitHub Merge Queue configuration.

### Phase 3 — Downstream synchronization

Implement post-merge validation, immutable SHA propagation, job-level concurrency, synchronization state machine and reconciliation.

### Phase 4 — Enterprise security

Configure the GitHub App, repository rulesets, exclusive writer permissions and destination workflow isolation.

### Phase 5 — End-to-end verification

Execute the mandatory GitHub Enterprise acceptance tests.

Produce a concise evidence report demonstrating both source and downstream concurrency correctness.

### Future phase — Bitbucket

Document the authentication and destination configuration changes required for Bitbucket integration.

Do not implement Bitbucket, Git LFS or bidirectional synchronization during the current POC.

## 27. Execution Instructions

Begin with:

1. Architectural overview.
2. Established requirements and proposed design decisions.
3. Identification of both concurrency problems.
4. Formal synchronization invariants.
5. Synchronization state machine.
6. Implementation plan.

Then implement the project incrementally.

Execute the local automated tests before hosted integration.

Provide exact Git commands, GitHub CLI commands and GitHub Enterprise UI configuration instructions.

Verify platform-specific behavior against current official documentation.

Only perform hosted changes when authorized access is available.

Do not invent action commit hashes, platform capabilities, test results or successful configuration outcomes.

Keep the implementation as simple as possible while satisfying both concurrency correctness boundaries.

The final deliverable is a working, verified and understandable repository synchronization POC, not an enterprise synchronization framework.
