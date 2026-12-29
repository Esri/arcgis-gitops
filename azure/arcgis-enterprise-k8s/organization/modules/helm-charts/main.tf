# Copyright 2026 Esri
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

locals {
  metadata            = jsondecode(file(var.index_file)).arcgis.repository.metadata
  helm_charts_tarball = local.metadata.helm_charts_tarball
  helm_charts_version = local.metadata.helm_charts_version
}

data "external" "chart_package" {
  program = ["python", "-m", "prepare_k8s_helm"]

  query = {
    index_file  = var.index_file
    install_dir = var.install_dir
    version     = local.helm_charts_version
    tarball     = local.helm_charts_tarball
  }
}

data "local_file" "configure_yaml" {
  filename = "${data.external.chart_package.result.directory}/configure.yaml"
}
