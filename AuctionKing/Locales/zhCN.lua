if GetLocale() ~= "zhCN" then return end
local _, ns = ...

local L = {
	GOLD = "金", SILVER = "银", COPPER = "铜", T_NOW = "不到1分钟", T_MIN = "%d分钟", T_HOUR = "%d小时", T_DAY = "%d天", DAYS = "%d天", JUST_NOW = "刚刚", AGO = "%s前", NEVER = "从未", LOADING = "载入中 ...",
	OK = "确定", CANCEL = "取消", CLOSE = "关闭", DELETE = "删除", BACK = "返回", ALL = "全部", NEW = "新建", REMOVE = "移除",
	-- Hourly prices
	H_TITLE = "无论你在哪里，每小时都有最新价格？", H_TEXT = "一个免费的 Windows 小程序每小时获取一次你所在拍卖行的价格。即使远离拍卖行，AuctionKing 也会在游戏中加载它们。来源：Forever AH (forever-ah.com)，数据：暴雪 Battle.net API。", H_POINT1 = "无需账号和密码。它只读取价格，不会发送关于你或你角色的任何信息。", H_POINT2 = "你也在帮助与你相连的玩家：他们会从你这里得到价格。", H_POINT3 = "并非必需：没有它，AuctionKing 会使用你的扫描和其他玩家的价格。", H_YES = "好，告诉我怎么做", H_NO = "不用了，谢谢", H_LATER = "你随时可以在设置中找到它。", H_HOW = "设置每小时价格", H_STEP1 = "用 Ctrl+C 复制此地址并在浏览器中打开：", H_STEP2 = "下载文件 AuctionKing-Companion，解压后双击 AuctionKing-Companion.cmd。", H_STEP3 = "完全关闭游戏。当程序显示“Ready”后，重新启动游戏。", H_WARN = "首次启动时 Windows 可能会发出警告，因为该程序免费且未签名。你可以在该页面阅读它的全部代码。", H_DONE = "完成", H_ON = "每小时价格：已启用，最新列表：%s", H_OLD = "每小时价格：最新列表：%s。辅助程序在运行吗？", H_NONE = "每小时价格：未设置", H_WAIT = "每小时价格：正在等待第一份列表", H_OFF = "每小时价格：已关闭",
	SOLD_DAY = "每日售出", S_tipSold = "每日售出数量", S_web = "使用 Forever AH 每小时的价格", D_web = "需要 AuctionKing 辅助程序，无需注册。来源：Forever AH (forever-ah.com)、暴雪 Battle.net API。", WEB_OLD = "这些价格已超过一小时。新价格来自扫描、其他玩家或辅助程序。", PAGE_home = "概览", HELLO = "你好，%s！", MY_GOLD = "你的金币", LAST_DAYS = "最近 14 天", SEE_ALL = "显示全部", TREND = "走势", PAGE_buy = "购买", PAGE_sell = "出售", PAGE_mine = "我的拍卖", PAGE_market = "市场", PAGE_craft = "制造", PAGE_lists = "购物清单", PAGE_ledger = "账本", PAGE_gear = "设置", PAGE_news = "新内容", PAGE_welcome = "欢迎",
	ITEM = "物品", AMOUNT = "数量", PRICE = "价格", CHEAPEST = "最低价", USUAL = "平时价格", OF_USUAL = "占平时", FOR_SALE = "在售", VENDOR = "商人收购价", CRAFT_COST = "制造成本", UPDATED = "更新", NOT_LISTED = "无", NOT_SEEN = "在此拍卖行从未见过",
	TIME_LEFT = "剩余时间", BAND_SHORT = "不到30分钟", BAND_MEDIUM = "不到2小时", BAND_LONG = "不到12小时", BAND_VERYLONG = "超过12小时", STATE = "状态", TOTAL = "合计", LEVEL = "等级",

	SCAN = "立即扫描", SCAN_TIP = "读取拍卖行的全部价格。游戏每15分钟为每个账号提供一次完整列表。其间由快速扫描读取搜索的所有页面。", SCAN_WAIT = "距下次完整扫描还有%s", SCANNING_FULL = "完整扫描 ...", SCANNING_QUICK = "快速扫描 ...",
	SCAN_DONE = "完整扫描完成：%s个拍卖。", SCAN_DONE_QUICK = "快速扫描完成：%s种物品。", SCAN_FAILED = "拍卖行没有回应。稍后会自动重试。", SCAN_STOPPED = "扫描已停止。",
	NEED_AH = "只能在拍卖师处使用。", BUSY = "拍卖行正忙，请稍后再点一次。", GAME_WINDOW = "默认窗口", GAME_WINDOW_TIP = "显示游戏自带的拍卖行窗口。点一下即可返回这里。",
	DATA_AGE = "价格：%s", PLAYERS = "已连接玩家", SYNC = "实时同步", SYNC_ON = "在线玩家：%d", SYNC_ALONE = "没有其他人在线", SYNC_SENDING = "正在发送价格", SYNC_RECEIVING = "正在接收价格：%d%%", SYNC_LAST = "上次接收", SYNC_COUNT = "已接收价格", SYNC_GOT = "来自%s的新价格，扫描于%s。",
	SYNC_STATE_on = "正在与此拍卖行的其他玩家共享价格。", SYNC_STATE_alone = "已就绪。尚未发现其他使用 AuctionKing 的玩家。", SYNC_STATE_wait = "连接中 ...", SYNC_STATE_off = "已在设置中关闭。",
	NO_HISTORY = "还没有价格历史。每次扫描都会增加。",

	SEARCH = "搜索", SEARCH_HINT = "物品名称", SEARCHING = "搜索中 ...", SEARCH_START = "输入名称或选择分类。", NO_RESULTS = "没有找到。", ALL_CLASSES = "所有分类", STORED_NOW = "已知价格，搜索中 ...", ALL_QUALITIES = "所有品质", USABLE = "仅可用物品", RESULTS = "%s个结果", STORED = "已存价格：%s种物品", NO_DATA = "还没有价格。去一次拍卖师那里，扫描会自动开始。",
	OFFERS = "%d个报价", NO_OFFERS = "目前没有人出售。", OFFERS_AWAY = "实时报价需在拍卖师处查看。", YOURS = "你的", ONLY_BID = "仅竞标：", REFRESH = "刷新",
	BUY = "购买", BID = "竞标", BUY_NOW = "立即购买", BUY_ONE = "购买此拍卖", BID_ONE = "提交此竞标", ASKING_PRICE = "正在查询最终价格 ...", QUOTE = "%s个，平均每个%s", ONLY_LEFT = "仅有%s个在售", CHOSEN = "已选：%s个，共%s", CHOOSE_OFFER = "请在左侧选择报价。",
	WARN_HIGH = "注意：这是平时价格的%d%%（%s）。", NO_MONEY = "你的金币不够。", BOUGHT = "完成。物品已寄到邮箱。", BUY_FAILED = "没有成功。报价可能已经没了。", ADD_TO_LIST = "加入购物清单", ADDED = "%s已加入\"%s\"。",

	IN_BAGS = "你的背包", WORTH = "价值", NOTHING_TO_SELL = "背包里没有可以在拍卖行出售的物品。", CHOOSE_ITEM = "在左侧选择物品，价格会自动建议。", SELL_AWAY = "这里显示背包的价值。出售需前往拍卖师处。",
	PRICE_EACH = "单价", DURATION = "时限", DURATION_1 = "2小时", DURATION_2 = "8小时", DURATION_3 = "24小时", DEPOSIT = "保证金", YOU_GET = "你将获得", POST = "创建拍卖", OTHERS = "其他报价", NO_OTHERS = "没有其他人出售。",
	WHY_OWN = "你自己的价格已是最低", WHY_MATCH = "与最低报价相同", WHY_UNDER = "略低于最低报价", WHY_USUAL = "无人出售：按平时价格", WHY_VENDOR = "比卖给商人划算的最低价", WHY_NONE = "尚无已知价格",
	MERCHANT = "商人", MERCHANT_SELLS = "商人售价", VENDOR_MORE = "卖给商人多得%s", AH_MORE = "拍卖行多得%s", VENDOR_SAVES = "向商人购买可省%s", AH_SAVES = "在拍卖行购买可省%s", SAME = "没有差别", OTHERS_BELOW = "其他人的要价低于商人收购价", REALLY_SELL = "确定要在这里出售吗？", REALLY_BUY = "确定要在这里购买吗？", SELL_ANYWAY = "仍要出售", BUY_ANYWAY = "仍要购买",
	PAGE_upgrades = "装备提升", UP_NOW = "现在可用", UP_LATER = "即将可用", UP_GAIN = "提升", UP_LEVEL = "等级", UP_PER = "每金币", SLOT = "部位", ALL_SLOTS = "所有部位", UP_BEST = "每个部位只看最佳", UP_ABOUT = "由 Forever Leveling BiS 评分。“BiS”是该部位能买到的最佳装备。", UP_EMPTY = "目前没有适合你的提升装备在售。", UP_WAIT = "正在评估装备 ...", UP_NEED = "需要插件 Forever Leveling BiS。",
	DUST = "分解价值", DUST_MORE = "分解大约多赚 %s", VIEW_dust = "适合分解", ABOUT_dust = "分解后价值高于售价的装备。数值为平均值，加载数据时列表会逐渐填满。", S_tipDust = "分解的平均价值", S_warnSellDust = "分解更划算时提醒", D_warnSellDust = "仅限会分解的角色。", PAGE_watch = "提醒", WATCH_START = "开始搜索", WATCH_STOP = "停止搜索", WATCH_ON = "搜索中：第 %d 轮，已检查 %s 个商品", WATCH_WAITS = "你在搜索、购买或出售时会暂停。", ABOUT_watch = "拍卖行打开时会不断搜索。买什么由你决定。", HITS = "发现", WISHES = "心愿价", ABOUT_wishes = "设定你愿意支付的最高价。达到或低于该价格时会提醒。",
	REASON = "原因", WHY_HIT_wish = "心愿价", WHY_HIT_vendor = "商人出价更高", WHY_HIT_dust = "分解", WHY_HIT_usual = "远低于常价", FOUND = "发现时间", HITS_NONE = "暂时没有好货，继续搜索中。", HITS_OFF = "开始搜索后，好货会显示在这里。", WISH = "心愿价", WISH_SET = "设定心愿价", WISHES_EMPTY = "还没有心愿。请在上方搜索物品。", HEAD_ALARM = "低价提醒",
	S_alarmAuto = "在拍卖师处自动开始", S_alarmVendor = "商人收购价更高的商品", S_alarmDust = "分解更值钱的装备", S_alarmUsual = "远低于平常价格的商品", S_alarmPercent = "最高为平常价格的", S_alarmProfit = "最低利润", S_alarmSound = "播放声音", S_alarmPopup = "在屏幕上显示消息", MARK_GOOD = "勾选划算的", MARK_GOOD_TIP = "勾选所有在这里比卖给商人或分解更赚的物品。", UNMARK = "取消勾选", SELL_MARKED = "出售已勾选", SELL_MARKED_TIP = "逐个处理已勾选的物品。按游戏规定，每次拍卖需要点击一次。", SKIP = "跳过", RUN_POST = "上架 (%d/%d)", RUN_END = "结束", RUN_DONE = "完成：%d 个拍卖，共 %s。",
	HIDE_TIP = "出售时隐藏", HIDE_HINT = "右键点击可从此列表隐藏物品。", HIDDEN_ITEMS = "已隐藏", HIDDEN_DONE = "出售时已隐藏：%s", S_hideAll = "隐藏的物品对所有角色生效", WAIT = "请稍候 ...", NO_ANSWER = "拍卖行没有回应，请重试。",
	HIDE_PICK = "隐藏", HIDE_PICK_TIP = "点击出售时不想看到的物品，再次点击可恢复。", VISIBLE = "显示", SCAN_PAUSED = "扫描已暂停",
	TO_ALARM = "加入提醒列表", ALARM_AT = "%s 时提醒", WISH_ASK = "价格达到或低于此数时会通知你。", WISH_SAVED = "已为 %s 设置提醒：%s。", WATCH_SEARCH = "搜索物品", WISH_PICK = "在上方搜索物品，或点击一个来设定价格。", S_alarmWishes = "始终关注心愿价", D_alarmWishes = "在拍卖师处每分钟一次，即使提醒已关闭。",
	BLOCKED = "游戏没有接受这次点击，请再点一次。",
	TOO_MANY = "你只有%d个。", WARN_LOW = "仅为平时价格的%d%%", POST_ASK = "%s个，每个%s", POST_WARNING = "游戏要求你确认此拍卖。", POSTED = "%s已上架。", POST_FAILED = "拍卖行拒绝了此操作。",

	MY_AUCTIONS = "拍卖", MY_BIDS = "竞标", SOLD = "已售出", HAS_BID = "有人竞标", UNDERCUT = "被压价", CHEAPEST_IS_YOU = "最低价", NO_AUCTIONS = "你没有进行中的拍卖。", NO_BIDS = "你没有进行中的竞标。", CURRENT_BID = "当前竞标", BUYOUT = "一口价", HIGHEST = "最高出价", OUTBID = "被超过",
	CHECK = "检查价格", CHECK_TIP = "将每个拍卖与其他卖家的最低报价比较。", CHECKING = "检查中：%d%%", NEXT_UNDERCUT = "取回下一个被压价的", NEXT_UNDERCUT_TIP = "按游戏要求，每个拍卖点击一次。", TAKE_BACK = "取回", SHOW_OFFERS = "查看报价", CANCEL_ASK = "取回此拍卖？保证金将损失。", CANCEL_COST = "费用为%s。", CANCELED = "拍卖已取回。", CANT_CANCEL = "此拍卖无法取回。", MINE_INFO = "在售：%s    已售出：%s    被压价：%d",

	VIEW_deals = "特价", VIEW_vendor = "转卖商人", VIEW_up = "上涨", VIEW_down = "下跌", VIEW_all = "全部", FILTER = "筛选", CHANGE = "变化", PROFIT = "利润", NOTHING_FOUND = "没有找到。", NEED_DAYS = "至少需要三天的价格。",
	ABOUT_deals = "远低于平时价格的报价。利润已扣除拍卖行抽成。界限可在设置中调整。", ABOUT_vendor = "商人收购价更高的报价。列表会随物品数据载入而补充。", ABOUT_up = "比平时至少贵15%的物品。", ABOUT_down = "比平时至少便宜15%的物品。", ABOUT_all = "所有在售物品。点击物品查看历史。",

	RECIPE = "配方", MARGIN = "利润率", ALL_PROFESSIONS = "所有专业", WITH_SKILL = "可提升技能", WITH_PROFIT = "仅有利润的", NO_RECIPES = "打开一次你的专业窗口，之后会在这里计算你的配方。", CHOOSE_RECIPE = "在左侧选择配方。", HOW_OFTEN = "制造次数", MATERIAL = "材料", HAVE_NEED = "拥有", SALE_PRICE = "扣费后售价", MATS_TO_LIST = "缺少的加入清单", HAVE_ALL = "材料已齐全。",
	LEVEL_0 = "几乎总能提升技能", LEVEL_1 = "经常提升技能", LEVEL_2 = "很少提升技能", LEVEL_3 = "不提升技能",

	LIST_FIRST = "购物清单", LIST_NEW = "新清单", LIST_NAME = "请先输入新清单的名称。", LIST_DELETE = "删除此清单", LIST_EMPTY = "清单是空的。可在下方添加，或使用物品上的按钮。", LIST_ADD = "按名称添加物品", SEARCH_ALL = "搜索全部", NEED = "需要", HAVE = "拥有", MISSING_COST = "缺少部分的花费",
	DAYS_1 = "今天", DAYS_7 = "7天", DAYS_30 = "30天", DAYS_ALL = "全部", EARNED = "收入", SPENT = "支出", FEES = "保证金", BALANCE = "结余", KIND_SALE = "售出", KIND_BUY = "购入", KIND_FEE = "保证金", MONEY = "金额", CHARACTER = "角色", WHEN = "时间", LEDGER_EMPTY = "还没有记录。打开邮箱时会记入售出。", LEDGER_OFF = "账本已在设置中关闭。",

	HEAD_GENERAL = "通用", HEAD_SCANNING = "市场数据", HEAD_SYNC = "实时同步", HEAD_TOOLTIPS = "鼠标提示", HEAD_SELLING = "出售", HEAD_BUYING = "购买", HEAD_DEALS = "特价", HEAD_CRAFTING = "制造", HEAD_DATA = "已存数据",
	S_replace = "替换游戏的拍卖行窗口", D_replace = "关闭后，可用默认窗口上方的按钮打开 AuctionKing。", S_startPage = "首页", S_keepPage = "改为打开上次使用的页面", S_scale = "大小", S_opacity = "背景不透明度", S_theme = "主题", S_animations = "动画", THEME_COLOR = "主题颜色", THEME_royal = "皇家金辉", THEME_emerald = "翡翠森林", THEME_ember = "烈焰之心", THEME_frost = "冰封群峰", THEME_arcane = "奥术法阵", THEME_lion = "雄狮城堡", THEME_warband = "战争营地", THEME_tavern = "老酒馆", S_accent = "颜色", S_coinIcons = "用图标显示钱币", S_sound = "点击音效", S_minimap = "小地图按钮",
	S_autoScan = "在拍卖师处自动扫描", D_autoScan = "每次到访都会开始完整扫描。游戏允许每15分钟一次。", S_rescan = "窗口打开时持续扫描", S_quickScan = "其间进行快速扫描", D_quickScan = "完整扫描需要等待时，读取搜索的所有页面。", S_quickEvery = "价格早于此时间则快速扫描", S_speed = "处理速度", SPEED_1 = "温和", SPEED_2 = "普通", SPEED_3 = "快速", S_scanChat = "扫描后在聊天中提示",
	S_sync = "与谁共享价格", SYNC_all = "我的拍卖行的所有玩家", SYNC_guild = "仅我的公会", SYNC_off = "不共享", S_syncFriends = "也通过好友和队伍", D_syncFriends = "使用此插件的好友和队友也会直接收到价格，这样可以连接不同服务器的玩家。", S_syncSend = "发送我的价格", D_syncSend = "只通过隐藏的插件频道发送价格和数量。", S_syncReceive = "接收他人的价格", S_syncGuard = "忽略不可能的价格", D_syncGuard = "高于或低于已知价格20倍的价格不会采用。", S_syncCombat = "战斗中也发送", S_syncChat = "收到新价格时在聊天中提示",
	S_tip = "在物品提示中显示价格", S_tipMin = "最低价", S_tipUsual = "平时价格", S_tipCount = "在售数量", S_tipStack = "按住Shift显示整组价格", S_tipVendor = "商人收购价", S_tipCraft = "制造成本", S_tipAge = "价格的时间",
	S_undercut = "建议价格", UNDERCUT_copper = "低于最低价，固定金额", UNDERCUT_percent = "低于最低价，按百分比", UNDERCUT_match = "与最低价相同", S_undercutCopper = "降低金额", S_undercutPercent = "降低百分比", S_matchGoods = "材料从不压价", D_matchGoods = "可堆叠的物品，相同价格就够了。", S_duration = "时限", S_fallback = "无人出售该物品时", D_fallback = "此时建议平时价格的这个比例。", S_floorVendor = "建议价不低于商人收购价", S_warnLow = "低于平时价格的此比例时警告", S_fullStack = "默认使用全部数量", S_nextItem = "出售后转到下一件物品", S_confirmPost = "创建拍卖前总是询问",
	S_warnSellVendor = "商人出价更高时警告", D_warnSellVendor = "创建收益低于商人的拍卖前会询问。", S_warnBuyVendor = "商人售价更低时警告", D_warnBuyVendor = "包括常见商品和你在商人处见过的所有物品。",
	S_confirmBuy = "购买单个拍卖前询问", D_confirmBuy = "材料总会先显示最终价格。", S_warnHigh = "高于平时价格的此比例时警告",
	S_dealPercent = "不超过平时价格的此比例", S_dealProfit = "至少这么多利润", S_dealCount = "至少这么多在售", S_dealVendor = "包含商人收购价更高的报价",
	S_matsCraft = "按自制材料计算", D_matsCraft = "当制造材料比购买便宜时。", S_cut = "拍卖行抽成",
	S_history = "价格历史保留", S_ledger = "记录账本", S_ledgerDays = "账本记录保留", DATA_INFO = "此拍卖行：已知%s种物品，%s种在售，更新于%s。", DELETE_DATA = "删除此拍卖行的价格", DELETE_DATA_SUB = "价格和历史将被清除。", RESET = "重置所有设置", RESET_SUB = "价格、清单和账本会保留。", OWN_COLOR = "自选颜色", VERSION = "版本 %s",

	WELCOME = "你的新拍卖行。在每个拍卖师处都会自动打开。", W_START = "开始",
	W_SCAN = "价格始终最新", W_SCAN_TEXT = "每次拜访拍卖师都会扫描整个市场。你能看到平时价格、历史和数据的时间。",
	W_SYNC = "来自他人的实时价格", W_SYNC_TEXT = "如果其他使用此插件的玩家扫描了你的拍卖行，你也会得到价格。即使身处森林深处。",
	W_BUY = "明明白白地购买", W_BUY_TEXT = "每个报价都与平时价格比较。付款前总能看到总额。",
	W_SELL = "几秒内出售", W_SELL_TEXT = "点击背包中的物品，价格、数量和时限已经填好。",
	W_CRAFT = "划算的制造", W_CRAFT_TEXT = "打开一次专业窗口，就能看到哪些配方有利润或能便宜地提升技能。",
	W_LEDGER = "金币一目了然", W_LEDGER_TEXT = "账本显示你的收入和支出。购物清单知道还缺什么。",
	W_OTHERS = "你在使用其他拍卖行插件吗？请关闭它们，否则会打开多个窗口，扫描也会互相干扰。",

	PAGE_mastercraft = "Mastercraft", MC_SCAN = "扫描价格", MC_STOP = "停止扫描", MC_SCAN_TIP = "启动 Mastercraft 的价格扫描，与标准窗口上的标签相同。AuctionKing 的快速扫描会在此期间等待。", MC_TRACKER = "物品清单", MC_TRACKER_TIP = "在此窗口旁显示或隐藏 Mastercraft 的清单。", MC_FOR = "用于", MC_ABOUT = "清单中还缺少的物品和实时价格。点击物品即可购买。", MC_EMPTY = "你在 Mastercraft 中的清单是空的。在那里追踪配方或物品，它就会出现在这里。", MC_NEED = "需要插件 Mastercraft。", MC_home = "主页", MC_professions = "专业", MC_crafters = "工匠", MC_gold = "金币", MC_codex = "图鉴", MC_suggestions = "建议", MC_cooldowns = "冷却", MC_alts = "小号",
	MINIMAP_CLICK = "点击：打开 AuctionKing", MINIMAP_RIGHT = "右键：设置",
	SLASH_HELP = "命令：", SLASH_OPEN = "打开窗口", SLASH_SCAN = "扫描拍卖行", SLASH_WORD = "<物品>", SLASH_SEARCH = "搜索物品",
}
for k, v in pairs(L) do ns.L[k] = v end
