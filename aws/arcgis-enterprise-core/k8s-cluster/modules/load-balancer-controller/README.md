# Terraform module load-balancer-controller

The module installs the AWS Load Balancer Controller add-on in an EKS cluster. The `controller_version` input pins both the Helm chart and the controller image tag.

See: https://docs.aws.amazon.com/eks/latest/userguide/aws-load-balancer-controller.html

## Requirements

The Terraform runner needs Bash, AWS CLI, kubectl, Helm, and Docker. Its Kubernetes identity must be authorized to get, list, watch, create, and patch cluster-scoped `CustomResourceDefinition` objects, in addition to the permissions required to manage the release.

## CRD updates and rollback

Before installing or upgrading the release, the module applies the CRDs bundled with the pinned chart and waits for them to become established. For 3.8.0, this includes the AWS controller and AWS Gateway CRDs. If rendering, applying, or waiting for the CRDs fails, the Helm upgrade does not run. Resolve conflicts before retrying; the module does not force field ownership.

If Helm fails after the CRDs are applied, the updated schemas remain in place. Rolling back the Helm release does not roll back CRDs. Check compatibility with the controller version you intend to restore and do not delete the CRDs as part of a rollback. IAM changes for optional controller features are separate.

## Providers

| Name | Version |
|------|---------|
| aws | n/a |
| local | n/a |
| null | n/a |

## Resources

| Name | Type |
|------|------|
| [aws_iam_policy.load_balancer_controller](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_policy) | resource |
| [aws_iam_role.aws_eks_load_balancer_controller](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy_attachment.aws_eks_load_balancer_controller](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment) | resource |
| [local_file.service_account](https://registry.terraform.io/providers/hashicorp/local/latest/docs/resources/file) | resource |
| [null_resource.copy_public_ecr_image](https://registry.terraform.io/providers/hashicorp/null/latest/docs/resources/resource) | resource |
| [null_resource.helm_install](https://registry.terraform.io/providers/hashicorp/null/latest/docs/resources/resource) | resource |
| [null_resource.service_account](https://registry.terraform.io/providers/hashicorp/null/latest/docs/resources/resource) | resource |
| [null_resource.update_kubeconfig](https://registry.terraform.io/providers/hashicorp/null/latest/docs/resources/resource) | resource |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_region.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/region) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| cluster_name | Name of the EKS cluster | `string` | n/a | yes |
| controller_version | Version of the controller | `string` | `"3.8.0"` | no |
| copy_image | If set to true, the controller's image is copied to the private ECR repository | `bool` | `false` | no |
| enable_waf | Enable WAF and Shield addons for ALB | `bool` | `true` | no |
| oidc_arn | OIDC provider ARN for the EKS cluster | `string` | n/a | yes |
| vpc_id | The ID of the VPC where the EKS cluster is deployed | `string` | n/a | yes |
