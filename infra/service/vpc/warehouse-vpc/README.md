> **Not deployed.** The warehouse reaches the OrcaBus DB over PrivateLink instead, see
> [decision 0004](../../../../docs/decisions/0004-privatelink-to-orcabus-db.md). Do not revive this stack without a maintainer.

# FIXME

* Pivoted back to use `UomPrimaryVpc`.
* This stack has been `terraform destroy` and _NOT IN USE_ for now.



---



# warehouse-vpc

```
export AWS_PROFILE=unimelb-warehouse-prod-owner

terraform plan
terraform apply
```

Notes:
* Uses the terraform module from https://github.com/terraform-aws-modules/terraform-aws-vpc
* Requires a platform owner
* Does not use terraform workspace
* Uses the central terraform state bucket for state storage and locking
