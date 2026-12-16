# Spec Delta

## MODIFIED Requirements

### Requirement: OrcaVault run events are matched per environment
Each environment SHALL alert on the `OrcaVaultRunFinished` event (source `orcahouse.orcavault`)
that `infra/workload/orcavault-run` sends, as defined in the `orcavault-run` spec. It SHALL match
only events whose `detail.environment` is its own, because both environments send to the same
default bus.

#### Scenario: Other environment's run
- **WHEN** a prod run fails
- **THEN** only prod's `orcavault-run-failed` rule matches, and `#alerts-dev` gets nothing
