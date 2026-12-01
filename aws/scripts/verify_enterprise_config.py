# Copyright 2025-2026 Esri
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

# The script verifies the enterprise configuration. In particular the script checks that:
# - The enterprise index file exists and is valid JSON.
# - The enterprise_id is set and the same in all the config files of the enterprise.
# - The values of arcgis_version, enterprise_id, deployment_id, and run_as_user
#   are the same across all the deployment's config files.
# - Image disk sizes are less than or equal to the corresponding infrastructure disk sizes.
# - The values of attributes are set and not placeholders (e.g., <value>).
# - The files referenced by properties specified by FILE_PATH_PROPERTIES array exist.

import json
import os
import argparse


# The properties that must have the same value across a config directory.
INTEGRITY_PROPERTIES = [
    "arcgis_version",
    "enterprise_id",
    "deployment_id",
    "run_as_user"
]

# Image disk properties that must not exceed infrastructure disk properties.
DISK_SIZE_PROPERTIES = [
    "os_disk_size",
    "data_disk_size",
    "fileserver_data_disk_size"
]

# The properties that are checked for file existence.
# These properties are expected to point to existing files.
FILE_PATH_PROPERTIES = [
    "portal_authorization_file_path",
    "server_authorization_file_path",
    "notebook_server_authorization_file_path",
    "server_certificate_path",
    "tls_certificate_path",
    "tls_private_key_path",
    "ca_certificate_path"
]

# Checks if a file exists at the given path.
# Replaces '~' with the user's home directory if present.
def file_exists(file_path):
    return os.path.isfile(os.path.expanduser(file_path))


# Checks for missing values (placeholders) of required properties in the configuration files.
# Returns True if all required properties are set, False otherwise.
def check_placeholders(config_dir):
    ret = True

    for file_name in os.listdir(config_dir):
        if file_name.endswith('.json'):
            config_file = os.path.join(config_dir, file_name)
           
            with open(config_file, 'r') as cf:
                config = json.load(cf)

            for (key, value) in config.items():
                # Check if value starts and ends with <>
                # print(f"Checking {key} = {value}...")
                if isinstance(value, str) and value.startswith('<') and value.endswith('>'):
                    ret = False
                    print(f"ERROR(1): Missing value for \"{key}\" in {config_file}.")
                    continue
        
    return ret


# Returns true if files referenced by properties like "portal_authorization_file_path" and "server_authorization_file_path" exist.
# Returns false otherwise.
def check_file_existence(config_dir):
    ret = True

    for file_name in os.listdir(config_dir):
        if file_name.endswith('.json'):
            config_file = os.path.join(config_dir, file_name)
            
            with open(config_file, 'r') as cf:
                config = json.load(cf)

            for (key, value) in config.items():
                if key in FILE_PATH_PROPERTIES and isinstance(value, str) and not file_exists(value):
                    ret = False
                    print(f"ERROR(2): File \"{value}\" does not exist for \"{key}\" in {config_file}.")
    
    return ret


# Checks the integrity of the configuration files in the specified directory.
# Returns true if the values of attributes are the same across all the config files in a directory.
def check_integrity(config_dir):
    ret = True
    combined_config = {}
    
    for file_name in os.listdir(config_dir):
        if not file_name.endswith('.json'):
            continue

        with open(os.path.join(config_dir, file_name), 'r') as cf:
            config_properties = json.load(cf)
            for (key, value) in config_properties.items():
                if key not in INTEGRITY_PROPERTIES:
                    continue
                if key in combined_config:
                    if combined_config[key]['value'] != value:
                        ret = False
                        print(f"ERROR(3): Inconsistent value for \"{key}\" across files in {config_dir}. The value in {combined_config[key]['file_name']} is \"{combined_config[key]['value']}\", while the value in {file_name} is \"{value}\".")
                else:
                    combined_config[key] = {
                        'value': value,
                        'file_name': file_name
                    }
    
    return ret


