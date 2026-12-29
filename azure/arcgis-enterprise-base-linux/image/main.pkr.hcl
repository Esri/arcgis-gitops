# Copyright 2026 Esri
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

packer {
  required_version = ">= 1.16.3"

  required_plugins {
    azure = {
      source  = "github.com/hashicorp/azure"
      version = "~> 2.6.5"
    }
  }
}

data "azure-keyvaultsecret" "enterprise_ig" {
  vault_name         = var.vault_name
  secret_name        = "image-gallery-name"
  use_azure_cli_auth = true
}

data "azure-keyvaultsecret" "vm_image" {
  vault_name         = var.vault_name
  secret_name        = "vm-image-${var.os}"
  use_azure_cli_auth = true
}

data "azure-keyvaultsecret" "vm_identity_id" {
  vault_name         = var.vault_name
  secret_name        = "vm-identity-id"
  use_azure_cli_auth = true
}

data "azure-keyvaultsecret" "vm_identity_client_id" {
  vault_name         = var.vault_name
  secret_name        = "vm-identity-client-id"
  use_azure_cli_auth = true
}

data "azure-keyvaultsecret" "chef_client_url" {
  vault_name         = var.vault_name
  secret_name        = "chef-client-url-${var.os}"
  use_azure_cli_auth = true
}

data "azure-keyvaultsecret" "cookbooks_url" {
  vault_name         = var.vault_name
  secret_name        = "cookbooks-url"
  use_azure_cli_auth = true
}

data "azure-keyvaultsecret" "storage_account_name" {
  vault_name         = var.vault_name
  secret_name        = "storage-account-name"
  use_azure_cli_auth = true
}

locals {
  manifest_file_path = "${path.root}/../manifests/arcgis-enterprise-azure-files-${var.arcgis_version}.json"
  manifest           = jsondecode(file(local.manifest_file_path))
  archives_dir       = local.manifest.arcgis.repository.local_archives
  patches_dir        = local.manifest.arcgis.repository.local_patches

  software_dir = "/opt/software/setups/*"

  storage_account_blob_endpoint = "https://${data.azure-keyvaultsecret.storage_account_name.value}.blob.core.windows.net"

  src_image_tokens    = split("/", data.azure-keyvaultsecret.vm_image.value)
  src_image_publisher = local.src_image_tokens[8]
  src_image_offer     = local.src_image_tokens[12]
  src_image_sku       = local.src_image_tokens[14]
  src_image_version   = local.src_image_tokens[16]

  machine_role = "packer-main"
}

source "azure-arm" "main" {
  communicator = "ssh"
  ssh_username = "packer"
  ssh_timeout  = "5m"

  location             = var.azure_region
  vm_size              = var.vm_size
  os_disk_size_gb      = var.os_disk_size
  disk_additional_size = [var.data_disk_size]
  disk_additional_luns = [0]
  os_type              = "Linux"

  managed_image_storage_account_type = "Premium_LRS"

  accelerated_networking     = true
  async_resourcegroup_delete = true

  security_type       = "TrustedLaunch"
  encryption_at_host  = true
  secure_boot_enabled = true
  vtpm_enabled        = true

  # Source Image
  image_offer     = local.src_image_offer
  image_publisher = local.src_image_publisher
  image_sku       = local.src_image_sku
  image_version   = local.src_image_version

  # Destination: Azure Compute Gallery
  shared_image_gallery_destination {
    resource_group = "${var.enterprise_id}-infrastructure-core"
    gallery_name   = data.azure-keyvaultsecret.enterprise_ig.value
    image_name     = "${var.deployment_id}-${var.arcgis_version}-${var.os}"
    image_version  = formatdate("YYYY.MMDD.HHMM", timestamp())

    storage_account_type = "Standard_LRS"
  }

  user_assigned_managed_identities = [
    data.azure-keyvaultsecret.vm_identity_id.value
  ]
  use_azure_cli_auth = true

  skip_create_image = var.skip_create_image

  azure_tags = {
    "ArcGISEnterpriseID" = var.enterprise_id
    "ArcGISDeploymentID" = var.deployment_id
    "ArcGISRole"         = local.machine_role
  }
}

