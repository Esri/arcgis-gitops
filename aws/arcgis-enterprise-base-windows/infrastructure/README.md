# Infrastructure Terraform Module for base ArcGIS Enterprise on Windows

The Terraform module creates AWS resources for base ArcGIS Enterprise deployment on Windows platform.

![Base ArcGIS Enterprise on Windows / Infrastructure](arcgis-enterprise-base-windows-infrastructure.png "Base ArcGIS Enterprise on Windows / Infrastructure")

The module launches two (or one, if "is_ha" input variable is set to false) SSM-managed ArcGIS EC2 instances and one dedicated Windows file-server EC2 instance. The file server is always owned by this base deployment, runs in the primary ArcGIS subnet, and uses its own security group. Base deployments cannot reference a file server from another deployment.

Primary and standby EC2 instances are created after the fileserver module completes,
including its DNS/access rules and successful C:/D: disk preparation. Disk
readiness does not prove application-level SMB/service readiness.

The EC2 instances are launched from images retrieved from "/arcgis/${var.enterprise_id}/images/${var.deployment_id}/{instance role}" SSM parameters.
The images must be created by the Packer Template for Base ArcGIS Enterprise on Windows.

Primary, optional standby, and the owned file server use the shared
[Windows disk preparation module](../../modules/prepare_windows_disks/README.md).
On every infrastructure apply, Terraform waits for SSM to verify and expand C:
then D: on each instance. Data disks are identified by their actual `/dev/sdf`
EBS volume IDs, not disk numbers. The file server is prepared inside its owning
module before application instances are created; monitoring waits for all roles.

For the EC2 instances the module creates "A" records in the VPC Route 53 private hosted zone
to make the instances addressable using permanent DNS names.

The module creates target groups that target the EC2 instances and associates the target groups with the deployment's load balancer listeners.

> Note that the EC2 instance will be terminated and recreated if the infrastructure terraform module is applied again after the SSM parameter value was modified by a new image build.

For portal content and object store the module creates S3 buckets named `${namespace}-portal-content` and `${namespace}-object-store` and stores their names in SSM parameters.

The deployment's Monitoring Subsystem consists of:

* A CloudWatch log group
* CloudWatch agent on the EC2 instances that sends the system and Chef run logs to the log group as well as memory and disk utilization on the EC2 instances.
* A CloudWatch dashboard that displays the CloudWatch metrics and logs of the deployment.

The module also creates an AWS backup plan for the deployment that backs up all the EC2 instances and S3 buckets in the enterprise's backup vault.
All the created AWS resources are tagged with ArcGISEnterpriseID and ArcGISDeploymentID tags.

## Requirements

On the machine where Terraform is executed:

