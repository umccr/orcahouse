# lakeformation Specification

## Purpose

Access to the warehouse's data lake tables is decided only by Lake Formation grants, which name
each role or account and what it may do on each Glue database. Prod mart data reaches the UMCCR
prod account only through an explicit cross-account share.

## Requirements

### Requirement: Lake Formation only mode
In the warehouse account `115253169271`, Lake Formation SHALL be the only access control for data
lake tables: new databases and tables SHALL get no default permissions for `IAMAllowedPrincipals`.
The data lake administrators SHALL be the SSO `AWSAdministratorAccess` and `PlatformOwnerAccess`
roles.

#### Scenario: Role with IAM access only
- **WHEN** a role with IAM `glue:*` and S3 read permissions, but no Lake Formation grant, queries a new table
- **THEN** it is denied

### Requirement: Registered data lake locations
These S3 locations SHALL be registered with Lake Formation, using its service-linked role, so it
vends credentials for them: the OrcaVault prod mart (`orcavault-prod-warehouse-…/v1/parquet/mart`)
and the OncoVault dev and prod marts (`oncovault-<env>-warehouse-…/v1/tables/oncovault_<env>_mart`).

#### Scenario: Consumer reads the prod mart
- **WHEN** a granted consumer reads a table of `orcavault_prod_mart`
- **THEN** Lake Formation vends temporary credentials for its S3 location

### Requirement: Warehouse databases
The warehouse databases SHALL be `data_portal`, `default`, `oncovault_dev_dcl`,
`oncovault_dev_mart`, the five `orcabus_<database>` CDC databases, `orcavault_dev_mart`,
`orcavault_prod_mart` and `tidywigits`. The run databases SHALL be `orcavault_run_dev` and
`orcavault_run_prod`.

#### Scenario: Database not listed
- **WHEN** a Glue database exists but is not in either list
- **THEN** none of the grants below apply to it

### Requirement: Developers build in the warehouse databases
The SSO `AWSPowerUserAccess` role SHALL have `DESCRIBE`, `CREATE_TABLE`, `ALTER` and `DROP` on
each warehouse database, and `SELECT`, `INSERT`, `ALTER`, `DROP` and `DELETE` on its tables, so
developers can build dbt models there.

#### Scenario: Developer reads CDC
- **WHEN** a PowerUser queries a table in `orcabus_example_manager`, a listed CDC database
- **THEN** the query is allowed

### Requirement: Run results are read-only to developers
The SSO `AWSPowerUserAccess` role SHALL have only `DESCRIBE` on the run databases and `DESCRIBE`
and `SELECT` on their tables. No role other than it and the administrators SHALL be granted the
run databases here.

#### Scenario: Developer changes a run result
- **WHEN** a PowerUser tries to drop or alter a table in `orcavault_run_prod`
- **THEN** it is denied

### Requirement: Administrators have full access
The SSO `AWSAdministratorAccess` role SHALL have `ALL` on every warehouse and run database and
their tables.

#### Scenario: Admin repairs a table
- **WHEN** an administrator alters a table in `orcavault_run_dev`
- **THEN** it is allowed

### Requirement: Redshift and Aurora read the warehouse databases
The Redshift namespace roles `dev-redshift-namespace-role` and `prod-redshift-namespace-role`,
and the Aurora analytics roles `orcanexus-dev-aurora-analytics-role` and
`orcanexus-prod-aurora-analytics-role`, SHALL each have `DESCRIBE` on every warehouse database and
`SELECT` and `DESCRIBE` on its tables. This stack SHALL grant them no write permission.

#### Scenario: Redshift reads CDC
- **WHEN** the prod workgroup queries `orcabus_example_manager` through Spectrum
- **THEN** the query is allowed, and it cannot write to the table

### Requirement: The prod mart is shared with umccr-prod
Through the RAM share `lakeformation-warehouse-share`, the warehouse SHALL share the Glue
databases `orcavault_prod_mart` and `oncovault_dev_mart` with the UMCCR prod account
`472057503814`, and only those. That account SHALL have `DESCRIBE` on each database and `SELECT`
and `DESCRIBE` on its tables, with grant option, so it can grant its own roles.

#### Scenario: Unshared database
- **WHEN** the consumer account tries to read `orcavault_dev_mart`
- **THEN** it is not shared, and it is denied

### Requirement: The consumer reads through resource links
In the UMCCR prod account, the Glue databases `mart` and `result` SHALL be resource links to the
warehouse's `orcavault_prod_mart` and `oncovault_dev_mart`. The SSO `ProdOperator` and
`ProdDataExplorer` roles SHALL have `DESCRIBE` on each link and `SELECT` and `DESCRIBE` on the
linked warehouse tables.

#### Scenario: Analyst queries the mart
- **WHEN** a ProdDataExplorer user queries `mart.example_table` in Athena in the UMCCR prod account
- **THEN** they read the warehouse's `orcavault_prod_mart.example_table`, read-only

#### Scenario: Recreate the links
- **WHEN** the resource links are destroyed and applied again
- **THEN** no warehouse data is changed or deleted
