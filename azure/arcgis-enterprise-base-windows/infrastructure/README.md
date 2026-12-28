# Infrastructure Terraform Module for Base ArcGIS Enterprise on Windows

This Terraform module provisions Azure resources required for a base ArcGIS Enterprise deployment on Windows.

![Base ArcGIS Enterprise on Windows / Infrastructure](arcgis-enterprise-base-windows-infrastructure.png "Base ArcGIS Enterprise on Windows / Infrastructure")

## Features

- Launches a primary VM and a dedicated file-server VM in the first private VNet subnet or a specified subnet. When `is_ha` is true, it also launches a standby VM in the same subnet.
- Pins the primary and dedicated file-server VMs to availability zone "1" and, when `is_ha` is true, the standby VM to zone "2". The file-server data disk is also in zone "1".
- VM images are retrieved from Key Vault secrets named "${var.deployment_id}-vm-image-${vm_role}".
  These images must be built using the Packer template for ArcGIS Enterprise on Windows.
- Creates "A" records in the VNet's private hosted DNS zone, enabling permanent DNS names for the VMs.
  VMs can be addressed as primary.<deployment_id>.<enterprise_id>.internal and standby.<deployment_id>.<enterprise_id>.internal.
  > Note: VMs will be replaced if the module is re-applied after updating Key Vault secrets with new image builds.
- Provisions an Azure Storage Account with blob containers for portal content and object store.
  The storage account name is stored in the Key Vault secret "${var.deployment_id}-storage-account-name".
  This persistent unique name is also the namespace used for cloud resource names and fileserver subfolders.
- If "is_ha" variable is true, provisions a Cosmos DB account and a Service Bus namespace for ArcGIS Server configuration store.
- Adds VM network interfaces to the "enterprise-base" backend address pool of the Application Gateway deployed by the ingress module.
- Creates a certificate for backend services/endpoints signed by the ingress CA and uploads the certificate to the repository storage container.
- Creates an Azure Monitor dashboard for monitoring key VM metrics.
- Always creates a dedicated Windows file-server VM in the primary subnet, inheriting the same subnet NSG as the primary and standby VMs without a dedicated NSG or NIC-level NSG association. Includes a configurable OS disk (Premium SSD by default) sized by `os_disk_size` (256 GiB by default), configurable `D:` data disk, private DNS record, and Key Vault metadata. Base deployments cannot reference another deployment's file server.
- Protects the dedicated file-server VM and its OS/data disks with a daily Azure Backup policy in a deployment Recovery Services vault.
- Expands C: into available OS disk capacity on primary, standby (when enabled), and the dedicated file server on every apply. Verifies both partition and NTFS volume sizes; fails before resizing if another partition blocks unused capacity.
- Prepares primary/standby D: disks and expands the existing partitions to use the available disk capacity. Verifies the image-time Users grant on `D:\data` without reapplying it. After validating the disk and image identities, it replaces references to the original local service-account SID in owners and DACL entries with the deployed account's SID. It does not change service startup.
- Tags all resources with ArcGISEnterpriseID and ArcGISDeploymentID for easy identification.

## Requirements

On the machine where Terraform is executed:

* Terraform 1.17.3 or later must be installed, as required by the shared `base_vm` module
* OpenSSL must be installed and available in the system PATH
* Azure CLI must be installed and available in the system PATH
* Azure credentials must be configured using "az login" CLI command
* Python 3.9 or later with the repository's Azure SDK for Python dependencies must be installed, and `azure/scripts` must be on `PYTHONPATH` for VM command execution

## Key Vault Secrets

### Secrets Read by the Module

| Secret Name                             | Description |
|-----------------------------------------|-------------|
| ${var.deployment_id}-portal-web-context | Portal for ArcGIS web context |
| ${var.deployment_id}-vm-image-fileserver | Dedicated file-server VM image ID |
| ${var.deployment_id}-vm-image-primary   | Primary VM image ID |
| ${var.deployment_id}-vm-image-standby   | Standby VM image ID (read only when is_ha is true) |
| ${var.ingress_id}-backend-address-pools | Application Gateway backend address pools |
| ${var.ingress_id}-ca-private-key        | Private key of the ingress CA root certificate |
| ${var.ingress_id}-ca-root-cert          | Root certificate used by Application Gateway to validate the backend's identity |
| ${var.ingress_id}-ingress-fqdn          | Ingress FQDN |
| storage-account-key                     | Storage account key |
| storage-account-name                    | Storage account name |
| subnets                                 | VNet subnet IDs |
| vm-identity-client-id                   | Client ID of the user-assigned VM identity used to upload Run Command logs |
| vm-identity-id                          | User-assigned VM identity resource ID |
| vm-identity-principal-id                | User-assigned VM identity principal ID |
| vnet-id                                 | VNet ID |

### Secrets Written by the Module

