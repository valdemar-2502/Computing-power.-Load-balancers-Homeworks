resource "yandex_storage_bucket" "bucket" {
  bucket    = "kadancev-hw-bucket-2026"
  folder_id = var.folder_id


  anonymous_access_flags {
    read = true
    list = false
  }
}


resource "yandex_storage_object" "image" {
  bucket       = yandex_storage_bucket.bucket.bucket
  key          = "image.png"
  source       = "image.png"
  content_type = "image/png"
  acl          = "public-read"
}



resource "yandex_compute_instance_group" "lamp-group" {
  name      = "lamp-ig"
  folder_id = var.folder_id

 
  service_account_id = "****"


  max_checking_health_duration = 300

 
  depends_on = [yandex_storage_object.image]


  health_check {
    interval            = 15
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 5

    http_options {
      port = 80
      path = "/"
    }
  }

  scale_policy {
    fixed_scale {
      size = 3
    }
  }

  allocation_policy {
    zones = ["ru-central1-a"]
  }

  instance_template {
    platform_id = "standard-v3"

    resources {
      cores         = 2
      memory        = 1
      core_fraction = 20
    }

    boot_disk {
      initialize_params {
        image_id = "****" 
        size     = 10
      }
    }

    network_interface {
      network_id = yandex_vpc_network.vpc.id
      subnet_ids = [yandex_vpc_subnet.public.id]
      nat        = true
    }

    metadata = {
      ssh-keys  = "ubuntu:${file(var.ssh_key_path)}"
      user-data = <<-EOF
#cloud-config
write_files:
  - path: /var/www/html/index.html
    content: |
      <html>
        <head>
          <meta charset="utf-8">
          <title>HW Balancer</title>
        </head>
        <body>
          <h1>Hello from Yandex Cloud!</h1>
          <p>This VM is part of an Instance Group.</p>
          <img src="https://${yandex_storage_bucket.bucket.bucket}.storage.yandexcloud.net/${yandex_storage_object.image.key}" alt="My Image">
        </body>
      </html>
runcmd:
  - systemctl restart apache2
      EOF
    }
  }

  deploy_policy {
    max_unavailable = 1
    max_expansion   = 0
  }

 
  load_balancer {
    target_group_name = "lamp-tg"
  }
}



resource "yandex_lb_network_load_balancer" "nlb" {
  name      = "lamp-nlb"
  folder_id = var.folder_id

  listener {
    name = "http-listener"
    port = 80

    external_address_spec {
      ip_version = "ipv4"
    }
  }

  attached_target_group {
    target_group_id = yandex_compute_instance_group.lamp-group.load_balancer[0].target_group_id

    healthcheck {
      name                = "http-check"
      interval            = 2
      timeout             = 1
      unhealthy_threshold = 2
      healthy_threshold   = 5

      http_options {
        port = 80
        path = "/"
      }
    }
  }
}



output "nlb_public_ip" {
  value = one(one(yandex_lb_network_load_balancer.nlb.listener).external_address_spec).address
}

output "bucket_url" {
  value = "https://${yandex_storage_bucket.bucket.bucket}.storage.yandexcloud.net/${yandex_storage_object.image.key}"
}
