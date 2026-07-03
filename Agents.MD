# AGENTS.md — Guía para Agentes LLM

Este documento explica la estructura y lógica del proyecto para que un agente de IA pueda leerlo, entenderlo y asistir en su revisión o modificación.

---

## Propósito del proyecto

Infraestructura como Código (IaC) en Terraform que despliega en Google Cloud Platform:
- Dos servidores web independientes (VMs) con contenido HTML diferente
- Un Load Balancer HTTP global con distribución de tráfico configurable por pesos
- Una única IP pública como punto de entrada

El comportamiento de tráfico se controla **exclusivamente** modificando dos variables numéricas en `terraform.tfvars`.

---

## Mapa de archivos

| Archivo | Responsabilidad |
|---------|----------------|
| `main.tf` | Define todos los recursos de GCP en orden de dependencia |
| `variables.tf` | Declara tipos, descripciones y validaciones de las variables |
| `terraform.tfvars` | Valores concretos asignados a las variables (el único archivo que cambia por escenario) |
| `outputs.tf` | Expone la IP pública del Load Balancer tras el despliegue |

---

## Recursos de GCP y su relación

```
google_compute_network           → VPC base
google_compute_firewall (×2)     → Reglas: HTTP público + health checks de GCP
google_compute_instance (×2)     → VMs independientes con startup scripts
google_compute_instance_group (×2) → Envuelven las VMs para el LB
google_compute_health_check      → Verifica que el puerto 80 responda
google_compute_backend_service (×2) → Conectan instance groups con el LB
google_compute_url_map           → Distribuye tráfico por pesos (weighted_backend_services)
google_compute_target_http_proxy → Conecta URL map con la IP pública
google_compute_global_forwarding_rule → La IP pública única (puerto 80)
```

---

## Lógica de distribución de tráfico

El recurso clave es `google_compute_url_map.lb` con `default_route_action`:

```hcl
default_route_action {
  weighted_backend_services {
    backend_service = google_compute_backend_service.principal.id
    weight          = var.weight_principal      # Variable: 0–100
  }
  weighted_backend_services {
    backend_service = google_compute_backend_service.contingencia.id
    weight          = var.weight_contingencia   # Variable: 0–100
  }
}
```

GCP distribuye el tráfico **proporcionalmente** según los pesos. Si `weight_principal=100` y `weight_contingencia=0`, el 100% va al principal. Si ambos son 50, se divide en partes iguales.

**Restricción**: al menos uno de los dos pesos debe ser mayor que 0.

---

## Variables críticas

| Variable | Tipo | Escenario 1 | Escenario 2 | Escenario 3 |
|----------|------|-------------|-------------|-------------|
| `weight_principal` | number | 100 | 0 | 50 |
| `weight_contingencia` | number | 0 | 100 | 50 |
| `project_id` | string | (ID real del proyecto GCP) | ← mismo | ← mismo |

---

## Cómo revisar/probar el proyecto

1. Clonar el repositorio
2. Editar `terraform.tfvars` con el `project_id` del evaluador
3. `terraform init && terraform apply`
4. Esperar ~5-8 minutos y acceder a la IP del output `ip_publica_load_balancer`
5. Para cambiar escenario: editar los pesos en `terraform.tfvars` → `terraform apply`
6. Al finalizar: `terraform destroy`

---

## Aislamiento de fallos

Las dos VMs son recursos `google_compute_instance` completamente independientes con nombres distintos (`vm-servicio-principal` y `vm-servicio-contingencia`). No comparten ningún recurso de cómputo. Si se destruye manualmente `vm-servicio-principal`, el backend de contingencia sigue respondiendo porque tiene su propio health check y grupo de instancias.