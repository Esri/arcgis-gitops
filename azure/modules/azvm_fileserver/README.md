# Terraform module azvm_fileserver

This reusable module creates or references a dedicated Windows Azure file-server VM. Azure ArcGIS Enterprise base deployments always call it without `fileserver_deployment_id` and therefore always own their file server.

When `fileserver_deployment_id` is null, the module creates the VM, NIC, configurable OS disk, configurable data disk, private DNS record, and Key Vault metadata. The VM inherits the existing NSG attached to `subnet_id`, just like the primary and standby VMs in that subnet.
The owning base deployment remains responsible for backup and lifecycle management. A future referenced deployment must use the same `enterprise_id` and enterprise Key Vault and must be in the enterprise VNet covered by the owner's subnet NSG rules.

The owned VM requires an image that explicitly records that it has no baked
service account or data disk. Managed Run Command initializes a new RAW disk at LUN 0.
After verifying that the new NTFS disk is mounted at `D:`, it transfers root
ownership from Network Service to built-in Administrators if needed, without
changing root access rules, and writes a protected VM/image binding. The command
does not substitute SIDs or repair a shared file server.

An already initialized disk must have a matching binding. If initialization
failed after formatting but before writing the binding, rerunning apply will
not adopt the initialized disk. Preserve any disk with data and use a reviewed
recovery workflow. If the disk is confirmed disposable, review a Terraform
plan to replace only the data disk and its attachment and rerun initialization.
Rebuild old images that lack independent disk identity support before deployment.

`os_disk_storage_account_type` independently configures the OS tier and defaults
to `Premium_LRS`. Supported OS tiers are `Standard_LRS`, `StandardSSD_LRS`,
and `Premium_LRS`. Check VM-size/regional compatibility, cost, performance, backup
readiness, and the Terraform conversion/replacement plan before changing tiers.

## Requirements

* Terraform 1.17.3 or later.

Terraform with AzureRM credentials authorized to read image/metadata secrets and
manage file-server resources. The owning deployment must supply an existing
subnet with an NSG, user-assigned VM identity, Key Vault, and file-server image.

## Providers

| Name | Version |
|------|---------|
| azurerm | ~> 5.16.0 |

## Modules

None.

## Resources

| Name | Type |
|------|------|
| azurerm_network_interface.fileserver | resource |
| azurerm_windows_virtual_machine.fileserver | resource |
| azurerm_managed_disk.data | resource |
| azurerm_virtual_machine_data_disk_attachment.data | resource |
| terraform_data.initialize_data_disk | resource |
| azurerm_private_dns_a_record.fileserver | resource |
| azurerm_key_vault_secret.private_dns | resource |
| azurerm_key_vault_secret.security_group_id | resource |
| azurerm_key_vault_secret.vm_id | resource |
| azurerm_key_vault_secret.image | data source |
| azurerm_key_vault_secret.shared_private_dns | data source |
| azurerm_key_vault_secret.shared_security_group_id | data source |
| azurerm_key_vault_secret.shared_vm_id | data source |
| azurerm_subnet.fileserver | data source |

## Network Security and Existing Deployments

The `security_group_id` output and `${deployment_id}-fileserver-security-group-id`
secret retain their names, but now identify the inherited subnet NSG for newly
created file servers. Referenced deployments continue to read the owner's stored
NSG ID.

For an existing deployment, review an infrastructure plan before applying:
Terraform should remove only the dedicated file-server NSG and its NIC
association, update the NSG metadata, and preserve the VM, NIC, disks, and backups.
The subnet NSG remains managed by the enterprise core infrastructure (or the
owner of a custom subnet). Review its effective rules for required file-server
access, including SMB, before approving the change; this module does not modify
those rules. Use approved infrastructure automation to apply or roll back the
change. Rolling back to the previous module recreates the dedicated NSG and NIC
association.

## Data Disk Initialization

