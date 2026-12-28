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

FROM ghcr.io/esri/arcgis-python-api-notebook:2.4.3

ARG cli_home="/usr/local/enterprise-admin-cli"

ENV PATH="${PATH}:${cli_home}/bin"

ADD --chown=${NB_USER}:root ./ ${cli_home}/
RUN chmod -R 755 ${cli_home}/bin/

# Add CLI home to "arcgis" conda environment.
RUN conda install conda-build
RUN conda develop -n arcgis ${cli_home}
