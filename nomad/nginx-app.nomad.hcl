variable "tag" {
  type = string
  validation {
    condition     = var.tag != "latest" && var.tag != ""
    error_message = "Use the full published commit SHA."
  }
}

job "nginx-app" {
  datacenters = ["dc1"]
  type        = "service"
  group "web" {
    count = 1
    network {
      port "http" {
        to = 8080
      }
    }
    update {
      max_parallel     = 1
      min_healthy_time = "10s"
      healthy_deadline = "2m"
      auto_revert      = true
    }
    restart {
      attempts = 2
      interval = "5m"
      delay    = "10s"
      mode     = "fail"
    }
    reschedule {
      attempts       = 2
      interval       = "15m"
      delay          = "30s"
      delay_function = "constant"
      unlimited      = false
    }
    service {
      provider = "consul"
      name     = "nginx-app"
      port     = "http"
      check {
        type     = "http"
        path     = "/healthz"
        interval = "10s"
        timeout  = "2s"
      }
    }
    task "nginx" {
      driver = "docker"
      config {
        image = "ghcr.io/darshan2456/devops-intern-final:${var.tag}"
        ports = ["http"]
        labels = {
          service = "nginx-app"
        }
      }
      resources {
        cpu    = 100
        memory = 64
      }
    }
  }
}
