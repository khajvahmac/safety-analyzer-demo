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

variable "gcp_project_id" {
  type        = string
  description = "The GCP project ID to apply this config to"
}

variable "name" {
  type        = string
  description = "Name given to the new GKE cluster"
  default     = "online-boutique"
}

variable "region" {
  type        = string
  description = "Region of the new GKE cluster"
  default     = "us-central1"
}

variable "namespace" {
  type        = string
  description = "Kubernetes Namespace in which the Online Boutique resources are to be deployed"
  default     = "default"
}

variable "filepath_manifest" {
  type        = string
  description = "Path to Online Boutique's Kubernetes resources, written using Kustomize"
  default     = "../kustomize/"
}

variable "memorystore" {
  type        = bool
  description = "If true, Online Boutique's in-cluster Redis cache will be replaced with a Google Cloud Memorystore Redis cache"
}

variable "enable_staging" {
  type        = bool
  description = "If true, also deploy a staging environment in the staging namespace on the same cluster"
  default     = true
}

variable "staging_filepath_manifest" {
  type        = string
  description = "Path to staging Kustomize overlay"
  default     = "../kustomize/overlays/staging"
}

variable "staging_frontend_host" {
  type        = string
  description = "Hostname or external IP of the staging frontend-external service for Cloud Monitoring uptime checks"
  default     = "136.64.129.114"
}

variable "staging_alert_email" {
  type        = string
  description = "Optional email address for staging Cloud Monitoring alert notifications"
  default     = ""
}
