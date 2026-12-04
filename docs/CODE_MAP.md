# 未完剧场代码地图

要改一个行为，先找负责它的文件，再跑同一行里的测试。正式界面是 Flutter；HTML 原型不参与运行。

| 想改什么 | 从哪里入手 | 用什么验证 |
| --- | --- | --- |
| 小说正文、对白和复制 | [消息分块](../lib/services/message_content_parser.dart) 区分正文、代码和选项；[正文文档](../lib/services/story_markdown_document.dart) 识别段落和对白；[阅读组件](../lib/widgets/story_markdown.dart) 处理显示和选取。[消息气泡](../lib/widgets/chat_message_bubble.dart) 组装这些组件。 | [正文细节](../test/story_reading_details_test.dart)、[小说表现与对白](../test/story_expression_test.dart) |
| 六选项与输入框 | [选项面板](../lib/widgets/chat/story_choice_panel.dart) 只保留本条消息的展开和多选状态；[对话页](../lib/screens/chat_screen.dart) 接入预演、换组选项与草稿；[策略](../lib/services/choice_strategy.dart) 负责选项规则。改按钮不需要动提示词。 | [选项交互](../test/story_choice_panel_test.dart)、[草稿与发送](../test/story_composer_test.dart) |
| 皮肤、边框、贴纸与预览 | [主题色](../lib/theme/app_theme.dart) 和[皮肤贴图配置](../lib/theme/theme_skin_assets.dart) 属于全局；[气泡装扮](../lib/widgets/chat/bubble_appearance.dart) 负责消息的背景、边框绘制、贴纸和预览；[自定义样式](../lib/models/bubble_style.dart) 解析支持的 CSS。 | [装扮一致性](../test/bubble_appearance_test.dart)、[皮肤资源](../test/theme_skin_assets_test.dart)、[窄屏气泡预览](../test/bubble_and_tutorial_refresh_test.dart) |
| NPC 私聊 | [联系人列表](../lib/screens/npc_chats_screen.dart) 进入[私聊页](../lib/screens/npc_chats/npc_chat_thread_screen.dart)，消息与输入组件见[私聊控件](../lib/screens/npc_chats/npc_thread_widgets.dart)。不要在这里套用小说对白格式。 | [私聊输入](../test/npc_thread_input_bar_test.dart)、[NPC 运行状态](../test/npc_runtime_test.dart)、[迁移与持久化](../test/npc_migration_persistence_test.dart) |
| 模型请求与生成 | [应用控制器](../lib/controllers/app_state_controller.dart) 调度生成，[模型客户端](../lib/services/llm_api_client.dart) 处理请求、流式响应与取消。排查问题时区分请求内容、网络传输和界面显示。 | [提示词约定](../test/prompt_generation_contract_test.dart)、[请求取消](../test/llm_request_cancellation_test.dart)、[流式异常](../test/llm_stream_safety_test.dart) |
| 存档、导入与恢复 | [本地存储](../lib/services/local_store.dart) 管持久化，[存档封装](../lib/models/save_envelope.dart) 定义归档结构。[剧情 HTML 导出](../lib/services/chat_export_builder.dart) 和[分享卡](../lib/services/story_share_card_builder.dart) 是阅读输出，不能代替数据备份。 | [存档封装](../test/save_envelope_test.dart)、[导入事务](../test/import_transaction_test.dart)、[本地恢复](../test/local_store_recovery_test.dart) |

## 哪些文件是正式入口

- 当前玩法看[游玩说明](../USER_GUIDE.md)，版本变化看[更新记录](../CHANGELOG.md)，正文设计与验收看[小说正文说明](story-expression-v3/README.md)。构建与上线流程在[发布指南](PUBLISHING.md)。
- `docs/V2_*.md` 是对应旧版的指南或验收记录。[布局原型](ui-layout-prototypes/README.md)（含小说手账）只供回顾，不是正式页面，也不是皮肤贴图源。运行时使用的美术文件由 [pubspec.yaml](../pubspec.yaml) 声明。
- `tools/` 放可复跑的脚本与合成测试数据生成器，例如[浏览器样本](../tools/story_expression_browser_fixture.dart)和[皮肤图册脚本](../tools/story_reading_atlas.cjs)。生成的网页、截图、日志放在已忽略的 `build/`；个人存档、密钥和安装包不要放进源码或测试样本。

## 改完怎么查

在项目根目录执行 `flutter analyze`，再执行 `flutter test`。开发时可以只跑上表对应文件，例如 `flutter test test/story_choice_panel_test.dart`。改布局或皮肤还要用同一份合成存档对照前后网页；浏览器模拟结果不能代替 Android 真机或真实模型验收。
