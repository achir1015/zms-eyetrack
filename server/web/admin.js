// 資料助秘眼動追蹤管理伺服器 — 管理網頁（帳號與權限、使用紀錄、眼動校正、注視熱點、使用報表、頭盔裝置、單位設定、操作紀錄）
"use strict";
const S = { key: "", token: "", me: null, meta: null, tab: "home", hello: null };
const $ = (s, el = document) => el.querySelector(s);
const esc = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));

(function init() {
  const q = new URLSearchParams(location.search);
  if (q.get("k")) { sessionStorage.setItem("vrs_k", q.get("k")); history.replaceState(null, "", location.pathname); }
  S.key = sessionStorage.getItem("vrs_k") || "";
  S.token = localStorage.getItem("vrs_t") || "";
  $("#btnOut").onclick = logout;
  boot();
})();

async function api(path, body) {
  const h = { "Content-Type": "application/json" };
  if (S.key) h["X-Key"] = S.key;
  if (S.token) h["X-Token"] = S.token;
  const r = await fetch(path, body === undefined ? { headers: h } : { method: "POST", headers: h, body: JSON.stringify(body) });
  const j = await r.json().catch(() => ({ error: "伺服器沒有回應" }));
  if (!r.ok) throw new Error(j.error || "錯誤 " + r.status);
  return j;
}

function toast(msg, err) {
  const t = $("#toast");
  t.textContent = msg; t.className = "show" + (err ? " err" : "");
  clearTimeout(t._h); t._h = setTimeout(() => (t.className = ""), err ? 5000 : 2600);
}

async function boot() {
  try {
    S.hello = await api("/api/hello");
  } catch (e) { $("#main").innerHTML = `<div class="card">${esc(e.message)}</div>`; return; }
  const h = S.hello;
  $("#foot").textContent = `${h.app} ${h.version}　${h.credit}`;
  if (!h.ready) {
    $("#main").innerHTML = `<div class="card"><h3>${h.error ? "資料庫無法啟動" : "資料庫啟動中…"}</h3><p class="muted">${esc(h.error || "第一次使用要建立資料庫，大約 10～30 秒。")}</p></div>`;
    if (!h.error) setTimeout(boot, 1500);
    return;
  }
  $("#company").textContent = h.company;
  S.meta = await api("/api/meta");
  if (h.need_setup && S.key) return setup();
  try {
    const m = await api("/api/me");
    S.me = m.user;
  } catch { S.me = null; }
  if (!S.me) return loginForm();
  $("#who").textContent = S.me.local ? "本機管理員（伺服器電腦）" : `${S.me.name}（${S.me.role_name || ""}）`;
  $("#btnOut").hidden = !!S.me.local;
  nav();
}

function can(func, lvl = 1) { return S.me && (S.me.local || (S.me.perms[func] || 0) >= lvl); }

function nav() {
  const tabs = [["home", "總覽"], ["calib", "👁 眼動校正"], ["heat", "🔥 注視熱點"], ["users", "帳號與權限", "USER", 2], ["records", "使用紀錄"], ["report", "使用報表", "REPT", 1],
    ["devices", "頭盔裝置", "USER", 2], ["company", "單位設定", "USER", 2], ["audit", "操作紀錄", "USER", 2], ["own", "我的密碼"]];
  $("#nav").innerHTML = "";
  for (const [id, name, f, l] of tabs) {
    if (f && !can(f, l)) continue;
    if (id === "own" && S.me.local) continue;
    const b = document.createElement("button");
    b.textContent = name; b.className = S.tab === id ? "on" : "";
    b.onclick = () => {
      S.tab = id; nav();
    };
    $("#nav").appendChild(b);
  }
  ({ home, calib, heat, users, records, report, devices, company, audit, own })[S.tab]().catch((e) => toast(e.message, true));
}

