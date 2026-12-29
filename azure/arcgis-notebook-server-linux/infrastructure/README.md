# Infrastructure Terraform Module for ArcGIS Notebook Server on Linux

The Terraform module provisions Azure resources for ArcGIS Notebook Server deployment on the Linux platform.

![Infrastructure for ArcGIS Notebook Server on Linux](arcgis-notebook-server-linux-infrastructure.png "Infrastructure for ArcGIS Notebook Server on Linux")  

The module creates network interfaces in the first private subnet or the subnet specified by subnet_id input variable and
launches one primary and N node VMs (configurable via node_count) in a Virtual Machine Scale Set (VMSS) across two different zones of the specified Azure region.
The primary VM is pinned to zone "1". Node VMs alternate between zones "2" and
"1", starting with the first node in zone "2"; the primary and nodes together
are distributed as evenly as possible across the two zones.
The VMs are launched from images retrieved from "${var.deployment_id}-vm-image-primary" and "${var.deployment_id}-vm-image-node" secrets of the enterprise's Key Vault.
The images must be created by the Packer Template for ArcGIS Notebook Server on Linux.

Each VM is created through the shared `base_vm` module with its own configurable
managed data disk restored from gallery image LUN 0 (`FromImage`), not a blank
replacement disk. The disk contains `/opt`, including Notebook Server and
`/opt/docker`. `data_disk_size` defaults to 256 GiB and must be at least the
image's data disk size; images without LUN 0 and requests to shrink the baked
disk are rejected. The image's UUID-based mount and startup service verify the
filesystem and grow it to the deployed disk capacity at boot.

The network interfaces are associated with the backend address pool "notebook-server" of the Application Gateway created by the ingress
Terraform module to make the VMs accessible from the Application Gateway.

For the VMs the module creates "A" records in the internal private DNS zone to make them addressable using the permanent DNS names.

> Note that the VMs will be terminated and recreated if the infrastructure Terraform module
  is applied again after the image IDs in the Key Vault secrets were modified by a new image build.

The module creates a storage account for the ArcGIS Notebook Server config store and, optionally, another for the file store with a "fileserver" NFS file share.
The storage accounts created by the module use private endpoints and storage firewall rules with a default deny action and an allow rule for the VM subnet.
These controls do not by themselves guarantee that access is restricted exclusively to the VM subnet; private endpoint reachability depends on network routing and security controls.
The managed identity of the VMs is granted "Storage Blob Data Contributor" and "Storage Table Data Contributor" roles to access the config store storage account.
The creation of the file store is conditional: if fileserver_deployment_id is `null`, the module provisions a new storage account and NFS share.
If an ID is provided, the module instead mounts the existing NFS share from that specified deployment to all virtual machines.
Both deployments must be on the same platform (Linux or Windows) and in the same VNet subnet.

The module also extends the root volume of the VMs and mounts the file share to the VMs.

The module creates a certificate for backend services/endpoints signed by the ingress CA and
uploads the certificate to the repository storage container.

The deployment's Monitoring Subsystem consists of a shared dashboard in Azure Monitor that displays
the key metrics of the deployment's VMs and storage infrastructure.

All the created Azure resources are tagged with ArcGISEnterpriseID and ArcGISDeploymentID tags.

## Requirements

On the machine where Terraform is executed:

* Terraform 1.17.3 or later must be installed, as required by the shared `base_vm` module
* Python 3.9 or later must be installed
* azure-identity, azure-keyvault-secrets, azure-mgmt-compute, and azure-storage-blob Azure Python SDK packages must be installed
* Path to azure/scripts directory must be added to PYTHONPATH
* Azure credentials must be configured using "az login" command

## Key Vault Secrets

### Secrets Read by the Module