| Secret Name                               | Description |
|-------------------------------------------|-------------|
| ${var.deployment_id}-backend-pfx-password | Password for the generated PFX file |
| ${var.deployment_id}-ingress-fqdn         | Ingress FQDN |
| ${var.deployment_id}-deployment-url       | Portal for ArcGIS URL of the deployment |
| ${var.deployment_id}-storage-account-name | Deployment's storage account name and persistent namespace |
| ${var.deployment_id}-fileserver-private-dns | Dedicated file-server private DNS name |
| ${var.deployment_id}-fileserver-security-group-id | Subnet network security group ID shared by file-server, primary and standby VMs |
| ${var.deployment_id}-fileserver-vm-id | Dedicated file-server VM ID |

## Providers

| Name | Version |
|------|---------|
| azapi | ~> 2.14.0 |
| azurerm | ~> 5.16.0 |
| local | n/a |
| null | n/a |
| random | n/a |
| tls | ~> 4.4.2 |

## Modules

| Name | Source | Version |
|------|--------|---------|
| backend_cert | ../../modules/backend_cert | n/a |
| azvm_fileserver | ../../modules/azvm_fileserver | n/a |
| enterprise_core_info | ../../modules/enterprise_core_info | n/a |
| prepare_data_disk | ../../modules/prepare_data_disk | n/a |
| prepare_os_disk | ../../modules/prepare_os_disk | n/a |
| vms | ../../modules/base_vm | n/a |

## Resources

The following table lists resources and data sources declared in this root module.

| Name | Type |
|------|------|
| [azurerm_backup_policy_vm.fileserver](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/backup_policy_vm) | resource |
| [azurerm_backup_protected_vm.fileserver](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/backup_protected_vm) | resource |
| [azurerm_cosmosdb_account.deployment_cosmosdb](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/cosmosdb_account) | resource |
| [azurerm_cosmosdb_sql_database.config_store](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/cosmosdb_sql_database) | resource |
| [azurerm_cosmosdb_sql_role_assignment.cosmosdb_owner](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/cosmosdb_sql_role_assignment) | resource |
| [azurerm_cosmosdb_sql_role_assignment.cosmosdb_vm_identity](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/cosmosdb_sql_role_assignment) | resource |
| [azurerm_key_vault_secret.deployment_url](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/key_vault_secret) | resource |
| [azurerm_key_vault_secret.ingress_fqdn](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/key_vault_secret) | resource |
| [azurerm_key_vault_secret.pfx_password](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/key_vault_secret) | resource |
| [azurerm_key_vault_secret.storage_account_name](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/key_vault_secret) | resource |
| [azurerm_network_interface.nics](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/network_interface) | resource |
| [azurerm_network_interface_application_gateway_backend_address_pool_association.targets](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/network_interface_application_gateway_backend_address_pool_association) | resource |
| [azurerm_orchestrated_virtual_machine_scale_set.vmss](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/orchestrated_virtual_machine_scale_set) | resource |
| [azurerm_portal_dashboard.deployment](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/portal_dashboard) | resource |
| [azurerm_private_dns_a_record.fqdn](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/private_dns_a_record) | resource |
| [azurerm_private_endpoint.blob_storage_pe](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/private_endpoint) | resource |
| [azurerm_private_endpoint.cosmos_pe](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/private_endpoint) | resource |
| [azurerm_private_endpoint.servicebus_pe](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/private_endpoint) | resource |
| [azurerm_resource_group.deployment_rg](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/resource_group) | resource |
| [azurerm_recovery_services_vault.deployment](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/recovery_services_vault) | resource |
| [azurerm_role_assignment.cosmosdb_owner](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/role_assignment) | resource |
| [azurerm_role_assignment.cosmosdb_vm_identity](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/role_assignment) | resource |
| [azurerm_role_assignment.servicebus_owner](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/role_assignment) | resource |
| [azurerm_role_assignment.servicebus_vm_identity](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/role_assignment) | resource |
| [azurerm_role_assignment.storage_blob_owner](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/role_assignment) | resource |
| [azurerm_role_assignment.storage_blob_vm_identity](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/role_assignment) | resource |
| [azurerm_role_assignment.storage_table_owner](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/role_assignment) | resource |
| [azurerm_role_assignment.storage_table_vm_identity](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/role_assignment) | resource |
| [azurerm_servicebus_namespace.deployment_servicebus](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/servicebus_namespace) | resource |
| [azurerm_storage_account.deployment_storage](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/storage_account) | resource |
| [azurerm_storage_container.object_store](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/storage_container) | resource |
| [azurerm_storage_container.portal_content](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/storage_container) | resource |
| [random_id.unique_name_suffix](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/id) | resource |
| [random_password.pfx_password](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/password) | resource |
| [azurerm_client_config.current](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/client_config) | data source |
| [azurerm_cosmosdb_sql_role_definition.data_contributor](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/cosmosdb_sql_role_definition) | data source |
| [azurerm_key_vault_secret.backend_address_pools](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/key_vault_secret) | data source |
| [azurerm_key_vault_secret.ingress_fqdn](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/key_vault_secret) | data source |
| [azurerm_key_vault_secret.portal_web_context](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/key_vault_secret) | data source |
| [azurerm_key_vault_secret.vm_identity_id](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/key_vault_secret) | data source |
| [azurerm_key_vault_secret.vm_identity_principal_id](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/key_vault_secret) | data source |
| [azurerm_key_vault_secret.vm_image_ids](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/key_vault_secret) | data source |
| [azurerm_private_dns_zone.cosmos_private_dns_zone](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/private_dns_zone) | data source |
| [azurerm_private_dns_zone.privatelink_blob](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/private_dns_zone) | data source |
| [azurerm_private_dns_zone.servicebus_private_dns_zone](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/private_dns_zone) | data source |

