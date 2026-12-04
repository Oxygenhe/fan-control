#!/bin/sh
# fan-control 安装脚本（Debian / Ubuntu）
# 用法：sudo ./install.sh
set -eu

BIN_DIR=/usr/local/bin
SVC_DIR=/etc/systemd/system
SYSTEMD_UNIT=fan-curve.service

echo "==> 复制程序到 $BIN_DIR"
install -m 755 src/fan-curve   "$BIN_DIR/fan-curve"
install -m 755 src/fan-control "$BIN_DIR/fan-control"

echo "==> 安装 systemd 单元"
install -m 644 "src/systemd/$SYSTEMD_UNIT" "$SVC_DIR/$SYSTEMD_UNIT"

echo "==> 配置控制 socket 访问组"
group=
if [ -n "${SUDO_USER:-}" ] && [ "$SUDO_USER" != "root" ]; then
    group=$(id -g "$SUDO_USER" 2>/dev/null || echo 1000)
    echo "GROUP=$group" > /etc/default/fan-curve
    echo "    控制 socket 对 uid=$group 的用户开放"
fi

echo "==> 刷新 systemd 并启动守护进程"
systemctl daemon-reload
systemctl enable --now "$SYSTEMD_UNIT"
systemctl is-active "$SYSTEMD_UNIT"

echo
echo "==> 完成。启动图形界面："
echo "    fan-control"
echo
echo "    图标 / 桌面入口（可选）："
echo "    sudo install -Dm644 src/fan-control.svg /usr/share/icons/hicolor/scalable/apps/fan-control.svg"
echo "    sudo install -m644 src/fan-control.desktop /usr/share/applications/fan-control.desktop"
echo "    sudo gtk-update-icon-cache -f -t /usr/share/icons/hicolor"
echo "    sudo update-desktop-database /usr/share/applications"
