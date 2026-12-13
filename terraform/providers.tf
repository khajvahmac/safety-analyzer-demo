# Copyright 2022 Google LLC
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

terraform {
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "7.46.2"
    }
    kustomization = {
      source  = "kbst/kustomization"
      version = "~> 0.9.6"
    }
  }
}

provider "google" {
  project = var.gcp_project_id
  region  = var.region
}

data "google_client_config" "default" {}

provider "kustomization" {
  kubeconfig_raw = yamlencode({
    apiVersion = "v1"
    kind       = "Config"
    clusters = [{
      name = google_container_cluster.my_cluster.name
      cluster = {
        server                     = "https://${google_container_cluster.my_cluster.endpoint}"
        certificate-authority-data = google_container_cluster.my_cluster.master_auth[0].cluster_ca_certificate
      }
    }]
    contexts = [{
      name = google_container_cluster.my_cluster.name
      context = {
        cluster = google_container_cluster.my_cluster.name
        user    = "terraform"
      }
    }]
    current-context = google_container_cluster.my_cluster.name
    users = [{
      name = "terraform"
      user = {
        token = data.google_client_config.default.access_token
      }
    }]
  })
}