// ------------------------------------------------------------ 第一次使用、登入
function setup() {
  $("#main").innerHTML = `<div class="card login" style="max-width:620px">
    <h2>歡迎使用！先建立您的管理員帳號</h2>
    <p class="muted">資料庫已自動建立，裡面有「虛擬測試用範例帳號」（示範管理員、指導員、使用者，網頁密碼 demo123、頭盔 PIN 碼 1234，含範例校正與熱點），可以先拿來練習。正式使用請建立自己的管理員帳號。</p>
    <div class="row"><label class="f" style="flex:1">機構名稱<input id="sCo" value="${esc(S.hello.company)}"></label></div>
    <div class="row"><label class="f">帳號（英文數字）<input id="sUid" value="admin"></label><label class="f" style="flex:1">姓名<input id="sName" placeholder="例如 吳主任"></label></div>
    <div class="row"><label class="f">網頁密碼<input id="sPw" type="text" class="pw" autocomplete="off" spellcheck="false"></label><label class="f">頭盔 PIN 碼（4～6 位數字）<input id="sPin" inputmode="numeric" maxlength="6"></label></div>
    <button id="sGo">建立並開始使用</button></div>`;
  $("#sGo").onclick = async () => {
    try {
      await api("/api/setup", { company: $("#sCo").value, uid: $("#sUid").value, name: $("#sName").value || $("#sUid").value, pw: $("#sPw").value, pin: $("#sPin").value });
      toast("管理員帳號已建立"); boot();
    } catch (e) { toast(e.message, true); }
  };
}

function loginForm() {
  $("#nav").innerHTML = ""; $("#who").textContent = ""; $("#btnOut").hidden = true;
  $("#main").innerHTML = `<div class="card login"><h2>登入管理網頁</h2>
    <p class="muted">請用有「使用報表」或「帳號管理」權限的帳號登入。使用者也可以登入看自己的成績。</p>
    <div class="row"><label class="f" style="flex:1">帳號<input id="lUid" autocomplete="username"></label></div>
    <div class="row"><label class="f" style="flex:1">密碼<input id="lPw" type="text" class="pw" autocomplete="off" spellcheck="false"></label></div>
    <button id="lGo">登入</button></div>`;
  const go = async () => {
    try {
      const r = await api("/api/login", { uid: $("#lUid").value, pw: $("#lPw").value });
      S.token = r.token; localStorage.setItem("vrs_t", r.token); S.tab = "home"; boot();
    } catch (e) { toast(e.message, true); }
  };
  $("#lGo").onclick = go;
  $("#lPw").onkeydown = (e) => e.key === "Enter" && go();
}

async function logout() {
  try { await api("/api/logout", {}); } catch { /* 已失效 */ }
  S.token = ""; localStorage.removeItem("vrs_t"); boot();
}

