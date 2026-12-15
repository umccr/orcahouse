# EC2 account-wide resources

The account-wide prerequisites for EC2 in the warehouse account: the SSM instance profile, the
EC2 Instance Connect Endpoint, and the security group rule that allows SSH within
`UomPrimaryVpcEndpoints`. Used by [warehouse-mgmt](../warehouse-mgmt/README.md).

## Deploy

```
export AWS_PROFILE=unimelb-warehouse-prod-admin

terraform init
terraform plan
terraform apply
```
