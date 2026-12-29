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
    { zh: "用 [格 5] 指南針左上綠寶石，建立一條新路線", en: "Click emerald in Slot 5 Compass to create a route", cmd: "/chlbus route create 104 104 ORANGE" },
    { zh: "用 [格 1] 烈焰棒沿馬路右鍵放節點（要直線唔要 Switch 請保持竹子 DIRECT 模式）", en: "Place road nodes with Slot 1 Rod (keep Slot 2 Bamboo = DIRECT for no switch)", cmd: "" },
    { zh: "用 [格 4] 右鍵設巴士站並綁定告示牌；再用 [格 6] Line Brush 沿路右鍵綁線", en: "Mark stops & signs with Slot 4, then right-click stops with Slot 6 Line Brush", cmd: "" },
    { zh: "用 [格 7] 左鍵節點即時試車，完成後退出編輯！", en: "Left-click a node with Slot 7 to test-spawn, then exit edit mode!", cmd: "/chlbus edit off" }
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
      slot: 5, icon: "🎨", mat: "LIME_DYE", badge: "HOT",
      name: { zh: "Line Brush · 路線刷子（綁線 & 方向）", en: "Line Brush (Quick Binder)" },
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
      slot: 6, icon: "⚡", mat: "POWERED_RAIL", badge: "NEW",
      name: { zh: "Speed & Test Tool · 速度畫筆 & 試車", en: "Speed Brush & Test Tool" },
      rows: [
        { k: "Shift+右鍵節點", zh: "打開「⚡ 速度設定 UI」：預設 20–120 km/h、打數字、一鍵刷整段！", en: "Open Speed Editor GUI (presets, chat km/h, segment paint!)" },
        { k: "右鍵空氣", zh: "打開「速度畫筆選擇器」（揀定 100 km/h 即可沿路刷）", en: "Open Speed Brush Picker GUI" },
        { k: "右鍵節點", zh: "一鍵刷上目前 Speed Brush 速度（未揀就輪換預設）", en: "Paint active Speed Brush (or cycle presets)" },
        { k: "左鍵節點", zh: "即場於該節點試出一部 Brush 路線測試巴士", en: "Quick-spawn test bus here" },
        { k: "Shift+右鍵空氣", zh: "打開「選擇路線 & 方向面板」GUI", en: "Open Route & Direction Picker GUI" },
        { k: "Shift+左鍵任意", zh: "一鍵清除全服所有運行中巴士", en: "Despawn all active buses" }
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
    { cat: "player", perm: "use", cmd: "/chlbus bell", zh: "乘車時按落車鐘", en: "Ring stop bell while riding" },
    { cat: "player", perm: "use", cmd: "/transit info [line]", zh: "睇路線詳情同沿途站點", en: "View route details & stops" },
    { cat: "edit", perm: "admin", cmd: "/chlbus edit", zh: "進入 9 件套編輯模式", en: "Enter 9-tool Edit Mode" },
    { cat: "edit", perm: "admin", cmd: "/chlbus edit off", zh: "退出編輯模式", en: "Exit Edit Mode" },
    { cat: "edit", perm: "admin", cmd: "/chlbus studio", zh: "打開 Master Studio 總控台", en: "Open Master Studio GUI" },
    { cat: "switch", perm: "admin", cmd: "/chlbus node switch <id>", zh: "打開 Switch 分叉方向介面", en: "Open Switch Router GUI" },
    { cat: "switch", perm: "admin", cmd: "/chlbus node setnext <from> <to>", zh: "單線連接（唔要 Switch）", en: "Direct link (NO switch)" },
    { cat: "switch", perm: "admin", cmd: "/chlbus node clearbranch <id> <keep>", zh: "移除 Switch 還原單線", en: "Remove switch, keep 1 exit" },
    { cat: "switch", perm: "admin", cmd: "/chlbus node inspect [id]", zh: "打開節點 / 巴士站編輯介面", en: "Open Node Inspector GUI" },
    { cat: "switch", perm: "admin", cmd: "/chlbus node speed [id]", zh: "打開速度設定 / 速度畫筆 GUI", en: "Open Speed Editor / Brush GUI" },
    { cat: "switch", perm: "admin", cmd: "/chlbus node setspeed <id> <kmh|clear>", zh: "設定單點速度（clear = Default 50）", en: "Set/clear node speed limit" },
    { cat: "switch", perm: "admin", cmd: "/chlbus node setspeedrange <from> <to> <kmh|clear>", zh: "一鍵刷整段公路速度（支援 Undo）", en: "Paint speed across node range" },
    { cat: "route", perm: "admin", cmd: "/chlbus route setnumber <id> <num>", zh: "修改路線顯示編號（如 106→106X）", en: "Change route display number" },
    { cat: "route", perm: "admin", cmd: "/chlbus route rename <oldId> <newId>", zh: "安全重命名內部 ID（自動搬遷站點）", en: "Rename internal ID safely" },
    { cat: "route", perm: "admin", cmd: "/chlbus route setcompany <id> <comp|none>", zh: "綁定或解除巴士公司", en: "Bind/unbind bus company" },
    { cat: "route", perm: "admin", cmd: "/chlbus route edit <id>", zh: "打開路線編輯器 GUI", en: "Open Route Editor GUI" },
    { cat: "route", perm: "admin", cmd: "/chlbus route autobind <id> [var]", zh: "一鍵自動綁定該方向沿線站點", en: "Auto-bind stops along variant path" },
    { cat: "edit", perm: "admin", cmd: "/chlbus stop bindroute <id> <r> [var]", zh: "綁定指定方向落巴士站", en: "Bind specific route:variant to stop" },
    { cat: "edit", perm: "admin", cmd: "/chlbus stop unbindroute <id> <r> [var]", zh: "解綁指定方向或整條路線", en: "Unbind variant or route from stop" },
    { cat: "route", perm: "admin", cmd: "/chlbus variant create <r> <v> [name] [dir]", zh: "建立變體（outbound / inbound / circular）", en: "Create variant (outbound/inbound/circular)" },
    { cat: "route", perm: "admin", cmd: "/chlbus variant setdir <r> <v> <dir>", zh: "修改方向（outbound / inbound / circular）", en: "Set variant direction" },
    { cat: "route", perm: "admin", cmd: "/chlbus variant setdefault <r> <v>", zh: "設為該路線預設變體", en: "Set default variant" },
    { cat: "route", perm: "admin", cmd: "/chlbus variant delete <r> <v>", zh: "刪除變體（最少保留 1 個）", en: "Delete variant (keeps ≥1)" },
    { cat: "route", perm: "admin", cmd: "/chlbus variant setstart <r> <v> <nodeId>", zh: "設定該方向起點 START", en: "Set variant START node" },
    { cat: "route", perm: "admin", cmd: "/chlbus variant setterminal <r> <v> <nodeId>", zh: "設定該方向終點 TERMINAL", en: "Set variant TERMINAL node" },
    { cat: "route", perm: "admin", cmd: "/chlbus route setcurve <id> <curve>", zh: "設定加速曲線 (smooth2 等)", en: "Set acceleration curve" },
    { cat: "route", perm: "admin", cmd: "/chlbus route setexpress <id> <true|false>", zh: "開關特快模式", en: "Toggle Express Mode" },
    { cat: "route", perm: "admin", cmd: "/chlbus route setinterval <id> <sec|0>", zh: "設定自動發車間隔（秒）", en: "Set auto-dispatch interval" },
    { cat: "route", perm: "admin", cmd: "/chlbus spawn <route> here", zh: "喺身旁最近節點即刻發車", en: "Spawn bus nearby" },
    { cat: "edit", perm: "admin", cmd: "/chlbus stop hologram <id> <on|off>", zh: "開關浮動即時 ETA 全息牌", en: "Toggle ETA hologram" },
    { cat: "edit", perm: "admin", cmd: "/chlbus list", zh: "列出所有運行中巴士", en: "List active buses" },
    { cat: "edit", perm: "admin", cmd: "/chlbus despawnall", zh: "清除所有運行中巴士", en: "Despawn all buses" },
    { cat: "edit", perm: "admin", cmd: "/chlbus reload", zh: "重載設定檔", en: "Reload config & data" }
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
    { q: { zh: "點解 Shift + 右鍵以前會連跳兩次？", en: "Why did Shift + Right-Click toggle twice?" }, a: { zh: "Minecraft 有時會喺一幀內同時觸發兩次交互事件。v2.1.4 已加入 180ms + 250ms 防連觸冷卻，現在一定只切換一次！", en: "Minecraft can fire duplicate interact events in one click. v2.1.4 adds a 180ms/250ms debounce so it always switches cleanly once!" } },
    { q: { zh: "創造模式中鍵會食咗 Edit Mode 工具？", en: "Does Creative middle-click overwrite Edit Mode tools?" }, a: { zh: "v2.3.0 已徹底修復！攔截咗 Creative Pick Block 同 hotbar 點擊，並每 5 tick 自動檢查修復快捷欄 9 件套。", en: "Fixed in v2.3.0! Creative pick-block and hotbar overwrites are blocked and all 9 Studio slots auto-heal immediately." } },
    { q: { zh: "點樣用水晶自動整出木告示牌站牌？", en: "How do I generate a bus stop sign with the Amethyst Shard?" }, a: { zh: "喺 Node Inspector 撳頂部「🪧 Place Bus Stop Sign」，然後用 [格 4] 水晶右鍵任何牆面/地面/天花板，揀 12 款木頭紋理（含 Pale Oak、櫻花、竹子等）即刻自動生成並綁定！", en: "Click '🪧 Place Bus Stop Sign' in Node Inspector, then Right-Click any wall/floor/ceiling with Slot 4 Crystal to choose from 12 wood textures and auto-bind!" } },
    { q: { zh: "點解回程總站同去程首站係同一個站？點算？", en: "What if inbound terminus and outbound first stop are the same node?" }, a: { zh: "v2.2.0+ 已完美支援！站牌會自動過濾掉「只落客嘅終點方向」，只顯示可發車嘅方向按鈕，而且唔畀喺非循環線終點誤發車。", en: "Fully supported! Signs hide the alighting-only terminating direction and block reverse spawning at non-circular terminals." } },
    { q: { zh: "點樣換 Line Brush 嘅巴士路線同方向？", en: "How do I change the Line Brush route & direction?" }, a: { zh: "最簡單係拿住 [格 6] 青綠染料按 Shift + 右鍵打開選擇面板，直接點 104 [去程] / [回程] / [循環]；或者按 F 鍵輪換！", en: "Shift + Right-Click Slot 6 Line Brush to open the Route & Direction Picker GUI, or press F to cycle through every route/direction!" } },
    { q: { zh: "一般乘客會唔會入到編輯頁？", en: "Can normal passengers open edit pages?" }, a: { zh: "絕對唔會！巴士站告示牌對一般玩家 100% 唯讀，只能發車上車。", en: "No! Stop signs are 100% passenger-only for regular players." } },
    { q: { zh: "升級後舊路線資料仲喺唔喺度？", en: "Are my existing routes safe?" }, a: { zh: "100% 保留兼容，唔需要重做任何路線。", en: "100% preserved and backward-compatible." } }
  ];

  const CFG = [
    ["accel-curve", '"SMOOTH2"', { zh: "預設加速曲線", en: "Default accel curve" }],
    ["brake-curve", '"SMOOTH2"', { zh: "預設煞車曲線", en: "Default brake curve" }],
    ["acceleration-kmh-per-second", "14.0", { zh: "加速速率 (km/h/s)", en: "Acceleration rate" }],
    ["braking-kmh-per-second", "18.0", { zh: "煞車速率 (km/h/s)", en: "Braking rate" }],
    ["comfort-brake-mps2", "2.2", { zh: "前瞻式舒適煞車 (m/s²)", en: "Look-ahead braking" }],
    ["lookahead-distance-blocks", "250.0", { zh: "預判距離 (格)", en: "Look-ahead distance" }],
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
      { id: "edit", zh: "編輯", en: "Edit" },
      { id: "switch", zh: "分叉 & 節點", en: "Switch/Node" },
      { id: "route", zh: "路線", en: "Route" }
    ];
    document.getElementById("cmdCats").innerHTML = cats.map(c =>
      `<button type="button" class="chip-btn ${c.id === cmdCat ? "active" : ""}" data-cat="${c.id}">${c[lang]}</button>`
    ).join("");
    document.querySelectorAll("#cmdCats .chip-btn").forEach(b => b.addEventListener("click", () => {
      cmdCat = b.dataset.cat; renderCmds();
    }));

    const q = document.getElementById("cmdSearch").value.trim().toLowerCase();
    const list = COMMANDS.filter(c => (cmdCat === "all" || c.cat === cmdCat) && (!q || c.cmd.toLowerCase().includes(q) || c.zh.toLowerCase().includes(q) || c.en.toLowerCase().includes(q)));
    document.getElementById("cmdList").innerHTML = list.map(c => `
      <div class="cmd-card" data-copy="${c.cmd}">
        <div><div class="cmd-code">${c.cmd}</div><div class="cmd-desc">${c[lang]}</div></div>
        <span class="perm-pill ${c.perm}">${c.perm === "use" ? (lang === "zh" ? "所有人" : "All") : "OP"}</span>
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
            <h3>設定去程 (Outbound) 起終點 & 綁站</h3>
            <p>拎 [格 6] Line Brush → Shift+右鍵揀好 <strong>104 [去程]</strong>。沿去程方向：<strong>左鍵</strong>起點站設 START、<strong>Shift+左鍵</strong>終點站設 TERMINAL、<strong>右鍵</strong>去程沿途站綁定（或者用 Auto-Bind 一鍵綁晒去程！）。</p>
            <code class="copy-pill" data-copy="/chlbus route autobind 104 main">/chlbus route autobind 104 main</code>
          </div>
        </div>
        <div class="step-item">
          <div class="step-badge">8</div>
          <div>
            <h3>按 Shift + F 秒切／自動建立回程 (Inbound) 再綁回程站</h3>
            <p>手持 [格 6] 按 <strong>Shift + F</strong> 秒切去 <strong>104 [回程]</strong>（未有會自動建立！）。再喺回程起點左鍵設 START、回程終點（就算同去程首站係同一個 Node 都冇問題！）Shift+左鍵設 TERMINAL，最後綁定回程沿途站：</p>
            <code class="copy-pill" data-copy="/chlbus route autobind 104 inbound">/chlbus route autobind 104 inbound</code>
            <p class="small-note">※ v2.3.2 逐方向獨立綁定：去程站只顯示／停去程，回程站只顯示／停回程（Express Mode 關閉都一樣飛站！），共用總站會自動隱藏純落客終點方向。</p>
          </div>
        </div>
      ` : `
        <div class="step-item">
          <div class="step-badge">7</div>
          <div>
            <h3>Set Outbound Start/Terminal & Bind Stops</h3>
            <p>Hold Slot 6 Line Brush → Shift+Right-Click to pick <strong>104 [Outbound]</strong>. <strong>Left-Click</strong> origin for START, <strong>Shift+Left-Click</strong> end for TERMINAL, and <strong>Right-Click</strong> outbound stops (or auto-bind all outbound stops at once!):</p>
            <code class="copy-pill" data-copy="/chlbus route autobind 104 main">/chlbus route autobind 104 main</code>
          </div>
        </div>
        <div class="step-item">
          <div class="step-badge">8</div>
          <div>
            <h3>Press Shift + F for Inbound & Bind Return Stops</h3>
            <p>Hold Slot 6 and press <strong>Shift + F</strong> to switch to (or auto-create!) <strong>104 [Inbound]</strong>. Set its START & TERMINAL (shared terminus where inbound terminal == outbound start is fully supported!), then bind return stops:</p>
            <code class="copy-pill" data-copy="/chlbus route autobind 104 inbound">/chlbus route autobind 104 inbound</code>
            <p class="small-note">※ v2.3.2 binds per-direction: outbound stops show & stop ONLY outbound; inbound stops show & stop ONLY inbound (even when Express Mode is OFF!).</p>
          </div>
        </div>
      `;
    } else {
      modeBox.innerHTML = lang === "zh" ? `
        <div class="step-item">
          <div class="step-badge">7</div>
          <div>
            <h3>建立循環線 (Circular) 變體並首尾連成一圈</h3>
            <p>喺路線工作台頂部按「➕ Circular 循環」（或喺 Brush Picker 頂部一鍵新增）。確保最後一個節點用 [格 2] 竹子連返去起點站節點！</p>
            <code class="copy-pill" data-copy="/chlbus variant create 104 circular Circular circular">/chlbus variant create 104 circular Circular circular</code>
          </div>
        </div>
        <div class="step-item">
          <div class="step-badge">8</div>
          <div>
            <h3>設起點／終點 & Auto-Bind 繞圈全線站點</h3>
            <p>用 [格 6] Line Brush 揀 <strong>104 [循環]</strong>：對起點站按 <strong>左鍵設 START</strong>，如果想繞完 1 圈返原站收車，就對<strong>同一個站按 Shift+左鍵設 TERMINAL</strong>（想無限循環就唔設終點 / 維持 -1）。最後一鍵綁定全圈站點：</p>
            <code class="copy-pill" data-copy="/chlbus route autobind 104 circular">/chlbus route autobind 104 circular</code>
          </div>
        </div>
      ` : `
        <div class="step-item">
          <div class="step-badge">7</div>
          <div>
            <h3>Create a Circular Variant & Close the Loop</h3>
            <p>Click '➕ Circular' at the top of Route Workstation (or Brush Picker). Make sure the last road node links back to the first stop node using Slot 2 Bamboo!</p>
            <code class="copy-pill" data-copy="/chlbus variant create 104 circular Circular circular">/chlbus variant create 104 circular Circular circular</code>
          </div>
        </div>
        <div class="step-item">
          <div class="step-badge">8</div>
          <div>
            <h3>Set Start/Terminal & Auto-Bind Loop Stops</h3>
            <p>With Slot 6 Line Brush on <strong>104 [Circular]</strong>: <strong>Left-Click</strong> origin for START. For a 1-lap loop ending back at origin, <strong>Shift+Left-Click the SAME node</strong> for TERMINAL (or leave TERMINAL = -1 for continuous looping). Then auto-bind:</p>
            <code class="copy-pill" data-copy="/chlbus route autobind 104 circular">/chlbus route autobind 104 circular</code>
          </div>
        </div>
      `;
    }

    const chk = document.getElementById("createChecklist");
    if (chk) {
      const items = lang === "zh" ? [
        "已建立路線同設定好目的地（唔好留空 Terminal）",
        "所有彎位節點係單線 DIRECT（冇意外整到 Switch）",
        "每個方向都有設啱 START 同 TERMINAL 節點",
        "每個站牌只綁定經過嗰一邊嘅方向（唔好亂塞去程+回程）",
        "/chlbus validate <routeId> 顯示 ✅ Healthy 同試車順利到站！"
      ] : [
        "Route created with proper destination text set on each direction",
        "Straight/curved road segments use DIRECT links (no accidental Switches)",
        "START and TERMINAL nodes are set for every direction",
        "Each stop sign is bound ONLY to the direction serving that side",
        "/chlbus validate <routeId> reports ✅ Healthy and test bus runs smoothly!"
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