// ------------------------------------------------------------ 總覽
async function home() {
  const h = S.hello;
  let stats = "";
  if (can("REPT")) {
    const s = await api("/api/stats");
    stats = `<div class="grid" style="margin-bottom:16px">
      <div class="stat">啟用帳號<b>${s.users}</b></div><div class="stat">使用紀錄<b>${s.records}</b></div>
      <div class="stat">眼動校正<b>${s.calibs}</b></div><div class="stat">注視熱點<b>${s.gazes}</b></div><div class="stat">今天完成<b>${s.today}</b></div><div class="stat">頭盔裝置<b>${s.devices}</b><span class="muted">目前連線 ${s.online} 台</span></div></div>`;
  }
  $("#main").innerHTML = `<h2>總覽</h2>${stats}
    <div class="card"><h3>Quest Pro 怎麼連到這台電腦</h3>
      <ol><li>Quest Pro 和這台電腦連到<b>同一個 Wi-Fi／區網</b>。</li>
      <li>這個管理視窗保持開著（可以縮小）。第一次開啟時若 Windows 防火牆詢問，請按「允許」（私人網路）。</li>
      <li>戴上 Quest Pro 開啟「眼動追蹤」，在左側分頁列點「👤 帳號」（或主畫面的「帳號登入」），會自動找到伺服器；點自己的名字、用數字鍵盤輸入 PIN 碼即可登入。</li>
      <li>找不到時可手動輸入這台電腦的位址：</li></ol>
      <p class="ips">${h.ips.map((ip) => `<code>${esc(ip)}:${h.port}</code>`).join(" ") || "（目前沒有區網位址）"}</p>
      <p class="muted">沒有網路時 頭盔端也能用：成績先存在頭戴裝置裡，下次連上伺服器自動補傳。</p></div>
    <div class="card"><h3>資料庫</h3><p>MariaDB ${esc(h.db.host)}:${h.db.port}／資料庫 ${esc(h.db.database)}（程式開啟時自動啟動、關閉時自動停止）</p>
      ${can("USER", 2) ? `<button id="bBk">立即備份資料庫</button> <button class="warm" id="bDemo">建立範例帳號與紀錄</button> <button class="gray" id="bDemoX">清除範例資料</button>` : ""}</div>`;
  if (can("USER", 2)) {
    $("#bBk").onclick = async () => { try { const r = await api("/api/admin/backup", {}); toast("已備份到 " + r.file); } catch (e) { toast(e.message, true); } };
    $("#bDemo").onclick = async () => { try { toast((await api("/api/admin/demo", { action: "seed" })).message); } catch (e) { toast(e.message, true); } };
    $("#bDemoX").onclick = async () => {
      if (!confirm("清除所有範例帳號（demo_ 開頭與訪客）與範例使用紀錄？自己建立的帳號與成績不受影響。")) return;
      try { toast((await api("/api/admin/demo", { action: "remove" })).message); } catch (e) { toast(e.message, true); }
    };
  }
}

// ------------------------------------------------------------ 帳號與權限
async function users() {
  const { users } = await api("/api/admin/users");
  const lv = (n) => ["—", "使用", "維護"][n] || "—";
  $("#main").innerHTML = `<h2>帳號與權限</h2>
    <div class="row"><button id="bNew">＋ 新增帳號</button><span class="muted">頭盔裡用「點名字＋PIN 碼」登入；管理網頁用帳號＋密碼登入。</span></div>
    <div class="card" style="overflow:auto"><table><thead><tr><th>帳號</th><th>姓名</th><th>角色</th><th>單位</th><th>狀態</th><th>紀錄</th><th>最近登入</th><th></th></tr></thead><tbody>
    ${users.map((u) => `<tr><td>${esc(u.uid)}</td><td>${esc(u.name)}</td><td>${esc(u.role_name)}</td><td>${esc(u.dept)}</td>
      <td>${u.active ? "" : '<span class="tag off">停用</span>'} ${u.demo ? '<span class="tag demo">範例</span>' : ""} ${u.has_pin ? "" : '<span class="tag off">無 PIN</span>'}</td>
      <td>${u.records}</td><td class="muted">${esc(u.last_login || "")}</td>
      <td><button class="small" data-e="${esc(u.uid)}">修改</button></td></tr>`).join("")}</tbody></table></div>
    <div class="card"><h3>功能權限一覽</h3><div style="overflow:auto"><table class="perm"><thead><tr><th>帳號</th>${S.meta.funcs.map((f) => `<th title="${esc(f.desc)}">${esc(f.name)}</th>`).join("")}</tr></thead>
    <tbody>${users.map((u) => `<tr><td>${esc(u.name)}</td>${S.meta.funcs.map((f) => `<td>${lv(u.perms[f.code])}</td>`).join("")}</tr>`).join("")}</tbody></table></div></div>`;
  $("#bNew").onclick = () => editUser(null);
  document.querySelectorAll("[data-e]").forEach((b) => (b.onclick = () => editUser(users.find((u) => u.uid === b.dataset.e))));
}

