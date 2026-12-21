---
name: add-arcgis-k8s-version
description: Adds support for new ArcGIS Enterprise on Kubernetes version to deployment templates.
argument-hint: '<arcgis-k8s-version> <arcgis-setups-repo>'
---

# Add ArcGIS Enterprise on Kubernetes Version

## Inputs

* **ArcGIS Enterprise on Kubernetes version** (required): Extract from the user's message or command argument (expected format: `MAJOR.MINOR`, e.g., `12.2`).
* **ArcGIS setups repository** (required): Path to directory that contains installation files for the new ArcGIS Enterprise on Kubernetes version.

> If the version is missing or ambiguous, **ask the user for it before editing any files**.

## Workflow

To add support for a new ArcGIS Enterprise on Kubernetes version to the deployment templates, follow this process:

### Step 1: Add Manifest for ArcGIS Enterprise on Kubernetes Images

1. Find `<arcgis-setups-repo>\ArcGIS_Enterprise_on_Kubernetes_*.tar.gz` archive for the new version in the specified ArcGIS setups repository.
2. Retrieve value of VERSION_MANIFEST_URL property from `arcgis-enterprise\<arcgis-k8s-version>\setup\.install\common\arcgis-enterprise\arcgis-enterprise.properties` file in the archive. Download the file from the URL specified by VERSION_MANIFEST_URL. Retrieve the image version from versions[0].version in the manifest file. Copy the file content to `aws/arcgis-enterprise-k8s/image/manifests/<image version>.dat` and `azure/arcgis-enterprise-k8s/image/manifests/<image version>.dat` file.
3. Update "image_version" value in `config/aws/arcgis-enterprise-k8s/image.vars.json` and `config/azure/arcgis-enterprise-k8s/image.vars.json` files with the new image version.

## Step 2: Add Manifest for ArcGIS Enterprise on Kubernetes Helm Charts

1. Find `ArcGIS_Enterprise_on_Kubernetes_Helm_Charts_*.tgz` archive for the new ArcGIS Enterprise on Kubernetes version in the specified ArcGIS setups repository. The Helm Charts archive may be in a nested directory within the repository.
2. Compute SHA256 checksum of the helm charts archive and create `arcgis-enterprise-k8s-files-<arcgis-k8s-version>.json` files in `aws/arcgis-enterprise-k8s/organization/manifests/` and `azure/arcgis-enterprise-k8s/organization/manifests/` directories. The JSON files should be structured the same way as existing manifest files for previous versions.

## Step 3: Update ArcGIS Enterprise on Kubernetes Version in Deployment Templates

1. Update the default value of the "arcgis_version" variable in `variables.tf` files in `aws/arcgis-enterprise-k8s/organization` and `azure/arcgis-enterprise-k8s/organization` directories with the new ArcGIS Enterprise on Kubernetes version. Add the new version to the list of allowed values.
2. Update the "arcgis_version" in organization.tfvars.json files in `config/aws/arcgis-enterprise-k8s/` and `config/azure/arcgis-enterprise-k8s/` directories with the new ArcGIS Enterprise on Kubernetes version. Update the value of "authorization_file_path" in the organization.tfvars.json files to reflect the new ArcGIS Enterprise on Kubernetes version, preserving the existing template filename convention.
3. Add the new ArcGIS Enterprise on Kubernetes version to the list of supported ArcGIS Enterprise on Kubernetes versions in the README.md files in `aws/arcgis-enterprise-k8s/` and `azure/arcgis-enterprise-k8s/` directories.