# Checks image disk sizes against the corresponding infrastructure disk sizes.
# Returns true if every configured image disk size is less than or equal to the
# corresponding infrastructure disk size, false otherwise.
def check_disk_sizes(config_dir):
    ret = True
    image_config_path = os.path.join(config_dir, 'image.vars.json')
    infrastructure_config_path = os.path.join(config_dir, 'infrastructure.tfvars.json')

    if not os.path.isfile(image_config_path) or not os.path.isfile(infrastructure_config_path):
        return ret

    with open(image_config_path, 'r') as image_file:
        image_config = json.load(image_file)

    with open(infrastructure_config_path, 'r') as infrastructure_file:
        infrastructure_config = json.load(infrastructure_file)

    for property_name in DISK_SIZE_PROPERTIES:
        if property_name not in image_config:
            continue

        image_size = image_config[property_name]
        if property_name not in infrastructure_config:
            ret = False
            print(f"ERROR(6): Missing \"{property_name}\" in {infrastructure_config_path}.")
            continue

        infrastructure_size = infrastructure_config[property_name]
        if (not isinstance(image_size, (int, float)) or isinstance(image_size, bool) or
                not isinstance(infrastructure_size, (int, float)) or isinstance(infrastructure_size, bool)):
            ret = False
            print(f"ERROR(7): Invalid numeric value for \"{property_name}\" in {image_config_path} or {infrastructure_config_path}.")
        elif image_size > infrastructure_size:
            ret = False
            print(f"ERROR(8): Invalid disk size for \"{property_name}\" in {image_config_path}. The image value \"{image_size}\" must be less than or equal to the infrastructure value \"{infrastructure_size}\".")

    return ret


# Check that enterprise_id is set and the same in all the config files of the enterprise.
# Returns true if enterprise_id is set and the same in all the config files, false otherwise.
def check_enterprise_id(enterprise_index_path):
    ret = True

    with open(enterprise_index_path, 'r') as si:
        enterprise_index = json.load(si)

    infrastructure_core_json = os.path.join(enterprise_index['core'], 'infrastructure-core.tfvars.json')
    
    with open(infrastructure_core_json, 'r') as icf:
        enterprise_id = json.load(icf)['enterprise_id']

    for config_dir in enterprise_index['deployments']:
        for file_name in os.listdir(config_dir):
            if file_name.endswith('.json'):
                with open(os.path.join(config_dir, file_name), 'r') as cf:
                    config_properties = json.load(cf)
                    if 'enterprise_id' not in config_properties:
                        ret = False
                        print(f"ERROR(4): Missing \"enterprise_id\" in {os.path.join(config_dir, file_name)}.")
                    elif config_properties['enterprise_id'] != enterprise_id:
                        ret = False
                        print(f"ERROR(5): Invalid \"enterprise_id\" in {os.path.join(config_dir, file_name)}. Expected \"{enterprise_id}\", found \"{config_properties['enterprise_id']}\".")
    
    return ret


# Verifies the enterprise configuration by checking config files in directories 
# specified by the enterprise index.
def verify_enterprise_config(enterprise_index_path):
    ret = True

    if not check_enterprise_id(enterprise_index_path):
        ret = False
    
    with open(enterprise_index_path, 'r') as si:
        enterprise_index = json.load(si)

    if not check_placeholders(enterprise_index['core']):
        ret = False

    if not check_file_existence(enterprise_index['core']):
        ret = False
    
    if not check_integrity(enterprise_index['core']):
        ret = False
    
    for config_dir in enterprise_index['deployments']:
        if not check_placeholders(config_dir):
            ret = False
        
        if not check_file_existence(config_dir):
            ret = False
        
        if not check_integrity(config_dir):
            ret = False

        if not check_disk_sizes(config_dir):
            ret = False
    
    return ret


if __name__ == '__main__':
    parser = argparse.ArgumentParser(
        prog='verify_enterprise_config.py',
        description='Verifies configuration of the enterprise referenced by the specified index JSON file.')

    parser.add_argument('-i', dest='enterprise_index', help='Enterprise index file path')

    args = parser.parse_args()

    if not os.path.exists(args.enterprise_index):
        print(f"Enterprise index file does not exist: {args.enterprise_index}")
        exit(1)

    if verify_enterprise_config(args.enterprise_index):
        print("Enterprise configuration verification passed.")
    else:
        print("Enterprise configuration verification failed.")
        exit(1)         
