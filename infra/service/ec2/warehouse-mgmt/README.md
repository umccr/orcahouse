# Warehouse management host

The bastion host `orcahouse-mgmt-*` in the private subnets, used to reach the warehouse
databases (e.g. Redshift Serverless) from your machine through SSM or EC2 Instance Connect.

## Deploy

```
export AWS_PROFILE=unimelb-warehouse-prod-admin

terraform init
terraform plan
terraform apply
```

## Operating

- **Connect through it**, with SSM port forwarding or an EICE tunnel:
  [docs/ops/ec2-warehouse-mgmt-connect.md](../../../../docs/ops/ec2-warehouse-mgmt-connect.md).