function editUser(u) {
  const isNew = !u;
  u = u || { uid: "", name: "", role: "student", dept: "", active: 1, perms: { ...S.meta.roles.student.perms } };
  const d = document.createElement("dialog");
  const roleOpts = Object.entries(S.meta.roles).map(([k, r]) => `<option value="${k}" ${k === u.role ? "selected" : ""}>${r.name}</option>`).join("");
  d.innerHTML = `<div class="hd">${isNew ? "新增帳號" : "修改帳號 " + esc(u.uid)}</div><div class="bd">
    <div class="row"><label class="f">帳號<input id="eUid" value="${esc(u.uid)}" ${isNew ? "" : "disabled"}></label>
      <label class="f" style="flex:1">姓名<input id="eName" value="${esc(u.name)}"></label>
      <label class="f">單位／單位<input id="eDept" value="${esc(u.dept)}"></label></div>
    <div class="row"><label class="f">角色範本<select id="eRole">${roleOpts}</select></label>
      <label class="f">網頁密碼${isNew ? "（空白＝同 PIN 碼）" : "（空白＝不變）"}<input id="ePw" type="text" class="pw" autocomplete="off" spellcheck="false"></label>
      <label class="f">頭盔 PIN 碼${isNew ? "（空白＝1234）" : "（空白＝不變）"}<input id="ePin" inputmode="numeric" maxlength="6"></label>
      <label class="f">狀態<select id="eAct"><option value="1">啟用</option><option value="0" ${u.active ? "" : "selected"}>停用</option></select></label></div>
    <h3>功能權限 <span class="muted" style="font-size:14px">（換角色範本會套用預設值，之後可逐項調整）</span></h3>
    <table class="perm"><thead><tr><th>功能</th><th>無</th><th>使用</th><th>維護</th></tr></thead><tbody>
    ${S.meta.funcs.map((f) => `<tr><td>${esc(f.name)}<br><span class="muted" style="font-size:13px">${esc(f.desc)}</span></td>${[0, 1, 2].map((l) => `<td><input type="radio" name="p_${f.code}" value="${l}" ${+u.perms[f.code] === l ? "checked" : ""}></td>`).join("")}</tr>`).join("")}
    </tbody></table></div>
    <div class="ft">${isNew ? "" : '<button class="bad" id="eDel" style="margin-right:auto">刪除帳號</button>'}<button class="gray" id="eNo">取消</button><button id="eOk">儲存</button></div>`;
  document.body.appendChild(d); d.showModal();
  const setPerms = (p) => S.meta.funcs.forEach((f) => (d.querySelector(`[name=p_${f.code}][value="${p[f.code] || 0}"]`).checked = true));
  $("#eRole", d).onchange = () => setPerms(S.meta.roles[$("#eRole", d).value].perms);
  $("#eNo", d).onclick = () => d.remove();
  if (!isNew) $("#eDel", d).onclick = async () => {
    if (!confirm(`刪除帳號 ${u.uid}？（有使用紀錄的帳號請改成「停用」）`)) return;
    try { await api("/api/admin/user/delete", { uid: u.uid }); d.remove(); toast("已刪除"); users(); } catch (e) { toast(e.message, true); }
  };
  $("#eOk", d).onclick = async () => {
    const perms = {};
    S.meta.funcs.forEach((f) => (perms[f.code] = +d.querySelector(`[name=p_${f.code}]:checked`).value));
    try {
      await api("/api/admin/user", { is_new: isNew, uid: $("#eUid", d).value.trim(), name: $("#eName", d).value, dept: $("#eDept", d).value,
        role: $("#eRole", d).value, pw: $("#ePw", d).value, pin: $("#ePin", d).value, active: $("#eAct", d).value === "1", perms });
      d.remove(); toast("已儲存"); users();
    } catch (e) { toast(e.message, true); }
  };
}

// ------------------------------------------------------------ 使用紀錄
const KINDS = { practice: "注視練習", calib: "眼動校正", heat: "注視熱點", demo: "控制元件", game: "遊戲" };

