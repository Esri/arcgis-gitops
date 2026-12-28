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

packer {
  required_version = ">= 1.16.3"

  required_plugins {
    amazon = {
      version = "~> 1.8.4"
      source  = "github.com/hashicorp/amazon"
    }
  }
}

data "amazon-parameterstore" "source_ami" {
  name   = "/arcgis/${var.enterprise_id}/images/${var.os}"
  region = var.aws_region
}

data "amazon-parameterstore" "subnets" {
  name   = "/arcgis/${var.enterprise_id}/vpc/subnets"
  region = var.aws_region
}

data "amazon-parameterstore" "instance_profile_name" {
  name   = "/arcgis/${var.enterprise_id}/iam/instance-profile-name"
  region = var.aws_region
}

data "amazon-parameterstore" "s3_repository" {
  name   = "/arcgis/${var.enterprise_id}/s3/repository"
  region = var.aws_region
}

data "amazon-parameterstore" "s3_logs" {
  name   = "/arcgis/${var.enterprise_id}/s3/logs"
  region = var.aws_region
}

data "amazon-parameterstore" "s3_region" {
  name   = "/arcgis/${var.enterprise_id}/s3/region"
  region = var.aws_region
}

data "amazon-parameterstore" "chef_client_url" {
  name   = "/arcgis/${var.enterprise_id}/chef-client-url/${var.os}"
  region = var.aws_region
}

data "amazon-parameterstore" "chef_cookbooks_url" {
  name   = "/arcgis/${var.enterprise_id}/cookbooks-url"
  region = var.aws_region
}

locals {
  manifest_file_path = "${path.root}/../manifests/arcgis-enterprise-s3files-${var.arcgis_version}.json"
  manifest           = jsondecode(file(local.manifest_file_path))
  archives_dir       = local.manifest.arcgis.repository.local_archives
  patches_dir        = local.manifest.arcgis.repository.local_patches
  java_tarball       = local.manifest.arcgis.repository.metadata.java_tarball
  java_version       = local.manifest.arcgis.repository.metadata.java_version
  tomcat_tarball     = local.manifest.arcgis.repository.metadata.tomcat_tarball
  tomcat_version     = local.manifest.arcgis.repository.metadata.tomcat_version

  machine_role    = "packer"
  timestamp       = formatdate("YYYYMMDDhhmm", timestamp())
  ami_name        = "arcgis-enterprise-base-${var.arcgis_version}-${var.os}-${local.timestamp}"
  ami_description = "Base ArcGIS Enterprise ${var.arcgis_version} AMI for ${var.os}"
  software_dir    = "/opt/software/*"

  # Platform-specific attributes

  chef_client_url = "{{ssm:/arcgis/${var.enterprise_id}/chef-client-url/${var.os}}}"

  # Install SSM Agent on RHEL EC2 instances in user-data script.
  rhel_user_data = <<-EOF
  #!/bin/bash
  cd /tmp
  sudo dnf install -y https://s3.amazonaws.com/ec2-downloads-windows/SSMAgent/latest/linux_amd64/amazon-ssm-agent.rpm
  sudo systemctl enable amazon-ssm-agent
  sudo systemctl start amazon-ssm-agent
  EOF

  # Enable and start SSM Agent on SLES EC2 instances in user-data script.
  sles_user_data = <<-EOF
  #!/bin/bash
  sudo systemctl enable amazon-ssm-agent
  sudo systemctl start amazon-ssm-agent
  sudo zypper refresh --services
  EOF

  user_data = contains(["rhel8", "rhel9"], var.os) ? local.rhel_user_data : (contains(["sles15"], var.os) ? local.sles_user_data : null)
}

