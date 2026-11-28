# 微信文字替换：需求与证据边界

## 已确认
- 英文名：WeChatTextReplace；标识：wechattextreplace；包名：`com.minis.wechattextreplace`；作者：Xiaofei。
- 注入方式：TrollFools 单 App 原生 arm64 dylib；目标 Bundle 暂按 `com.tencent.xin`；微信目标范围 8.0.72–8.0.80（含）。
- 规则：多条固定词句映射；最初要求全微信文字，后确认接受标准 UIKit 首版；仅改本机显示，不改实际发送内容。
- 配置入口：用户明确要求微信设置页内编辑。当前候选在标题为“设置”/“Settings”的 UIViewController 导航栏添加“文字替换”按钮，进入插件编辑页；映射暂存微信沙盒 `NSUserDefaults`。
- 本地工程：xiaofei-tweaks 1.5.1 TrollFools 模板；最低 iOS 15.0，SDK 16.5。当前设备查询为 iOS 16.5，但实际微信安装版本未取到。

## 尚未确认／阻塞
- 创建公开仓库 `qwr136/WeChatTextReplace` 的确认卡超时，未获批准；不得创建、推送或启用远端 Actions。
- 未找到微信 IPA、微信 Mach-O、运行时日志或类元数据；本首版限于 UILabel `drawTextInRect:` 可见文字与可能由 UILabel 绘制的按钮标题，不保证覆盖微信自绘、CoreText、Web、自定义控件或全部 8.0.72–8.0.80。
- 设置页标题识别、按钮显示、微信版本兼容和只显示不影响发送的端到端差分均未真机验证。

## 已做验证
- 本地源码/静态门禁 19/19 通过（固定映射边界、设置页编辑、渲染替换恢复、ABI 守卫变异反例）；全部生产 Objective-C 文件与原生规则测试源码已编译为 arm64 iOS Mach-O 目标文件。
- Mac 原生规则引擎运行测试未运行（当前无 `/usr/bin/xcrun`）；未执行 Actions、未生成 dylib、未注入或真机验收。
