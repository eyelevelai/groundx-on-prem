# Extraction worker request limits

Set `requestLimit` on the workflow engine. A value of one lets one agent step
run at a time for that workflow across all workers. Other workflows can run
while a step waits. Workflows without a positive limit run as before.

For upgrades and rollbacks, choose a quiet window when limited workflows have finished and no new
submissions are expected during the rollout. If traffic is continuous, hold
those workflows, let active extractions finish and resume after all agent
workers are updated. If the old workers predate marked failure recovery,
replace all agent consumers together and drain marked recoveries before rollback.

By default, a step that waits four hours (14,400 seconds) for a slot reports an extraction failure. To
change that deadline, set `extract.agent.requestLimitWaitSeconds` in your
deployment values. The setting does not change the model execution timeout.
