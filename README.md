# cnspeed — 中国大陆（含大湾区）三网测速 · 一键脚本

从 [xykt/NetQuality](https://github.com/xykt/NetQuality) 的「国内测速」模块裁剪而来的 **独立一键脚本**：
只保留 **基于 SPEEDTEST.NET 的中国大陆（含大湾区）电信 / 联通 / 移动三网测速**，去掉了 BGP、延迟、回程路由、国际互连等其它模块。

- 单文件、零配置：`cnspeed.sh` 内嵌了服务器清单（取自 NetQuality 的 `ref/speedtest_cn.json`）
- 一条命令跑完：自动检测 / 安装 `curl`、`jq`、Ookla 官方 `speedtest` CLI
- 每家运营商测 2 台可用服务器（可调），失败的服务器会自动跳过换下一台
- NetQuality 风格的配色排版 + 三网均值汇总
- 支持 `-g` 大湾区优先（香港联通 / 广州移动 / 深圳移动）、`-j` JSON 输出、`-o` 保存文本

## 一键运行

上传到你的 GitHub 后（假设仓库是 `你的用户名/cnspeed`，默认分支 `main`）：

```bash
bash <(curl -Ls https://raw.githubusercontent.com/pandafastvpn/cntest/main/cnspeed.sh)
```

或者直接下载后运行：

```bash
curl -Ls -o cnspeed.sh https://raw.githubusercontent.com/pandafastvpn/cntest/main/cnspeed.sh
bash cnspeed.sh
```

带参数（例：大湾区优先 + 自行确认安装依赖）：

```bash
bash <(curl -Ls https://raw.githubusercontent.com/你的用户名/cnspeed/main/cnspeed.sh) -g
```

## 本地 / VPS 直接运行

```bash
chmod +x cnspeed.sh
./cnspeed.sh          # 或 bash cnspeed.sh
```

## 参数

| 参数 | 说明 | 默认 |
| --- | --- | --- |
| `-l, --lang <cn\|en>` | 界面语言 | `cn` |
| `-p, --providers <列表>` | 要测的运营商，逗号分隔：`ct,cu,cm,ce`（也可写 `1,2,3,4`） | `ct,cu,cm` |
| `-s, --servers <N>` | 每家运营商测试的服务器数量（1–10） | `2` |
| `-g, --gba` | 大湾区优先：把 香港(联通)、广州(移动)、深圳(移动) 排到候选最前 | 关 |
| `-f, --full-ip` | 显示完整本机 IP | 打码 `a.b.*.*` |
| `-j, --json` | 只输出 JSON 结果（便于二次处理） | 关 |
| `-o, --output <文件>` | 同时把纯文本结果（无颜色码）写入文件 | 关 |
| `-y, --yes` | 自动确认安装缺失依赖，不询问 | 关 |
| `-n, --no-install` | 不安装任何依赖，缺依赖直接报错 | 关 |
| `-u, --url <JSON地址>` | 用自定义服务器清单（格式同 NetQuality 的 `ref/speedtest_cn.json`） | 内嵌清单 |
| `--no-color` | 关闭颜色输出 | 自动（非终端时关闭） |
| `-h, --help` | 显示帮助 | |
| `-V, --version` | 显示版本 | |

> 想更新服务器清单而不想改脚本：`-u https://raw.githubusercontent.com/xykt/NetQuality/main/ref/speedtest_cn.json`
> （也可以把 `speedtest_cn.json` 一起放进你自己的仓库，用你自己的 raw 地址。）

## 输出示例

```
********************************************************************************
                          中国大陆（含大湾区）三网测速
             仅保留 SPEEDTEST.NET 测速模块 · 裁剪自 xykt/NetQuality
********************************************************************************
本机 IP: 1.2.*.*   时间: 2026-12-21 00:00:00   版本: v1.0.0
********************************************************************************
一、国内测速（SPEEDTEST.NET）
服务器                 发送  延迟      接收  延迟
                       Mbps    ms      Mbps    ms
苏州电信               98.8    14     457.0    12
镇江电信              187.7    25     790.1    20
上海联通              159.0    22     649.9    18
北京联通               40.0   260     120.0   300
北京移动              240.0    35     720.0    30
成都移动              320.0    33     960.0    28

三网均值
  电信    均值  上行    143.2  下行    623.5  延迟   20/  16 ms  (2 台服务器)
  联通    均值  上行     99.5  下行    384.9  延迟  141/ 159 ms  (2 台服务器)
  移动    均值  上行    280.0  下行    840.0  延迟   34/  29 ms  (2 台服务器)
```

颜色规则（与原版一致）：
- 速率：`< 50 Mbps` 红，`50–200` 黄，`≥ 200` 绿
- 延迟：`≤ 150 ms` 绿，`151–240` 黄，`> 240` 红

## 工作原理

1. 从内嵌清单（或 `-u` 指定地址）读取三网测速服务器（Ookla Speedtest 服务器 ID）
2. 对每家运营商按顺序尝试服务器，成功即记录「上行 / 上行延迟 / 下行 / 下行延迟」，失败则继续尝试下一台，直到取满 `-s` 台
3. 测速命令等价于：`speedtest --accept-gdpr --accept-license -f json -s <服务器ID>`
4. 汇总三网均值，可选输出 JSON

## JSON 输出（`-j`）

```json
{
  "ip": "1.2.3.4",
  "time": "2026-12-21 00:00:00",
  "version": "1.0.0",
  "results": [
    {
      "provider": "CT", "provider_zh": "电信",
      "city": "Suzhou", "city_zh": "苏州",
      "server_id": "5396",
      "send_mbps": "98.8", "send_latency_ms": "14",
      "recv_mbps": "457.0", "recv_latency_ms": "12"
    }
  ]
}
```

## 常见问题

- **首次运行提示缺少依赖**：脚本会自动安装 `curl` / `jq` / `speedtest`（需要 root 或 sudo）。想跳过询问加 `-y`；想完全不安装加 `-n`。
- **`speedtest` 安装失败**：脚本会依次尝试 Ookla 官方包（1.3.0 → 1.2.0）和 NetQuality 仓库里的静态二进制。Alpine 系统需 `gcompat`（脚本会自动补装）。
- **某家运营商全部失败**：通常是该运营商测速服务器被墙或超时，脚本会继续尝试该运营商的其它候选服务器；全失败时给出提示。
- **耗时**：每台服务器约 15–40 秒，默认 3 家 × 2 台 ≈ 2–4 分钟。

## 致谢与许可

- 测速逻辑、服务器清单与排版配色来自 [xykt/NetQuality](https://github.com/xykt/NetQuality)，遵循原项目 **XYCS-1.0** 许可，转载请保留出处与致谢。
- 测速依赖 Ookla 官方 [Speedtest CLI](https://www.speedtest.net/apps/cli)。
