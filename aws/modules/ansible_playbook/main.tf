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

terraform {
  required_version = ">= 1.17.3"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75.0"
    }
  }
}

data "aws_region" "current" {}

data "aws_ssm_parameter" "ansible_aws_ssm_bucket" {
  name = "/arcgis/${var.enterprise_id}/s3/logs"
}

locals {
  session_id = uuid()
}
resource "local_sensitive_file" "external_vars" {
  content = yamlencode(merge(
    var.external_vars,
    {
      ansible_connection          = "aws_ssm"
      ansible_aws_ssm_bucket_name = data.aws_ssm_parameter.ansible_aws_ssm_bucket.value
      ansible_aws_ssm_region      = data.aws_region.current.region
      # ansible_python_interpreter = "/usr/bin/python3"
    })
  )
  filename = "/tmp/${local.session_id}/external_vars.yaml"
}

resource "local_file" "inventory" {
  content = yamlencode({
    plugin = "amazon.aws.aws_ec2"
    regions = [
      data.aws_region.current.region
    ]
    compose = {
      ansible_host = "instance_id"
    }
    filters = {
      "instance-state-name"    = "running"
      "tag:ArcGISEnterpriseID" = var.enterprise_id
      "tag:ArcGISDeploymentID" = var.deployment_id
      "tag:ArcGISMachineRole"  = var.machine_roles
    }
  })
  filename = "/tmp/${local.session_id}/inventory.aws_ec2.yaml"
}

resource "null_resource" "ansible_playbook" {
  triggers = {
    always_run = "${timestamp()}"
  }

  # Wait for target SSM managed EC2 instances to become available. 
  provisioner "local-exec" {
    environment = {
      AWS_DEFAULT_REGION = data.aws_region.current.region
    }

    command = "python -m ssm_wait_for_target_instances -s ${var.enterprise_id} -d ${var.deployment_id} -m ${join(",", var.machine_roles)}"
  }

  # Run Ansible playbook on target SSM managed EC2 instances.
  provisioner "local-exec" {
    environment = {
      AWS_DEFAULT_REGION = data.aws_region.current.region
    }

    command = "ansible-playbook ${var.playbook} -i ${local_file.inventory.filename} -e @${local_sensitive_file.external_vars.filename}"
  }
}
