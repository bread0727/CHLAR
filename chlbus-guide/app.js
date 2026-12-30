(() => {
  let lang = "zh";
  let activeTab = "home";
  let selectedSlot = 5;
  let linkMode = "direct";
  let createMode = "twoway";
  let selectedCurve = "SMOOTH2";
  let cmdCat = "all";

  const TASKS = [
    { icon: "🆕", tab: "create", title: { zh: "從零開一條新巴士線", en: "Create a new bus line" }, desc: { zh: "10 步由起線、放點、整牌到試車", en: "Full 10-step route creation guide" } },
    { icon: "🧑‍🤝‍🧑", tab: "passenger", title: { zh: "我想搭巴士", en: "I want to ride" }, desc: { zh: "告示牌出車、上落車、落車鐘", en: "Spawn at sign, board, ring bell" } },
    { icon: "🔁", tab: "switch", title: { zh: "去程 / 回程 / 循環線", en: "Outbound / Inbound / Circular" }, desc: { zh: "一鍵設定方向 & 共用總站", en: "Variants GUI & shared terminus" } },
    { icon: "🔀", tab: "switch", title: { zh: "設定 Switch 分叉方向", en: "Route lines at a Switch" }, desc: { zh: "叫每條巴士線喺路口行正確方向", en: "Pick compass branch per route" } },
    { icon: "🎨", tab: "tools", title: { zh: "切換 Line Brush 路線方向", en: "Change Line Brush direction" }, desc: { zh: "Shift+右鍵開面板 / 按 F 輪換", en: "Shift+RClick picker / Press F" } },
    { icon: "🚏", tab: "switch", title: { zh: "綁定巴士站落路線", en: "Bind lines to stops" }, desc: { zh: "3 種零指令最快綁站方法", en: "3 fast zero-command ways" } },
    { icon: "🛠️", tab: "tools", title: { zh: "睇 9 件編輯工具用法", en: "Learn the 9 Studio tools" }, desc: { zh: "逐格互動點擊睇功能", en: "Interactive slot-by-slot guide" } },
    { icon: "⌨️", tab: "advanced", title: { zh: "搵指令 / 調速度曲線", en: "Commands & speed curves" }, desc: { zh: "搜尋複製指令 & Redstone 曲線", en: "Search commands & curve lab" } }
  ];

  const FIVE_STEPS = [
    { zh: "輸入 /chlbus edit 進入 9 件套編輯模式", en: "Run /chlbus edit to equip the 9 Studio tools", cmd: "/chlbus edit" },
    { zh: "建立新路線（內部ID isb106、顯示編號 106、顏色 LIGHT_BLUE）— 再去「🆕 開線教學」睇晒每個參數！", en: "Create a route (internalId isb106, displayNumber 106, color LIGHT_BLUE) — see 'Create Line' tab for full explanations!", cmd: "/chlbus route create isb106 106 LIGHT_BLUE" },
    { zh: "用 [格 1] 烈焰棒沿馬路右鍵放節點（要直線唔要 Switch 請保持 [格 2] 竹子 DIRECT 模式）", en: "Place road nodes with Slot 1 Rod (keep Slot 2 Bamboo = DIRECT for no switch)", cmd: "" },
    { zh: "用 [格 4] 紫水晶開站並自動生成 12 款木頭告示牌；再用 [格 6] Line Brush 逐方向綁站", en: "Mark stops & generate wooden signs with Slot 4 Crystal, then bind per direction with Slot 6 Line Brush", cmd: "" },
    { zh: "用 [格 7] 設公路速度（未 set 市區預設 50 km/h）同試車，滿意就退出編輯！", en: "Set highway speeds with Slot 7 (unset urban roads default to 50 km/h), test-spawn, and exit!", cmd: "/chlbus edit off" }
  ];

  const TOOLS = [
    {
      slot: 0, icon: "🪄", mat: "BLAZE_ROD",
      name: { zh: "Node Builder Rod · 放節點", en: "Node Builder Rod" },
      rows: [
        { k: "右鍵方塊 / RClick Block", zh: "新增節點並自動連接（支援半磚/樓梯）", en: "Place node on block top & auto-link" },
        { k: "右鍵節點 / RClick Node", zh: "選取該節點", en: "Select node" },
        { k: "Shift+右鍵空氣", zh: "取消選取（開新一段獨立路線）", en: "Deselect (start fresh chain)" },
        { k: "Shift+左鍵節點", zh: "刪除節點", en: "Delete node" }
      ]
    },
    {
      slot: 1, icon: "🔗", mat: "BAMBOO / STICK",
      name: { zh: "Linker Stick · 連線 & Switch", en: "Linker & Switch Stick" },
      rows: [
        { k: "Shift+右鍵 / F", zh: "切換 DIRECT（直線無 Switch）↔ BRANCH（分叉 Switch）", en: "Toggle DIRECT (No Switch) ↔ BRANCH (Switch)" },
        { k: "右鍵 A → 右鍵 B", zh: "DIRECT：單線連 A➔B 並自動選 B；BRANCH：加分叉", en: "DIRECT links A➔B & selects B; BRANCH adds fork" },
        { k: "左鍵節點 / LClick", zh: "打開 Switch 分叉方向介面（睇東南西北同下一站！）", en: "Open Switch Router GUI (with compass & next stop)" },
        { k: "Shift+左鍵節點", zh: "清空該節點所有出口連接", en: "Clear all outgoing links" }
      ]
    },
    {
      slot: 2, icon: "📍", mat: "ENDER_PEARL",
      name: { zh: "Node Mover · 移動 & 插入節點", en: "Node Mover & Inserter" },
      rows: [
        { k: "右鍵方塊", zh: "移動選取節點到該方塊頂面（保留所有設定）", en: "Move selected node here (keeps links & signs)" },
        { k: "Shift+右鍵方塊", zh: "喺選取節點後面插入新節點", en: "Insert new node after selected node" },
        { k: "左鍵節點", zh: "瞬移去該節點", en: "Teleport to node" }
      ]
    },
    {
      slot: 3, icon: "🚏", mat: "AMETHYST_SHARD", badge: "NEW",
      name: { zh: "Stop & Sign Tool · 水晶放牌 & 巴士站", en: "Stop & Sign Tool (Crystal Generator)" },
      rows: [
        { k: "右鍵方塊表面", zh: "（已選 Stop / 已撳 Place Sign）彈出 12 款木頭選擇器，自動生成牆牌/企牌/吊牌並綁定！", en: "Pick from 12 wood textures & auto-generate Wall/Standing/Hanging sign!" },
        { k: "右鍵節點", zh: "開關巴士站 ON / OFF", en: "Toggle Bus Stop ON / OFF" },
        { k: "右鍵木告示牌", zh: "綁定現有告示牌去已選取嘅巴士站節點", en: "Bind existing sign to selected stop node" },
        { k: "左鍵已綁定告示牌", zh: "直接開該站 Node & Switch Inspector", en: "Open Node & Switch Inspector for bound sign" },
        { k: "左鍵節點", zh: "開 Node & Switch Inspector（內含 🪧 Place Bus Stop Sign 按鈕）", en: "Open Node & Switch Inspector (with Place Sign button)" }
      ]
    },
    {
      slot: 4, icon: "🧭", mat: "COMPASS",
      name: { zh: "Master Studio · 總控指南針", en: "Master Studio Compass" },
      rows: [
        { k: "左鍵 / 右鍵", zh: "打開總控介面（新建路線 / 全站總覽 / 巴士監控）", en: "Open Master Studio GUI" },
        { k: "Shift+右鍵", zh: "執行全服路線健康檢查", en: "Run Route Health Validator" }
      ]
    },
    {
      slot: 5, icon: "🎨", mat: "LIME_DYE",
      name: { zh: "Line Brush · 路線與方向綁定", en: "Line Brush (Per-Direction Binder)" },
      rows: [
        { k: "Shift + F", zh: "一鍵切換 Outbound 去程 ↔ Inbound 回程（未有自動建立！）", en: "Instant Outbound ↔ Inbound toggle (auto-creates!)" },
        { k: "Shift+右鍵", zh: "打開選擇面板（頂部可直接新增去程 / 回程 / 循環！）", en: "Open Picker GUI (with 1-click Add Direction buttons)" },
        { k: "按 F 鍵 / Press F", zh: "快速跳去下一個路線 / 方向", en: "Quick-cycle next route / direction" },
        { k: "右鍵節點 / 告示牌", zh: "即時綁定 / 解綁該路線（自動刷新站牌 + Undo）", en: "Bind / Unbind route (auto-refreshes sign)" },
        { k: "左鍵節點 / 告示牌", zh: "設為目前方向起點 START", en: "Set as START for active direction" },
        { k: "Shift+左鍵節點 / 牌", zh: "設為目前方向終點 TERMINAL", en: "Set as TERMINAL for active direction" },
        { k: "左鍵空氣", zh: "打開該路線嘅「勾選站點清單 GUI」", en: "Open Bound Stops Checklist GUI" }
      ]
    },
    {
      slot: 6, icon: "⚡", mat: "POWERED_RAIL", badge: "v2.5",
      name: { zh: "Speed & Test Tool · 速度畫筆與試車", en: "Speed Brush & Test Tool" },
      rows: [
        { k: "右鍵空氣", zh: "開啟 Speed Brush 速度畫筆選擇器（Presets / 自訂數字 / Slot 31 切換兩點或單點模式）", en: "Open Speed Brush Picker (presets, custom km/h, Slot 31 range/single toggle)" },
        { k: "右鍵節點（兩點模式）", zh: "第 1 次設起點，第 2 次右鍵終點後將中間整條連線路徑全部改為該限速（支援 Undo）", en: "1st click sets start anchor; 2nd click paints every linked node in between (undoable)" },
        { k: "Shift+右鍵節點", zh: "開啟該節點的 Speed Editor 介面", en: "Open Speed Editor GUI for this node" },
        { k: "左鍵節點", zh: "在該節點生成目前 Brush 方向的測試巴士", en: "Spawn test bus for active Brush direction here" },
        { k: "Shift+右鍵空氣", zh: "開啟路線與方向選擇器", en: "Open Route & Direction Picker GUI" },
        { k: "Shift+左鍵空氣", zh: "若已設速度起點則取消起點；否則清除所有運行中巴士", en: "Cancel pending speed anchor, or despawn all active buses" }
      ]
    },
    {
      slot: 7, icon: "⏪", mat: "CLOCK",
      name: { zh: "Undo · 一鍵復原", en: "Undo Last Edit" },
      rows: [
        { k: "左鍵 / 右鍵", zh: "復原上一步（最多 25 步：含加點、移動、綁線、限速）", en: "Undo last edit (up to 25 steps)" }
      ]
    },
    {
      slot: 8, icon: "🚪", mat: "BARRIER",
      name: { zh: "Exit · 退出編輯", en: "Exit Edit Mode" },
      rows: [
        { k: "左鍵 / 右鍵", zh: "退出並還原原本快捷欄", en: "Exit & restore hotbar" }
      ]
    }
  ];

  const DRIVER_BTNS = [
    { zh: "格 1 綠染料：加速 (+5 km/h)", en: "Slot 1 Lime: Accelerate (+5 km/h)" },
    { zh: "格 2 黃染料：減速 (-5 km/h)", en: "Slot 2 Yellow: Decelerate (-5 km/h)" },
    { zh: "格 3 紅染料：緊急煞車 (0 km/h)", en: "Slot 3 Red: Emergency Brake (0 km/h)" },
    { zh: "格 4 淺藍染料：開門", en: "Slot 4 Light Blue: Open Doors" },
    { zh: "格 5 橙染料：關門", en: "Slot 5 Orange: Close Doors" },
    { zh: "格 6 鐘：響鞍 / 鐘聲", en: "Slot 6 Bell: Bus Bell / Horn" },
    { zh: "格 9 紅石塊：收車", en: "Slot 9 Redstone: Despawn Bus" }
  ];

  const COMMANDS = [
    { cat: "player", perm: "use", cmd: "/chlbus bell", ex: "/chlbus bell", zh: "乘車時按落車鐘，頂部 BossBar 會變紅色並播放叮叮聲提示全車下一站落車。", en: "Ring the stop request bell while riding (BossBar turns red with bell chime).", args: [] },
    { cat: "player", perm: "use", cmd: "/transit info [internalId] [variantId] [direction]", ex: "/transit info isb106 inbound inbound", zh: "查詢路線公司、編號、方向、目的地同沿途所有巴士站清單。", en: "View route company, number, direction, destination & stop list.", args: [
      { p: "[internalId]", zh: "路線內部 ID（如 isb106）", en: "Route internal ID" },
      { p: "[variantId]", zh: "變體 ID（如 main / inbound）", en: "Variant ID" },
      { p: "[direction]", zh: "方向（outbound / inbound / circular）", en: "Direction filter" }
    ]},
    { cat: "edit", perm: "admin", cmd: "/chlbus edit [nodeId|off]", ex: "/chlbus edit", zh: "進入或退出 9 件套 Studio 編輯模式（自動備份同還原快捷欄，防中鍵食工具）。", en: "Enter/exit 9-tool Edit Mode (auto hotbar backup & Creative pick-block lock).", args: [
      { p: "[nodeId]", zh: "選填：進入同時選取該節點編號", en: "Optional node ID to pre-select" },
      { p: "off", zh: "退出編輯模式並還原原本快捷欄", en: "Exit Edit Mode and restore hotbar" }
    ]},
    { cat: "edit", perm: "admin", cmd: "/chlbus studio", ex: "/chlbus studio", zh: "打開一體化 CHLBus Studio 總控台（頂部分頁：路線總覽 / 全部站點 / 運行中巴士）。", en: "Open unified CHLBus Studio (tabs: Routes / All Stops / Live Buses).", args: [] },
    { cat: "edit", perm: "admin", cmd: "/chlbus list", ex: "/chlbus list", zh: "列出全服目前運行中嘅巴士。", en: "List all active buses currently running.", args: [] },
    { cat: "edit", perm: "admin", cmd: "/chlbus despawnall", ex: "/chlbus despawnall", zh: "一鍵清除全服所有運行中嘅巴士。", en: "Despawn every active bus immediately.", args: [] },
    { cat: "edit", perm: "admin", cmd: "/chlbus reload", ex: "/chlbus reload", zh: "重新載入 config.yml、network.yml、companies.yml、routes/*.yml 同告示牌。", en: "Reload config & all YAML data files.", args: [] },
    { cat: "edit", perm: "admin", cmd: "/chlbus validate [internalId]", ex: "/chlbus validate isb106", zh: "檢查路線軌跡有冇斷鏈、能唔能夠順利到達終點（支援循環線）。", en: "Validate route path health for broken links & terminal reachability (supports circular).", args: [
      { p: "[internalId]", zh: "選填：只檢查指定路線（唔打就檢查晒全服路線）", en: "Optional route ID (omit to check all routes)" }
    ]},
    { cat: "company", perm: "admin", cmd: "/chlbus company create <companyId> <displayName> [color]", ex: "/chlbus company create isb ISB #6EAAFF", zh: "註冊一間新巴士公司，之後用 setcompany 綁路線就會顯示公司名！", en: "Register a new bus company for stop signs & nametags.", args: [
      { p: "<companyId>", zh: "內部短 ID（小寫英文/數字，無空格，如 isb、ckb）", en: "Lowercase internal ID without spaces" },
      { p: "<displayName>", zh: "顯示名稱（如 ISB、ChukyoBus）", en: "Displayed company name" },
      { p: "[color]", zh: "顏色名或 #RRGGBB Hex（預設 WHITE）", en: "Color name or #RRGGBB hex" }
    ]},
    { cat: "company", perm: "admin", cmd: "/chlbus company delete <companyId>", ex: "/chlbus company delete oldco", zh: "刪除巴士公司（v2.4.0 會自動清返綁住佢嘅路線 company-id）。", en: "Delete a company (clears residual company-id on routes).", args: [
      { p: "<companyId>", zh: "要刪除嘅公司 ID", en: "Company ID to delete" }
    ]},
    { cat: "company", perm: "admin", cmd: "/chlbus company list", ex: "/chlbus company list", zh: "列出目前已經註冊嘅所有巴士公司。", en: "List all registered bus companies.", args: [] },
    { cat: "route", perm: "admin", cmd: "/chlbus route create <internalId> <displayNumber> [color]", ex: "/chlbus route create isb106 106 LIGHT_BLUE", zh: "建立一條新巴士路線（留意第一個係內部唯一 ID，第二個先係站牌顯示編號！）。", en: "Create a new route (unique internalId + public displayNumber).", args: [
      { p: "<internalId>", zh: "檔案/指令專用唯一 ID（如 isb106，儲存做 routes/isb106.yml）", en: "Unique internal ID (e.g. isb106)" },
      { p: "<displayNumber>", zh: "站牌同巴士名牌顯示編號（如 106、213X、1A）", en: "Displayed route number (e.g. 106, 213X)" },
      { p: "[color]", zh: "編號顏色（預設 YELLOW；支援 LIGHT_BLUE / GOLD / #Hex）", en: "Route number color (supports aliases & #Hex)" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus route edit <internalId>", ex: "/chlbus route edit isb106", zh: "打開一體化「路線工作台」GUI（同頁調車速、編號、公司、顏色同所有方向變體）。", en: "Open unified Route Workstation GUI (settings + variants on one screen).", args: [
      { p: "<internalId>", zh: "路線內部 ID（如 isb106）", en: "Route internal ID" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus route setnumber <internalId> <newDisplayNumber>", ex: "/chlbus route setnumber isb106 106X", zh: "修改路線嘅「顯示編號」並自動刷新所有告示牌同全息牌。", en: "Change public display number & refresh all signs/holograms.", args: [
      { p: "<internalId>", zh: "路線內部 ID（如 isb106）", en: "Route internal ID" },
      { p: "<newDisplayNumber>", zh: "新嘅顯示編號（如 106X）", en: "New public display number" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus route rename <oldId> <newId>", ex: "/chlbus route rename isb106 ckb106", zh: "安全重命名路線「內部 ID」，自動改檔名並搬遷 network.yml 全部站點同 Switch 規則！", en: "Safely rename internal ID (migrates yml, bound stops & switch rules).", args: [
      { p: "<oldId>", zh: "原有內部 ID（如 isb106）", en: "Current internal ID" },
      { p: "<newId>", zh: "新內部 ID（只用 a-z, 0-9, _ 或 -，唔可以重複）", en: "New unique internal ID" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus route setcompany <internalId> <companyId|none>", ex: "/chlbus route setcompany isb106 isb", zh: "綁定路線落指定巴士公司（站牌就會由「106」變成「ISB 106」！）。", en: "Bind or clear company on a route (refreshes signs immediately).", args: [
      { p: "<internalId>", zh: "路線內部 ID（如 isb106）", en: "Route internal ID" },
      { p: "<companyId|none>", zh: "已註冊公司 ID（如 isb），或填 none 取消綁定", en: "Company ID or 'none' to clear" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus route setcolor <internalId> <color|#Hex>", ex: "/chlbus route setcolor isb106 #6EAAFF", zh: "更改巴士名牌顯示嘅路線編號顏色。", en: "Set route number color (named alias or #RRGGBB hex).", args: [
      { p: "<internalId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "<color|#Hex>", zh: "顏色名（YELLOW/GOLD/AQUA/LIGHT_BLUE/ORANGE/PINK）或 #RRGGBB", en: "Named color or #RRGGBB hex" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus route setroadspeed <internalId> <follow|override> [kmh]", ex: "/chlbus route setroadspeed isb106 override 80", zh: "設定該路線跟隨共用路段限速（預設）或啟用獨立限速覆寫。", en: "Set route to follow shared road speed limits (default) or override independently.", args: [
      { p: "<internalId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "follow|override", zh: "follow = 跟隨路段限速（預設）；override = 獨立覆寫不跟隨路段限速", en: "follow = shared road speed; override = ignore road limits" },
      { p: "[kmh]", zh: "選填：override 模式下設定自動駕駛目標速度 (10-200)", en: "Optional override speed in km/h (10-200)" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus route setcurve <internalId> <curve>", ex: "/chlbus route setcurve isb106 smooth2", zh: "設定該路線的加減速曲線。", en: "Set acceleration curve profile.", args: [
      { p: "<internalId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "<curve>", zh: "default / smooth2 / smooth / halfsine / easein / easeout / expdecay / linear", en: "Curve profile name" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus route setexpress <internalId> <true|false>", ex: "/chlbus route setexpress isb106 true", zh: "開關特快模式（開啟後只會停有綁定自己方向嘅站）。", en: "Toggle Express Mode (stops only at bound stops).", args: [
      { p: "<internalId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "<true|false>", zh: "true 開啟 / false 關閉", en: "true or false" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus route setinterval <internalId> <seconds|0>", ex: "/chlbus route setinterval isb106 120", zh: "設定定時自動發車間隔（去程/回程獨立計時，附近有玩家先會發車）。", en: "Set auto-dispatch interval per variant (0 = OFF).", args: [
      { p: "<internalId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "<seconds|0>", zh: "每隔幾多秒發車（如 120 = 每 2 分鐘；0 = 關閉）", en: "Seconds between dispatches (0 = OFF)" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus route autobind <internalId> [variantId]", ex: "/chlbus route autobind isb106 inbound", zh: "由該方向起點沿路行去終點，自動將經過嘅每個站綁定俾呢一個方向！", en: "Trace variant path and bind only that direction to stops along the way.", args: [
      { p: "<internalId>", zh: "路線內部 ID（如 isb106）", en: "Route internal ID" },
      { p: "[variantId]", zh: "選填方向/變體 ID（如 main / inbound；唔打用預設變體）", en: "Optional variant ID (defaults to route default)" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus route delete <internalId>", ex: "/chlbus route delete oldtest", zh: "永久刪除路線並徹底清走所有站點綁定同 Switch 規則。", en: "Permanently delete a route and clean all bindings & switch rules.", args: [
      { p: "<internalId>", zh: "要刪除嘅路線內部 ID", en: "Route internal ID to delete" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus variant create <routeId> <variantId> [displayName] [direction]", ex: "/chlbus variant create isb106 inbound Inbound inbound", zh: "幫路線新增一個方向／變體（例如去程 main、回程 inbound、循環 circular、特別班次）。", en: "Create a direction/variant on a route.", args: [
      { p: "<routeId>", zh: "路線內部 ID（如 isb106）", en: "Route internal ID" },
      { p: "<variantId>", zh: "變體短 ID（小寫英文/數字，如 inbound、circular、special）", en: "Unique variant ID" },
      { p: "[displayName]", zh: "顯示名稱（如 Inbound、Express，可同 variantId 一樣）", en: "Display name" },
      { p: "[direction]", zh: "outbound（去程）/ inbound（回程）/ circular（循環）", en: "outbound / inbound / circular" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus variant setdest <routeId> <variantId> <目的地...>", ex: "/chlbus variant setdest isb106 inbound Allied Twilight", zh: "設定該方向嘅終點目的地文字（支援空格同中英文）。", en: "Set destination text for a variant.", args: [
      { p: "<routeId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "<variantId>", zh: "變體 ID（如 main / inbound）", en: "Variant ID" },
      { p: "<目的地...>", zh: "顯示喺站牌同 BossBar 嘅目的地文字", en: "Destination text (spaces allowed)" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus variant setdir <routeId> <variantId> <outbound|inbound|circular>", ex: "/chlbus variant setdir isb106 main outbound", zh: "修改現有變體嘅方向類型（影響站牌標籤 [去程/回程/循環] 同循環邏輯）。", en: "Change direction type of an existing variant.", args: [
      { p: "<routeId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "<variantId>", zh: "變體 ID", en: "Variant ID" },
      { p: "<dir>", zh: "outbound / inbound / circular", en: "outbound / inbound / circular" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus variant setdefault <routeId> <variantId>", ex: "/chlbus variant setdefault isb106 main", zh: "設為該路線嘅預設變體。", en: "Set a route's default variant.", args: [
      { p: "<routeId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "<variantId>", zh: "變體 ID", en: "Variant ID" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus variant setstart <routeId> <variantId> <nodeId>", ex: "/chlbus variant setstart isb106 inbound 360", zh: "設定呢個方向嘅起點節點 START。", en: "Set START node ID for a variant.", args: [
      { p: "<routeId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "<variantId>", zh: "變體 ID", en: "Variant ID" },
      { p: "<nodeId>", zh: "起點節點編號（如 360）", en: "Start node ID" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus variant setterminal <routeId> <variantId> <nodeId>", ex: "/chlbus variant setterminal isb106 inbound 436", zh: "設定呢個方向嘅終點節點 TERMINAL（循環線可與 START 相同；填 -1 代表無限循環）。", en: "Set TERMINAL node ID (same as START for 1-lap circular; -1 for endless loop).", args: [
      { p: "<routeId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "<variantId>", zh: "變體 ID", en: "Variant ID" },
      { p: "<nodeId>", zh: "終點節點編號（或 -1）", en: "Terminal node ID (or -1)" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus variant delete <routeId> <variantId>", ex: "/chlbus variant delete isb106 special", zh: "刪除指定變體（每條線最少保留 1 個變體）。", en: "Delete a variant (keeps at least 1).", args: [
      { p: "<routeId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "<variantId>", zh: "要刪除嘅變體 ID", en: "Variant ID to delete" }
    ]},
    { cat: "route", perm: "admin", cmd: "/chlbus spawn <routeId> [variant|here] [single|double] [auto|driver] [B|C] [here|nodeId]", ex: "/chlbus spawn isb106 inbound double auto B here", zh: "手動發出一架指定路線、方向、單雙層同駕駛模式嘅巴士。", en: "Spawn a bus with full control over direction, deck type & mode.", args: [
      { p: "<routeId>", zh: "路線內部 ID（如 isb106）", en: "Route internal ID" },
      { p: "[variant|here]", zh: "變體名（如 inbound），或 here 於身旁發車", en: "Variant ID or 'here'" },
      { p: "[single|double]", zh: "single（單層 10 座）/ double（雙層 20 座）", en: "single or double decker" },
      { p: "[auto|driver]", zh: "auto（自動駕駛）/ driver（手動司機）", en: "auto or driver mode" },
      { p: "[B|C]", zh: "名牌格式 B（公司+編號+目的地）或 C（+變體）", en: "Nametag format B or C" },
      { p: "[here|nodeId]", zh: "出車位置：here 或指定節點 ID", en: "'here' or node ID" }
    ]},
    { cat: "switch", perm: "admin", cmd: "/chlbus node speed [nodeId]", ex: "/chlbus node speed 200", zh: "打開全新「⚡ 速度設定 / 速度畫筆 GUI」（Presets + 打數字 + 刷整段）。", en: "Open Speed Editor / Speed Brush GUI.", args: [
      { p: "[nodeId]", zh: "選填節點編號（唔打就用準心望住嗰粒）", en: "Optional node ID (defaults to aimed node)" }
    ]},
    { cat: "switch", perm: "admin", cmd: "/chlbus node setspeed <nodeId> <kmh|clear>", ex: "/chlbus node setspeed 200 100", zh: "設定單個節點限速；填 clear 還原市區 Default 50 km/h。", en: "Set speed limit on one node (clear = Default 50 km/h).", args: [
      { p: "<nodeId>", zh: "目標節點編號", en: "Target node ID" },
      { p: "<kmh|clear>", zh: "速度 10–200（km/h）或 clear 還原 50", en: "10–200 km/h or 'clear'" }
    ]},
    { cat: "switch", perm: "admin", cmd: "/chlbus node setspeedrange <fromNodeId> <toNodeId> <kmh|clear>", ex: "/chlbus node setspeedrange 200 245 100", zh: "沿連線一鍵批量設定成段公路速度（支援 25 步 Undo！）。", en: "Batch-paint speed limit across a path range (supports Undo!).", args: [
      { p: "<fromNodeId>", zh: "起點節點 ID", en: "Start node ID" },
      { p: "<toNodeId>", zh: "終點節點 ID", en: "End node ID" },
      { p: "<kmh|clear>", zh: "速度 10–200（km/h）或 clear 還原 50", en: "10–200 km/h or 'clear'" }
    ]},
    { cat: "switch", perm: "admin", cmd: "/chlbus node switch [nodeId]", ex: "/chlbus node switch 215", zh: "打開 Links & Switch 分叉方向介面（自動顯示方位羅盤、距離同下一站名）。", en: "Open Switch Router GUI with compass direction & next stop.", args: [
      { p: "[nodeId]", zh: "路口節點編號（唔打用準心望住嗰粒）", en: "Fork node ID" }
    ]},
    { cat: "switch", perm: "admin", cmd: "/chlbus node setnext <fromId> <toId>", ex: "/chlbus node setnext 100 101", zh: "強制單線連接 #from ➔ #to（清除多餘分叉，無 Switch）。", en: "Set direct single link (removes any switch).", args: [
      { p: "<fromId>", zh: "出發節點 ID", en: "From node ID" },
      { p: "<toId>", zh: "下一點節點 ID", en: "Next node ID" }
    ]},
    { cat: "switch", perm: "admin", cmd: "/chlbus node clearbranch <nodeId> [keepNextId]", ex: "/chlbus node clearbranch 215 220", zh: "移除誤整嘅 Switch，只保留指定出口變返直線。", en: "Remove Switch on a node, keeping one exit.", args: [
      { p: "<nodeId>", zh: "有 Switch 嘅節點 ID", en: "Junction node ID" },
      { p: "[keepNextId]", zh: "選填要保留嘅出口節點 ID（預設保留 defaultNext）", en: "Optional branch to keep" }
    ]},
    { cat: "switch", perm: "admin", cmd: "/chlbus node inspect [nodeId]", ex: "/chlbus node inspect 360", zh: "打開一體化 Node & Switch Inspector（可設站名、水晶放牌、限速同逐方向綁線）。", en: "Open unified Node & Switch Inspector GUI.", args: [
      { p: "[nodeId]", zh: "目標節點 ID", en: "Target node ID" }
    ]},
    { cat: "stop", perm: "admin", cmd: "/chlbus stop addname <nodeId> <lang> <name...>", ex: "/chlbus stop addname 360 zh 傲洺谷站", zh: "幫巴士站新增指定語言站名（可同時加 zh 同 en）。", en: "Add localized stop name (supports multiple languages).", args: [
      { p: "<nodeId>", zh: "巴士站節點 ID", en: "Stop node ID" },
      { p: "<lang>", zh: "語言代碼（zh / en / jp）", en: "Language code" },
      { p: "<name...>", zh: "站名文字（支援空格）", en: "Stop name text" }
    ]},
    { cat: "stop", perm: "admin", cmd: "/chlbus stop bindroute <nodeId> <routeId> [variantId]", ex: "/chlbus stop bindroute 360 isb106 inbound", zh: "逐方向精準綁定落呢個站（唔會自動亂塞去程+回程！）。", en: "Bind a specific route:variant direction to a stop.", args: [
      { p: "<nodeId>", zh: "巴士站節點 ID", en: "Stop node ID" },
      { p: "<routeId>", zh: "路線內部 ID（如 isb106）", en: "Route internal ID" },
      { p: "[variantId]", zh: "選填變體 ID（唔打用路線預設變體）", en: "Optional variant ID" }
    ]},
    { cat: "stop", perm: "admin", cmd: "/chlbus stop unbindroute <nodeId> <routeId> [variantId]", ex: "/chlbus stop unbindroute 360 isb106 main", zh: "解除指定方向（唔填 variantId 就解除成條線）。", en: "Unbind a specific variant (or whole route if omitted).", args: [
      { p: "<nodeId>", zh: "巴士站節點 ID", en: "Stop node ID" },
      { p: "<routeId>", zh: "路線內部 ID", en: "Route internal ID" },
      { p: "[variantId]", zh: "選填：只解除呢一個方向", en: "Optional variant ID" }
    ]},
    { cat: "stop", perm: "admin", cmd: "/chlbus stop hologram <nodeId> <on|off>", ex: "/chlbus stop hologram 360 on", zh: "開關巴士站頭頂浮動即時 ETA 全息牌。", en: "Toggle floating live ETA hologram above a stop.", args: [
      { p: "<nodeId>", zh: "巴士站節點 ID", en: "Stop node ID" },
      { p: "<on|off>", zh: "on 開啟 / off 關閉", en: "on or off" }
    ]}
  ];

  const CURVES = {
    SMOOTH2: { fn: p => p * p * p * (10 - 15 * p + 6 * p * p), zh: "預設推薦：五次零急動 S 曲線，起步停站最舒服。", en: "Default: Quintic zero-jerk S-curve." },
    SMOOTH: { fn: p => 3 * p * p - 2 * p * p * p, zh: "三次 S 曲線，反應稍快。", en: "Cubic S-curve, slightly crisper." },
    HALFSINE: { fn: p => Math.sin(Math.PI * p * 0.5), zh: "半正弦曲線，初段較輕快。", en: "Half-sine ease-out." },
    EASEIN: { fn: p => p * p, zh: "二次漸快，重車慢慢加速。", en: "Quadratic ease-in." },
    EASEOUT: { fn: p => 1 - (1 - p) * (1 - p), zh: "二次漸慢，起步即快。", en: "Quadratic ease-out." },
    EXPDECAY: { fn: p => (1 - Math.exp(-5 * p)) / (1 - Math.exp(-5)), zh: "指數趨近，適合長途高速線。", en: "Exponential decay for highways." },
    LINEAR: { fn: p => p, zh: "傳統等加速度直線。", en: "Standard linear ramp." }
  };

  const FAQS = [
    { q: { zh: "點解開線指令有兩個編號（例如 isb106 同 106）？", en: "Why does route create take two IDs (e.g. isb106 and 106)?" }, a: { zh: "第一個係內部唯一 ID（用來存檔 routes/isb106.yml 同指令操作，唔同公司開同號線都唔會撞！），第二個先係站牌同巴士名牌真正顯示俾乘客睇嘅號碼（106）。日後可喺 Route Workstation Slot 10 分別修改。", en: "1st = unique internal ID (saved as routes/isb106.yml so different companies can share numbers). 2nd = public display number shown on signs & nametags. Both can be changed anytime at Route Workstation Slot 10!" } },
    { q: { zh: "點解站牌只顯示 106，冇顯示公司名？", en: "Why does my stop sign show only '106' without the company name?" }, a: { zh: "因為嗰條線嘅 company-id 未綁定！打 /chlbus route setcompany isb106 isb（或喺 Route Workstation Slot 11 🏢 Company 撳一下）就會即刻變做「ISB 106」。", en: "The route isn't bound to a company yet! Run /chlbus route setcompany isb106 isb (or click Slot 11 Company in Route Workstation) and signs refresh immediately." } },
    { q: { zh: "市區 Default 50 km/h 同公路限速點搭配最順？", en: "How should I set urban 50 km/h vs highway speeds?" }, a: { zh: "市區路段完全唔使 set（自動 Default 50 km/h）；只係喺公路段用 /chlbus node setspeedrange <起> <終> 100 或 [格 7] Speed Brush 刷 80/100/120，急彎刷 30。出返未 set 嘅市區時系統會自動前瞻式減返 50！", en: "Leave urban roads unset (auto 50 km/h)! Use Slot 7 Speed Brush or /chlbus node setspeedrange <from> <to> 100 on highways (and 30 on sharp corners). Buses pre-brake back to 50 automatically." } },
    { q: { zh: "點解 Shift + 右鍵以前會連跳兩次？", en: "Why did Shift + Right-Click toggle twice?" }, a: { zh: "Minecraft 有時會喺一幀內同時觸發兩次交互事件。v2.1.4 已加入 180ms + 250ms 防連觸冷卻，現在一定只切換一次！", en: "Minecraft can fire duplicate interact events in one click. v2.1.4 adds a 180ms/250ms debounce so it always switches cleanly once!" } },
    { q: { zh: "創造模式中鍵會食咗 Edit Mode 工具？", en: "Does Creative middle-click overwrite Edit Mode tools?" }, a: { zh: "v2.3.0 已徹底修復！攔截咗 Creative Pick Block 同 hotbar 點擊，並每 5 tick 自動檢查修復快捷欄 9 件套。", en: "Fixed in v2.3.0! Creative pick-block and hotbar overwrites are blocked and all 9 Studio slots auto-heal immediately." } },
    { q: { zh: "點樣用水晶自動整出木告示牌站牌？", en: "How do I generate a bus stop sign with the Amethyst Shard?" }, a: { zh: "喺 Node Inspector 撳頂部「🪧 Place Bus Stop Sign」，然後用 [格 4] 水晶右鍵任何牆面/地面/天花板，揀 12 款木頭紋理（含 Pale Oak、櫻花、竹子等）即刻自動生成並綁定！", en: "Click '🪧 Place Bus Stop Sign' in Node Inspector, then Right-Click any wall/floor/ceiling with Slot 4 Crystal to choose from 12 wood textures and auto-bind!" } },
    { q: { zh: "點解回程總站同去程首站係同一個站？點算？", en: "What if inbound terminus and outbound first stop are the same node?" }, a: { zh: "v2.2.0+ 已完美支援！站牌會自動過濾掉「只落客嘅終點方向」，只顯示可發車嘅方向按鈕，而且唔畀喺非循環線終點誤發車。", en: "Fully supported! Signs hide the alighting-only terminating direction and block reverse spawning at non-circular terminals." } },
    { q: { zh: "點樣換 Line Brush 嘅巴士路線同方向？", en: "How do I change the Line Brush route & direction?" }, a: { zh: "最簡單係拿住 [格 6] 青綠染料按 Shift + 右鍵打開選擇面板，直接點 104 [去程] / [回程] / [循環]；或者按 F 鍵輪換 / Shift+F 秒轉去回程！", en: "Shift + Right-Click Slot 6 Line Brush to open the Picker GUI, press F to cycle, or press Shift + F to toggle Outbound ↔ Inbound!" } },
    { q: { zh: "一般乘客會唔會入到編輯頁？", en: "Can normal passengers open edit pages?" }, a: { zh: "絕對唔會！巴士站告示牌對一般玩家 100% 唯讀，只能發車上車。", en: "No! Stop signs are 100% passenger-only for regular players." } },
    { q: { zh: "升級後舊路線資料仲喺唔喺度？", en: "Are my existing routes safe?" }, a: { zh: "100% 保留兼容，唔需要重做任何路線。", en: "100% preserved and backward-compatible." } }
  ];

  const CFG = [
    ["default-road-speed-kmh", "50.0", { zh: "未設限速節點的共用路段預設速度 (km/h)", en: "Default speed for unset shared road nodes (km/h)" }],
    ["default-driver-max-speed-kmh", "65.0", { zh: "司機模式獨立覆寫未指定時的預設上限 (km/h)", en: "Default Driver Mode max speed when overriding (km/h)" }],
    ["traffic-lookahead-blocks", "120.0", { zh: "前車偵測路徑採樣距離 (格)", en: "Traffic look-ahead path distance (blocks)" }],
    ["following-gap-meters", "2.5", { zh: "跟車目標間距 (公尺，硬停車門檻 2.1–2.3m)", en: "Target car-following gap (meters)" }],
    ["accel-curve", '"SMOOTH2"', { zh: "預設加速曲線", en: "Default accel curve" }],
    ["brake-curve", '"SMOOTH2"', { zh: "預設煞車曲線", en: "Default brake curve" }],
    ["acceleration-kmh-per-second", "14.0", { zh: "加速速率 (km/h/s)", en: "Acceleration rate" }],
    ["braking-kmh-per-second", "18.0", { zh: "煞車速率 (km/h/s)", en: "Braking rate" }],
    ["comfort-brake-mps2", "2.2", { zh: "前瞻式舒適煞車 (m/s²)", en: "Look-ahead braking" }],
    ["lookahead-distance-blocks", "250.0", { zh: "預判距離 (格)", en: "Look-ahead distance" }],
    ["default-stop-wait-seconds", "8", { zh: "中途站預設停靠秒數", en: "Default stop wait time (s)" }],
    ["terminal-wait-seconds", "10", { zh: "總站落客停留秒數", en: "Terminal wait time (s)" }],
    ["auto-dispatch-player-radius", "180.0", { zh: "自動發車玩家感應半徑 (格)", en: "Auto-dispatch player radius" }],
    ["max-active-buses-per-route", "3", { zh: "每條路線同時運行巴士上限", en: "Max active buses per route" }],
    ["use-bossbar-hud", "true", { zh: "純頂部 BossBar", en: "Top BossBar-only HUD" }],
    ["empty-despawn-seconds", "15", { zh: "空車自動收車秒數", en: "Empty despawn seconds" }]
  ];

  const toast = document.getElementById("toast");
  let toastT = null;
  function copyText(txt) {
    const done = () => {
      toast.textContent = lang === "zh" ? "已複製！" : "Copied!";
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
      ? (lang === "zh" ? "☀️ 淺色" : "☀️ Light")
      : (lang === "zh" ? "🌙 深色" : "🌙 Dark");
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
        <div><h3>[${lang === "zh" ? "格" : "Slot"} ${t.slot + 1}] ${t.name[lang]}</h3><small>${t.mat}</small></div>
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
        ? "預設竹子模式：點 A → B 會自動選取 B，繼續點 C 永遠係一條直線，唔會誤造 Switch！"
        : "Default Bamboo mode: linking A → B auto-selects B so chaining to C stays a single line (no Switch)!";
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
        ? "木棒分叉模式：用於三岔口 / 迴旋處，再左鍵該節點揀每條巴士線行邊個方向。"
        : "Stick Branch mode: use at junctions, then Left-Click the node to choose each route's direction.";
    }
  }

  function renderCmds() {
    const cats = [
      { id: "all", zh: "全部", en: "All" },
      { id: "player", zh: "乘客", en: "Player" },
      { id: "route", zh: "路線 & 變體", en: "Route/Variant" },
      { id: "company", zh: "公司", en: "Company" },
      { id: "stop", zh: "巴士站", en: "Stops" },
      { id: "switch", zh: "速度 & 分叉", en: "Speed/Switch" },
      { id: "edit", zh: "編輯 & 管理", en: "Edit/Admin" }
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
          <span class="perm-pill ${c.perm}">${c.perm === "use" ? (lang === "zh" ? "所有人" : "All") : "OP"}</span>
        </div>
        <div class="cmd-desc">${c[lang]}</div>
        ${c.args && c.args.length ? `<ul class="arg-list">${c.args.map(a => `
          <li class="arg-item"><span class="arg-name">${a.p.replace(/</g, "&lt;").replace(/>/g, "&gt;")}</span><span>${a[lang]}</span></li>
        `).join("")}</ul>` : ""}
        <div class="cmd-ex-row">
          <span>${lang === "zh" ? "例子（撳複製）：" : "Example (click to copy):"}</span>
          <code class="copy-pill" data-copy="${c.ex || c.cmd}">${c.ex || c.cmd}</code>
        </div>
      </div>
    `).join("") || `<p class="muted">${lang === "zh" ? "搵唔到指令" : "No matches"}</p>`;
    bindCopy();
  }

  function renderCurves() {
    document.getElementById("curveBtns").innerHTML = Object.keys(CURVES).map(k =>
      `<button type="button" class="chip-btn ${k === selectedCurve ? "active" : ""}" data-c="${k}">${k}</button>`
    ).join("");
    document.querySelectorAll("#curveBtns .chip-btn").forEach(b => b.addEventListener("click", () => {
      selectedCurve = b.dataset.c; renderCurves(); drawCurve();
    }));
    drawCurve();
  }

  function drawCurve() {
    const canvas = document.getElementById("curveCanvas");
    const ctx = canvas.getContext("2d");
    const maxKmh = Number(document.getElementById("speedSlider").value);
    document.getElementById("speedVal").textContent = `${maxKmh} km/h`;
    const c = CURVES[selectedCurve];
    document.getElementById("curveDesc").textContent = `${selectedCurve} · ${c[lang]}`;
    const btn = document.getElementById("copyCurveBtn");
    const cmd = `/chlbus route setcurve 104 ${selectedCurve.toLowerCase()}`;
    btn.textContent = cmd;
    btn.onclick = () => copyText(cmd);

    const w = canvas.width, h = canvas.height;
    ctx.clearRect(0, 0, w, h);
    const padL = 48, padR = 20, padT = 20, padB = 30;
    const pw = w - padL - padR, ph = h - padT - padB;
    const dark = document.documentElement.dataset.theme === "dark";

    ctx.strokeStyle = dark ? "rgba(255,255,255,0.12)" : "rgba(15,23,42,0.1)";
    for (let i = 0; i <= 4; i++) {
      const y = padT + (ph * i) / 4;
      ctx.beginPath(); ctx.moveTo(padL, y); ctx.lineTo(padL + pw, y); ctx.stroke();
      ctx.fillStyle = dark ? "#a1b0c7" : "#526074";
      ctx.font = "12px ui-monospace, monospace";
      ctx.textAlign = "right";
      ctx.fillText(String(Math.round(maxKmh * (1 - i / 4))), padL - 8, y + 4);
    }

    ctx.beginPath();
    for (let i = 0; i <= 120; i++) {
      const t = i / 120;
      const r = t < 0.4 ? c.fn(t / 0.4) : t < 0.65 ? 1 : 1 - c.fn((t - 0.65) / 0.35);
      const x = padL + t * pw, y = padT + (1 - r) * ph;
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
            <h3>設定去程 (Outbound / main) 目的地、起終點 & 逐方向綁站</h3>
            <p>新建路線時會自動有一個預設變體 <code>main</code>（方向 <code>outbound</code>）。拎 [格 6] Line Brush → Shift+右鍵揀 <strong>106 [去程 / main]</strong>。<strong>左鍵</strong>起點設 START、<strong>Shift+左鍵</strong>終點設 TERMINAL，再逐站右鍵綁定（或直接打指令一鍵綁晒去程！）。</p>
            <div class="cmd-explain">
              <div class="cmd-syntax-line">設目的地：<code class="copy-pill" data-copy="/chlbus variant setdest isb106 main Terminal A">/chlbus variant setdest isb106 main Terminal A</code></div>
              <div class="cmd-syntax-line">自動綁站語法：<span class="cmd-syntax">/chlbus route autobind &lt;internalId&gt; &lt;variantId&gt;</span></div>
              <div class="cmd-syntax-line">例子：<code class="copy-pill" data-copy="/chlbus route autobind isb106 main">/chlbus route autobind isb106 main</code></div>
              <ul class="arg-list">
                <li class="arg-item"><span class="arg-name">isb106</span><span>路線內部 ID（唔係顯示編號！）。</span></li>
                <li class="arg-item"><span class="arg-name">main</span><span>變體 ID（由 main 起點順連線走到 main 終點，只將 <code>isb106:main</code> 綁落沿線每個站）。</span></li>
              </ul>
            </div>
          </div>
        </div>
        <div class="step-item">
          <div class="step-badge">8</div>
          <div>
            <h3>建立回程 (Inbound)（GUI / Shift+F / 指令）並綁回程站</h3>
            <p>最簡單係拎住 [格 6] 按 <strong>Shift + F</strong>，未有回程會自動建立 <code>inbound</code>！或者用下面完整指令建立（留意 4 個參數）：</p>
            <div class="cmd-explain">
              <div class="cmd-syntax-line">建變體語法：<span class="cmd-syntax">/chlbus variant create &lt;internalId&gt; &lt;variantId&gt; &lt;displayName&gt; &lt;direction&gt;</span></div>
              <div class="cmd-syntax-line">例子：<code class="copy-pill" data-copy="/chlbus variant create isb106 inbound Inbound inbound">/chlbus variant create isb106 inbound Inbound inbound</code></div>
              <ul class="arg-list">
                <li class="arg-item"><span class="arg-name">isb106</span><span>所屬路線內部 ID。</span></li>
                <li class="arg-item"><span class="arg-name">inbound</span><span>新變體嘅唯一 ID（用於指令、Switch 規則同站點綁定 <code>isb106:inbound</code>）。</span></li>
                <li class="arg-item"><span class="arg-name">Inbound</span><span>顯示名稱（開咗 Format C 名牌時會顯示呢個字）。</span></li>
                <li class="arg-item"><span class="arg-name">inbound</span><span>方向類型：<code>outbound</code>（去程）/ <code>inbound</code>（回程）/ <code>circular</code>（循環）。</span></li>
              </ul>
              <div class="cmd-syntax-line" style="margin-top:6px">設回程目的地：<code class="copy-pill" data-copy="/chlbus variant setdest isb106 inbound Terminal B">/chlbus variant setdest isb106 inbound Terminal B</code></div>
              <div class="cmd-syntax-line">綁回程沿途站：<code class="copy-pill" data-copy="/chlbus route autobind isb106 inbound">/chlbus route autobind isb106 inbound</code></div>
            </div>
            <p class="small-note">※ v2.3.2 逐方向獨立綁定：去程站只顯示／停去程，回程站只顯示／停回程（Express Mode 關閉都一樣飛站！）；共用總站（如 #360 同時係去程起點同回程終點）會自動隱藏純落客終點方向。</p>
          </div>
        </div>
      ` : `
        <div class="step-item">
          <div class="step-badge">7</div>
          <div>
            <h3>Set Outbound (main) Destination, Start/Terminal & Bind Stops</h3>
            <p>Every new route starts with a default <code>main</code> variant (<code>outbound</code>). Hold Slot 6 Line Brush → Shift+Right-Click to pick <strong>106 [Outbound / main]</strong>. <strong>Left-Click</strong> origin for START, <strong>Shift+Left-Click</strong> end for TERMINAL, then bind outbound stops:</p>
            <div class="cmd-explain">
              <div class="cmd-syntax-line">Destination: <code class="copy-pill" data-copy="/chlbus variant setdest isb106 main Terminal A">/chlbus variant setdest isb106 main Terminal A</code></div>
              <div class="cmd-syntax-line">Syntax: <span class="cmd-syntax">/chlbus route autobind &lt;internalId&gt; &lt;variantId&gt;</span></div>
              <div class="cmd-syntax-line">Example: <code class="copy-pill" data-copy="/chlbus route autobind isb106 main">/chlbus route autobind isb106 main</code></div>
              <ul class="arg-list">
                <li class="arg-item"><span class="arg-name">isb106</span><span>Route internal ID (not display number!).</span></li>
                <li class="arg-item"><span class="arg-name">main</span><span>Traces from main START to main TERMINAL and binds only <code>isb106:main</code>.</span></li>
              </ul>
            </div>
          </div>
        </div>
        <div class="step-item">
          <div class="step-badge">8</div>
          <div>
            <h3>Create Inbound Variant (Shift+F or Command) & Bind Return Stops</h3>
            <p>Easiest: hold Slot 6 and press <strong>Shift + F</strong> (auto-creates <code>inbound</code> if missing!). Or run the full 4-argument command:</p>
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
            <p class="small-note">※ v2.3.2 binds per-direction (even when Express Mode is OFF!) and auto-hides alighting-only directions at shared termini.</p>
          </div>
        </div>
      `;
    } else {
      modeBox.innerHTML = lang === "zh" ? `
        <div class="step-item">
          <div class="step-badge">7</div>
          <div>
            <h3>建立循環線 (Circular) 變體並首尾連成一圈</h3>
            <p>喺路線工作台頂部按「➕ Circular 循環」，或者用下面完整指令。確保最後一個節點用 [格 2] 竹子連返去起點站節點！</p>
            <div class="cmd-explain">
              <div class="cmd-syntax-line">語法：<span class="cmd-syntax">/chlbus variant create &lt;internalId&gt; &lt;variantId&gt; &lt;displayName&gt; &lt;direction&gt;</span></div>
              <div class="cmd-syntax-line">例子：<code class="copy-pill" data-copy="/chlbus variant create isb106 circular Circular circular">/chlbus variant create isb106 circular Circular circular</code></div>
              <ul class="arg-list">
                <li class="arg-item"><span class="arg-name">isb106</span><span>所屬路線內部 ID。</span></li>
                <li class="arg-item"><span class="arg-name">circular</span><span>變體唯一 ID。</span></li>
                <li class="arg-item"><span class="arg-name">Circular</span><span>顯示名稱。</span></li>
                <li class="arg-item"><span class="arg-name">circular</span><span>方向類型設為循環線（允許 START 同 TERMINAL 為同一個站！）。</span></li>
              </ul>
            </div>
          </div>
        </div>
        <div class="step-item">
          <div class="step-badge">8</div>
          <div>
            <h3>設起點／終點 & Auto-Bind 繞圈全線站點</h3>
            <p>用 [格 6] Line Brush 揀 <strong>106 [循環]</strong>：對起點站按 <strong>左鍵設 START</strong>。想繞完 1 圈返原站收車，就對<strong>同一個站按 Shift+左鍵設 TERMINAL</strong>；想無限循環就保持 TERMINAL = <code>-1</code>。再一鍵綁定全圈站點：</p>
            <div class="cmd-explain">
              <div class="cmd-syntax-line">設目的地：<code class="copy-pill" data-copy="/chlbus variant setdest isb106 circular Loop (Circular)">/chlbus variant setdest isb106 circular Loop (Circular)</code></div>
              <div class="cmd-syntax-line">自動綁全圈：<code class="copy-pill" data-copy="/chlbus route autobind isb106 circular">/chlbus route autobind isb106 circular</code></div>
            </div>
          </div>
        </div>
      ` : `
        <div class="step-item">
          <div class="step-badge">7</div>
          <div>
            <h3>Create a Circular Variant & Close the Loop</h3>
            <p>Click '➕ Circular' in Route Workstation (or run below), and make sure the last road node links back to the first stop node using Slot 2 Bamboo!</p>
            <div class="cmd-explain">
              <div class="cmd-syntax-line">Syntax: <span class="cmd-syntax">/chlbus variant create &lt;internalId&gt; &lt;variantId&gt; &lt;displayName&gt; &lt;direction&gt;</span></div>
              <div class="cmd-syntax-line">Example: <code class="copy-pill" data-copy="/chlbus variant create isb106 circular Circular circular">/chlbus variant create isb106 circular Circular circular</code></div>
              <ul class="arg-list">
                <li class="arg-item"><span class="arg-name">isb106</span><span>Route internal ID.</span></li>
                <li class="arg-item"><span class="arg-name">circular</span><span>Unique variant ID.</span></li>
                <li class="arg-item"><span class="arg-name">Circular</span><span>Display label.</span></li>
                <li class="arg-item"><span class="arg-name">circular</span><span>Direction type (allows START == TERMINAL!).</span></li>
              </ul>
            </div>
          </div>
        </div>
        <div class="step-item">
          <div class="step-badge">8</div>
          <div>
            <h3>Set Start/Terminal & Auto-Bind Loop Stops</h3>
            <p>With Slot 6 Line Brush on <strong>106 [Circular]</strong>: <strong>Left-Click</strong> origin for START. For a 1-lap loop ending back at origin, <strong>Shift+Left-Click the SAME node</strong> for TERMINAL (or leave <code>-1</code> for endless looping). Then auto-bind:</p>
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
        "已分清「內部 ID」（如 isb106）同「顯示編號」（如 106），並已綁定巴士公司（否則站牌唔會顯示公司名）",
        "所有方向都設好目的地文字（唔好留空寫住 Terminal）",
        "所有彎位節點係單線 DIRECT（冇意外整到 Switch）",
        "每個方向都有設啱 START 同 TERMINAL 節點",
        "每個站牌只綁定經過嗰一邊嘅方向（唔好亂塞去程+回程）",
        "已幫公路段設好 80/100/120 km/h（未 set 市區自動行 50 km/h）",
        "/chlbus validate <internalId> 顯示 ✅ Healthy 並試車成功！"
      ] : [
        "Clear distinction between internalId (e.g. isb106) and displayNumber (e.g. 106), and company bound if desired",
        "Every direction has its real destination text set (not just 'Terminal')",
        "Straight/curved road segments use DIRECT links (no accidental Switches)",
        "START and TERMINAL nodes are set for every direction",
        "Each stop sign is bound ONLY to the direction serving that side",
        "Highway segments set to 80/100/120 km/h (urban nodes left unset at Default 50 km/h)",
        "/chlbus validate <internalId> reports ✅ Healthy and test bus runs smoothly!"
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
      t.textContent = "🚌 104 ➔ Terminal | 52 km/h | Next: 鹿穗河灘 (52m)";
      bar.className = "boss-fill blue"; bar.style.width = "60%";
    } else if (b.dataset.state === "board") {
      t.textContent = "🚌 104 ➔ Terminal | 🚏 涌邨涌美樓 (6s) | Next: 鹿穗河灘 (52m)";
      bar.className = "boss-fill green"; bar.style.width = "100%";
    } else {
      t.textContent = "🚌 104 ➔ Terminal | 🔔 STOPPING | 38 km/h | Next: 鹿穗河灘 (24m)";
      bar.className = "boss-fill red"; bar.style.width = "82%";
    }
  }));

  renderAll();
})();
