# ============================================================================
# ПРИМЕР ФАЙЛА ПЕРЕМЕННЫХ (terraform.tfvars)
# Скопируйте: cp terraform.tfvars.example terraform.tfvars
# Заполните своими значениями
# ============================================================================

# ============================================
# ОБЯЗАТЕЛЬНО — ЗАПОЛНИТЬ СВОИМИ ДАННЫМИ
# ============================================
# IAM токен: получить командой: yc iam create-token
yc_token = "y0__xCM-7XeCBjB3RMgwaSy2BYoAquwSXDvvgi-GQ49l4YcKNGl6Puq"

# ID облака: yc resource-manager cloud list
cloud_id = "ao7ogj2njtch465em206"

# ID каталога: yc resource-manager folder list
folder_id = "ao7e12qqe6dl7duvou37"

# SSH публичный ключ (cat ~/.ssh/id_rsa.pub)
#ssh_public_key = "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQC6KVPDssx/GHgP39LgnyZBpBYeZoMPW6LTWNNv7bshxYgXenBGROZGKqU16dildoEyNfBPDoZzhsDhizNeW2pSsPQJMQE9b8CG1IHn+pvt4lJg0exVKPuRMauUB0HptZeo7FuipZSe/ruQRAcUHbUHTahd6hc1Hy7Kn7hwzKkAAx11GaMugrHBk8f/IuPo0GlRMfpvcq4fduocn4NMnOyge9LHDdjgfgAPUmXQO/IC0oOxfoer+sE8FqbscbeJks/Q5OCIKvtNDIoQFblGz48S+vcAEqrG6C794iv3DbbatXGx00jb8GXOOO0DRYFRJyOMJvGkax1Zzrp9HS+leT17"

# ============================================
# ЗОНА И РАЗМЕР КЛАСТЕРА
# ============================================

# Зона доступности (для КЗ единственная зона — kz1-a)
zone = "kz1-a"

# Количество VM в кластере
instance_count = 1

# Префикс имён VM (будут: proxmox-1, proxmox-2, proxmox-3)
instance_name_prefix = "proxmox"

# ============================================
# РЕСУРСЫ VM
# ============================================

# Платформа: standard-v3 — Intel Ice Lake (рекомендуется)
platform_id = "standard-v3"

# vCPU (для Proxmox рекомендуется минимум 4)
cores = 2

# RAM в GB
memory = 2

# Гарантированная доля CPU: 100% preemptible - прерываемая
core_fraction = 50
preemptible = true
# ============================================
# ДИСКИ
# ============================================

# Загрузочный диск (Debian 12)
boot_disk_size = 20
boot_disk_type = "network-ssd"

# ID образа Debian 12 в Yandex Cloud
# Актуальный ID узнать: yc compute image list --folder-id standard-images | grep debian-12
image_id = "fbn41p1bhcig0554vr2c"

# Дополнительный диск (storage для Proxmox/Ceph)
enable_data_disk      = true
data_disk_size        = 10        # GB
data_disk_type        = "network-hdd"
data_disk_name_prefix = "storage"

# ============================================
# СЕТИ
# ============================================

# Подсеть 1: основная (управление, доступ по SSH)
subnet1_name = "proxmox-mgmt"
subnet1_cidr = "10.0.1.0/24"

# Подсеть 2: хранилище / репликация кластера
subnet2_name = "proxmox-storage"
subnet2_cidr = "10.0.2.0/24"

# NAT (публичный IP): true — нужен для SSH из интернета
enable_nat = true

# ============================================
# PROVISIONING (опционально)
# ============================================

# Запускать скрипт после поднятия VM?
#enable_provisioning = true

# Путь к скрипту установки Proxmox
provision_script = "proxmox_install.sh"

# Таймаут скрипта в минутах
provision_timeout = 15

# Пауза перед запуском скрипта (секунды)
wait_before_provision = 30

# ============================================
# МЕТКИ (labels)
# ============================================

labels = {
  project = "proxmox-cluster"
  env     = "production"
  managed = "terraform"
}