build {
  name = var.deployment_id

  sources = [
    "source.azure-arm.main"
  ]

  # Mount /opt before CLI tools and Chef write their installation files.
  provisioner "shell" {
    script           = "scripts/initialize_data_disk.sh"
    environment_vars = ["ARCGIS_DATA_DEVICE=/dev/disk/azure/scsi1/lun0"]
    execute_command  = "chmod +x {{ .Path }}; {{ .Vars }} sudo -E bash '{{ .Path }}'"
  }

  # Run an OS-specific script on the VM to install Azure CLI and NFS tools.
  provisioner "shell-local" {
    env = {
      JSON_PARAMETERS = base64encode(jsonencode({
        AZURE_CLI_VERSION = var.azure_cli_version
      }))
    }
    command = "python -m az_run_shell_script -s ${var.enterprise_id} -d ${var.deployment_id} -m ${local.machine_role} -v ${var.vault_name} -e 3600 -f scripts/${var.os}.sh"
  }

  # Bootstrap the VM
  provisioner "shell-local" {
    command          = "python -m az_bootstrap -s ${var.enterprise_id} -d ${var.deployment_id} -m ${local.machine_role} -c ${data.azure-keyvaultsecret.chef_client_url.value} -k ${data.azure-keyvaultsecret.cookbooks_url.value} -v ${var.vault_name}"
    valid_exit_codes = [0, 1]
  }

  # Copy files to private blob repository
  provisioner "shell-local" {
    command = "python -m az_copy_files -f ${local.manifest_file_path} -a ${local.storage_account_blob_endpoint} -c repository"
  }

  # Download setups from the private repository
  provisioner "shell-local" {
    env = {
      JSON_ATTRIBUTES = base64encode(templatefile(
        local.manifest_file_path,
        {
          account_name   = data.azure-keyvaultsecret.storage_account_name.value
          container_name = "repository"
          client_id      = data.azure-keyvaultsecret.vm_identity_client_id.value
        }
      ))
    }
    command = "python -m az_run_chef -s ${var.enterprise_id} -d ${var.deployment_id} -m ${local.machine_role} -j ${var.deployment_id}-files -v ${var.vault_name} -e 1200"
  }

  # Install ArcGIS Enterprise components
  provisioner "shell-local" {
    env = {
      JSON_ATTRIBUTES = base64encode(jsonencode({
        arcgis = {
          version     = var.arcgis_version
          run_as_user = var.run_as_user
          repository = {
            archives = local.archives_dir
            setups   = "/opt/software/setups"
          }
          server = {
            install_dir                 = "/opt"
            install_system_requirements = true
            configure_autostart         = true
          }
          data_store = {
            install_dir                 = "/opt"
            setup_options               = "-f Relational"
            configure_autostart         = true
            preferredidentifier         = "ip"
            install_system_requirements = true
          }
          portal = {
            install_dir                 = "/opt"
            configure_autostart         = true
            install_system_requirements = true
            preferredidentifier         = "ip"
          }
        }
        run_list = [
          "recipe[arcgis-enterprise::system]",
          "recipe[arcgis-enterprise::install_portal]",
          "recipe[arcgis-enterprise::webstyles]",
          "recipe[arcgis-enterprise::install_server]",
          "recipe[arcgis-enterprise::install_datastore]"
        ]
      }))
    }
    command = "python -m az_run_chef -s ${var.enterprise_id} -d ${var.deployment_id} -m ${local.machine_role} -j ${var.deployment_id}-install -v ${var.vault_name} -e 3600"
  }

  # Install patches
  provisioner "shell-local" {
    env = {
      JSON_ATTRIBUTES = base64encode(jsonencode({
        arcgis = {
          version     = var.arcgis_version
          run_as_user = var.run_as_user
          repository = {
            patches = local.patches_dir
          }
          portal = {
            install_dir = "/opt"
            patches     = var.arcgis_portal_patches
          }
          server = {
            install_dir = "/opt"
            patches     = var.arcgis_server_patches
          }
          data_store = {
            install_dir = "/opt"
            patches     = var.arcgis_data_store_patches
          }
        }
        run_list = [
          "recipe[arcgis-enterprise::install_patches]"
        ]
      }))
    }
    command = "python -m az_run_chef -s ${var.enterprise_id} -d ${var.deployment_id} -m ${local.machine_role} -j ${var.deployment_id}-patches -v ${var.vault_name} -e 3600"
  }

  provisioner "shell" {
    script           = "scripts/initialize_data_disk.sh"
    environment_vars = ["ARCGIS_VERIFY_PORTAL=1"]
    execute_command  = "chmod +x {{ .Path }}; {{ .Vars }} sudo -E bash '{{ .Path }}'"
  }

  # Clean up
  provisioner "shell-local" {
    command = "python -m az_clean_up -s ${var.enterprise_id} -d ${var.deployment_id} -m ${local.machine_role} -f ${local.software_dir} -v ${var.vault_name}"
  }

  # Save the build artifacts metadata in packer-manifest.json file.
  post-processor "manifest" {
    output     = "main-packer-manifest.json"
    strip_path = true
  }

  # Retrieve the image ID and save it in key vault secrets for primary and standby VMs.
  post-processor "shell-local" {
    command = "python -m publish_artifact -v ${var.vault_name} -s ${var.deployment_id}-vm-image-primary -f main-packer-manifest.json -r ${build.PackerRunUUID}"
  }

  post-processor "shell-local" {
    command = "python -m publish_artifact -v ${var.vault_name} -s ${var.deployment_id}-vm-image-standby -f main-packer-manifest.json -r ${build.PackerRunUUID}"
  }

  # Save the operating system type in key vault secret.
  post-processor "shell-local" {
    command = "az keyvault secret set --vault-name '${var.vault_name}' --name '${var.deployment_id}-os' --value '${var.os}'"
  }

  post-processor "shell-local" {
    command = "az keyvault secret set --vault-name '${var.vault_name}' --name '${var.deployment_id}-portal-web-context' --value '${var.portal_web_context}'"
  }

  post-processor "shell-local" {
    command = "az keyvault secret set --vault-name '${var.vault_name}' --name '${var.deployment_id}-server-web-context' --value '${var.server_web_context}'"
  }
}
