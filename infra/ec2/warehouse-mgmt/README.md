# Warehouse Management Instance

```
export AWS_PROFILE=unimelb-warehouse-prod-admin

terraform init
terraform plan
terraform apply
terraform destroy
```

Testing

```
terraform fmt -check
terraform validate
terraform test
```

## Usage

Use this management host to reach the warehouse databases (e.g. Redshift Serverless) from your machine.

```
export AWS_PROFILE=unimelb-warehouse-prod-admin
```

```
aws ec2 describe-instances \
    --filters 'Name=tag:Name,Values=orcahouse-mgmt-*' \
    --output text \
    --query 'Reservations[*].Instances[*].InstanceId'
```

### Method 1: Using SSM

```
aws ssm start-session --target <INSTANCE_ID>
```

```
aws ssm start-session --target <INSTANCE_ID> \
 --document-name AWS-StartPortForwardingSessionToRemoteHost \
 --parameters '{"portNumber":["5439"],"localPortNumber":["9439"],"host":["<REPLACEME>.ap-southeast-2.redshift-serverless.amazonaws.com"]}'
```

* https://awscli.amazonaws.com/v2/documentation/api/latest/reference/ssm/start-session.html
* https://aws.amazon.com/blogs/mt/use-port-forwarding-in-aws-systems-manager-session-manager-to-connect-to-remote-hosts/

### Method 2: Using EICE

_To make this method work, first add your SSH public key to `~/.ssh/authorized_keys` via SSM start-session._

```
aws ec2-instance-connect open-tunnel --local-port 2222 --instance-id <INSTANCE_ID>
```

* https://awscli.amazonaws.com/v2/documentation/api/latest/reference/ec2-instance-connect/index.html
* https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/ec2-instance-connect-methods.html
