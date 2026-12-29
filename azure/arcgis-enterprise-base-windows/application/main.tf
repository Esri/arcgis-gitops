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
  required_version = ">= 1.17.3"
  backend "azurerm" {
    key = "terraform/arcgis/enterprise-base-windows/application.tfstate"
  }

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.16.0"
    }
  }
}

provider "azurerm" {
  resource_provider_registrations = "legacy"
  features {
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
  }
  storage_use_azuread = true
}

data "azurerm_client_config" "current" {}

data "azurerm_key_vault_secret" "ingress_fqdn" {
  name         = "${var.deployment_id}-ingress-fqdn"
  key_vault_id = module.enterprise_core_info.vault_id
}

data "azurerm_key_vault_secret" "storage_account_name" {
  name         = "${var.deployment_id}-storage-account-name"
  key_vault_id = module.enterprise_core_info.vault_id
}

data "azurerm_key_vault_secret" "portal_web_context" {
  name         = "${var.deployment_id}-portal-web-context"
  key_vault_id = module.enterprise_core_info.vault_id
}

data "azurerm_key_vault_secret" "server_web_context" {
  name         = "${var.deployment_id}-server-web-context"
  key_vault_id = module.enterprise_core_info.vault_id
}

data "azurerm_key_vault_secret" "backend_pfx_password" {
  name         = "${var.deployment_id}-backend-pfx-password"
  key_vault_id = module.enterprise_core_info.vault_id
}

data "azurerm_key_vault_secret" "vm_identity_client_id" {
  name         = "vm-identity-client-id"
  key_vault_id = module.enterprise_core_info.vault_id
}

data "azurerm_key_vault_secret" "fileserver_private_dns" {
  name         = "${var.deployment_id}-fileserver-private-dns"
  key_vault_id = module.enterprise_core_info.vault_id
}

data "azurerm_virtual_machine" "primary" {
  name                = "primary"
  resource_group_name = "${var.enterprise_id}-${var.deployment_id}-rg"
}

data "azurerm_resources" "standby" {
  type = "Microsoft.Compute/virtualMachines"

  required_tags = {
    ArcGISEnterpriseID = var.enterprise_id
    ArcGISDeploymentID = var.deployment_id
    ArcGISRole         = "standby"
  }
}

data "azurerm_virtual_machine" "standby" {
  count               = length(data.azurerm_resources.standby.resources) > 0 ? 1 : 0
  name                = data.azurerm_resources.standby.resources[0].name
  resource_group_name = "${var.enterprise_id}-${var.deployment_id}-rg"
}

