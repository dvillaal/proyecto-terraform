# Proyecto Terraform — Servicios en la Nube 2026-01

Arquitectura de balanceo de carga con control de tráfico por variables en Google Cloud Platform.

---

## Arquitectura

```
Internet
   │
   ▼
[IP Pública única — Forwarding Rule]
   │
   ▼
[Target HTTP Proxy]
   │
   ▼
[URL Map — distribuye tráfico según pesos]
   │
   ├──(weight_principal)──────► [Backend Service Principal]
   │                                      │
   │                            [Instance Group Principal]
   │                                      │
   │                          [VM: vm-servicio-principal]
   │                        "Bienvenido al Servicio Principal"
   │
   └──(weight_contingencia)──► [Backend Service Contingencia]
                                          │
                                [Instance Group Contingencia]
                                          │
                               [VM: vm-servicio-contingencia]
                              "Error 503 - Sitio en Mantenimiento"
```

---

## Pre-requisitos

1. **Terraform >= 1.3.0** instalado en tu máquina
2. **Google Cloud SDK (`gcloud`)** instalado y autenticado
3. Un **proyecto de GCP** con la API de Compute Engine habilitada

### Instalar y autenticarse con gcloud

```bash
# Instalar Google Cloud SDK: https://cloud.google.com/sdk/docs/install

# Autenticarse
gcloud auth application-default login

# Verificar que funciona
gcloud projects list
```

---

## Configuración inicial (una sola vez)

### 1. Habilitar la API de Compute Engine

En la consola de GCP: **APIs y servicios → Biblioteca → busca "Compute Engine API" → Habilitar**

O por CLI:
```bash
gcloud services enable compute.googleapis.com --project=TU_PROJECT_ID
```

### 2. Editar `terraform.tfvars`

```hcl
project_id = "tu-project-id-real"   # ← este es el único campo obligatorio
```

---

## Despliegue

```bash
# 1. Inicializar Terraform (descarga el provider de GCP)
terraform init

# 2. Ver qué va a crear (opcional pero recomendado)
terraform plan

# 3. Desplegar toda la infraestructura
terraform apply
```

> ⏳ **Espera 5-8 minutos** después del `apply` antes de probar la IP pública.
> El Load Balancer global de GCP necesita ese tiempo para propagarse globalmente.

Al finalizar verás:
```
Outputs:
  ip_publica_load_balancer = "XX.XX.XX.XX"
  url_acceso               = "http://XX.XX.XX.XX"
```

---

## Escenarios de Evaluación

Modifica **únicamente** estas dos líneas en `terraform.tfvars` y ejecuta `terraform apply` para cambiar de escenario:

### Escenario 1 — Producción Activa (100% - 0%)

```hcl
weight_principal    = 100
weight_contingencia = 0
```

**Resultado:** Todas las visitas ven `"Bienvenido al Servicio Principal - Versión Producción"`

![alt text](/images/image.png)

### Escenario 2 — Mantenimiento Total (0% - 100%)

```hcl
weight_principal    = 0
weight_contingencia = 100
```

**Resultado:** Todas las visitas ven `"Error 503 - Sitio en Mantenimiento Programado"`

![alt text](/images/image-1.png)

### Escenario 3 — Balance Equitativo (50% - 50%)

```hcl
weight_principal    = 50
weight_contingencia = 50
```

**Resultado:** Las visitas se distribuyen alternadamente entre ambos servicios.
Para verlo: abre la IP en el navegador y presiona `Ctrl+Shift+R` (recarga forzada) varias veces.

![alt text](/images/image-2.png)
![alt text](/images/image-3.png)

---

## Limpieza (Obligatorio al finalizar)

```bash
terraform destroy
```

Confirma con `yes`. Esto elimina **todos** los recursos y evita cargos adicionales.

---

## Estructura del proyecto

```
proyecto-terraform/
├── main.tf           # Toda la infraestructura (VMs, red, Load Balancer)
├── variables.tf      # Declaración de variables y sus validaciones
├── terraform.tfvars  # ← MODIFICA ESTE ARCHIVO para cambiar escenarios
├── outputs.tf        # Muestra la IP pública al terminar el apply
├── README.md         # Esta guía
└── AGENTS.md         # Guía para LLMs
```