async function records() {
  const all = can("REPT");
  let opts = "";
  if (all) {
    const r = await api("/api/report");
    opts = `<label class="f">使用者<select id="fUid"><option value="">全部</option>${r.rows.map((x) => `<option value="${esc(x.uid)}">${esc(x.name)}</option>`).join("")}</select></label>`;
  }
  $("#main").innerHTML = `<h2>使用紀錄</h2><div class="row">${opts}
    <label class="f">類別<select id="fKind"><option value="">全部</option>${Object.entries(KINDS).map(([k, v]) => `<option value="${k}">${v}</option>`).join("")}</select></label>
    <label class="f">從<input type="date" id="fFrom"></label><label class="f">到<input type="date" id="fTo"></label>
    <button id="fGo">查詢</button>${can("REPT", 2) ? '<a class="btn warm" id="fCsv">匯出 CSV（Excel）</a>' : ""}</div><div id="recs" class="card"></div>`;
  const load = async () => {
    const p = new URLSearchParams({ uid: all ? $("#fUid").value : S.me.uid || "", kind: $("#fKind").value, from: $("#fFrom").value, to: $("#fTo").value });
    const { records: rs } = await api("/api/records?" + p);
    const ps = S.hello.pass_score || 60;
    $("#recs").innerHTML = rs.length ? `<table><thead><tr><th>完成時間</th><th>使用者</th><th>單位</th><th>類別</th><th>項目</th><th>成績</th><th>裝置</th>${can("REPT", 2) ? "<th></th>" : ""}</tr></thead><tbody>
      ${rs.map((r) => { const pct = r.total ? Math.round((r.score * 100) / r.total) : 0;
        return `<tr><td>${esc(r.at)}</td><td>${esc(r.name || r.uid)}</td><td>${esc(r.dept || "")}</td><td>${esc(KINDS[r.kind] || r.kind)}</td><td>${esc(r.item)}</td>
        <td class="${pct >= ps ? "pass" : "fail"}">${r.score}／${r.total}（${pct}%）</td><td class="muted">${esc(r.device || "")}</td>
        ${can("REPT", 2) ? `<td><button class="small gray" data-d="${r.id}">刪除</button></td>` : ""}</tr>`; }).join("")}</tbody></table>
      <p class="muted">共 ${rs.length} 筆（最多顯示 500 筆）</p>` : '<p class="muted">沒有紀錄。</p>';
    document.querySelectorAll("[data-d]").forEach((b) => (b.onclick = async () => {
      if (!confirm("刪除這筆使用紀錄？")) return;
      try { await api("/api/admin/record/delete", { id: +b.dataset.d }); load(); } catch (e) { toast(e.message, true); }
    }));
  };
  $("#fGo").onclick = () => load().catch((e) => toast(e.message, true));
  if ($("#fCsv")) $("#fCsv").onclick = async () => {
    try {
      const h = {}; if (S.key) h["X-Key"] = S.key; if (S.token) h["X-Token"] = S.token;
      const r = await fetch("/api/admin/export.csv", { headers: h });
      if (!r.ok) throw new Error((await r.json()).error);
      const a = document.createElement("a"); a.href = URL.createObjectURL(await r.blob());
      a.download = `眼動使用紀錄_${new Date().toISOString().slice(0, 10)}.csv`; a.click();
    } catch (e) { toast(e.message, true); }
  };
  await load();
}

async function report() {
  const r = await api("/api/report");
  $("#main").innerHTML = `<h2>使用報表</h2><div class="card" style="overflow:auto"><table><thead><tr><th>使用者</th><th>單位</th><th>筆數</th><th>平均得分率</th><th></th><th>及格（≥${r.pass_score}%）</th><th>最近一次</th></tr></thead><tbody>
    ${r.rows.map((x) => `<tr><td>${esc(x.name)} <span class="muted">${esc(x.uid)}</span></td><td>${esc(x.dept)}</td><td>${x.n}</td>
      <td class="${x.n ? (x.avg >= r.pass_score ? "pass" : "fail") : "muted"}">${x.n ? x.avg + "%" : "—"}</td><td><div class="bar"><i style="width:${x.avg}%"></i></div></td>
      <td>${x.passed}／${x.n}</td><td class="muted">${esc(x.last_at || "")}</td></tr>`).join("")}</tbody></table></div>`;
}

