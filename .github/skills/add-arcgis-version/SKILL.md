---
name: add-arcgis-version
description: Adds support for new ArcGIS Enterprise version to the Windows and Linux deployment templates.
argument-hint: '<arcgis-version> <arcgis-setups-repo>'
---

# Add ArcGIS Enterprise Version

## Inputs

* **ArcGIS Enterprise version** (required): Extract from the user's message or command argument (expected format: `MAJOR.MINOR` or `MAJOR.MINOR.PATCH`, e.g., `12.2`).
* **ArcGIS setups repository** (required): Path to directory that contains installation files for the new ArcGIS Enterprise version.

> If the version is missing or ambiguous, **ask the user for it before editing any files**.

## Workflow

To add support for a new ArcGIS Enterprise version to the Windows and Linux deployment templates, follow this process:

### Step 1: Update Chef Cookbooks for ArcGIS

1. Find the latest version of the Chef Cookbooks for ArcGIS in https://github.com/Esri/arcgis-cookbook/releases and check that the cookbooks version supports the new ArcGIS Enterprise version.
2. Replace the old version of the Chef Cookbooks for ArcGIS .tar.gz file in "aws/arcgis-enterprise-core/automation-chef/cookbooks/" directory with the new version you downloaded.
3. Update the default value of the `arcgis_cookbooks_path` input in "aws/arcgis-enterprise-core/automation-chef/variables.tf" to the new .tar.gz file.
4. Update the `arcgis_cookbooks_path` input in "aws/arcgis-enterprise-core/automation-chef/README.md" to point to the new .tar.gz file.
5. Update the corresponding entry in "aws/arcgis-enterprise-core/automation-chef/manifests/automation-chef-files.json" with the new file path and SHA256 checksum.
6. Update config/aws/arcgis-enterprise-core/automation-chef.tfvars.json with the new `arcgis_cookbooks_path` value.
7. Repeat the above steps for the Azure arcgis-enterprise-core template.

### Step 2: Update Deployment Templates

For each arcgis-*-windows, arcgis-*-linux, and arcgis-server-linux-ansible deployment templates in "aws" and "azure" directories, perform the following steps:

1. Add a JSON manifest file for the new ArcGIS Enterprise version to "manifests" directory within each deployment template.
2. Change the default value of the "arcgis_version" input variable in the Packer templates and Terraform modules of the deployment templates to the new ArcGIS Enterprise version. Add the new version to the list of allowed values for the "arcgis_version" input variable if such a list exists.
3. Update any documentation within the deployment templates to reflect the new ArcGIS Enterprise version, including README files and comments in the templates.
4. Update the "arcgis_version" value in the configuration files in the "config" directory to the new ArcGIS Enterprise version.
5. Update the "arcgis_*_patches" and "*_authorization_file_path" values in image.vars.json and application.tfvars.json configuration files to reflect the new ArcGIS Enterprise version.

> Names of the ArcGIS Enterprise installation files for the new version can be found in "templates/<deployment>/<arcgis-version>/<platform>/*-files.json" files inside the Chef Cookbooks for ArcGIS .tar.gz file. These files also provide URLs and specific versions of third-party dependencies for the new ArcGIS Enterprise version, such as Apache Tomcat and Open JDK. To compute SHA256 checksums for the files, use the files in the ArcGIS setups repository or download the files from the specified URLs.

## Step 3: Update Ansible Playbooks

Add the installation file names for the new ArcGIS Enterprise version to the versions mapping and update "arcgis_version" in the following files:
- ansible_collections/arcgis/server/playbooks/install.yaml
- ansible_collections/arcgis/webadaptor/playbooks/install.yml
- ansible_collections/arcgis/webadaptor/playbooks/configure.yml

## Step 4: Update Docker Version in ArcGIS Notebook Server Templates

To update the Docker version used in arcgis-notebooks-server-linux AWS and Azure templates:

1. Retrieve the default Docker version from the default value of `arcgis.notebook_server.docker_version` attribute set in "cookbooks/arcgis-notebooks/attributes/default.rb" file inside the Chef Cookbooks for ArcGIS .tar.gz file.
2. Update the Docker version in .sh scripts in "aws/arcgis-notebooks-server-linux/image/scripts" directory.
3. Update the default value of the "docker_version" input variable in variables.pkr.hcl and README.md files in "azure/arcgis-notebooks-server-linux/image" directory.
