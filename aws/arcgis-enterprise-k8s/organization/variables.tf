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
  description = "ArcGIS Enterprise on Kubernetes organization administrator account email"
  type        = string
}

variable "admin_first_name" {
  description = "ArcGIS Enterprise on Kubernetes organization administrator account first name"
  type        = string
}

variable "admin_last_name" {
  description = "ArcGIS Enterprise on Kubernetes organization administrator account last name"
  type        = string
}

variable "admin_password" {
  description = "ArcGIS Enterprise on Kubernetes organization administrator account password"
  type        = string
  sensitive   = true

  validation {
    condition     = length(var.admin_password) >= 8
    error_message = "The admin_password value must be at least eight characters in length."
  }

  validation {
    condition     = can(regex("[A-Za-z]", var.admin_password))
    error_message = "The admin_password value must contain at least one alphabet letter (uppercase or lowercase)."
  }

  validation {
    condition     = can(regex("\\d", var.admin_password))
    error_message = "The admin_password value must contain at least one digit."
  }

  validation {
    condition     = can(regex("[^A-Za-z0-9]", var.admin_password))
    error_message = "The admin_password value must contain at least one special character."
  }
}

variable "admin_username" {
  description = "ArcGIS Enterprise on Kubernetes organization administrator account username"
  type        = string
  default     = "siteadmin"

  validation {
    condition     = can(regex("^[-a-zA-Z0-9@_.]{6,}$", var.admin_username))
    error_message = "The admin_username value must be at least six characters in length. The only special characters allowed are the at sign (@), dash (-), dot (.), and underscore (_)."
  }
}

variable "arcgis_enterprise_context" {
  description = "Context path to be used in the URL for ArcGIS Enterprise on Kubernetes"
  type        = string
  default     = "arcgis"

  validation {
    condition     = can(regex("^[a-z0-9]{1,}$", var.arcgis_enterprise_context))
    error_message = "The arcgis_enterprise_context value must be an alphanumeric string."
  }
}

variable "arcgis_version" {
  description = "ArcGIS Enterprise version"
  type        = string
  default     = "12.2"

  validation {
    condition     = contains(["11.4", "11.5", "12.0", "12.1", "12.2"], var.arcgis_version)
    error_message = "Valid values for arcgis_version variable are 11.4, 11.5, 12.0, 12.1, and 12.2."
  }
}

variable "authorization_file_path" {
  description = "ArcGIS Enterprise on Kubernetes authorization file path"
  type        = string

  validation {
    condition     = fileexists(var.authorization_file_path)
    error_message = "The authorization_file_path value must be a valid file path."
  }  
}

variable "aws_region" {
  description = "AWS region ID"
  type        = string
}

variable "backup_job_timeout" {
  description = "Backup job timeout in seconds"
  type        = number
  default     = 7200
}

variable "cloud_config_json_file_path" {
  description = "ArcGIS Enterprise on Kubernetes cloud configuration JSON file path"
  type        = string
  default     = null
}

variable "common_verbose" {
  description = "Enable verbose install logging"
  type        = bool
  default     = false
}

variable "configure_enterprise_org" {
  description = "Configure ArcGIS Enterprise on Kubernetes organization"
  type        = bool
  default     = true
}

variable "configure_wait_time_min" {
  description = "Organization admin URL validation timeout in minutes"
  type        = number
  default     = 15
}

variable "deployment_id" {
  description = "ArcGIS Enterprise deployment ID"
  type        = string
  default     = "enterprise-k8s"

  validation {
    condition     = can(regex("^[a-z0-9-]{3,25}$", var.deployment_id))
    error_message = "The deployment_id value must be between 3 and 25 characters long and can consist only of lowercase letters, numbers, and hyphens (-)."
  }
}

variable "enterprise_admin_cli_version" {
  description = "ArcGIS Enterprise Admin CLI image tag"
  type        = string
  default     = "0.5.0"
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

variable "image_repository_prefix" {
  description = "Prefix of images in ECR repositories"
  type        = string
  default     = "docker-hub/esridocker"
}

variable "k8s_cluster_domain" {
  description = "Kubernetes cluster domain"
  type        = string
  default     = "cluster.local"
}

variable "license_type_id" {
  description = "User type ID for the primary administrator account"
  type        = string
  default     = "creatorUT"
}

variable "log_retention_max_days" {
  description = "Number of days logs will be retained by the organization"
  type        = number
  default     = 60
  validation {
    condition     = var.log_retention_max_days > 0 && var.log_retention_max_days < 1000
    error_message = "The log_retention_max_days value must be a number between 1 and 999."
  }
}

variable "log_setting" {
  description = "ArcGIS Enterprise on Kubernetes log level"
  type        = string
  default     = "INFO"

  validation {
    condition     = can(regex("^(SEVERE|WARNING|INFO|FINE|VERBOSE|DEBUG)$", var.log_setting))
    error_message = "The log_setting value must be either SEVERE, WARNING, INFO, FINE, VERBOSE, DEBUG."
  }
}

variable "mandatory_update_target_id" {
  description = "Patch ID of required update"
  type        = string
  default     = ""
}

variable "security_question_answer" {
  description = "ArcGIS Enterprise on Kubernetes organization administrator account security question answer"
  type        = string
  sensitive   = true
}

variable "security_question_index" {
  description = "ArcGIS Enterprise on Kubernetes organization administrator account security question index"
  type        = number
  default     = 1

  validation {
    condition     = var.security_question_index > 0 && var.security_question_index < 15
    error_message = "The security_question_index value must be an number between 1 and 14."
  }
}

variable "staging_volume_class" {
  description = "Staging volume storage class"
  type        = string
  default     = "gp3"
}

variable "staging_volume_size" {
  description = "Staging volume size"
  type        = string
  default     = "64Gi"
}

variable "storage" {
  description = "Storage properties for the data stores"
  type = map(object({
    type   = string
    size   = string
    class  = string
    label1 = string
    label2 = string
  }))
  default = {
    relational = {
      type   = "DYNAMIC"
      size   = "16Gi"
      class  = "gp3"
      label1 = ""
      label2 = ""
    }
    object = {
      type   = "DYNAMIC"
      size   = "32Gi"
      class  = "gp3"
      label1 = ""
      label2 = ""
    }
    memory = {
      type   = "DYNAMIC"
      size   = "16Gi"
      class  = "gp3"
      label1 = ""
      label2 = ""
    }
    queue = {
      type   = "DYNAMIC"
      size   = "16Gi"
      class  = "gp3"
      label1 = ""
      label2 = ""
    }
    indexer = {
      type   = "DYNAMIC"
      size   = "16Gi"
      class  = "gp3"
      label1 = ""
      label2 = ""
    }
    sharing = {
      type   = "DYNAMIC"
      size   = "16Gi"
      class  = "gp3"
      label1 = ""
      label2 = ""
    }
    prometheus = {
      type   = "DYNAMIC"
      size   = "30Gi"
      class  = "gp3"
      label1 = ""
      label2 = ""
    }
  }
}

variable "system_arch_profile" {
  description = "ArcGIS Enterprise on Kubernetes architecture profile"
  type        = string
  default     = "standard-availability"

  validation {
    condition     = can(regex("^(development|standard-availability|enhanced-availability)$", var.system_arch_profile))
    error_message = "The system_arch_profile value must be either development, standard-availability, or enhanced-availability."
  }
}

variable "upgrade_token" {
  description = "ArcGIS Enterprise organization administrator account token"
  type        = string
  sensitive   = true
  default     = "add_token_here"
}