| Secret Name                                        | Description |
|----------------------------------------------------|-------------|
| ${var.deployment_id}-notebook-server-web-context   | Notebook Server web context |
| ${var.deployment_id}-os                            | Operating system ID |
| ${var.deployment_id}-vm-image-node                 | Node VM image ID |
| ${var.deployment_id}-vm-image-primary              | Primary VM image ID |
| ${var.fileserver_deployment_id}-aznfs-network-path | NFS network path for the file server (if ${var.fileserver_deployment_id} is not null) |
| ${var.ingress_id}-backend-address-pools            | Application Gateway backend address pools |
| ${var.ingress_id}-ca-private-key                   | Private key of the ingress CA root certificate |
| ${var.ingress_id}-ca-root-cert                     | Root certificate used by Application Gateway to validate the backend's identity |  
| ${var.ingress_id}-ingress-fqdn                     | Ingress FQDN |
| ${var.portal_deployment_id}-deployment-url         | Portal deployment URL |
| storage-account-key                                | Enterprise storage account key |
| storage-account-name                               | Enterprise storage account name |
| subnets                                            | VNet subnet IDs |
| vm-identity-id                                     | User-assigned VM identity resource ID |
| vm-identity-principal-id                           | User-assigned VM identity principal ID |
| vnet-id                                            | VNet ID |

### Secrets Written by the Module

| Secret Name                               | Description |
|-------------------------------------------|-------------|
| ${var.deployment_id}-aznfs-network-path   | NFS network path for the file server (if ${var.fileserver_deployment_id} is null) |
| ${var.deployment_id}-backend-pfx-password | Password for the PFX certificate |
| ${var.deployment_id}-ingress-fqdn         | Ingress FQDN |
| ${var.deployment_id}-deployment-url       | Deployment URL |
| ${var.deployment_id}-portal-url           | Portal URL |
| ${var.deployment_id}-storage-account-name | Config Store's storage account name |

## Providers

| Name | Version |
|------|---------|
| azapi | ~> 2.14.0 |
| azurerm | ~> 5.16.0 |
| null | n/a |
| random | n/a |
| tls | ~> 4.4.2 |

## Modules

| Name | Source | Version |
|------|--------|---------|
| aznfs_fileserver | ../../modules/aznfs_fileserver | n/a |
| aznfs_mount | ../../modules/aznfs_mount | n/a |
| backend_cert | ../../modules/backend_cert | n/a |
| enterprise_core_info | ../../modules/enterprise_core_info | n/a |
| lv_extend | ../../modules/lv_extend | n/a |
| primary | ../../modules/base_vm | n/a |
| nodes | ../../modules/base_vm | n/a |

## Resources

The following table lists resources and data sources declared in this root module.

