# Python Scripts

The Terraform modules and Packer templates use python scripts to invoke AWS and ArcGIS web services.

The scripts require Python 3.8 or later with [AWS SDK for Python (Boto3)](https://aws.amazon.com/sdk-for-python/) package installed.

The scripts retrieve AWS credentials and region from environment variables:

* AWS_ACCESS_KEY_ID - an AWS access key associated with an AWS IAM account
* AWS_SECRET_ACCESS_KEY - the secret key associated with the access key
* AWS_DEFAULT_REGION - code of the default AWS region

## delete_deployment_amis

Deletes AMIs used by the specified deployment and SSM parameters referencing the AMIs.

usage:

```shell
python -m delete_deployment_amis [-h] [-s ENTERPRISE_ID] [-d DEPLOYMENT_ID]
```

options:

```shell
  -h, --help            show this help message and exit
  -s ENTERPRISE_ID      ArcGIS Enterprise ID
  -d DEPLOYMENT_ID      ArcGIS Enterprise deployment ID
```

## download_files

Downloads files from public URLs and My Esri to local filesystem.

Usage:

```shell
python -m download_files [-h] [-u USERNAME] [-p PASSWORD] -f FILES [-d DOWNLOAD_DIRECTORY]
```

Options:

```shell
  -h, --help            show this help message and exit
  -u USERNAME           My Esri user name
  -p PASSWORD           My Esri user password
  -f FILES              Index JSON file path
  -d DOWNLOAD_DIRECTORY Directory to download files to
```

> Alternatively, the My Esri credentials can be set using ARCGIS_ONLINE_USERNAME and ARCGIS_ONLINE_PASSWORD environment variables.

## downloads_api

My Esri Downloads API repository client.

## patch_notification

Queries the Esri patch notification service for patches for a given set of products and versions.

## publish_artifact

Retrieves AMI ID from packer-manifest.json file and saves in SSM parameter.

usage:

```shell
python -m publish_artifact [-h] [-p PARAMETER] [-f MANIFEST] [-r PACKER_RUN_UUID]
```

options:

```shell
  -h, --help          show this help message and exit
  -p PARAMETER        SSM parameter name
  -f MANIFEST         packer-manifest.json file path
  -r PACKER_RUN_UUID  Packer run UUID
```

## recover_deployment

Recovers deployment from AWS Backup.

The script:

1. Finds the latest recovery points for S3 buckets, DynamoDB tables, EFS file systems, and EC2 instances of the specified deployment using the deployment tags.
2. If the deployment uses a cloud-based config store, the script restores the config store DynamoDB table and S3 bucket into new resources and replaces the references in ArcGISConfigStores DynamoDB table.
3. Restores S3 buckets and, if any, EFS file systems from the AWS backup recovery points to the deployment's infrastructure resources.
4. Replaces AMI IDs in "/arcgis/{enterprise_id}/images/{deployment_id}/{role}" SSM parameters with the snapshot AMI IDs retrieved from the EC2 recovery points.

usage:

```shell
recover_deployment.py [-h] -s ENTERPRISE_ID -d DEPLOYMENT_ID [-c BACKUP_TIME] [-t]
```

options:

```shell
  -h, --help            show this help message and exit
  -s ENTERPRISE_ID, --enterprise-id ENTERPRISE_ID
                        ArcGIS Enterprise ID
  -d DEPLOYMENT_ID, --deployment-id DEPLOYMENT_ID
                        ArcGIS Enterprise deployment ID
  -c BACKUP_TIME, --backup-time BACKUP_TIME
                        Use recovery points that were created before the specified timestamp in ISO 8601 format (e.g., 2024-01-01T00:00:00Z)
  -t, --test-mode       Run in test mode without making changes.
```

## s3_copy_files

Copies files from the local file system, public URLs, My Esri, and ArcGIS patch repositories to an S3 bucket.

usage:

```shell
python -m s3_copy_files [-h] [-b BUCKET_NAME] [-u USERNAME] [-p PASSWORD] -f FILES
```

options:

```shell
  -h, --help      show this help message and exit
  -b BUCKET_NAME  S3 bucket name
  -u USERNAME     My Esri user name
  -p PASSWORD     My Esri user password
  -f FILES        Index JSON file path
```

My Esri credentials can also be specified with environment variables:

* ARCGIS_ONLINE_USERNAME - My Esri user name
* ARCGIS_ONLINE_PASSWORD - My Esri user password

Refer to the [repository index JSON file format](./manifest_json_file_format.md) for the JSON file specification.

## snapshot_deployment

Creates AMIs from deployment EC2 instances and stores the AMI IDs in SSM parameters.

usage:

```shell
python -m snapshot_deployment [-h] [-s ENTERPRISE_ID] [-d DEPLOYMENT_ID]
```

options:

```shell
  -h, --help            show this help message and exit
  -s ENTERPRISE_ID      ArcGIS Enterprise ID
  -d DEPLOYMENT_ID      ArcGIS Enterprise deployment ID
```

## ssm_bootstrap

Runs `<enterprise id>-bootstrap` SSM command on EC2 instances in a deployment with specified roles.

usage:

```shell
python -m ssm_bootstrap [-h] [-s ENTERPRISE_ID] [-d DEPLOYMENT_ID] [-m MACHINE_ROLES] [-c CHEF_CLIENT_URL] [-k CHEF_COOKBOOKS_URL] [-b S3_BUCKET]
```

options:

```shell
  -h, --help            show this help message and exit
  -s ENTERPRISE_ID      ArcGIS Enterprise ID
  -d DEPLOYMENT_ID      ArcGIS Enterprise deployment ID
  -m MACHINE_ROLES      Machine roles
  -c CHEF_CLIENT_URL    Chef client URL
  -k CHEF_COOKBOOKS_URL Chef cookbooks URL
  -b S3_BUCKET          Output S3 bucket
```

## ssm_clean_up

Runs `<enterprise id>-clean-up` SSM command on EC2 instances of a deployment in certain roles.

usage:

```shell
python -m ssm_clean_up [-h] [-s ENTERPRISE_ID] [-d DEPLOYMENT_ID] [-m MACHINE_ROLES] [-p SYSPREP] [-u UNINSTALL_CHEF_CLIENT] [-f DIRECTORIES] [-b S3_BUCKET]
```

options:

```shell
  -h, --help            show this help message and exit
  -s ENTERPRISE_ID      ArcGIS Enterprise ID
  -d DEPLOYMENT_ID      ArcGIS Enterprise deployment ID
  -m MACHINE_ROLES      Machine roles
  -p SYSPREP            Run sysprep script
  -u UNINSTALL_CHEF_CLIENT
                        Uninstall Chef/Cinc Client
  -f DIRECTORIES        Comma-separated list of local directories to clean up
  -b S3_BUCKET          Output S3 bucket
```

## ssm_cloudwatch_config

Runs AmazonCloudWatch-ManageAgent SSM command on all EC2 instances in a deployment.

With `--apply-output` (used by the Windows Terraform module), the script resolves the
deployment tags to pending or running EC2 instance IDs and checks that every ID is
online in SSM. It submits one command to that exact set (up to 50 instances),
waits for each invocation, and replays stdout and stderr from S3 into the apply
log. No `ssm:ListCommands` or `ssm:GetCommandInvocation` permission is required
for this path. Without the flag, the script continues to submit by tag.

If waiting for results fails, use the command ID in the apply log to check that
the previous command has finished before retrying.

usage:

```shell
python -m ssm_cloudwatch_config [-h] [-s ENTERPRISE_ID] [-d DEPLOYMENT_ID] [-p PARAMETER] [-b S3_BUCKET] [--apply-output]
```

options:

```shell
  -h, --help        show this help message and exit
  -s ENTERPRISE_ID  ArcGIS Enterprise ID
  -d DEPLOYMENT_ID  ArcGIS Enterprise deployment ID
  -p PARAMETER      SSM parameter name with CloudWatch agent configuration JSON
  -b S3_BUCKET      Output S3 bucket
  --apply-output    Collect both streams from all invocations
```

## ssm_efs_mount

Runs `<enterprise id>-efs-mount` SSM command on EC2 instances in a deployment with specified roles.

usage:

```shell
python -m ssm_efs_mount [-h] [-s ENTERPRISE_ID] [-d DEPLOYMENT_ID] [-m MACHINE_ROLES] [-i FILE_SYSTEM_ID] [-p MOUNT_POINT] [-b S3_BUCKET]
```

options:

```shell
  -h, --help          show this help message and exit
  -s ENTERPRISE_ID    ArcGIS Enterprise ID
  -d DEPLOYMENT_ID    ArcGIS Enterprise deployment ID
  -m MACHINE_ROLES    Machine roles
  -i FILE_SYSTEM_ID   EFS file system ID
  -p MOUNT_POINT      Mount point
  -b S3_BUCKET        Output S3 bucket
```

## ssm_install_awscli

Runs `<enterprise id>-install-awscli` SSM command on EC2 instances in a deployment with specified roles.

usage:

```shell
python -m ssm_install_awscli [-h] [-s ENTERPRISE_ID] [-d DEPLOYMENT_ID] [-m MACHINE_ROLES] [-b S3_BUCKET]
```

options:

```shell
  -h, --help        show this help message and exit
  -s ENTERPRISE_ID  ArcGIS Enterprise ID
  -d DEPLOYMENT_ID  ArcGIS Enterprise deployment ID
  -m MACHINE_ROLES  Machine roles
  -b S3_BUCKET      Output S3 bucket
```

## ssm_package

Runs AWS-ConfigureAWSPackage SSM command on EC2 instances in a deployment with specified roles.

Windows Installer contention (MSI exit code 1618) is retried up to three times after
30, 60, and 120 seconds. Each attempt waits for all invocations to finish and prints
its S3 output. Only instances that failed with 1618 are retried; other failures,
timeouts, and exhausted retries exit unsuccessfully. The Windows AWS CLI installation
document uses the same bounded backoff, checks the MSI exit code, and accepts 0 and
3010 (success with reboot required) without automatically rebooting the instance.

usage:

```shell
python -m ssm_package [-h] [-s ENTERPRISE_ID] [-d DEPLOYMENT_ID] [-m MACHINE_ROLES] [-p PACKAGE] [-v VERSION] [-b S3_BUCKET]
```

options:

```shell
  -h, --help        show this help message and exit
  -s ENTERPRISE_ID  ArcGIS Enterprise ID
  -d DEPLOYMENT_ID  ArcGIS Enterprise deployment ID
  -m MACHINE_ROLES  Machine roles
  -p PACKAGE        AWS Package Manager package name
  -v VERSION        AWS Package Manager package version
  -b S3_BUCKET      Output S3 bucket
```

## ssm_run_chef

The script runs Chef Client in solo mode on EC2 instances of a deployment.

The script retrieves the Chef JSON attributes from the JSON_ATTRIBUTES environment variable and puts them into SecureString SSM parameter specified by json_attributes_parameter command line argument. To execute Chef Client the script runs `<enterprise id>-run-chef` SSM command on EC2 instances of the deployment in the specified machine roles, waits for all the command invocations to complete, retrieves from S3 and prints outputs of the command invocations.

usage:

```shell
python -m ssm_run_chef [-h] [-s ENTERPRISE_ID] [-d DEPLOYMENT_ID] [-m MACHINE_ROLES] [-j JSON_ATTRIBUTES_PARAMETER] [-b S3_BUCKET] [-e EXECUTION_TIMEOUT]
```

options:

```shell
  -h, --help            show this help message and exit
  -s ENTERPRISE_ID      ArcGIS Enterprise ID
  -d DEPLOYMENT_ID      ArcGIS Enterprise deployment ID
  -m MACHINE_ROLES      Machine roles
  -j JSON_ATTRIBUTES_PARAMETER
                        SSM parameter name of role attributes
  -b S3_BUCKET          Output S3 bucket
  -e EXECUTION_TIMEOUT  Execution timeout (seconds)
```

## ssm_run_shell_script

The script runs a shell script on EC2 instances of a deployment.

The script retrieves the script input parameters from the JSON_ATTRIBUTES environment variable
and puts them into SecureString SSM parameter specified by json_attributes_parameter command line argument.
Placeholder `<json_attributes_parameter>` in the scrip is replaced with the actual parameter name.
To execute the script it runs AWS-RunShellScript by default, or AWS-RunPowerShellScript
with `--document-name AWS-RunPowerShellScript`, on EC2 instances of the deployment
in the specified machine roles, waits for all the command invocations to complete, retrieves from S3
and prints outputs of the command invocations.

Scripts retain their indentation and use UTF-8. `<aws_region>` is replaced with
the runner's SSM client region. A script containing `<json_attributes_parameter>`
requires `-j`. Parameters created from `JSON_ATTRIBUTES` are removed after the
command completes or raises an error; externally supplied parameters are not
deleted. Existing Linux callers retain the default document.

usage:

```shell
python -m ssm_run_shell_script [-h] [-s ENTERPRISE_ID] [-d DEPLOYMENT_ID] [-m MACHINE_ROLES] [-j JSON_ATTRIBUTES_PARAMETER] [-f SCRIPT_FILE] [-b S3_BUCKET] [-e EXECUTION_TIMEOUT] [--document-name {AWS-RunShellScript,AWS-RunPowerShellScript}]
```

options:

```shell
  -h, --help            show this help message and exit
  -s ENTERPRISE_ID      ArcGIS Enterprise ID
  -d DEPLOYMENT_ID      ArcGIS Enterprise deployment ID
  -m MACHINE_ROLES      Machine roles
  -j JSON_ATTRIBUTES_PARAMETER
                        SSM parameter name of the script input parameters
  -f SCRIPT_FILE        Script file path
  --document-name {AWS-RunShellScript,AWS-RunPowerShellScript}
                        Target-platform SSM document (default: AWS-RunShellScript)
  -b S3_BUCKET          Output S3 bucket
  -e EXECUTION_TIMEOUT  Execution timeout (seconds)
```

## ssm_utils

Helper functions used by scripts that run SSM commands:

* wait_for_target_instances() - Wait until the target EC2 instances status is 'online'.
* wait_for_command_invocations() - Wait for the command invocations to complete.
* print_command_output() - Retrieve from S3 and prints outputs of the command invocations.

## ssm_wait_for_target_instances

Waits for target SSM managed EC2 instances to become available.

usage:

```shell
python -m ssm_wait_for_target_instances [-h] [-s ENTERPRISE_ID] [-d DEPLOYMENT_ID] [-m MACHINE_ROLES]
```

options:

```shell
  -h, --help        show this help message and exit
  -s ENTERPRISE_ID  ArcGIS Enterprise ID
  -d DEPLOYMENT_ID  ArcGIS Enterprise deployment ID
  -m MACHINE_ROLES  Machine roles
```

## tag_s3_bucket

Adds tags and configures versioning for an S3 bucket.

usage:

```shell
tag_s3_bucket.py [-h] [-b BUCKET_NAME] [-s ENTERPRISE_ID] [-d DEPLOYMENT_ID] [-m ROLE]
```

options:

```shell
  -h, --help        show this help message and exit
  -b BUCKET_NAME    S3 bucket name
  -s ENTERPRISE_ID  ArcGIS Enterprise ID
  -d DEPLOYMENT_ID  ArcGIS Enterprise deployment ID
  -m ROLE           S3 bucket role
```  

## test_aws_credentials

Tests the AWS credentials configured in the system by accessing the specified S3 bucket.

usage:

```shell
python -m test_aws_credentials [-h] [-b S3_BUCKET]
```

options:

```shell
  -h, --help    show this help message and exit
  -b S3_BUCKET  output S3 bucket
```

## token_service_client

ArcGIS Online token service client.

## verify_enterprise_config

Verifies configuration of the ArcGIS Enterprise referenced by the specified index JSON file.

usage:

```shell
python -m verify_enterprise_config [-h] [-i ENTERPRISE_INDEX]
```

options:

```shell
  -h, --help           show this help message and exit
  -i ENTERPRISE_INDEX  Enterprise index file path
```
