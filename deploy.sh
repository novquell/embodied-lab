#!/usr/bin/env bash
# 部署「具身智能交互实验室」:用 Nginx 在 80 端口提供这个静态网站。
# 用法(在解压出来的 embodied-lab 目录里运行):sudo bash deploy.sh
#
# 脚本依次:
#   1. 确认 80 端口没有被 Nginx 以外的程序占用(被占用时停下并说明是谁)
#   2. 没有 Nginx 时自动安装
#   3. 把 site/ 发布到 /var/www/embodied-lab,上一版保留为 /var/www/embodied-lab.prev
#   4. 停用 Nginx 里其他监听 80 端口的站点配置(移到备份目录,可以恢复)
#   5. 启用本站配置,检查通过后重新加载 Nginx,并在服务器本机验证
set -euo pipefail

APP=embodied-lab
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$HERE/site"
WEB_ROOT="/var/www/$APP"
BACKUP="/etc/nginx/$APP-backup/$(date +%Y%m%d-%H%M%S)"

info() { printf '\n\033[36m==>\033[0m %s\n' "$*"; }
note() { printf '\033[33m[注意]\033[0m %s\n' "$*"; }
die() {
  printf '\n\033[31m[未完成]\033[0m %s\n' "$*" >&2
  exit 1
}

[ "$(id -u)" -eq 0 ] || die "请用 sudo 运行:sudo bash deploy.sh"
[ -f "$SRC/index.html" ] || die "找不到 $SRC/index.html。请先进入解压出来的 embodied-lab 目录再运行。"
[ -f "$HERE/nginx-site.conf" ] || die "找不到 $HERE/nginx-site.conf。"

