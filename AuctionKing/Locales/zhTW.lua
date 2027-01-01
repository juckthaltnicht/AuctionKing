if GetLocale() ~= "zhTW" then return end
local _, ns = ...

local L = {
	GOLD = "金", SILVER = "銀", COPPER = "銅", T_NOW = "不到1分鐘", T_MIN = "%d分鐘", T_HOUR = "%d小時", T_DAY = "%d天", DAYS = "%d天", JUST_NOW = "剛剛", AGO = "%s前", NEVER = "從未", LOADING = "載入中 ...",
	OK = "確定", CANCEL = "取消", CLOSE = "關閉", DELETE = "刪除", BACK = "返回", ALL = "全部", NEW = "新增", REMOVE = "移除",
	-- Hourly prices
	H_TITLE = "無論你在哪裡，每小時都有最新價格？", H_TEXT = "一個免費的 Windows 小程式每小時取得一次你所在拍賣場的價格。即使遠離拍賣場，AuctionKing 也會在遊戲中載入它們。來源：Forever AH (forever-ah.com)，資料：暴雪 Battle.net API。", H_POINT1 = "無需帳號和密碼。它只讀取價格，不會傳送關於你或你角色的任何資訊。", H_POINT2 = "你也在幫助與你相連的玩家：他們會從你這裡得到價格。", H_POINT3 = "並非必需：沒有它，AuctionKing 會使用你的掃描和其他玩家的價格。", H_YES = "好，告訴我怎麼做", H_NO = "不用了，謝謝", H_LATER = "你隨時可以在設定中找到它。", H_HOW = "設定每小時價格", H_STEP1 = "用 Ctrl+C 複製此網址並在瀏覽器中開啟：", H_STEP2 = "下載檔案 AuctionKing-Companion，解壓縮後按兩下 AuctionKing-Companion.cmd。", H_STEP3 = "完全關閉遊戲。當程式顯示「Ready」後，重新啟動遊戲。", H_WARN = "首次啟動時 Windows 可能會發出警告，因為該程式免費且未簽署。你可以在該頁面閱讀它的全部程式碼。", H_DONE = "完成", H_ON = "每小時價格：已啟用，最新清單：%s", H_OLD = "每小時價格：最新清單：%s。輔助程式在執行嗎？", H_NONE = "每小時價格：未設定", H_WAIT = "每小時價格：正在等待第一份清單", H_OFF = "每小時價格：已關閉",
	SOLD_DAY = "每日售出", S_tipSold = "每日售出數量", S_web = "使用 Forever AH 每小時的價格", D_web = "需要 AuctionKing 輔助程式，無需註冊。來源：Forever AH (forever-ah.com)、暴雪 Battle.net API。", WEB_OLD = "這些價格已超過一小時。新價格來自掃描、其他玩家或輔助程式。", PAGE_home = "總覽", HELLO = "你好，%s！", MY_GOLD = "你的金幣", LAST_DAYS = "最近 14 天", SEE_ALL = "顯示全部", TREND = "走勢", PAGE_buy = "購買", PAGE_sell = "出售", PAGE_mine = "我的拍賣", PAGE_market = "市場", PAGE_craft = "製造", PAGE_lists = "購物清單", PAGE_ledger = "帳本", PAGE_gear = "設定", PAGE_news = "新內容", PAGE_welcome = "歡迎",
	ITEM = "物品", AMOUNT = "數量", PRICE = "價格", CHEAPEST = "最低價", USUAL = "平時價格", OF_USUAL = "佔平時", FOR_SALE = "販售中", VENDOR = "商人收購價", CRAFT_COST = "製造成本", UPDATED = "更新", NOT_LISTED = "無", NOT_SEEN = "在此拍賣場從未見過",
	TIME_LEFT = "剩餘時間", BAND_SHORT = "不到30分鐘", BAND_MEDIUM = "不到2小時", BAND_LONG = "不到12小時", BAND_VERYLONG = "超過12小時", STATE = "狀態", TOTAL = "合計", LEVEL = "等級",

	SCAN = "立即掃描", SCAN_TIP = "讀取拍賣場的全部價格。遊戲每15分鐘為每個帳號提供一次完整清單。其間由快速掃描讀取搜尋的所有頁面。", SCAN_WAIT = "距下次完整掃描還有%s", SCANNING_FULL = "完整掃描 ...", SCANNING_QUICK = "快速掃描 ...",
	SCAN_DONE = "完整掃描完成：%s個拍賣。", SCAN_DONE_QUICK = "快速掃描完成：%s種物品。", SCAN_FAILED = "拍賣場沒有回應。稍後會自動重試。", SCAN_STOPPED = "掃描已停止。",
	NEED_AH = "只能在拍賣師處使用。", BUSY = "拍賣場忙碌中，請稍後再點一次。", GAME_WINDOW = "預設視窗", GAME_WINDOW_TIP = "顯示遊戲內建的拍賣場視窗。點一下即可返回這裡。",
	DATA_AGE = "價格：%s", PLAYERS = "已連線玩家", SYNC = "即時同步", SYNC_ON = "線上玩家：%d", SYNC_ALONE = "沒有其他人在線上", SYNC_SENDING = "正在傳送價格", SYNC_RECEIVING = "正在接收價格：%d%%", SYNC_LAST = "上次接收", SYNC_COUNT = "已接收價格", SYNC_GOT = "來自%s的新價格，掃描於%s。",
	SYNC_STATE_on = "正在與此拍賣場的其他玩家分享價格。", SYNC_STATE_alone = "已就緒。尚未發現其他使用 AuctionKing 的玩家。", SYNC_STATE_wait = "連線中 ...", SYNC_STATE_off = "已在設定中關閉。",
	NO_HISTORY = "還沒有價格紀錄。每次掃描都會增加。",

	SEARCH = "搜尋", SEARCH_HINT = "物品名稱", SEARCHING = "搜尋中 ...", SEARCH_START = "輸入名稱或選擇分類。", NO_RESULTS = "沒有找到。", ALL_CLASSES = "所有分類", STORED_NOW = "已知價格，搜尋中 ...", ALL_QUALITIES = "所有品質", USABLE = "僅可用物品", RESULTS = "%s個結果", STORED = "已存價格：%s種物品", NO_DATA = "還沒有價格。去一次拍賣師那裡，掃描會自動開始。",
	OFFERS = "%d個報價", NO_OFFERS = "目前沒有人販售。", OFFERS_AWAY = "即時報價需在拍賣師處查看。", YOURS = "你的", ONLY_BID = "僅競標：", REFRESH = "重新整理",
	BUY = "購買", BID = "競標", BUY_NOW = "立即購買", BUY_ONE = "購買此拍賣", BID_ONE = "提交此競標", ASKING_PRICE = "正在查詢最終價格 ...", QUOTE = "%s個，平均每個%s", ONLY_LEFT = "僅有%s個販售中", CHOSEN = "已選：%s個，共%s", CHOOSE_OFFER = "請在左側選擇報價。",
	WARN_HIGH = "注意：這是平時價格的%d%%（%s）。", NO_MONEY = "你的金幣不夠。", BOUGHT = "完成。物品已寄到信箱。", BUY_FAILED = "沒有成功。報價可能已經沒了。", ADD_TO_LIST = "加入購物清單", ADDED = "%s已加入\"%s\"。",

	IN_BAGS = "你的背包", WORTH = "價值", NOTHING_TO_SELL = "背包裡沒有可以在拍賣場出售的物品。", CHOOSE_ITEM = "在左側選擇物品，價格會自動建議。", SELL_AWAY = "這裡顯示背包的價值。出售需前往拍賣師處。",
	PRICE_EACH = "單價", DURATION = "期限", DURATION_1 = "2小時", DURATION_2 = "8小時", DURATION_3 = "24小時", DEPOSIT = "保證金", YOU_GET = "你將獲得", POST = "建立拍賣", OTHERS = "其他報價", NO_OTHERS = "沒有其他人販售。",
	WHY_OWN = "你自己的價格已是最低", WHY_MATCH = "與最低報價相同", WHY_UNDER = "略低於最低報價", WHY_USUAL = "無人販售：按平時價格", WHY_VENDOR = "比賣給商人划算的最低價", WHY_NONE = "尚無已知價格",
	MERCHANT = "商人", MERCHANT_SELLS = "商人售價", VENDOR_MORE = "賣給商人多得%s", AH_MORE = "拍賣場多得%s", VENDOR_SAVES = "向商人購買可省%s", AH_SAVES = "在拍賣場購買可省%s", SAME = "沒有差別", OTHERS_BELOW = "其他人的要價低於商人收購價", REALLY_SELL = "確定要在這裡出售嗎？", REALLY_BUY = "確定要在這裡購買嗎？", SELL_ANYWAY = "仍要出售", BUY_ANYWAY = "仍要購買",
	PAGE_upgrades = "裝備提升", UP_NOW = "現在可用", UP_LATER = "即將可用", UP_GAIN = "提升", UP_LEVEL = "等級", UP_PER = "每金幣", SLOT = "部位", ALL_SLOTS = "所有部位", UP_BEST = "每個部位只看最佳", UP_ABOUT = "由 Forever Leveling BiS 評分。「BiS」是該部位能買到的最佳裝備。", UP_EMPTY = "目前沒有適合你的提升裝備販售中。", UP_WAIT = "正在評估裝備 ...", UP_NEED = "需要插件 Forever Leveling BiS。",
	DUST = "分解價值", DUST_MORE = "分解大約多賺 %s", VIEW_dust = "適合分解", ABOUT_dust = "分解後價值高於售價的裝備。數值為平均值，載入資料時清單會逐漸填滿。", S_tipDust = "分解的平均價值", S_warnSellDust = "分解更划算時提醒", D_warnSellDust = "僅限會分解的角色。", PAGE_watch = "提醒", WATCH_START = "開始搜尋", WATCH_STOP = "停止搜尋", WATCH_ON = "搜尋中：第 %d 輪，已檢查 %s 個商品", WATCH_WAITS = "你在搜尋、購買或出售時會暫停。", ABOUT_watch = "拍賣場開啟時會不斷搜尋。買什麼由你決定。", HITS = "發現", WISHES = "心願價", ABOUT_wishes = "設定你願意支付的最高價。達到或低於該價格時會提醒。",
	REASON = "原因", WHY_HIT_wish = "心願價", WHY_HIT_vendor = "商人出價更高", WHY_HIT_dust = "分解", WHY_HIT_usual = "遠低於常價", FOUND = "發現時間", HITS_NONE = "暫時沒有好貨，繼續搜尋中。", HITS_OFF = "開始搜尋後，好貨會顯示在這裡。", WISH = "心願價", WISH_SET = "設定心願價", WISHES_EMPTY = "還沒有心願。請在上方搜尋物品。", HEAD_ALARM = "低價提醒",
	S_alarmAuto = "在拍賣師處自動開始", S_alarmVendor = "商人收購價更高的商品", S_alarmDust = "分解更值錢的裝備", S_alarmUsual = "遠低於平常價格的商品", S_alarmPercent = "最高為平常價格的", S_alarmProfit = "最低利潤", S_alarmSound = "播放聲音", S_alarmPopup = "在螢幕上顯示訊息", MARK_GOOD = "勾選划算的", MARK_GOOD_TIP = "勾選所有在這裡比賣給商人或分解更賺的物品。", UNMARK = "取消勾選", SELL_MARKED = "出售已勾選", SELL_MARKED_TIP = "逐一處理已勾選的物品。依遊戲規定，每次拍賣需要點擊一次。", SKIP = "跳過", RUN_POST = "上架 (%d/%d)", RUN_END = "結束", RUN_DONE = "完成：%d 個拍賣，共 %s。",
	HIDE_TIP = "出售時隱藏", HIDE_HINT = "右鍵點擊可從此清單隱藏物品。", HIDDEN_ITEMS = "已隱藏", HIDDEN_DONE = "出售時已隱藏：%s", S_hideAll = "隱藏的物品對所有角色生效", WAIT = "請稍候 ...", NO_ANSWER = "拍賣場沒有回應，請重試。",
	HIDE_PICK = "隱藏", HIDE_PICK_TIP = "點擊出售時不想看到的物品，再次點擊可恢復。", VISIBLE = "顯示", SCAN_PAUSED = "掃描已暫停",
	TO_ALARM = "加入提醒清單", ALARM_AT = "%s 時提醒", WISH_ASK = "價格達到或低於此數時會通知你。", WISH_SAVED = "已為 %s 設定提醒：%s。", WATCH_SEARCH = "搜尋物品", WISH_PICK = "在上方搜尋物品，或點擊一個來設定價格。", S_alarmWishes = "始終關注心願價", D_alarmWishes = "在拍賣師處每分鐘一次，即使提醒已關閉。",
	BLOCKED = "遊戲沒有接受這次點擊，請再點一次。",
	TOO_MANY = "你只有%d個。", WARN_LOW = "僅為平時價格的%d%%", POST_ASK = "%s個，每個%s", POST_WARNING = "遊戲要求你確認此拍賣。", POSTED = "%s已上架。", POST_FAILED = "拍賣場拒絕了此操作。",

	MY_AUCTIONS = "拍賣", MY_BIDS = "競標", SOLD = "已售出", HAS_BID = "有人競標", UNDERCUT = "被削價", CHEAPEST_IS_YOU = "最低價", NO_AUCTIONS = "你沒有進行中的拍賣。", NO_BIDS = "你沒有進行中的競標。", CURRENT_BID = "目前競標", BUYOUT = "直購價", HIGHEST = "最高出價", OUTBID = "被超過",
	CHECK = "檢查價格", CHECK_TIP = "將每個拍賣與其他賣家的最低報價比較。", CHECKING = "檢查中：%d%%", NEXT_UNDERCUT = "取回下一個被削價的", NEXT_UNDERCUT_TIP = "依遊戲要求，每個拍賣點擊一次。", TAKE_BACK = "取回", SHOW_OFFERS = "查看報價", CANCEL_ASK = "取回此拍賣？保證金將損失。", CANCEL_COST = "費用為%s。", CANCELED = "拍賣已取回。", CANT_CANCEL = "此拍賣無法取回。", MINE_INFO = "販售中：%s    已售出：%s    被削價：%d",

	VIEW_deals = "特價", VIEW_vendor = "轉賣商人", VIEW_up = "上漲", VIEW_down = "下跌", VIEW_all = "全部", FILTER = "篩選", CHANGE = "變化", PROFIT = "利潤", NOTHING_FOUND = "沒有找到。", NEED_DAYS = "至少需要三天的價格。",
	ABOUT_deals = "遠低於平時價格的報價。利潤已扣除拍賣場抽成。界限可在設定中調整。", ABOUT_vendor = "商人收購價更高的報價。清單會隨物品資料載入而補充。", ABOUT_up = "比平時至少貴15%的物品。", ABOUT_down = "比平時至少便宜15%的物品。", ABOUT_all = "所有販售中的物品。點擊物品查看紀錄。",

	RECIPE = "配方", MARGIN = "利潤率", ALL_PROFESSIONS = "所有專業", WITH_SKILL = "可提升技能", WITH_PROFIT = "僅有利潤的", NO_RECIPES = "打開一次你的專業視窗，之後會在這裡計算你的配方。", CHOOSE_RECIPE = "在左側選擇配方。", HOW_OFTEN = "製造次數", MATERIAL = "材料", HAVE_NEED = "擁有", SALE_PRICE = "扣費後售價", MATS_TO_LIST = "缺少的加入清單", HAVE_ALL = "材料已齊全。",
	LEVEL_0 = "幾乎總能提升技能", LEVEL_1 = "經常提升技能", LEVEL_2 = "很少提升技能", LEVEL_3 = "不提升技能",

	LIST_FIRST = "購物清單", LIST_NEW = "新清單", LIST_NAME = "請先輸入新清單的名稱。", LIST_DELETE = "刪除此清單", LIST_EMPTY = "清單是空的。可在下方新增，或使用物品上的按鈕。", LIST_ADD = "按名稱新增物品", SEARCH_ALL = "搜尋全部", NEED = "需要", HAVE = "擁有", MISSING_COST = "缺少部分的花費",
	DAYS_1 = "今天", DAYS_7 = "7天", DAYS_30 = "30天", DAYS_ALL = "全部", EARNED = "收入", SPENT = "支出", FEES = "保證金", BALANCE = "結餘", KIND_SALE = "售出", KIND_BUY = "購入", KIND_FEE = "保證金", MONEY = "金額", CHARACTER = "角色", WHEN = "時間", LEDGER_EMPTY = "還沒有紀錄。打開信箱時會記入售出。", LEDGER_OFF = "帳本已在設定中關閉。",

	HEAD_GENERAL = "一般", HEAD_SCANNING = "市場資料", HEAD_SYNC = "即時同步", HEAD_TOOLTIPS = "浮動提示", HEAD_SELLING = "出售", HEAD_BUYING = "購買", HEAD_DEALS = "特價", HEAD_CRAFTING = "製造", HEAD_DATA = "已存資料",
	S_replace = "取代遊戲的拍賣場視窗", D_replace = "關閉後，可用預設視窗上方的按鈕打開 AuctionKing。", S_startPage = "首頁", S_keepPage = "改為打開上次使用的頁面", S_scale = "大小", S_opacity = "背景不透明度", S_theme = "主題", S_animations = "動畫", THEME_COLOR = "主題顏色", THEME_royal = "皇家金輝", THEME_emerald = "翡翠森林", THEME_ember = "烈焰之心", THEME_frost = "冰封群峰", THEME_arcane = "秘法法陣", THEME_lion = "雄獅城堡", THEME_warband = "戰爭營地", THEME_tavern = "老酒館", S_accent = "顏色", S_coinIcons = "用圖示顯示錢幣", S_sound = "點擊音效", S_minimap = "小地圖按鈕",
	S_autoScan = "在拍賣師處自動掃描", D_autoScan = "每次到訪都會開始完整掃描。遊戲允許每15分鐘一次。", S_rescan = "視窗打開時持續掃描", S_quickScan = "其間進行快速掃描", D_quickScan = "完整掃描需要等待時，讀取搜尋的所有頁面。", S_quickEvery = "價格早於此時間則快速掃描", S_speed = "處理速度", SPEED_1 = "溫和", SPEED_2 = "普通", SPEED_3 = "快速", S_scanChat = "掃描後在聊天中提示",
	S_sync = "與誰分享價格", SYNC_all = "我的拍賣場的所有玩家", SYNC_guild = "僅我的公會", SYNC_off = "不分享", S_syncFriends = "也透過好友和隊伍", D_syncFriends = "使用此插件的好友和隊友也會直接收到價格，這樣可以連接不同伺服器的玩家。", S_syncSend = "傳送我的價格", D_syncSend = "只透過隱藏的插件頻道傳送價格和數量。", S_syncReceive = "接收他人的價格", S_syncGuard = "忽略不可能的價格", D_syncGuard = "高於或低於已知價格20倍的價格不會採用。", S_syncCombat = "戰鬥中也傳送", S_syncChat = "收到新價格時在聊天中提示",
	S_tip = "在物品提示中顯示價格", S_tipMin = "最低價", S_tipUsual = "平時價格", S_tipCount = "販售數量", S_tipStack = "按住Shift顯示整組價格", S_tipVendor = "商人收購價", S_tipCraft = "製造成本", S_tipAge = "價格的時間",
	S_undercut = "建議價格", UNDERCUT_copper = "低於最低價，固定金額", UNDERCUT_percent = "低於最低價，按百分比", UNDERCUT_match = "與最低價相同", S_undercutCopper = "降低金額", S_undercutPercent = "降低百分比", S_matchGoods = "材料從不削價", D_matchGoods = "可堆疊的物品，相同價格就夠了。", S_duration = "期限", S_fallback = "無人販售該物品時", D_fallback = "此時建議平時價格的這個比例。", S_floorVendor = "建議價不低於商人收購價", S_warnLow = "低於平時價格的此比例時警告", S_fullStack = "預設使用全部數量", S_nextItem = "出售後轉到下一件物品", S_confirmPost = "建立拍賣前總是詢問",
	S_warnSellVendor = "商人出價更高時警告", D_warnSellVendor = "建立收益低於商人的拍賣前會詢問。", S_warnBuyVendor = "商人售價更低時警告", D_warnBuyVendor = "包括常見商品和你在商人處見過的所有物品。",
	S_confirmBuy = "購買單個拍賣前詢問", D_confirmBuy = "材料總會先顯示最終價格。", S_warnHigh = "高於平時價格的此比例時警告",
	S_dealPercent = "不超過平時價格的此比例", S_dealProfit = "至少這麼多利潤", S_dealCount = "至少這麼多販售中", S_dealVendor = "包含商人收購價更高的報價",
	S_matsCraft = "按自製材料計算", D_matsCraft = "當製造材料比購買便宜時。", S_cut = "拍賣場抽成",
	S_history = "價格紀錄保留", S_ledger = "記錄帳本", S_ledgerDays = "帳本紀錄保留", DATA_INFO = "此拍賣場：已知%s種物品，%s種販售中，更新於%s。", DELETE_DATA = "刪除此拍賣場的價格", DELETE_DATA_SUB = "價格和紀錄將被清除。", RESET = "重置所有設定", RESET_SUB = "價格、清單和帳本會保留。", OWN_COLOR = "自選顏色", VERSION = "版本 %s",

	WELCOME = "你的新拍賣場。在每個拍賣師處都會自動打開。", W_START = "開始",
	W_SCAN = "價格始終最新", W_SCAN_TEXT = "每次拜訪拍賣師都會掃描整個市場。你能看到平時價格、紀錄和資料的時間。",
	W_SYNC = "來自他人的即時價格", W_SYNC_TEXT = "如果其他使用此插件的玩家掃描了你的拍賣場，你也會得到價格。即使身處森林深處。",
	W_BUY = "明明白白地購買", W_BUY_TEXT = "每個報價都與平時價格比較。付款前總能看到總額。",
	W_SELL = "幾秒內出售", W_SELL_TEXT = "點擊背包中的物品，價格、數量和期限已經填好。",
	W_CRAFT = "划算的製造", W_CRAFT_TEXT = "打開一次專業視窗，就能看到哪些配方有利潤或能便宜地提升技能。",
	W_LEDGER = "金幣一目了然", W_LEDGER_TEXT = "帳本顯示你的收入和支出。購物清單知道還缺什麼。",
	W_OTHERS = "你在使用其他拍賣場插件嗎？請關閉它們，否則會打開多個視窗，掃描也會互相干擾。",

	PAGE_mastercraft = "Mastercraft", MC_SCAN = "掃描價格", MC_STOP = "停止掃描", MC_SCAN_TIP = "啟動 Mastercraft 的價格掃描，與標準視窗上的標籤相同。AuctionKing 的快速掃描會在此期間等待。", MC_TRACKER = "物品清單", MC_TRACKER_TIP = "在此視窗旁顯示或隱藏 Mastercraft 的清單。", MC_FOR = "用於", MC_ABOUT = "清單中還缺少的物品和即時價格。點擊物品即可購買。", MC_EMPTY = "你在 Mastercraft 中的清單是空的。在那裡追蹤配方或物品，它就會出現在這裡。", MC_NEED = "需要插件 Mastercraft。", MC_home = "主頁", MC_professions = "專業", MC_crafters = "工匠", MC_gold = "金幣", MC_codex = "圖鑑", MC_suggestions = "建議", MC_cooldowns = "冷卻", MC_alts = "分身",
	MINIMAP_CLICK = "點擊：打開 AuctionKing", MINIMAP_RIGHT = "右鍵：設定",
	SLASH_HELP = "指令：", SLASH_OPEN = "打開視窗", SLASH_SCAN = "掃描拍賣場", SLASH_WORD = "<物品>", SLASH_SEARCH = "搜尋物品",
}
for k, v in pairs(L) do ns.L[k] = v end
