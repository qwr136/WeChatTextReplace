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
- UILabel 子类 Hook 扩展提交 `69e59b497e5f6a41b692d490728bbe0cba2f1af6`，Actions run `46163896801` success；对象列表扫描加入容量稳定重试，窗口激活/新页面出现时再次扫描较晚加载的子类。候选 dylib `WeChatTextReplace-0.4-dual-wechat-late-label-rescan.dylib`，128560B，SHA-256 `20ccd1296b88a0c8da4f5742e31f0e0ac913bc037ba8fae731066df916716b42`，UUID `3d146e42-bef2-33c5-b59d-65fed71150ff`。这仍不能保证非UILabel气泡路径。
- 官方/多开真机气泡显示、版本与开关交互、双击冲突、发送差分均未设备验收。

## 0.3 三项修复实际构建交付（重新确认）
- 源码提交 `fcdf66cc89b658880bd66387f3951ff85ffe6a30`，Actions run `46159838807` success。源码23/23；原生规则18、WCPluginsMgr注册3、缺管理器安全跳过1通过；arm64编译、签名、离线验库与artifact上传通过。
- 产物 `/var/minis/attachments/WeChatTextReplace-0.3-dual-wechat-quickadd-switch.dylib` 127792B，SHA-256 `c3cf9f5ed69cf841dcef62cd62b1eadea9d21900a9a5365090e7d54a4296091f`，UUID243c30fd-6e7d-34b1-b27a-1773f2eb8b55。
- 0.3使管理器展示版本为0.3；加号旁quickAdd开关独立NSUserDefaults，关时双击不弹但已有替换保留；规则键仍为原`com.minis.wechattextreplace.rules`。
- UILabel基类及启动时已注册的UILabel子类自定义drawTextInRect（ABI匹配）分别以imp_implementationWithBlock包装、保存并调用各自原IMP，支持super转发；运行时类列表扩容已改成有限重扫，容量未稳定则fail-safe退出扫描。
- 双击覆盖应用窗口hit-test树内触点，系统键盘另window不保证；按钮/输入/消息气泡会与原手势并发。气泡只有在UILabel/其ABI匹配子类drawTextInRect路径时有机会替换；微信8.0.72实际会话气泡调用链无IPA/Trace证据，当前仍未保证“已彻底修好”。其他UITextView/CoreText/Web/自绘路径不覆盖。
- 真机未验官方/多开版本号刷新、开关持久化、双击并发、会话气泡显示/发送数据库差分。独立审查发现的类枚举竞态已修复；Actions对修复后版本通过。


## 0.5 用户要求回退聊天气泡专用代码
- 2026-11-29 00:30用户要求“把0.3/0.4修改的聊天气泡代码删掉，其他保留”。本候选只撤销子类专属 IMP Hook、objc_getClassList扫描及viewDidAppear/window活跃延迟重扫；基础 UILabel `drawTextInRect:` 列表预览显示替换保留。
- 规则页、双击快捷添加、双击开关、双 Bundle allowlist 与 WCPluginsMgr 注册均保留；插件管理器展示版本升到0.5以区分旧包。
- 从未实现聊天数据库写入；当前及历史版本规则逻辑只是本机视图临时显示替换、不改发送。回退后会话气泡原文预期仍在，因为用户明确要求删掉气泡扩展。
- 当前源码测试23项待跑、arm64编译/Actions/真机仍待验证。

## WeChatTextReplace 0.6 图片与 GIF 长按替换已 Actions 构建
用户明确需求：微信插件主界面含双击和图片替换独立开关；词句规则二级页；开启图片开关后长按普通图片/GIF表情在微信原长按菜单出现「替换」，选相册图后只替换本机对应消息显示、不改微信聊天库/发送。实现双 Bundle `com.tencent.xin`+`com.tencent.wx`。源码构建提交 `9b47f4a7735b13aa2ad78966638a701a74c0d3fa`；Actions run `46250483525`全成功：源码27/27，原生媒体 decoder31/31、安全文件 Store 26/26、管理器注册3/3、缺失管理器安全跳过1/1，arm64签名验库上传通过。产物 `/var/minis/attachments/WeChatTextReplace-0.6-dual-wechat-image-gif-replacement.dylib` 210016B，SHA256 `60c9fbaf175c90c1904847d6d261a88f9666e6a64ee0464e27957ee66d0e8dfc`，UUID`f16aeeff-c564-3e4a-9ada-7b7b3889e3a7`，artifact15305861935。限制静态PNG/JPEG/HEIC/HEIF+GIF；8MiB输入、120帧、解码24MiB、32映射、64MiB本地存储。私有微信图片菜单根据本地8.0.0.34旧binary的 `BaseMessageCellView.filteredMenuItems:` / `ImageMessageCellView` / `EmoticonMessageCellView` 接口做完整ABI fail-safe门控；用户目标8.0.72的IPA与Trace未提供，真机官方/多开菜单入口、选图、Cell复用及GIF播放尚未验收，Actions不代表8.0.72可用。菜单接口不匹配会安全不显示。首次run462412因原生ImageIO测试崩溃，修正decoder NSError autorelease生命周期后31项通过；Store首次26项失败由测试传入macOS `/var` 别名触发安全no-follow拒绝，测试现只对可信临时root realpath，不削弱生产Store安全约束。

## WeChatTextReplace 0.7 长按界面文字快捷添加（候选）
- 用户确认移除 0.6 图片替换开关、图片长按演示页及图片/GIF 私有 Hook、Picker、存储、解码实现；保留已有双击添加开关、词句规则及其数据/偏好键。
- 新增「启用长按添加」独立开关，默认关闭；开启后尝试对聊天消息之外可可靠定位的单行普通标签文字长按，整条原文预填到可编辑原词框。
- 双 Bundle、TrollFools 原生 arm64 dylib、最低 iOS 15.0、包名与偏好域不变；官方/多开真机的文字范围、原生手势冲突和多开闪退原因尚未实测定案。