source "amazon-ebs" "main" {
  region               = var.aws_region
  ami_name             = local.ami_name
  ami_description      = local.ami_description
  instance_type        = var.instance_type
  source_ami           = data.amazon-parameterstore.source_ami.value
  subnet_id            = jsondecode(data.amazon-parameterstore.subnets.value).private[0]
  iam_instance_profile = data.amazon-parameterstore.instance_profile_name.value
  communicator         = "none"
  user_data            = local.user_data

  launch_block_device_mappings {
    device_name           = "/dev/sda1"
    volume_type           = "gp3"
    volume_size           = var.os_disk_size
    encrypted             = true
    iops                  = 16000
    throughput            = 1000
    delete_on_termination = true
  }

  launch_block_device_mappings {
    device_name           = "/dev/sdf"
    volume_type           = "gp3"
    volume_size           = var.data_disk_size
    encrypted             = true
    iops                  = 16000
    throughput            = 1000
    delete_on_termination = true
  }

  run_tags = {
    Name               = local.ami_name
    ArcGISAutomation   = "arcgis-gitops"
    ArcGISEnterpriseID = var.enterprise_id
    ArcGISVersion      = var.arcgis_version
    ArcGISDeploymentID = var.deployment_id
    ArcGISMachineRole  = local.machine_role
    OperatingSystem    = var.os
  }

  skip_create_ami = var.skip_create_ami
}

