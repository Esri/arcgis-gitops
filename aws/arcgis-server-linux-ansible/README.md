# ArcGIS Server on Linux Deployment in AWS with Ansible

This experimental template provides GitHub Actions workflows for [ArcGIS Server deployment](https://enterprise.arcgis.com/en/server/latest/install/linux/welcome-to-the-arcgis-for-server-install-guide.htm) operations on Linux platforms. The workflows use [Ansible](https://www.ansible.com/) with [Ansible Collections for ArcGIS](../../ansible_collections/README.md) to install and configure ArcGIS Enterprise applications.

The template supports both standalone and federated ArcGIS Server deployments. Optionally, the deployments may include ArcGIS Web Adaptor and use Application Load Balancer of base ArcGIS Enterprise deployments.

Supported ArcGIS Server versions:

* 11.4
* 11.5
* 12.0
* 12.1
* 12.2

Supported Linux distributions:

* Red Hat Enterprise Linux 9

Before running the template workflows:

1. Configure the GitHub repository settings as described in the [Instructions](../README.md#instructions) section.
2. Provision core AWS resources for ArcGIS Enterprise using [arcgis-enterprise-core](../arcgis-enterprise-core/README.md) template.

To enable the template's workflows, copy the .yaml files from the template's `workflows` directory to `/.github/workflows` directory in `main` branch, commit the changes, and push the branch to GitHub.

> Refer to READMEs of the Terraform modules and Packer templates for descriptions of the configuration properties.

## Initial Deployment

Initial deployment of ArcGIS Server includes building images, provisioning AWS resources, configuring the applications, and testing the deployment web services.

### 1. Set GitHub Actions Secrets for the Enterprise

Set the primary ArcGIS Server site administrator credentials in the GitHub Actions secrets of the repository settings.

| Name                      | Description                                |
|---------------------------|--------------------------------------------|
| ENTERPRISE_ADMIN_USERNAME | ArcGIS Server administrator user name      |
| ENTERPRISE_ADMIN_PASSWORD | ArcGIS Server administrator user password  |

> The ArcGIS Server administrator user name must be between 6 and 128 characters long and can consist only of uppercase and lowercase ASCII letters, numbers, and dots (.).
>
> The ArcGIS Server administrator user password must be between 8 and 128 characters long and can consist only of uppercase and lowercase ASCII letters, numbers, and dots (.).

### 2. Build Images

GitHub Actions workflow **server-linux-ansible-aws-image** creates EC2 AMIs for ArcGIS Server deployment.

The workflow uses: [image](image/README.md) Packer template with [image.vars.json](../../config/aws/arcgis-server-linux-ansible/image.vars.json) config file.

Required IAM policies:

* TerraformBackend (allows S3 operations required by Ansible SSM connection)
* ArcGISEnterpriseImage

Instructions:

1. Set "arcgis_server_patches" property to the list of patch file names that must be installed on the images.
2. If ArcGIS Web Adaptor is required, set "use_webadaptor" property to `true` and "server_web_context" property to the Web Adaptor name.
3. Commit the changes to a Git branch and push the branch to GitHub.
4. Run server-linux-ansible-aws-image workflow using the branch.

### 3. Provision AWS Resources

GitHub Actions workflow **server-linux-ansible-aws-infrastructure** creates AWS resources for ArcGIS Server deployment.

The workflow uses [infrastructure](infrastructure/README.md) Terraform template with [infrastructure.tfvars.json](../../config/aws/arcgis-server-linux-ansible/infrastructure.tfvars.json) config file.

Required IAM policies:

* TerraformBackend
* ArcGISEnterpriseInfrastructure

Workflow Inputs:

* terraform_command - Terraform command (apply|plan)

Workflow Outputs:

* deployment_url - ArcGIS Server URL

Instructions:

1. Create an EC2 key pair in the selected AWS region and set "key_name" property to the key pair name. Save the private key in a secure location.
2. If required, change "instance_type", "os_disk_size", and "data_disk_size" to the required [EC2 instance type](https://aws.amazon.com/ec2/instance-types/) and disk capacities in GiB. Keep each capacity at least its selected AMI snapshot size; use "os_disk_iops" / "os_disk_throughput" and "data_disk_iops" / "data_disk_throughput" to adjust gp3 performance.
3. If ArcGIS Web Adaptor is used, set "use_webadaptor" property to `true` and "server_web_context" property to the Web Adaptor name.
4. If the ArcGIS Server needs to be federated with Portal for ArcGIS, set "portal_deployment_id" to ID of the Portal for ArcGIS deployment.
5. Commit the changes to the Git branch and push the branch to GitHub.
6. Run server-linux-ansible-aws-infrastructure workflow using the branch.

> When updating the infrastructure, first run the workflow with terraform_command=plan before running it with terraform_command=apply and check the logs to make sure that Terraform does not destroy and recreate critical AWS resources such as EC2 instances.

### 4. Configure Applications

GitHub Actions workflow **server-linux-ansible-aws-application** configures or upgrades ArcGIS Server on EC2 instances.

The workflow uses [application](application/README.md) Terraform template with [application.tfvars.json](../../config/aws/arcgis-server-linux-ansible/application.tfvars.json) config file.

Required IAM policies:

* TerraformBackend
* ArcGISEnterpriseApplication

Outputs:

* arcgis_server_url - ArcGIS Server URL

Instructions:

1. Add ArcGIS Server authorization file for the ArcGIS Server version to `config/authorization/<ArcGIS version>` directory of the repository and set "server_authorization_file_path" property to the file path.
2. If ArcGIS Web Adaptor is used, set "use_webadaptor" property to `true`.
3. If the ArcGIS Server needs to be federated with Portal for ArcGIS, set "server_role" and "server_functions" properties to the required server role and function. To federate the server with ArcGIS Enterprise on Kubernetes organization, set "portal_org_id" property to "0123456789ABCDEF", which is the default organization ID.
4. To configure ArcGIS Server and Apache Tomcat with specific SSL certificates, set "keystore_file_path" and "keystore_file_password" properties to the certificate file path and password.
5. Commit the changes to the Git branch and push the branch to GitHub.
6. Run server-linux-ansible-aws-application workflow using the branch.

> Starting with ArcGIS Server 12.0, for highly-available deployments, "config_store_type" property can be set to "AMAZON" to configure the ArcGIS Server site to use Amazon DynamoDB as the configuration store, S3 as the object store and server directories, and SQS for GeoProcessing service queues, instead of relying on the file system.
>
> '~/config/' path is linked to the repository's /config directory. It's recommended to use /config directory for the configuration files.

### 5. Test ArcGIS Server Deployment

GitHub Actions workflow **server-linux-ansible-aws-test** tests ArcGIS Server deployment.

The workflow uses test-server-admin script from ArcGIS Enterprise Admin CLI to test accessibility of the ArcGIS Server admin URL. The deployment URL is retrieved from SSM parameters.

Instructions:

1. Run server-linux-ansible-aws-test workflow using the branch.

## Backups and Disaster Recovery

The templates support application-level and system-level ArcGIS Server disaster recovery operations.

### Application-level Backups

The application-level backups back up and restore the ArcGIS Server configuration using [backup](https://enterprise.arcgis.com/en/server/latest/develop/linux/backup-utility.htm) and [restore](https://enterprise.arcgis.com/en/server/latest/develop/linux/restore-utility.htm) utilities. The backups are stored in the enterprise's backup S3 bucket.

#### Creating Application-level Backups

GitHub Actions workflow **server-linux-ansible-aws-backup** creates ArcGIS Server backups using [backup utility](https://enterprise.arcgis.com/en/server/latest/develop/linux/backup-utility.htm).

The workflow uses [backup](backup/README.md) Terraform template with [backup.tfvars.json](../../config/aws/arcgis-server-linux-ansible/backup.tfvars.json) config file.

Required IAM policies:

* TerraformBackend
* ArcGISEnterpriseApplication

Instructions:

1. Run server-linux-ansible-aws-backup workflow using the branch.

> To meet the required recovery point objective (RPO), schedule runs of server-linux-ansible-aws-backup workflow by configuring 'schedule' event in server-linux-ansible-aws-backup.yaml file.

### Restore from Backups

GitHub Actions workflow **server-linux-ansible-aws-restore** restores ArcGIS Server from backup using [restore utility](https://enterprise.arcgis.com/en/server/latest/develop/linux/restore-utility.htm).

The workflow uses [restore](restore/README.md) Terraform template with [restore.tfvars.json](../../config/aws/arcgis-server-linux-ansible/restore.tfvars.json) config file.

Required IAM policies:

* TerraformBackend
* ArcGISEnterpriseApplication

Instructions:

1. Run server-linux-ansible-aws-restore workflow using the branch.

### System-level backups

The system-level ArcGIS Server deployment backups back up S3 buckets, DynamoDB tables, EFS file systems, and EC2 instances of the deployment using [AWS Backup](https://docs.aws.amazon.com/aws-backup/latest/devguide/whatisbackup.html) service. The backups are stored in the enterprise's AWS Backup vault. These backups can be used to restore the entire deployment in case of a disaster.

> System-level backups do not guarantee application consistency. This means that while the recovery system will often be successfully restored and operated, in some cases application level inconsistencies could occur, i.e. a publishing process that is underway or an edit to a feature service that is made during the backup process.

#### Creating System-level Backups

GitHub Actions workflow **server-linux-ansible-aws-infrastructure** creates an AWS backup plan for the deployment that backs up the EC2 instances, S3 buckets, and the EFS file system created by the workflow in the enterprise's AWS Backup vault. The backup schedule is controlled by the CRON expression set in the "backup_schedule" property in the [infrastructure.tfvars.json](../../config/aws/arcgis-server-linux-ansible/infrastructure.tfvars.json) file.

If the deployment uses S3 and DynamoDB AWS storage services for ArcGIS Server configuration store, then the GitHub Actions workflow **server-linux-ansible-aws-application** enables versioning for the configuration store S3 bucket, tags the S3 bucket and DynamoDB table, and adds them to the deployment's backup plan.

The backup schedule is configured by a [CRON expression](https://docs.aws.amazon.com/scheduler/latest/UserGuide/schedule-types.html#cron-based) specified by the "backup_schedule" property and the number of days to retain backups is specified by the "backup_retention" property in [infrastructure.tfvars.json](../../config/aws/arcgis-server-linux-ansible/infrastructure.tfvars.json) config file.

#### Restoring from System-level Backups

GitHub Actions workflow **server-linux-ansible-aws-recover** restores the entire deployment from the system-level backup.

The workflow:

1. Runs [recover_deployment](../scripts/README.md#recover_deployment) python script with [recover.vars.json](../../config/aws/arcgis-server-linux-ansible/recover.vars.json) config file.
2. Runs [infrastructure](infrastructure/README.md) Terraform template with [infrastructure.tfvars.json](../../config/aws/arcgis-server-linux-ansible/infrastructure.tfvars.json) config file.

Required IAM policies:

* TerraformBackend
* ArcGISEnterpriseInfrastructure

Instructions:

1. Run server-linux-ansible-aws-recover workflow using the main/default branch.

> If "backup_time" property in recover.vars.json config file is set to `null`, the workflow will restore from the most recent backup. The "backup_time" property can be set to a backup timestamp in ISO 8601 format to restore from recovery points that were created before the specified timestamp.
>
> If the "test_mode" workflow input parameter is checked, the workflow will run in test mode and will not modify any resources.

## In-Place Updates and Upgrades

GitHub Actions workflow server-linux-ansible-aws-application supports upgrade mode used to patch or upgrade in place the ArcGIS Server applications on the EC2 instances. In the upgrade mode, the workflow copies the required patches and setups to the private repository S3 bucket and downloads them to the EC2 instances. If the ArcGIS Server version was changed, it installs the new version of ArcGIS Server and re-configures it.

Instructions:

1. Set "arcgis_server_patches" property in application.tfvars.json file to the lists of patch file names that must be installed on the EC2 instances.
2. Add ArcGIS Server authorization file for the new ArcGIS Server version to `config/authorization/<ArcGIS version>` directory of the repository and set "server_authorization_file_path" property in application.tfvars.json file to the file path.
3. Change "is_upgrade" property in application.tfvars.json file to `true`.
4. Commit the changes to the Git branch and push the branch to GitHub.
5. Run server-linux-ansible-aws-application workflow using the branch.

## Destroying Deployments

GitHub Actions workflow **server-linux-ansible-aws-destroy** destroys AWS resources created by server-linux-ansible-aws-image, server-linux-ansible-aws-infrastructure and server-linux-ansible-aws-application workflows.

The workflow uses [infrastructure](infrastructure/README.md) and [application](application/README.md) Terraform templates with [infrastructure.tfvars.json](../../config/aws/arcgis-server-linux-ansible/infrastructure.tfvars.json) and [application.tfvars.json](../../config/aws/arcgis-server-linux-ansible/application.tfvars.json) config files.

Required IAM policies:

* TerraformBackend
* ArcGISEnterpriseDestroy

Instructions:

1. Run server-linux-ansible-aws-destroy workflow using the branch.

> server-linux-ansible-aws-destroy workflow does not delete the deployment's backups.

## Disconnected Environments

To prevent deployments from accessing the Internet, use "internal" subnets for EC2 instances. The internal subnets do not have public IP addresses and are routed only to VPC endpoints of certain AWS services in a specific AWS region.

The disconnected deployments cannot access the system and application internet services such as ArcGIS Online, My Esri, Esri license server, package repositories, pollination services, and time services.

The application image builds run in "private" subnets that can access the internet. The image build installs SSM Agents, CloudWatch agents, AWS CLI, and system packages required by the applications. The application update and upgrade workflows use S3 VPC endpoint to access the private repository S3 bucket to get all the required files.

The disconnected deployments must use authorization files that do not require internet access to the Esri license server, such as Esri Secure License File (ESLF) or ECP file (.ecp).  
