# Base ArcGIS Enterprise on Windows Deployment in Azure

This template provides GitHub Actions workflows for [base ArcGIS Enterprise deployment](https://enterprise.arcgis.com/en/get-started/latest/windows/base-arcgis-enterprise-deployment.htm) operations on Windows platform.

Supported ArcGIS Enterprise versions:

* 11.4
* 11.5
* 12.0
* 12.1
* 12.2
  
Supported Operating Systems:

* Windows Server 2022
* Windows Server 2025

Before running the template workflows:

1. Configure the GitHub repository settings as described in the [Instructions](../README.md#instructions) section.
2. Create core Azure resources, Chef automation resources, and Application Gateway for the ArcGIS Enterprise using [arcgis-enterprise-core](../arcgis-enterprise-core/README.md) template.

To enable the template's workflows, copy the .yaml files from the template's `workflows` directory to `/.github/workflows` directory in `main` branch, commit the changes, and push the branch to GitHub.

> Refer to READMEs of the Terraform modules and Packer templates for descriptions of the configuration properties.

## Initial Deployment

Initial deployment of base ArcGIS Enterprise includes building images, provisioning Azure resources, configuring the applications, and testing the deployment web services.

### 1. Set GitHub Actions Secrets for the Enterprise

Set the primary ArcGIS Enterprise administrator, run as user, and VM administrator credentials in the GitHub Actions secrets of the repository settings.

| Name                      | Description                                    |
|---------------------------|------------------------------------------------|
| ENTERPRISE_ADMIN_USERNAME | ArcGIS Enterprise administrator user name      |
| ENTERPRISE_ADMIN_PASSWORD | ArcGIS Enterprise administrator user password  |
| RUN_AS_PASSWORD           | Password of 'arcgis' Windows user account      |
| VM_ADMIN_USERNAME         | Windows VM administrator user name             |
| VM_ADMIN_PASSWORD         | Windows VM administrator user password         |

> The ArcGIS Enterprise administrator user name must be between 6 and 128 characters long and can consist only of uppercase and lowercase ASCII letters, numbers, and dots (.).

> The ArcGIS Enterprise administrator user password must be between 8 and 128 characters long and can consist only of uppercase and lowercase ASCII letters, numbers, and dots (.).

> The password of 'arcgis' Windows user account must be at least 8 characters long, include at least three of the four character types: uppercase letters, lowercase letters, numbers, and special characters. Additionally, passwords should not contain the account name ('arcgis').

> The Windows VM administrator user password must be between 12 and 123 characters long and must have lowercase characters, uppercase characters, a digit, and a special character.

### 2. Build Images

GitHub Actions workflow **enterprise-base-windows-azure-image** creates VM image for base ArcGIS Enterprise deployment.

The workflow uses [image](image/README.md) Packer template with [image.vars.json](../../config/azure/arcgis-enterprise-base-windows/image.vars.json) config file.

Required service principal roles:

* Contributor
* Storage Blob Data Contributor role on the deployment repository storage account

> Apply these roles at the target resource group scope or at the subscription scope only when the workflow must create or manage resource groups or shared enterprise resources outside a single deployment resource group.

Instructions:

1. Set "arcgis_data_store_patches", "arcgis_portal_patches", "arcgis_server_patches", and "arcgis_web_adaptor_patches" properties to the lists of patch file names that must be installed on the images.
2. Commit the changes to a Git branch and push the branch to GitHub.
3. Run the enterprise-base-windows-azure-image workflow using the branch.

### 3. Provision Azure Resources

GitHub Actions workflow **enterprise-base-windows-azure-infrastructure** creates Azure resources for base ArcGIS Enterprise deployment.

The workflow uses [infrastructure](infrastructure/README.md) Terraform template with [infrastructure.tfvars.json](../../config/azure/arcgis-enterprise-base-windows/infrastructure.tfvars.json) config file.

Required service principal roles:

* Contributor
* User Access Administrator

> Apply these roles at the target resource group scope or at the subscription scope only when the workflow must create or manage resource groups or shared enterprise resources outside a single deployment resource group.

Workflow Inputs:

* terraform_command - Terraform command (apply|plan)

Instructions:

1. If required, change "vm_size" and "os_disk_size" for the ArcGIS machines. Configure the dedicated file-server VM with "fileserver_vm_size" and the "fileserver_data_disk_*" properties.
2. Commit the changes to the Git branch and push the branch to GitHub.
3. Run the enterprise-base-windows-azure-infrastructure workflow using the branch.

> When updating the infrastructure, first run the workflow with terraform_command=plan before running it with terraform_command=apply and check the logs to make sure that Terraform does not destroy and recreate critical Azure resources such as VMs.

### 4. Configure Applications

GitHub Actions workflow **enterprise-base-windows-azure-application** configures or upgrades base ArcGIS Enterprise on the deployment VMs.

The workflow uses [application](application/README.md) Terraform template with [application.tfvars.json](../../config/azure/arcgis-enterprise-base-windows/application.tfvars.json) config file.

Required service principal roles:

* Contributor

Instructions:

1. Add Portal for ArcGIS and ArcGIS Server authorization files for the ArcGIS Enterprise version to `config/authorization/<ArcGIS version>` directory of the repository and set "portal_authorization_file_path" and "server_authorization_file_path" properties to the file paths.
2. Set "admin_full_name", "admin_description", "security_question_index", and "security_question_answer" to the initial ArcGIS Enterprise administrator account properties.
3. (optionally) Add trusted root certificates to `config/certificates` directory and set "root_cert_file_path" properties to the file path.
4. Commit the changes to the Git branch and push the branch to GitHub.
5. Run the enterprise-base-windows-azure-application workflow using the branch.

> Starting with ArcGIS Enterprise 12.0, for highly-available deployments, "config_store_type" property can be set to "AZURE" to configure the ArcGIS Server site to use Azure Cosmos DB as the configuration store, Azure Blob Storage as the object store and server directories, and Azure Service Bus for GeoProcessing service queues, instead of relying on the network file shares.


> '~/config/' path is linked to the repository's /config directory. It's recommended to use /config directory for the configuration files.

### 5. Test Base ArcGIS Enterprise Deployment

GitHub Actions workflow **enterprise-base-windows-azure-test** tests base ArcGIS Enterprise deployment.

The workflow uses test-publish-csv script from ArcGIS Enterprise Admin CLI to publish a CSV file to the Portal for ArcGIS URL. The portal domain name and web context are retrieved from application.tfvars.json properties file.

Instructions:

1. Run the enterprise-base-windows-azure-test workflow using the branch.

## Backups and Disaster Recovery

The template supports application-level base ArcGIS Enterprise backup and restore operations using [WebGISDR](https://enterprise.arcgis.com/en/portal/latest/administer/windows/create-web-gis-backup.htm) tool.

The application-level backup of base ArcGIS Enterprise deployment backs up the portal items, services, and data using [WebGISDR](https://enterprise.arcgis.com/en/portal/latest/administer/windows/create-web-gis-backup.htm) tool. The dedicated file-server VM provides the shared WebGISDR staging location on its separate data disk, and the backups are stored in the "webgisdr-backups" blob container in the enterprise's storage account.

The infrastructure workflow also registers the complete base-owned file-server VM, including its OS and data disks, with Azure Backup. The daily UTC backup time and retention are configured by `fileserver_backup_time` and `fileserver_backup_retention_days`. This system-level protection is separate from the application-level WebGISDR backup.

### Creating Application-level Backups

GitHub Actions workflow **enterprise-base-windows-azure-backup** creates base ArcGIS Enterprise backups using WebGISDR utility.

The workflow uses [backup](backup/README.md) Terraform template with [backup.tfvars.json](../../config/azure/arcgis-enterprise-base-windows/backup.tfvars.json) config file.

Required service principal roles:

* Contributor

Instructions:

1. Run enterprise-base-windows-azure-backup workflow using the main/default branch.

To meet the required recovery point objective (RPO), schedule runs of enterprise-base-windows-azure-backup workflow by configuring 'schedule' event in enterprise-base-windows-azure-backup.yaml file. When the backup workflow is triggered manually, the backup-restore mode is specified by the workflow inputs. However, when the workflow is triggered on schedule, the backup-restore mode is retrieved from the backup.tfvars.json config file. Note that scheduled workflows run on the latest commit on the `main` (or default) branch.

### Restoring from Application-level Backups

If the dedicated file-server VM is unavailable, recover it before running WebGISDR restore:

1. Open the `${enterprise_id}-${deployment_id}-recovery` Recovery Services vault and select the `fileserver` protected VM.
2. Select a recovery point and restore the VM or its disks into the deployment resource group. Preserve the data disk and its `D:` drive assignment.
3. Confirm `fileserver.<deployment_id>.<enterprise_id>.internal` resolves to the recovered VM and that its `<namespace>` share contains accessible `arcgisbackup\webgisdr`, `arcgisserver`, and optional `arcgisportal\content` folders.
4. Reconcile any replacement resource with Terraform state before applying the infrastructure workflow again.
5. Run the application-level restore workflow.

GitHub Actions workflow **enterprise-base-windows-azure-restore** restores base ArcGIS Enterprise from backup using WebGISDR utility.

The workflow uses [restore](restore/README.md) Terraform template with [restore.tfvars.json](../../config/azure/arcgis-enterprise-base-windows/restore.tfvars.json) config file.

Required service principal roles:

* Contributor

Instructions:

1. Run enterprise-base-windows-azure-restore workflow using the main/default branch.

## In-Place Updates and Upgrades

GitHub Actions workflow enterprise-base-windows-azure-application supports an upgrade mode to patch or upgrade the base ArcGIS Enterprise applications in place on the VMs. In the upgrade mode, the workflow copies the required patches and setups to the private repository blob storage and downloads them to the VMs. If the ArcGIS Enterprise version was changed, it installs the new version of the ArcGIS Enterprise applications and re-configures the applications.

Instructions:

1. Set "arcgis_data_store_patches", "arcgis_portal_patches", "arcgis_server_patches", and "arcgis_web_adaptor_patches" properties in application.tfvars.json file to the lists of patch file names that must be installed on the VMs.
2. Add Portal for ArcGIS and ArcGIS Server authorization files for the new ArcGIS Enterprise version to `config/authorization/<ArcGIS version>` directory of the repository and set "portal_authorization_file_path" and "server_authorization_file_path" properties in application.tfvars.json file to the file paths.
3. Change "is_upgrade" property in application.tfvars.json file to `true`.
4. Commit the changes to the Git branch and push the branch to GitHub.
5. Run the enterprise-base-windows-azure-application workflow using the branch.

## Destroying Deployments

GitHub Actions workflow **enterprise-base-windows-azure-destroy** destroys Azure resources created by enterprise-base-windows-azure-image, enterprise-base-windows-azure-infrastructure and enterprise-base-windows-azure-application workflows.

The workflow uses [infrastructure](infrastructure/README.md) and [application](application/README.md) Terraform templates with [infrastructure.tfvars.json](../../config/azure/arcgis-enterprise-base-windows/infrastructure.tfvars.json) and [application.tfvars.json](../../config/azure/arcgis-enterprise-base-windows/application.tfvars.json) config files.

Required service principal roles:

* Contributor
* User Access Administrator

> Apply these roles at the target resource group scope or at the subscription scope only when the workflow must create or manage resource groups or shared enterprise resources outside a single deployment resource group.

Instructions:

1. Run the enterprise-base-windows-azure-destroy workflow using the branch.

> enterprise-base-windows-azure-destroy workflow does not delete the deployment's backups.

## Disconnected Environments

To prevent deployments from accessing the Internet, use "internal" subnets for VMs. The internal subnets do not have public IP addresses and are routed only to service endpoints of certain Azure services.

The disconnected deployments cannot access the system and application internet services such as ArcGIS Online, My Esri, Esri license server, package repositories, and time services.

The application image builds run in "private" subnets that can access the internet. The image build installs the agents, Azure CLI, and system packages required by the applications. The application update and upgrade workflows use the storage account endpoints to access the private "repository" blob container in the enterprise's storage account to get all the required files.

The disconnected deployments must use authorization files that do not require internet access to the Esri license server, such as Esri Secure License File (ESLF) or ECP file (.ecp).  
