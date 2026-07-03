terraform {
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 5.0"
    }
  }
  required_version = ">= 1.3.0"
}

provider "google" {
  project = var.project_id
  region  = var.region
}

resource "google_compute_network" "vpc" {
  name                    = "terraform-vpc"
  auto_create_subnetworks = true
}

resource "google_compute_firewall" "allow_http" {
  name    = "allow-http"
  network = google_compute_network.vpc.name

  allow {
    protocol = "tcp"
    ports    = ["80"]
  }

  source_ranges = ["0.0.0.0/0"]
  target_tags   = ["web-server"]
}

resource "google_compute_firewall" "allow_health_check" {
  name    = "allow-health-check"
  network = google_compute_network.vpc.name

  allow {
    protocol = "tcp"
  }

  source_ranges = ["130.211.0.0/22", "35.191.0.0/16"]
  target_tags   = ["web-server"]
}

locals {
  script_principal = replace(
    "#!/bin/bash\nexport PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin\napt-get update -y\napt-get install -y apache2\necho '<!DOCTYPE html><html lang=\"es\"><head><meta charset=\"UTF-8\"><title>Servicio Principal</title></head><body style=\"font-family:Arial,sans-serif;text-align:center;margin-top:100px;background:#e8f5e9;\"><h1 style=\"color:#2e7d32;\">Bienvenido al Servicio Principal - Version Produccion</h1></body></html>' > /var/www/html/index.html\nsystemctl enable apache2\nsystemctl restart apache2\n",
    "\r", ""
  )
  script_contingencia = replace(
    "#!/bin/bash\nexport PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin\napt-get update -y\napt-get install -y apache2\necho '<!DOCTYPE html><html lang=\"es\"><head><meta charset=\"UTF-8\"><title>Mantenimiento</title></head><body style=\"font-family:Arial,sans-serif;text-align:center;margin-top:100px;background:#ffebee;\"><h1 style=\"color:#c62828;\">Error 503 - Sitio en Mantenimiento Programado</h1></body></html>' > /var/www/html/index.html\nsystemctl enable apache2\nsystemctl restart apache2\n",
    "\r", ""
  )
}

resource "google_compute_instance" "principal" {
  name         = "vm-servicio-principal"
  machine_type = "e2-micro"
  zone         = var.zone
  tags         = ["web-server"]

  boot_disk {
    initialize_params {
      image = "debian-cloud/debian-12"
      size  = 10
    }
  }

  network_interface {
    network = google_compute_network.vpc.name
    access_config {}
  }

  metadata_startup_script = local.script_principal
}

resource "google_compute_instance" "contingencia" {
  name         = "vm-servicio-contingencia"
  machine_type = "e2-micro"
  zone         = var.zone
  tags         = ["web-server"]

  boot_disk {
    initialize_params {
      image = "debian-cloud/debian-12"
      size  = 10
    }
  }

  network_interface {
    network = google_compute_network.vpc.name
    access_config {}
  }

  metadata_startup_script = local.script_contingencia
}

resource "google_compute_instance_group" "principal" {
  name      = "ig-principal"
  zone      = var.zone
  instances = [google_compute_instance.principal.id]

  named_port {
    name = "http"
    port = 80
  }
}

resource "google_compute_instance_group" "contingencia" {
  name      = "ig-contingencia"
  zone      = var.zone
  instances = [google_compute_instance.contingencia.id]

  named_port {
    name = "http"
    port = 80
  }
}

resource "google_compute_health_check" "http" {
  name               = "health-check-http"
  check_interval_sec = 5
  timeout_sec        = 5

  http_health_check {
    port = 80
  }
}

resource "google_compute_backend_service" "principal" {
  name                  = "backend-principal"
  protocol              = "HTTP"
  port_name             = "http"
  load_balancing_scheme = "EXTERNAL_MANAGED"
  health_checks         = [google_compute_health_check.http.id]
  timeout_sec           = 10

  backend {
    group                 = google_compute_instance_group.principal.id
    balancing_mode        = "RATE"
    max_rate_per_instance = 100
  }
}

resource "google_compute_backend_service" "contingencia" {
  name                  = "backend-contingencia"
  protocol              = "HTTP"
  port_name             = "http"
  load_balancing_scheme = "EXTERNAL_MANAGED"
  health_checks         = [google_compute_health_check.http.id]
  timeout_sec           = 10

  backend {
    group                 = google_compute_instance_group.contingencia.id
    balancing_mode        = "RATE"
    max_rate_per_instance = 100
  }
}

resource "google_compute_url_map" "lb" {
  name = "url-map-lb"

  default_route_action {
    weighted_backend_services {
      backend_service = google_compute_backend_service.principal.id
      weight          = var.weight_principal
    }
    weighted_backend_services {
      backend_service = google_compute_backend_service.contingencia.id
      weight          = var.weight_contingencia
    }
  }
}

resource "google_compute_target_http_proxy" "lb" {
  name    = "http-proxy-lb"
  url_map = google_compute_url_map.lb.id
}

resource "google_compute_global_forwarding_rule" "lb" {
  name                  = "forwarding-rule-lb"
  target                = google_compute_target_http_proxy.lb.id
  port_range            = "80"
  load_balancing_scheme = "EXTERNAL_MANAGED"
  ip_protocol           = "TCP"
}