* Terraform 1.17.3 or later.
* Python 3.8 or later with [AWS SDK for Python (Boto3)](https://aws.amazon.com/sdk-for-python/) package must be installed
* Path to aws/scripts directory must be added to PYTHONPATH
* AWS credentials must be configured

## Troubleshooting

Use Session Manager connection in AWS Console for SSH access to the EC2 instances.

## SSM Parameters

The module reads the following SSM parameters:

| SSM parameter name | Description |
|--------------------|-------------|
| /arcgis/${var.enterprise_id}/${var.ingress_id}/alb/arn | ARN of the application load balancer |
| /arcgis/${var.enterprise_id}/${var.ingress_id}/alb/security-group-id | Security group ID of the application load balancer |
| /arcgis/${var.enterprise_id}/${var.ingress_id}/ingress-fqdn | Fully qualified domain name of the ingress |
| /arcgis/${var.enterprise_id}/backup/vault-name | Name of the AWS Backup vault |
| /arcgis/${var.enterprise_id}/iam/backup-role-arn | ARN of IAM role used by AWS Backup service |
| /arcgis/${var.enterprise_id}/iam/instance-profile-name | IAM instance profile name |
| /arcgis/${var.enterprise_id}/images/${var.deployment_id}/portal-web-context | Portal for ArcGIS web context |
| /arcgis/${var.enterprise_id}/images/${var.deployment_id}/fileserver | Base Windows AMI ID for the dedicated file server |
| /arcgis/${var.enterprise_id}/images/${var.deployment_id}/primary | Primary EC2 instance AMI ID |
| /arcgis/${var.enterprise_id}/images/${var.deployment_id}/server-web-context | ArcGIS Server web context |
| /arcgis/${var.enterprise_id}/images/${var.deployment_id}/standby | Standby EC2 instance AMI ID |
| /arcgis/${var.enterprise_id}/s3/logs | S3 bucket for SSM commands output |
| /arcgis/${var.enterprise_id}/vpc/hosted-zone-id | VPC hosted zone ID |
| /arcgis/${var.enterprise_id}/vpc/id | VPC ID |
| /arcgis/${var.enterprise_id}/vpc/subnets | IDs of VPC subnets |

The module writes the following SSM parameters:

| SSM parameter name | Description |
|--------------------|-------------|
| /arcgis/${var.enterprise_id}/${var.deployment_id}/backup-plan-id | Backup plan ID for the deployment |
| /arcgis/${var.enterprise_id}/${var.deployment_id}/content-s3-bucket | Portal for ArcGIS content store S3 bucket |
| /arcgis/${var.enterprise_id}/${var.deployment_id}/ingress-fqdn | Fully qualified domain name of the ingress |
| /arcgis/${var.enterprise_id}/${var.deployment_id}/deployment-url | Portal for ArcGIS URL of the deployment |
| /arcgis/${var.enterprise_id}/${var.deployment_id}/object-store-s3-bucket | Object store S3 bucket |
| /arcgis/${var.enterprise_id}/${var.deployment_id}/namespace | Persistent deployment namespace for resource names and fileserver subfolders |
| /arcgis/${var.enterprise_id}/${var.deployment_id}/security-group-id | Deployment security group ID |
| /arcgis/${var.enterprise_id}/${var.deployment_id}/server-web-context | ArcGIS Server web context |
| /arcgis/${var.enterprise_id}/${var.deployment_id}/portal-web-context | Portal for ArcGIS web context |
| /arcgis/${var.enterprise_id}/${var.deployment_id}/fileserver/instance-arn | Dedicated file-server EC2 instance ARN |
| /arcgis/${var.enterprise_id}/${var.deployment_id}/fileserver/instance-id | Dedicated file-server EC2 instance ID |
| /arcgis/${var.enterprise_id}/${var.deployment_id}/fileserver/private-dns | Dedicated file-server private DNS name |
| /arcgis/${var.enterprise_id}/${var.deployment_id}/fileserver/security-group-id | Dedicated file-server security group ID |

## Providers

| Name | Version |
|------|---------|
| aws | ~> 6.75.0 |
| random | ~> 3.9.1 |

## Modules

| Name | Source | Version |
|------|--------|---------|
| cw_agent | ../../modules/cw_agent | n/a |
| dashboard | ../../modules/dashboard | n/a |
| ec2_fileserver | ../../modules/ec2_fileserver | n/a |
| enterprise_core_info | ../../modules/enterprise_core_info | n/a |
| prepare_primary_disks | ../../modules/prepare_windows_disks | n/a |
| prepare_standby_disks | ../../modules/prepare_windows_disks | n/a |
| portal_https_alb_target | ../../modules/alb_target_group | n/a |
| security_group | ../../modules/security_group | n/a |
| server_https_alb_target | ../../modules/alb_target_group | n/a |

## Windows provisioning logs

Windows guest preparation sends SSM stdout and stderr only to the private
enterprise S3 log bucket under `<deployment>/disk-preparation/<role>/`. Terraform
prints both streams after the command finishes, including on failure. The
managed CloudWatch agent setup command also replays its streams from S3.

Disk preparation targets the enterprise, deployment, and machine-role tags.
The runner validates each matching instance's data volume and waits for every
invocation. It needs EC2 instance/volume discovery, SSM readiness,
`ssm:SendCommand`, `ssm:ListCommandInvocations`, and S3 list/read access to the
deployment's log prefix. The instances need S3 write
access to that prefix. No CloudWatch Logs access is needed for provisioning
output; existing CloudWatch monitoring is unchanged. Restrict CI
log access as for the backing logs; the streams are not Terraform outputs.
Before retrying a timeout, confirm the original command is no longer running.
If a legacy State Manager association still exists, follow the
[disk module upgrade procedure](../../modules/prepare_windows_disks/README.md#upgrade-from-state-manager)
before the first full apply.

## Resources

| Name | Type |
|------|------|
| [aws_backup_plan.deployment_backup](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/backup_plan) | resource |
| [aws_backup_selection.infrastructure](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/backup_selection) | resource |
| [aws_instance.primary](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/instance) | resource |
| [aws_instance.standby](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/instance) | resource |
| [aws_network_interface.primary](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/network_interface) | resource |
| [aws_network_interface.standby](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/network_interface) | resource |
| [aws_route53_record.primary](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_record) | resource |
| [aws_route53_record.standby](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_record) | resource |
| [aws_s3_bucket.object_store](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket) | resource |
| [aws_s3_bucket.portal_content](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket) | resource |
| [aws_s3_bucket_ownership_controls.object_store](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_ownership_controls) | resource |
| [aws_s3_bucket_ownership_controls.portal_content](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_ownership_controls) | resource |
| [aws_s3_bucket_versioning.object_store](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_versioning) | resource |
| [aws_s3_bucket_versioning.portal_content](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_versioning) | resource |
| [aws_ssm_parameter.backup_plan_id](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssm_parameter) | resource |
| [aws_ssm_parameter.deployment_url](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssm_parameter) | resource |
| [aws_ssm_parameter.ingress_fqdn](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssm_parameter) | resource |
| [aws_ssm_parameter.namespace](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssm_parameter) | resource |
| [aws_ssm_parameter.object_store_s3_bucket](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssm_parameter) | resource |
| [aws_ssm_parameter.portal_content_s3_bucket](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssm_parameter) | resource |
| [aws_ssm_parameter.security_group_id](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssm_parameter) | resource |
| [random_id.unique_name_suffix](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/id) | resource |
| [aws_ami.ami](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/ami) | data source |
| [aws_ssm_parameter.alb_arn](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/ssm_parameter) | data source |
| [aws_ssm_parameter.alb_ingress_fqdn](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/ssm_parameter) | data source |
| [aws_ssm_parameter.alb_security_group_id](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/ssm_parameter) | data source |
| [aws_ssm_parameter.backup_role_arn](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/ssm_parameter) | data source |
| [aws_ssm_parameter.backup_vault_name](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/ssm_parameter) | data source |
| [aws_ssm_parameter.portal_web_context](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/ssm_parameter) | data source |
| [aws_ssm_parameter.primary_ami](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/ssm_parameter) | data source |
| [aws_ssm_parameter.server_web_context](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/ssm_parameter) | data source |
| [aws_ssm_parameter.standby_ami](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/ssm_parameter) | data source |
| aws_ami.application | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| aws_region | AWS region ID | `string` | n/a | yes |
| allow_data_disk_rebind | Allow application data disk bindings to be replaced during an approved AWS Backup recovery | `bool` | `false` | no |
| backup_retention | Number of days to retain backups | `number` | `14` | no |
| backup_schedule | Backup schedule in cron format | `string` | `"cron(0 0 * * ? *)"` | no |
| deployment_id | ArcGIS Enterprise deployment ID | `string` | `"enterprise-base-windows"` | no |
| enterprise_id | ArcGIS Enterprise ID | `string` | `"arcgis"` | no |
| fileserver_data_disk_iops | Data EBS volume IOPS for the dedicated file-server VM | `number` | `10000` | no |
| fileserver_data_disk_size | Data EBS disk size in GiB, at least the file-server image disk size | `number` | `1024` | no |
| fileserver_data_disk_throughput | Data EBS throughput in MiB/s for the dedicated file-server VM | `number` | `250` | no |
| fileserver_data_disk_type | Data EBS volume type for the dedicated file-server VM | `string` | `"gp3"` | no |
| fileserver_instance_type | EC2 instance type for the dedicated Windows file-server VM | `string` | `"m7i.xlarge"` | no |
| ingress_id | ArcGIS Enterprise ingress ID | `string` | `"enterprise-ingress"` | no |
| instance_type | EC2 instance type | `string` | `"m7i.2xlarge"` | no |
| is_ha | If true, the deployment is in high availability mode | `bool` | `true` | no |
| key_name | EC2 key pair name | `string` | n/a | yes |
| os_disk_iops | OS gp3 disk IOPS, including the file server | `number` | `3000` | no |
| os_disk_size | OS capacity in GiB, including the file server | `number` | `256` | no |
| os_disk_throughput | OS gp3 throughput in MiB/s, including the file server | `number` | `125` | no |
| os_disk_type | OS disk type (gp3) | `string` | `"gp3"` | no |
| data_disk_iops | Primary/standby data disk IOPS | `number` | `3000` | no |
| data_disk_size | Primary/standby data capacity in GiB; at least the image size | `number` | `1024` | no |
| data_disk_throughput | Primary/standby throughput in MiB/s, gp3 only | `number` | `125` | no |
| data_disk_type | Primary/standby data disk type (gp3, io1, io2) | `string` | `"gp3"` | no |
| subnet_ids | EC2 instances subnet IDs (by default, the first two private VPC subnets are used) | `list(string)` | `[]` | no |

## Outputs

| Name | Description |
|------|-------------|
| deployment_url | Portal for ArcGIS URL of the deployment |
| fileserver_private_dns | Private DNS name of the dedicated Windows file-server VM |
| fileserver_security_group_id | Dedicated Windows file-server security group ID |
| security_group_id | EC2 security group ID |
