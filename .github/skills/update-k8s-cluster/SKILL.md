---
name: update-k8s-cluster
description: Updates EKS and AKS Kubernetes clusters to the specified version.
argument-hint: '<k8s-cluster-version>'
---

# Update Kubernetes Cluster

## Inputs

* **Kubernetes cluster version** (required): Extract from the user's message or command argument (expected format: `MAJOR.MINOR`, e.g., `1.35`).

> If the version is missing or ambiguous, **ask the user for it before editing any files**.

## Workflow

### Update Amazon Elastic Kubernetes Service (EKS) Cluster

To update the EKS cluster to a new version specified by the user, follow this process:

1. Check that the specified Kubernetes cluster version is valid and supported by EKS.
2. Update the default value of "eks_version" input variable in variables.tf and README.md files in aws/arcgis-enterprise-core/k8s-cluster Terraform module to the specified version.
3. Update the "eks_version" value in config/aws/arcgis-enterprise-core/k8s-cluster.tfvars.json file to the specified version.
4. Update the default value of "controller_version" input variable in variables.tf and README.md files in aws/arcgis-enterprise-core/k8s-cluster/modules/load-balancer-controller Terraform module to the latest version of the AWS Load Balancer Controller add-on supported by the specified EKS version.

### Update Azure Kubernetes Service (AKS) Cluster

To update the AKS cluster to a new version specified by the user, follow this process:

1. Check that the specified Kubernetes cluster version is valid and supported by AKS.
2. Convert the user-specified Kubernetes cluster version to the SemVer format expected by AKS if necessary (use the latest supported patch version).
3. Update the default value of "kubernetes_version" input variable in variables.tf and README.md files in azure/arcgis-enterprise-core/k8s-cluster Terraform module to the specified AKS-compatible version.
4. Update the "kubernetes_version" value in config/azure/arcgis-enterprise-core/k8s-cluster.tfvars.json file to the specified AKS-compatible version.
5. Update the default value of "controller_version" input variable in variables.tf and README.md files in azure/arcgis-enterprise-core/k8s-cluster/modules/alb-controller Terraform module to the latest version of the ALB Controller supported by the specified AKS-compatible version.
6. Update the default value of "grafana_major_version" input variable in variables.tf and README.md files in azure/arcgis-enterprise-core/k8s-cluster/modules/monitoring Terraform module to the latest major version of Grafana supported by the specified AKS-compatible version and by the azurerm provider version used by the module.
