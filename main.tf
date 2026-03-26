# ============================================================================
# TERRAFORM ДЛЯ YANDEX CLOUD KZ
# Кластер Proxmox: 3 ВМ, 2 внутренних сети (VPC subnet), приcоединяемый диск
# ОС: Debian 12
# Всё настраивается через terraform.tfvars — этот файл НЕ ТРОГАТЬ!
# ============================================================================

terraform {
  required_version = ">= 1.0"
  required_providers {
    yandex = {
      source  = "yandex-cloud/yandex"
      version = "~> 0.129"
    }
  }
}

provider "yandex" {
  token     = var.yc_token
  cloud_id  = var.cloud_id
  folder_id = var.folder_id
  zone      = var.zone
  # ОБЯЗАТЕЛЬНО для Yandex Cloud KZ — отдельный endpoint!
  endpoint  = "api.yandexcloud.kz:443"
}

# ============================================================================
# ПЕРЕМЕННЫЕ (настраиваются в terraform.tfvars)
# ============================================================================

variable "yc_token" {
  description = "IAM токен Yandex Cloud (yc iam create-token)"
  type        = string
  sensitive   = true
}

variable "cloud_id" {
  description = "ID облака Yandex Cloud"
  type        = string
}

variable "folder_id" {
  description = "ID каталога (folder) в Yandex Cloud"
  type        = string
}

variable "zone" {
  description = "Зона доступности KZ: kz1-a"
  type        = string
  default     = "kz1-a"
}

variable "instance_count" {
  description = "Количество VM для создания"
  type        = number
  default     = 3
}

variable "instance_name_prefix" {
  description = "Префикс имени VM (будет: prefix-1, prefix-2...)"
  type        = string
  default     = "proxmox"
}

variable "platform_id" {
  description = "Платформа: standard-v1, standard-v2, standard-v3"
  type        = string
  default     = "standard-v3"
}

variable "cores" {
  description = "Количество vCPU"
  type        = number
  default     = 4
}

variable "memory" {
  description = "Оперативная память в GB"
  type        = number
  default     = 8
}

variable "core_fraction" {
  description = "Гарантированная доля vCPU (%): 20, 50, 100"
  type        = number
  default     = 100
}

variable "boot_disk_size" {
  description = "Размер загрузочного диска в GB"
  type        = number
  default     = 50
}

variable "boot_disk_type" {
  description = "Тип загрузочного диска: network-ssd, network-hdd, network-ssd-nonreplicated"
  type        = string
  default     = "network-ssd"
}

# Debian 12 image_id — стандартный образ Yandex Cloud
# Актуальный ID: yc compute image list --folder-id standard-images | grep debian-12
variable "image_id" {
  description = "ID образа ОС. Debian 12: fd8lmueoqum1pce0rfq5 (уточнить через YC CLI)"
  type        = string
  default     = "fd8lmueoqum1pce0rfq5"
}

# === СЕТЬ 1 (основная — внутренняя) ===
variable "subnet1_cidr" {
  description = "CIDR первой внутренней подсети (например: 10.0.1.0/24)"
  type        = string
  default     = "10.0.1.0/24"
}

variable "subnet1_name" {
  description = "Имя первой внутренней подсети"
  type        = string
  default     = "proxmox-net1"
}

# === СЕТЬ 2 (хранилище / репликация) ===
variable "subnet2_cidr" {
  description = "CIDR второй внутренней подсети (например: 10.0.2.0/24)"
  type        = string
  default     = "10.0.2.0/24"
}

variable "subnet2_name" {
  description = "Имя второй внутренней подсети"
  type        = string
  default     = "proxmox-net2"
}

# === ДОПОЛНИТЕЛЬНЫЙ ДИСК ===
variable "enable_data_disk" {
  description = "Создать и прицепить дополнительный диск к каждой VM"
  type        = bool
  default     = true
}

variable "data_disk_size" {
  description = "Размер дополнительного диска в GB"
  type        = number
  default     = 100
}

variable "data_disk_type" {
  description = "Тип дополнительного диска: network-ssd, network-hdd"
  type        = string
  default     = "network-hdd"
}

variable "data_disk_name_prefix" {
  description = "Префикс имени дополнительного диска"
  type        = string
  default     = "data"
}

# === NAT (публичный IP) ===
variable "enable_nat" {
  description = "Выдать публичный IP через NAT (нужен для SSH извне)"
  type        = bool
  default     = true
}

# === ПРЕРЫВАЕМАЯ ВМ ===
variable "preemptible" {
  description = "Прерываемая ВМ (дешевле, может быть остановлена Яндексом)"
  type        = bool
  default     = false
}

