# Copyright 2025-2026 Esri
#
# Licensed under the Apache License Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
# http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

terraform {
  backend "azurerm" {
    key = "terraform/arcgis/enterprise-base-windows/infrastructure.tfstate"
  }

  required_providers {
    azapi = {
      source  = "Azure/azapi"
      version = "~> 2.14.0"
    }
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.16.0"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.4.2"
    }
  }

  required_version = ">= 1.17.3"
}

provider "azurerm" {
  resource_provider_registrations = "legacy"
  storage_use_azuread             = true
  features {
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
  }
}

data "azurerm_client_config" "current" {}

data "azurerm_key_vault_secret" "vm_identity_id" {
  name         = "vm-identity-id"
  key_vault_id = module.enterprise_core_info.vault_id
}

data "azurerm_key_vault_secret" "vm_identity_principal_id" {
  name         = "vm-identity-principal-id"
  key_vault_id = module.enterprise_core_info.vault_id
}

data "azurerm_key_vault_secret" "vm_image_ids" {
  count        = length(local.vm_roles)
  name         = "${var.deployment_id}-vm-image-${local.vm_roles[count.index]}"
  key_vault_id = module.enterprise_core_info.vault_id
}

data "azurerm_key_vault_secret" "portal_web_context" {
  name         = "${var.deployment_id}-portal-web-context"
  key_vault_id = module.enterprise_core_info.vault_id
}

data "azurerm_key_vault_secret" "backend_address_pools" {
  name         = "${var.ingress_id}-backend-address-pools"
  key_vault_id = module.enterprise_core_info.vault_id
}

data "azurerm_key_vault_secret" "ingress_fqdn" {
  name         = "${var.ingress_id}-ingress-fqdn"
  key_vault_id = module.enterprise_core_info.vault_id
}

data "azurerm_private_dns_zone" "privatelink_blob" {
  name                = "privatelink.blob.core.windows.net"
  resource_group_name = "${var.enterprise_id}-infrastructure-core"
}

data "azurerm_private_dns_zone" "cosmos_private_dns_zone" {
  count               = var.is_ha ? 1 : 0
  name                = "privatelink.documents.azure.com"
  resource_group_name = "${var.enterprise_id}-infrastructure-core"
}

data "azurerm_private_dns_zone" "servicebus_private_dns_zone" {
  count               = var.is_ha ? 1 : 0
  name                = "privatelink.servicebus.windows.net"
  resource_group_name = "${var.enterprise_id}-infrastructure-core"
}

locals {
  namespace               = "gis${random_id.unique_name_suffix.hex}"
  ingress_fqdn            = nonsensitive(data.azurerm_key_vault_secret.ingress_fqdn.value)
  portal_web_context      = nonsensitive(data.azurerm_key_vault_secret.portal_web_context.value)
  vm_roles                = var.is_ha ? ["primary", "standby"] : ["primary"]
  zones                   = var.is_ha ? ["1", "2"] : ["1"]
  subnet_id               = var.subnet_id != null ? var.subnet_id : element(module.enterprise_core_info.private_subnets, 0)
  backend_address_pool_id = jsondecode(data.azurerm_key_vault_secret.backend_address_pools.value)["enterprise-base"]
  monitored_vm_ids        = concat(module.vms[*].id, [module.azvm_fileserver.vm_id])
}

module "enterprise_core_info" {
  source        = "../../modules/enterprise_core_info"
  enterprise_id = var.enterprise_id
}

resource "azurerm_resource_group" "deployment_rg" {
  name     = "${var.enterprise_id}-${var.deployment_id}-rg"
  location = var.azure_region

  tags = {
    ArcGISEnterpriseID = var.enterprise_id
    ArcGISDeploymentID = var.deployment_id
  }
}

resource "azurerm_network_interface" "nics" {
  count               = length(local.vm_roles)
  name                = "${local.vm_roles[count.index]}-nic"
  location            = var.azure_region
  resource_group_name = azurerm_resource_group.deployment_rg.name

  accelerated_networking_enabled = true

  ip_configuration {
    name                          = "internal"
    primary                       = true
    subnet_id                     = local.subnet_id
    private_ip_address_allocation = "Dynamic"
  }

  tags = {
    ArcGISEnterpriseID = var.enterprise_id
    ArcGISDeploymentID = var.deployment_id
    ArcGISRole         = local.vm_roles[count.index]
  }
}