# ---------------------------------------------------------------- 1. 80 端口
info "检查 80 端口"
holders="$(ss -ltnpH '( sport = :80 )' 2>/dev/null | grep -o '"[^"]*",pid=[0-9]*' | sort -u || true)"
for entry in $holders; do
  name="${entry#\"}"
  name="${name%%\"*}"
  pid="${entry##*=}"
  # 系统自带的 nginx 服务可以直接接管
  if [ "$name" = "nginx" ] && grep -q '/nginx\.service' "/proc/$pid/cgroup" 2>/dev/null; then
    continue
  fi
  unit="$(grep -o '[^/]*\.\(service\|scope\)' "/proc/$pid/cgroup" 2>/dev/null | tail -1 || true)"
  die "80 端口正被「$name」占用(PID $pid,所属服务:${unit:-未知})。请先停掉它,再重新运行本脚本。"
done
echo "80 端口可以使用。"

# ---------------------------------------------------------------- 2. Nginx
if ! command -v nginx >/dev/null 2>&1; then
  info "安装 Nginx(第一次需要一两分钟)"
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -y
  apt-get install -y nginx
fi
if ! command -v curl >/dev/null 2>&1; then
  apt-get update -y
  apt-get install -y curl
fi

# ---------------------------------------------------------------- 3. 网站文件
info "发布网站文件到 $WEB_ROOT"
rm -rf "$WEB_ROOT.new"
mkdir -p "$WEB_ROOT.new"
cp -a "$SRC/." "$WEB_ROOT.new/"
chown -R root:root "$WEB_ROOT.new"
find "$WEB_ROOT.new" -type d -exec chmod 755 {} +
find "$WEB_ROOT.new" -type f -exec chmod 644 {} +
if [ -d "$WEB_ROOT" ]; then
  rm -rf "$WEB_ROOT.prev"
  mv "$WEB_ROOT" "$WEB_ROOT.prev"
  echo "上一版网站保留在 $WEB_ROOT.prev"
fi
mv "$WEB_ROOT.new" "$WEB_ROOT"

# ---------------------------------------------------------------- 4. 站点配置
if grep -qE '^[[:space:]]*include[[:space:]]+/etc/nginx/sites-enabled/' /etc/nginx/nginx.conf; then
  CONF="/etc/nginx/sites-available/$APP"
  LINK="/etc/nginx/sites-enabled/$APP"
else
  CONF="/etc/nginx/conf.d/$APP.conf"
  LINK=""
fi

info "停用其他占用 80 端口的 Nginx 站点"
MOVED=()
for f in /etc/nginx/sites-enabled/* /etc/nginx/conf.d/*.conf; do
  [ -e "$f" ] || continue
  if [ "$f" = "$LINK" ] || [ "$f" = "$CONF" ]; then continue; fi
  grep -qE '^[[:space:]]*server[[:space:]]*\{' "$f" || continue
  # 显式监听 80,或者没写 listen(Nginx 默认就是 80)
  if grep -qE '^[[:space:]]*listen[[:space:]]+([^;]*:)?80([^0-9]|$)' "$f" ||
    ! grep -qE '^[[:space:]]*listen[[:space:]]' "$f"; then
    mkdir -p "$BACKUP"
    mv "$f" "$BACKUP/"
    MOVED+=("$f")
    note "已停用 $f"
  fi
done
[ "${#MOVED[@]}" -gt 0 ] || echo "没有需要停用的站点。"

PREV_CONF=""
if [ -f "$CONF" ]; then
  mkdir -p "$BACKUP"
  cp -a "$CONF" "$BACKUP/$APP.conf.prev"
  PREV_CONF="$BACKUP/$APP.conf.prev"
fi

restore() {
  if [ -n "$PREV_CONF" ]; then
    cp -a "$PREV_CONF" "$CONF"
  else
    rm -f "$CONF"
    if [ -n "$LINK" ]; then rm -f "$LINK"; fi
  fi
  local f
  for f in "${MOVED[@]}"; do
    mv "$BACKUP/$(basename "$f")" "$f"
  done
}

info "写入站点配置 $CONF"
cp "$HERE/nginx-site.conf" "$CONF"
if [ ! -e /proc/net/if_inet6 ]; then
  sed -i '/listen \[::\]:80/d' "$CONF" # 服务器没有启用 IPv6
fi
if [ -n "$LINK" ]; then ln -sfn "$CONF" "$LINK"; fi

info "检查 Nginx 配置"
if ! nginx -t; then
  restore
  die "Nginx 配置检查没有通过(报错见上方)。已恢复原来的配置,网站没有切换。"
fi

systemctl enable nginx >/dev/null 2>&1 || true
if systemctl is-active --quiet nginx; then
  systemctl reload nginx
else
  systemctl start nginx || die "Nginx 启动失败,请运行 sudo systemctl status nginx 查看原因。"
fi

# ---------------------------------------------------------------- 5. 验证
info "在服务器本机验证"
ASSET="$(grep -o 'assets/index-[A-Za-z0-9_-]*\.js' "$WEB_ROOT/index.html" | head -1 || true)"
[ -n "$ASSET" ] || die "网站文件不完整:index.html 里找不到脚本文件。"
ok=""
for _ in 1 2 3 4 5; do
  page="$(curl -fsS --max-time 5 http://127.0.0.1/ 2>/dev/null || true)"
  if [[ "$page" == *"$ASSET"* ]] && curl -fsS --max-time 10 -o /dev/null "http://127.0.0.1/$ASSET"; then
    ok=1
    break
  fi
  sleep 1
done
[ -n "$ok" ] || die "本机访问 http://127.0.0.1/ 没有得到新网站。请运行 sudo bash check.sh,看 80 端口由谁在处理。"
echo "本机访问正常。"

IP="$(curl -fsS --max-time 2 http://metadata.tencentyun.com/latest/meta-data/public-ipv4 2>/dev/null || true)"
[[ "$IP" =~ ^[0-9]+(\.[0-9]+){3}$ ]] || IP=""

printf '\n\033[32m部署完成。\033[0m\n'
echo "在浏览器打开:http://${IP:-服务器公网IP}/"
cat <<EOF

如果浏览器打不开,请在腾讯云控制台为这台服务器放通 TCP 80 端口:
  轻量应用服务器:实例详情 → 防火墙 → 添加规则(HTTP,TCP 80)
  云服务器 CVM:  安全组 → 入站规则 → 放通 TCP 80

需要回滚时:
  上一版网站文件在 $WEB_ROOT.prev(第一次部署没有)
EOF
if [ "${#MOVED[@]}" -gt 0 ]; then
  echo "  被停用的 Nginx 站点配置在 $BACKUP,移回原目录后运行 sudo systemctl reload nginx 即可恢复"
fi
