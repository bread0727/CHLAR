(() => {
  let lang = "zh";
  let activeTab = "home";
  let selectedSlot = 5;
  let linkMode = "direct";
  let createMode = "twoway";
  let selectedCurve = "SMOOTH2";
  let cmdCat = "all";

  const TASKS = [
    { icon: "01", tab: "create", title: { zh: "從頭建立巴士路線", en: "Create a new route" }, desc: { zh: "10 步涵蓋建線、設站、限速與驗證", en: "10-step route creation tutorial" } },
    { icon: "02", tab: "passenger", title: { zh: "乘客搭車流程", en: "Passenger ride guide" }, desc: { zh: "告示牌發車、入座、落車鐘與 BossBar", en: "Sign spawn, boarding, bell, and BossBar" } },
    { icon: "03", tab: "switch", title: { zh: "去程、回程與循環線", en: "Outbound, Inbound, Circular" }, desc: { zh: "方向變體設定與共用總站行為", en: "Variant setup and shared terminus rules" } },
    { icon: "04", tab: "switch", title: { zh: "設定分叉口路線出口", en: "Assign junction branches" }, desc: { zh: "依方位資訊指定各路線行駛分支", en: "Select branch exits by compass bearing" } },
    { icon: "05", tab: "tools", title: { zh: "切換 Line Brush 路線方向", en: "Switch Line Brush direction" }, desc: { zh: "Shift + 右鍵面板、F 輪換、Shift + F", en: "Picker GUI, F cycle, and Shift + F toggle" } },
    { icon: "06", tab: "switch", title: { zh: "綁定巴士站至路線", en: "Bind stops to a route" }, desc: { zh: "三種逐方向綁站方法說明", en: "Three per-direction binding methods" } },
    { icon: "07", tab: "tools", title: { zh: "編輯模式 9 格工具參考", en: "9 Studio tools reference" }, desc: { zh: "逐格檢視滑鼠與快捷鍵操作", en: "Interactive slot-by-slot control table" } },
    { icon: "08", tab: "advanced", title: { zh: "指令搜尋與設定參考", en: "Commands and configuration" }, desc: { zh: "參數說明、曲線模擬與 FAQ", en: "Parameter docs, curve lab, and FAQ" } }
  ];

  const FIVE_STEPS = [
    { zh: "執行 /chlbus edit 進入編輯模式並裝備 9 件工具。", en: "Run /chlbus edit to equip the 9 Studio tools.", cmd: "/chlbus edit" },
    { zh: "建立路線，分別指定內部 ID（isb106）、顯示編號（106）與顏色（LIGHT_BLUE）。詳細參數請參閱「開線教學」。", en: "Create a route with internalId (isb106), displayNumber (106), and color (LIGHT_BLUE). See Create a Route for details.", cmd: "/chlbus route create isb106 106 LIGHT_BLUE" },
    { zh: "確認第 2 格為竹子（DIRECT 模式），使用第 1 格烈焰棒沿道路右鍵放置節點。", en: "Keep Slot 2 as Bamboo (DIRECT mode) and place road nodes with Slot 1 (Blaze Rod).", cmd: "" },
    { zh: "使用第 4 格紫水晶標記巴士站並放置木頭告示牌，再以第 6 格 Line Brush 逐方向綁定站點。", en: "Mark stops and place wooden signs with Slot 4 (Amethyst Shard), then bind per direction with Slot 6 (Line Brush).", cmd: "" },
    { zh: "使用第 7 格設定公路區間限速（未設定路段預設 50 km/h），驗證試車後退出編輯模式。", en: "Set highway speeds with Slot 7 (unset roads default to 50 km/h), validate, test-spawn, and exit Edit Mode.", cmd: "/chlbus edit off" }
  ];

  const TOOLS = [
    {
      slot: 0, icon: "1", mat: "BLAZE_ROD",
      name: { zh: "Node Builder Rod（節點建造棒）", en: "Node Builder Rod" },
      rows: [
        { k: "右鍵方塊", zh: "新增節點並依目前連接模式自動連接（對齊半磚與樓梯高度；TWO-WAY 模式自動雙向連接）", en: "Add node on block top and auto-link by current mode (TWO-WAY auto-creates bidirectional link)" },
        { k: "右鍵節點", zh: "選取現有節點", en: "Select an existing node" },
        { k: "Shift + 右鍵空氣", zh: "取消選取，以開始另一段獨立車道", en: "Deselect to start a separate lane chain" },
        { k: "Shift + 右鍵方塊", zh: "忽略鄰近節點選取，強制在該方塊頂面新增節點", en: "Force-add a new node near an existing node" },
        { k: "Shift + 左鍵節點", zh: "刪除目標節點（支援還原）", en: "Delete the target node (Undoable)" },
        { k: "F / Shift + F", zh: "輪換連接模式：單向 DIRECT / 分支 BRANCH / 雙向 TWO-WAY（與第 2 格同步）", en: "Cycle Link Mode: DIRECT / BRANCH / TWO-WAY (synced with Slot 2)" }
      ]
    },
    {
      slot: 1, icon: "2", mat: "BAMBOO / STICK / END_ROD",
      name: { zh: "Linker Stick（節點連接棒）", en: "Linker Stick" },
      rows: [
        { k: "Shift + 右鍵 / F / Shift + F", zh: "輪換 DIRECT（單向無 Switch）、BRANCH（分支 Switch）與 TWO-WAY（雙向）", en: "Cycle DIRECT (One-Way), BRANCH (Switch), and TWO-WAY" },
        { k: "右鍵 A → 右鍵 B", zh: "DIRECT 建立單線 A ➔ B；BRANCH 新增或移除分支；TWO-WAY 切換雙向連接 A ↔ B（若 A..B 已有單向路徑則整段一次轉為雙向，支援還原）", en: "DIRECT links A -> B; BRANCH toggles branch; TWO-WAY toggles A <-> B (or converts an existing 1-way path A..B in one click, undoable)" },
        { k: "左鍵節點", zh: "開啟 Switch 分叉導向介面（支援方位提示、分頁翻頁與路線搜尋）", en: "Open Switch Router GUI (compass hints, pagination, and route search)" },
        { k: "Shift + 左鍵節點", zh: "清空該節點所有出口連線（支援還原）", en: "Clear all outgoing links from the node (Undoable)" }
      ]
    },
    {
      slot: 2, icon: "3", mat: "ENDER_PEARL",
      name: { zh: "Node Mover（節點移動與插入器）", en: "Node Mover and Inserter" },
      rows: [
        { k: "右鍵方塊", zh: "將已選取節點移動至該方塊頂面（支援還原）", en: "Move selected node to block top (Undoable)" },
        { k: "Shift + 右鍵方塊", zh: "於已選取節點後方插入新節點（若處於 TWO-WAY 模式或原路段為雙向，自動維持雙向連接，支援還原）", en: "Insert a new node after selected (preserves/enforces two-way links, undoable)" },
        { k: "左鍵節點", zh: "傳送至該節點位置並選取", en: "Teleport to and select the node" }
      ]
    },
    {
      slot: 3, icon: "4", mat: "AMETHYST_SHARD", badge: "v3.3.1",
      name: { zh: "Stop and Sign Tool（站點、站牌與 ETA 牌）", en: "Stop, Sign & ETA Tool" },
      rows: [
        { k: "右鍵節點", zh: "切換該節點的巴士站狀態（ON / OFF）並選取", en: "Toggle Bus Stop status ON/OFF and select" },
        { k: "右鍵站牌", zh: "將現有告示牌綁定至已選站點（若已啟用 ETA 模式則直接綁成 ETA 牌）", en: "Bind existing sign to selected stop (binds as ETA if ETA mode is armed)" },
        { k: "右鍵方塊表面", zh: "開啟木頭材質選單，頂部 Slot 4 可直接切換一般站牌 / 即時 ETA 到站牌", en: "Open wood picker; top Slot 4 toggles Bus Stop Sign / Live ETA Sign" },
        { k: "Shift + 左鍵站牌", zh: "一鍵切換已綁定站牌類型：一般站牌（STOP）↔ 即時到站牌（ETA）", en: "Toggle bound sign between Bus Stop Sign (STOP) and Live ETA Sign (ETA)" },
        { k: "左鍵節點 / 站牌 或 Shift + 右鍵站牌", zh: "開啟該站的 Node and Switch Inspector", en: "Open Node and Switch Inspector" }
      ]
    },
    {
      slot: 4, icon: "5", mat: "RECOVERY_COMPASS",
      name: { zh: "Master Studio（管理中心面板）", en: "Studio Master Panel" },
      rows: [
        { k: "左鍵 / 右鍵", zh: "開啟總控介面（含路線搜尋 Slot 3、公司篩選 Slot 5、全部站點、運行中巴士）", en: "Open Master Studio GUI (Route search, company filter, stops, live buses)" },
        { k: "Shift + 右鍵", zh: "執行全服路線健康檢查", en: "Run the route path health validator" },
        { k: "GUI 頂欄 Slot 6 右鍵", zh: "切換編輯模式路網健檢視角（紅柱孤立點 / 橙環死路）", en: "Toggle Edit Mode Health Vision (red isolated / orange dead-end)" }
      ]
    },
    {
      slot: 5, icon: "6", mat: "LIME_DYE",
      name: { zh: "Line Brush（路線畫筆）", en: "Line Brush (Per-Direction Binder)" },
      rows: [
        { k: "Shift + 右鍵（任意位置）", zh: "開啟路線與方向選擇面板（含新增方向按鈕）", en: "Open Route & Direction Picker GUI" },
        { k: "F 鍵", zh: "依序切換至下一個路線與方向", en: "Cycle to the next route and direction" },
        { k: "Shift + F", zh: "切換去程（Outbound）與回程（Inbound）；不存在時自動建立 inbound", en: "Toggle Outbound and Inbound (auto-creates inbound if missing)" },
        { k: "右鍵節點 / 站牌", zh: "綁定或解除綁定目前選取的方向（支援復原）", en: "Bind or unbind the active direction (Undoable)" },
        { k: "左鍵節點 / 站牌", zh: "設為目前方向的起點（START）", en: "Set as START for the active direction" },
        { k: "Shift + 左鍵節點 / 站牌", zh: "設為目前方向的終點（TERMINAL）", en: "Set as TERMINAL for the active direction" },
        { k: "左鍵空氣", zh: "開啟該路線的 Bound Stops 站點管理介面", en: "Open the Route Stops GUI" }
      ]
    },
    {
      slot: 6, icon: "7", mat: "POWERED_RAIL", badge: "v3.3.1",
      name: { zh: "Speed and Test Tool（速限與測試工具）", en: "Speed & Test Tool" },
      rows: [
        { k: "右鍵空氣", zh: "開啟速度刷選擇介面（預設值、自訂 km/h、切換兩點或單點模式）", en: "Open Speed Brush Picker (presets, custom km/h, range/single toggle)" },
        { k: "Shift + 右鍵空氣", zh: "開啟路線與方向選擇介面", en: "Open Route & Direction Picker GUI" },
        { k: "F 鍵 / Shift + F", zh: "F 切換下一條路線/方向；Shift + F 去程與回程快速互換", en: "F cycles route/dir; Shift+F toggles Outbound/Inbound" },
        { k: "右鍵節點", zh: "套用速度刷（兩點範圍填滿 / 單點模式 / 輪換預設）", en: "Paint speed (2-Point Range / Single / Cycle presets)" },
        { k: "Shift + 右鍵節點", zh: "開啟該節點的速限編輯器", en: "Open Speed Editor GUI for the node" },
        { k: "左鍵節點", zh: "在此節點生成目前方向的測試巴士", en: "Spawn a test bus for the active direction here" },
        { k: "Shift + 左鍵", zh: "取消速度刷起點，或清除所有運行中巴士", en: "Cancel pending speed anchor, or despawn all active buses" }
      ]
    },
    {
      slot: 7, icon: "8", mat: "CLOCK",
      name: { zh: "Undo（復原）", en: "Undo Last Edit" },
      rows: [
        { k: "左鍵 / 右鍵", zh: "復原上一步編輯操作（最多 25 步，含節點、移動、綁線與限速）", en: "Undo the last edit (up to 25 steps: nodes, moves, bindings, speeds)" }
      ]
    },
    {
      slot: 8, icon: "9", mat: "BARRIER",
      name: { zh: "Exit（退出編輯）", en: "Exit Edit Mode" },
      rows: [
        { k: "左鍵 / 右鍵", zh: "退出編輯模式，清除標籤並還原原本快捷欄", en: "Exit Edit Mode, clear markers, and restore your hotbar" }
      ]
    }
  ];

  const DRIVER_BTNS = [
    { zh: "第 1 格 綠染料：右鍵加速（+5 km/h）", en: "Slot 1 Lime Dye: Right-Click Accelerate (+5 km/h)" },
    { zh: "第 2 格 黃染料：右鍵減速（-5 km/h）", en: "Slot 2 Yellow Dye: Right-Click Decelerate (-5 km/h)" },
    { zh: "第 3 格 紅染料：右鍵緊急煞車（0 km/h）", en: "Slot 3 Red Dye: Right-Click Emergency Brake (0 km/h)" },
    { zh: "第 4 格 淺藍染料：右鍵開門", en: "Slot 4 Light Blue Dye: Right-Click Open Doors" },
    { zh: "第 5 格 橙染料：右鍵關門", en: "Slot 5 Orange Dye: Right-Click Close Doors" },
    { zh: "第 6 格 鐘：右鍵響鈴 / 喇叭", en: "Slot 6 Bell: Right-Click Bus Bell / Horn" },
    { zh: "第 7 格 中繼器：右鍵定速對齊目前路段速限", en: "Slot 7 Repeater: Right-Click Match Road Speed Limit" },
    { zh: "第 8 格 音階盒：右鍵手動報站（播報下一站與轉乘，冷卻 3 秒）", en: "Slot 8 Note Block: Right-Click Announce Stop (3s cooldown)" },
    { zh: "第 9 格 紅石塊：Shift + 右鍵移除巴士（防誤觸）", en: "Slot 9 Redstone Block: Shift+Right-Click Despawn Bus" }
  ];

  const COMMANDS = [
    { cat: "player", perm: "use", cmd: "/chlbus bell", ex: "/chlbus bell", zh: "乘車時觸發落車鐘，頂部 BossBar 轉為紅色並播放提示音。", en: "Ring the stop request bell while riding (BossBar turns red with a chime).", args: [] },
    { cat: "player", perm: "use", cmd: "/chlbus continue", ex: "/chlbus continue", zh: "巴士抵達總站等待換向或循環下一圈時，立即出發前往下一程。", en: "Immediately depart on the next leg while waiting at a terminal (Outbound/Inbound or Circular).", args: [] },
    { cat: "player", perm: "use", cmd: "/chlbus alight", ex: "/chlbus alight", zh: "從目前搭乘的巴士下車並隱藏頂部 BossBar。", en: "Exit the current bus and clear the passenger BossBar.", args: [] },
    { cat: "player", perm: "use", cmd: "/transit plan <起點站> <終點站>", ex: "/transit plan 鹿穗河灘 -> 原點鐵路站", zh: "點對點行程規劃，支援中英文站名關鍵字與節點 ID（站名含空格可用 -> 分隔），列出直達與 1 次轉乘方案及 [路線圖] 按鈕。", en: "Point-to-point journey planner finding direct or 1-transfer options (use -> if names contain spaces).", args: [
      { p: "<起點站>", zh: "起點站名關鍵字或節點 ID", en: "Origin stop keyword or node ID" },
      { p: "<終點站>", zh: "終點站名關鍵字或節點 ID", en: "Destination stop keyword or node ID" }
    ]},
    { cat: "player", perm: "use", cmd: "/transit map <line> [variant]", ex: "/transit map isb106", zh: "開啟唯讀互動路線圖，顯示沿途站點距離、預計車程與即時巴士位置。", en: "Open read-only interactive route map with distances, ETAs, and live bus positions.", args: [] },
    { cat: "player", perm: "use", cmd: "/transit near [radius]", ex: "/transit near 150", zh: "搜尋玩家附近 5 個巴士站與最快到站時間。", en: "Show the 5 nearest bus stops and live arrival ETAs.", args: [] },
    { cat: "player", perm: "use", cmd: "/transit stats", ex: "/transit stats", zh: "查詢個人總乘車里程、乘車次數與最常搭路線。", en: "View personal riding distance, trips, and favorite route.", args: [] },
    { cat: "player", perm: "use", cmd: "/transit lang <zh|en>", ex: "/transit lang zh", zh: "切換個人介面語言為繁體中文或 English（站名與目的地保留全部語言）。", en: "Switch personal UI language to Traditional Chinese or English.", args: [] },
    { cat: "player", perm: "use", cmd: "/transit info [internalId] [variantId] [direction]", ex: "/transit info isb106 inbound inbound", zh: "查詢路線公司、編號、方向、目的地與沿途巴士站清單。", en: "Display route company, number, direction, destination, and stop list.", args: [
      { p: "[internalId]", zh: "路線內部 ID（例如 isb106）", en: "Route internal ID" },
      { p: "[variantId]", zh: "變體 ID（例如 main、inbound）", en: "Variant ID" },
      { p: "[direction]", zh: "方向篩選（outbound / inbound / circular）", en: "Direction filter" }
    ]},
    { cat: "edit", perm: "admin", cmd: "/chlbus edit [nodeId|off]", ex: "/chlbus edit", zh: "進入或退出 9 件編輯工具模式（自動備份與還原快捷欄，並於飛行時持續顯示節點標籤）。", en: "Enter or exit 9-tool Edit Mode (backs up hotbar and streams labels while flying).", args: [
      { p: "[nodeId]", zh: "選填。進入時同時選取指定節點編號", en: "Optional node ID to pre-select" },
      { p: "off", zh: "退出編輯模式並還原原本快捷欄", en: "Exit Edit Mode and restore hotbar" }
    ]},
    { cat: "edit", perm: "admin", cmd: "/chlbus studio", ex: "/chlbus studio", zh: "開啟 CHLBus Studio 總控台（分頁：路線總覽、全部站點、運行中巴士）。", en: "Open CHLBus Studio (tabs: Routes, All Stops, Live Buses).", args: [] },
    { cat: "edit", perm: "admin", cmd: "/chlbus list", ex: "/chlbus list", zh: "列出伺服器目前運行中的所有巴士。", en: "List all currently active buses.", args: [] },
    { cat: "edit", perm: "admin", cmd: "/chlbus despawnall", ex: "/chlbus despawnall", zh: "清除目前所有運行中的巴士。", en: "Despawn every active bus.", args: [] },
    { cat: "edit", perm: "admin", cmd: "/chlbus reload", ex: "/chlbus reload", zh: "重新載入 config.yml、network.yml、companies.yml、routes/*.yml 與告示牌。", en: "Reload config.yml and all YAML data files.", args: [] },
    { cat: "edit", perm: "admin", cmd: "/chlbus validate [internalId]", ex: "/chlbus validate isb106", zh: "檢查路線軌跡是否存在斷鏈，以及是否可到達終點（支援循環線）。", en: "Validate route links and terminal reachability (supports circular loops).", args: [
      { p: "[internalId]", zh: "選填。僅檢查指定路線，省略則檢查全部路線", en: "Optional route ID (omit to check all routes)" }
    ]},
    { cat: "company", perm: "admin", cmd: "/chlbus company create <companyId> <displayName> [color]", ex: "/chlbus company create isb ISB #6EAAFF", zh: "註冊巴士公司，後續可透過 setcompany 綁定至路線。", en: "Register a bus company for stop signs and nametags.", args: [
      { p: "<companyId>", zh: "內部短 ID（小寫英文或數字，不含空格）", en: "Lowercase internal ID without spaces" },
      { p: "<displayName>", zh: "顯示名稱（例如 ISB、ChukyoBus）", en: "Displayed company name" },
      { p: "[color]", zh: "顏色名稱或 #RRGGBB 色碼（預設 WHITE）", en: "Color name or #RRGGBB hex" }
    ]},
    { cat: "company", perm: "admin", cmd: "/chlbus company delete <companyId>", ex: "/chlbus company delete oldco", zh: "刪除巴士公司並清除關聯路線的 company-id 欄位。", en: "Delete a company and clear residual company-id references on routes.", args: [
      { p: "<companyId>", zh: "要刪除的公司 ID", en: "Company ID to delete" }
    ]},
    { cat: "company", perm: "admin", cmd: "/chlbus company list", ex: "/chlbus company list", zh: "列出已註冊的所有巴士公司。", en: "List all registered bus companies.", args: [] },
    { cat: "route", perm: "admin", cmd: "/chlbus route create <internalId> <displayNumber> [color]", ex: "/chlbus route create isb106 106 LIGHT_BLUE", zh: "建立新巴士路線。第一個參數為內部唯一 ID，第二個為顯示編號。", en: "Create a new route with a unique internalId and public displayNumber.", args: [
      { p: "<internalId>", zh: "檔案與指令用唯一 ID（儲存為 routes/<internalId>.yml）", en: "Unique internal ID" },
      { p: "<displayNumber>", zh: "告示牌與名牌顯示編號（例如 106、213X）", en: "Displayed route number" },
      { p: "[color]", zh: "編號顏色（預設 YELLOW，支援別名與 #Hex）", en: "Route number color (supports aliases and #Hex)" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus route edit <internalId>", ex: "/chlbus route edit isb106", zh: "開啟路線工作台 GUI（同頁調整車速、編號、公司、顏色與所有方向變體）。", en: "Open the Route Workstation GUI (settings and variants on one screen).", args: [
      { p: "<internalId>", zh: "路線內部 ID", en: "Route internal ID" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus route setnumber <internalId> <newDisplayNumber>", ex: "/chlbus route setnumber isb106 106X", zh: "修改路線顯示編號並更新相關告示牌與全息牌。", en: "Update the public display number and refresh signs and holograms.", args: [
      { p: "<internalId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "<newDisplayNumber>", zh: "新的顯示編號（例如 106X）", en: "New public display number" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus route rename <oldId> <newId>", ex: "/chlbus route rename isb106 ckb106", zh: "重命名路線內部 ID，並自動遷移檔案名稱、站點綁定與分叉規則。", en: "Rename an internal ID and migrate YAML files, bound stops, and switch rules.", args: [
      { p: "<oldId>", zh: "原內部 ID", en: "Current internal ID" },
      { p: "<newId>", zh: "新內部 ID（僅使用 a-z、0-9、_ 或 -，不可重複）", en: "New unique internal ID" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus route setcompany <internalId> <companyId|none>", ex: "/chlbus route setcompany isb106 isb", zh: "綁定或解除路線所屬巴士公司，並立即刷新站牌文字。", en: "Bind or clear the company on a route and refresh signs.", args: [
      { p: "<internalId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "<companyId|none>", zh: "已註冊公司 ID，或輸入 none 清除綁定", en: "Company ID or 'none' to clear" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus route setcolor <internalId> <color|#Hex>", ex: "/chlbus route setcolor isb106 #6EAAFF", zh: "設定巴士名牌上的路線編號顏色。", en: "Set route number color using a named alias or #RRGGBB hex.", args: [
      { p: "<internalId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "<color|#Hex>", zh: "顏色名稱或 #RRGGBB 色碼", en: "Named color or #RRGGBB hex" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus route setroadspeed <internalId> <follow|override> [kmh]", ex: "/chlbus route setroadspeed isb106 override 80", zh: "設定該路線跟隨共用路段限速（預設）或啟用獨立速度覆寫。", en: "Set a route to follow shared road limits (default) or override independently.", args: [
      { p: "<internalId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "follow|override", zh: "follow 跟隨路段限速；override 忽略路段限速", en: "follow uses road limits; override ignores them" },
      { p: "[kmh]", zh: "選填。override 模式下的目標速度（10 至 200）", en: "Optional override speed in km/h (10-200)" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus route setlength <internalId> <2-20|default>", ex: "/chlbus route setlength isb106 12", zh: "設定該路線每層車卡數（2 至 20 卡；單層 2 至 20 座，雙層 4 至 40 座）。輸入 default 恢復套用 config.yml 預設長度。", en: "Set per-route bus length in cars per deck (2-20), or 'default' to inherit config.yml.", args: [
      { p: "<internalId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "<2-20|default>", zh: "每層車卡數（2 至 20）或 default", en: "Cars per deck (2-20) or 'default'" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus route setaccel <internalId> <kmhPerSec|default>", ex: "/chlbus route setaccel isb213x 10", zh: "設定該路線獨立的加速度（km/h/s）；輸入 default 改回套用 config.yml 全域預設值。", en: "Set per-route acceleration rate (km/h/s), or 'default' to inherit config.yml.", args: [
      { p: "<internalId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "<kmhPerSec|default>", zh: "加速度（1 至 100）或 default", en: "Rate (1-100) or 'default'" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus route setbrake <internalId> <kmhPerSec|default>", ex: "/chlbus route setbrake isb213x 16", zh: "設定該路線獨立的煞車減速率（km/h/s）；輸入 default 改回套用 config.yml 全域預設值。", en: "Set per-route braking rate (km/h/s), or 'default' to inherit config.yml.", args: [
      { p: "<internalId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "<kmhPerSec|default>", zh: "煞車率（1 至 120）或 default", en: "Rate (1-120) or 'default'" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus route setcurve <internalId> <default|preset|mathEquation...>", ex: "/chlbus route setcurve isb213x bezier(0.42,0,0.58,1)", zh: "設定該路線的加速曲線。支援內建預設名稱或數學方程式（變數 t、p、x；常數 pi、e；函數 sin、cos、sqrt、exp、ln、pow、clamp、smoothstep、smootherstep、power、bezier）。", en: "Set acceleration curve using a preset name or math equation over t in [0,1].", args: [
      { p: "<internalId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "<preset|mathEquation>", zh: "預設名稱或方程式（例如 t^3、0.5*(1-cos(pi*t))、bezier(0.42,0,0.58,1)）", en: "Preset name or equation (for example, t^3 or bezier(0.42,0,0.58,1))" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus route setbrakecurve <internalId> <default|preset|mathEquation...>", ex: "/chlbus route setbrakecurve isb213x 1-(1-t)^3", zh: "設定該路線的煞車曲線，語法與加速曲線相同。", en: "Set braking curve using a preset name or math equation.", args: [
      { p: "<internalId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "<preset|mathEquation>", zh: "預設名稱或方程式（例如 1-(1-t)^3、sin(pi*t/2)）", en: "Preset name or equation" }
    ]},
    { cat: "edit", perm: "admin", cmd: "/chlbus config <info|setaccel|setbrake|setcurve|setlength|setcontinue> ...", ex: "/chlbus config setlength 12", zh: "檢視或修改 config.yml 中的全域加速度、煞車率、曲線方程式、預設車長與總站續程開關。", en: "View or update global motion, curve, bus length, and terminal continuation settings in config.yml.", args: [
      { p: "info", zh: "顯示目前全域設定值", en: "Show current global settings" },
      { p: "setaccel <kmhPerSec>", zh: "修改全域加速度（1 至 100）", en: "Set global acceleration (1-100)" },
      { p: "setbrake <kmhPerSec>", zh: "修改全域煞車率（1 至 120）", en: "Set global braking (1-120)" },
      { p: "setcurve <accel|brake> <expr>", zh: "修改全域加速或煞車曲線預設／方程式", en: "Set global accel or brake curve preset or equation" },
      { p: "setlength <2-20>", zh: "修改全域預設巴士長度（每層 2 至 20 卡）", en: "Set global default bus length (2-20 cars/deck)" },
      { p: "setcontinue <true|false>", zh: "啟用或停用總站免下車續程功能", en: "Enable or disable terminal continuation globally" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus route setexpress <internalId> <true|false>", ex: "/chlbus route setexpress isb106 true", zh: "開關特快模式。開啟後僅停靠明確綁定該方向的巴士站。", en: "Toggle Express Mode (stops only at bound stops for that variant).", args: [
      { p: "<internalId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "<true|false>", zh: "true 開啟；false 關閉", en: "true or false" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus route setinterval <internalId> <seconds|0>", ex: "/chlbus route setinterval isb106 120", zh: "設定自動發車間隔（各方向獨立計時，僅在感應半徑內有玩家時發車）。", en: "Set auto-dispatch interval per variant (0 disables).", args: [
      { p: "<internalId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "<seconds|0>", zh: "發車間隔秒數，輸入 0 代表停用", en: "Seconds between dispatches (0 disables)" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus route autobind <internalId> [variantId]", ex: "/chlbus route autobind isb106 inbound", zh: "從該方向起點追蹤至終點，將沿途經過的巴士站僅綁定給該方向。", en: "Trace a variant path and bind only that direction to stops along it.", args: [
      { p: "<internalId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "[variantId]", zh: "選填變體 ID，省略時使用預設變體", en: "Optional variant ID (defaults to route default)" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus route delete <internalId>", ex: "/chlbus route delete oldtest", zh: "永久刪除路線並清除所有站點綁定與分叉規則。", en: "Delete a route and remove all associated bindings and switch rules.", args: [
      { p: "<internalId>", zh: "要刪除的路線內部 ID", en: "Route internal ID to delete" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus variant create <routeId> <variantId> [displayName] [direction]", ex: "/chlbus variant create isb106 inbound Inbound inbound", zh: "為路線建立新的方向變體（例如去程、回程、循環線或特別班次）。", en: "Create a direction variant on a route.", args: [
      { p: "<routeId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "<variantId>", zh: "變體唯一 ID（小寫英文或數字）", en: "Unique variant ID" },
      { p: "[displayName]", zh: "顯示名稱（例如 Inbound）", en: "Display name" },
      { p: "[direction]", zh: "outbound / inbound / circular", en: "outbound / inbound / circular" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus variant setdest <routeId> <variantId> <目的地...>", ex: "/chlbus variant setdest isb106 inbound Allied Twilight", zh: "設定該方向變體的終點目的地文字（允許包含空格）。", en: "Set the destination text for a variant.", args: [
      { p: "<routeId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "<variantId>", zh: "變體 ID", en: "Variant ID" },
      { p: "<目的地...>", zh: "目的地文字", en: "Destination text (spaces allowed)" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus variant setdir <routeId> <variantId> <outbound|inbound|circular>", ex: "/chlbus variant setdir isb106 main outbound", zh: "修改現有變體的方向類型。", en: "Change the direction type of an existing variant.", args: [
      { p: "<routeId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "<variantId>", zh: "變體 ID", en: "Variant ID" },
      { p: "<dir>", zh: "outbound / inbound / circular", en: "outbound / inbound / circular" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus variant setdefault <routeId> <variantId>", ex: "/chlbus variant setdefault isb106 main", zh: "設定路線的預設變體。", en: "Set the default variant for a route.", args: [
      { p: "<routeId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "<variantId>", zh: "變體 ID", en: "Variant ID" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus variant setstart <routeId> <variantId> <nodeId>", ex: "/chlbus variant setstart isb106 inbound 360", zh: "設定該方向變體的起點節點（START）。", en: "Set the START node ID for a variant.", args: [
      { p: "<routeId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "<variantId>", zh: "變體 ID", en: "Variant ID" },
      { p: "<nodeId>", zh: "起點節點編號", en: "Start node ID" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus variant setterminal <routeId> <variantId> <nodeId>", ex: "/chlbus variant setterminal isb106 inbound 436", zh: "設定該方向變體的終點節點（循環線可與 START 相同；輸入 -1 代表無限循環）。", en: "Set the TERMINAL node ID (same as START for 1-lap circular; -1 for endless loop).", args: [
      { p: "<routeId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "<variantId>", zh: "變體 ID", en: "Variant ID" },
      { p: "<nodeId>", zh: "終點節點編號或 -1", en: "Terminal node ID or -1" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus variant delete <routeId> <variantId>", ex: "/chlbus variant delete isb106 special", zh: "刪除指定變體（每條路線至少需保留 1 個變體）。", en: "Delete a variant (at least 1 variant must remain).", args: [
      { p: "<routeId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "<variantId>", zh: "要刪除的變體 ID", en: "Variant ID to delete" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus spawn <routeId> [variant|here] [single|double] [auto|driver] [B|C] [here|nodeId] [lengthCars]", ex: "/chlbus spawn isb106 inbound double auto B here 12", zh: "手動發出一輛指定參數與長度的巴士。", en: "Manually spawn a bus with explicit parameters and car count.", args: [
      { p: "<routeId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "[variant|here]", zh: "變體 ID 或 here", en: "Variant ID or 'here'" },
      { p: "[single|double]", zh: "single 或 double（雙層）", en: "single or double decker" },
      { p: "[auto|driver]", zh: "auto 自動駕駛或 driver 手動駕駛", en: "auto or driver mode" },
      { p: "[B|C]", zh: "名牌格式 B 或 C", en: "Nametag format B or C" },
      { p: "[here|nodeId]", zh: "here 或指定節點 ID", en: "'here' or node ID" },
      { p: "[lengthCars]", zh: "選填。單次發車每層車卡數（2 至 20）", en: "Optional per-deck car count (2-20)" }
    ]},
    { cat: "switch", perm: "admin", cmd: "/chlbus node speed [nodeId]", ex: "/chlbus node speed 200", zh: "開啟速度編輯器／速度畫筆 GUI。", en: "Open the Speed Editor / Speed Brush GUI.", args: [
      { p: "[nodeId]", zh: "選填節點編號，省略則使用準心指向節點", en: "Optional node ID (defaults to aimed node)" }
    ]},
    { cat: "switch", perm: "admin", cmd: "/chlbus node setspeed <nodeId> <kmh|clear>", ex: "/chlbus node setspeed 200 100", zh: "設定單一節點限速；輸入 clear 還原預設 50 km/h。", en: "Set speed limit on one node (clear restores default 50 km/h).", args: [
      { p: "<nodeId>", zh: "目標節點編號", en: "Target node ID" },
      { p: "<kmh|clear>", zh: "10 至 200 km/h 或 clear", en: "10-200 km/h or 'clear'" }
    ]},
    { cat: "switch", perm: "admin", cmd: "/chlbus node setspeedrange <fromNodeId> <toNodeId> <kmh|clear>", ex: "/chlbus node setspeedrange 200 245 100", zh: "沿連線路徑批量設定兩點之間的共用限速（支援復原）。", en: "Batch-set shared speed limits across all linked nodes in a range (undoable).", args: [
      { p: "<fromNodeId>", zh: "起點節點 ID", en: "Start node ID" },
      { p: "<toNodeId>", zh: "終點節點 ID", en: "End node ID" },
      { p: "<kmh|clear>", zh: "10 至 200 km/h 或 clear", en: "10-200 km/h or 'clear'" }
    ]},
    { cat: "switch", perm: "admin", cmd: "/chlbus node switch [nodeId]", ex: "/chlbus node switch 215", zh: "開啟分叉導向介面（顯示方位、距離與下一站）。", en: "Open the Switch Router GUI with compass bearing and next stop.", args: [
      { p: "[nodeId]", zh: "分叉節點編號", en: "Fork node ID" }
    ]},
    { cat: "switch", perm: "admin", cmd: "/chlbus node setnext <fromId> <toId>", ex: "/chlbus node setnext 100 101", zh: "建立單線連接 #from ➔ #to 並移除多餘分支。", en: "Set a single direct link and remove extra branches.", args: [
      { p: "<fromId>", zh: "出發節點 ID", en: "From node ID" },
      { p: "<toId>", zh: "下一點節點 ID", en: "Next node ID" }
    ]},
    { cat: "switch", perm: "admin", cmd: "/chlbus node clearbranch <nodeId> [keepNextId]", ex: "/chlbus node clearbranch 215 220", zh: "移除分叉，僅保留指定出口恢復為單線。", en: "Remove a Switch while keeping one outgoing branch.", args: [
      { p: "<nodeId>", zh: "分叉節點 ID", en: "Junction node ID" },
      { p: "[keepNextId]", zh: "選填保留的出口節點 ID", en: "Optional branch to keep" }
    ]},
    { cat: "switch", perm: "admin", cmd: "/chlbus node inspect [nodeId]", ex: "/chlbus node inspect 360", zh: "開啟 Node and Switch Inspector GUI。", en: "Open the Node and Switch Inspector GUI.", args: [
      { p: "[nodeId]", zh: "目標節點 ID", en: "Target node ID" }
    ]},
    { cat: "stop", perm: "admin", cmd: "/chlbus stop addname <nodeId> <lang> <name...>", ex: "/chlbus stop addname 360 zh 傲洺谷站", zh: "為巴士站新增指定語言站名。", en: "Add a localized stop name to a bus stop node.", args: [
      { p: "<nodeId>", zh: "巴士站節點 ID", en: "Stop node ID" },
      { p: "<lang>", zh: "語言代碼（zh / en / jp）", en: "Language code" },
      { p: "<name...>", zh: "站名文字（允許包含空格）", en: "Stop name text" }
    ]},
    { cat: "stop", perm: "admin", cmd: "/chlbus stop bindroute <nodeId> <routeId> [variantId]", ex: "/chlbus stop bindroute 360 isb106 inbound", zh: "將指定方向變體綁定至該巴士站。", en: "Bind a specific route:variant direction to a stop.", args: [
      { p: "<nodeId>", zh: "巴士站節點 ID", en: "Stop node ID" },
      { p: "<routeId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "[variantId]", zh: "選填變體 ID（省略時使用預設變體）", en: "Optional variant ID" }
    ]},
    { cat: "stop", perm: "admin", cmd: "/chlbus stop unbindroute <nodeId> <routeId> [variantId]", ex: "/chlbus stop unbindroute 360 isb106 main", zh: "解除指定方向綁定；省略 variantId 時解除整條路線。", en: "Unbind a specific variant, or the whole route if omitted.", args: [
      { p: "<nodeId>", zh: "巴士站節點 ID", en: "Stop node ID" },
      { p: "<routeId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "[variantId]", zh: "選填：僅解除該方向", en: "Optional variant ID" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus route msg <add|list|del|clear> <routeId> [內容|編號]", ex: "/chlbus route msg add isb213x zh:特快經高速公路 | en:Express via Highway", zh: "管理車身 Nametag 動態輪播訊息（固定保留公司名與路線編號）。", en: "Manage rotating bilingual bus nametag messages (keeps company + route number fixed).", args: [] },
    { cat: "route", perm: "admin", cmd: "/chlbus route clone <srcId> <newId> <newDisplayNumber>", ex: "/chlbus route clone isb106 isb106x 106X", zh: "複製現有路線全部設定與輪播訊息以建立新路線。", en: "Clone an existing route's settings and rotating messages.", args: [] },
    { cat: "stop", perm: "admin", cmd: "/chlbus sign addeta <stopId>", ex: "/chlbus sign addeta 705", zh: "開啟指定站點的 ETA 到站時間牌放置模式（可右鍵牆面生成或右鍵既有木牌綁定）。", en: "Arm Live ETA sign placement mode for a stop.", args: [] },
    { cat: "stop", perm: "admin", cmd: "/chlbus sign toggleeta", ex: "/chlbus sign toggleeta", zh: "對準 6 格內已綁定站牌，一鍵切換一般站牌（STOP）與即時 ETA 到站牌。", en: "Toggle the targeted bound sign between Bus Stop Sign and Live ETA Sign.", args: [] },
    { cat: "stop", perm: "admin", cmd: "/chlbus sign bind <stopId> [stop|eta]", ex: "/chlbus sign bind 705 eta", zh: "對準 6 格內木牌直接綁定至該站，可指定 stop 或 eta 類型。", en: "Bind the targeted sign to a stop as stop (default) or eta.", args: [] },
    { cat: "stop", perm: "admin", cmd: "/chlbus sign addextra <stopId>", ex: "/chlbus sign addextra 705", zh: "開啟延續站牌（續 Cont.）放置模式，解決第 4 行路線數量過多問題。", en: "Arm continuation sign placement when line 4 overflows.", args: [] },
    { cat: "stop", perm: "admin", cmd: "/chlbus sign find <stopId>", ex: "/chlbus sign find 705", zh: "列出該站所有已綁定站牌（主牌／延續／ETA 主牌與延續牌）與可點擊 TP 按鈕。", en: "List all bound signs for a stop (Primary, Cont., ETA Primary/Cont.) with TP buttons.", args: [] },
    { cat: "stop", perm: "admin", cmd: "/chlbus sign audit", ex: "/chlbus sign audit", zh: "檢查並移除已損壞的站牌綁定，重繪已載入區塊內所有站牌。", en: "Audit, remove broken sign bindings, and refresh loaded signs.", args: [] },
    { cat: "stop", perm: "admin", cmd: "/chlbus sign refreshall", ex: "/chlbus sign refreshall", zh: "重繪所有已載入區塊內的站牌文字。", en: "Refresh text on all bound signs in loaded chunks.", args: [] },
    { cat: "edit", perm: "admin", cmd: "/chlbus edit health", ex: "/chlbus edit health", zh: "進入或切換編輯模式路網健檢視角（紅柱＝孤立節點、橙環＝死路）。", en: "Toggle Edit Mode Network Health Vision (red isolated, orange dead-end).", args: [] },
    { cat: "edit", perm: "admin", cmd: "/chlbus backup [list|restore <name> [confirm]]", ex: "/chlbus backup list", zh: "建立備份、列出全部備份（附還原按鈕），或兩步確認安全還原備份。", en: "Create, list, or safely restore backups with 10s confirmation and pre-restore snapshot.", args: [] },
    { cat: "edit", perm: "admin", cmd: "/chlbus highlight <routeId|off> [variantId]", ex: "/chlbus highlight isb106", zh: "在編輯模式下用亮紫色粒子高亮指定路線軌跡與道岔。", en: "Highlight a route path and switches in Edit Mode.", args: [] },
    { cat: "edit", perm: "admin", cmd: "/chlbus network <audit|cleanup>", ex: "/chlbus network audit", zh: "檢查或清理無效連結與懸空綁定。", en: "Audit or clean up dangling links and bindings.", args: [] },
    { cat: "edit", perm: "admin", cmd: "/chlbus stats", ex: "/chlbus stats", zh: "顯示路網節點、站點、道岔、站牌、總長與運行中巴士統計。", en: "Display network statistics and active bus counts.", args: [] },
    { cat: "switch", perm: "admin", cmd: "/chlbus node <link2way|set2way> <fromId> <toId>", ex: "/chlbus node set2way 100 120", zh: "link2way 切換單段雙向連接；set2way 將兩點間整段路徑轉為雙向。", en: "Toggle a single two-way link or convert an entire path to two-way.", args: [] },
    { cat: "switch", perm: "admin", cmd: "/chlbus node reverse <fromId> <toId>", ex: "/chlbus node reverse 100 120", zh: "反轉一段單向道路的連接方向。", en: "Reverse direction of a one-way segment.", args: [] },
    { cat: "switch", perm: "admin", cmd: "/chlbus node shifty <fromId> <toId> <deltaY>", ex: "/chlbus node shifty 100 120 0.5", zh: "批量調整一段道路節點的 Y 高度。", en: "Batch-adjust Y elevation across a path segment.", args: [] },
    { cat: "stop", perm: "admin", cmd: "/chlbus stop hologram <nodeId> <on|off>", ex: "/chlbus stop hologram 360 on", zh: "開關巴士站上方的即時 ETA 全息牌。", en: "Toggle the floating live ETA hologram above a stop.", args: [
      { p: "<nodeId>", zh: "巴士站節點 ID", en: "Stop node ID" },
      { p: "<on|off>", zh: "on 開啟；off 關閉", en: "on or off" }
    ]}
  ];

  const CURVES = {
    SMOOTH2: { fn: p => p * p * p * (10 - 15 * p + 6 * p * p), zh: "預設曲線：五次零急動 S 曲線，加減速過渡平滑。", en: "Default: quintic zero-jerk S-curve." },
    SMOOTH: { fn: p => 3 * p * p - 2 * p * p * p, zh: "三次 S 曲線，起步與收油反應稍快。", en: "Cubic S-curve with slightly faster response." },
    HALFSINE: { fn: p => Math.sin(Math.PI * p * 0.5), zh: "半正弦曲線，初段加速較快。", en: "Half-sine ease-out." },
    EASEIN: { fn: p => p * p, zh: "二次漸快曲線，低速段加速較緩。", en: "Quadratic ease-in." },
    EASEOUT: { fn: p => 1 - (1 - p) * (1 - p), zh: "二次漸慢曲線，初段加速明顯。", en: "Quadratic ease-out." },
    EXPDECAY: { fn: p => (1 - Math.exp(-5 * p)) / (1 - Math.exp(-5)), zh: "指數趨近曲線，適用於較長距離高速段。", en: "Exponential decay for longer high-speed segments." },
    LINEAR: { fn: p => p, zh: "等加速度直線變化。", en: "Linear ramp." }
  };

  const FAQS = [
    { q: { zh: "為何先前距離下一站較遠時 BossBar 不顯示距離且載入緩慢？", en: "Why did distant next stops previously hide distance and cause lag?" }, a: { zh: "舊版 next-stop 搜尋限制在 500 節點以內，且每 5 tick 重複遍歷路徑；同時部分區塊檢查誤用 getChunk().isLoaded() 造成主執行緒同步載入區塊。v2.7.1 已提高上限至 10,000 節點、改用 O(1) 單段道路距離快取（超過 1km 以 km 顯示，並依整段距離繪製進度條），並全部改用非強制載入的 world.isChunkLoaded(cx, cz)。", en: "Previous versions capped next-stop traversal at 500 nodes, re-walked paths every 5 ticks, and called getChunk().isLoaded() which triggered synchronous chunk loads. v2.7.1 raises the cap to 10,000 nodes, caches per-leg road distances in O(1) (showing km above 1,000m across a full-leg progress bar), and uses non-loading world.isChunkLoaded(cx, cz)." } },
    { q: { zh: "乘客如何從去程直接續搭回程，或在循環線續搭下一圈？", en: "How can passengers continue from Outbound to Inbound or the next Circular lap?" }, a: { zh: "v3.2.0 起，巴士抵達總站時若偵測到反方向變體或循環線下一圈，聊天欄會顯示「預約留座續程（/chlbus continue）」與「下車（/chlbus alight）」按鈕。點擊預約後巴士不會跳過倒數，會完整完成總站等待（若目標總站前車尚未開出則繼續等候）後才換向發車。", en: "In v3.2.0, when a bus reaches a terminal with a valid return variant or circular loop, chat displays Stay for Next Leg (/chlbus continue) and Alight (/chlbus alight). Confirming does not skip the countdown; the bus finishes the full terminal wait (and waits for any bus ahead at the target bay) before departing." } },
    { q: { zh: "如何自訂巴士的長度（車卡數量）？", en: "How do I customize bus length (number of cars)?" }, a: { zh: "開啟 Route Workstation（/chlbus route edit <internalId>）於 Slot 14 使用 Shift + 左／右鍵增減 1 卡（或按 Q 輸入 2 至 20），亦可執行 /chlbus route setlength <internalId> <2-20|default>、/chlbus config setlength <2-20>，或在 /chlbus spawn 第 8 參數指定單次長度。雙層巴士總座位數為每層車卡數的 2 倍。", en: "Use Route Workstation Slot 14 (Shift+click or Q), /chlbus route setlength <internalId> <2-20|default>, /chlbus config setlength <2-20>, or the 8th argument of /chlbus spawn. Double-deckers carry twice as many total seats as cars per deck." } },
    { q: { zh: "為何先前 ISB 213X 未綁定鹿穗北（#640）仍會停站？", en: "Why did ISB 213X previously stop at Luk Shui North (#640) when unbound?" }, a: { zh: "在 v2.5.1 及更早版本中，當路線的 express-mode 為 false 且站點未寫入該路線的明確變體標籤時，程式預設回傳停靠。v2.6.0 已修正此邏輯：除起點與終點外，所有中途站必須已綁定該路線（routeId:variantId 或舊版 routeId）才會停靠，否則自動飛站通過。", en: "Prior to v2.6.0, routes with express-mode set to false fell back to stopping at unbound stops. Starting in v2.6.0, intermediate stops are served only when bound to the route (routeId:variantId or legacy routeId); unbound routes skip them automatically." } },
    { q: { zh: "如何自訂加速度、煞車率與數學方程曲線？", en: "How do I customize acceleration, braking, and math equation curves?" }, a: { zh: "開啟 Route Workstation（/chlbus route edit <internalId>）點擊 Slot 16「Accel & Curve」即可調整加速度、煞車率，或輸入數學方程式（例如 t^3、0.5*(1-cos(pi*t))、bezier(0.42,0,0.58,1)）。亦可直接使用 /chlbus route setaccel、setbrake、setcurve、setbrakecurve 或 /chlbus config 指令。", en: "Open Route Workstation (/chlbus route edit <internalId>) and click Slot 16 (Accel and Curve) to adjust rates or enter math formulas such as t^3, 0.5*(1-cos(pi*t)), or bezier(0.42,0,0.58,1). You can also use /chlbus route setaccel, setbrake, setcurve, setbrakecurve, and /chlbus config." } },
    { q: { zh: "在編輯模式下用旁觀者模式飛遠時，節點文字是否會消失？", en: "Do node labels disappear when flying far away in Spectator mode?" }, a: { zh: "v2.5.1 起已修正此問題。編輯模式會每 15 tick 動態為水平 224 格範圍內已載入區塊的節點與路段限速中點建立 TextDisplay，並提高可視距離（節點 3.5、路段 3.0）。粒子軌跡範圍亦擴展至 128 格並啟用 force 繪製。僅在執行 /chlbus edit off 或點擊第 9 格退出編輯模式後，標籤才會隱藏並清除。", en: "Fixed since v2.5.1. Edit Mode dynamically maintains TextDisplay labels every 15 ticks for nodes and speed-limited segments inside loaded chunks within 224 blocks horizontally, using extended view ranges (3.5 for nodes, 3.0 for segments). Curve particles render up to 128 blocks with force enabled. Labels disappear only when you exit Edit Mode." } },
    { q: { zh: "為何建立路線時需輸入兩個編號（例如 isb106 與 106）？", en: "Why does route create require two IDs (for example, isb106 and 106)?" }, a: { zh: "第一個參數為內部唯一 ID（存檔於 routes/isb106.yml，避免不同公司使用相同號碼時衝突）；第二個為對外顯示於站牌與名牌的編號（106）。兩者皆可於 Route Workstation Slot 10 分別修改。", en: "The first is the unique internal ID (saved as routes/isb106.yml) so multiple companies can share route numbers. The second is the public display number shown on signs and nametags. Both can be changed at Route Workstation Slot 10." } },
    { q: { zh: "為何站牌只顯示 106，未顯示公司名稱？", en: "Why does a stop sign show only 106 without the company name?" }, a: { zh: "該路線尚未綁定 company-id。請執行 /chlbus route setcompany isb106 isb，或於 Route Workstation Slot 11 切換綁定公司，站牌會隨即刷新顯示「ISB 106」。", en: "The route has no company-id bound yet. Run /chlbus route setcompany isb106 isb or assign one at Route Workstation Slot 11." } },
    { q: { zh: "如何配合預設 50 km/h 與公路限速？", en: "How should default 50 km/h and highway limits be combined?" }, a: { zh: "一般市區道路可保留未設定狀態，系統會套用 50.0 km/h。公路區段請使用 /chlbus node setspeedrange <起> <終> 100 或第 7 格 Speed Brush 刷設 80、100 或 120 km/h，急彎設為 30 km/h。巴士由高速進入未設定路段時會提前減速回 50 km/h。", en: "Leave standard urban nodes unset to use 50.0 km/h. Apply 80, 100, or 120 km/h to highway segments using Slot 7 Speed Brush or /chlbus node setspeedrange, and 30 km/h on sharp curves. Buses decelerate back to 50 km/h automatically upon exiting a fast zone." } },
    { q: { zh: "創造模式中鍵是否會覆蓋編輯工具？", en: "Does Creative middle-click overwrite Edit Mode tools?" }, a: { zh: "不會。系統會攔截 Creative Pick Block 與快捷欄點擊事件，並每 5 tick 檢查修復 9 件編輯工具。", en: "No. Creative Pick Block and hotbar clicks are intercepted, and the 9 Studio slots are checked and restored every 5 ticks." } },
    { q: { zh: "如何使用紫水晶放置木頭告示牌？", en: "How do I place a wooden stop sign with the Amethyst Shard?" }, a: { zh: "在 Node Inspector 點擊頂部的 Place Bus Stop Sign，然後持有第 4 格紫水晶右鍵牆面、地面或天花板底部，選擇 12 款木材樣式之一即可生成並自動綁定。", en: "Click Place Bus Stop Sign in Node Inspector, then right-click a wall, floor, or ceiling with Slot 4 (Amethyst Shard) and choose one of the 12 wood textures to generate and bind the sign." } },
    { q: { zh: "回程終點與去程起點為同一節點時如何處理？", en: "What happens when the inbound terminus and outbound start share a node?" }, a: { zh: "站牌介面會自動隱藏僅供下客的終點方向，只列出可發車的方向按鈕，並阻止在非循環線終點發車。", en: "Stop signs hide the alighting-only terminating direction and prevent reverse spawning at non-circular terminals." } },
    { q: { zh: "一般乘客是否能進入編輯介面？", en: "Can regular passengers open edit menus?" }, a: { zh: "不能。巴士站告示牌對一般玩家僅提供發車與乘車功能。", en: "No. Stop signs are passenger-only for regular players." } },
    { q: { zh: "升級至 v3.1.0 後原有路線資料是否保留？", en: "Are existing route files compatible with v3.1.0?" }, a: { zh: "保留。所有 YAML 資料格式維持向下相容，雙向欄位 bidirectional-peers 僅在使用雙向連接時寫入，無需重建路線。", en: "Yes. All YAML formats remain backward-compatible; bidirectional-peers is only written when two-way links are configured." } },
  { q: { zh: "如何切換介面語言，車站中英文名會否被隱藏？", en: "How do I switch UI language, and are bilingual stop names kept?" }, a: { zh: "可在巴士站面板 Slot 51、管理中心頂欄 Slot 7，或執行 /transit lang zh 或 /transit lang en 切換個人介面語言。介面文字會切換為單一語言，車站與目的地名稱仍維持顯示全部已設定語言。", en: "Use Stop Panel Slot 51, Studio Slot 7, or /transit lang zh / en to switch your personal UI language. UI labels become single-language while stop and destination names keep all configured languages." } },
  { q: { zh: "站牌第 4 行放不下所有路線怎麼辦？", en: "What happens when a stop sign runs out of room on line 4?" }, a: { zh: "綁定新路線後若現有站牌容量不足，聊天欄會提示並提供 [放置延續站牌] 按鈕（/chlbus sign addextra <stopId>）。在附近方塊放置第 2 塊站牌後，第 2 至 4 行會自動用來繼續列示其餘路線。", en: "When a stop has more routes than fit on line 4, chat prompts you with a [Place Extra Sign] button (/chlbus sign addextra <stopId>). Additional signs bound to the same stop continue listing routes across lines 2 to 4." } }
  ];

  const CFG = [
    ["eta-sign-header-zh", '"到站預報"', { zh: "ETA 到站時間牌中文標題（每 3 秒與英文輪替）", en: "Chinese header for Live ETA signs" }],
    ["eta-sign-header-en", '"Arrival ETA"', { zh: "ETA 到站時間牌英文標題", en: "English header for Live ETA signs" }],
    ["eta-sign-continuation-zh", '"續 ETA"', { zh: "第 2 塊及以上延續 ETA 牌的中文標題", en: "Chinese header for continuation ETA signs (#2+)" }],
    ["eta-sign-continuation-en", '"Cont."', { zh: "第 2 塊及以上延續 ETA 牌的英文標題", en: "English header for continuation ETA signs (#2+)" }],
    ["eta-refresh-interval-seconds", "1", { zh: "實體 ETA 牌與巴士站面板自動刷新間隔（秒）", en: "Refresh interval for Live ETA signs and open stop panels (seconds)" }],
    ["nametag-cycle-seconds", "3.0", { zh: "巴士車身 Nametag 雙語輪播秒數", en: "Seconds per rotating bus nametag slide" }],
    ["formation-max-drift-blocks", "6.0", { zh: "車卡編隊最大允許偏離距離（格）", en: "Max allowed car formation drift before despawn" }],
    ["manual-spawn-clearance-meters", "12.0", { zh: "手動叫車防疊車間距（公尺）", en: "Manual spawn anti-stacking clearance (m)" }],
    ["default-road-speed-kmh", "50.0", { zh: "未設限速節點的共用路段預設速度（km/h）", en: "Default speed for unset shared road nodes (km/h)" }],
    ["default-bus-length-cars", "10", { zh: "預設每層車卡數量（2 至 20；雙層總座位為兩倍）", en: "Default cars per deck (2-20; doubled for double-deckers)" }],
    ["allow-terminal-continue", "true", { zh: "允許乘客於總站免下車續搭回程或循環下一圈", en: "Allow seamless terminal continuation for seated passengers" }],
    ["default-driver-max-speed-kmh", "65.0", { zh: "司機模式獨立覆寫未指定時的預設上限（km/h）", en: "Default Driver Mode max speed when overriding (km/h)" }],
    ["traffic-lookahead-blocks", "120.0", { zh: "前車偵測路徑採樣距離（格）", en: "Traffic look-ahead path distance (blocks)" }],
    ["following-gap-meters", "2.5", { zh: "跟車目標車距（公尺，硬停車門檻 2.1 至 2.3m）", en: "Target car-following gap (meters)" }],
    ["accel-curve", '"SMOOTH2"', { zh: "預設加速曲線", en: "Default acceleration curve" }],
    ["brake-curve", '"SMOOTH2"', { zh: "預設煞車曲線", en: "Default braking curve" }],
    ["acceleration-kmh-per-second", "14.0", { zh: "加速速率（km/h/s）", en: "Acceleration rate" }],
    ["braking-kmh-per-second", "18.0", { zh: "煞車速率（km/h/s）", en: "Braking rate" }],
    ["comfort-brake-mps2", "2.2", { zh: "前瞻式煞車減速度（m/s²）", en: "Look-ahead braking deceleration" }],
    ["lookahead-distance-blocks", "250.0", { zh: "前方限速與站點預判距離（格）", en: "Look-ahead distance (blocks)" }],
    ["default-stop-wait-seconds", "8", { zh: "中途站預設停靠秒數", en: "Default intermediate stop dwell time (s)" }],
    ["terminal-wait-seconds", "10", { zh: "終點站停靠秒數", en: "Terminal dwell time (s)" }],
    ["auto-dispatch-player-radius", "180.0", { zh: "自動發車玩家感應半徑（格）", en: "Auto-dispatch player radius (blocks)" }],
    ["max-active-buses-per-route", "3", { zh: "每條路線同時運行巴士數量上限", en: "Maximum active buses per route" }],
    ["use-bossbar-hud", "true", { zh: "僅使用頂部 BossBar 顯示乘車資訊", en: "Top BossBar-only HUD" }],
    ["empty-despawn-seconds", "15", { zh: "空車自動收車等待秒數", en: "Empty bus despawn delay (s)" }]
  ];

  const toast = document.getElementById("toast");
  let toastT = null;
  function copyText(txt) {
    const done = () => {
      toast.textContent = lang === "zh" ? "已複製" : "Copied";
      toast.classList.add("show");
      clearTimeout(toastT);
      toastT = setTimeout(() => toast.classList.remove("show"), 1500);
    };
    if (navigator.clipboard) {
      navigator.clipboard.writeText(txt).then(done).catch(() => {
        const ta = document.createElement("textarea");
        ta.value = txt; document.body.appendChild(ta); ta.select(); document.execCommand("copy"); ta.remove(); done();
      });
    } else {
      const ta = document.createElement("textarea");
      ta.value = txt; document.body.appendChild(ta); ta.select(); document.execCommand("copy"); ta.remove(); done();
    }
  }

  function switchTab(id) {
    activeTab = id;
    document.querySelectorAll(".tab-btn").forEach(b => b.classList.toggle("active", b.dataset.tab === id));
    document.querySelectorAll(".tab-panel").forEach(p => p.classList.toggle("active", p.id === `tab-${id}`));
    window.scrollTo({ top: 0, behavior: "smooth" });
  }

  function applyLang() {
    document.documentElement.lang = lang === "zh" ? "zh-Hant" : "en";
    document.querySelectorAll("[data-zh][data-en]").forEach(el => el.textContent = el.dataset[lang]);
    document.getElementById("langToggle").textContent = lang === "zh" ? "EN" : "中";
    const isDark = document.documentElement.dataset.theme === "dark";
    document.getElementById("themeToggle").textContent = isDark
      ? (lang === "zh" ? "淺色模式" : "Light")
      : (lang === "zh" ? "深色模式" : "Dark");
  }

  function renderHome() {
    document.getElementById("taskGrid").innerHTML = TASKS.map(t => `
      <button type="button" class="task-card" data-go="${t.tab}">
        <div class="task-icon">${t.icon}</div>
        <div class="task-title">${t.title[lang]}</div>
        <div class="task-desc">${t.desc[lang]}</div>
      </button>
    `).join("");
    document.querySelectorAll(".task-card").forEach(c => c.addEventListener("click", () => switchTab(c.dataset.go)));

    document.getElementById("fiveSteps").innerHTML = FIVE_STEPS.map((s, i) => `
      <div class="step-item">
        <div class="step-badge">${i + 1}</div>
        <div>
          <p style="color:var(--text);font-weight:600;margin-bottom:${s.cmd ? "6px" : "0"}">${s[lang]}</p>
          ${s.cmd ? `<code class="copy-pill" data-copy="${s.cmd}">${s.cmd}</code>` : ""}
        </div>
      </div>
    `).join("");
    bindCopy();
  }

  function renderTools() {
    const hb = document.getElementById("hotbarRow");
    hb.innerHTML = TOOLS.map(t => `
      <button type="button" class="hb-btn ${t.slot === selectedSlot ? "active" : ""}" data-slot="${t.slot}" title="${t.name[lang]}">
        ${t.badge ? `<span class="hb-tag">${t.badge}</span>` : ""}
        <span class="hb-emoji">${t.icon}</span>
        <span class="hb-num">${t.slot + 1}</span>
      </button>
    `).join("");
    hb.querySelectorAll(".hb-btn").forEach(b => b.addEventListener("click", () => {
      selectedSlot = Number(b.dataset.slot);
      renderTools();
    }));

    const t = TOOLS[selectedSlot];
    document.getElementById("hotbarCard").innerHTML = `
      <div class="tool-head">
        <div class="big">${t.icon}</div>
        <div><h3>[${lang === "zh" ? "第" : "Slot"} ${t.slot + 1}${lang === "zh" ? " 格" : ""}] ${t.name[lang]}</h3><small>${t.mat}</small></div>
      </div>
      <div class="tool-actions">
        ${t.rows.map(r => `<div class="tool-row"><span class="key-pill">${r.k}</span><span>${r[lang]}</span></div>`).join("")}
      </div>
    `;

    document.getElementById("driverGrid").innerHTML = DRIVER_BTNS.map(d => `<div class="driver-item">${d[lang]}</div>`).join("");
  }

  function renderLinkSvg() {
    const svg = document.getElementById("linkSvg");
    const note = document.getElementById("linkNote");
    const dark = document.documentElement.dataset.theme === "dark";
    const textCol = dark ? "#eef2f7" : "#111827";
    const nodeFill = dark ? "#171f2e" : "#ffffff";

    if (linkMode === "direct") {
      svg.innerHTML = `
        <defs><marker id="ag" markerWidth="10" markerHeight="10" refX="8" refY="3" orient="auto"><path d="M0,0 L0,6 L9,3 z" fill="#059669"/></marker></defs>
        <line x1="150" y1="95" x2="325" y2="95" stroke="#059669" stroke-width="5" marker-end="url(#ag)"/>
        <line x1="395" y1="95" x2="570" y2="95" stroke="#059669" stroke-width="5" marker-end="url(#ag)"/>
        <circle cx="115" cy="95" r="30" fill="${nodeFill}" stroke="#059669" stroke-width="4"/>
        <circle cx="360" cy="95" r="30" fill="${nodeFill}" stroke="#d97706" stroke-width="4"/>
        <circle cx="605" cy="95" r="30" fill="${nodeFill}" stroke="#0284c7" stroke-width="4"/>
        <text x="115" y="101" text-anchor="middle" fill="${textCol}" font-size="16" font-weight="800">#A</text>
        <text x="360" y="101" text-anchor="middle" fill="${textCol}" font-size="16" font-weight="800">#B</text>
        <text x="605" y="101" text-anchor="middle" fill="${textCol}" font-size="16" font-weight="800">#C</text>
        <text x="235" y="76" text-anchor="middle" fill="#059669" font-size="13" font-weight="700">A → B</text>
        <text x="480" y="76" text-anchor="middle" fill="#059669" font-size="13" font-weight="700">Auto-selects #B → C</text>`;
      note.textContent = lang === "zh"
        ? "預設竹子模式：連接 A → B 後會自動選取 B，繼續連接 C 時維持單線，不會建立 Switch。"
        : "Default Bamboo mode: linking A to B auto-selects B so chaining to C stays a single line without creating a Switch.";
    } else {
      svg.innerHTML = `
        <defs>
          <marker id="ag2" markerWidth="10" markerHeight="10" refX="8" refY="3" orient="auto"><path d="M0,0 L0,6 L9,3 z" fill="#059669"/></marker>
          <marker id="ap2" markerWidth="10" markerHeight="10" refX="8" refY="3" orient="auto"><path d="M0,0 L0,6 L9,3 z" fill="#7c3aed"/></marker>
        </defs>
        <line x1="150" y1="95" x2="295" y2="95" stroke="#059669" stroke-width="5" marker-end="url(#ag2)"/>
        <path d="M 360 85 Q 460 38 570 46" fill="none" stroke="#059669" stroke-width="5" marker-end="url(#ag2)"/>
        <path d="M 360 105 Q 460 152 570 144" fill="none" stroke="#7c3aed" stroke-width="5" marker-end="url(#ap2)"/>
        <circle cx="115" cy="95" r="28" fill="${nodeFill}" stroke="#059669" stroke-width="4"/>
        <circle cx="330" cy="95" r="30" fill="${nodeFill}" stroke="#7c3aed" stroke-width="4"/>
        <circle cx="605" cy="46" r="26" fill="${nodeFill}" stroke="#059669" stroke-width="4"/>
        <circle cx="605" cy="144" r="26" fill="${nodeFill}" stroke="#7c3aed" stroke-width="4"/>
        <text x="115" y="101" text-anchor="middle" fill="${textCol}" font-size="14" font-weight="800">#IN</text>
        <text x="330" y="100" text-anchor="middle" fill="#7c3aed" font-size="12" font-weight="800">SWITCH</text>
        <text x="605" y="51" text-anchor="middle" fill="${textCol}" font-size="13" font-weight="800">104</text>
        <text x="605" y="149" text-anchor="middle" fill="${textCol}" font-size="13" font-weight="800">902</text>`;
      note.textContent = lang === "zh"
        ? "木棒分叉模式：用於三岔路口或迴旋處。建立分支後左鍵該節點，指派各路線要行駛的出口。"
        : "Stick Branch mode: use at junctions or roundabouts, then left-click the node to assign each route's exit branch.";
    }
  }

  function renderCmds() {
    const cats = [
      { id: "all", zh: "全部", en: "All" },
      { id: "player", zh: "乘客", en: "Player" },
      { id: "route", zh: "路線與變體", en: "Route/Variant" },
      { id: "company", zh: "公司", en: "Company" },
      { id: "stop", zh: "巴士站", en: "Stops" },
      { id: "switch", zh: "速度與分叉", en: "Speed/Switch" },
      { id: "edit", zh: "編輯與管理", en: "Edit/Admin" }
    ];
    document.getElementById("cmdCats").innerHTML = cats.map(c =>
      `<button type="button" class="chip-btn ${c.id === cmdCat ? "active" : ""}" data-cat="${c.id}">${c[lang]}</button>`
    ).join("");
    document.querySelectorAll("#cmdCats .chip-btn").forEach(b => b.addEventListener("click", () => {
      cmdCat = b.dataset.cat; renderCmds();
    }));

    const q = document.getElementById("cmdSearch").value.trim().toLowerCase();
    const list = COMMANDS.filter(c => {
      if (cmdCat !== "all" && c.cat !== cmdCat) return false;
      if (!q) return true;
      const argText = (c.args || []).map(a => `${a.p} ${a.zh} ${a.en}`).join(" ").toLowerCase();
      return c.cmd.toLowerCase().includes(q)
        || (c.ex || "").toLowerCase().includes(q)
        || c.zh.toLowerCase().includes(q)
        || c.en.toLowerCase().includes(q)
        || argText.includes(q);
    });
    document.getElementById("cmdList").innerHTML = list.map(c => `
      <div class="cmd-card">
        <div class="cmd-head">
          <div class="cmd-code">${c.cmd.replace(/</g, "&lt;").replace(/>/g, "&gt;")}</div>
          <span class="perm-pill ${c.perm}">${c.perm === "use" ? (lang === "zh" ? "所有玩家" : "All") : "OP"}</span>
        </div>
        <div class="cmd-desc">${c[lang]}</div>
        ${c.args && c.args.length ? `<ul class="arg-list">${c.args.map(a => `
          <li class="arg-item"><span class="arg-name">${a.p.replace(/</g, "&lt;").replace(/>/g, "&gt;")}</span><span>${a[lang]}</span></li>
        `).join("")}</ul>` : ""}
        <div class="cmd-ex-row">
          <span>${lang === "zh" ? "範例（點擊複製）：" : "Example (click to copy):"}</span>
          <code class="copy-pill" data-copy="${c.ex || c.cmd}">${c.ex || c.cmd}</code>
        </div>
      </div>
    `).join("") || `<p class="muted">${lang === "zh" ? "找不到符合條件的指令。" : "No matching commands found."}</p>`;
    bindCopy();
  }

  function evalCubicBezier1D(u, p1, p2) {
    const inv = 1 - u;
    return 3 * inv * inv * u * p1 + 3 * inv * u * u * p2 + u * u * u;
  }

  function evalCubicBezierDeriv1D(u, p1, p2) {
    const inv = 1 - u;
    return 3 * inv * inv * p1 + 6 * inv * u * (p2 - p1) + 3 * u * u * (1 - p2);
  }

  function solveCubicBezier(t, x1, y1, x2, y2) {
    if (t <= 0) return 0;
    if (t >= 1) return 1;
    const cx1 = Math.max(0, Math.min(1, x1));
    const cx2 = Math.max(0, Math.min(1, x2));
    let u = t;
    for (let i = 0; i < 8; i++) {
      const err = evalCubicBezier1D(u, cx1, cx2) - t;
      if (Math.abs(err) < 1e-6) return evalCubicBezier1D(u, y1, y2);
      const dx = evalCubicBezierDeriv1D(u, cx1, cx2);
      if (Math.abs(dx) < 1e-6) break;
      u -= err / dx;
      if (u < 0 || u > 1) break;
    }
    let lo = 0, hi = 1;
    u = t;
    for (let i = 0; i < 24; i++) {
      const x = evalCubicBezier1D(u, cx1, cx2);
      if (Math.abs(x - t) < 1e-6) break;
      if (x < t) lo = u; else hi = u;
      u = 0.5 * (lo + hi);
    }
    return evalCubicBezier1D(u, y1, y2);
  }

  function compileMathCurve(raw) {
    let src = (raw || "").trim();
    const low = src.toLowerCase();
    if (low.startsWith("expr:") || low.startsWith("math:")) src = src.slice(5).trim();
    if (src.length === 0) throw new Error(lang === "zh" ? "方程式不可為空白。" : "Equation cannot be empty.");
    let pos = 0;
    let depth = 0;
    const skip = () => { while (pos < src.length && /\s/.test(src[pos])) pos++; };
    const peek = () => { skip(); return pos < src.length ? src[pos] : ""; };
    const match = ch => { if (peek() === ch) { pos++; return true; } return false; };
    const canImpMul = () => { const c = peek(); return c === "(" || /[a-zA-Z_]/.test(c); };

    function parseAddSub() {
      let left = parseMulDiv();
      while (true) {
        const c = peek();
        if (c === "+") { pos++; const r = parseMulDiv(), l = left; left = t => l(t) + r(t); }
        else if (c === "-") { pos++; const r = parseMulDiv(), l = left; left = t => l(t) - r(t); }
        else return left;
      }
    }
    function parseMulDiv() {
      let left = parseUnary();
      while (true) {
        const c = peek();
        if (c === "*") { pos++; const r = parseUnary(), l = left; left = t => l(t) * r(t); }
        else if (c === "/") { pos++; const r = parseUnary(), l = left; left = t => l(t) / r(t); }
        else if (canImpMul()) { const r = parseUnary(), l = left; left = t => l(t) * r(t); }
        else return left;
      }
    }
    function parseUnary() {
      const c = peek();
      if (c === "+") { pos++; return parseUnary(); }
      if (c === "-") { pos++; const inner = parseUnary(); return t => -inner(t); }
      return parsePower();
    }
    function parsePower() {
      const base = parsePrimary();
      if (peek() === "^") { pos++; const exp = parseUnary(); return t => Math.pow(base(t), exp(t)); }
      return base;
    }
    function parsePrimary() {
      if (++depth > 32) throw new Error("Max nesting depth exceeded.");
      try {
        const c = peek();
        if (c === "") throw new Error("Unexpected end of equation.");
        if (c === "(") {
          pos++;
          const inner = parseAddSub();
          if (match(")") === false) throw new Error("Missing closing ')'.");
          return inner;
        }
        if (/[0-9.]/.test(c)) {
          const st = pos;
          while (pos < src.length && /[0-9.]/.test(src[pos])) pos++;
          const num = Number(src.slice(st, pos));
          if (Number.isNaN(num)) throw new Error("Invalid number.");
          return () => num;
        }
        if (/[a-zA-Z_]/.test(c)) {
          const st = pos;
          while (pos < src.length && /[a-zA-Z0-9_]/.test(src[pos])) pos++;
          const name = src.slice(st, pos).toLowerCase();
          if (peek() === "(") {
            pos++;
            const args = [];
            if (peek() !== ")") {
              args.push(parseAddSub());
              while (match(",")) args.push(parseAddSub());
            }
            if (match(")") === false) throw new Error("Missing ')' after " + name + ".");
            const req = n => { if (args.length !== n) throw new Error(name + "() expects " + n + " arg(s)."); };
            switch (name) {
              case "sin": req(1); return t => Math.sin(args[0](t));
              case "cos": req(1); return t => Math.cos(args[0](t));
              case "tan": req(1); return t => Math.tan(args[0](t));
              case "asin": req(1); return t => Math.asin(args[0](t));
              case "acos": req(1); return t => Math.acos(args[0](t));
              case "atan": req(1); return t => Math.atan(args[0](t));
              case "sqrt": req(1); return t => Math.sqrt(args[0](t));
              case "abs": req(1); return t => Math.abs(args[0](t));
              case "exp": req(1); return t => Math.exp(args[0](t));
              case "ln": case "log": req(1); return t => Math.log(args[0](t));
              case "log10": req(1); return t => Math.log10(args[0](t));
              case "smoothstep": req(1); return t => { const v = Math.max(0, Math.min(1, args[0](t))); return v * v * (3 - 2 * v); };
              case "smootherstep": req(1); return t => { const v = Math.max(0, Math.min(1, args[0](t))); return v * v * v * (v * (v * 6 - 15) + 10); };
              case "power": req(1); return t => Math.pow(t, args[0](t));
              case "pow": req(2); return t => Math.pow(args[0](t), args[1](t));
              case "min": req(2); return t => Math.min(args[0](t), args[1](t));
              case "max": req(2); return t => Math.max(args[0](t), args[1](t));
              case "clamp": req(3); return t => Math.max(args[1](t), Math.min(args[2](t), args[0](t)));
              case "bezier":
                if (args.length === 2) return t => solveCubicBezier(t, 0.33, args[0](t), 0.67, args[1](t));
                if (args.length === 4) return t => solveCubicBezier(t, args[0](t), args[1](t), args[2](t), args[3](t));
                throw new Error("bezier() expects 2 or 4 args.");
              default: throw new Error("Unknown function: " + name);
            }
          }
          if (name === "t" || name === "p" || name === "x") return t => t;
          if (name === "pi") return () => Math.PI;
          if (name === "e") return () => Math.E;
          throw new Error("Unknown symbol: " + name);
        }
        throw new Error("Unexpected character: " + c);
      } finally {
        depth--;
      }
    }

    const root = parseAddSub();
    if (peek() !== "") throw new Error("Unexpected character: " + src[pos]);
    return t => {
      if (t <= 0) return 0;
      if (t >= 1) return 1;
      const v = root(t);
      if (Number.isFinite(v) === false) return NaN;
      return Math.max(0, Math.min(1, v));
    };
  }

  function renderCurves() {
    document.getElementById("curveBtns").innerHTML = Object.keys(CURVES).map(k =>
      `<button type="button" class="chip-btn ${k === selectedCurve && (document.getElementById("customEqInput").value.trim() === "") ? "active" : ""}" data-c="${k}">${k}</button>`
    ).join("");
    document.querySelectorAll("#curveBtns .chip-btn").forEach(b => b.addEventListener("click", () => {
      document.getElementById("customEqInput").value = "";
      selectedCurve = b.dataset.c;
      renderCurves();
      drawCurve();
    }));
    drawCurve();
  }

  function drawCurve() {
    const canvas = document.getElementById("curveCanvas");
    const ctx = canvas.getContext("2d");
    const maxKmh = Number(document.getElementById("speedSlider").value);
    const accelRate = Number(document.getElementById("accelSlider").value);
    const brakeRate = Number(document.getElementById("brakeSlider").value);
    document.getElementById("speedVal").textContent = `${maxKmh} km/h`;
    document.getElementById("accelVal").textContent = `${accelRate} km/h/s`;
    document.getElementById("brakeVal").textContent = `${brakeRate} km/h/s`;

    const eqRaw = document.getElementById("customEqInput").value.trim();
    const errEl = document.getElementById("eqError");
    let evalFn = CURVES[selectedCurve].fn;
    let specLabel = selectedCurve.toLowerCase();
    let descText = `${selectedCurve} · ${CURVES[selectedCurve][lang]}`;
    errEl.textContent = "";

    if (eqRaw.length > 0) {
      try {
        const compiled = compileMathCurve(eqRaw);
        const testVals = [0.25, 0.5, 0.75].map(t => compiled(t));
        if (testVals.some(v => Number.isFinite(v) === false)) {
          throw new Error(lang === "zh" ? "方程式在區間內產生 NaN 或無限大。" : "Equation yields NaN or Infinity.");
        }
        evalFn = compiled;
        specLabel = eqRaw;
        descText = `f(0.25)=${testVals[0].toFixed(2)}, f(0.5)=${testVals[1].toFixed(2)}, f(0.75)=${testVals[2].toFixed(2)}`;
      } catch (e) {
        errEl.textContent = e.message;
      }
    } else {
      const s = [0.25, 0.5, 0.75].map(t => evalFn(t).toFixed(2));
      descText += ` | f(0.25)=${s[0]}, f(0.5)=${s[1]}, f(0.75)=${s[2]}`;
    }

    document.getElementById("curveDesc").textContent = descText;
    const cmdCurve = `/chlbus route setcurve isb106 ${specLabel}`;
    const btnCurve = document.getElementById("copyCurveBtn");
    btnCurve.textContent = cmdCurve;
    btnCurve.onclick = () => copyText(cmdCurve);

    const cmdAccel = `/chlbus route setaccel isb106 ${accelRate}`;
    const btnAccel = document.getElementById("copyAccelBtn");
    btnAccel.textContent = cmdAccel;
    btnAccel.onclick = () => copyText(cmdAccel);

    const tAccel = Math.max(0.6, maxKmh / accelRate);
    const tCruise = Math.max(2.0, (tAccel + maxKmh / brakeRate) * 0.35);
    const tBrake = Math.max(0.6, maxKmh / brakeRate);
    const tTotal = tAccel + tCruise + tBrake;

    const w = canvas.width, h = canvas.height;
    ctx.clearRect(0, 0, w, h);
    const padL = 52, padR = 20, padT = 20, padB = 34;
    const pw = w - padL - padR, ph = h - padT - padB;
    const dark = document.documentElement.dataset.theme === "dark";

    ctx.strokeStyle = dark ? "rgba(255,255,255,0.12)" : "rgba(15,23,42,0.1)";
    ctx.fillStyle = dark ? "#a1b0c7" : "#526074";
    ctx.font = "12px ui-monospace, monospace";
    for (let i = 0; i <= 4; i++) {
      const y = padT + (ph * i) / 4;
      ctx.beginPath(); ctx.moveTo(padL, y); ctx.lineTo(padL + pw, y); ctx.stroke();
      ctx.textAlign = "right";
      ctx.fillText(String(Math.round(maxKmh * (1 - i / 4))), padL - 8, y + 4);
    }
    ctx.textAlign = "center";
    for (let i = 0; i <= 4; i++) {
      const x = padL + (pw * i) / 4;
      ctx.fillText(((tTotal * i) / 4).toFixed(1) + "s", x, h - 10);
    }

    ctx.beginPath();
    const samples = 180;
    for (let i = 0; i <= samples; i++) {
      const sec = (tTotal * i) / samples;
      let r = 1;
      if (sec < tAccel) {
        r = evalFn(sec / tAccel);
      } else if (sec > tAccel + tCruise) {
        r = 1 - evalFn((sec - tAccel - tCruise) / tBrake);
      }
      if (Number.isFinite(r) === false) r = 0;
      r = Math.max(0, Math.min(1, r));
      const x = padL + (i / samples) * pw;
      const y = padT + (1 - r) * ph;
      if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
    }
    ctx.strokeStyle = dark ? "#38bdf8" : "#0284c7";
    ctx.lineWidth = 4;
    ctx.stroke();
  }

  function renderFaqAndCfg() {
    document.getElementById("faqBox").innerHTML = FAQS.map(f => `
      <div class="faq-entry"><h4>${f.q[lang]}</h4><p>${f.a[lang]}</p></div>
    `).join("");
    document.getElementById("cfgBody").innerHTML = CFG.map(([k, d, desc]) =>
      `<tr><td><code>${k}</code></td><td><code>${d}</code></td><td>${desc[lang]}</td></tr>`
    ).join("");
  }

  function bindCopy() {
    document.querySelectorAll("[data-copy]").forEach(el => {
      if (el.dataset.bound) return;
      el.dataset.bound = "1";
      el.addEventListener("click", () => copyText(el.dataset.copy));
    });
  }

  function renderCreateGuide() {
    const modeBox = document.getElementById("createModeBox");
    if (!modeBox) return;
    if (createMode === "twoway") {
      modeBox.innerHTML = lang === "zh" ? `
        <div class="step-item">
          <div class="step-badge">7</div>
          <div>
            <h3>設定去程（Outbound / main）目的地、起終點與站點綁定</h3>
            <p>新建立的路線預設包含 <code>main</code> 變體（方向 <code>outbound</code>）。持有第 6 格 Line Brush 按 Shift + 右鍵選擇 <strong>106 [去程 / main]</strong>。<strong>左鍵</strong>起點節點設定 START，<strong>Shift + 左鍵</strong>終點節點設定 TERMINAL，再逐站右鍵綁定，或執行 autobind 指令一次綁定沿途站點。</p>
            <div class="cmd-explain">
              <div class="cmd-syntax-line">設定目的地：<code class="copy-pill" data-copy="/chlbus variant setdest isb106 main Terminal A">/chlbus variant setdest isb106 main Terminal A</code></div>
              <div class="cmd-syntax-line">自動綁站語法：<span class="cmd-syntax">/chlbus route autobind &lt;internalId&gt; &lt;variantId&gt;</span></div>
              <div class="cmd-syntax-line">範例：<code class="copy-pill" data-copy="/chlbus route autobind isb106 main">/chlbus route autobind isb106 main</code></div>
              <ul class="arg-list">
                <li class="arg-item"><span class="arg-name">isb106</span><span>路線內部 ID。</span></li>
                <li class="arg-item"><span class="arg-name">main</span><span>變體 ID。系統由 main 起點追蹤至終點，僅將 <code>isb106:main</code> 綁定至沿途站點。</span></li>
              </ul>
            </div>
          </div>
        </div>
        <div class="step-item">
          <div class="step-badge">8</div>
          <div>
            <h3>建立回程（Inbound）並綁定回程站點</h3>
            <p>持有第 6 格 Line Brush 按 <strong>Shift + F</strong>，若尚未建立回程會自動新增 <code>inbound</code>。亦可執行以下指令手動建立：</p>
            <div class="cmd-explain">
              <div class="cmd-syntax-line">建立變體語法：<span class="cmd-syntax">/chlbus variant create &lt;internalId&gt; &lt;variantId&gt; &lt;displayName&gt; &lt;direction&gt;</span></div>
              <div class="cmd-syntax-line">範例：<code class="copy-pill" data-copy="/chlbus variant create isb106 inbound Inbound inbound">/chlbus variant create isb106 inbound Inbound inbound</code></div>
              <ul class="arg-list">
                <li class="arg-item"><span class="arg-name">isb106</span><span>所屬路線內部 ID。</span></li>
                <li class="arg-item"><span class="arg-name">inbound</span><span>新變體唯一 ID（用於指令、分叉規則與站點綁定 <code>isb106:inbound</code>）。</span></li>
                <li class="arg-item"><span class="arg-name">Inbound</span><span>顯示名稱（Format C 名牌會顯示此文字）。</span></li>
                <li class="arg-item"><span class="arg-name">inbound</span><span>方向類型：<code>outbound</code>、<code>inbound</code> 或 <code>circular</code>。</span></li>
              </ul>
              <div class="cmd-syntax-line" style="margin-top:6px">設定回程目的地：<code class="copy-pill" data-copy="/chlbus variant setdest isb106 inbound Terminal B">/chlbus variant setdest isb106 inbound Terminal B</code></div>
              <div class="cmd-syntax-line">綁定回程站點：<code class="copy-pill" data-copy="/chlbus route autobind isb106 inbound">/chlbus route autobind isb106 inbound</code></div>
            </div>
            <p class="small-note">說明：去程與回程採用獨立綁定（即使關閉 Express Mode 亦僅停靠綁定該方向的站點）。共用總站會自動隱藏僅供下客的終點方向。</p>
          </div>
        </div>
      ` : `
        <div class="step-item">
          <div class="step-badge">7</div>
          <div>
            <h3>Set Outbound (main) Destination, Endpoints, and Stop Bindings</h3>
            <p>Every new route includes a default <code>main</code> variant (<code>outbound</code>). Hold Slot 6 (Line Brush), press Shift + Right-Click to select <strong>106 [Outbound / main]</strong>, <strong>left-click</strong> the origin node for START, and <strong>Shift + Left-Click</strong> the end node for TERMINAL. Bind stops manually or with autobind:</p>
            <div class="cmd-explain">
              <div class="cmd-syntax-line">Destination: <code class="copy-pill" data-copy="/chlbus variant setdest isb106 main Terminal A">/chlbus variant setdest isb106 main Terminal A</code></div>
              <div class="cmd-syntax-line">Syntax: <span class="cmd-syntax">/chlbus route autobind &lt;internalId&gt; &lt;variantId&gt;</span></div>
              <div class="cmd-syntax-line">Example: <code class="copy-pill" data-copy="/chlbus route autobind isb106 main">/chlbus route autobind isb106 main</code></div>
              <ul class="arg-list">
                <li class="arg-item"><span class="arg-name">isb106</span><span>Route internal ID.</span></li>
                <li class="arg-item"><span class="arg-name">main</span><span>Traces from main START to main TERMINAL and binds only <code>isb106:main</code>.</span></li>
              </ul>
            </div>
          </div>
        </div>
        <div class="step-item">
          <div class="step-badge">8</div>
          <div>
            <h3>Create Inbound Variant and Bind Return Stops</h3>
            <p>Hold Slot 6 and press <strong>Shift + F</strong> to create <code>inbound</code> automatically if missing, or run the command below:</p>
            <div class="cmd-explain">
              <div class="cmd-syntax-line">Syntax: <span class="cmd-syntax">/chlbus variant create &lt;internalId&gt; &lt;variantId&gt; &lt;displayName&gt; &lt;direction&gt;</span></div>
              <div class="cmd-syntax-line">Example: <code class="copy-pill" data-copy="/chlbus variant create isb106 inbound Inbound inbound">/chlbus variant create isb106 inbound Inbound inbound</code></div>
              <ul class="arg-list">
                <li class="arg-item"><span class="arg-name">isb106</span><span>Target route internal ID.</span></li>
                <li class="arg-item"><span class="arg-name">inbound</span><span>Unique variant ID (used for <code>isb106:inbound</code> bindings).</span></li>
                <li class="arg-item"><span class="arg-name">Inbound</span><span>Display label (shown on Format C nametags).</span></li>
                <li class="arg-item"><span class="arg-name">inbound</span><span>Direction type: <code>outbound</code>, <code>inbound</code>, or <code>circular</code>.</span></li>
              </ul>
              <div class="cmd-syntax-line" style="margin-top:6px">Destination: <code class="copy-pill" data-copy="/chlbus variant setdest isb106 inbound Terminal B">/chlbus variant setdest isb106 inbound Terminal B</code></div>
              <div class="cmd-syntax-line">Auto-bind: <code class="copy-pill" data-copy="/chlbus route autobind isb106 inbound">/chlbus route autobind isb106 inbound</code></div>
            </div>
            <p class="small-note">Note: outbound and inbound bindings are independent even when Express Mode is off. Shared termini hide the alighting-only direction automatically.</p>
          </div>
        </div>
      `;
    } else {
      modeBox.innerHTML = lang === "zh" ? `
        <div class="step-item">
          <div class="step-badge">7</div>
          <div>
            <h3>建立循環線變體並閉合環狀路徑</h3>
            <p>於路線工作台頂部點擊 Circular 按鈕，或執行以下指令。確認最後一個道路節點已使用第 2 格竹子連回起點站節點，形成閉合迴圈。</p>
            <div class="cmd-explain">
              <div class="cmd-syntax-line">語法：<span class="cmd-syntax">/chlbus variant create &lt;internalId&gt; &lt;variantId&gt; &lt;displayName&gt; &lt;direction&gt;</span></div>
              <div class="cmd-syntax-line">範例：<code class="copy-pill" data-copy="/chlbus variant create isb106 circular Circular circular">/chlbus variant create isb106 circular Circular circular</code></div>
              <ul class="arg-list">
                <li class="arg-item"><span class="arg-name">isb106</span><span>所屬路線內部 ID。</span></li>
                <li class="arg-item"><span class="arg-name">circular</span><span>變體唯一 ID。</span></li>
                <li class="arg-item"><span class="arg-name">Circular</span><span>顯示名稱。</span></li>
                <li class="arg-item"><span class="arg-name">circular</span><span>方向類型設為循環線，允許 START 與 TERMINAL 設為同一節點。</span></li>
              </ul>
            </div>
          </div>
        </div>
        <div class="step-item">
          <div class="step-badge">8</div>
          <div>
            <h3>設定起終點並綁定環線站點</h3>
            <p>使用第 6 格 Line Brush 選擇 <strong>106 [循環]</strong>：對起點站<strong>左鍵設定 START</strong>。若希望行駛一圈後返回原站結束，請對<strong>同一節點按 Shift + 左鍵設定 TERMINAL</strong>；若需持續循環，將 TERMINAL 保持為 <code>-1</code>。完成後綁定沿途站點：</p>
            <div class="cmd-explain">
              <div class="cmd-syntax-line">設定目的地：<code class="copy-pill" data-copy="/chlbus variant setdest isb106 circular Loop (Circular)">/chlbus variant setdest isb106 circular Loop (Circular)</code></div>
              <div class="cmd-syntax-line">自動綁站：<code class="copy-pill" data-copy="/chlbus route autobind isb106 circular">/chlbus route autobind isb106 circular</code></div>
            </div>
          </div>
        </div>
      ` : `
        <div class="step-item">
          <div class="step-badge">7</div>
          <div>
            <h3>Create a Circular Variant and Close the Loop</h3>
            <p>Click the Circular button in Route Workstation or run the command below. Verify that the final road node links back to the origin node using Slot 2 (Bamboo) to form a closed loop.</p>
            <div class="cmd-explain">
              <div class="cmd-syntax-line">Syntax: <span class="cmd-syntax">/chlbus variant create &lt;internalId&gt; &lt;variantId&gt; &lt;displayName&gt; &lt;direction&gt;</span></div>
              <div class="cmd-syntax-line">Example: <code class="copy-pill" data-copy="/chlbus variant create isb106 circular Circular circular">/chlbus variant create isb106 circular Circular circular</code></div>
              <ul class="arg-list">
                <li class="arg-item"><span class="arg-name">isb106</span><span>Route internal ID.</span></li>
                <li class="arg-item"><span class="arg-name">circular</span><span>Unique variant ID.</span></li>
                <li class="arg-item"><span class="arg-name">Circular</span><span>Display label.</span></li>
                <li class="arg-item"><span class="arg-name">circular</span><span>Direction type allowing START and TERMINAL to share the same node.</span></li>
              </ul>
            </div>
          </div>
        </div>
        <div class="step-item">
          <div class="step-badge">8</div>
          <div>
            <h3>Set Endpoints and Auto-Bind Loop Stops</h3>
            <p>With Slot 6 (Line Brush) set to <strong>106 [Circular]</strong>, <strong>left-click</strong> the origin for START. For a single-lap loop ending at origin, <strong>Shift + Left-Click the same node</strong> for TERMINAL, or leave <code>-1</code> for continuous looping. Then bind loop stops:</p>
            <div class="cmd-explain">
              <div class="cmd-syntax-line">Destination: <code class="copy-pill" data-copy="/chlbus variant setdest isb106 circular Loop (Circular)">/chlbus variant setdest isb106 circular Loop (Circular)</code></div>
              <div class="cmd-syntax-line">Auto-bind: <code class="copy-pill" data-copy="/chlbus route autobind isb106 circular">/chlbus route autobind isb106 circular</code></div>
            </div>
          </div>
        </div>
      `;
    }

    const chk = document.getElementById("createChecklist");
    if (chk) {
      const items = lang === "zh" ? [
        "已區分內部 ID（如 isb106）與顯示編號（如 106），並依需求完成巴士公司綁定。",
        "每個方向變體均已設定目的地文字。",
        "所有非分叉路段維持 DIRECT 單線連接，無多餘的 Switch。",
        "每個方向均已設定正確的 START 與 TERMINAL 節點。",
        "每個巴士站告示牌僅綁定該側行駛的方向。",
        "公路路段已設定 80、100 或 120 km/h 限速（未設定路段維持預設 50 km/h）。",
        "執行 /chlbus validate <internalId> 後確認各變體顯示 Healthy，並已完成試車。"
      ] : [
        "internalId (e.g. isb106) and displayNumber (e.g. 106) are set properly, and a company is bound if needed.",
        "Every variant has destination text configured.",
        "Non-junction segments use DIRECT links without unintended Switches.",
        "START and TERMINAL nodes are set for every direction.",
        "Each stop sign is bound only to the direction serving that side.",
        "Highway segments use explicit limits (unset urban nodes remain at 50 km/h).",
        "/chlbus validate <internalId> reports Healthy for every variant, and a test bus runs as expected."
      ];
      chk.innerHTML = items.map(t => `<li>${t}</li>`).join("");
    }
    bindCopy();
  }

  function renderAll() {
    applyLang();
    renderHome();
    renderCreateGuide();
    renderTools();
    renderLinkSvg();
    renderCmds();
    renderCurves();
    renderFaqAndCfg();
  }

  document.querySelectorAll(".tab-btn").forEach(b => b.addEventListener("click", () => switchTab(b.dataset.tab)));
  document.getElementById("langToggle").addEventListener("click", () => { lang = lang === "zh" ? "en" : "zh"; renderAll(); });
  document.getElementById("themeToggle").addEventListener("click", () => {
    document.documentElement.dataset.theme = document.documentElement.dataset.theme === "dark" ? "light" : "dark";
    renderAll();
  });
  document.getElementById("cmdSearch").addEventListener("input", renderCmds);
  document.getElementById("speedSlider").addEventListener("input", drawCurve);
  document.getElementById("accelSlider").addEventListener("input", drawCurve);
  document.getElementById("brakeSlider").addEventListener("input", drawCurve);
  document.getElementById("customEqInput").addEventListener("input", drawCurve);
  document.getElementById("clearEqBtn").addEventListener("click", () => {
    document.getElementById("customEqInput").value = "";
    renderCurves();
  });

  document.getElementById("btnDirect").addEventListener("click", () => {
    linkMode = "direct";
    document.getElementById("btnDirect").classList.add("active");
    document.getElementById("btnBranch").classList.remove("active");
    renderLinkSvg();
  });
  document.getElementById("btnBranch").addEventListener("click", () => {
    linkMode = "branch";
    document.getElementById("btnBranch").classList.add("active");
    document.getElementById("btnDirect").classList.remove("active");
    renderLinkSvg();
  });

  const btnTwoWay = document.getElementById("btnTwoWay");
  const btnCircular = document.getElementById("btnCircular");
  if (btnTwoWay && btnCircular) {
    btnTwoWay.addEventListener("click", () => {
      createMode = "twoway";
      btnTwoWay.classList.add("active");
      btnCircular.classList.remove("active");
      renderCreateGuide();
    });
    btnCircular.addEventListener("click", () => {
      createMode = "circular";
      btnCircular.classList.add("active");
      btnTwoWay.classList.remove("active");
      renderCreateGuide();
    });
  }

  document.querySelectorAll(".boss-btn").forEach(b => b.addEventListener("click", () => {
    document.querySelectorAll(".boss-btn").forEach(x => x.classList.remove("active"));
    b.classList.add("active");
    const t = document.getElementById("bossText"), bar = document.getElementById("bossBar");
    if (b.dataset.state === "cruise") {
      t.textContent = "104 ➔ Terminal | 52 km/h | Next: 鹿穗河灘 (520m · ~36s)";
      bar.className = "boss-fill blue"; bar.style.width = "60%";
    } else if (b.dataset.state === "board") {
      t.textContent = "104 ➔ Terminal | 涌邨涌美樓 (6s) | Next: 鹿穗河灘 (1.25km · ~1m28s)";
      bar.className = "boss-fill green"; bar.style.width = "100%";
    } else if (b.dataset.state === "traffic") {
      t.textContent = "104 ➔ Terminal | Traffic | 28 km/h | Next: 鹿穗河灘 (440m · ~31s)";
      bar.className = "boss-fill yellow"; bar.style.width = "50%";
    } else {
      t.textContent = "104 ➔ Terminal | STOPPING | 38 km/h | Next: 鹿穗河灘 (240m · ~18s)";
      bar.className = "boss-fill red"; bar.style.width = "82%";
    }
  }));

  renderAll();
})();
