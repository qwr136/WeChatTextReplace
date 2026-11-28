# 微信文字替换：需求与证据边界

## 已确认
- 英文名：WeChatTextReplace；标识：wechattextreplace；包名：`com.minis.wechattextreplace`；作者：Xiaofei。
- 注入方式：TrollFools 单 App 原生 arm64 dylib；当前目标是多开版 Bundle `com.tencent.wx`。用户称它与正版微信版本号相同；已发截图中的正版微信显示 8.0.72。
- 用户确认多开版已注入；正版微信设置页有“插件”分类，多开版没有。用户要求入口归入微信“插件”分类，不能以设置页右上角按钮替代。
- 功能规则：多条固定词句映射；仅替换本机显示，不改实际发送内容；用户接受标准 UIKit 首版，不承诺全界面覆盖。
- 目标设备系统此前确认 iOS 16.5；映射编辑器使用微信沙盒 `NSUserDefaults`。

## 根因及当前状态
- 旧版代码只尝试在设置页右上角加按钮，没有向微信“插件”分类注册入口；旧版入口布局不符合用户要求。
- 旧版 `Entry.m` 精确限定 `com.tencent.xin`。若注入多开版 `com.tencent.wx`，构造器会直接返回，不安装 Hook。用户提供 Bundle ID 后，工作树已将 `tweak.json` 和入口守卫切为 `com.tencent.wx`，尚未测试、提交或推送。
- 用户已授权建立公开仓库并触发 Actions：`qwr136/WeChatTextReplace` 已公开。旧版 commit `10745b63f6879588ce8c60f92f6c39b1fb5bacae` 的 Actions run `46136536914` 成功，产物 SHA256 `eac699d9763c40187988afd9d16513cf385c0da982ffa80f5aa5eaf1b9e302d7` 只针对正版 `com.tencent.xin` 和右上角入口方案，**不适用于当前多开版目标，不要安装/冒充新包**。
- 当前没有多开版插件分类页面截图、点击“插件”后的页面、IPA/Mach-O 或运行时类元数据；禁止猜私有类名/ABI。三名子代理正在分别定位实际 Hook、审查目标 Bundle 变更风险、调查公开插件分类机制。

## 尚未完成
- 插件入口已改为调用管理器 `WCPluginsMgr` 的 `registerControllerWithTitle:version:controller:`，注册控制器“微信文字替换 / 0.1 / WeChatTextReplaceEditorController”；运行时查找并签名校验协议。尚待 Actions 与真机列表显示验收。- `com.tencent.wx` 目标切换后的源码测试、arm64 编译、Actions、TrollFools 注入和真机验收均尚未完成。
- UIKit `UILabel` 显示替换不涵盖微信自绘、CoreText、Web、自定义控件等绕过路径；显示层不改发送接口的端到端真机差分未做。

## 旧版验证，仅作历史记录
- 旧版正版目标在 2026-11-28 本地 Python 源码测试 19/19 通过，Objective-C 源文件编译为 arm64 iOS Mach-O 对象；Actions run `46136536914` 对该旧目标构建/验库成功。
- 这些结果不代表多开版目标或插件分类入口验证成功。
