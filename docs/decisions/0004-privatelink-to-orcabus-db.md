# 4. PrivateLink to the OrcaBus DB, not VPC peering or transit gateway

- Status: Accepted
- Date: 2026-12-15 (recorded after the fact)

## Context

The warehouse account needs a private connection to the OrcaBus Aurora database in the UMCCR
prod account for DMS CDC. Recorded after the fact, from the stack READMEs and commits. In
May 2026 we tried four options in turn:

- A dedicated `warehouse-vpc`: dropped in favour of the existing UniMelb `UomPrimaryVpc`.
- VPC peering (`peer-main-vpc`): blocked by a UniMelb SCP denying `ec2:AcceptVpcP*`,
  `ec2:CreateVpcP*` and `ec2:ModifyVpcP*`.
- Transit gateway (`transit-gateways`): blocked by a UniMelb SCP denying `ec2:CreateTran*`.
- A VPC endpoint service over AWS PrivateLink (`endpoint-services/orcabus-db`,
  [PR #232](https://github.com/umccr/orcahouse/pull/232)): works within the SCPs.

## Decision

The warehouse uses `UomPrimaryVpc` and reaches the OrcaBus DB through the PrivateLink endpoint
service in `infra/service/vpc/endpoint-services/orcabus-db`. The other three VPC stacks were
destroyed and stay in the repo as **not in use**, without lock files.

## Consequences

- The connection is one-way, to one service (the database port), not a routed network.
- Each further cross-account service needs its own endpoint service.
- Reviving peering or a transit gateway first needs the SCPs to change. Confirm before touching
  those stacks.
