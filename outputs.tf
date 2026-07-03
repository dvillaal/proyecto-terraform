output "ip_publica_load_balancer" {
  value = google_compute_global_forwarding_rule.lb.ip_address
}

output "url_acceso" {
  value = "http://${google_compute_global_forwarding_rule.lb.ip_address}"
}

output "vm_principal_ip_interna" {
  value = google_compute_instance.principal.network_interface[0].network_ip
}

output "vm_contingencia_ip_interna" {
  value = google_compute_instance.contingencia.network_interface[0].network_ip
}
