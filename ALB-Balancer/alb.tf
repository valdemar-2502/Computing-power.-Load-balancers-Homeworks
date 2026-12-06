
resource "yandex_alb_http_router" "alb-router" {
  name = "lamp-alb-router"
}


resource "yandex_alb_backend_group" "alb-bg" {
  name = "lamp-alb-bg"

  http_backend {
    name             = "lamp-backend"
    weight           = 1
    port             = 80
    target_group_ids = [one(yandex_compute_instance_group.lamp-group.application_load_balancer).target_group_id]

    healthcheck {
      timeout             = "10s"
      interval            = "5s"
      healthy_threshold   = 2
      unhealthy_threshold = 2
      http_healthcheck {
        path = "/"
      }
    }
  }
}


resource "yandex_alb_virtual_host" "alb-vh" {
  name           = "lamp-vh"
  http_router_id = yandex_alb_http_router.alb-router.id

  authority = ["*"]

  route {
    name = "default-route"
    http_route {
      http_match {
        path {
          prefix = "/"
        }
      }
      http_route_action {
        backend_group_id = yandex_alb_backend_group.alb-bg.id
      }
    }
  }
}


resource "yandex_alb_load_balancer" "alb" {
  name       = "lamp-alb"
  network_id = yandex_vpc_network.vpc.id

  security_group_ids = [yandex_vpc_security_group.alb-sg.id]

  allocation_policy {
    location {
      zone_id   = "ru-central1-a"
      subnet_id = yandex_vpc_subnet.public.id
    }
  }

  listener {
    name = "alb-http-listener"
    endpoint {
      address {
        external_ipv4_address {}
      }
      ports = [80]
    }
    http {
      handler {
        http_router_id = yandex_alb_http_router.alb-router.id
      }
    }
  }
}


output "alb_public_ip" {
  value = one(one(yandex_alb_load_balancer.alb.listener).endpoint).address[0].external_ipv4_address[0].address
}