// ------------------------------------------------------------ 裝置、單位、紀錄、密碼
async function devices() {
  const { devices } = await api("/api/admin/devices");
  $("#main").innerHTML = `<h2>頭盔裝置</h2><p class="muted">Quest Pro 或電腦版第一次登入時自動登記。可改名（例如「Quest Pro 1 號機」）或停用連線。</p>
    <div class="card" style="overflow:auto"><table><thead><tr><th>名稱</th><th>平台</th><th>版本</th><th>位址</th><th>最近使用者</th><th>最近連線</th><th>允許</th><th></th></tr></thead><tbody>
    ${devices.map((d) => `<tr><td><input value="${esc(d.name)}" data-n="${esc(d.device_id)}"></td><td>${esc(d.platform)}</td><td>${esc(d.version)}</td><td>${esc(d.ip)}</td>
      <td>${esc(d.uname || d.uid)}</td><td class="muted">${esc(d.last_seen || "")}</td><td><input type="checkbox" data-a="${esc(d.device_id)}" ${d.allowed ? "checked" : ""}></td>
      <td><button class="small" data-s="${esc(d.device_id)}">儲存</button></td></tr>`).join("") || '<tr><td colspan="8" class="muted">還沒有裝置連線過。</td></tr>'}</tbody></table></div>`;
  document.querySelectorAll("[data-s]").forEach((b) => (b.onclick = async () => {
    const id = b.dataset.s;
    try {
      await api("/api/admin/device", { device_id: id, name: document.querySelector(`[data-n="${id}"]`).value, allowed: document.querySelector(`[data-a="${id}"]`).checked });
      toast("已儲存");
    } catch (e) { toast(e.message, true); }
  }));
}

async function company() {
  const { company: c } = await api("/api/admin/company");
  $("#main").innerHTML = `<h2>單位設定</h2><div class="card">
    <div class="row"><label class="f" style="flex:1">機構名稱（頭盔畫面與報表顯示）<input id="cName" value="${esc(c.name)}"></label></div>
    <div class="row"><label class="f">電話<input id="cPhone" value="${esc(c.phone)}"></label><label class="f">聯絡人<input id="cContact" value="${esc(c.contact)}"></label>
      <label class="f" style="flex:1">地址<input id="cAddr" value="${esc(c.address)}"></label></div>
    <div class="row"><label class="f">及格分數（%）<input id="cPass" type="number" min="1" max="100" value="${c.pass_score}"></label>
      <label class="f">頭盔登入畫面<select id="cShow"><option value="1">顯示帳號清單（點名字＋PIN 碼）</option><option value="0" ${c.show_users ? "" : "selected"}>不顯示（只能用電腦版登入）</option></select></label></div>
    <button id="cSave">儲存</button></div>`;
  $("#cSave").onclick = async () => {
    try {
      await api("/api/admin/company", { name: $("#cName").value, phone: $("#cPhone").value, contact: $("#cContact").value, address: $("#cAddr").value,
        pass_score: +$("#cPass").value, show_users: $("#cShow").value === "1" });
      toast("已儲存"); boot();
    } catch (e) { toast(e.message, true); }
  };
}

async function audit() {
  const { log } = await api("/api/admin/audit");
  $("#main").innerHTML = `<h2>操作紀錄</h2><div class="card" style="overflow:auto"><table><thead><tr><th>時間</th><th>使用者</th><th>動作</th><th>對象</th><th>內容</th></tr></thead><tbody>
    ${log.map((l) => `<tr><td class="muted">${esc(l.at)}</td><td>${esc(l.uid)}</td><td>${esc(l.action)}</td><td>${esc(l.target)}</td><td>${esc(l.detail)}</td></tr>`).join("")}</tbody></table></div>`;
}

