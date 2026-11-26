# Failure Handling & Rollback

Plan for failure before running the workflow. Identify the last safe checkpoint, artifacts created or modified, partial state, cleanup safety, and recovery method. Preserve logs and evidence before rollback when possible.

Test: invalid input; missing dependency; permission failure; interruption; partial completion; rerun after success; rerun after failure; and rollback failure. Report what was restored and what remains uncertain. Do not claim atomicity unless the implementation and tests establish it.
