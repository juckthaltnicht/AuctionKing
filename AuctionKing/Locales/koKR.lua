if GetLocale() ~= "koKR" then return end
local _, ns = ...

local L = {
	GOLD = "골", SILVER = "실", COPPER = "코", T_NOW = "1분 미만", T_MIN = "%d분", T_HOUR = "%d시간", T_DAY = "%d일", DAYS = "%d일", JUST_NOW = "방금", AGO = "%s 전", NEVER = "없음", LOADING = "불러오는 중 ...",
	OK = "확인", CANCEL = "취소", CLOSE = "닫기", DELETE = "삭제", BACK = "뒤로", ALL = "모두", NEW = "새로 만들기", REMOVE = "제거",
	-- Hourly prices
	H_TITLE = "어디에 있든 매시간 새로운 가격을 받을까요?", H_TEXT = "작은 무료 Windows 프로그램이 한 시간에 한 번 내 경매장의 가격을 가져옵니다. AuctionKing은 경매장에서 멀리 있어도 게임 중에 이를 불러옵니다. 출처: Forever AH (forever-ah.com), 데이터: Blizzard Battle.net API.", H_POINT1 = "계정도 비밀번호도 필요 없습니다. 가격만 읽으며 나와 내 캐릭터에 대한 정보는 보내지 않습니다.", H_POINT2 = "연결된 플레이어에게도 도움이 됩니다. 그들은 나에게서 가격을 받습니다.", H_POINT3 = "필수는 아닙니다. 없어도 내 검색과 다른 플레이어의 가격을 사용합니다.", H_YES = "네, 방법을 보여 주세요", H_NO = "아니요, 괜찮습니다", H_LATER = "설정에서 언제든지 찾을 수 있습니다.", H_HOW = "시간별 가격 설정", H_STEP1 = "Ctrl+C로 이 주소를 복사해 브라우저에서 여세요:", H_STEP2 = "AuctionKing-Companion 파일을 내려받아 압축을 풀고 AuctionKing-Companion.cmd를 더블 클릭하세요.", H_STEP3 = "게임을 완전히 종료하세요. 프로그램에 \"Ready\"가 표시되면 게임을 다시 시작하세요.", H_WARN = "무료이고 서명되지 않은 프로그램이라 처음 실행할 때 Windows가 경고할 수 있습니다. 전체 코드는 그 페이지에서 읽을 수 있습니다.", H_DONE = "완료", H_ON = "시간별 가격: 사용 중, 마지막 목록 %s", H_OLD = "시간별 가격: 마지막 목록 %s. 도우미 프로그램이 실행 중인가요?", H_NONE = "시간별 가격: 설정되지 않음", H_WAIT = "시간별 가격: 첫 목록을 기다리는 중", H_OFF = "시간별 가격: 꺼짐",
	SOLD_DAY = "일일 판매량", S_tipSold = "하루 판매 개수", S_web = "Forever AH의 시간별 가격 사용", D_web = "AuctionKing 도우미 프로그램 필요, 가입 불필요. 출처: Forever AH (forever-ah.com), Blizzard Battle.net API.", WEB_OLD = "이 가격은 한 시간이 넘었습니다. 새 가격은 검색, 다른 플레이어 또는 도우미 프로그램에서 옵니다.", PAGE_home = "개요", HELLO = "안녕하세요, %s님!", MY_GOLD = "내 골드", LAST_DAYS = "최근 14일", SEE_ALL = "모두 보기", TREND = "추세", PAGE_buy = "구매", PAGE_sell = "판매", PAGE_mine = "내 경매", PAGE_market = "시장", PAGE_craft = "제작", PAGE_lists = "구매 목록", PAGE_ledger = "장부", PAGE_gear = "설정", PAGE_news = "새 소식", PAGE_welcome = "환영합니다",
	ITEM = "아이템", AMOUNT = "수량", PRICE = "가격", CHEAPEST = "최저가", USUAL = "평소 가격", OF_USUAL = "평소 대비", FOR_SALE = "판매 중", VENDOR = "상인 매입가", CRAFT_COST = "제작 비용", UPDATED = "갱신", NOT_LISTED = "없음", NOT_SEEN = "이 경매장에서 본 적 없음",
	TIME_LEFT = "남은 시간", BAND_SHORT = "30분 미만", BAND_MEDIUM = "2시간 미만", BAND_LONG = "12시간 미만", BAND_VERYLONG = "12시간 이상", STATE = "상태", TOTAL = "합계", LEVEL = "레벨",

	SCAN = "지금 검색", SCAN_TIP = "경매장의 모든 가격을 읽습니다. 게임은 전체 목록을 계정당 15분에 한 번만 제공합니다. 그 사이에는 빠른 검색이 모든 검색 페이지를 읽습니다.", SCAN_WAIT = "다음 전체 검색까지 %s", SCANNING_FULL = "전체 검색 중 ...", SCANNING_QUICK = "빠른 검색 중 ...",
	SCAN_DONE = "전체 검색 완료: 경매 %s개.", SCAN_DONE_QUICK = "빠른 검색 완료: 아이템 %s개.", SCAN_FAILED = "경매장이 응답하지 않았습니다. 자동으로 다시 시도합니다.", SCAN_STOPPED = "검색이 중단되었습니다.",
	NEED_AH = "경매인 앞에서만 할 수 있습니다.", BUSY = "경매장이 바쁩니다. 잠시 후 다시 클릭하세요.", GAME_WINDOW = "기본 창", GAME_WINDOW_TIP = "게임의 경매장 창을 보여 줍니다. 한 번 클릭하면 돌아옵니다.",
	DATA_AGE = "가격: %s", PLAYERS = "연결된 플레이어", SYNC = "실시간 공유", SYNC_ON = "접속 중인 플레이어: %d", SYNC_ALONE = "접속 중인 다른 사람 없음", SYNC_SENDING = "가격 보내는 중", SYNC_RECEIVING = "가격 받는 중: %d%%", SYNC_LAST = "마지막 수신", SYNC_COUNT = "받은 가격", SYNC_GOT = "%s 님의 새 가격, 검색: %s.",
	SYNC_STATE_on = "이 경매장의 다른 플레이어와 가격을 공유합니다.", SYNC_STATE_alone = "준비 완료. 아직 AuctionKing를 쓰는 다른 사람이 없습니다.", SYNC_STATE_wait = "연결 중 ...", SYNC_STATE_off = "설정에서 꺼져 있습니다.",
	NO_HISTORY = "아직 가격 기록이 없습니다. 검색할 때마다 쌓입니다.",

	SEARCH = "검색", SEARCH_HINT = "아이템 이름", SEARCHING = "검색 중 ...", SEARCH_START = "이름을 입력하거나 분류를 고르세요.", NO_RESULTS = "결과가 없습니다.", ALL_CLASSES = "모든 분류", STORED_NOW = "알려진 가격, 검색 중 ...", ALL_QUALITIES = "모든 품질", USABLE = "사용 가능만", RESULTS = "결과 %s개", STORED = "저장된 가격: %s개", NO_DATA = "아직 가격이 없습니다. 경매인을 찾아가면 검색이 자동으로 시작됩니다.",
	OFFERS = "매물 %d개", NO_OFFERS = "지금은 아무도 팔지 않습니다.", OFFERS_AWAY = "실시간 매물은 경매인 앞에서 보입니다.", YOURS = "내 것", ONLY_BID = "입찰만:", REFRESH = "새로 고침",
	BUY = "구매", BID = "입찰", BUY_NOW = "지금 구매", BUY_ONE = "이 경매 구매", BID_ONE = "이 금액으로 입찰", ASKING_PRICE = "최종 가격 확인 중 ...", QUOTE = "%s개, 평균 개당 %s", ONLY_LEFT = "매물이 %s개뿐입니다", CHOSEN = "선택: %s개, %s", CHOOSE_OFFER = "왼쪽에서 매물을 고르세요.",
	WARN_HIGH = "주의: 평소 가격의 %d%%입니다 (%s).", NO_MONEY = "골드가 부족합니다.", BOUGHT = "완료. 아이템이 우편으로 왔습니다.", BUY_FAILED = "실패했습니다. 매물이 이미 사라졌을 수 있습니다.", ADD_TO_LIST = "구매 목록에 추가", ADDED = "%s 추가됨: \"%s\".",

	IN_BAGS = "가방 속 아이템", WORTH = "가치", NOTHING_TO_SELL = "가방에 경매장에서 팔 수 있는 것이 없습니다.", CHOOSE_ITEM = "왼쪽에서 아이템을 고르세요. 가격을 제안해 드립니다.", SELL_AWAY = "가방의 가치를 보여 줍니다. 판매는 경매인 앞에서 할 수 있습니다.",
	PRICE_EACH = "개당 가격", DURATION = "기간", DURATION_1 = "2시간", DURATION_2 = "8시간", DURATION_3 = "24시간", DEPOSIT = "보증금", YOU_GET = "받는 금액", POST = "경매 올리기", OTHERS = "다른 매물", NO_OTHERS = "다른 판매자가 없습니다.",
	WHY_OWN = "내 가격이 이미 최저가입니다", WHY_MATCH = "최저가와 같은 가격", WHY_UNDER = "최저가보다 조금 낮은 가격", WHY_USUAL = "판매자 없음: 평소 가격 기준", WHY_VENDOR = "상인보다 유리한 최저 가격", WHY_NONE = "알려진 가격 없음",
	MERCHANT = "상인", MERCHANT_SELLS = "상인 판매가", VENDOR_MORE = "상인에게 팔면 %s 더 받습니다", AH_MORE = "경매장에서 %s 더 받습니다", VENDOR_SAVES = "상인에게 사면 %s 절약", AH_SAVES = "경매장에서 사면 %s 절약", SAME = "차이 없음", OTHERS_BELOW = "다른 판매자가 상인 매입가보다 싸게 팝니다", REALLY_SELL = "정말 여기에서 판매하시겠습니까?", REALLY_BUY = "정말 여기에서 구매하시겠습니까?", SELL_ANYWAY = "그래도 판매", BUY_ANYWAY = "그래도 구매",
	PAGE_upgrades = "업그레이드", UP_NOW = "지금 착용", UP_LATER = "곧 착용", UP_GAIN = "향상", UP_LEVEL = "레벨", UP_PER = "골드당", SLOT = "부위", ALL_SLOTS = "모든 부위", UP_BEST = "부위별 최고만", UP_ABOUT = "Forever Leveling BiS 평가. \"BiS\"는 부위별로 살 수 있는 최고의 장비입니다.", UP_EMPTY = "지금 판매 중인 업그레이드가 없습니다.", UP_WAIT = "장비 평가 중 ...", UP_NEED = "Forever Leveling BiS 애드온이 필요합니다.",
	DUST = "마력 추출 가치", DUST_MORE = "마력 추출이 약 %s 더 이득", VIEW_dust = "마력 추출용", ABOUT_dust = "가격보다 마력 추출 가치가 높은 장비입니다. 평균값이며, 데이터를 불러오는 동안 목록이 채워집니다.", S_tipDust = "마력 추출의 평균 가치", S_warnSellDust = "마력 추출이 더 이득이면 경고", D_warnSellDust = "마력 추출을 할 수 있는 캐릭터만 해당합니다.", PAGE_watch = "알림", WATCH_START = "검색 시작", WATCH_STOP = "검색 중지", WATCH_ON = "검색 중: %d회차, 확인한 매물 %s", WATCH_WAITS = "직접 검색, 구매, 판매하는 동안 대기합니다.", ABOUT_watch = "경매장이 열려 있는 동안 계속 검색합니다. 구매는 직접 결정하세요.", HITS = "찾은 매물", WISHES = "희망 가격", ABOUT_wishes = "최대 얼마까지 낼지 정하세요. 그 가격 이하가 되면 알립니다.",
	REASON = "이유", WHY_HIT_wish = "희망 가격", WHY_HIT_vendor = "상인이 더 줌", WHY_HIT_dust = "마력 추출", WHY_HIT_usual = "평소보다 저렴", FOUND = "발견", HITS_NONE = "아직 좋은 매물이 없습니다. 검색을 계속합니다.", HITS_OFF = "검색을 시작하세요. 좋은 매물이 여기에 표시됩니다.", WISH = "희망 가격", WISH_SET = "희망 가격 설정", WISHES_EMPTY = "희망 가격이 없습니다. 위에서 아이템을 검색하세요.", HEAD_ALARM = "특가 알림",
	S_alarmAuto = "경매인에게서 자동으로 시작", S_alarmVendor = "상인이 더 비싸게 사는 매물", S_alarmDust = "마력 추출 가치가 더 높은 장비", S_alarmUsual = "평소 가격보다 훨씬 싼 매물", S_alarmPercent = "평소 가격의 최대 비율", S_alarmProfit = "최소 이익", S_alarmSound = "소리 재생", S_alarmPopup = "화면에 메시지 표시", MARK_GOOD = "이득인 것 선택", MARK_GOOD_TIP = "상인 판매나 마력 추출보다 여기서 더 이득인 것을 모두 선택합니다.", UNMARK = "선택 해제", SELL_MARKED = "선택한 것 판매", SELL_MARKED_TIP = "선택한 아이템을 하나씩 진행합니다. 게임 규칙상 경매마다 한 번 클릭해야 합니다.", SKIP = "건너뛰기", RUN_POST = "등록 (%d/%d)", RUN_END = "끝내기", RUN_DONE = "완료: 경매 %d건, 총 %s.",
	HIDE_TIP = "판매 목록에서 숨기기", HIDE_HINT = "오른쪽 클릭하면 이 목록에서 아이템을 숨깁니다.", HIDDEN_ITEMS = "숨긴 아이템", HIDDEN_DONE = "판매 목록에서 숨김: %s", S_hideAll = "숨긴 아이템을 모든 캐릭터에 적용", WAIT = "잠시만요 ...", NO_ANSWER = "경매장이 응답하지 않습니다. 다시 시도하세요.",
	HIDE_PICK = "숨기기", HIDE_PICK_TIP = "판매할 때 보고 싶지 않은 것을 클릭하세요. 다시 클릭하면 돌아옵니다.", VISIBLE = "표시", SCAN_PAUSED = "검색 일시 정지",
	TO_ALARM = "알림 목록에 추가", ALARM_AT = "%s에 알림", WISH_ASK = "가격이 이 금액 이하가 되면 알려 드립니다.", WISH_SAVED = "%s 알림을 %s(으)로 설정했습니다.", WATCH_SEARCH = "아이템 검색", WISH_PICK = "위에서 아이템을 검색하거나 클릭하여 가격을 설정하세요.", S_alarmWishes = "희망 가격 항상 확인", D_alarmWishes = "알림이 꺼져 있어도 경매인 앞에서 1분에 한 번 확인합니다.",
	BLOCKED = "게임이 클릭을 받아들이지 않았습니다. 다시 클릭하세요.",
	TOO_MANY = "%d개만 가지고 있습니다.", WARN_LOW = "평소 가격의 %d%%에 불과합니다", POST_ASK = "%s개, 개당 %s", POST_WARNING = "게임이 이 경매의 확인을 요청합니다.", POSTED = "%s 판매를 시작했습니다.", POST_FAILED = "경매장이 거부했습니다.",

	MY_AUCTIONS = "경매", MY_BIDS = "입찰", SOLD = "판매됨", HAS_BID = "입찰 있음", UNDERCUT = "더 싼 매물 있음", CHEAPEST_IS_YOU = "최저가", NO_AUCTIONS = "진행 중인 경매가 없습니다.", NO_BIDS = "진행 중인 입찰이 없습니다.", CURRENT_BID = "현재 입찰가", BUYOUT = "즉시 구매가", HIGHEST = "최고 입찰", OUTBID = "입찰 밀림",
	CHECK = "가격 확인", CHECK_TIP = "내 경매를 다른 판매자의 최저가와 비교합니다.", CHECKING = "확인 중: %d%%", NEXT_UNDERCUT = "다음 밀린 경매 회수", NEXT_UNDERCUT_TIP = "게임 규칙에 따라 경매마다 한 번씩 클릭합니다.", TAKE_BACK = "회수", SHOW_OFFERS = "매물 보기", CANCEL_ASK = "이 경매를 회수할까요? 보증금은 사라집니다.", CANCEL_COST = "비용: %s.", CANCELED = "경매를 회수했습니다.", CANT_CANCEL = "이 경매는 회수할 수 없습니다.", MINE_INFO = "판매 중: %s    판매됨: %s    밀림: %d",

	VIEW_deals = "특가", VIEW_vendor = "상인에게 되팔기", VIEW_up = "오름세", VIEW_down = "내림세", VIEW_all = "전체", FILTER = "필터", CHANGE = "변화", PROFIT = "이익", NOTHING_FOUND = "결과가 없습니다.", NEED_DAYS = "최소 3일치 가격이 필요합니다.",
	ABOUT_deals = "평소보다 훨씬 싼 매물입니다. 경매장 수수료는 이미 뺐습니다. 기준은 설정에 있습니다.", ABOUT_vendor = "상인이 더 비싸게 사는 매물입니다. 아이템 정보를 불러오면서 목록이 채워집니다.", ABOUT_up = "평소보다 15% 이상 비싼 아이템입니다.", ABOUT_down = "평소보다 15% 이상 싼 아이템입니다.", ABOUT_all = "판매 중인 모든 것입니다. 아이템을 클릭하면 기록이 보입니다.",

	RECIPE = "제조법", MARGIN = "이익률", ALL_PROFESSIONS = "모든 전문 기술", WITH_SKILL = "숙련도 상승", WITH_PROFIT = "이익 나는 것만", NO_RECIPES = "전문 기술 창을 한 번 여세요. 그러면 제조법이 여기서 계산됩니다.", CHOOSE_RECIPE = "왼쪽에서 제조법을 고르세요.", HOW_OFTEN = "제작 횟수", MATERIAL = "재료", HAVE_NEED = "보유", SALE_PRICE = "수수료 뺀 판매가", MATS_TO_LIST = "부족한 재료를 목록에", HAVE_ALL = "모두 가지고 있습니다.",
	LEVEL_0 = "거의 항상 숙련도 상승", LEVEL_1 = "자주 숙련도 상승", LEVEL_2 = "가끔 숙련도 상승", LEVEL_3 = "숙련도 상승 없음",

	LIST_FIRST = "구매 목록", LIST_NEW = "새 목록", LIST_NAME = "먼저 새 목록의 이름을 입력하세요.", LIST_DELETE = "이 목록 삭제", LIST_EMPTY = "목록이 비어 있습니다. 아래에서 또는 아이템의 버튼으로 추가하세요.", LIST_ADD = "이름으로 아이템 추가", SEARCH_ALL = "모두 검색", NEED = "필요", HAVE = "보유", MISSING_COST = "부족분 비용",
	DAYS_1 = "오늘", DAYS_7 = "7일", DAYS_30 = "30일", DAYS_ALL = "전체", EARNED = "수입", SPENT = "지출", FEES = "보증금", BALANCE = "합산", KIND_SALE = "판매", KIND_BUY = "구매", KIND_FEE = "보증금", MONEY = "금액", CHARACTER = "캐릭터", WHEN = "시각", LEDGER_EMPTY = "아직 비어 있습니다. 우편함을 열면 판매가 기록됩니다.", LEDGER_OFF = "장부가 설정에서 꺼져 있습니다.",

	HEAD_GENERAL = "일반", HEAD_SCANNING = "시장 자료", HEAD_SYNC = "실시간 공유", HEAD_TOOLTIPS = "툴팁", HEAD_SELLING = "판매", HEAD_BUYING = "구매", HEAD_DEALS = "특가", HEAD_CRAFTING = "제작", HEAD_DATA = "저장된 자료",
	S_replace = "게임의 경매장 창 대체", D_replace = "끄면 기본 창 위의 버튼으로 AuctionKing를 엽니다.", S_startPage = "첫 페이지", S_keepPage = "마지막으로 쓴 페이지 열기", S_scale = "크기", S_opacity = "배경 불투명도", S_theme = "테마", S_animations = "애니메이션", THEME_COLOR = "테마 색상", THEME_royal = "왕실의 황금", THEME_emerald = "에메랄드 숲", THEME_ember = "불의 심장", THEME_frost = "얼어붙은 봉우리", THEME_arcane = "비전의 원", THEME_lion = "사자의 성", THEME_warband = "전쟁 야영지", THEME_tavern = "오래된 선술집", S_accent = "색상", S_coinIcons = "동전을 그림으로 표시", S_sound = "클릭 소리", S_minimap = "미니맵 버튼",
	S_autoScan = "경매인 앞에서 자동 검색", D_autoScan = "방문할 때마다 전체 검색을 시작합니다. 게임은 15분마다 허용합니다.", S_rescan = "창이 열려 있는 동안 계속 검색", S_quickScan = "그 사이 빠른 검색", D_quickScan = "전체 검색을 기다리는 동안 모든 검색 페이지를 읽습니다.", S_quickEvery = "가격이 이보다 오래되면 빠른 검색", S_speed = "처리 속도", SPEED_1 = "느긋하게", SPEED_2 = "보통", SPEED_3 = "빠르게", S_scanChat = "검색 후 대화창에 알림",
	S_sync = "가격 공유 대상", SYNC_all = "내 경매장의 모든 플레이어", SYNC_guild = "내 길드만", SYNC_off = "공유 안 함", S_syncFriends = "친구와 파티를 통해서도", D_syncFriends = "이 애드온을 쓰는 친구와 파티원은 가격을 직접 받기도 합니다. 서로 다른 서버의 플레이어가 연결됩니다.", S_syncSend = "내 가격 보내기", D_syncSend = "숨겨진 애드온 채널로 가격과 수량만 보냅니다.", S_syncReceive = "다른 사람의 가격 받기", S_syncGuard = "불가능한 가격 무시", D_syncGuard = "알고 있는 가격의 20배를 넘거나 20분의 1보다 낮으면 받지 않습니다.", S_syncCombat = "전투 중에도 보내기", S_syncChat = "새 가격이 오면 대화창에 알림",
	S_tip = "아이템 툴팁에 가격 표시", S_tipMin = "최저가", S_tipUsual = "평소 가격", S_tipCount = "판매 중인 수량", S_tipStack = "Shift를 누르면 한 묶음 가격", S_tipVendor = "상인 매입가", S_tipCraft = "제작 비용", S_tipAge = "가격의 나이",
	S_undercut = "제안 가격", UNDERCUT_copper = "최저가보다 일정 금액 낮게", UNDERCUT_percent = "최저가보다 일정 비율 낮게", UNDERCUT_match = "최저가와 같게", S_undercutCopper = "낮출 금액", S_undercutPercent = "낮출 비율", S_matchGoods = "재료는 가격을 낮추지 않기", D_matchGoods = "겹칠 수 있는 물건은 같은 가격이면 충분합니다.", S_duration = "기간", S_fallback = "판매자가 없을 때", D_fallback = "이때 제안할 평소 가격의 비율입니다.", S_floorVendor = "상인 매입가보다 낮게 제안하지 않기", S_warnLow = "평소 가격의 이 비율보다 낮으면 경고", S_fullStack = "전체 수량으로 시작", S_nextItem = "판매 후 다음 아이템으로 이동", S_confirmPost = "경매를 올리기 전에 항상 묻기",
	S_warnSellVendor = "상인이 더 많이 주면 경고", D_warnSellVendor = "상인보다 적게 받는 경매를 올리기 전에 묻습니다.", S_warnBuyVendor = "상인이 더 싸게 팔면 경고", D_warnBuyVendor = "흔한 상인 물품과 상인에게서 본 모든 물품을 압니다.",
	S_confirmBuy = "개별 경매를 구매하기 전에 묻기", D_confirmBuy = "재료는 항상 최종 가격을 먼저 보여 줍니다.", S_warnHigh = "평소 가격의 이 비율보다 높으면 경고",
	S_dealPercent = "평소 가격의 이 비율 이하", S_dealProfit = "최소 이익", S_dealCount = "최소 판매 수량", S_dealVendor = "상인이 더 비싸게 사는 매물 포함",
	S_matsCraft = "직접 만든 재료로 계산", D_matsCraft = "재료를 사는 것보다 만드는 것이 쌀 때 적용됩니다.", S_cut = "경매장 수수료",
	S_history = "가격 기록 보관 기간", S_ledger = "장부 쓰기", S_ledgerDays = "장부 보관 기간", DATA_INFO = "이 경매장: 알려진 아이템 %s개, 판매 중 %s개, 갱신 %s.", DELETE_DATA = "이 경매장의 가격 삭제", DELETE_DATA_SUB = "가격과 기록이 사라집니다.", RESET = "모든 설정 초기화", RESET_SUB = "가격, 목록, 장부는 남습니다.", OWN_COLOR = "직접 고르기", VERSION = "버전 %s",

	WELCOME = "새로운 경매장입니다. 모든 경매인 앞에서 저절로 열립니다.", W_START = "시작하기",
	W_SCAN = "언제나 새로운 가격", W_SCAN_TEXT = "경매인을 찾을 때마다 시장 전체를 검색합니다. 평소 가격, 기록, 자료의 나이를 볼 수 있습니다.",
	W_SYNC = "다른 사람에게서 실시간으로", W_SYNC_TEXT = "이 애드온을 쓰는 다른 플레이어가 같은 경매장을 검색하면 그 가격을 받습니다. 숲 한가운데서도요.",
	W_BUY = "한눈에 보고 구매", W_BUY_TEXT = "모든 매물을 평소 가격과 비교합니다. 지불하기 전에 항상 합계가 보입니다.",
	W_SELL = "몇 초 만에 판매", W_SELL_TEXT = "가방 속 아이템을 클릭하세요. 가격, 수량, 기간이 이미 채워져 있습니다.",
	W_CRAFT = "이익이 남는 제작", W_CRAFT_TEXT = "전문 기술 창을 한 번 열면 어떤 제조법이 이익이나 값싼 숙련도를 주는지 보입니다.",
	W_LEDGER = "내 골드를 한눈에", W_LEDGER_TEXT = "장부는 수입과 지출을 보여 줍니다. 구매 목록은 아직 부족한 것을 압니다.",
	W_OTHERS = "다른 경매장 애드온을 쓰시나요? 꺼 두세요. 그러지 않으면 여러 창이 열리고 검색이 서로 방해합니다.",

	PAGE_mastercraft = "Mastercraft", MC_SCAN = "가격 검색", MC_STOP = "검색 중지", MC_SCAN_TIP = "기본 창의 탭처럼 Mastercraft의 가격 검색을 시작합니다. 그동안 AuctionKing의 빠른 검색은 기다립니다.", MC_TRACKER = "아이템 목록", MC_TRACKER_TIP = "이 창 옆에 Mastercraft의 목록을 표시하거나 숨깁니다.", MC_FOR = "용도", MC_ABOUT = "목록에 아직 필요한 것과 실시간 가격입니다. 아이템을 클릭하면 구매할 수 있습니다.", MC_EMPTY = "Mastercraft의 목록이 비어 있습니다. 그곳에서 제조법이나 아이템을 추적하면 여기에 나타납니다.", MC_NEED = "Mastercraft 애드온이 필요합니다.", MC_home = "홈", MC_professions = "전문 기술", MC_crafters = "제작자", MC_gold = "골드", MC_codex = "도감", MC_suggestions = "추천", MC_cooldowns = "재사용 대기시간", MC_alts = "부캐릭터",
	MINIMAP_CLICK = "클릭: AuctionKing 열기", MINIMAP_RIGHT = "오른쪽 클릭: 설정",
	SLASH_HELP = "명령어:", SLASH_OPEN = "창을 엽니다", SLASH_SCAN = "경매장을 검색합니다", SLASH_WORD = "<아이템>", SLASH_SEARCH = "아이템을 찾습니다",
}
for k, v in pairs(L) do ns.L[k] = v end
