(() => {
  let lang = "zh";
  let selectedSlot = 5; // Default showcase Slot 6: Line Brush
  let linkMode = "direct";
  let selectedCurve = "SMOOTH2";
  let cmdCategory = "all";

  const QUICK_START = [
    {
      title: { zh: "進入 9 件套編輯模式", en: "Enter 9-Slot Studio Mode" },
      body: { zh: "自動備份你原本嘅快捷欄，顯示只有你睇到嘅節點標籤與彩色曲線。", en: "Backs up your hotbar and reveals node labels & spline particles only to you." },
      cmd: "/chlbus edit"
    },
    {
      title: { zh: "建立巴士路線", en: "Create a Bus Route" },
      body: { zh: "手持 [格 5] 指南針 → 左上綠寶石，喺聊天室輸入 ID、號碼同顏色即可。", en: "Right-click Slot 5 Compass → emerald button → type ID, number & color in chat." },
      cmd: "/chlbus route create kmb68x 68X YELLOW"
    },
    {
      title: { zh: "鋪設路段節點", en: "Place Road Nodes" },
      body: { zh: "用 [格 1] 烈焰棒右鍵路面（支援半磚/樓梯精準高度）。要直線唔要 Switch？保持 [格 2] 喺 DIRECT 模式。", en: "Right-click road blocks with Slot 1 Rod (slab/stair aware). Keep Slot 2 in DIRECT mode for no switch." },
      cmd: "/chlbus node setnext 10 11"
    },
    {
      title: { zh: "綁定巴士站同路線", en: "Mark Stops & Brush Lines" },
      body: { zh: "用 [格 4] 右鍵節點設站並綁定告示牌；再用 [格 6] Line Brush 按 F 揀線，沿路右鍵即秒綁！", en: "Mark stops & bind signs with Slot 4. Then press F on Slot 6 Line Brush and right-click stops!" },
      cmd: "/chlbus route autobind 104"
    },
    {
      title: { zh: "試車同上客", en: "Test & Ride" },
      body: { zh: "用 [格 7] 動力鐵軌左鍵節點即場試車；退出後玩家右鍵告示牌左鍵路線即可喺該站發車！", en: "Left-click any node with Slot 7 to test-spawn. Players right-click signs and left-click a route to spawn right there!" },
      cmd: "/chlbus edit off"
    }
  ];

  const HOTBAR_TOOLS = [
    {
      slot: 0, icon: "🪄", mat: "BLAZE_ROD",
      name: { zh: "Node Builder Rod · 節點建造棒", en: "Node Builder Rod" },
      actions: [
        { k: "Right-Click Block", zh: "喺方塊頂面新增節點並自動連接（支援半磚/樓梯）", en: "Add node on block top (slab/stair aware) & auto-link" },
        { k: "Right-Click Node", zh: "選取現有節點", en: "Select an existing node" },
        { k: "Shift + Right-Click Air", zh: "取消選取（開始新一段獨立路線）", en: "Deselect node (start fresh chain)" },
        { k: "Shift + Left-Click Node", zh: "刪除該節點", en: "Delete node" },
        { k: "F Key", zh: "快速切換 DIRECT / BRANCH 連接模式", en: "Toggle DIRECT / BRANCH link mode" }
      ]
    },
    {
      slot: 1, icon: "🔗", mat: "BAMBOO / STICK",
      name: { zh: "Linker Stick · 連接與分叉棒", en: "Linker & Switch Stick" },
      actions: [
        { k: "Shift + Right-Click / F", zh: "切換 DIRECT (無 Switch) ↔ BRANCH (分叉 Switch)", en: "Toggle DIRECT (No Switch) ↔ BRANCH (Switch)" },
        { k: "Right-Click A → B", zh: "DIRECT 模式會直接單線連 A➔B 並自動選 B（絕不誤造 Switch）", en: "DIRECT replaces link A➔B & auto-selects B; BRANCH adds/toggles fork" },
        { k: "Left-Click Node", zh: "打開 Link & Switch Manager GUI", en: "Open Link & Switch Manager GUI" },
        { k: "Shift + Left-Click Node", zh: "清空該節點所有出口連接及 Switch", en: "Clear all outgoing links & switch rules" }
      ]
    },
    {
      slot: 2, icon: "📍", mat: "ENDER_PEARL",
      name: { zh: "Node Mover & Inserter · 移動與插入工具", en: "Node Mover & Inserter" },
      actions: [
        { k: "Right-Click Block", zh: "將選取節點移動到該方塊頂面（保留所有設定與站牌）", en: "Move selected node here (keeps links/signs/names)" },
        { k: "Shift + Right-Click Block", zh: "喺選取節點與下一節點之間插入新節點", en: "Insert a new node cleanly after selected node" },
        { k: "Left-Click Node", zh: "瞬移到該節點並選取", en: "Teleport to node & select it" }
      ]
    },
    {
      slot: 3, icon: "🚏", mat: "AMETHYST_SHARD",
      name: { zh: "Stop & Sign Tool · 巴士站與告示牌工具", en: "Stop & Sign Tool" },
      actions: [
        { k: "Right-Click Node", zh: "快速開關巴士站狀態 (ON/OFF)", en: "Toggle Bus Stop ON / OFF" },
        { k: "Right-Click Sign", zh: "將木告示牌綁定到已選取嘅巴士站節點", en: "Bind wooden sign to selected stop node" },
        { k: "Left-Click / Shift+Right Bound Sign", zh: "直接打開該站 Node Inspector GUI", en: "Open Node Inspector GUI for that bound sign" },
        { k: "Left-Click Node", zh: "打開 Node & Stop Inspector GUI", en: "Open Node & Stop Inspector GUI" }
      ]
    },
    {
      slot: 4, icon: "🧭", mat: "COMPASS",
      name: { zh: "Master Transit Studio · 總控指南針", en: "Master Transit Studio" },
      actions: [
        { k: "Left / Right-Click", zh: "打開 Master Transit Studio GUI（新建路線 / 全站總覽 / 即時監控）", en: "Open Master Studio (create routes, all stops, live monitor)" },
        { k: "Shift + Right-Click", zh: "執行全服路線健康檢查", en: "Run Route Path Health Validator" }
      ]
    },
    {
      slot: 5, icon: "🎨", mat: "LIME_DYE", isNew: true,
      name: { zh: "Line Brush · 路線刷子工具 (零指令綁線！)", en: "Line Brush Tool (Zero-Command Binding!)" },
      actions: [
        { k: "Shift + Right-Click / F", zh: "輪換手頭作用中路線（ActionBar 即時顯示）", en: "Cycle active brush route (shown on ActionBar)" },
        { k: "Right-Click Node / Bound Sign", zh: "一秒綁定 / 解綁該路線（自動刷新告示牌 + 全息牌 + Undo）", en: "Bind / Unbind active route (auto-refreshes sign, holo & undo!)" },
        { k: "Left-Click Node / Sign", zh: "設為該路線起點 START (Origin)", en: "Set node as route START (Origin)" },
        { k: "Shift + Left-Click Node / Sign", zh: "設為該路線終點 TERMINAL", en: "Set node as route TERMINAL" },
        { k: "Left-Click Air", zh: "打開該路線嘅 Manage Bound Stops GUI", en: "Open Manage Bound Stops GUI for active route" }
      ]
    },
    {
      slot: 6, icon: "⚡", mat: "POWERED_RAIL", isNew: true,
      name: { zh: "Speed & Test Tool · 限速與即時試車工具", en: "Speed & Test Tool" },
      actions: [
        { k: "Right-Click Node", zh: "輪換限速區：30→40→50→60→80→100→120→清除", en: "Cycle speed limit: 30→40→50→60→80→100→120→Clear" },
        { k: "Shift + Right-Click Node", zh: "清除該節點限速", en: "Clear node speed limit" },
        { k: "Left-Click Node", zh: "即場於該節點試出一部 Brush 路線測試巴士", en: "Quick-spawn a test bus for active brush route here" },
        { k: "Shift + Left-Click Anywhere", zh: "一鍵清除全服所有運行中巴士", en: "Despawn all active buses" },
        { k: "Right-Click Air", zh: "打開全服巴士站總覽 All Bus Stops Browser", en: "Open All Bus Stops Browser GUI" }
      ]
    },
    {
      slot: 7, icon: "⏪", mat: "CLOCK",
      name: { zh: "Undo Last Edit · 復原工具", en: "Undo Last Edit" },
      actions: [
        { k: "Left / Right-Click", zh: "最多 25 步復原：撤銷新增/移動/插入節點、改線、綁線、限速", en: "Up to 25 undo steps: add/move/insert node, links, binding & speed limits" }
      ]
    },
    {
      slot: 8, icon: "🚪", mat: "BARRIER",
      name: { zh: "Exit Edit Mode · 退出編輯模式", en: "Exit Edit Mode" },
      actions: [
        { k: "Left / Right-Click", zh: "退出 /chlbus edit 並還原你原本嘅快捷欄", en: "Exit edit mode & restore your original hotbar" }
      ]
    }
  ];

  const CURVES = {
    SMOOTH2: {
      formula: "p³ × (10 − 15p + 6p²)",
      fn: p => p * p * p * (10 - 15 * p + 6 * p * p),
      zh: "【預設推薦】五次零急動 S 曲線（Zero-Jerk），起步與停站極致絲滑，完全無頓挫感。",
      en: "[Default] Quintic zero-jerk S-curve. Ultra-smooth starts and stops with zero abrupt jolts."
    },
    SMOOTH: {
      formula: "3p² − 2p³",
      fn: p => 3 * p * p - 2 * p * p * p,
      zh: "三次 S 曲線，加速反應比 SMOOTH2 稍快，適合快速巴士或鐵路風格。",
      en: "Cubic S-curve with slightly crisper acceleration, great for rapid transit feel."
    },
    HALFSINE: {
      formula: "sin(πp / 2)",
      fn: p => Math.sin(Math.PI * p * 0.5),
      zh: "半正弦平順曲線，初段較有推背感，尾段柔和收油。",
      en: "Half-sine ease-out: punchier launch tapering smoothly to cruising speed."
    },
    EASEIN: {
      formula: "p²",
      fn: p => p * p,
      zh: "二次漸快曲線，重型雙層巴士慢慢起步越開越快。",
      en: "Quadratic ease-in: heavy double-decker feel ramping up progressively."
    },
    EASEOUT: {
      formula: "1 − (1 − p)²",
      fn: p => 1 - (1 - p) * (1 - p),
      zh: "二次漸慢曲線，起步即快然後平穩收至巡航速度。",
      en: "Quadratic ease-out: quick initial pickup settling smoothly to target speed."
    },
    EXPDECAY: {
      formula: "(1 − e⁻⁵ᵖ) / (1 − e⁻⁵)",
      fn: p => (1 - Math.exp(-5 * p)) / (1 - Math.exp(-5)),
      zh: "指數趨近曲線，適合長途公路高速衝刺再緩緩貼近上限。",
      en: "Exponential decay approach—fast highway pull tapering gently near max speed."
    },
    LINEAR: {
      formula: "p",
      fn: p => p,
      zh: "等加速度直線斜坡（傳統線性加減速）。",
      en: "Constant-acceleration linear ramp."
    }
  };

  const GUIS = [
    {
      title: { zh: "🚏 巴士站牌面板 (Bus Stop Panel)", en: "🚏 Bus Stop Panel" },
      pub: true,
      how: "Right-Click Bound Sign",
      zh: "一般玩家 100% 純乘客版：左鍵直接在此站發車、右鍵起點發車、Q/中鍵換 Variant、單雙層/自動司機切換。頂部唯讀、無改速掣；僅管理員在 /chlbus edit 入面先會見到 [格 52] 編輯捷徑。",
      en: "100% passenger-only for normal players: left-click spawns here, right-click spawns at origin, Q/middle cycles variant. Read-only header; Slot 52 edit shortcut appears only inside /chlbus edit for admins."
    },
    {
      title: { zh: "🛠️ Node & Stop Inspector", en: "🛠️ Node & Stop Inspector" },
      pub: false,
      how: "/chlbus node inspect [id] | Slot 4 Left-Click",
      zh: "開關巴士站、聊天室改站名（支援 zh:中環）、限速區 ±10 km/h、停留秒數、即時 ETA 全息牌開關、移動節點/調高度、逐線綁定與設起終點。",
      en: "Toggle stop, chat rename (supports zh:...), speed limit zone ±10 km/h, wait time, live ETA hologram toggle, move/nudge/delete node, bind routes & set origin/terminal."
    },
    {
      title: { zh: "🔗 Link & Switch Manager", en: "🔗 Link & Switch Manager" },
      pub: false,
      how: "/chlbus node switch [id] | Slot 2 Left-Click",
      zh: "第二排羊毛管理每個獨立出口：左鍵設預設、Shift+左鍵「只保留此出口並移除 Switch」、右鍵斷開；下方箭頭設定每條線喺分叉位行邊個方向。",
      en: "Row 2 wool buttons manage every outgoing branch: left-click default, Shift+left-click collapses switch to 1 link, right-click disconnects. Arrows map per-route directions."
    },
    {
      title: { zh: "🧭 Master Transit Studio", en: "🧭 Master Transit Studio" },
      pub: false,
      how: "/chlbus studio | Slot 5 Compass",
      zh: "總控台：格 1 新建路線精靈、格 3 全服巴士站總覽、格 5 全線健康檢查、格 7 即時運行巴士監控；中間列出所有路線。",
      en: "Control hub: Slot 1 create route wizard, Slot 3 All Stops Browser, Slot 5 health validator, Slot 7 Active Buses Monitor, plus paginated route cards."
    },
    {
      title: { zh: "⚙️ Route Editor", en: "⚙️ Route Editor" },
      pub: false,
      how: "/chlbus route edit <id>",
      zh: "調整自動/司機上限時速、單雙層、預設模式、顏色、公司、名牌格式、7 種加減速曲線、特快模式、自動發車間隔、聊天室改目的地，以及一鍵開 Bound Stops GUI。",
      en: "Edit speeds, vehicle type, mode, color, company, nametag format, Redstone speed curve, Express Mode, auto-dispatch interval, chat destination, and launch Bound Stops GUI."
    },
    {
      title: { zh: "🚏 Bound Stops Manager", en: "🚏 Bound Stops Manager" },
      pub: false,
      how: "Route Editor Slot 34 | Slot 6 Left-Click Air",
      zh: "一次過列出所有巴士站（已綁定綠羊毛排最前）：左鍵秒勾選綁線、右鍵設起點、Shift+右鍵設終點、Q鍵傳送、頂部個鐘一鍵 Auto-Bind 沿線全部站！",
      en: "Lists all stops with bound ones first: left-click toggles binding, right-click sets origin, Shift+right-click sets terminal, Q teleports, bell auto-binds along the path."
    },
    {
      title: { zh: "🚏 All Bus Stops Browser", en: "🚏 All Bus Stops Browser" },
      pub: false,
      how: "Master Studio Slot 3 | Slot 7 Right-Click Air",
      zh: "一覽全服所有巴士站、已綁路線與座標：左鍵直接打開 Node Inspector 編輯，右鍵瞬移到該巴士站。",
      en: "Paginated directory of every bus stop with bound lines & coordinates. Left-click opens Node Inspector; right-click teleports."
    },
    {
      title: { zh: "🚌 Active Buses Monitor", en: "🚌 Active Buses Monitor" },
      pub: false,
      how: "Master Studio Slot 7",
      zh: "即時監控全服所有行駛中巴士（路線、車速、載客量、座標、目標節點）：左鍵傳送過去、右鍵單獨收車、頂部 Shift+右鍵全部清除。",
      en: "Live view of running buses with speed, passengers & target node. Left-click teleports; right-click despawns; top Shift+right-click despawns all."
    }
  ];

  const PASSENGER_ITEMS = [
    { zh: "右鍵路邊已綁定嘅巴士站告示牌 → <strong>左鍵</strong>路線即可直接喺該站發車（唔使設 Start Node）。", en: "Right-click a bound stop sign → <strong>Left-Click</strong> a route to spawn right at that stop." },
    { zh: "車門開啟時右鍵任何空位礦車上車（單層 10 座 / 雙層 20 座）；按 <code>Shift</code> 隨時落車。", en: "Right-click any empty seat when doors are open (10 single / 20 double); press <code>Shift</code> to exit." },
    { zh: "只睇<strong>最頂 BossBar</strong> 顯示車速、路線、目前上落客站同下一站距離，中間與底部零遮擋！", en: "Clean <strong>top BossBar only</strong> shows speed, boarding stop & next stop distance—zero center/bottom clutter." },
    { zh: "輸入 <code>/chlbus bell</code> 按落車鐘：播放叮咚鐘聲並將 BossBar 轉紅顯示 <code>🔔 STOPPING</code>。", en: "Run <code>/chlbus bell</code> to ring the stop bell and turn the BossBar red with <code>🔔 STOPPING</code>." },
    { zh: "輸入 <code>/transit info &lt;路線&gt;</code> 查詢該線詳情與沿途停靠站清單。", en: "Run <code>/transit info &lt;line&gt;</code> to view route details and stop list." }
  ];

  const DRIVER_ITEMS = [
    { zh: "<strong>[格 1] 綠色染料</strong>：加速 (+5 km/h)，須先關門", en: "<strong>[Slot 1] Lime Dye</strong>: Accelerate (+5 km/h, close doors first)" },
    { zh: "<strong>[格 2] 黃色染料</strong>：減速 (-5 km/h)", en: "<strong>[Slot 2] Yellow Dye</strong>: Decelerate (-5 km/h)" },
    { zh: "<strong>[格 3] 紅色染料</strong>：緊急煞車（即時歸 0 km/h）", en: "<strong>[Slot 3] Red Dye</strong>: Emergency Brake (instant 0 km/h)" },
    { zh: "<strong>[格 4] 淺藍染料</strong>：開門（自動停車上落客）", en: "<strong>[Slot 4] Light Blue Dye</strong>: Open Doors" },
    { zh: "<strong>[格 5] 橙色染料</strong>：關門（鎖門準備開車）", en: "<strong>[Slot 5] Orange Dye</strong>: Close Doors" },
    { zh: "<strong>[格 6] 鐘 (Bell)</strong>：巴士鐘聲 / 響鞍", en: "<strong>[Slot 6] Bell</strong>: Bus Bell / Horn" },
    { zh: "<strong>[格 9] 紅石方塊</strong>：立即收車 (Despawn)", en: "<strong>[Slot 9] Redstone Block</strong>: Despawn Vehicle" }
  ];

  const COMMANDS = [
    { cat: "player", perm: "use", cmd: "/chlbus bell", zh: "乘車時按落車鐘（BossBar 轉紅 🔔 STOPPING）", en: "Ring stop request bell while riding" },
    { cat: "player", perm: "use", cmd: "/transit info [line] [variant] [dir]", zh: "查詢路線詳情與沿途停靠站表", en: "View route details & stop list" },
    { cat: "player", perm: "use", cmd: "/chlbus version", zh: "查看 CHLBus 外掛版本", en: "Check plugin version" },

    { cat: "studio", perm: "admin", cmd: "/chlbus edit [nodeId]", zh: "進入 9 件套 Studio 編輯模式（自動備份快捷欄）", en: "Enter 9-piece Studio Edit Mode" },
    { cat: "studio", perm: "admin", cmd: "/chlbus edit off", zh: "退出編輯模式並還原原本快捷欄", en: "Exit Edit Mode & restore hotbar" },
    { cat: "studio", perm: "admin", cmd: "/chlbus studio", zh: "打開 Master Transit Studio 總控介面", en: "Open Master Transit Studio GUI" },
    { cat: "studio", perm: "admin", cmd: "/chlbus list", zh: "列出全服所有運行中巴士", en: "List all active running buses" },
    { cat: "studio", perm: "admin", cmd: "/chlbus despawnall", zh: "清除全服所有運行中巴士", en: "Despawn all active buses" },
    { cat: "studio", perm: "admin", cmd: "/chlbus validate [routeId]", zh: "檢查路線健康度（節點數/斷線/距離）", en: "Validate route path health" },
    { cat: "studio", perm: "admin", cmd: "/chlbus reload", zh: "重新載入 config.yml 同全部 YAML 資料", en: "Reload config & all YAML data" },

    { cat: "node", perm: "admin", cmd: "/chlbus node inspect [nodeId]", zh: "打開指定或最近節點嘅 Node Inspector GUI", en: "Open Node Inspector GUI" },
    { cat: "node", perm: "admin", cmd: "/chlbus node switch [nodeId]", zh: "打開 Link & Switch Manager GUI", en: "Open Link & Switch Manager GUI" },
    { cat: "node", perm: "admin", cmd: "/chlbus node setspeed <nodeId> <kmh|clear>", zh: "設定或清除節點限速區（自動 250m 前瞻減速）", en: "Set or clear per-node speed limit zone" },
    { cat: "node", perm: "admin", cmd: "/chlbus node setnext <fromId> <toId>", zh: "單線直接連接（覆蓋舊出口，絕不產生 Switch）", en: "Direct single link (NO switch)" },
    { cat: "node", perm: "admin", cmd: "/chlbus node link <fromId> <toId>", zh: "新增 / 移除分叉連接（Switch 模式）", en: "Add/toggle branch link (Switch)" },
    { cat: "node", perm: "admin", cmd: "/chlbus node clearbranch <nodeId> [keepId]", zh: "解除該節點 Switch，還原為單線連接", en: "Collapse switch back to single link" },
    { cat: "node", perm: "admin", cmd: "/chlbus node move <nodeId>", zh: "將節點移動到你當前腳下", en: "Move node to your location" },
    { cat: "node", perm: "admin", cmd: "/chlbus node insert <fromId> <toId>", zh: "喺兩點之間插入新節點", en: "Insert new node between two linked nodes" },
    { cat: "node", perm: "admin", cmd: "/chlbus node tp <nodeId>", zh: "傳送到指定節點", en: "Teleport to a node" },
    { cat: "node", perm: "admin", cmd: "/chlbus node undo", zh: "復原上一步編輯動作", en: "Undo last edit action" },

    { cat: "stop", perm: "admin", cmd: "/chlbus stop bindroute <nodeId> <routeId>", zh: "將路線綁定到指定巴士站", en: "Bind route to a stop node" },
    { cat: "stop", perm: "admin", cmd: "/chlbus stop unbindroute <nodeId> <routeId>", zh: "解除路線綁定", en: "Unbind route from a stop node" },
    { cat: "stop", perm: "admin", cmd: "/chlbus stop addname <nodeId> <lang> <name...>", zh: "設定多語言站名（例 zh / en）", en: "Add localized stop name" },
    { cat: "stop", perm: "admin", cmd: "/chlbus stop hologram <nodeId> <on|off>", zh: "開關站點上方即時 ETA 浮動全息牌", en: "Toggle live ETA hologram board" },
    { cat: "stop", perm: "admin", cmd: "/chlbus sign bind <stopNodeId>", zh: "將準星對住嘅木告示牌綁定至巴士站", en: "Bind looked-at sign to stop node" },

    { cat: "route", perm: "admin", cmd: "/chlbus route create <id> <number> [color]", zh: "建立新巴士路線", en: "Create a new bus route" },
    { cat: "route", perm: "admin", cmd: "/chlbus route edit <routeId>", zh: "打開 Route Editor GUI", en: "Open Route Editor GUI" },
    { cat: "route", perm: "admin", cmd: "/chlbus route autobind <routeId> [variant]", zh: "一鍵自動綁定沿途所有巴士站並刷新站牌", en: "Auto-bind all stops along path" },
    { cat: "route", perm: "admin", cmd: "/chlbus route setcurve <routeId> <curve>", zh: "設定加減速曲線 (smooth2/smooth/halfsine/easein/easeout/expdecay/linear)", en: "Set Redstone-style speed curve" },
    { cat: "route", perm: "admin", cmd: "/chlbus route setexpress <routeId> <true|false>", zh: "開關特快模式（共用路段只停已綁定站）", en: "Toggle Express Mode" },
    { cat: "route", perm: "admin", cmd: "/chlbus route setinterval <routeId> <sec|0>", zh: "設定自動發車間隔秒數（0 為關閉）", en: "Set auto-dispatch interval (0 = off)" },
    { cat: "route", perm: "admin", cmd: "/chlbus route setspeed <routeId> <auto|driver> <kmh>", zh: "設定路線自動/司機最高時速", en: "Set route max speed (km/h)" },
    { cat: "route", perm: "admin", cmd: "/chlbus spawn <route> here", zh: "喺玩家身旁 30 格內最近節點立即發車", en: "Spawn bus at nearest node within 30m" }
  ];

  const CONFIG_ROWS = [
    ["accel-curve", '"SMOOTH2"', { zh: "預設加速曲線（五次零急動 S 曲線）", en: "Default acceleration curve profile" }],
    ["brake-curve", '"SMOOTH2"', { zh: "預設煞車曲線", en: "Default braking curve profile" }],
    ["acceleration-kmh-per-second", "14.0", { zh: "平滑加速速率 (km/h 每秒)", en: "Smooth acceleration rate (km/h/s)" }],
    ["braking-kmh-per-second", "18.0", { zh: "平滑減速速率 (km/h 每秒)", en: "Smooth braking rate (km/h/s)" }],
    ["comfort-brake-mps2", "2.2", { zh: "250m 前瞻式舒適減速度 (m/s²)", en: "Comfort deceleration for look-ahead braking" }],
    ["lookahead-distance-blocks", "250.0", { zh: "預掃描前方站點、限速區與急彎距離", en: "Look-ahead scan distance in blocks" }],
    ["spline-sample-spacing-blocks", "0.45", { zh: "曲線取樣密度（越細越順滑）", en: "Spline sample spacing in blocks" }],
    ["cornering-min-speed-kmh", "20.0", { zh: "急彎最低過彎時速", en: "Minimum cornering speed (km/h)" }],
    ["use-bossbar-hud", "true", { zh: "純頂部 BossBar 顯示屏（已徹底移除 Title/ActionBar）", en: "Top BossBar-only HUD (Title/ActionBar removed)" }],
    ["auto-dispatch-player-radius", "180.0", { zh: "自動發車玩家偵測半徑（格）", en: "Player proximity radius for auto-dispatch" }],
    ["max-active-buses-per-route", "3", { zh: "每條路線自動發車上限（架）", en: "Max active buses per route for auto-dispatch" }],
    ["empty-despawn-seconds", "15", { zh: "無人乘搭自動收車秒數", en: "Seconds before empty bus despawns" }]
  ];

  const FAQS = [
    {
      q: { zh: "點解舊版上落斜會 lag 下 lag 下、一格一格咁郁？", en: "Why did buses stutter block-by-block on slopes before?" },
      a: { zh: "舊版礦車有摩擦力同碰撞，撞到樓梯/半磚會卡住，再加上定期 0.88x 強制減速。v2.0+ 已改用 Paper 1.21.4 NoPhysics + 無摩擦 + 向心 Catmull-Rom + 單調高度 PCHIP 曲線，徹底順滑！", en: "Older versions suffered from block collision, ground friction, and periodic 0.88x velocity snaps. v2.0+ uses Paper NoPhysics, FrictionState.FALSE, centripetal Catmull-Rom XZ, and monotone cubic Hermite (PCHIP) Y." }
    },
    {
      q: { zh: "我唔想每次綁路線都打 command，點樣最快？", en: "What is the fastest way to bind lines without typing commands?" },
      a: { zh: "入咗 /chlbus edit 後，直接拿 [格 6] 🎨 Line Brush（青綠染料），按 F 揀啱路線，行過每個巴士站右鍵節點或告示牌就完成！想一次過勾選全部站，對空氣按左鍵即可打開 Manage Bound Stops GUI。", en: "Enter /chlbus edit, pick Slot 6 Line Brush, press F to choose the route, and right-click stops or bound signs along the road. Left-click air to open Manage Bound Stops GUI." }
    },
    {
      q: { zh: "一般玩家右鍵巴士站告示牌會唔會入到編輯頁面？", en: "Can regular passengers open the edit page from a stop sign?" },
      a: { zh: "絕對唔會！一般玩家（甚至無開 /chlbus edit 嘅管理員）只會睇到純乘客發車面板，無改速功能、頂部唯讀、無格 52 編輯掣。", en: "Never. Normal players—and even admins outside /chlbus edit—only see the read-only passenger spawn panel." }
    },
    {
      q: { zh: "v2.1.3 會唔會仲彈中間大字 Title 或者底部 ActionBar？", en: "Does v2.1.3 still show center Titles or bottom ActionBar while riding?" },
      a: { zh: "唔會！程式碼已徹底刪除 showTitle 同乘車 sendActionBar，只保留最頂乾淨一條 BossBar，完全唔遮視線亦唔撞 Redstone 測速儀。", en: "No! All showTitle and riding sendActionBar code was completely removed. Only the clean top BossBar remains." }
    },
    {
      q: { zh: "升級後需要重整現有 network.yml / routes/*.yml 嗎？", en: "Do I need to recreate my routes after upgrading?" },
      a: { zh: "唔需要！100% 向下相容舊資料，重啟伺服器或 PlugMan 重載即可直接運作。", en: "No—100% backward-compatible with existing network.yml, routes/*.yml, companies.yml, and signs.yml." }
    }
  ];

  const toastEl = document.getElementById("toast");
  let toastTimer = null;
  function showToast(msg) {
    toastEl.textContent = msg;
    toastEl.classList.add("show");
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => toastEl.classList.remove("show"), 1800);
  }

  function copyText(text) {
    if (navigator.clipboard && navigator.clipboard.writeText) {
      navigator.clipboard.writeText(text).then(() => showToast(lang === "zh" ? "已複製指令！" : "Copied!")).catch(() => fallbackCopy(text));
    } else {
      fallbackCopy(text);
    }
  }
  function fallbackCopy(text) {
    const ta = document.createElement("textarea");
    ta.value = text;
    document.body.appendChild(ta);
    ta.select();
    document.execCommand("copy");
    document.body.removeChild(ta);
    showToast(lang === "zh" ? "已複製指令！" : "Copied!");
  }

  function applyStaticLang() {
    document.documentElement.lang = lang === "zh" ? "zh-Hant" : "en";
    document.querySelectorAll("[data-zh][data-en]").forEach(el => {
      el.textContent = el.dataset[lang];
    });
    document.getElementById("langToggle").textContent = lang === "zh" ? "🌐 Switch to English" : "🌐 切換至繁體中文";
    document.getElementById("langToggleMobile").textContent = lang === "zh" ? "EN" : "中";
  }

  function renderQuickStart() {
    const root = document.getElementById("quickStartSteps");
    root.innerHTML = QUICK_START.map((s, i) => `
      <div class="step-card">
        <div class="step-num">${i + 1}</div>
        <div class="step-title">${s.title[lang]}</div>
        <div class="step-body">${s.body[lang]}</div>
        <code class="step-cmd" data-copy="${s.cmd}">${s.cmd}</code>
      </div>
    `).join("");
    root.querySelectorAll("[data-copy]").forEach(el => el.addEventListener("click", () => copyText(el.dataset.copy)));
  }

  function renderHotbar() {
    const hb = document.getElementById("mcHotbar");
    hb.innerHTML = HOTBAR_TOOLS.map(t => `
      <button type="button" class="hb-slot ${t.slot === selectedSlot ? "selected" : ""} ${t.isNew ? "is-new" : ""}" data-slot="${t.slot}" title="${t.name[lang]}">
        <span class="hb-icon">${t.icon}</span>
        <span class="hb-num">${t.slot + 1}</span>
      </button>
    `).join("");
    hb.querySelectorAll(".hb-slot").forEach(btn => {
      btn.addEventListener("click", () => {
        selectedSlot = Number(btn.dataset.slot);
        renderHotbar();
        renderToolDetail();
      });
    });
    renderToolDetail();
  }

  function renderToolDetail() {
    const t = HOTBAR_TOOLS[selectedSlot];
    const panel = document.getElementById("toolDetail");
    panel.innerHTML = `
      <div class="tool-detail-head">
        <div class="tool-detail-icon">${t.icon}</div>
        <div>
          <div class="tool-detail-title">[${lang === "zh" ? "格" : "Slot"} ${t.slot + 1}] ${t.name[lang]}</div>
          <div class="tool-detail-sub">${t.mat}${t.isNew ? " · Added in v2.1.2" : ""}</div>
        </div>
      </div>
      <div class="action-list">
        ${t.actions.map(a => `
          <div class="action-chip">
            <div class="action-key">${a.k}</div>
            <div class="action-desc">${a[lang]}</div>
          </div>
        `).join("")}
      </div>
    `;
  }

  function renderLinkDiagram() {
    const svg = document.getElementById("linkDiagram");
    const explain = document.getElementById("linkExplain");
    if (linkMode === "direct") {
      svg.innerHTML = `
        <defs>
          <marker id="arrG" markerWidth="10" markerHeight="10" refX="8" refY="3" orient="auto">
            <path d="M0,0 L0,6 L9,3 z" fill="#34d399"/>
          </marker>
        </defs>
        <line x1="150" y1="110" x2="345" y2="110" stroke="#34d399" stroke-width="5" marker-end="url(#arrG)"/>
        <line x1="415" y1="110" x2="610" y2="110" stroke="#34d399" stroke-width="5" marker-end="url(#arrG)"/>
        <circle cx="115" cy="110" r="32" fill="#151c2c" stroke="#34d399" stroke-width="4"/>
        <circle cx="380" cy="110" r="32" fill="#151c2c" stroke="#fbbf24" stroke-width="4"/>
        <circle cx="645" cy="110" r="32" fill="#151c2c" stroke="#38bdf8" stroke-width="4"/>
        <text x="115" y="116" text-anchor="middle" fill="#e8eef9" font-size="16" font-weight="800">#A</text>
        <text x="380" y="116" text-anchor="middle" fill="#fbbf24" font-size="16" font-weight="800">#B</text>
        <text x="645" y="116" text-anchor="middle" fill="#e8eef9" font-size="16" font-weight="800">#C</text>
        <text x="247" y="92" text-anchor="middle" fill="#34d399" font-size="13" font-weight="700">1. Click A → B</text>
        <text x="512" y="92" text-anchor="middle" fill="#34d399" font-size="13" font-weight="700">2. Auto-selects #B → Click C</text>
        <text x="380" y="176" text-anchor="middle" fill="#98a6c1" font-size="13">Single Direct Link · NO Switch created!</text>
      `;
      explain.textContent = lang === "zh"
        ? "✅ DIRECT 模式（預設竹子）：點 A → B 會覆蓋成單一出口並自動跳去選取 #B，再點 #C 就變直線 #A ➔ #B ➔ #C，絕對唔會誤生 Switch！"
        : "✅ DIRECT Mode (default Bamboo): linking A → B keeps a single exit and auto-selects #B so chaining to #C never creates an accidental switch.";
    } else {
      svg.innerHTML = `
        <defs>
          <marker id="arrP" markerWidth="10" markerHeight="10" refX="8" refY="3" orient="auto">
            <path d="M0,0 L0,6 L9,3 z" fill="#c084fc"/>
          </marker>
          <marker id="arrC" markerWidth="10" markerHeight="10" refX="8" refY="3" orient="auto">
            <path d="M0,0 L0,6 L9,3 z" fill="#34d399"/>
          </marker>
        </defs>
        <line x1="150" y1="110" x2="315" y2="110" stroke="#34d399" stroke-width="5" marker-end="url(#arrC)"/>
        <path d="M 380 100 Q 480 48 610 58" fill="none" stroke="#34d399" stroke-width="5" marker-end="url(#arrC)"/>
        <path d="M 380 120 Q 480 172 610 162" fill="none" stroke="#c084fc" stroke-width="5" marker-end="url(#arrP)"/>
        <circle cx="115" cy="110" r="30" fill="#151c2c" stroke="#34d399" stroke-width="4"/>
        <circle cx="350" cy="110" r="32" fill="#151c2c" stroke="#c084fc" stroke-width="4"/>
        <circle cx="645" cy="58" r="28" fill="#151c2c" stroke="#34d399" stroke-width="4"/>
        <circle cx="645" cy="162" r="28" fill="#151c2c" stroke="#c084fc" stroke-width="4"/>
        <text x="115" y="116" text-anchor="middle" fill="#e8eef9" font-size="15" font-weight="800">#IN</text>
        <text x="350" y="115" text-anchor="middle" fill="#c084fc" font-size="13" font-weight="800">SWITCH</text>
        <text x="645" y="64" text-anchor="middle" fill="#e8eef9" font-size="14" font-weight="800">#104</text>
        <text x="645" y="168" text-anchor="middle" fill="#e8eef9" font-size="14" font-weight="800">#902</text>
        <text x="500" y="38" text-anchor="middle" fill="#34d399" font-size="13" font-weight="700">Default: Line 104</text>
        <text x="500" y="192" text-anchor="middle" fill="#c084fc" font-size="13" font-weight="700">Branch: Line 902</text>
      `;
      explain.textContent = lang === "zh"
        ? "🔀 BRANCH 模式（木棒）：專用於三岔口/迴旋處，同一路口可以分配唔同路線行唔同分支！"
        : "🔀 BRANCH Mode (Stick): used intentionally for junctions/roundabouts so each route can take its own outgoing branch.";
    }
  }

  function renderCurveControls() {
    const root = document.getElementById("curveButtons");
    root.innerHTML = Object.keys(CURVES).map(name => `
      <button type="button" class="curve-btn ${name === selectedCurve ? "active" : ""}" data-curve="${name}">${name}</button>
    `).join("");
    root.querySelectorAll(".curve-btn").forEach(btn => {
      btn.addEventListener("click", () => {
        selectedCurve = btn.dataset.curve;
        renderCurveControls();
        drawCurveCanvas();
      });
    });
  }

  function drawCurveCanvas() {
    const canvas = document.getElementById("curveCanvas");
    const ctx = canvas.getContext("2d");
    const maxKmh = Number(document.getElementById("maxSpeedRange").value);
    document.getElementById("maxSpeedLabel").textContent = `${maxKmh} km/h`;

    const c = CURVES[selectedCurve];
    document.getElementById("curveFormula").textContent = `${selectedCurve}:  v(p) = u + (v − u) × [${c.formula}]`;
    document.getElementById("curveDesc").textContent = c[lang];
    const cmdText = `/chlbus route setcurve 104 ${selectedCurve.toLowerCase()}`;
    const cmdBtn = document.getElementById("copyCurveCmd");
    cmdBtn.textContent = cmdText;
    cmdBtn.onclick = () => copyText(cmdText);

    const w = canvas.width;
    const h = canvas.height;
    ctx.clearRect(0, 0, w, h);

    const padL = 58, padR = 26, padT = 26, padB = 40;
    const plotW = w - padL - padR;
    const plotH = h - padT - padB;

    // Grid
    ctx.strokeStyle = "rgba(148,163,184,0.16)";
    ctx.lineWidth = 1;
    for (let i = 0; i <= 4; i++) {
      const y = padT + (plotH * i) / 4;
      ctx.beginPath(); ctx.moveTo(padL, y); ctx.lineTo(padL + plotW, y); ctx.stroke();
      const val = Math.round(maxKmh * (1 - i / 4));
      ctx.fillStyle = "#94a3b8";
      ctx.font = "12px ui-monospace, Consolas, monospace";
      ctx.textAlign = "right";
      ctx.fillText(`${val}`, padL - 10, y + 4);
    }

    // Labels
    ctx.fillStyle = "#94a3b8";
    ctx.textAlign = "center";
    ctx.font = "12px sans-serif";
    ctx.fillText(lang === "zh" ? "起步加速 (0% → 40%)" : "Acceleration (0% → 40%)", padL + plotW * 0.2, h - 12);
    ctx.fillText(lang === "zh" ? "巡航 (40% → 62%)" : "Cruise (40% → 62%)", padL + plotW * 0.51, h - 12);
    ctx.fillText(lang === "zh" ? "平順煞車 (62% → 100%)" : "Braking (62% → 100%)", padL + plotW * 0.81, h - 12);

    // Baseline linear comparison (dashed)
    ctx.save();
    ctx.setLineDash([6, 6]);
    ctx.strokeStyle = "rgba(148,163,184,0.35)";
    ctx.lineWidth = 2;
    ctx.beginPath();
    ctx.moveTo(padL, padT + plotH);
    ctx.lineTo(padL + plotW * 0.4, padT);
    ctx.lineTo(padL + plotW * 0.62, padT);
    ctx.lineTo(padL + plotW, padT + plotH);
    ctx.stroke();
    ctx.restore();

    // Filled curve
    const grad = ctx.createLinearGradient(0, padT, 0, padT + plotH);
    grad.addColorStop(0, "rgba(34,211,238,0.32)");
    grad.addColorStop(1, "rgba(34,211,238,0.02)");

    const samples = 140;
    const pts = [];
    for (let i = 0; i <= samples; i++) {
      const t = i / samples;
      let ratio;
      if (t <= 0.4) {
        ratio = c.fn(t / 0.4);
      } else if (t <= 0.62) {
        ratio = 1;
      } else {
        ratio = 1 - c.fn((t - 0.62) / 0.38);
      }
      pts.push([padL + t * plotW, padT + (1 - ratio) * plotH]);
    }

    ctx.beginPath();
    ctx.moveTo(pts[0][0], padT + plotH);
    pts.forEach(p => ctx.lineTo(p[0], p[1]));
    ctx.lineTo(pts[pts.length - 1][0], padT + plotH);
    ctx.closePath();
    ctx.fillStyle = grad;
    ctx.fill();

    ctx.beginPath();
    pts.forEach((p, idx) => idx === 0 ? ctx.moveTo(p[0], p[1]) : ctx.lineTo(p[0], p[1]));
    ctx.strokeStyle = "#22d3ee";
    ctx.lineWidth = 3.5;
    ctx.stroke();

    ctx.fillStyle = "#cbd5e1";
    ctx.textAlign = "right";
    ctx.font = "11px ui-monospace, Consolas, monospace";
    ctx.fillText(lang === "zh" ? "虛線 = 線性參考 (LINEAR)" : "Dashed = Linear reference", padL + plotW, padT + 14);
  }

  function updateBossSim(state) {
    const text = document.getElementById("bossText");
    const fill = document.getElementById("bossFill");
    if (state === "cruise") {
      text.textContent = "🚌 104 ➔ Terminal | 52 km/h | Next: 鹿穗河灘 Luk Shui River Beach (52m)";
      fill.className = "mc-bossbar-fill blue";
      fill.style.width = "58%";
    } else if (state === "board") {
      text.textContent = "🚌 104 ➔ Terminal | 🚏 涌邨涌美樓 Chung Mei House (6s) | Next: 鹿穗河灘 (52m)";
      fill.className = "mc-bossbar-fill green";
      fill.style.width = "100%";
    } else if (state === "bell") {
      text.textContent = "🚌 104 ➔ Terminal | 🔔 STOPPING | 38 km/h | Next: 鹿穗河灘 (24m)";
      fill.className = "mc-bossbar-fill red";
      fill.style.width = "82%";
    } else {
      text.textContent = "🚌 104 ➔ Terminal | 45/65 km/h | Next: 鹿穗河灘 Luk Shui River Beach (78m)";
      fill.className = "mc-bossbar-fill blue";
      fill.style.width = "35%";
    }
  }

  function renderGuis() {
    document.getElementById("guiGrid").innerHTML = GUIS.map(g => `
      <div class="gui-card">
        <div class="gui-head">
          <div class="gui-title">${g.title[lang]}</div>
          <span class="gui-badge ${g.pub ? "pub" : "adm"}">${g.pub ? (lang === "zh" ? "乘客" : "Public") : "Admin"}</span>
        </div>
        <div class="gui-how">${g.how}</div>
        <div class="gui-body">${g[lang]}</div>
      </div>
    `).join("");
  }

  function renderLists() {
    document.getElementById("passengerList").innerHTML = PASSENGER_ITEMS.map(i => `<li>${i[lang]}</li>`).join("");
    document.getElementById("driverList").innerHTML = DRIVER_ITEMS.map(i => `<li>${i[lang]}</li>`).join("");
  }

  function renderCmdFilters() {
    const cats = [
      { id: "all", zh: "全部", en: "All" },
      { id: "player", zh: "乘客", en: "Player" },
      { id: "studio", zh: "編輯與系統", en: "Studio" },
      { id: "node", zh: "節點與限速", en: "Node" },
      { id: "stop", zh: "站點與站牌", en: "Stop" },
      { id: "route", zh: "路線與曲線", en: "Route" }
    ];
    const root = document.getElementById("cmdFilters");
    root.innerHTML = cats.map(c => `
      <button type="button" class="filter-btn ${c.id === cmdCategory ? "active" : ""}" data-cat="${c.id}">${c[lang]}</button>
    `).join("");
    root.querySelectorAll(".filter-btn").forEach(btn => {
      btn.addEventListener("click", () => {
        cmdCategory = btn.dataset.cat;
        renderCmdFilters();
        renderCmds();
      });
    });
  }

  function renderCmds() {
    const q = document.getElementById("cmdSearch").value.trim().toLowerCase();
    const list = COMMANDS.filter(item => {
      const catOk = cmdCategory === "all" || item.cat === cmdCategory;
      const textOk = !q || item.cmd.toLowerCase().includes(q) || item.zh.toLowerCase().includes(q) || item.en.toLowerCase().includes(q);
      return catOk && textOk;
    });
    const root = document.getElementById("cmdList");
    if (!list.length) {
      root.innerHTML = `<div class="cmd-desc">${lang === "zh" ? "搵唔到符合嘅指令" : "No matching commands."}</div>`;
      return;
    }
    root.innerHTML = list.map(item => `
      <div class="cmd-row" data-copy="${item.cmd}">
        <div>
          <div class="cmd-syntax">${item.cmd}</div>
          <div class="cmd-desc">${item[lang]}</div>
        </div>
        <div class="cmd-right">
          <span class="gui-badge ${item.perm === "use" ? "pub" : "adm"}">chlbus.${item.perm}</span>
          <span class="copy-badge">${lang === "zh" ? "複製" : "Copy"}</span>
        </div>
      </div>
    `).join("");
    root.querySelectorAll(".cmd-row").forEach(row => {
      row.addEventListener("click", () => copyText(row.dataset.copy));
    });
  }

  function renderConfig() {
    document.getElementById("configTableBody").innerHTML = CONFIG_ROWS.map(([k, d, desc]) => `
      <tr>
        <td><code>${k}</code></td>
        <td><code>${d}</code></td>
        <td>${desc[lang]}</td>
      </tr>
    `).join("");
  }

  function renderFaq() {
    const root = document.getElementById("faqList");
    root.innerHTML = FAQS.map((f, idx) => `
      <div class="faq-item ${idx === 0 ? "open" : ""}">
        <button type="button" class="faq-q">
          <span>${f.q[lang]}</span>
          <span class="faq-arrow">▾</span>
        </button>
        <div class="faq-a">${f.a[lang]}</div>
      </div>
    `).join("");
    root.querySelectorAll(".faq-q").forEach(btn => {
      btn.addEventListener("click", () => btn.parentElement.classList.toggle("open"));
    });
  }

  function renderAll() {
    applyStaticLang();
    renderQuickStart();
    renderHotbar();
    renderLinkDiagram();
    renderCurveControls();
    drawCurveCanvas();
    renderGuis();
    renderLists();
    renderCmdFilters();
    renderCmds();
    renderConfig();
    renderFaq();
  }

  function toggleLang() {
    lang = lang === "zh" ? "en" : "zh";
    renderAll();
  }

  document.getElementById("langToggle").addEventListener("click", toggleLang);
  document.getElementById("langToggleMobile").addEventListener("click", toggleLang);

  document.getElementById("btnDirectMode").addEventListener("click", () => {
    linkMode = "direct";
    document.getElementById("btnDirectMode").classList.add("active");
    document.getElementById("btnBranchMode").classList.remove("active");
    renderLinkDiagram();
  });
  document.getElementById("btnBranchMode").addEventListener("click", () => {
    linkMode = "branch";
    document.getElementById("btnBranchMode").classList.add("active");
    document.getElementById("btnDirectMode").classList.remove("active");
    renderLinkDiagram();
  });

  document.getElementById("maxSpeedRange").addEventListener("input", drawCurveCanvas);
  document.getElementById("cmdSearch").addEventListener("input", renderCmds);

  document.querySelectorAll(".boss-state-btn").forEach(btn => {
    btn.addEventListener("click", () => {
      document.querySelectorAll(".boss-state-btn").forEach(b => b.classList.remove("active"));
      btn.classList.add("active");
      updateBossSim(btn.dataset.state);
    });
  });

  document.querySelectorAll(".inline-copy").forEach(el => {
    el.addEventListener("click", () => copyText(el.dataset.copy));
  });

  // Mobile sidebar drawer
  const sidebar = document.getElementById("sidebar");
  const backdrop = document.getElementById("backdrop");
  function closeDrawer() { sidebar.classList.remove("open"); backdrop.classList.remove("show"); }
  document.getElementById("menuToggle").addEventListener("click", () => {
    sidebar.classList.toggle("open");
    backdrop.classList.toggle("show");
  });
  backdrop.addEventListener("click", closeDrawer);
  document.querySelectorAll(".nav-link").forEach(link => link.addEventListener("click", closeDrawer));

  // Scroll spy
  const sections = [...document.querySelectorAll(".section-anchor")];
  const navLinks = [...document.querySelectorAll(".nav-link")];
  window.addEventListener("scroll", () => {
    let cur = sections[0]?.id;
    for (const sec of sections) {
      if (window.scrollY + 120 >= sec.offsetTop) {
        cur = sec.id;
      }
    }
    navLinks.forEach(a => a.classList.toggle("active", a.getAttribute("href") === `#${cur}`));
  }, { passive: true });

  renderAll();
})();
