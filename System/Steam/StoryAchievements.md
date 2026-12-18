# 剧情成就接入（App ID 5608660）

设计来源：DataTables/成就.txt。以下七个 API Name 已与开发者提供的 Steamworks 后台截图逐项核对，完全一致（区分大小写）。保留已有后台成就，无需删除或重建。

| 成就 | 剧情 ID | API Name |
| --- | --- | --- |
| 一个违背祖宗的决定 | 004_04 | FAREWELL_TEACHER |
| 一战成名 | 005_02 | CURE_PRINCE_HEIR |
| 过年啦 | 027 | LANTERN_FESTIVAL |
| 一个小生命 | 026_02 | WUZHILAN_PREGNANCY |
| 风波平息 | 021 | CASE_RESOLVED |
| 为往圣继绝学 | 000_01 | FINISH_BENCAO_GANGMU |
| 为万世开太平 | 000_05 | COMPLETE_GAME |

原有 FIRST_PATIENT_CURED、TREAT_100_PATIENTS、READ_ALL_BOOK_ENTRIES 及 TOTAL_PATIENTS_CURED 不变。

- 前六项在剧情台词正常播放完成或正常跳过到结尾时触发，治疗失败剧情不触发。
- 通关仅由 000_05 的正式 endgame 事件触发；不改变最后一个游戏存档点。
- 读取旧存档时，根据 played_story_ids 中已完成的目标剧情补发；旧版通关若从未写入任何完成证据，不能自动推断。
- Steam 初始化且可获取 SteamID 时，使用 user://story_achievement_progress_<SteamID>.json 保存七个剧情里程碑，复用 SafeJsonStore。旧无归属日志及完全离线时的日志保留在原路径，不自动归给下一位登录账号。若要迁移已确认属于自己的旧日志，请备份并在游戏关闭时人工合并。读取共用游戏存档仍可根据其剧情记录补发成就；完整账号隔离需另行设计存档迁移，避免旧存档失踪。
- Steam 提交采用 user_stats_stored 回调确认，失败时保留待提交成就及绝对患者计数目标重试。
- 运行：godot --headless --path . --script res://Tests/StoryAchievementTest.gd
- Steam 正式验证：核对后台 API Name、发布成就配置、用测试账号分别触发成功/失败剧情及正式通关、验证离线重启和旧存档补发。代码未在实际 Steam/Godot 环境运行过。