# === PROVISIONING ===
variable "enable_provisioning" {
  description = "Запустить provision-скрипт после создания VM"
  type        = bool
  default     = false
}

variable "provision_script" {
  description = "Путь к локальному bash-скрипту"
  type        = string
  default     = "provision.sh"
}

variable "provision_timeout" {
  description = "Таймаут провизионирования в минутах"
  type        = number
  default     = 15
}

variable "wait_before_provision" {
  description = "Ожидание перед запуском скрипта (секунды)"
  type        = number
  default     = 30
}

# === МЕТКИ ===
variable "labels" {
  description = "Метки (labels) для ресурсов"
  type        = map(string)
  default = {
    project = "proxmox"
    env     = "production"
    managed = "terraform"
  }
}

# ============================================================================
# VPC СЕТЬ (одна общая сеть — два субнета)
# ============================================================================

resource "yandex_vpc_network" "main" {
  name   = "${var.instance_name_prefix}-network"
  labels = var.labels
}

# --- Подсеть 1: основная / управление ---
resource "yandex_vpc_subnet" "subnet1" {
  name           = var.subnet1_name
  zone           = var.zone
  network_id     = yandex_vpc_network.main.id
  v4_cidr_blocks = [var.subnet1_cidr]
  labels         = var.labels
}

# --- Подсеть 2: хранилище / репликация ---
resource "yandex_vpc_subnet" "subnet2" {
  name           = var.subnet2_name
  zone           = var.zone
  network_id     = yandex_vpc_network.main.id
  v4_cidr_blocks = [var.subnet2_cidr]
  labels         = var.labels
}

# ============================================================================
# ДОПОЛНИТЕЛЬНЫЕ ДИСКИ (data disk на каждую VM)
# ============================================================================

resource "yandex_compute_disk" "data" {
  count = var.enable_data_disk ? var.instance_count : 0

  name   = "${var.data_disk_name_prefix}-${var.instance_name_prefix}-${count.index + 1}"
  type   = var.data_disk_type
  zone   = var.zone
  size   = var.data_disk_size
  labels = merge(var.labels, { disk_index = tostring(count.index + 1) })
}

# ============================================================================
# ВИРТУАЛЬНЫЕ МАШИНЫ (Compute Instance)
# ============================================================================

