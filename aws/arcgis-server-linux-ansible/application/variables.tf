# Copyright 2024-2026 Esri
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

variable "admin_email" {
  description = "ArcGIS Server administrator e-mail address"
  type        = string
}

variable "admin_password" {
  description = "Primary ArcGIS Server administrator user password"
  type        = string
  sensitive   = true

  validation {
    condition     = can(regex("^[a-zA-Z0-9.]{8,128}$", var.admin_password))
    error_message = "The admin_password value must be between 8 and 128 characters long and can consist only of uppercase and lowercase ASCII letters, numbers, and dots (.)."
  }
}

variable "admin_username" {
  description = "Primary ArcGIS Server administrator user name"
  type        = string
  default     = "siteadmin"

  validation {
    condition     = can(regex("^[a-zA-Z0-9.]{6,128}$", var.admin_username))
    error_message = "The admin_username value must be between 6 and 128 characters long and can consist only of uppercase and lowercase ASCII letters, numbers, and dots (.)."
  }
}

variable "arcgis_server_patches" {
  description = "File names of ArcGIS Server patches to install."
  type        = list(string)
  default     = []
}

variable "arcgis_version" {
  description = "ArcGIS Server version"
  type        = string
  default     = "12.2"

  validation {
    condition     = contains(["11.4", "11.5", "12.0", "12.1", "12.2"], var.arcgis_version)
    error_message = "Valid values for arcgis_version variable are 11.4, 11.5, 12.0, 12.1, and 12.2."
  }
}

variable "aws_region" {
  description = "AWS region ID"
  type        = string
}

variable "config_store_type" {
  description = "ArcGIS Server configuration store type"
  type        = string
  default     = "FILESYSTEM"

  validation {
    condition     = contains(["FILESYSTEM", "AMAZON"], var.config_store_type)
    error_message = "Valid values for the config_store_type variable are FILESYSTEM and AMAZON"
  }

  validation {
    condition     = var.config_store_type == "AMAZON" ? contains(["12.0", "12.1", "12.2"], var.arcgis_version) : true
    error_message = "config_store_type \"AMAZON\" is supported with ArcGIS Server versions 12.0 and later."
  }
}

variable "deployment_id" {
  description = "Deployment ID"
  type        = string
  default     = "server-linux-ansible"

  validation {
    condition     = can(regex("^[a-z0-9-]{3,25}$", var.deployment_id))
    error_message = "The deployment_id value must be between 3 and 25 characters long and can consist only of lowercase letters, numbers, and hyphens (-)."
  }
}

variable "enterprise_id" {
  description = "ArcGIS Enterprise ID"
  type        = string
  default     = "arcgis"

  validation {
    condition     = can(regex("^[a-z0-9-]{3,6}$", var.enterprise_id))
    error_message = "The enterprise_id value must be between 3 and 6 characters long and can consist only of lowercase letters, numbers, and hyphens (-)."
  }
}

variable "is_upgrade" {
  description = "Flag to indicate if this is an upgrade deployment"
  type        = bool
  default     = false
}

variable "log_level" {
  description = "ArcGIS Enterprise applications log level"
  type        = string
  default     = "WARNING"
  validation {
    # Log levels supported by both ArcGIS Server and Portal for ArcGIS
    condition     = contains(["SEVERE", "WARNING", "INFO", "FINE", "VERBOSE", "DEBUG"], var.log_level)
    error_message = "Valid values for the log_level variable are SEVERE, WARNING, INFO, FINE, VERBOSE, and DEBUG"
  }
}

variable "portal_org_id" {
  description = "ArcGIS Enterprise organization ID"
  type        = string
  default     = null
}

variable "portal_password" {
  description = "Portal for ArcGIS user password"
  type        = string
  sensitive   = true
  default     = null
}

variable "portal_username" {
  description = "Portal for ArcGIS user name"
  type        = string
  default     = null
}

variable "root_certificate_path" {
  description = "Local path of root certificate file in PEM format"
  type        = string
  default     = null

  validation {
    condition     = var.root_certificate_path == null || try(fileexists(var.root_certificate_path), false)
    error_message = "The root_certificate_path value must be a valid file path."
  }
}

variable "run_as_user" {
  description = "User name for the account used to run ArcGIS Server."
  type        = string
  default     = "arcgis"
}

variable "server_authorization_file_path" {
  description = "Local path of ArcGIS Server authorization file"
  type        = string

  validation {
    condition     = fileexists(var.server_authorization_file_path)
    error_message = "The server_authorization_file_path value must be a valid file path."
  }
}

variable "server_authorization_options" {
  description = "Additional ArcGIS Server software authorization command line options"
  type        = string
  sensitive   = true
  default     = ""
}

variable "server_certificate_password" {
  description = "Password for TLS certificate in PKCS12 format installed on backend servers"
  type        = string
  sensitive   = true
  default     = ""
}

variable "server_certificate_path" {
  description = "Local path of TLS certificate in PKCS12 format installed on backend servers"
  type        = string
  default     = null

  validation {
    condition     = var.server_certificate_path == null || try(fileexists(var.server_certificate_path), false)
    error_message = "The server_certificate_path value must be a valid file path."
  }
}

variable "server_functions" {
  description = "Functions of the federated server"
  type        = list(string)
  default     = []

  validation {
    condition = alltrue([
      for f in var.server_functions : contains(["RasterAnalytics", "ImageHosting", "KnowledgeServer"], f)
    ])
    error_message = "Valid values for server_functions list elements are RasterAnalytics, ImageHosting, and KnowledgeServer"
  }
}

variable "server_role" {
  description = "ArcGIS Server role"
  type        = string
  default     = ""

  validation {
    condition     = contains(["", "FEDERATED_SERVER", "FEDERATED_SERVER_WITH_RESTRICTED_PUBLISHING", "HOSTING_SERVER"], var.server_role)
    error_message = "Valid values for the server_role variable are FEDERATED_SERVER, FEDERATED_SERVER_WITH_RESTRICTED_PUBLISHING, and HOSTING_SERVER"
  }
}

variable "services_dir_enabled" {
  description = "Enable REST handler services directory"
  type        = bool
  default     = true
}

variable "system_properties" {
  description = "ArcGIS Server system properties"
  type        = map(any)
  default     = {}
}

variable "use_webadaptor" {
  description = "If true, ArcGIS Web Adaptor will be registered with ArcGIS Server."
  type        = bool
  default     = false
}
