# WeChatTextReplace 双 Bundle 兼容状态

- 插件：WeChatTextReplace 0.1，`com.minis.wechattextreplace`，作者 Xiaofei。
- 用户确认需同时适配官方微信 `com.tencent.xin` 和多开版 `com.tencent.wx`；同一 arm64 TrollFools dylib，TrollFools 分别注入到两个 App。
- `tweak.json.bundle` 保持主目标 `com.tencent.wx`，新增 `compatible_bundles: ["com.tencent.xin"]`；Entry 对 Bundle ID 精确 allowlist，nil/其他 ID 立即返回。两端共享插件逻辑，但各自 App 沙盒 `NSUserDefaults` 独立。
- 插件设置入口通过 `WCPluginsMgr.registerControllerWithTitle:version:controller:` 注册，管理器类/selector ABI 动态校验；没安装管理器时安全跳过。
## 最终交付状态
- 双版本源码提交：`e480449cb19b4a2b598b39914b9742e50ed8d590`；Actions run `46147548766` 全部成功。
- macOS原生测试：固定规则18项、插件管理器注册3项、管理器缺失安全跳过1项通过；来源测试19/19通过。
- dylib：`WeChatTextReplace-0.1-dual-wechat.dylib`，119664B，SHA-256 `532fc3ceeae1fa6998a5a392b2db51656d4e0b0d246fe6bbe937ed69748271e9`，UUID `716bd978-b72a-38db-b610-eddce9065904`；arm64/iOS最低15.0，仅依赖Apple系统库；本地再次验库通过。
- 二进制字符串确认含`com.tencent.xin`、`com.tencent.wx`、`WCPluginsMgr`和注册selector。
- 两个微信版本的TrollFools实际注入、插件管理器实际加载/列表显示、点击打开编辑器均未真机验收；勿将构建通过声称为手机已可用。
- 旧run `46144776098` 只放行多开版，不能替代本双版本包。

## 0.2 双击快捷添加候选
- 需求于2026-11-28 21:17确认：微信 app 窗口内任意区域双击弹出“原词/替换词”添加框；历史聊天只改本机显示，不改库/不改发送。
- 公开仓库提交 `0fa2c6f6fe04a36d1a1b274ad0f0d62586970215`，Actions run `46151506530` 全通过；源码21/21，macOS规则18、管理器注册3、管理器缺失安全退出1均通过，arm64 dylib验库通过。
- 产物`WeChatTextReplace-0.2-dual-wechat-doubletap.dylib`，125408B，SHA256 `673368a42baef2064b9e6ed86482a9452982a6b1da41af735e172bd911aabf5a`，UUID `0c0d3075-1a39-3912-8ebe-46a487c2c75b`。
- UIWindow内全区域手势不取消原触摸、与所有原手势同时识别；双击按钮/输入/聊天气泡时可能原操作与添加框并发。系统键盘等独立窗口不保证覆盖。没有写聊天DB，规则留在插件私有NSUserDefaults。UILabel显示hook不保证覆盖自绘/CoreText/Web。
- Actions成功不等于真机验收；官方/多开双目标实际加载、手势冲突、历史显示和发送差分均待手机验收。

## 0.3 三项修复候选已 Actions 构建
- 2026-11-28用户要求：插件列表版本更新、会话内历史消息改本机显示、规则页＋旁添加双击弹窗开关。版本常量/tweak.json 更新为0.3；Store新增独立quick-add-enabled持久偏好，默认开，仅门控双击 recognizer，既有规则显示不受开关影响；规则存储键保留。
- 为覆盖可能绕过UILabel基类实现的消息气泡子类，启动时枚举已加载UILabel子类，只有直接覆盖drawTextInRect且完整ABI匹配时为该类单独生成imp_implementationWithBlock原IMP转发；不猜私有类。它可能覆盖UILabel子类气泡，但截图尚不能证明会话气泡属于该路径，非UILabel/TextView/CoreText/Web/自绘仍未覆盖。
- 双击仍适用于窗口任意区域并同时识别现有手势；输入/按钮上的旧动作可能并发，系统键盘独立window不保证触发。
- 本地源码23/23、生产和测试源arm64 iOS对象编译通过；Actions run `46159838807` 对提交 `fcdf66cc89b658880bd66387f3951ff85ffe6a30` 成功：规则18项、管理器注册3项、缺管理器安全退出1项，dylib编译签名验库上传全通过。产物 `/var/minis/attachments/WeChatTextReplace-0.3-dual-wechat-quickadd-switch.dylib` 127792B SHA256 `c3cf9f5ed69cf841dcef62cd62b1eadea9d21900a9a5365090e7d54a4296091f` UUID `243c30fd-6e7d-34b1-b27a-1773f2eb8b55`。
- Actions成功≠真机验收；官方/多开实机的管理器列表、开关、双击冲突、气泡覆盖和发送数据差分未测。不得宣称会话气泡已在用户手机修好。
