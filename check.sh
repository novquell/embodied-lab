#!/usr/bin/env bash
# 查看服务器上正在运行、可能属于旧部署的程序。只读取信息,不做任何修改。
# 用法:sudo bash check.sh
set -u
[ "$(id -u)" -eq 0 ] || { echo "请用 sudo 运行:sudo bash check.sh"; exit 1; }

unit_of() { # 进程所属的 systemd 服务
  grep -o '[^/]*\.\(service\|scope\)' "/proc/$1/cgroup" 2>/dev/null | tail -1
}

echo "========== 1. 正在监听端口的程序 =========="
ss -ltnpH 2>/dev/null | while read -r _ _ _ addr _ proc; do
  pid=$(printf '%s' "$proc" | grep -o 'pid=[0-9]*' | head -1 | cut -d= -f2)
  [ -n "$pid" ] || continue
  name=$(printf '%s' "$proc" | cut -d'"' -f2)
  printf '%-24s %-16s PID %-8s 所属服务: %s\n' "$addr" "$name" "$pid" "$(unit_of "$pid")"
done | sort -u

echo
echo "========== 2. 运行中的系统服务(已隐藏 Ubuntu 与腾讯云自带组件) =========="
systemctl list-units --type=service --state=running --no-pager --no-legend --plain 2>/dev/null |
  awk '{print $1}' |
  grep -vE '^(systemd-|dbus|cron|ssh|rsyslog|polkit|snapd|udisks2|unattended-upgrades|multipathd|irqbalance|getty@|serial-getty@|qemu-guest-agent|chrony|ntp|networkd-dispatcher|accounts-daemon|ModemManager|packagekit|atd|lvm2|fwupd|apport|upower|thermald|cloud-|containerd|tat_agent|YDService|YDLive|stargate|barad_agent|sgagent|user@|lxcfs|iscsid|open-vm-tools|vgauth|setvtrgb|blk-availability|plymouth|ufw|apparmor|rpcbind|nscd|postfix|wpa_supplicant|NetworkManager|avahi|cups|bluetooth|rtkit|power-profiles|colord|kerneloops|whoopsie|snap\.)' ||
  echo "(没有其他服务)"

echo
echo "========== 3. 用户级服务 =========="
found=""
for dir in /run/user/*; do
  [ -d "$dir" ] || continue
  uid=${dir##*/}
  user=$(id -nu "$uid" 2>/dev/null) || continue
  list=$(sudo -u "$user" XDG_RUNTIME_DIR="$dir" systemctl --user list-units --type=service --state=running \
    --no-pager --no-legend --plain 2>/dev/null | awk '{print $1}' |
    grep -vE '^(dbus|at-spi|gpg-agent|pipewire|wireplumber|pulseaudio|xdg-|gvfs|tracker|evolution|dconf|systemd-)' || true)
  if [ -n "$list" ]; then
    found=1
    printf '%s\n' "$list" | sed "s/^/[$user] /"
  fi
done
[ -n "$found" ] || echo "(没有)"

echo
echo "========== 4. Docker 容器 =========="
if command -v docker >/dev/null 2>&1; then
  docker ps --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' 2>/dev/null || echo "(Docker 未运行)"
else
  echo "(未安装 Docker)"
fi

echo
echo "========== 5. Hermes / PM2 相关进程 =========="
procs=$(ps -eo pid,user,args | grep -iE '[h]ermes|[p]m2' | cut -c1-160)
if [ -n "$procs" ]; then printf '%s\n' "$procs"; else echo "(没有)"; fi

echo
echo "========== 6. Nginx 已启用的站点 =========="
if [ -d /etc/nginx ]; then
  ls -1 /etc/nginx/sites-enabled/ 2>/dev/null | sed 's#^#/etc/nginx/sites-enabled/#'
  ls -1 /etc/nginx/conf.d/*.conf 2>/dev/null
  true
else
  echo "(未安装 Nginx)"
fi
