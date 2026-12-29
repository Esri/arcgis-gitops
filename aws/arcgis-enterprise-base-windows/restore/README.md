# Restore Terraform Module for Base ArcGIS Enterprise on Windows

The Terraform module restores from backup base ArcGIS Enterprise deployment on Windows platform.

The module runs WebGISDR utility with 'import' option on primary EC2 instance of the deployment.

The backup is retrieved from the backup S3 bucket of the enterprise specified by "backup_enterprise_id" input variable.

Staging uses the target deployment's namespace and fileserver at `\\${fileserver_hostname}\${namespace}\arcgisbackup\webgisdr`, independently of the source backup enterprise.

## Requirements

* Terraform 1.17.3 or later.

The base ArcGIS Enterprise must be configured on the deployment by application terraform module for base ArcGIS Enterprise on Windows.

On the machine where Terraform is executed:

* Python 3.8 or later with [AWS SDK for Python (Boto3)](https://aws.amazon.com/sdk-for-python/) package must be installed
* Path to aws/scripts directory must be added to PYTHONPATH
* AWS credentials must be configured

## SSM Parameters

The module reads the following SSM parameters:

| SSM parameter name | Description |
|--------------------|-------------|
| /arcgis/${var.backup_enterprise_id}/s3/backup | Backup S3 bucket |
| /arcgis/${var.enterprise_id}/${var.deployment_id}/fileserver/private-dns | Private DNS name of this base deployment's recovered dedicated file server |
| /arcgis/${var.enterprise_id}/${var.deployment_id}/namespace | Target deployment namespace for WebGISDR staging |
| /arcgis/${var.enterprise_id}/s3/logs | S3 bucket for SSM command output |

## Providers

| Name | Version |
|------|---------|
| aws | ~> 6.75.0 |

## Modules

| Name | Source | Version |
|------|--------|---------|
| arcgis_enterprise_webgisdr_import | ../../modules/run_chef | n/a |
| backup_enterprise_core_info | ../../modules/enterprise_core_info | n/a |

## Resources

| Name | Type |
|------|------|
| aws_ssm_parameter.fileserver_private_dns | data source |
| aws_ssm_parameter.namespace | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| admin_password | Portal for ArcGIS administrator user password | `string` | n/a | yes |
| admin_username | Portal for ArcGIS administrator user name | `string` | `"siteadmin"` | no |
| aws_region | AWS region ID | `string` | n/a | yes |
| backup_enterprise_id | ArcGIS Enterprise ID of the backup to restore from | `string` | `"arcgis"` | no |
| backup_restore_mode | Type of backup | `string` | `"backup"` | no |
| deployment_id | Deployment ID | `string` | `"enterprise-base-windows"` | no |
| enterprise_id | ArcGIS Enterprise ID | `string` | `"arcgis"` | no |
| execution_timeout | Execution timeout in seconds | `number` | `36000` | no |
| portal_admin_url | Portal for ArcGIS administrative URL | `string` | `"https://localhost:7443/arcgis"` | no |
| run_as_password | Password for the account used to run Portal for ArcGIS | `string` | n/a | yes |
| run_as_user | User name for the account used to run Portal for ArcGIS | `string` | `"arcgis"` | no |

## Outputs

No outputs.
