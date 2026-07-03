variable "project_id" {
  type = string
}

variable "region" {
  type    = string
  default = "us-central1"
}

variable "zone" {
  type    = string
  default = "us-central1-a"
}

variable "weight_principal" {
  type    = number
  default = 100
}

variable "weight_contingencia" {
  type    = number
  default = 0
}