resource "yandex_compute_instance" "vm" {
  count = var.instance_count

  name        = "${var.instance_name_prefix}-${count.index + 1}"
  hostname    = "${var.instance_name_prefix}-${count.index + 1}"
  platform_id = var.platform_id
  zone        = var.zone
  labels      = merge(var.labels, { vm_index = tostring(count.index + 1) })

  allow_stopping_for_update = true

  resources {
    cores         = var.cores
    memory        = var.memory
    core_fraction = var.core_fraction
  }

  scheduling_policy {
    preemptible = var.preemptible
  }

  # --- Загрузочный диск (Debian 12) ---
  boot_disk {
    initialize_params {
      image_id = var.image_id
      size     = var.boot_disk_size
      type     = var.boot_disk_type
      name     = "boot-${var.instance_name_prefix}-${count.index + 1}"
    }
  }

  # --- Дополнительный диск (если включён) ---
  dynamic "secondary_disk" {
    for_each = var.enable_data_disk ? [1] : []
    content {
      disk_id     = yandex_compute_disk.data[count.index].id
      auto_delete = false          # НЕ удалять диск при удалении VM
      mode        = "READ_WRITE"
      device_name = "data-disk"
    }
  }

  # --- Интерфейс 1: подсеть 1 + NAT (публичный IP) ---
  network_interface {
    subnet_id = yandex_vpc_subnet.subnet1.id
    nat       = var.enable_nat
  }

  # --- Интерфейс 2: подсеть 2 (только внутренний IP) ---
  network_interface {
    subnet_id = yandex_vpc_subnet.subnet2.id
    nat       = false
  }

metadata = {
  ssh-keys = "debian:ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQC6KVPDssx/GHgP39LgnyZBpBYeZoMPW6LTWNNv7bshxYgXenBGROZGKqU16dildoEyNfBPDoZzhsDhizNeW2pSsPQJMQE9b8CG1IHn+pvt4lJg0exVKPuRMauUB0HptZeo7FuipZSe/ruQRAcUHbUHTahd6hc1Hy7Kn7hwzKkAAx11GaMugrHBk8f/IuPo0GlRMfpvcq4fduocn4NMnOyge9LHDdjgfgAPUmXQO/IC0oOxfoer+sE8FqbscbeJks/Q5OCIKvtNDIoQFblGz48S+vcAEqrG6C794iv3DbbatXGx00jb8GXOOO0DRYFRJyOMJvGkax1Zzrp9HS+leT17"
  user-data = <<-EOF
    #cloud-config
    users:
      - name: root
        sudo: 'ALL=(ALL) NOPASSWD:ALL'
        ssh_authorized_keys:
          - ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQC6KVPDssx/GHgP39LgnyZBpBYeZoMPW6LTWNNv7bshxYgXenBGROZGKqU16dildoEyNfBPDoZzhsDhizNeW2pSsPQJMQE9b8CG1IHn+pvt4lJg0exVKPuRMauUB0HptZeo7FuipZSe/ruQRAcUHbUHTahd6hc1Hy7Kn7hwzKkAAx11GaMugrHBk8f/IuPo0GlRMfpvcq4fduocn4NMnOyge9LHDdjgfgAPUmXQO/IC0oOxfoer+sE8FqbscbeJks/Q5OCIKvtNDIoQFblGz48S+vcAEqrG6C794iv3DbbatXGx00jb8GXOOO0DRYFRJyOMJvGkax1Zzrp9HS+leT17
      - name: user1
        shell: /bin/bash
        sudo: 'ALL=(ALL) NOPASSWD:ALL'
        lock_passwd: false
        passwd: "$6$D1z8VwvR6i4X8qCh$.rJqk65wenwwuUEYcKK0j0/ZgQUsCsLB19yWXc/aOCcVbiPq8X8qjuHmFi4TgnprPDnwvWqEEp7TMbwYmeXA60"
        ssh_authorized_keys:
          - ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQC6KVPDssx/GHgP39LgnyZBpBYeZoMPW6LTWNNv7bshxYgXenBGROZGKqU16dildoEyNfBPDoZzhsDhizNeW2pSsPQJMQE9b8CG1IHn+pvt4lJg0exVKPuRMauUB0HptZeo7FuipZSe/ruQRAcUHbUHTahd6hc1Hy7Kn7hwzKkAAx11GaMugrHBk8f/IuPo0GlRMfpvcq4fduocn4NMnOyge9LHDdjgfgAPUmXQO/IC0oOxfoer+sE8FqbscbeJks/Q5OCIKvtNDIoQFblGz48S+vcAEqrG6C794iv3DbbatXGx00jb8GXOOO0DRYFRJyOMJvGkax1Zzrp9HS+leT17
      - name: user2
        shell: /bin/bash
        sudo: 'ALL=(ALL) NOPASSWD:ALL'
        lock_passwd: false
        passwd: "$6$D1z8VwvR6i4X8qCh$.rJqk65wenwwuUEYcKK0j0/ZgQUsCsLB19yWXc/aOCcVbiPq8X8qjuHmFi4TgnprPDnwvWqEEp7TMbwYmeXA60"
        ssh_authorized_keys:
          - ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQC6KVPDssx/GHgP39LgnyZBpBYeZoMPW6LTWNNv7bshxYgXenBGROZGKqU16dildoEyNfBPDoZzhsDhizNeW2pSsPQJMQE9b8CG1IHn+pvt4lJg0exVKPuRMauUB0HptZeo7FuipZSe/ruQRAcUHbUHTahd6hc1Hy7Kn7hwzKkAAx11GaMugrHBk8f/IuPo0GlRMfpvcq4fduocn4NMnOyge9LHDdjgfgAPUmXQO/IC0oOxfoer+sE8FqbscbeJks/Q5OCIKvtNDIoQFblGz48S+vcAEqrG6C794iv3DbbatXGx00jb8GXOOO0DRYFRJyOMJvGkax1Zzrp9HS+leT17
    # Пароль не просрочен — не просит сменить при первом входе
    chpasswd:
      expire: false
    # Разрешает вход по паролю через SSH (по умолчанию только по ключу)
    ssh_pwauth: true
    runcmd:
      # Убирает жёстко прописанный PasswordAuthentication no в основном конфиге
      # который перекрывает sshd_config.d/*, где cloud-init уже выставил yes
      - sed -i 's/^PasswordAuthentication no/PasswordAuthentication yes/' /etc/ssh/sshd_config
      # Перезапускает SSH чтобы изменения вступили в силу
      - systemctl restart ssh
  EOF
}
  depends_on = [
    yandex_compute_disk.data,
    yandex_vpc_subnet.subnet1,
    yandex_vpc_subnet.subnet2,
  ]
}

# ============================================================================
# PROVISIONING (запуск скрипта через SSH)
# ============================================================================

