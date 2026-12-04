# Fan Control for Dell G3 3590

针对 Dell G3 3590（以及暴露 `alienware_wmi` AWCC 接口的 Dell G 系列 / Alienware 笔记本）的风扇控制应用。提供温度监控、自动风扇曲线与手动控速。

通过 `alienware_wmi` 内核驱动的 `fan*_boost`（0–100）接口控制风扇。**不写 SMM、不碰 EC、不使用非白名单的 dell-smm-hwmon 驱动**——只通过 BIOS 中介的“加力”旋钮调速，硬件过热保护始终生效，且永远不会让机器比固件自身的曲线更安静。

## 特性

- 🖥️ GTK4 图形界面，普通用户运行，无需提权
- 🌡️ 实时监控 CPU / GPU 温度与两个风扇转速
- 📈 可拖拽的风扇曲线编辑器（横轴温度、纵轴加力强度）
- 🎚️ 三个预设：静音 / 平衡 / 性能
- ✋ 手动模式（0–100），带防抖
- ⚙️ 温度指数平滑 + 死区 + 降速限幅，抑制 turbo 尖峰引起的风扇抖动
- 🔒 高温保护：≥92°C 直接拉满；温度连续 60 秒不可读则拉满
- 💾 配置持久化，守护进程开机自启

## 架构

```
┌────────────────────┐   socket    ┌───────────────────┐   sysfs    ┌─────────────────┐
│  fan-control (GUI) │ ───────────▶ │  fan-curve (daemon)│ ─────────▶ │ alienware_wmi    │
│  GTK4 · 普通用户    │  control.sock │  root · systemd    │  fanN_boost│  /sys/class/hwmon│
└────────────────────┘              └───────────────────┘            └─────────────────┘
```

- **GUI**（`fan-control`）以普通用户运行，通过 Unix socket（`/run/fan-curve/control.sock`）向守护进程下发指令，**自身不写任何 sysfs 节点**。
- **守护进程**（`fan-curve`）以 root 运行，读写 `fan*_boost`，根据 `coretemp`（CPU）和 `alienware_wmi/temp2`（GPU）温度按曲线调速。
- GUI 退出不影响守护进程，风扇曲线继续工作。

## 安装

```bash
# 1. 安装到系统
sudo install -m 755 src/fan-curve   /usr/local/bin/fan-curve
sudo install -m 755 src/fan-control /usr/local/bin/fan-control
sudo install -m 644 src/systemd/fan-curve.service /etc/systemd/system/fan-curve.service

# 2. 允许当前用户访问控制 socket
#    （无需手动指定用户名：自动使用调用 sudo 的用户）
echo "GROUP=$(id -g)" | sudo tee /etc/default/fan-curve

# 3. 启动守护进程并设为开机自启
sudo systemctl daemon-reload
sudo systemctl enable --now fan-curve

# 4. 启动图形界面（普通用户即可）
fan-control
```

图标与桌面入口（可选）：

```bash
sudo install -Dm644 src/fan-control.svg /usr/share/icons/hicolor/scalable/apps/fan-control.svg
sudo install -m 644 src/fan-control.desktop /usr/share/applications/fan-control.desktop
sudo gtk-update-icon-cache -f -t /usr/share/icons/hicolor
sudo update-desktop-database /usr/share/applications
```

## 硬件支持

要求：

- Dell G 系列 / Alienware 笔记本，暴露 `alienware_wmi` AWCC 接口的 hwmon 节点
- `fan*_boost` sysfs 文件（Linux 内核 ≥ 6.15）
- `coretemp`（Intel CPU）温度传感器

检查是否支持：

```bash
# 应看到 alienware_wmi 且含 fan1_boost / fan2_boost
for d in /sys/class/hwmon/hwmon*/name; do echo "$d: $(cat $d)"; done
```

## 配置

守护进程配置保存于 `/var/lib/fan-curve/config.json`。可通过 GUI 修改，或直接编辑该文件后重启服务：

```json
{
  "mode": "auto",
  "preset": "balanced",
  "curve": [[55,0],[60,15],[65,30],[70,50],[75,70],[80,85],[85,100]],
  "manual_boost": 50
}
```

曲线是 `[温度°C, boost]` 点对列表，守护进程在相邻点间线性插值。

## 控制接口

GUI 之外的命令行控制：

```bash
# 手动模式，boost 70
echo '{"cmd":"set_boost","boost":70}' | sudo socat - /run/fan-curve/control.sock
# 切回自动
echo '{"cmd":"set_mode","mode":"auto"}' | sudo socat - /run/fan-curve/control.sock
# 查询状态
cat /run/fan-curve/status.json
```

## 卸载

```bash
sudo systemctl disable --now fan-curve
sudo rm -f /usr/local/bin/fan-control /usr/local/bin/fan-curve
sudo rm -f /etc/systemd/system/fan-curve.service /etc/default/fan-curve
sudo rm -rf /run/fan-curve /var/lib/fan-curve
```

## 依赖

- Python 3.9+（GUI 额外需要 `python3-gi`、GTK 4、libadwaita）
- Linux 内核 ≥ 6.15（提供 `alienware_wmi` 的 `fan*_boost`）
- systemd

## 安全说明

- `fan*_boost = 0` 表示把控制权交还 BIOS。因此本守护进程**只会加力**，绝不会让机器比固件的平衡曲线更安静。
- 没有使用 `platform_profile`：实测在 G3 3590 上切 `performance` 会导致风扇读数归零，故不采用。
- 没有使用 dell-smm-hwmon / i8k：该机型不在内核 DMI 白名单内，需强制加载，且 SMM 与 AWCC 通道存在风险。

## License

GPL-3.0-or-later，详见 [LICENSE](LICENSE)。