resource "azurerm_orchestrated_virtual_machine_scale_set" "vmss" {
  name                = var.deployment_id
  location            = azurerm_resource_group.deployment_rg.location
  resource_group_name = azurerm_resource_group.deployment_rg.name

  platform_fault_domain_count = 1
  zones                       = local.zones

  tags = {
    ArcGISEnterpriseID = var.enterprise_id
    ArcGISDeploymentID = var.deployment_id
  }
}

module "azvm_fileserver" {
  source                         = "../../modules/azvm_fileserver"
  enterprise_id                  = var.enterprise_id
  deployment_id                  = var.deployment_id
  azure_region                   = var.azure_region
  resource_group_name            = azurerm_resource_group.deployment_rg.name
  subnet_id                      = local.subnet_id
  vault_id                       = module.enterprise_core_info.vault_id
  vm_identity_id                 = data.azurerm_key_vault_secret.vm_identity_id.value
  vm_size                        = var.fileserver_vm_size
  admin_username                 = var.vm_admin_username
  admin_password                 = var.vm_admin_password
  data_disk_size_gb              = var.fileserver_data_disk_size_gb
  data_disk_storage_account_type = var.fileserver_data_disk_storage_account_type
  data_disk_iops                 = var.fileserver_data_disk_iops
  data_disk_throughput_mbps      = var.fileserver_data_disk_throughput
  os_disk_size                   = var.os_disk_size
  os_disk_storage_account_type   = var.os_disk_storage_account_type
}

module "vms" {
  count          = length(local.vm_roles)
  source         = "../../modules/base_vm"
  admin_password = var.vm_admin_password
  settings = {
    name                           = local.vm_roles[count.index]
    zone                           = local.zones[count.index]
    resource_group_id              = azurerm_resource_group.deployment_rg.id
    location                       = azurerm_resource_group.deployment_rg.location
    scale_set_id                   = azurerm_orchestrated_virtual_machine_scale_set.vmss.id
    size                           = var.vm_size
    admin_username                 = var.vm_admin_username
    windows                        = true
    image_id                       = data.azurerm_key_vault_secret.vm_image_ids[count.index].value
    nic_id                         = azurerm_network_interface.nics[count.index].id
    os_disk_size                   = var.os_disk_size
    data_disk_size                 = var.data_disk_size
    os_disk_storage_account_type   = var.os_disk_storage_account_type
    data_disk_storage_account_type = var.data_disk_storage_account_type
    identity_id                    = data.azurerm_key_vault_secret.vm_identity_id.value
    tags = {
      ArcGISEnterpriseID = var.enterprise_id
      ArcGISDeploymentID = var.deployment_id
      ArcGISRole         = local.vm_roles[count.index]
    }
  }
}

# Copy the deployment's ingress FQDN from the ingress Key Vault secret
resource "azurerm_key_vault_secret" "ingress_fqdn" {
  name         = "${var.deployment_id}-ingress-fqdn"
  value        = local.ingress_fqdn
  key_vault_id = module.enterprise_core_info.vault_id

  tags = {
    ArcGISEnterpriseID = var.enterprise_id
    ArcGISDeploymentID = var.deployment_id
  }
}

resource "azurerm_key_vault_secret" "deployment_url" {
  name         = "${var.deployment_id}-deployment-url"
  value        = "https://${local.ingress_fqdn}/${local.portal_web_context}"
  key_vault_id = module.enterprise_core_info.vault_id

  tags = {
    ArcGISEnterpriseID = var.enterprise_id
    ArcGISDeploymentID = var.deployment_id
  }
}

# Create a record in the internal hosted zone for each VM.
# So the VMS can be addressed by their permanent DNS names like  
# primary.<deployment_id>.<enterprise_id>.internal and
# standby.<deployment_id>.<enterprise_id>.internal
data "azurerm_private_dns_zone" "internal" {
  name                = "${var.enterprise_id}.internal"
  resource_group_name = "${var.enterprise_id}-infrastructure-core"
}

resource "azurerm_private_dns_a_record" "fqdn" {
  count               = length(azurerm_network_interface.nics)
  name                = "${local.vm_roles[count.index]}.${var.deployment_id}"
  private_dns_zone_id = data.azurerm_private_dns_zone.internal.id
  ttl                 = 300
  records = [
    azurerm_network_interface.nics[count.index].private_ip_address
  ]
}

# Associate the NICs of the VMs with the backend address pool of the Application Gateway
resource "azurerm_network_interface_application_gateway_backend_address_pool_association" "targets" {
  count                   = length(azurerm_network_interface.nics)
  network_interface_id    = azurerm_network_interface.nics[count.index].id
  ip_configuration_name   = "internal"
  backend_address_pool_id = local.backend_address_pool_id
}