The `vms` module creates primary and standby VMs through `azapi_resource.vm` in
the shared [base_vm module](../../modules/base_vm/main.tf). The
[azvm_fileserver module](../../modules/azvm_fileserver/main.tf) manages the
dedicated file-server VM, NIC, data disk, disk attachment, disk initialization
command, private DNS record, and file-server Key Vault metadata.

### Windows provisioning logs

Apply and CI logs label stdout and stderr separately for OS preparation, data
preparation, and owned file-server initialization. Managed Run Command publishes
both streams to the private enterprise `logs` container. The runner tails the
blobs as bytes become visible and drains them at completion, including after a
guest failure. The runner needs blob read access; the VM's managed identity
needs write access. Output is not a Terraform state output. The blob retention
policy controls how long the remote log remains available.

For an in-place migration from the former file-server initialization extension,
verify that the file-server image includes identity support and that the
initialized data disk has a marker matching the image, VM, and disk. The new
command refuses to initialize an existing disk without a valid marker. If
either prerequisite is missing, stop and use an approved migration procedure.
Review the plan to confirm that the extension is removed and the command runner
is created without replacing the file-server VM or disk. Before retrying or
reverting, confirm that no initialization command is still running. Preserve
the existing disk and identity markers.

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| azure_region | Azure region display name | `string` | n/a | yes |
| deployment_id | ArcGIS Enterprise deployment ID | `string` | `"enterprise-base-windows"` | no |
| enterprise_id | ArcGIS Enterprise ID | `string` | `"arcgis"` | no |
| fileserver_backup_retention_days | Number of daily file-server VM recovery points to retain | `number` | `30` | no |
| fileserver_backup_time | UTC start time for the daily file-server VM backup | `string` | `"23:00"` | no |
| fileserver_data_disk_iops | Provisioned data disk IOPS for PremiumV2_LRS and UltraSSD_LRS disks | `number` | `null` | no |
| fileserver_data_disk_size_gb | Data disk size in GB for the dedicated Windows file-server VM | `number` | `1024` | no |
| fileserver_data_disk_storage_account_type | Data disk storage account type for the dedicated Windows file-server VM | `string` | `"Premium_LRS"` | no |
| fileserver_data_disk_throughput | Provisioned data disk throughput in MB/s for PremiumV2_LRS and UltraSSD_LRS disks | `number` | `null` | no |
| fileserver_vm_size | Azure VM size for the dedicated Windows file-server VM | `string` | `"Standard_D8s_v5"` | no |
| ingress_id | ArcGIS Enterprise ingress ID | `string` | `"enterprise-ingress"` | no |
| is_ha | If true, the deployment is in high availability mode | `bool` | `true` | no |
| os_disk_size | OS capacity in GiB, including the file server | `number` | `256` | no |
| os_disk_storage_account_type | Primary, standby, and dedicated Windows file-server OS disk storage account type | `string` | `"Premium_LRS"` | no |
| data_disk_size | Primary/standby data capacity in GiB; at least the image size | `number` | `1024` | no |
| data_disk_storage_account_type | Primary/standby data disk storage account type | `string` | `"Premium_LRS"` | no |
| storage_replication_type | Deployment storage account replication type | `string` | `"ZRS"` | no |
| storage_account_tier | Deployment storage account tier | `string` | `"Premium"` | no |
| subnet_id | VMs subnet ID (by default, the first private subnet is used) | `string` | `null` | no |
| vm_admin_password | VM administrator password | `string` | n/a | yes |
| vm_admin_username | VM administrator username | `string` | `"vmadmin"` | no |
| vm_size | Azure VM size | `string` | `"Standard_D8s_v5"` | no |

## Outputs

| Name | Description |
|------|-------------|
| deployment_url | Portal for ArcGIS URL |
| fileserver_private_dns | Private DNS name of the dedicated Windows file-server VM |
| fileserver_recovery_vault_name | Recovery Services vault protecting the dedicated Windows file-server VM |
| fileserver_security_group_id | Subnet network security group ID shared by the Windows file server, primary and standby VMs |
