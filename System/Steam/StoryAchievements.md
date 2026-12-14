# 剧情成就接入（App ID 5608660）

设计来源：DataTables/成就.txt。以下七个 API Name 为代码采用的建议值，未能访问 Steamworks 后台核对。发布前请在后台确认完全一致（区分大小写）；如果后台已使用其他值，仅修改 StoryAchievementRules.gd 的映射，不要删除或重建已发布成就。

| 成就 | 剧情 ID | API Name |
| --- | --- | --- |
| 一个违背祖宗的决定 | 004_04 | FAREWELL_TEACHER |
| 一战成名 | 005_02 | CURE_HEIR |
| 过年啦 | 027 | LANTERN_FESTIVAL |
| 一个小生命 | 026_02 | CURE_WU_ZHILAN |
| 风波平息 | 021 | CASE_CLOSED |
| 为往圣继绝学 | 000_01 | COMPLETE_MEDICAL_BOOK |
| 为万世开太平 | 000_05 | COMPLETE_GAME |

原有 FIRST_PATIENT_CURED、TREAT_100_PATIENTS、READ_ALL_BOOK_ENTRIES 及 TOTAL_PATIENTS_CURED 不变。

- 前六项在剧情台词正常播放完成或正常跳过到结尾时触发，治疗失败剧情不触发。
- 通关仅由 000_05 的正式 endgame 事件触发；不改变最后一个游戏存档点。
- 读取旧存档时，根据 played_story_ids 中已完成的目标剧情补发；旧版通关若从未写入任何完成证据，不能自动推断。
- user://story_achievement_progress.json 记录本地游戏配置目录中已完成的七个剧情里程碑，复用 SafeJsonStore 保留备份。每次启动重新提交，未连接 Steam 时也保留证据。它与现有存档采用同一本地配置目录，不按不同 Steam 账号隔离；共享系统账户的玩家需要独立游戏配置目录。
- 运行：godot --headless --path . --script res://Tests/StoryAchievementTest.gd
- Steam 正式验证：核对后台 API Name、发布成就配置、用测试账号分别触发成功/失败剧情及正式通关、验证离线重启和旧存档补发。代码未在实际 Steam/Godot 环境运行过。