resource "random_id" "unique_name_suffix" {
  keepers = {
    # Generate a new id each time we switch to a new enterprise id
    enterprise_id = var.enterprise_id
    deployment_id = var.deployment_id
  }

  byte_length = 8
}

resource "azurerm_storage_account" "deployment_storage" {
  name                     = local.namespace
  resource_group_name      = azurerm_resource_group.deployment_rg.name
  location                 = azurerm_resource_group.deployment_rg.location
  account_tier             = var.storage_account_tier
  account_kind             = var.storage_account_tier == "Premium" ? "BlockBlobStorage" : "StorageV2"
  account_replication_type = var.storage_replication_type
  # Public network access is enabled for the storage account because it is required
  # just to create the blob containers.
  # public_network_access_enabled     = true
  shared_access_key_enabled         = false
  allow_nested_items_to_be_public   = false
  infrastructure_encryption_enabled = true

  network_rules {
    default_action             = "Deny"
    virtual_network_subnet_ids = [local.subnet_id]
  }

  tags = {
    ArcGISEnterpriseID = var.enterprise_id
    ArcGISDeploymentID = var.deployment_id
  }
}

# Create a private endpoint for the storage account to enable secure, private connectivity from the VMs to the storage account.
resource "azurerm_private_endpoint" "blob_storage_pe" {
  name                = "blob-storage-pe"
  location            = azurerm_resource_group.deployment_rg.location
  resource_group_name = azurerm_resource_group.deployment_rg.name
  subnet_id           = local.subnet_id

  private_service_connection {
    name                           = "storage-connection"
    private_connection_resource_id = azurerm_storage_account.deployment_storage.id
    subresource_names              = ["blob"]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name                 = "storage-dns-group"
    private_dns_zone_ids = [data.azurerm_private_dns_zone.privatelink_blob.id]
  }

  tags = {
    ArcGISEnterpriseID = var.enterprise_id
    ArcGISDeploymentID = var.deployment_id
  }
}

# Assign Storage Blob Data Owner role to the current user identity
resource "azurerm_role_assignment" "storage_blob_owner" {
  principal_id                     = data.azurerm_client_config.current.object_id
  role_definition_name             = "Storage Blob Data Owner"
  scope                            = azurerm_storage_account.deployment_storage.id
  skip_service_principal_aad_check = true
}

resource "azurerm_role_assignment" "storage_table_owner" {
  principal_id                     = data.azurerm_client_config.current.object_id
  role_definition_name             = "Storage Table Data Contributor"
  scope                            = azurerm_storage_account.deployment_storage.id
  skip_service_principal_aad_check = true
}

# Assign Storage Blob Data Owner role to the VM identity
resource "azurerm_role_assignment" "storage_blob_vm_identity" {
  principal_id                     = data.azurerm_key_vault_secret.vm_identity_principal_id.value
  role_definition_name             = "Storage Blob Data Owner"
  scope                            = azurerm_storage_account.deployment_storage.id
  skip_service_principal_aad_check = true
}

resource "azurerm_role_assignment" "storage_table_vm_identity" {
  principal_id                     = data.azurerm_key_vault_secret.vm_identity_principal_id.value
  role_definition_name             = "Storage Table Data Contributor"
  scope                            = azurerm_storage_account.deployment_storage.id
  skip_service_principal_aad_check = true
}

# Storage Containers for Portal content and Object Store
resource "azurerm_storage_container" "portal_content" {
  name                  = "portal-content"
  storage_account_id    = azurerm_storage_account.deployment_storage.id
  container_access_type = "private"
}

resource "azurerm_storage_container" "object_store" {
  name                  = "object-store"
  storage_account_id    = azurerm_storage_account.deployment_storage.id
  container_access_type = "private"
}

resource "azurerm_key_vault_secret" "storage_account_name" {
  name         = "${var.deployment_id}-storage-account-name"
  value        = azurerm_storage_account.deployment_storage.name
  key_vault_id = module.enterprise_core_info.vault_id

  tags = {
    ArcGISEnterpriseID = var.enterprise_id
    ArcGISDeploymentID = var.deployment_id
  }
}

