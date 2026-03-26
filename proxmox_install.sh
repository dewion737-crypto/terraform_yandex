#!/bin/bash

echo "=== Начинаем установку Proxmox ==="

# 1. Настройка hostname ДИНАМИЧЕСКИ
sudo hostnamectl set-hostname pve
EXTERNAL_IP=$(curl -4 -s ifconfig.me)
HOSTNAME=$(hostnamectl --static)

echo "IP: ${EXTERNAL_IP}, Hostname: ${HOSTNAME}"

# 2. Удалить старые записи и добавить правильную
sudo sed -i "/${HOSTNAME}/d" /etc/hosts
sudo sed -i "2i ${EXTERNAL_IP} ${HOSTNAME}.example.com ${HOSTNAME}" /etc/hosts

echo "=== /etc/hosts ==="
cat /etc/hosts

# 3. Preseeding для postfix (обход диалога почты)
echo "postfix postfix/main_mailer_type select No configuration" | sudo debconf-set-selections

# 4. Установка в неинтерактивном режиме
export DEBIAN_FRONTEND=noninteractive

# 5. Добавляем репозиторий
echo "deb [arch=amd64] http://download.proxmox.com/debian/pve bookworm pve-no-subscription" | sudo tee /etc/apt/sources.list.d/pve-install-repo.list

# 6. Добавляем ключ
wget https://enterprise.proxmox.com/debian/proxmox-release-bookworm.gpg -O /tmp/proxmox-release-bookworm.gpg
sudo cp /tmp/proxmox-release-bookworm.gpg /etc/apt/trusted.gpg.d/

# 7. Обновляем
sudo apt update


# 8. Устанавливаем БЕЗ диалогов
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y \
  -o Dpkg::Options::="--force-confdef" \
  -o Dpkg::Options::="--force-confold" \
  proxmox-ve postfix open-iscsi chrony

# 9. Удаляем Debian kernel (опционально)
sudo apt remove -y os-prober

# 10. Перезапуск служб (на случай проблем с сертификатами)
sudo systemctl restart pve-cluster
sudo systemctl restart pvedaemon pveproxy

echo "=== Установка завершена ==="
echo "Веб-интерфейс: https://${EXTERNAL_IP}:8006"
echo "Перезагрузите систему: sudo reboot"