locals {
  namespace               = nonsensitive(data.azurerm_key_vault_secret.storage_account_name.value)
  fileserver_local_root   = "D:\\data\\${local.namespace}"
  fileserver_unc_root     = "\\\\${local.fileserver_hostname}\\${local.namespace}"
  server_directories_root = "${local.fileserver_unc_root}\\arcgisserver"
  datastore_backup_prefix = "datastore-backups/${var.deployment_id}/${local.namespace}/relational"
  portal_web_context      = nonsensitive(data.azurerm_key_vault_secret.portal_web_context.value)
  server_web_context      = nonsensitive(data.azurerm_key_vault_secret.server_web_context.value)

  manifest_file_path = "../manifests/arcgis-enterprise-azure-files-${var.arcgis_version}.json"
  manifest           = jsondecode(file(local.manifest_file_path))
  archives_dir       = local.manifest.arcgis.repository.local_archives
  patches_dir        = local.manifest.arcgis.repository.local_patches

  authorization_files_prefix = "software/authorization/${var.deployment_id}/${var.arcgis_version}"
  certificates_prefix        = "software/certificates/${var.deployment_id}"

  ingress_fqdn        = nonsensitive(data.azurerm_key_vault_secret.ingress_fqdn.value)
  fileserver_hostname = nonsensitive(data.azurerm_key_vault_secret.fileserver_private_dns.value)
  primary_hostname    = data.azurerm_virtual_machine.primary.private_ip_address
  standby_hostname    = length(data.azurerm_resources.standby.resources) > 0 ? data.azurerm_virtual_machine.standby[0].private_ip_address : ""

  software_dir            = "D:\\Software\\*"
  authorization_files_dir = "D:\\Software\\AuthorizationFiles"
  certificates_dir        = "D:\\Software\\Certificates"

  primary_backend_cert  = "${local.primary_hostname}.pfx"
  primary_keystore_file = "${local.certificates_dir}\\${local.primary_backend_cert}"
  standby_backend_cert  = length(data.azurerm_resources.standby.resources) > 0 ? "${local.standby_hostname}.pfx" : ""
  standby_keystore_file = length(data.azurerm_resources.standby.resources) > 0 ? "${local.certificates_dir}\\${local.standby_backend_cert}" : ""
  root_cert             = var.root_cert_file_path != null ? "${local.certificates_dir}\\${basename(var.root_cert_file_path)}" : ""

  storage_account_name          = local.namespace
  storage_account_blob_endpoint = "https://${data.azurerm_key_vault_secret.storage_account_name.value}.blob.core.windows.net"
  cosmos_db_account_name        = local.storage_account_name
  service_bus_namespace         = local.storage_account_name

  portal_content_directory = "${local.fileserver_unc_root}\\arcgisportal\\content"
  portal_content = jsondecode(var.content_store_type == "FILESYSTEM" ? jsonencode({
    content_store_type              = "fileStore"
    content_store_provider          = "FileSystem"
    content_store_connection_string = local.portal_content_directory
    }) : jsonencode({
    content_store_type     = "cloudStore"
    content_store_provider = "Azure"
    content_store_connection_string = {
      accountName             = local.storage_account_name
      accountEndpoint         = "blob.core.windows.net"
      credentialType          = "userAssignedIdentity"
      managedIdentityClientId = data.azurerm_key_vault_secret.vm_identity_client_id.value
    }
    object_store = "${local.storage_account_blob_endpoint}/portal-content"
  }))

  fileserver = {
    directories = concat([
      "${local.fileserver_local_root}\\arcgisserver",
      "${local.fileserver_local_root}\\arcgisbackup\\webgisdr"
    ], var.content_store_type == "FILESYSTEM" ? ["${local.fileserver_local_root}\\arcgisportal\\content"] : [])
    shares = [local.fileserver_local_root]
  }

  is_ha = length(data.azurerm_resources.standby.resources) > 0

  # See "Azure user-assigned identity example" in cloudConfigJson parameter description at
  # https://developers.arcgis.com/rest/enterprise-administration/server/createsite/
  cloud_config = var.config_store_type == "AZURE" ? jsonencode([{
    name      = "AZURE"
    namespace = local.namespace
    credential = {
      type = "USER-ASSIGNED-IDENTITY"
      secret = {
        managedIdentityClientId = data.azurerm_key_vault_secret.vm_identity_client_id.value
      }
    }
    cloudServices = [{
      name  = "Azure Blob Store"
      type  = "objectStore"
      usage = "DEFAULT"
      connection = {
        containerName      = "object-store"
        rootDir            = "arcgis"
        accountEndpointUrl = "https://${local.storage_account_name}.blob.core.windows.net"
      }
      category = "storage"
      },
      {
        name = "Azure Cosmos DB"
        type = "tableStore"
        connection = {
          subscriptionId         = data.azurerm_client_config.current.subscription_id
          resourceGroupName      = "${var.enterprise_id}-${var.deployment_id}-rg"
          accountEndpointUrl     = "https://${local.cosmos_db_account_name}.documents.azure.com"
          databaseId             = "config-store"
          cosmosDBConnectionMode = "Gateway"
        }
        category = "storage"
      },
      {
        name = "Azure Service Bus"
        type = "queueService"
        connection = {
          serviceBusEndpointUrl = "sb://${local.service_bus_namespace}.servicebus.windows.net"
        }
        category = "queue"
    }]
  }]) : null

  data_items = var.config_store_type == "AZURE" ? [] : [{
    path     = "/cloudStores/cloudObjectStore"
    type     = "objectStore"
    provider = "azure"
    info = {
      isManaged     = true
      systemManaged = false
      isManagedData = true
      purposes      = ["feature-tile", "scene"]
      connectionString = jsonencode({
        accountName              = local.storage_account_name
        credentialType           = "userAssignedIdentity"
        managedIdentityClientId  = data.azurerm_key_vault_secret.vm_identity_client_id.value
        defaultEndpointsProtocol = "https"
      })
      objectStore       = "object-store"
      encryptAttributes = ["info.connectionString"]
    }
  }]
}