| Name | Type |
|------|------|
| [azurerm_key_vault_secret.deployment_url](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/key_vault_secret) | resource |
| [azurerm_key_vault_secret.ingress_fqdn](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/key_vault_secret) | resource |
| [azurerm_key_vault_secret.pfx_password](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/key_vault_secret) | resource |
| [azurerm_key_vault_secret.portal_url](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/key_vault_secret) | resource |
| [azurerm_key_vault_secret.storage_account_name](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/key_vault_secret) | resource |
| [azurerm_network_interface.nodes](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/network_interface) | resource |
| [azurerm_network_interface.primary](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/network_interface) | resource |
| [azurerm_network_interface_application_gateway_backend_address_pool_association.nodes](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/network_interface_application_gateway_backend_address_pool_association) | resource |
| [azurerm_network_interface_application_gateway_backend_address_pool_association.primary](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/network_interface_application_gateway_backend_address_pool_association) | resource |
| [azurerm_orchestrated_virtual_machine_scale_set.vmss](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/orchestrated_virtual_machine_scale_set) | resource |
| [azurerm_portal_dashboard.deployment](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/portal_dashboard) | resource |
| [azurerm_private_dns_a_record.nodes](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/private_dns_a_record) | resource |
| [azurerm_private_dns_a_record.primary](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/private_dns_a_record) | resource |
| [azurerm_private_endpoint.config_store_blob_pe](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/private_endpoint) | resource |
| [azurerm_private_endpoint.config_store_table_pe](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/private_endpoint) | resource |
| [azurerm_resource_group.deployment_rg](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/resource_group) | resource |
| [azurerm_role_assignment.blob_store](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/role_assignment) | resource |
| [azurerm_role_assignment.table_store](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/role_assignment) | resource |
| [azurerm_storage_account.config_store](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/storage_account) | resource |
| [random_id.unique_name_suffix](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/id) | resource |
| [random_password.pfx_password](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/password) | resource |
| [azurerm_client_config.current](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/client_config) | data source |
| [azurerm_key_vault_secret.backend_address_pools](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/key_vault_secret) | data source |
| [azurerm_key_vault_secret.ingress_fqdn](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/key_vault_secret) | data source |
| [azurerm_key_vault_secret.node_vm_image_id](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/key_vault_secret) | data source |
| [azurerm_key_vault_secret.notebook_server_web_context](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/key_vault_secret) | data source |
| [azurerm_key_vault_secret.portal_deployment_url](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/key_vault_secret) | data source |
| [azurerm_key_vault_secret.primary_vm_image_id](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/key_vault_secret) | data source |
| [azurerm_key_vault_secret.vm_identity_id](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/key_vault_secret) | data source |
| [azurerm_key_vault_secret.vm_identity_principal_id](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/key_vault_secret) | data source |
| [azurerm_key_vault_secret.vm_image_os](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/key_vault_secret) | data source |
| [azurerm_private_dns_zone.privatelink_blob](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/private_dns_zone) | data source |
| [azurerm_private_dns_zone.privatelink_table](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/private_dns_zone) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| azure_region | Azure region display name | `string` | n/a | yes |
| data_disk_size | Per-VM /opt data disk capacity in GiB; must be at least the image data disk size | `number` | `256` | no |
| data_disk_storage_account_type | Primary/worker data disk storage account type | `string` | `"Premium_LRS"` | no |
| deployment_id | ArcGIS Notebook Server deployment ID | `string` | `"notebook-server-linux"` | no |
| enterprise_id | ArcGIS Enterprise ID | `string` | `"arcgis"` | no |
| fileserver_billing_model_version | Azure Files provisioning model. V2 is for new deployments; existing deployments must explicitly retain V1 to avoid storage replacement. | `string` | `"V2"` | no |
| fileserver_deployment_id | Use the NFS file share from the deployment with the given ID. If not specified, a dedicated NFS file share will be created for this deployment. | `string` | `null` | no |
| fileserver_iops | Provisioned V2 IOPS. Set null for V1 or an existing shared file server. | `number` | `10000` | no |
| fileserver_size | Provisioned NFS file share capacity in GiB; V2 performance is configured separately. Applied only when fileserver_deployment_id is null. | `number` | `1024` | no |
| fileserver_throughput | Provisioned V2 throughput in MiB/s; trial profile requiring workload and cost review. Set null for V1 or an existing shared file server. | `number` | `500` | no |
| ingress_id | ArcGIS Enterprise ingress ID | `string` | `"enterprise-ingress"` | no |
| node_count | Number of node VMs (excluding the primary VM) | `number` | `1` | no |
| os_disk_size | OS disk size in GB | `number` | `256` | no |
| os_disk_storage_account_type | Primary/worker OS disk storage account type | `string` | `"Premium_LRS"` | no |
| portal_deployment_id | Portal for ArcGIS deployment ID | `string` | `"enterprise-base-windows"` | no |
| storage_replication_type | The replication type of the storage accounts. Possible values are: LRS (Locally-redundant storage), ZRS (Zone-redundant storage) . | `string` | `"ZRS"` | no |
| subnet_id | VMs subnet ID (by default, the first private subnet is used) | `string` | `null` | no |
| vm_admin_password | VM administrator password | `string` | `null` | no |
| vm_admin_public_ssh_key_path | VM administrator public SSH key file path. If not provided, password authentication will be used for the VMs. | `string` | `null` | no |
| vm_admin_username | VM administrator username | `string` | `"vmadmin"` | no |
| vm_size | Azure VM size | `string` | `"Standard_D8s_v5"` | no |

## Outputs

| Name | Description |
|------|-------------|
| deployment_url | ArcGIS Notebook Server URL |

