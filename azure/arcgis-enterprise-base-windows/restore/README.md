# Restore Terraform Module for Base ArcGIS Enterprise on Windows

The Terraform module restores a base ArcGIS Enterprise deployment on Windows from backup.

The module runs the WebGISDR utility with 'import' option on the primary VM of the deployment.

The backup is retrieved from the "webgisdr-backups" and "content-backups" blob containers in the storage
account of the enterprise specified by "backup_enterprise_id" input variable.

The WebGISDR staging path always resolves `${var.deployment_id}-fileserver-private-dns`, which identifies the target base deployment's own file server.
Its namespace is read from the target vault's `${var.deployment_id}-storage-account-name`; staging uses `\\${fileserver_hostname}\${namespace}\arcgisbackup\webgisdr`, independently of the source backup storage account.

If the dedicated file-server VM or data disk was lost, first restore the `fileserver` protected VM from the deployment's Recovery Services vault. Verify that its data disk is mounted as `D:`, its private DNS record resolves, and the `${namespace}` share contains accessible `arcgisbackup\webgisdr` and `arcgisserver` folders before running this module. Reconcile a replacement VM with Terraform state before the next infrastructure apply.

## Requirements

* Terraform 1.17.3 or later.

The base ArcGIS Enterprise must be configured on the deployment by application terraform module for base ArcGIS Enterprise on Windows.

The user assigned managed identity assigned to the VMs must have Storage Blob Data Owner role on
the backup enterprise's storage account.
On the machine where Terraform is executed:

* Python 3.9 or later must be installed
* azure-identity, azure-keyvault-secrets, azure-mgmt-compute, and azure-storage-blob Azure Python SDK packages must be installed
* Path to azure/scripts directory must be added to PYTHONPATH
* Azure credentials must be configured using "az login" CLI command

The deployment VMs must have access to the storage account of the backup enterprise specified by the `backup_enterprise_id` input variable,
so that WebGISDR import can retrieve backups from the `webgisdr-backups` and `content-backups` containers:

* The deployment VMs must have network-level access to the storage account endpoint of the backup enterprise.
* The user-assigned managed identity attached to the deployment virtual machines must have read access
  to the storage account of the backup enterprise.

## Key Vault Secrets

The module reads the following Key Vault secrets:

| Key Vault secret name | Description |
|-----------------------|-------------|
| ${var.deployment_id}-fileserver-private-dns | Target base deployment's file-server private DNS name |
| ${var.deployment_id}-storage-account-name | Target deployment namespace for WebGISDR staging |
| storage-account-key   | Enterprise's storage account key |
| storage-account-name  | Enterprise's storage account name |
| subnets               | VNet subnets IDs |
| vm-identity-client-id | Client ID of the user-assigned VM identity |
| vnet-id               | VNet ID |

> The storage-account-name, storage-account-key, subnets, and vnet-id
  secrets are retrieved by backup_enterprise_core_info module.

## Providers

| Name | Version |
|------|---------|
| azurerm | ~> 5.16.0 |

## Modules

| Name | Source | Version |
|------|--------|---------|
| arcgis_enterprise_webgisdr_import | ../../modules/run_chef | n/a |
| backup_enterprise_core_info | ../../modules/enterprise_core_info | n/a |
| target_enterprise_core_info | ../../modules/enterprise_core_info | n/a |

## Resources

| Name | Type |
|------|------|
| [azurerm_key_vault_secret.vm_identity_client_id](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/key_vault_secret) | data source |
| [azurerm_key_vault_secret.storage_account_name](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/key_vault_secret) | data source |
| azurerm_key_vault_secret.fileserver_private_dns | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| admin_password | Portal for ArcGIS administrator user password | `string` | n/a | yes |
| admin_username | Portal for ArcGIS administrator user name | `string` | `"siteadmin"` | no |
| azure_region | Azure region display name | `string` | n/a | yes |
| backup_enterprise_id | ArcGIS Enterprise ID of the backup to restore from | `string` | `"arcgis"` | no |
| backup_restore_mode | Restore mode: specifies the type of backup to restore (backup, full, incremental) | `string` | `"backup"` | no |
| deployment_id | Deployment ID | `string` | `"enterprise-base-windows"` | no |
| enterprise_id | ArcGIS Enterprise ID | `string` | `"arcgis"` | no |
| execution_timeout | Execution timeout in seconds | `number` | `36000` | no |
| portal_admin_url | Portal for ArcGIS administrative URL | `string` | `"https://localhost:7443/arcgis"` | no |
| run_as_password | Password for the account used to run Portal for ArcGIS | `string` | n/a | yes |
| run_as_user | User name for the account used to run Portal for ArcGIS | `string` | `"arcgis"` | no |

## Outputs

No outputs.
