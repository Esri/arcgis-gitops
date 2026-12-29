---
name: update-gitops-tools
description: Update GitOps runner tools, Packer plugins, Terraform providers, Ansible, and the Enterprise Admin CLI base image to stable releases.
---

# Update GitOps Tools

## Resolve releases

1. Inventory the tracked workflow copies in `.github/workflows`, `aws`, and `azure`, the Packer `required_plugins` and Terraform `required_providers` blocks, and the Ansible installs and Enterprise Admin CLI version references. Compare the active workflows with the distributable copies.
2. Build a current-to-target version list. Use the HashiCorp setup action release pages and HashiCorp release index for the actions and CLIs, the Packer and Terraform registries for the plugins and providers actually declared, and PyPI for the `ansible` distribution. Use the Esri ArcGIS API for Python release notes and verify that the matching tag exists in `ghcr.io/esri/arcgis-python-api-notebook`. Exclude drafts, prereleases, and yanked releases. Report unresolved versions or unavailable tags; do not guess.
3. Review upstream upgrade notes across the skipped versions for breaking changes, runner and Python requirements, moved plugin sources, and resource/state changes. Leave already-current versions unchanged and document any verified compatibility blockers.

## Apply updates

1. Update both workflow sets together, preserving their triggers, permissions, and deployment behavior. Update CLI version inputs, template and module constraints, and their documented requirements. Migrate deprecated fields and source addresses only as required. Preserve Terraform resource addresses and review state compatibility before any rollout.
2. Pin the Ansible distribution consistently, including workflows that otherwise rely on a preinstalled Ansible. Verify the controller Python and target-host compatibility, and update playbooks or collection metadata only where required by the upgrade.
3. When the notebook base image changes, update `enterprise-admin-cli/Dockerfile` and match `arcgis_python_api_version` in `enterprise-admin-cli/metadata.json`. Increment the CLI minor version and reset the patch to zero; synchronize its version constant and other current-version references. Leave `arcgis_rest_api_version` unchanged unless the upgrade independently requires a change. Do not bump the CLI again when rerunning against the same image tag.

## Verify without deploying

1. Check workflow syntax and version agreement across copies. Run Terraform formatting, backend-disabled initialization, and validation for affected modules. Run Packer formatting, plugin initialization, and validation for affected templates with suitable test inputs. Check the Ansible collection and playbook syntax with the selected controller Python. Verify CLI version agreement and build or smoke-check the CLI image locally where available.
2. Use authorized non-deploying CI when available. Do not apply Terraform, write remote state, run deployment or recovery workflows, build cloud images, publish the CLI image, or change remote resources.
3. Report final versions, required migrations, verification results, and any checks that could not run. Document rollback caveats: reverting source pins does not undo changes to provider-written state. Perform rollout and any state recovery only through separately approved workflows.