module "enterprise_core_info" {
  source        = "../../modules/enterprise_core_info"
  enterprise_id = var.enterprise_id
}

module "az_copy_files" {
  count                         = var.is_upgrade ? 1 : 0
  source                        = "../../modules/az_copy_files"
  storage_account_blob_endpoint = module.enterprise_core_info.storage_account_blob_endpoint
  container_name                = "repository"
  index_file                    = local.manifest_file_path
}

# Install Chef Client and Chef Cookbooks for ArcGIS on all VMs of the deployment
module "bootstrap_deployment" {
  source        = "../../modules/bootstrap"
  enterprise_id = var.enterprise_id
  deployment_id = var.deployment_id
  machine_roles = ["primary", "standby", "fileserver"]
  os            = var.os
}

# Download base ArcGIS Enterprise setup archives to primary and standby VMs
module "arcgis_enterprise_files" {
  count                  = var.is_upgrade ? 1 : 0
  source                 = "../../modules/run_chef"
  json_attributes_secret = "${var.deployment_id}-files"
  enterprise_id          = var.enterprise_id
  deployment_id          = var.deployment_id
  machine_roles          = ["primary", "standby"]
  json_attributes = templatefile(
    local.manifest_file_path,
    {
      account_name   = module.enterprise_core_info.storage_account_name
      container_name = "repository"
      client_id      = data.azurerm_key_vault_secret.vm_identity_client_id.value
    }
  )
  execution_timeout = 1800
  depends_on = [
    module.bootstrap_deployment,
    module.az_copy_files
  ]
}

# Upgrade base ArcGIS Enterprise software on primary and standby VMs
module "arcgis_enterprise_upgrade" {
  count                  = var.is_upgrade ? 1 : 0
  source                 = "../../modules/run_chef"
  json_attributes_secret = "${var.deployment_id}-upgrade"
  enterprise_id          = var.enterprise_id
  deployment_id          = var.deployment_id
  machine_roles          = ["primary", "standby"]
  json_attributes = jsonencode({
    arcgis = {
      version                    = var.arcgis_version
      run_as_user                = var.run_as_user
      run_as_password            = var.run_as_password
      configure_windows_firewall = true
      configure_cloud_settings   = false
      repository = {
        archives = local.archives_dir
        setups   = "D:\\Software\\Setups"
      }
      server = {
        install_dir                 = "C:\\Program Files\\ArcGIS\\Server"
        install_system_requirements = true
      }
      data_store = {
        install_dir                 = "C:\\Program Files\\ArcGIS\\DataStore"
        setup_options               = "ADDLOCAL=relational"
        data_dir                    = "D:\\data\\arcgisdatastore"
        install_system_requirements = true
        preferredidentifier         = "hostname"
      }
      portal = {
        install_dir                 = "C:\\Program Files\\ArcGIS\\Portal"
        install_system_requirements = true
        data_dir                    = "D:\\data\\arcgisportal"
      }
    }
    run_list = [
      "recipe[arcgis-enterprise::system]",
      "recipe[arcgis-enterprise::install_portal]",
      "recipe[arcgis-enterprise::start_portal]",
      "recipe[arcgis-enterprise::webstyles]",
      "recipe[arcgis-enterprise::install_server]",
      "recipe[arcgis-enterprise::start_server]",
      "recipe[arcgis-enterprise::install_datastore]",
      "recipe[arcgis-enterprise::start_datastore]"
    ]
  })
  execution_timeout = 7200
  depends_on = [
    module.arcgis_enterprise_files
  ]
}