async function own() {
  $("#main").innerHTML = `<h2>我的密碼與 PIN 碼</h2><div class="card login" style="margin:0;max-width:520px">
    <div class="row"><label class="f" style="flex:1">目前密碼<input id="oOld" type="text" class="pw" autocomplete="off" spellcheck="false"></label></div>
    <div class="row"><label class="f">新密碼（空白＝不變）<input id="oPw" type="text" class="pw" autocomplete="off" spellcheck="false"></label><label class="f">新 頭盔 PIN 碼（空白＝不變）<input id="oPin" inputmode="numeric" maxlength="6"></label></div>
    <button id="oGo">儲存</button></div>`;
  $("#oGo").onclick = async () => {
    try { await api("/api/own", { old: $("#oOld").value, pw: $("#oPw").value, pin: $("#oPin").value }); toast("已更新"); } catch (e) { toast(e.message, true); }
  };
}

// ------------------------------------------------------------ 眼動校正
const SRC = { eyes: "真實眼動", head: "頭部方向", mouse: "滑鼠", sim: "模擬", tobii: "Tobii 眼動儀" };
async function userPicker(func) {
  if (!(can(func, 2) || can("REPT"))) return "";
  const r = await api("/api/report").catch(() => ({ rows: [] }));
  return `<label class="f">使用者<select id="fUid"><option value="">全部</option>${r.rows.map((x) => `<option value="${esc(x.uid)}">${esc(x.name)}</option>`).join("")}</select></label>`;
}
async function calib() {
  $("#main").innerHTML = `<h2>眼動校正紀錄</h2><p class="muted">頭盔裡打開「眼動校正」App，依序注視 9 個點；平均誤差（度）越小越準。一般 Quest Pro 約 1～2 度。</p>
    <div class="row">${await userPicker("CALIB")}<button id="fGo">查詢</button></div><div id="list" class="card"></div>`;
  const load = async () => {
    const uid = $("#fUid") ? $("#fUid").value : "";
    const { rows } = await api("/api/calib?" + new URLSearchParams({ uid }));
    $("#list").innerHTML = rows.length ? `<table><thead><tr><th>時間</th><th>使用者</th><th>單位</th><th>點數</th><th>平均誤差</th><th></th><th>最大誤差</th><th>來源</th><th>裝置</th></tr></thead><tbody>
      ${rows.map((r) => `<tr><td>${esc(r.at)}</td><td>${esc(r.name || r.uid)}</td><td>${esc(r.dept || "")}</td><td>${r.points}</td>
        <td class="${r.err_deg <= 2 ? "pass" : "fail"}">${(+r.err_deg).toFixed(2)}°</td><td><div class="bar"><i style="width:${Math.max(4, 100 - r.err_deg * 25)}%"></i></div></td>
        <td>${(+r.max_deg).toFixed(2)}°</td><td>${esc(SRC[r.source] || r.source)}</td><td class="muted">${esc(r.device || "")}</td></tr>`).join("")}</tbody></table>
      <p class="muted">共 ${rows.length} 筆。綠色＝平均誤差 2 度以內。</p>` : '<p class="muted">沒有校正紀錄。</p>';
  };
  $("#fGo").onclick = () => load().catch((e) => toast(e.message, true));
  await load();
}

