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

# Definition of local variables
locals {
  base_apis = [
    "container.googleapis.com",
    "monitoring.googleapis.com",
    "cloudtrace.googleapis.com",
    "cloudprofiler.googleapis.com"
  ]
  memorystore_apis = ["redis.googleapis.com"]
  cluster_name     = google_container_cluster.my_cluster.name
}

# Enable Google Cloud APIs
module "enable_google_apis" {
  source  = "terraform-google-modules/project-factory/google//modules/project_services"
  version = "~> 18.0"

  project_id                  = var.gcp_project_id
  disable_services_on_destroy = false

  # activate_apis is the set of base_apis and the APIs required by user-configured deployment options
  activate_apis = concat(local.base_apis, var.memorystore ? local.memorystore_apis : [])
}

# Create GKE cluster
resource "google_container_cluster" "my_cluster" {

  name     = var.name
  location = var.region

  # Enable autopilot for this cluster
  enable_autopilot = true

  # Set an empty ip_allocation_policy to allow autopilot cluster to spin up correctly
  ip_allocation_policy {
  }

  # Avoid setting deletion_protection to false
  # until you're ready (and certain you want) to destroy the cluster.
  # deletion_protection = false

  depends_on = [
    module.enable_google_apis
  ]
}

# Render Kustomize manifests in-process (no gcloud/kubectl CLI required)
data "kustomization_overlay" "app" {
  resources = [
    var.filepath_manifest
  ]
  namespace = var.namespace
}

# Apply Kubernetes resources natively via kustomization provider
resource "kustomization_resource" "p0" {
  for_each = data.kustomization_overlay.app.ids_prio[0]
  manifest = data.kustomization_overlay.app.manifests[each.value]

  depends_on = [
    google_container_cluster.my_cluster
  ]
}

resource "kustomization_resource" "p1" {
  for_each = data.kustomization_overlay.app.ids_prio[1]
  manifest = data.kustomization_overlay.app.manifests[each.value]

  depends_on = [
    kustomization_resource.p0
  ]
}

resource "kustomization_resource" "p2" {
  for_each = data.kustomization_overlay.app.ids_prio[2]
  manifest = data.kustomization_overlay.app.manifests[each.value]

  depends_on = [
    kustomization_resource.p1
  ]
}

# Staging environment (separate namespace in the same GKE cluster)
data "kustomization_build" "staging" {
  path = var.staging_filepath_manifest
}

resource "kustomization_resource" "staging_p0" {
  for_each = var.enable_staging ? data.kustomization_build.staging.ids_prio[0] : toset([])
  manifest = data.kustomization_build.staging.manifests[each.value]

  depends_on = [
    google_container_cluster.my_cluster
  ]
}

resource "kustomization_resource" "staging_p1" {
  for_each = var.enable_staging ? data.kustomization_build.staging.ids_prio[1] : toset([])
  manifest = data.kustomization_build.staging.manifests[each.value]

  depends_on = [
    kustomization_resource.staging_p0
  ]
}

resource "kustomization_resource" "staging_p2" {
  for_each = var.enable_staging ? data.kustomization_build.staging.ids_prio[2] : toset([])
  manifest = data.kustomization_build.staging.manifests[each.value]

  depends_on = [
    kustomization_resource.staging_p1
  ]
}