The owning deployment attaches its managed data disk at LUN 0. Terraform then
runs [initialize_data_disk.ps1](scripts/initialize_data_disk.ps1) through Azure
Managed Run Command against the exact VM. The runner prints stdout and stderr
in the apply log and keeps the full streams in the private enterprise log container.

Initialization selects exactly one non-OS disk at LUN 0 and inventories
partitions, volumes, logical disks, optical drives (including empty drives),
PowerShell drives, and native DOS-device mappings. A recognized non-OS D:
partition or optical drive is relocated to an unused letter from T: through Z:.
OS/system devices, redirected or ambiguous mappings, and unknown occupants are
rejected. The displaced device is never formatted.

An offline target disk is brought online to inspect its existing partitions.
If a later safety check fails, it may remain online, but no partition is created
or formatted before the disk layout and D: occupant have been checked.

For an initialized independent file-server disk, the script first relocates any
recognized D: occupant and assigns D: to the identified LUN 0 partition. It
then verifies the disk, partition, NTFS volume, and native D: mapping before
checking the protected disk binding. A missing, untrusted, or mismatched binding
stops initialization before disk data or ACL changes; drive-letter relocation
and bringing an offline disk online may already have occurred.

Only a new RAW disk or a recognized RAW/Unknown volume is formatted. Existing
NTFS data is preserved on reruns; unsupported filesystems and missing volumes
fail explicitly. Before success, the script rechecks the disk identity, D:
partition, NTFS filesystem, native mount mapping, and online/writable state,
then writes, reads, and deletes a uniquely named probe. It creates `D:\data`
and grants inherited built-in Users Full Control on that directory so
namespace-specific file-server directories inherit the required permissions.
Any error returns exit code 1 with its original message and script stack trace.

## Key Vault Secrets

The module reads `${deployment_id}-vm-image-fileserver` when creating a VM.
It writes the following metadata for the owning deployment. When referencing an
owner, it reads these names using `${fileserver_deployment_id}` instead:

| Name | Description |
| --- | --- |
| `${deployment_id}-fileserver-private-dns` | Private DNS name |
| `${deployment_id}-fileserver-security-group-id` | Inherited subnet NSG ID |
| `${deployment_id}-fileserver-vm-id` | Virtual machine ID |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| enterprise_id | ArcGIS Enterprise ID | `string` | n/a | yes |
| deployment_id | ArcGIS deployment ID | `string` | n/a | yes |
| fileserver_deployment_id | Existing owning deployment ID; otherwise creates a dedicated VM | `string` | `null` | no |
| azure_region | Azure region | `string` | n/a | yes |
| resource_group_name | Deployment resource group name | `string` | n/a | yes |
| subnet_id | Subnet shared with primary/standby VMs, with an existing NSG | `string` | n/a | yes |
| vault_id | Enterprise Key Vault ID | `string` | n/a | yes |
| vm_identity_id | User-assigned managed identity ID | `string` | n/a | yes |
| vm_size | Azure file-server VM size | `string` | n/a | yes |
| admin_username | VM administrator username | `string` | n/a | yes |
| admin_password | Sensitive VM administrator password | `string` | n/a | yes |
| os_disk_size | File-server OS disk capacity in GiB | `number` | `256` | no |
| os_disk_storage_account_type | File-server OS disk storage account type | `string` | `"Premium_LRS"` | no |
| data_disk_size_gb | Data disk capacity in GB | `number` | n/a | yes |
| data_disk_storage_account_type | Data disk storage account type | `string` | n/a | yes |
| data_disk_iops | Provisioned data disk IOPS where supported | `number` | `null` | no |
| data_disk_throughput_mbps | Provisioned data disk throughput in MB/s where supported | `number` | `null` | no |

## Outputs

| Name | Description |
| --- | --- |
| `vm_id` | Created or referenced VM ID |
| `private_dns` | Created or referenced private DNS name |
| `security_group_id` | Inherited subnet or referenced owner's NSG ID |