build {
  name = var.deployment_id

  sources = [
    "source.amazon-ebs.main"
  ]

  # Copy files to private S3 repository
  provisioner "shell-local" {
    env = {
      AWS_DEFAULT_REGION = var.aws_region
    }

    command = "python -m s3_copy_files -f ${local.manifest_file_path} -b ${data.amazon-parameterstore.s3_repository.value}"
  }

  # Install AWS CLI
  provisioner "shell-local" {
    env = {
      AWS_DEFAULT_REGION = var.aws_region
    }

    command = "python -m ssm_install_awscli -s ${var.enterprise_id} -d ${var.deployment_id} -m ${local.machine_role} -b ${data.amazon-parameterstore.s3_logs.value}"
  }

  # Mount /opt before CloudWatch and Chef write their installation files.
  provisioner "shell-local" {
    command = "bash scripts/initialize_image_data_disk.sh '${build.ID}' '${var.aws_region}'"
  }

  # Install CloudWatch Agent
  provisioner "shell-local" {
    env = {
      AWS_DEFAULT_REGION = var.aws_region
    }

    command = "python -m ssm_package -s ${var.enterprise_id} -d ${var.deployment_id} -m ${local.machine_role} -p AmazonCloudWatchAgent -b ${data.amazon-parameterstore.s3_logs.value}"
  }

  # Install Amazon EFS Utils
  provisioner "shell-local" {
    env = {
      AWS_DEFAULT_REGION = var.aws_region
    }

    command = "python -m ssm_package -s ${var.enterprise_id} -d ${var.deployment_id} -m ${local.machine_role} -p AmazonEFSUtils -b ${data.amazon-parameterstore.s3_logs.value}"
  }

  # Bootstrap
  provisioner "shell-local" {
    env = {
      AWS_DEFAULT_REGION = var.aws_region
    }

    command = "python -m ssm_bootstrap -s ${var.enterprise_id} -d ${var.deployment_id} -m ${local.machine_role} -c ${data.amazon-parameterstore.chef_client_url.value} -k ${data.amazon-parameterstore.chef_cookbooks_url.value} -b ${data.amazon-parameterstore.s3_logs.value}"
  }

  # Download setups
  provisioner "shell-local" {
    env = {
      AWS_DEFAULT_REGION = var.aws_region
      JSON_ATTRIBUTES = base64encode(templatefile(
        local.manifest_file_path,
        {
          s3bucket = data.amazon-parameterstore.s3_repository.value,
          region   = data.amazon-parameterstore.s3_region.value
      }))
    }

    command = "python -m ssm_run_chef -s ${var.enterprise_id} -d ${var.deployment_id} -m ${local.machine_role} -j /arcgis/${var.enterprise_id}/attributes/arcgis-enterprise-base/image/${var.arcgis_version}/${var.os}/s3files -b ${data.amazon-parameterstore.s3_logs.value} -e 1200"
  }

  # Install
  provisioner "shell-local" {
    env = {
      AWS_DEFAULT_REGION = var.aws_region
      JSON_ATTRIBUTES = base64encode(jsonencode({
        java = {
          version      = local.java_version
          tarball_path = "${local.archives_dir}/${local.java_tarball}"
        }
        tomcat = {
          version      = local.tomcat_version
          tarball_path = "${local.archives_dir}/${local.tomcat_tarball}"
          install_path = "/opt/tomcat_arcgis_${local.tomcat_version}"
        }
        arcgis = {
          version     = var.arcgis_version
          run_as_user = var.run_as_user
          repository = {
            archives = local.archives_dir
            setups   = "/opt/software/setups"
          }
          web_server = {
            webapp_dir = "/opt/tomcat_arcgis_${local.tomcat_version}/webapps"
          }
          server = {
            install_dir                 = "/opt"
            configure_autostart         = true
            install_system_requirements = true
            wa_name                     = var.server_web_context
          }
          web_adaptor = {
            install_dir = "/opt"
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
            preferredidentifier         = "ip"
            install_system_requirements = true
            wa_name                     = var.portal_web_context
          }
        }
        run_list = [
          "recipe[arcgis-enterprise::system]",
          "recipe[esri-tomcat::openjdk]",
          "recipe[esri-tomcat]",
          "recipe[arcgis-enterprise::install_portal]",
          "recipe[arcgis-enterprise::webstyles]",
          "recipe[arcgis-enterprise::install_portal_wa]",
          "recipe[arcgis-enterprise::install_server]",
          "recipe[arcgis-enterprise::install_server_wa]",
          "recipe[arcgis-enterprise::install_datastore]"
        ]
      }))
    }

    command = "python -m ssm_run_chef -s ${var.enterprise_id} -d ${var.deployment_id} -m ${local.machine_role} -j /arcgis/${var.enterprise_id}/attributes/arcgis-enterprise-base/image/${var.arcgis_version}/${var.os}/install -b ${data.amazon-parameterstore.s3_logs.value} -e 3600"
  }

  # Install patches
  provisioner "shell-local" {
    env = {
      AWS_DEFAULT_REGION = var.aws_region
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
          web_adaptor = {
            install_dir = "/opt"
            patches     = var.arcgis_web_adaptor_patches
          }
        }
        run_list = [
          "recipe[arcgis-enterprise::install_patches]"
        ]
      }))
    }

    command = "python -m ssm_run_chef -s ${var.enterprise_id} -d ${var.deployment_id} -m ${local.machine_role} -j /arcgis/${var.enterprise_id}/attributes/arcgis-enterprise-base/image/${var.arcgis_version}/${var.os}/patches -b ${data.amazon-parameterstore.s3_logs.value} -e 3600"
  }

  provisioner "shell-local" {
    command = "bash scripts/initialize_image_data_disk.sh '${build.ID}' '${var.aws_region}' verify"
  }

  # Clean up
  provisioner "shell-local" {
    env = {
      AWS_DEFAULT_REGION = var.aws_region
    }

    command = "python -m ssm_clean_up -s ${var.enterprise_id} -d ${var.deployment_id} -m ${local.machine_role} -f ${local.software_dir} -b ${data.amazon-parameterstore.s3_logs.value}"
  }

  # Save the build artifacts metadata in packer-manifest.json file.
  # Note: New builds add new artifacts to packer-manifest.json file.
  post-processor "manifest" {
    output     = "packer-manifest.json"
    strip_path = true
    custom_data = {
      ami_description = local.ami_description
    }
  }

  # Retrieve the the AMI ID from packer-manifest.json manifest file and save it in SSM parameters.
  post-processor "shell-local" {
    env = {
      AWS_DEFAULT_REGION = var.aws_region
    }

    command = "python -m publish_artifact -p /arcgis/${var.enterprise_id}/images/${var.deployment_id}/primary -f packer-manifest.json -r ${build.PackerRunUUID}"
  }

  post-processor "shell-local" {
    env = {
      AWS_DEFAULT_REGION = var.aws_region
    }

    command = "python -m publish_artifact -p /arcgis/${var.enterprise_id}/images/${var.deployment_id}/standby -f packer-manifest.json -r ${build.PackerRunUUID}"
  }

  # Save os, portal_web_context and server_web_context in SSM parameters for later use in deployment.
  post-processor "shell-local" {
    command = "aws ssm put-parameter --name /arcgis/${var.enterprise_id}/images/${var.deployment_id}/os --value ${var.os} --overwrite --type String --region ${var.aws_region}"
  }

  post-processor "shell-local" {
    command = "aws ssm put-parameter --name /arcgis/${var.enterprise_id}/images/${var.deployment_id}/portal-web-context --value ${var.portal_web_context} --overwrite --type String --region ${var.aws_region}"
  }

  post-processor "shell-local" {
    command = "aws ssm put-parameter --name /arcgis/${var.enterprise_id}/images/${var.deployment_id}/server-web-context --value ${var.server_web_context} --overwrite --type String --region ${var.aws_region}"
  }
}
