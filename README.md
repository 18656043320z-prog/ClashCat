# 守网猫 · ClashCat

一只白色的 macOS 菜单栏小猫，用表情显示 Clash Verge 状态。点击猫头可以查看具体原因、立即检测或打开 Clash Verge。

![笑眼、问号与叉眼三种菜单栏状态](docs/status.png)

| 猫的表情 | 含义 |
| --- | --- |
| 笑眼 | 当前启用的检查均通过。默认只检查本机设置。 |
| 问号 | 检测中、配置不匹配、核心状态不可读或无法验证出口。点击查看原因。 |
| 叉眼 | 无法读取核心，同时未检测到对应的 Clash Verge 或内核进程。 |

**守网猫只负责提示。** 它不会断网、修改防火墙、切换节点或接管流量。笑眼不能证明所有应用都走代理，也不能证明防直连规则有效。

## 编译与运行

需要一台 Mac、Xcode 或 Apple Command Line Tools，以及使用本地 Mihomo 套接字的 Clash Verge。已在 Apple 芯片 Mac 上测试编译。

点击 **Code → Download ZIP** 并解压，在包含 `build.sh` 的文件夹里打开终端。缺少编译工具时先执行 `xcode-select --install`。安装好工具后运行以下命令。

```sh
bash build.sh
open "build/守网猫.app"
```

构建只做本地临时签名。可将生成的 App 拖进「应用程序」，按需在系统设置中添加登录项。再次编译前请移走旧的构建产物。退出时点击猫头，选择「退出守网猫」。

## 按自己的网络设置检查

打开猫头菜单里的 **检查设置…**。第一次使用可以全部留空，无需提供订阅地址或密钥。

- 本机检查约每 5 秒执行一次。要求 TUN 已开启、模式为规则模式、系统 HTTPS 代理指向本机，且端口与核心返回的 mixed-port 一致。
- 填入策略组名称可检查该组是否可读。需要固定节点时，再填入与 Clash 内显示完全一致的节点名。
- 出口地区留空时不会查询公网出口。输入两位地区代码后，程序会通过本地代理向 [Cloudflare Trace](https://www.cloudflare.com/cdn-cgi/trace) 发起请求，比较返回的地区代码。成功结果最多复用 90 秒，异常结果最多复用 20 秒。唤醒或点击「立即检测」会重新检查。

若一直显示问号，请核对自己是否在使用规则模式、TUN 和系统代理。程序读取 `/var/run/clash-verge-service/users/<UID>/verge-mihomo.sock`。其他客户端的套接字路径、代理组名称和接口可能不同。

## 不联网预览

下面的命令只渲染三种表情，不会启动菜单栏或查询网络。

```sh
"build/守网猫.app/Contents/MacOS/ClashCat" --preview preview.png
```
