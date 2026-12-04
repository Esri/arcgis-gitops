---
name: update-chef-client
description: Updates Chef/CINC Client to the specified version.
argument-hint: '<chef-client-version>'
---

# Update Chef/CINC Client

## Inputs

* **Chef Client version** (required): Extract from the user's message or command argument (expected format: `MAJOR.MINOR.PATCH`, e.g., `18.11.11`).

> If the version is missing or ambiguous, **ask the user for it before editing any files**.

## Workflow

To update the Chef/CINC Client to a new version specified by the user, follow this process:

1. Ensure the provided version follows the `MAJOR.MINOR.PATCH` format and that the version exists in https://downloads.cinc.sh/files/stable/cinc/ repository.
2. Update the default value of "chef_client_paths" input variable in "aws/arcgis-enterprise-core/automation-chef/variables.tf" file to point to installers of the new CINC Client version.
3. Update the default value of "chef_client_paths" input variable in "aws/arcgis-enterprise-core/automation-chef/README.md" file to match the actual default value in the "variables.tf".
4. Update "aws/arcgis-enterprise-core/automation-chef/manifests/automation-chef-files.json" file to reference installers for the new CINC Client version. The installers URLs can be obtained from the https://downloads.cinc.sh/files/stable/cinc/ repository. The SHA256 checksums for the installers can be found in "<basename>.metadata.json" files next to the installers.
5. Update "chef_client_paths" in "config/aws/arcgis-enterprise-core/automation-chef.tfvars.json" file to match the default value in the "variables.tf".
6. Repeat steps 2-5 for azure/arcgis-enterprise-core template.
