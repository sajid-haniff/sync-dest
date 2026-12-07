# Architecture
```mermaid
flowchart TD
 PR[PRs] --> MQ[Merge queue and merge-group CI]
 MQ --> H[Source develop]
 H --> V[Post-merge validation of exact SHA]
 V --> Q[Serialized synchronization job]
 Q --> G[Ancestry state machine]
 G --> D[Destination develop]
 D --> R[Independent remote verification]
```
Source integration and destination replication are separate consistency boundaries. The downstream job consumes only the SHA output of a successful validation job. Source history and destination state are refreshed inside the critical section without changing the selected target. Only the exact destination develop ref is pushed.
