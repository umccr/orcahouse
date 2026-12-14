# OrcaHouse architecture

The Redshift + data lake warehouse in the UniMelb warehouse account `115253169271`. For the
system design and user guide, see [orcahouse-doc](https://github.com/umccr/orcahouse-doc).
For the stack layout, see [infra/](../infra/README.md).

## Data flow

```
 UMCCR prod account                    Warehouse account 115253169271
┌──────────────────┐   PrivateLink   ┌──────────────────────────────────────────────────────────┐
│ OrcaBus Aurora   │────────────────▶│ service/dms/orcabus-db                                   │
│                  │  service/vpc/   │   CDC as Parquet ──▶ service/s3/landing-zone             │
│                  │  endpoint-      │                                │                         │
│                  │  services/      │ service/glue-crawler/orcabus-db ▼                        │
│                  │  orcabus-db     │   Glue DBs orcabus_<db>                                  │
│                  │                 │                                │                         │
│                  │                 │ workload/orcavault-run (daily, per env)                  │
│                  │                 │   1. start the CDC crawlers, wait                        │
│                  │                 │   2. dbt build on ECS Fargate ──▶ service/redshift       │
│                  │                 │      (umccr/orcavault)            orcavault DB           │
│                  │                 │   3. UNLOAD mart ──▶ service/s3/orcavault                │
│                  │                 │        parquet/ ─▶ service/glue-crawler/orcavault-db     │
│                  │                 │                     Glue DB orcavault_<env>_mart         │
│                  │                 │        csv/     ─▶ OrcaGlue spreadsheet-mart-tables     │
│                  │                 │   4. OrcaVaultRunFinished event                          │
│                  │  LF resource    │                                                          │
│ service/lake-    │◀────links───────│ service/lakeformation/environments/warehouse (RAM grants)│
│ formation/envs/  │                 │                                                          │
│ umccr-prod       │                 │ shared/notification: failures ──▶ Slack (Amazon Q)       │
└──────────────────┘                 └──────────────────────────────────────────────────────────┘
```

- Non-RDBMS sources (spreadsheets, CSV → TSA) are loaded by
  [OrcaGlue](https://github.com/umccr/orcaglue), which keeps its Pulumi state in
  `service/s3/pulumi-state`.
- Redshift is reached through the bastion, `service/ec2/warehouse-mgmt`.
- Each step has its own README with the details, e.g.
  [workload/orcavault-run](../infra/workload/orcavault-run/README.md).