# Patch base ArcGIS Enterprise software on primary and standby VMs
module "arcgis_enterprise_patch" {
  count                  = var.is_upgrade ? 1 : 0
  source                 = "../../modules/run_chef"
  json_attributes_secret = "${var.deployment_id}-patch"
  enterprise_id          = var.enterprise_id
  deployment_id          = var.deployment_id
  machine_roles          = ["primary", "standby"]
  json_attributes = jsonencode({
    arcgis = {
      version                  = var.arcgis_version
      configure_cloud_settings = false
      repository = {
        patches = local.patches_dir
      }
      portal = {
        data_dir = "D:\\data\\arcgisportal"
        patches  = var.arcgis_portal_patches
      }
      server = {
        patches = var.arcgis_server_patches
      }
      data_store = {
        data_dir = "D:\\data\\arcgisdatastore"
        patches  = var.arcgis_data_store_patches
      }
    }
    run_list = [
      "recipe[arcgis-enterprise::install_patches]"
    ]
  })
  execution_timeout = 7200
  depends_on = [
    module.arcgis_enterprise_upgrade
  ]
}

# Configure fileserver for ArcGIS Server directories and WebGIS DR staging location.
# Create the required network shares and directories on the dedicated file-server VM.
module "arcgis_enterprise_fileserver" {
  source                 = "../../modules/run_chef"
  json_attributes_secret = "${var.deployment_id}-fileserver"
  enterprise_id          = var.enterprise_id
  deployment_id          = var.deployment_id
  machine_roles          = ["fileserver"]
  json_attributes = jsonencode({
    arcgis = {
      version                  = var.arcgis_version
      run_as_user              = var.run_as_user
      run_as_password          = var.run_as_password
      configure_cloud_settings = false
      fileserver               = local.fileserver
    }
    run_list = [
      "recipe[arcgis-enterprise::system]",
      "recipe[arcgis-enterprise::fileserver]"
    ]
  })
  depends_on = [
    module.bootstrap_deployment,
    module.arcgis_enterprise_patch
  ]
}


# Upload ArcGIS Server authorization file to the private repository blob container
resource "azurerm_storage_blob" "server_authorization_file" {
  name                 = "${local.authorization_files_prefix}/${basename(var.server_authorization_file_path)}"
  storage_container_id = "${module.enterprise_core_info.storage_account_id}/blobServices/default/containers/repository"
  source               = pathexpand(var.server_authorization_file_path)
  type                 = "Block"
  content_md5          = filemd5(pathexpand(var.server_authorization_file_path))
}

# Upload Portal for ArcGIS authorization file to the private repository blob container
resource "azurerm_storage_blob" "portal_authorization_file" {
  name                 = "${local.authorization_files_prefix}/${basename(var.portal_authorization_file_path)}"
  storage_container_id = "${module.enterprise_core_info.storage_account_id}/blobServices/default/containers/repository"
  source               = pathexpand(var.portal_authorization_file_path)
  type                 = "Block"
  content_md5          = filemd5(pathexpand(var.portal_authorization_file_path))
}

# If specified, upload root certificate file to the private repository blob container
resource "azurerm_storage_blob" "root_cert_file" {
  count                = var.root_cert_file_path != null ? 1 : 0
  name                 = "${local.certificates_prefix}/${basename(var.root_cert_file_path)}"
  storage_container_id = "${module.enterprise_core_info.storage_account_id}/blobServices/default/containers/repository"
  source               = pathexpand(var.root_cert_file_path)
  type                 = "Block"
  content_md5          = filemd5(pathexpand(var.root_cert_file_path))
}

# Download ArcGIS Server authorization file to primary and standby VMs
module "authorization_files" {
  source                 = "../../modules/run_chef"
  json_attributes_secret = "${var.deployment_id}-authorization-files"
  enterprise_id          = var.enterprise_id
  deployment_id          = var.deployment_id
  machine_roles          = ["primary", "standby"]
  json_attributes = jsonencode({
    arcgis = {
      version                  = var.arcgis_version
      configure_cloud_settings = false
      repository = {
        local_archives = local.authorization_files_dir
        server = {
          account_name   = module.enterprise_core_info.storage_account_name
          container_name = "repository"
          auth_mode      = "login"
          client_id      = data.azurerm_key_vault_secret.vm_identity_client_id.value
        }
        files = {
          "${basename(var.server_authorization_file_path)}" = {
            subfolder = local.authorization_files_prefix
          }
          "${basename(var.portal_authorization_file_path)}" = {
            subfolder = local.authorization_files_prefix
          }
        }
      }
    }
    run_list = [
      "recipe[arcgis-repository::azure_files]"
    ]
  })
  depends_on = [
    module.arcgis_enterprise_fileserver,
    azurerm_storage_blob.server_authorization_file,
    azurerm_storage_blob.portal_authorization_file
  ]
}