# Cosmos DB account for ArcGIS Enterprise
resource "azurerm_cosmosdb_account" "deployment_cosmosdb" {
  count               = var.is_ha ? 1 : 0
  name                = local.namespace
  location            = azurerm_resource_group.deployment_rg.location
  resource_group_name = azurerm_resource_group.deployment_rg.name
  offer_type          = "Standard"
  kind                = "GlobalDocumentDB"
  # is_virtual_network_filter_enabled = true

  consistency_policy {
    consistency_level = "Strong"
  }

  backup {
    type = "Continuous"
    tier = "Continuous30Days"
  }

  geo_location {
    location          = azurerm_resource_group.deployment_rg.location
    failover_priority = 0
  }

  tags = {
    ArcGISEnterpriseID = var.enterprise_id
    ArcGISDeploymentID = var.deployment_id
  }
}

resource "azurerm_private_endpoint" "cosmos_pe" {
  count               = var.is_ha ? 1 : 0
  name                = "cosmos-pe"
  location            = azurerm_cosmosdb_account.deployment_cosmosdb[0].location
  resource_group_name = azurerm_cosmosdb_account.deployment_cosmosdb[0].resource_group_name
  subnet_id           = local.subnet_id

  private_service_connection {
    name                           = "psc-cosmos-sql"
    private_connection_resource_id = azurerm_cosmosdb_account.deployment_cosmosdb[0].id
    is_manual_connection           = false
    subresource_names              = ["Sql"] # Case sensitive!
  }

  private_dns_zone_group {
    name                 = "cosmos-dns-group"
    private_dns_zone_ids = [data.azurerm_private_dns_zone.cosmos_private_dns_zone[0].id]
  }

  tags = {
    ArcGISEnterpriseID = var.enterprise_id
    ArcGISDeploymentID = var.deployment_id
  }
}

resource "azurerm_cosmosdb_sql_database" "config_store" {
  count               = var.is_ha ? 1 : 0
  name                = "config-store"
  resource_group_name = azurerm_cosmosdb_account.deployment_cosmosdb[0].resource_group_name
  account_name        = azurerm_cosmosdb_account.deployment_cosmosdb[0].name
  # throughput          = 400
}

# Assign Cosmos DB Operator role to the current user identity
resource "azurerm_role_assignment" "cosmosdb_owner" {
  count                            = var.is_ha ? 1 : 0
  principal_id                     = data.azurerm_client_config.current.object_id
  role_definition_name             = "Cosmos DB Operator"
  scope                            = azurerm_cosmosdb_account.deployment_cosmosdb[0].id
  skip_service_principal_aad_check = true
}

# Assign Cosmos DB Operator role to the VM identity
resource "azurerm_role_assignment" "cosmosdb_vm_identity" {
  count                            = var.is_ha ? 1 : 0
  principal_id                     = data.azurerm_key_vault_secret.vm_identity_principal_id.value
  role_definition_name             = "Cosmos DB Operator"
  scope                            = azurerm_cosmosdb_account.deployment_cosmosdb[0].id
  skip_service_principal_aad_check = true
}

# Assign Data Contributor role to the current user identity and VM identity for Cosmos DB SQL API
data "azurerm_cosmosdb_sql_role_definition" "data_contributor" {
  count               = var.is_ha ? 1 : 0
  account_name        = azurerm_cosmosdb_account.deployment_cosmosdb[0].name
  resource_group_name = azurerm_cosmosdb_account.deployment_cosmosdb[0].resource_group_name
  role_definition_id  = "00000000-0000-0000-0000-000000000002" # Built-in Data Contributor role ID
}

resource "azurerm_cosmosdb_sql_role_assignment" "cosmosdb_owner" {
  count               = var.is_ha ? 1 : 0
  account_name        = azurerm_cosmosdb_account.deployment_cosmosdb[0].name
  resource_group_name = azurerm_cosmosdb_account.deployment_cosmosdb[0].resource_group_name
  principal_id        = data.azurerm_client_config.current.object_id
  role_definition_id  = data.azurerm_cosmosdb_sql_role_definition.data_contributor[0].id
  scope               = azurerm_cosmosdb_account.deployment_cosmosdb[0].id
}

resource "azurerm_cosmosdb_sql_role_assignment" "cosmosdb_vm_identity" {
  count               = var.is_ha ? 1 : 0
  account_name        = azurerm_cosmosdb_account.deployment_cosmosdb[0].name
  resource_group_name = azurerm_cosmosdb_account.deployment_cosmosdb[0].resource_group_name
  principal_id        = data.azurerm_key_vault_secret.vm_identity_principal_id.value
  role_definition_id  = data.azurerm_cosmosdb_sql_role_definition.data_contributor[0].id
  scope               = azurerm_cosmosdb_account.deployment_cosmosdb[0].id
}

