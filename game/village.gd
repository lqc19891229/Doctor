extends RefCounted

# 每行包含区域、行动、建筑、基础配方和有人入驻时的配方。
# 配方由原料、消耗、产品、数量组成。
const ROWS = [
	["后山", "伐木", "伐木场", ["", 0, "木材", 2], ["", 0, "木材", 3]],
	["村落", "采果", "果园", ["", 0, "野果", 2], ["", 0, "野果", 3]],
	["工坊", "制香", "制香坊", ["野果", 2, "香火", 1], ["野果", 2, "香火", 2]],
	["灵境", "聚灵", "聚灵阵", ["香火", 1, "灵力", 2], ["香火", 1, "灵力", 3]]
]
const COLS = 5
const BUILD_COST = 3
const SEALS = ["醒神", "开眼", "通灵", "显圣", "破塔"]
const COSTS = [10, 15, 20, 25, 30]
const VOICE = ["塔底传来微弱的鼾声……", "小的们，本王醒啦！", "看见了！是咱们的村子。", "再加把劲，锁链松了。", "只剩最后一层了！", "哈哈哈，本王回来了！"]
const YAO = ["野猪妖", "兔子精", "狸猫妖", "狐狸精", "黑熊精", "松鼠妖", "小鼠精", "白蛇精"]
const FUR = ["bd795b", "f5e4ce", "bb7f49", "ec7945", "765347", "d4914c", "93abb8", "85cca0"]

var stock = {"木材": 3, "野果": 0, "香火": 0, "灵力": 0}
# -2 为空地，-1 为空建筑，其余数值为小妖编号。
var slots = []
var hand = [0, 1, 2, 3]
var visitors = [4, 5, 6, 7]
var level = 0
var turns = 0
var message = "将下方小妖拖进对应的房屋，再点左侧区域行动。"
var last_row = -1
var active = []


func _init():
	for i in range(ROWS.size() * COLS):
		slots.append(-1 if i % COLS == 0 else -2)
	visitors.shuffle()


func won():
	return level == COSTS.size()


func specialty(id):
	var row = id % ROWS.size()
	return ROWS[row][0] + " · " + ROWS[row][4][2] + " +1"


func build(index):
	if won() or slots[index] != -2:
		return
	if stock["木材"] < BUILD_COST:
		message = "还缺 %d 木材，先去后山伐木。" % (BUILD_COST - stock["木材"])
		return
	stock["木材"] -= BUILD_COST
	slots[index] = -1
	message = "建好了%s，派一只小妖入住吧。" % ROWS[index / COLS][2]


func move_unit(id, target):
	if won() or id < 0 or id >= YAO.size() or target < -1 or target >= slots.size():
		return
	var source = slots.find(id)
	if source == -1 and id not in hand:
		return
	if source == target:
		return
	if target >= 0 and slots[target] == -2:
		message = "这里只是空地，先建造一座房屋。"
		return
	var other = slots[target] if target >= 0 else -1
	if source >= 0:
		slots[source] = other
	else:
		hand.erase(id)
		if other >= 0:
			hand.append(other)
	if target < 0:
		hand.append(id)
		message = YAO[id] + " 已回到手牌。"
	else:
		slots[target] = id
		message = YAO[id] + " 已入住" + ROWS[target / COLS][2] + "。擅长 " + specialty(id)


# 预览和正式行动使用相同结算顺序，材料不足仅跳过当前工位。
func simulate(row):
	var inventory = stock.duplicate()
	var fired = []
	for col in range(-1, COLS):
		var pos = row * COLS + col
		var id = slots[pos] if col >= 0 else -1
		if col >= 0 and id < 0:
			continue
		var recipe = ROWS[row][3 if col < 0 else 4]
		if recipe[1] > 0:
			if inventory[recipe[0]] < recipe[1]:
				continue
			inventory[recipe[0]] -= recipe[1]
		inventory[recipe[2]] += recipe[3] + int(id >= 0 and id % ROWS.size() == row)
		fired.append(col)
	var delta = []
	for key in inventory:
		var n = inventory[key] - stock[key]
		if n != 0:
			delta.append(key + " %+d" % n)
	var summary = "   ".join(delta) if delta else "需要 %d %s" % [ROWS[row][3][1], ROWS[row][3][0]]
	return [inventory, fired, summary]


func act(row):
	if won():
		return
	var result = simulate(row)
	if result[1].is_empty():
		message = result[2] + "，本次未消耗行动。"
		return
	stock = result[0]
	active = result[1]
	last_row = row
	turns += 1
	message = "%s  ·  %s    |    %d 座建筑开工" % [ROWS[row][1], result[2], active.size() - 1]


func unseal():
	if won():
		return
	if stock["灵力"] < COSTS[level]:
		message = "还差 %d 灵力。村落采果，工坊制香，再去灵境聚灵。" % (COSTS[level] - stock["灵力"])
		return
	stock["灵力"] -= COSTS[level]
	level += 1
	if won():
		message = "五层封印尽解！共行动 %d 次，大王回家了。" % turns
	else:
		var id = visitors.pop_back()
		hand.append(id)
		message = "解开「%s」！%s 前来投奔。点空地造房，每座消耗 %d 木材。" % [SEALS[level - 1], YAO[id], BUILD_COST]
