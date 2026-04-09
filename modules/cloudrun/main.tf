resource "google_cloud_run_v2_service" "this" {
  name     = var.service_name
  location = var.region
  project  = var.project_id
  client   = var.client

  template {
    containers {
      image = var.image
      name  = var.container_name

      ports {
        container_port = var.container_port
        name           = "http1"
      }

      resources {
        limits = {
          cpu    = var.limit_cpu
          memory = var.limit_memory
        }
        cpu_idle = true
        startup_cpu_boost = true
      }

      # Looping otomatis buat semua Environment Variables lu
      dynamic "env" {
        for_each = var.envs
        content {
          name  = env.key
          value = env.value
        }
      }
    }

    # Cuma dibikin kalo Cloud Run-nya butuh konek ke VPC (kayak pos-os-prod)
    dynamic "vpc_access" {
      for_each = var.vpc_network != null ? [1] : []
      content {
        egress = "PRIVATE_RANGES_ONLY"
        network_interfaces {
          network    = var.vpc_network
          subnetwork = var.vpc_network
          tags       = var.vpc_tags
        }
      }
    }
  }
}