# Service Bus namespace for ArcGIS Server configuration store
resource "azurerm_servicebus_namespace" "deployment_servicebus" {
  count                        = var.is_ha ? 1 : 0
  name                         = local.namespace
  location                     = azurerm_resource_group.deployment_rg.location
  resource_group_name          = azurerm_resource_group.deployment_rg.name
  sku                          = "Premium"
  capacity                     = 1
  premium_messaging_partitions = 1

  tags = {
    ArcGISEnterpriseID = var.enterprise_id
    ArcGISDeploymentID = var.deployment_id
  }
}

resource "azurerm_private_endpoint" "servicebus_pe" {
  count               = var.is_ha ? 1 : 0
  name                = "servicebus-pe"
  location            = azurerm_servicebus_namespace.deployment_servicebus[0].location
  resource_group_name = azurerm_servicebus_namespace.deployment_servicebus[0].resource_group_name
  subnet_id           = local.subnet_id

  private_service_connection {
    name                           = "psc-servicebus"
    private_connection_resource_id = azurerm_servicebus_namespace.deployment_servicebus[0].id
    is_manual_connection           = false
    subresource_names              = ["namespace"] # Required for Service Bus
  }

  private_dns_zone_group {
    name                 = "sb-dns-group"
    private_dns_zone_ids = [data.azurerm_private_dns_zone.servicebus_private_dns_zone[0].id]
  }

  tags = {
    ArcGISEnterpriseID = var.enterprise_id
    ArcGISDeploymentID = var.deployment_id
  }
}

# Assign Data Owner role to the current user identity
resource "azurerm_role_assignment" "servicebus_owner" {
  count                            = var.is_ha ? 1 : 0
  principal_id                     = data.azurerm_client_config.current.object_id
  role_definition_name             = "Azure Service Bus Data Owner"
  scope                            = azurerm_servicebus_namespace.deployment_servicebus[0].id
  skip_service_principal_aad_check = true
}

# Assign Data Owner role to the VM identity
resource "azurerm_role_assignment" "servicebus_vm_identity" {
  count                            = var.is_ha ? 1 : 0
  principal_id                     = data.azurerm_key_vault_secret.vm_identity_principal_id.value
  role_definition_name             = "Azure Service Bus Data Owner"
  scope                            = azurerm_servicebus_namespace.deployment_servicebus[0].id
  skip_service_principal_aad_check = true
}

module "prepare_os_disk" {
  source        = "../../modules/prepare_os_disk"
  enterprise_id = var.enterprise_id
  deployment_id = var.deployment_id
  machine_roles = concat(local.vm_roles, ["fileserver"])
  os_disk_size  = var.os_disk_size

  depends_on = [
    module.vms,
    module.azvm_fileserver
  ]
}

module "prepare_data_disk" {
  count          = length(local.vm_roles)
  source         = "../../modules/prepare_data_disk"
  enterprise_id  = var.enterprise_id
  deployment_id  = var.deployment_id
  machine_roles  = [local.vm_roles[count.index]]
  vm_resource_id = module.vms[count.index].id

  depends_on = [
    module.prepare_os_disk
  ]
}

# Create a self-signed certificates trusted by the Application Gateway 
# and store them in the repository storage container.
resource "random_password" "pfx_password" {
  length           = 16
  special          = true
  override_special = "!#$%*()-_=+[]{}:?"
}

module "backend_cert" {
  count                  = length(module.vms)
  source                 = "../../modules/backend_cert"
  common_name            = azurerm_network_interface.nics[count.index].private_ip_address
  deployment_id          = var.deployment_id
  ingress_id             = var.ingress_id
  key_vault_id           = module.enterprise_core_info.vault_id
  pfx_password           = random_password.pfx_password.result
  storage_account_id     = module.enterprise_core_info.storage_account_id
  storage_container_name = "repository"
}

# Store the PFX password in Azure Key Vault
resource "azurerm_key_vault_secret" "pfx_password" {
  name         = "${var.deployment_id}-backend-pfx-password"
  value        = random_password.pfx_password.result
  key_vault_id = module.enterprise_core_info.vault_id

  tags = {
    ArcGISEnterpriseID = var.enterprise_id
    ArcGISDeploymentID = var.deployment_id
  }

  depends_on = [
    module.backend_cert
  ]
}