# Download keystore file to primary VM
module "primary_keystore" {
  source                 = "../../modules/run_chef"
  json_attributes_secret = "${var.deployment_id}-primary-keystore-file"
  enterprise_id          = var.enterprise_id
  deployment_id          = var.deployment_id
  machine_roles          = ["primary"]
  json_attributes = jsonencode({
    arcgis = {
      version                  = var.arcgis_version
      configure_cloud_settings = false
      repository = {
        local_archives = local.certificates_dir
        server = {
          account_name   = module.enterprise_core_info.storage_account_name
          container_name = "repository"
          auth_mode      = "login"
          client_id      = data.azurerm_key_vault_secret.vm_identity_client_id.value
        }
        files = {
          "${local.primary_hostname}.pfx" = {
            subfolder = local.certificates_prefix
          }
        }
      }
    }
    run_list = [
      "recipe[arcgis-repository::azure_files]"
    ]
  })
  depends_on = [
    module.authorization_files
  ]
}

# Download keystore file to standby VM
module "standby_keystore" {
  count                  = local.is_ha ? 1 : 0
  source                 = "../../modules/run_chef"
  json_attributes_secret = "${var.deployment_id}-standby-keystore-file"
  enterprise_id          = var.enterprise_id
  deployment_id          = var.deployment_id
  machine_roles          = ["standby"]
  json_attributes = jsonencode({
    arcgis = {
      version                  = var.arcgis_version
      configure_cloud_settings = false
      repository = {
        local_archives = local.certificates_dir
        server = {
          account_name   = module.enterprise_core_info.storage_account_name
          container_name = "repository"
          auth_mode      = "login"
          client_id      = data.azurerm_key_vault_secret.vm_identity_client_id.value
        }
        files = {
          "${local.standby_hostname}.pfx" = {
            subfolder = local.certificates_prefix
          }
        }
      }
    }
    run_list = [
      "recipe[arcgis-repository::azure_files]"
    ]
  })
  depends_on = [
    module.authorization_files
  ]
}

# Download root certificate file to primary and standby VMs
module "root_cert" {
  count                  = var.root_cert_file_path != null ? 1 : 0
  source                 = "../../modules/run_chef"
  json_attributes_secret = "${var.deployment_id}-root-cert"
  enterprise_id          = var.enterprise_id
  deployment_id          = var.deployment_id
  machine_roles          = ["primary", "standby"]
  json_attributes = jsonencode({
    arcgis = {
      version                  = var.arcgis_version
      configure_cloud_settings = false
      repository = {
        local_archives = local.certificates_dir
        server = {
          account_name   = module.enterprise_core_info.storage_account_name
          container_name = "repository"
          auth_mode      = "login"
          client_id      = data.azurerm_key_vault_secret.vm_identity_client_id.value
        }
        files = {
          "${basename(var.root_cert_file_path)}" = {
            subfolder = local.certificates_prefix
          }
        }
      }
    }
    run_list = [
      "recipe[arcgis-repository::azure_files]"
    ]
  })
  depends_on = [
    module.authorization_files,
    azurerm_storage_blob.root_cert_file
  ]
}

