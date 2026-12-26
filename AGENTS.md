# For agents

This repository holds the files of the planner apps' releases, and builds the server's container images from them. The release workflows of the apps write them; never change or delete one by hand.

## Faults found on the way

- **Write every fault down** as an issue in the repository it is in, as soon as it is found: what happens, where, how to see it again. Look first whether it is there already.
- **The task comes first,** the faults after it. A fault goes first only if it has a direct effect on the task, for example because it breaks its tests or its CI.
- **The pull request that mends one names it** (`Closes #55`).
