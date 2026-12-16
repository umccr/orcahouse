# VPC endpoint service for orcabus-db

A VPC endpoint service for the OrcaBus Aurora PostgreSQL database, in the UMCCR prod account,
and its interface endpoint in the warehouse account's `UomPrimaryVpc`: the cross-account private
connection that DMS uses, over AWS PrivateLink
([decision 0004](../../../../../docs/decisions/0004-privatelink-to-orcabus-db.md); pattern:
[RDS across accounts with PrivateLink](https://aws.amazon.com/blogs/database/access-amazon-rds-across-aws-accounts-using-aws-privatelink-network-load-balancer-and-amazon-rds-proxy/)).

Part of [openspec/specs/cdc-ingest](../../../../../openspec/specs/cdc-ingest/spec.md).

## Deploy

It needs an SSO session for both accounts. The state is in the warehouse account.

```
export AWS_PROFILE=umccr-prod-admin
aws sso login

export AWS_PROFILE=unimelb-warehouse-prod-admin
aws sso login

terraform init
terraform plan
terraform apply
```

## Operating

- **Connect** with the consumer side's `vpce_dns_names` output (`terraform output`).
- **Test the connection** from an EC2 instance in the private subnets, such as the
  [management host](../../../ec2/warehouse-mgmt/README.md):

  ```
  nc -vz <vpce-dns-name>.vpce.amazonaws.com 5432
  ```