# Configure base ArcGIS Enterprise on primary VM
module "arcgis_enterprise_primary" {
  source                 = "../../modules/run_chef"
  json_attributes_secret = "${var.deployment_id}-primary"
  enterprise_id          = var.enterprise_id
  deployment_id          = var.deployment_id
  machine_roles          = ["primary"]
  json_attributes = jsonencode({
    arcgis = {
      version                    = var.arcgis_version
      run_as_user                = var.run_as_user
      run_as_password            = var.run_as_password
      configure_windows_firewall = true
      configure_cloud_settings   = false
      repository = {
        archives = local.archives_dir
        setups   = "D:\\Software\\Setups"
      }
      server = {
        url                         = "https://${local.primary_hostname}:6443/arcgis"
        install_dir                 = "C:\\Program Files\\ArcGIS\\Server"
        install_system_requirements = true
        private_url                 = "https://${local.ingress_fqdn}/${local.server_web_context}"
        web_context_url             = "https://${local.ingress_fqdn}/${local.server_web_context}"
        hostname                    = local.primary_hostname
        admin_username              = var.admin_username
        admin_password              = var.admin_password
        authorization_file          = "${local.authorization_files_dir}\\${basename(var.server_authorization_file_path)}"
        authorization_options       = var.server_authorization_options
        keystore_file               = local.primary_keystore_file
        keystore_password           = data.azurerm_key_vault_secret.backend_pfx_password.value
        cert_alias                  = "servercert"
        root_cert                   = local.root_cert
        root_cert_alias             = "rootcert"
        directories_root            = local.server_directories_root
        log_dir                     = "D:\\data\\arcgisserver\\logs"
        log_level                   = var.log_level
        config_store_type           = var.config_store_type
        # If cloud_config is set, config_store_connection_string is ignored
        config_store_connection_string = "${local.server_directories_root}\\config-store"
        cloud_config                   = local.cloud_config
        services_dir_enabled           = true
        callback_functions_enabled     = true
        system_properties = {
          WebContextURL = "https://${local.ingress_fqdn}/${local.server_web_context}"
        }
        # Configure the managed object store in blob container
        data_items = local.data_items
      }
      data_store = {
        install_dir                 = "C:\\Program Files\\ArcGIS\\DataStore"
        setup_options               = "ADDLOCAL=relational"
        install_system_requirements = true
        data_dir                    = "D:\\data\\arcgisdatastore"
        preferredidentifier         = "ip"
        # hostidentifier              = local.primary_hostname
        types = "relational"
        relational = {
          enablessl               = true
          disk_threshold_readonly = 5120
          max_connections         = 150
          # Point-in-time recovery (PITR) must be enabled in relational ArcGIS Data Store for WebGISDR tool to work in "incremental" backup-restore mode.
          pitr        = "enable"
          backup_type = "s3" # Use "s3" to configure backup in Azure blob container
          # Configure the data store backup location in blob container
          backup_location = "type=azure;location=${local.datastore_backup_prefix};name=re_default;username=${module.enterprise_core_info.storage_account_name};password=${module.enterprise_core_info.storage_account_key}"
        }
      }
      portal = merge({
        url                         = "https://${local.primary_hostname}:7443/arcgis"
        preferredidentifier         = "ip"
        hostname                    = local.primary_hostname
        hostidentifier              = local.primary_hostname
        install_dir                 = "C:\\Program Files\\ArcGIS\\Portal"
        install_system_requirements = true
        private_url                 = "https://${local.ingress_fqdn}/${local.portal_web_context}"
        admin_username              = var.admin_username
        admin_password              = var.admin_password
        admin_email                 = var.admin_email
        admin_full_name             = var.admin_full_name
        admin_description           = var.admin_description
        security_question_index     = var.security_question_index
        security_question_answer    = var.security_question_answer
        data_dir                    = "D:\\data\\arcgisportal"
        log_dir                     = "D:\\data\\arcgisportal\\logs"
        log_level                   = var.log_level
        authorization_file          = "${local.authorization_files_dir}\\${basename(var.portal_authorization_file_path)}"
        user_license_type_id        = var.portal_user_license_type_id
        keystore_file               = local.primary_keystore_file
        keystore_password           = data.azurerm_key_vault_secret.backend_pfx_password.value
        cert_alias                  = "portalcert"
        root_cert                   = local.root_cert
        root_cert_alias             = "rootcert"
        system_properties = {
          privatePortalURL = "https://${local.ingress_fqdn}/${local.portal_web_context}"
          WebContextURL    = "https://${local.ingress_fqdn}/${local.portal_web_context}"
        }
      }, local.portal_content)
    }
    run_list = [
      "recipe[arcgis-enterprise::system]",
      "recipe[arcgis-enterprise::install_portal]",
      "recipe[arcgis-enterprise::webstyles]",
      "recipe[arcgis-enterprise::portal]",
      "recipe[arcgis-enterprise::server]",
      "recipe[arcgis-enterprise::datastore]",
      "recipe[arcgis-enterprise::server_data_items]",
      "recipe[arcgis-enterprise::federation]"
    ]
  })
  execution_timeout = 14400
  depends_on = [
    module.arcgis_enterprise_fileserver,
    module.authorization_files,
    module.primary_keystore,
    module.root_cert
  ]
}

