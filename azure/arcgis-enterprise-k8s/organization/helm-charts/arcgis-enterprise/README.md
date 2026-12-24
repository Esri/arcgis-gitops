# Custom ArcGIS Enterprise Helm Charts on Azure

To use ArcGIS Enterprise on Kubernetes Helm charts not available on My Esri:

1. Copy the Helm charts to `<Helm charts version>` subdirectory of this directory.
2. In the [organization manifests directory](../../manifests), open `arcgis-enterprise-k8s-files-<ArcGIS version>.json` and set `arcgis.repository.metadata.helm_charts_version` to the version used in step 1.