// ------------------------------------------------------------ 注視熱點
async function heat() {
  $("#main").innerHTML = `<h2>注視熱點</h2><p class="muted">頭盔裡打開「注視熱點」App 看一張範例圖片 12 秒，就會記錄眼睛看過的位置。點一筆紀錄可看熱點圖與注視路徑。</p>
    <div class="row">${await userPicker("HEAT")}<button id="fGo">查詢</button></div>
    <div class="grid2"><div id="list" class="card" style="overflow:auto;max-height:70vh"></div>
    <div class="card"><canvas id="hm" width="800" height="500" style="width:100%;background:#20262b;border-radius:10px"></canvas>
    <div class="row"><label><input type="checkbox" id="hPath" checked> 顯示注視路徑</label><span id="hInfo" class="muted"></span></div></div></div>`;
  let cur = null;
  const draw = () => {
    const c = $("#hm"), g = c.getContext("2d"), W = c.width, H = c.height;
    g.fillStyle = "#20262b"; g.fillRect(0, 0, W, H);
    g.strokeStyle = "rgba(255,255,255,.08)";
    for (let x = 0; x <= W; x += 80) { g.beginPath(); g.moveTo(x, 0); g.lineTo(x, H); g.stroke(); }
    for (let y = 0; y <= H; y += 80) { g.beginPath(); g.moveTo(0, y); g.lineTo(W, y); g.stroke(); }
    if (!cur) return;
    const pts = cur.points;
    const acc = document.createElement("canvas"); acc.width = W; acc.height = H;
    const a = acc.getContext("2d");
    for (const p of pts) {
      const gr = a.createRadialGradient(p[0] * W, p[1] * H, 0, p[0] * W, p[1] * H, 38);
      gr.addColorStop(0, "rgba(0,0,0,0.06)"); gr.addColorStop(1, "rgba(0,0,0,0)");
      a.fillStyle = gr; a.fillRect(p[0] * W - 38, p[1] * H - 38, 76, 76);
    }
    const img = a.getImageData(0, 0, W, H), d = img.data;
    let mx = 1; for (let i = 3; i < d.length; i += 4) mx = Math.max(mx, d[i]);
    for (let i = 0; i < d.length; i += 4) {
      const v = d[i + 3] / mx; if (v < 0.04) { d[i + 3] = 0; continue; }
      const h = (1 - v) * 240; const [r, gg, b] = hsl(h, 1, 0.5);
      d[i] = r; d[i + 1] = gg; d[i + 2] = b; d[i + 3] = Math.min(220, 60 + v * 200);
    }
    a.putImageData(img, 0, 0); g.drawImage(acc, 0, 0);
    if ($("#hPath").checked) {
      g.strokeStyle = "rgba(255,255,255,.55)"; g.lineWidth = 1.5; g.beginPath();
      pts.forEach((p, i) => (i ? g.lineTo(p[0] * W, p[1] * H) : g.moveTo(p[0] * W, p[1] * H))); g.stroke();
    }
    $("#hInfo").textContent = `${cur.name || cur.uid}　${cur.scene}　${cur.secs} 秒　${cur.n} 點　凝視 ${cur.fixations} 次`;
  };
  $("#hPath").onchange = draw;
  const load = async () => {
    const uid = $("#fUid") ? $("#fUid").value : "";
    const { rows } = await api("/api/gaze?" + new URLSearchParams({ uid }));
    $("#list").innerHTML = rows.length ? `<table><thead><tr><th>時間</th><th>使用者</th><th>畫面</th><th>秒</th><th>凝視</th></tr></thead><tbody>
      ${rows.map((r) => `<tr class="click" data-g="${r.id}"><td>${esc(r.at)}</td><td>${esc(r.name || r.uid)}</td><td>${esc(r.scene)}</td><td>${r.secs}</td><td>${r.fixations}</td></tr>`).join("")}</tbody></table>`
      : '<p class="muted">沒有熱點紀錄。</p>';
    document.querySelectorAll("[data-g]").forEach((tr) => (tr.onclick = async () => {
      document.querySelectorAll("[data-g]").forEach((x) => x.classList.remove("sel")); tr.classList.add("sel");
      try { cur = (await api("/api/gaze/one?id=" + tr.dataset.g)).row; draw(); } catch (e) { toast(e.message, true); }
    }));
    if (rows.length) document.querySelector("[data-g]").click(); else draw();
  };
  $("#fGo").onclick = () => load().catch((e) => toast(e.message, true));
  await load();
}
function hsl(h, s, l) {
  const k = (n) => (n + h / 30) % 12, a = s * Math.min(l, 1 - l);
  const f = (n) => l - a * Math.max(-1, Math.min(k(n) - 3, Math.min(9 - k(n), 1)));
  return [f(0) * 255, f(8) * 255, f(4) * 255];
}