# Configure base ArcGIS Enterprise on standby VM
module "arcgis_enterprise_standby" {
  count                  = local.is_ha ? 1 : 0
  source                 = "../../modules/run_chef"
  json_attributes_secret = "${var.deployment_id}-standby"
  enterprise_id          = var.enterprise_id
  deployment_id          = var.deployment_id
  machine_roles          = ["standby"]
  json_attributes = jsonencode({
    arcgis = {
      version                    = var.arcgis_version
      run_as_user                = var.run_as_user
      run_as_password            = var.run_as_password
      configure_windows_firewall = true
      configure_cloud_settings   = false
      repository = {
        archives = local.archives_dir
        setups   = "D:\\Software\\Setups"
      }
      server = {
        url                         = "https://${local.standby_hostname}:6443/arcgis"
        hostname                    = local.standby_hostname
        install_dir                 = "C:\\Program Files\\ArcGIS\\Server"
        install_system_requirements = true
        primary_server_url          = "https://${local.primary_hostname}:6443/arcgis"
        admin_username              = var.admin_username
        admin_password              = var.admin_password
        authorization_file          = "${local.authorization_files_dir}\\${basename(var.server_authorization_file_path)}"
        authorization_options       = var.server_authorization_options
        keystore_file               = local.standby_keystore_file
        keystore_password           = data.azurerm_key_vault_secret.backend_pfx_password.value
        cert_alias                  = "servercert"
        root_cert                   = local.root_cert
        root_cert_alias             = "rootcert"
        log_dir                     = "D:\\data\\arcgisserver\\logs"
      }
      data_store = {
        install_dir                 = "C:\\Program Files\\ArcGIS\\DataStore"
        setup_options               = "ADDLOCAL=relational"
        install_system_requirements = true
        data_dir                    = "D:\\data\\arcgisdatastore"
        preferredidentifier         = "ip"
        # hostidentifier              = local.standby_hostname
        types = "relational"
      }
      portal = {
        url                         = "https://${local.standby_hostname}:7443/arcgis"
        preferredidentifier         = "ip"
        hostname                    = local.standby_hostname
        hostidentifier              = local.standby_hostname
        install_dir                 = "C:\\Program Files\\ArcGIS\\Portal"
        install_system_requirements = true
        primary_machine_url         = "https://${local.primary_hostname}:7443"
        admin_username              = var.admin_username
        admin_password              = var.admin_password
        keystore_file               = local.standby_keystore_file
        keystore_password           = data.azurerm_key_vault_secret.backend_pfx_password.value
        cert_alias                  = "portalcert"
        root_cert                   = local.root_cert
        root_cert_alias             = "rootcert"
        data_dir                    = "D:\\data\\arcgisportal"
        log_dir                     = "D:\\data\\arcgisportal\\logs"
      }
    }
    run_list = [
      "recipe[arcgis-enterprise::system]",
      "recipe[arcgis-enterprise::install_portal]",
      "recipe[arcgis-enterprise::webstyles]",
      "recipe[arcgis-enterprise::portal_standby]",
      "recipe[arcgis-enterprise::server_node]",
      "recipe[arcgis-enterprise::datastore_standby]"
    ]
  })
  execution_timeout = 14400
  depends_on = [
    module.arcgis_enterprise_primary
  ]
}

# Delete the downloaded setup archives, the extracted setups, and other 
# temporary files from primary and standby VMs.
module "clean_up" {
  source                = "../../modules/clean_up"
  enterprise_id         = var.enterprise_id
  deployment_id         = var.deployment_id
  machine_roles         = ["primary", "standby"]
  directories           = [local.software_dir]
  uninstall_chef_client = false
  depends_on = [
    module.arcgis_enterprise_primary,
    module.arcgis_enterprise_standby
  ]
}