resource "null_resource" "provision" {
  count = var.enable_provisioning ? var.instance_count : 0

  triggers = {
    instance_id = yandex_compute_instance.vm[count.index].id
    script_hash = filemd5(var.provision_script)
  }

  provisioner "local-exec" {
    command = "sleep ${var.wait_before_provision}"
  }

  provisioner "file" {
    source      = var.provision_script
    destination = "/tmp/provision.sh"

    connection {
      type        = "ssh"
      user        = "debian"
      private_key = file("~/.ssh/terraform_key")
      host        = yandex_compute_instance.vm[count.index].network_interface[0].nat_ip_address
      timeout     = "5m"
    }
  }

  provisioner "remote-exec" {
    inline = [
      "echo '========================================='",
      "echo 'Starting provisioning: ${yandex_compute_instance.vm[count.index].name}'",
      "echo 'IP: ${yandex_compute_instance.vm[count.index].network_interface[0].nat_ip_address}'",
      "echo 'Time: '$(date)",
      "echo '========================================='",
      "chmod +x /tmp/provision.sh",
      "sudo /tmp/provision.sh 2>&1 | sudo tee /root/provision.log",
      "echo '========================================='",
      "echo 'Provisioning completed!'",
      "echo '========================================='",
      "grep -i error /root/provision.log || echo 'No errors found'",
      "grep -i warning /root/provision.log || echo 'No warnings found'",
    ]

    connection {
      type        = "ssh"
      user        = "debian"
      private_key = file("~/.ssh/terraform_key")
      host        = yandex_compute_instance.vm[count.index].network_interface[0].nat_ip_address
      timeout     = "${var.provision_timeout}m"
    }
  }

  depends_on = [yandex_compute_instance.vm]
}

# ============================================================================
# OUTPUTS
# ============================================================================

output "summary" {
  description = "Сводка по инфраструктуре"
  value = {
    total_vms      = var.instance_count
    zone           = var.zone
    platform       = var.platform_id
    cores_per_vm   = var.cores
    memory_per_vm  = "${var.memory} GB"
    boot_disk_size = "${var.boot_disk_size} GB"
    data_disk_size = var.enable_data_disk ? "${var.data_disk_size} GB" : "disabled"
    subnet1_cidr   = var.subnet1_cidr
    subnet2_cidr   = var.subnet2_cidr
    nat_enabled    = var.enable_nat
    preemptible    = var.preemptible
  }
}

output "instances" {
  description = "Полная информация о VM"
  value = {
    for vm in yandex_compute_instance.vm : vm.name => {
      id              = vm.id
      fqdn            = vm.fqdn
      public_ip       = vm.network_interface[0].nat_ip_address
      private_ip_net1 = vm.network_interface[0].ip_address
      private_ip_net2 = vm.network_interface[1].ip_address
    }
  }
}

output "public_ips" {
  description = "Публичные IP адреса VM"
  value       = [for vm in yandex_compute_instance.vm : vm.network_interface[0].nat_ip_address]
}

output "private_ips_net1" {
  description = "Приватные IP (subnet1 — основная сеть)"
  value       = [for vm in yandex_compute_instance.vm : vm.network_interface[0].ip_address]
}

output "private_ips_net2" {
  description = "Приватные IP (subnet2 — сеть хранилища)"
  value       = [for vm in yandex_compute_instance.vm : vm.network_interface[1].ip_address]
}

output "data_disks" {
  description = "Информация о дополнительных дисках"
  value = var.enable_data_disk ? {
    for idx, disk in yandex_compute_disk.data : disk.name => {
      id          = disk.id
      size_gb     = disk.size
      type        = disk.type
      attached_to = yandex_compute_instance.vm[idx].name
    }
  } : {}
}

output "ssh_commands" {
  description = "SSH команды для подключения"
  value = [
    for vm in yandex_compute_instance.vm :
    "ssh debian@${vm.network_interface[0].nat_ip_address} -i ~/.ssh/terraform_key"
  ]
}

output "ssh_config" {
  description = "Конфиг для ~/.ssh/config"
  value = join("\n\n", [
    for vm in yandex_compute_instance.vm :
    <<-EOT
    Host ${vm.name}
        HostName ${vm.network_interface[0].nat_ip_address}
        User debian
        IdentityFile ~/.ssh/terraform_key
    EOT
  ])
}

output "ansible_inventory" {
  description = "Ansible inventory"
  value = join("\n", concat(
    ["[proxmox_cluster]"],
    [
      for vm in yandex_compute_instance.vm :
      "${vm.name} ansible_host=${vm.network_interface[0].nat_ip_address} ansible_user=debian"
    ]
  ))
}

# ============================================================================
# LOCALS
# ============================================================================

locals {
  timestamp   = formatdate("YYYY-MM-DD-hhmm", timestamp())
  environment = terraform.workspace == "default" ? "production" : terraform.workspace
}
