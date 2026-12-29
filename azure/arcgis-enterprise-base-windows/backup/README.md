# Backup Terraform Module for Base ArcGIS Enterprise on Windows

The Terraform module creates a backup of base ArcGIS Enterprise deployment on Windows platform.

The module runs WebGISDR utility with 'export' option on the primary VM of the deployment.

The WebGISDR backups are stored in "webgisdr-backups" blob container of the enterprise's Azure Storage account.
The Portal for ArcGIS content store backups are stored in "content-backups" blob container.
The WebGISDR staging path always resolves `${var.deployment_id}-fileserver-private-dns`, which identifies this base deployment's own file server.
Its namespace is the deployment storage-account name read from `${var.deployment_id}-storage-account-name`; staging uses `\\${fileserver_hostname}\${namespace}\arcgisbackup\webgisdr`.

The infrastructure module separately protects the dedicated file-server VM and its attached data disk with Azure Backup. A successful WebGISDR export does not replace that VM-level recovery point; verify both backup layers for operational recovery.

During recovery, restore the base deployment's protected file-server VM first. Verify that `D:` is attached, private DNS resolves, and the `${namespace}` share contains accessible `arcgisbackup\webgisdr` and `arcgisserver` folders before starting WebGISDR restore.

## Requirements

* Terraform 1.17.3 or later.

The base ArcGIS Enterprise must be configured on the deployment by application terraform module
for base ArcGIS Enterprise on Windows.

The user assigned managed identity assigned to the VMs must have Storage Blob Data Owner role on
the enterprise's storage account used for storing backups.

On the machine where Terraform is executed:

* Python 3.9 or later must be installed
* azure-identity, azure-keyvault-secrets, azure-mgmt-compute, and azure-storage-blob Azure Python SDK packages must be installed
* Path to azure/scripts directory must be added to PYTHONPATH
* Azure credentials must be configured using "az login" CLI command

## Key Vault Secrets

The module reads the following Key Vault secrets:

| Key Vault secret name | Description |
|-----------------------|-------------|
| ${var.deployment_id}-fileserver-private-dns | Base-owned file-server private DNS name |
| ${var.deployment_id}-storage-account-name | Deployment namespace for WebGISDR staging |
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
| arcgis_enterprise_webgisdr_export | ../../modules/run_chef | n/a |
| enterprise_core_info | ../../modules/enterprise_core_info | n/a |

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
| backup_restore_mode | Type of backup | `string` | `"backup"` | no |
| deployment_id | Deployment ID | `string` | `"enterprise-base-windows"` | no |
| enterprise_id | ArcGIS Enterprise ID | `string` | `"arcgis"` | no |
| execution_timeout | Execution timeout in seconds | `number` | `36000` | no |
| portal_admin_url | Portal for ArcGIS administrative URL | `string` | `"https://localhost:7443/arcgis"` | no |
| run_as_password | Password for the account used to run Portal for ArcGIS | `string` | n/a | yes |
| run_as_user | User name for the account used to run Portal for ArcGIS | `string` | `"arcgis"` | no |

## Outputs

No outputs.
