import { parsePaymentText, guessCategoryId } from './parser.js?v=0.28.59';
import {
  PLAN_PRESETS, matchPlan, computeDayLimitStatus,
  normalizePlanName, findDuplicatePlanByName, mergePlanKeywords, findOverlappingKeywords
} from './plans.js?v=0.28.59';
import { playSelection, playTypeSwitch, playCompletion } from './earcon.js?v=0.28.59';
import { playSuccessIsland, mountSpendingCurve, drawProportionStrip } from './fx.js?v=0.28.59';

const STORAGE_KEY = 'lightledger_ios_records_v1';
const PLANS_KEY = 'lightledger_ios_plans_v1';
const CATS_KEY = 'lightledger_ios_cats_v1';
const LIMIT_KEY = 'lightledger_ios_daily_limit_v1';
const BUDGET_KEY = 'lightledger_ios_monthly_budget_v1';
const PLANS_EXPANDED_KEY = 'lightledger_ios_plans_expanded_v1';

const DEFAULT_CATEGORIES = [
  { id: 'exp_food', name: '餐饮', icon: '☕', entryType: 'expense' },
  { id: 'exp_shop', name: '购物', icon: '🛍️', entryType: 'expense' },
  { id: 'exp_trans', name: '交通', icon: '🚕', entryType: 'expense' },
  { id: 'exp_fun', name: '娱乐', icon: '🎬', entryType: 'expense' },
  { id: 'exp_home', name: '居住', icon: '🏠', entryType: 'expense' },
  { id: 'exp_med', name: '医疗', icon: '💊', entryType: 'expense' },
  { id: 'exp_study', name: '学习', icon: '📚', entryType: 'expense' },
  { id: 'exp_gift', name: '人情', icon: '🧧', entryType: 'expense' },
  { id: 'exp_other', name: '其他', icon: '✨', entryType: 'expense' },
  { id: 'inc_receive', name: '收款', icon: '↙', entryType: 'income' },
  { id: 'inc_salary', name: '工资', icon: '💼', entryType: 'income' },
  { id: 'inc_packet', name: '红包', icon: '🧧', entryType: 'income' },
  { id: 'inc_refund', name: '退款', icon: '↩️', entryType: 'income' },
  { id: 'inc_invest', name: '收益', icon: '📈', entryType: 'income' }
];

// Exact Android LedgerVisuals botanical-jewel category palette
const CATEGORY_ACCENTS = [
  '#d97a2a', '#d6587a', '#2a86c4', '#7c5ed6',
  '#1c945e', '#d65c52', '#4a6cf0', '#189aa8'
];
const CATEGORY_PASTELS = [
  '#fef3e8', '#fdeff4', '#ebf5fd', '#f3effd',
  '#e8f7ef', '#fdefee', '#edf1fe', '#e8f7f8'
];
const ICON_CATALOG_GROUPS = [
  { title: '学习成长', icons: ['📚','🎓','✏️','📖','📕','📓','📝','🖊️','🗂️','🔬','🔭','🏫','📘','📙','🗓️','✂️','🏛️','📜'] },
  { title: '数码办公', icons: ['🤖','💻','📱','🖥️','🎧','📷','📸','🎥','🎙️','🔊','🔋','📡','☁️','🔐','📎','📌','📁','🧮','🖨️','⌨️','🖱️'] },
  { title: '餐饮', icons: ['☕','🍜','🍚','🍔','🍕','🥐','🍺','🍰','🥬','🍱','🍛','🍲','🍣','🍤','🍞','🍳','🍗','🥩','🥟','🥡','🦞'] },
  { title: '饮品果蔬', icons: ['🧋','🧃','🍹','🍸','🥂','🍧','🍨','🧁','🍫','🍬','🍿','🍓','🍒','🍑','🥭','🍇','🍉','🥑','🍅'] },
  { title: '购物', icons: ['🛍️','🛒','👕','👟','💄','💍','👖','👗','🧥','👠','👜','🎒','🕶️','⌚','📺','👑','☂️','👛'] },
  { title: '美妆个护', icons: ['💅','💇','💆','🧴','🧼','🪒','🪥','🪞','🫧','💈','🎀','🧺','👓'] },
  { title: '交通', icons: ['🚕','🚇','🚌','🚄','✈️','🚲','⛽','🅿️','🚗','🛵','🚢','🚧','🏍️','🚚'] },
  { title: '旅行度假', icons: ['🧳','🗺️','🧭','🏖️','🏝️','🏔️','🏕️','⛺','🗼','🏰','🎡','🎢','⛲','🌅','🛳️','🛂','🎟️','🛎️'] },
  { title: '居家', icons: ['🏠','🏨','💡','💧','🔥','🛋️','🔧','🧹','🔑','🏡','🛏️','🚿','🖼️','📦','🛠️','🪴','🧸','⏰','❄️'] },
  { title: '健康医疗', icons: ['💊','🏥','🩺','🦷','🍼','💉','🌡️','⚕️','🥗','🚑','🩹','🩻','🌿','🧠'] },
  { title: '运动健身', icons: ['🏋️','🧘','💪','🏃','🏊','🚴','⚽','🏀','🏸','🎾','🏓','🎳','🥊','🎿','🏂','🏄','⛳','🧗','🏅'] },
  { title: '休闲娱乐', icons: ['🎬','🎮','🎵','🏆','🎯','🎤','🎸','🎹','🎭','🎨','🎲','🕹️','🎰','🧩','🎆','🪄','🎼'] },
  { title: '社交人情', icons: ['🎁','🧧','❤️','🎂','🎈','💌','🌹','💐','💒','🎉','🫶','🙏','🤝','🍻','💝','🫂'] },
  { title: '萌宠生活', icons: ['🐾','🐶','🐱','🐟','🐰','🐢','🦴','👶','👪','🌸','✨','📬','📞','📶','🍀','🌈','⚡','🔔'] },
  { title: '收入理财', icons: ['💰','💵','💳','🏦','📈','💼','↙','↩️','💎','🪙','🧾','🛡️','🚀','🌟','✍️','🔄','🥇'] }
];
const PLAN_ACCENT_LIST = ['#426ce0', '#7a56d6', '#1894a8', '#d68424', '#ce5280', '#1c945e'];

let categories = loadJson(CATS_KEY, DEFAULT_CATEGORIES);
let records = loadJson(STORAGE_KEY, []);
let plans = loadJson(PLANS_KEY, []);
let dailyLimit = Number(localStorage.getItem(LIMIT_KEY) || '0') || 0;
let monthlyBudget = Number(localStorage.getItem(BUDGET_KEY) || '0') || 0;
let plansCardExpanded = localStorage.getItem(PLANS_EXPANDED_KEY) === '1';

let currentTab = 'records'; // 'records' | 'stats' | 'calendar' | 'settings'
let searchExpanded = false;
let searchQuery = '';

// Stats state (matches Android statisticsPeriod 0=日 1=周 2=月 3=年)
let statsPeriod = 1;
let statsEntryType = 'expense';
let statsOffsets = [0, 0, 0, 0];
let expandedStatsCatId = null;

// Calendar state
const nowInit = new Date();
let calYear = nowInit.getFullYear();
let calMonth = nowInit.getMonth() + 1; // 1..12
let calSelectedDay = nowInit.getDate();

let activeCardState = null;

function loadJson(key, fallback) {
  try {
    const raw = localStorage.getItem(key);
    return raw ? JSON.parse(raw) : fallback;
  } catch {
    return fallback;
  }
}

function saveAll() {
  localStorage.setItem(STORAGE_KEY, JSON.stringify(records));
  localStorage.setItem(PLANS_KEY, JSON.stringify(plans));
  localStorage.setItem(CATS_KEY, JSON.stringify(categories));
  localStorage.setItem(LIMIT_KEY, String(dailyLimit));
  localStorage.setItem(BUDGET_KEY, String(monthlyBudget));
}

function escapeHtml(s) {
  return String(s || '').replace(/[&<>"']/g, (m) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[m]));
}

function localDateStr(d) {
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
}

function localTimeStr(d) {
  return `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`;
}

function fmtCompact(n) {
  const v = Number(n) || 0;
  if (Math.abs(v - Math.round(v)) < 0.005) return String(Math.round(v));
  return v.toFixed(2);
}

function fmtCompactCell(n) {
  const v = Number(n) || 0;
  if (v >= 10000) return `${(v / 10000).toFixed(1)}w`;
  if (v >= 1000) return String(Math.round(v));
  if (Math.abs(v - Math.round(v)) < 0.005) return String(Math.round(v));
  return v.toFixed(1);
}

function formatMoneyHtml(amount, signPrefix = '') {
  const abs = Math.abs(Number(amount) || 0);
  const [intPart, decPart] = abs.toFixed(2).split('.');
  const withCommas = intPart.replace(/\B(?=(\d{3})+(?!\d))/g, ',');
  return `<span class="money-prefix">${signPrefix}¥</span>${withCommas}<span class="money-dec">.${decPart}</span>`;
}

function catPaletteIndex(name, icon, income) {
  if (income) return 4;
  const key = `${name || ''} ${icon || ''}`;
  if (/餐|饭|食|咖啡|奶茶|外卖|☕|🍜/.test(key)) return 0;
  if (/购|商|服|美|🛍|🛒/.test(key)) return 1;
  if (/交|车|行|油|铁|🚕|🚇/.test(key)) return 2;
  if (/娱|影|游|玩|乐|🎬|🎮/.test(key)) return 3;
  if (/居|房|水|电|家|🏠/.test(key)) return 4;
  if (/医|药|健|保|💊/.test(key)) return 5;
  if (/学|书|课|办|📚/.test(key)) return 6;
  if (/其|礼|红|转|✨/.test(key)) return 7;
  let h = 0;
  for (let i = 0; i < key.length; i++) h = (h * 31 + key.charCodeAt(i)) | 0;
  return Math.abs(h) % CATEGORY_ACCENTS.length;
}

function catAccent(cat) {
  return CATEGORY_ACCENTS[catPaletteIndex(cat?.name, cat?.icon, cat?.entryType === 'income')];
}

function catPastel(cat) {
  return CATEGORY_PASTELS[catPaletteIndex(cat?.name, cat?.icon, cat?.entryType === 'income')];
}

function catById(id) {
  return categories.find((c) => c.id === id) || categories.find((c) => c.id === 'exp_other') || categories[0];
}

function planById(id) {
  return plans.find((p) => p.id === id) || null;
}

function quickNotesForCategory(categoryName, income) {
  const key = categoryName || '';
  if (income) {
    if (key.includes('工资')) return ['月薪', '绩效奖金', '年终奖', '补贴'];
    if (key.includes('红包')) return ['家人红包', '朋友红包', '节日红包', '群红包'];
    if (key.includes('退款')) return ['商品退款', '外卖退款', '差价退回'];
    return ['转账收款', '报销入账', '兼职收入', '理财收益'];
  }
  if (/餐|食/.test(key)) return ['早餐', '午餐', '晚餐', '咖啡奶茶', '外卖', '聚餐'];
  if (/购|商/.test(key)) return ['日用品', '超市', '网购', '服饰', '数码'];
  if (/交|车/.test(key)) return ['地铁', '打车', '公交', '加油', '停车费'];
  if (/娱|玩/.test(key)) return ['电影', '朋友聚会', '游戏', '运动健身'];
  if (/居|房/.test(key)) return ['房租', '水电燃气', '话费宽带', '物业费'];
  if (/医|药/.test(key)) return ['买药', '挂号诊疗', '体检'];
  if (/学|书/.test(key)) return ['买书', '课程学习', '软件会员', '文具'];
  return ['日常开销', '人情礼金', '快递寄件', '会员续费'];
}

function recTimestamp(r) {
  if (r.ts) return r.ts;
  const parts = String(r.date || localDateStr(new Date())).split('-').map(Number);
  const tParts = String(r.time || '12:00').split(':').map(Number);
  return new Date(parts[0] || 2026, (parts[1] || 1) - 1, parts[2] || 1, tParts[0] || 12, tParts[1] || 0).getTime();
}

function monthPlanSpent(planId, ymPrefix) {
  const ym = ymPrefix || localDateStr(new Date()).slice(0, 7);
  return records
    .filter((r) => r.entryType === 'expense' && r.planId === planId && String(r.date).startsWith(ym))
    .reduce((s, r) => s + r.amount, 0);
}

function dayRecordsSorted(dateStr) {
  return records
    .filter((r) => r.date === dateStr)
    .sort((a, b) => recTimestamp(a) - recTimestamp(b));
}

function dayGroupTitle(dateStr) {
  const today = new Date();
  const todayStr = localDateStr(today);
  const yest = new Date(today.getFullYear(), today.getMonth(), today.getDate() - 1);
  const yestStr = localDateStr(yest);
  const [y, m, d] = dateStr.split('-').map(Number);
  const wd = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'][new Date(y, m - 1, d).getDay()];
  if (dateStr === todayStr) return `今天 · ${m}月${d}日`;
  if (dateStr === yestStr) return `昨天 · ${m}月${d}日`;
  return `${m}月${d}日 · ${wd}`;
}

function chevRightSvg(color = 'currentColor', size = 14) {
  return `<svg width="${size}" height="${size}" viewBox="0 0 16 16" fill="none" stroke="${color}" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M6 3.5L10.5 8L6 12.5"/></svg>`;
}
function chevLeftSvg(color = 'currentColor', size = 14) {
  return `<svg width="${size}" height="${size}" viewBox="0 0 16 16" fill="none" stroke="${color}" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M10 3.5L5.5 8L10 12.5"/></svg>`;
}
function chevDownSvg(color = 'currentColor', size = 14, rotated = false) {
  return `<svg width="${size}" height="${size}" viewBox="0 0 16 16" fill="none" stroke="${color}" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" style="transition:transform .2s;transform:rotate(${rotated ? 180 : 0}deg)"><path d="M3.5 6L8 10.5L12.5 6"/></svg>`;
}
function searchSvg(isClose) {
  return isClose
    ? `<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M7 7l10 10M17 7L7 17"/></svg>`
    : `<svg width="19" height="19" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round"><circle cx="10.5" cy="10.5" r="6.2"/><path d="M15.2 15.2L20 20"/></svg>`;
}

// ===== Modal Sheet Helper =====
function openSheet(html, onBind) {
  const modal = document.getElementById('sheetModal');
  const box = document.getElementById('sheetBox');
  box.innerHTML = `<div class="sheet-handle"></div>${html}`;
  modal.classList.add('show');
  const close = () => modal.classList.remove('show');
  if (onBind) onBind(box, close);
  return { box, close };
}
document.getElementById('sheetModal').addEventListener('click', (e) => {
  if (e.target.id === 'sheetModal') e.currentTarget.classList.remove('show');
});

// ===== Commit Record + Shared 1750ms Smoked-Obsidian Success Island + Cyber-Crystal Halo Audio =====
function commitRecordWithChoreography(newRec, originRect, afterClose) {
  records.unshift(newRec);
  saveAll();
  if (afterClose) afterClose();
  render();
  playSuccessIsland(
    originRect,
    () => {
      playCompletion();
      if (navigator.vibrate) navigator.vibrate(14);
    },
    null
  );
}

// ===== Record Row HTML & Binding =====
function renderRecordCardHtml(rec, overIds, showFullDate = false) {
  const cat = catById(rec.categoryId);
  const plan = planById(rec.planId);
  const income = rec.entryType === 'income';
  const isOver = !income && overIds && overIds.has(rec.id);
  const title = (rec.note && rec.note.trim()) ? rec.note.trim() : cat.name;
  const timeTxt = showFullDate ? `${String(rec.date || '').slice(5).replace('-', '月')}日 ${rec.time || ''}` : (rec.time || '');
  const metaParts = [timeTxt];
  if (rec.merchant && rec.merchant !== '手动记账' && rec.merchant !== '未知商家') metaParts.push(rec.merchant);
  metaParts.push(rec.paymentKind || (income ? '收入' : '购买'));
  const pastel = catPastel(cat);

  return `
    <div class="glass-card rec-card ${isOver ? 'over-card' : ''}" data-rec-id="${rec.id}">
      <div class="cat-orb" data-cat-pick="${rec.id}" style="background:${pastel};border:1px solid ${catAccent(cat)}22;" title="切换分类">${cat.icon}</div>
      <div class="rec-copy">
        <div class="rec-title-row">
          <span class="rec-title">${escapeHtml(title)}</span>
          ${plan ? `<span class="tag-plan">${plan.icon} ${escapeHtml(plan.name)}</span>` : ''}
          ${isOver ? `<span class="tag-over">超额</span>` : ''}
        </div>
        <div class="rec-meta ${isOver ? 'over' : ''}">${escapeHtml(metaParts.filter(Boolean).join(' · '))}</div>
      </div>
      <div class="rec-amt money-sm tnum ${income ? 'income' : isOver ? 'over' : ''}">${formatMoneyHtml(rec.amount, income ? '+' : '−')}</div>
    </div>
  `;
}

function bindRecordCards(container) {
  container.querySelectorAll('[data-cat-pick]').forEach((orb) => {
    orb.addEventListener('click', (e) => {
      e.stopPropagation();
      const rec = records.find((r) => r.id === orb.dataset.catPick);
      if (rec) openQuickCategoryPicker(rec);
    });
  });
  container.querySelectorAll('[data-rec-id]').forEach((row) => {
    row.addEventListener('click', () => {
      const rec = records.find((r) => r.id === row.dataset.recId);
      if (rec) openRecordEditorSheet(rec);
    });
  });
}

function openQuickCategoryPicker(rec) {
  const pool = categories.filter((c) => c.entryType === rec.entryType);
  openSheet(`
    <div style="display:flex;align-items:center;justify-content:space-between;margin-bottom:14px;">
      <strong style="font-size:19px;">${rec.entryType === 'income' ? '更换收入分类' : '更换支出分类'}</strong>
      <span class="tnum" style="color:var(--muted);font-size:15px;">¥${rec.amount.toFixed(2)}</span>
    </div>
    <div class="manual-cat-grid" style="grid-template-columns:repeat(3,1fr);">
      ${pool.map((c, idx) => {
        const sel = c.id === rec.categoryId;
        return `<div class="manual-cat-item pick-c" data-cid="${c.id}" data-idx="${idx}" style="${sel ? 'background:rgba(48,176,91,.13);border-color:rgba(48,176,91,.42);' : ''}">
          <div class="m-orb" style="background:${catPastel(c)};">${c.icon}</div>
          <div class="m-lbl" style="${sel ? 'color:var(--green);font-weight:700;' : ''}">${escapeHtml(c.name)}</div>
        </div>`;
      }).join('')}
    </div>
  `, (box, close) => {
    box.querySelectorAll('.pick-c').forEach((el) => {
      el.addEventListener('click', () => {
        playSelection(Number(el.dataset.idx) || 0);
        rec.categoryId = el.dataset.cid;
        saveAll();
        close();
        render();
      });
    });
  });
}

function openRecordEditorSheet(rec) {
  const isExp = rec.entryType === 'expense';
  let chosenPlanId = isExp ? (rec.planId || null) : null;
  const renderForm = (box, close) => {
    box.innerHTML = `
      <div class="sheet-handle"></div>
      <div style="display:flex;align-items:center;justify-content:space-between;margin-bottom:12px;">
        <strong style="font-size:19px;">编辑记录</strong>
        <button id="edDel" style="border:none;background:var(--over-soft);color:var(--over-red);padding:6px 12px;border-radius:99px;font-size:12.5px;font-weight:600;cursor:pointer;">删除</button>
      </div>
      <div style="font-size:11.5px;color:var(--muted);margin-bottom:4px;">金额（元）</div>
      <input id="edAmt" class="field-input tnum" type="number" step="0.01" value="${rec.amount.toFixed(2)}" />
      <div style="font-size:11.5px;color:var(--muted);margin:10px 0 4px;">备注（显示为明细标题）</div>
      <input id="edNote" class="field-input" value="${escapeHtml(rec.note || '')}" placeholder="添加备注" />
      <div style="display:grid;grid-template-columns:1fr 1fr;gap:8px;margin-top:10px;">
        <div>
          <div style="font-size:11.5px;color:var(--muted);margin-bottom:4px;">交易方</div>
          <input id="edMerch" class="field-input" value="${escapeHtml(rec.merchant || '')}" />
        </div>
        <div>
          <div style="font-size:11.5px;color:var(--muted);margin-bottom:4px;">日期</div>
          <input id="edDate" class="field-input" type="date" value="${rec.date}" />
        </div>
      </div>
      ${isExp && plans.length ? `
        <div style="font-size:11.5px;color:var(--muted);margin:12px 0 6px;">专项计划（可免计每日上限）</div>
        <div class="chip-scroll" id="edPlanChips">
          <button class="chip-pill ${!chosenPlanId ? 'active-dark' : ''}" data-pid="">日常花销</button>
          ${plans.map((p) => {
            const sel = chosenPlanId === p.id;
            return `<button class="chip-pill" data-pid="${p.id}" style="${sel ? `background:${p.accent}20;color:${p.accent};border-color:${p.accent}66;font-weight:700;` : ''}">${p.icon} ${escapeHtml(p.name)}</button>`;
          }).join('')}
        </div>
      ` : ''}
      <div style="display:flex;gap:10px;margin-top:16px;">
        <button id="edCancel" class="chip-pill" style="height:50px;padding:0 20px;font-size:14px;">取消</button>
        <button id="edSave" class="btn-obsidian" style="flex:1;">保存修改</button>
      </div>
    `;
    box.querySelectorAll('#edPlanChips button').forEach((btn) => {
      btn.addEventListener('click', () => {
        chosenPlanId = btn.dataset.pid || null;
        renderForm(box, close);
      });
    });
    box.querySelector('#edCancel').addEventListener('click', close);
    box.querySelector('#edDel').addEventListener('click', () => {
      if (confirm(`确定删除「${rec.note || rec.merchant} ¥${rec.amount.toFixed(2)}」？`)) {
        records = records.filter((r) => r.id !== rec.id);
        saveAll();
        close();
        render();
      }
    });
    box.querySelector('#edSave').addEventListener('click', () => {
      const val = Number(box.querySelector('#edAmt').value);
      if (!Number.isFinite(val) || val <= 0) return alert('请输入大于 0 的金额');
      rec.amount = val;
      rec.note = box.querySelector('#edNote').value.trim();
      rec.merchant = box.querySelector('#edMerch').value.trim() || '手动记账';
      rec.date = box.querySelector('#edDate').value || rec.date;
      rec.ts = recTimestamp(rec);
      rec.planId = isExp ? chosenPlanId : null;
      saveAll();
      close();
      render();
    });
  };
  const { box, close } = openSheet('', null);
  renderForm(box, close);
}

// ===== Monthly Budget Sheet (matches showBudgetDialog) =====
function openMonthlyBudgetSheet() {
  openSheet(`
    <h3 style="margin:0;font-size:19px;">月度支出预算</h3>
    <div style="font-size:12.5px;color:var(--muted);margin:4px 0 14px;">设置后将在首页主卡实时显示剩余预算与每日可花额度</div>
    <div class="glass-track" style="padding:8px 16px;border-radius:18px;gap:8px;">
      <span style="font-size:24px;font-weight:700;color:var(--green);">¥</span>
      <input id="mbInput" class="amount-big-input" style="font-size:28px;" type="number" step="1" placeholder="例如 3000" value="${monthlyBudget > 0 ? Math.round(monthlyBudget) : ''}" />
    </div>
    <div style="display:grid;grid-template-columns:repeat(4,1fr);gap:8px;margin:12px 0 16px;">
      ${[1500, 3000, 5000, 8000].map((v) => `<button class="chip-pill mb-pre" data-v="${v}" style="text-align:center;height:36px;">¥${v}</button>`).join('')}
    </div>
    <div style="display:flex;gap:8px;align-items:center;">
      ${monthlyBudget > 0 ? `<button id="mbClear" class="chip-pill" style="height:46px;color:var(--coral);">清除</button>` : ''}
      <button id="mbCancel" class="chip-pill" style="height:46px;padding:0 16px;">取消</button>
      <button id="mbSave" class="btn-obsidian" style="flex:1;height:46px;">保存预算</button>
    </div>
    <div id="mbPlanJump" style="margin-top:12px;padding:11px 14px;border-radius:16px;background:var(--blue-soft);color:var(--blue);font-size:12px;font-weight:600;display:flex;align-items:center;justify-content:space-between;cursor:pointer;">
      <span>📌 专项计划预算（买书 / AI 等不计每日上限）</span>${chevRightSvg('#426ce0', 14)}
    </div>
  `, (box, close) => {
    const inp = box.querySelector('#mbInput');
    box.querySelectorAll('.mb-pre').forEach((b) => b.addEventListener('click', () => { inp.value = b.dataset.v; }));
    box.querySelector('#mbCancel').addEventListener('click', close);
    box.querySelector('#mbClear')?.addEventListener('click', () => { monthlyBudget = 0; saveAll(); close(); render(); });
    box.querySelector('#mbSave').addEventListener('click', () => {
      monthlyBudget = Math.max(0, Number(inp.value) || 0);
      saveAll(); close(); render();
    });
    box.querySelector('#mbPlanJump').addEventListener('click', () => { close(); openPlansManagerSheet(); });
  });
}

// ===== Daily Limit Sheet (matches showDailyLimitDialog) =====
function openDailyLimitSheet() {
  openSheet(`
    <h3 style="margin:0;font-size:19px;">每日花销上限</h3>
    <div style="font-size:12.5px;color:var(--muted);margin:4px 0 14px;">单日日常消费超过上限后将自动标红提醒；开启免计的专项计划不计入每日上限。</div>
    <div class="glass-track" style="padding:8px 16px;border-radius:18px;gap:8px;">
      <span style="font-size:24px;font-weight:700;color:var(--over-red);">¥</span>
      <input id="dlInput" class="amount-big-input" style="font-size:28px;" type="number" step="0.01" placeholder="例如 100" value="${dailyLimit > 0 ? dailyLimit : ''}" />
    </div>
    <div style="display:grid;grid-template-columns:repeat(4,1fr);gap:8px;margin:12px 0 16px;">
      ${[50, 100, 200, 500].map((v) => `<button class="chip-pill dl-pre" data-v="${v}" style="text-align:center;height:36px;">¥${v}</button>`).join('')}
    </div>
    <div style="display:flex;gap:8px;align-items:center;">
      ${dailyLimit > 0 ? `<button id="dlClear" class="chip-pill" style="height:46px;color:var(--over-red);">关闭</button>` : ''}
      <button id="dlCancel" class="chip-pill" style="height:46px;padding:0 16px;">取消</button>
      <button id="dlSave" class="btn-obsidian" style="flex:1;height:46px;">保存上限</button>
    </div>
    <div id="dlPlanJump" style="margin-top:12px;padding:11px 14px;border-radius:16px;background:var(--blue-soft);color:var(--blue);font-size:12px;font-weight:600;display:flex;align-items:center;justify-content:space-between;cursor:pointer;">
      <span>📌 管理专项计划（买书 / AI 不计入今日上限）</span>${chevRightSvg('#426ce0', 14)}
    </div>
  `, (box, close) => {
    const inp = box.querySelector('#dlInput');
    box.querySelectorAll('.dl-pre').forEach((b) => b.addEventListener('click', () => { inp.value = b.dataset.v; }));
    box.querySelector('#dlCancel').addEventListener('click', close);
    box.querySelector('#dlClear')?.addEventListener('click', () => { dailyLimit = 0; saveAll(); close(); render(); });
    box.querySelector('#dlSave').addEventListener('click', () => {
      dailyLimit = Math.max(0, Number(inp.value) || 0);
      saveAll(); close(); render();
    });
    box.querySelector('#dlPlanJump').addEventListener('click', () => { close(); openPlansManagerSheet(); });
  });
}

// ===== Minimalist Special Plans Manager / Detail / Editor Sheets =====
function accentForIcon(icon, fallbackIdx = 0) {
  if (!icon) return PLAN_ACCENT_LIST[Math.abs(fallbackIdx) % PLAN_ACCENT_LIST.length];
  let h = 0;
  for (let i = 0; i < icon.length; i++) h = (h * 31 + icon.charCodeAt(i)) | 0;
  return PLAN_ACCENT_LIST[Math.abs(h) % PLAN_ACCENT_LIST.length];
}

function openIconCatalogSheet(currentIcon, onPick, onCancel) {
  const cleanCur = String(currentIcon || '').replace(/\uFE0F/g, '');
  let activeGroup = ICON_CATALOG_GROUPS.findIndex((g) => g.icons.some((ic) => ic.replace(/\uFE0F/g, '') === cleanCur));
  if (activeGroup < 0) activeGroup = 0;
  const { box } = openSheet('', null);
  const paint = () => {
    const grp = ICON_CATALOG_GROUPS[activeGroup];
    box.innerHTML = `
      <div class="sheet-handle"></div>
      <div style="display:flex;align-items:center;justify-content:space-between;margin-bottom:10px;">
        <strong style="font-size:18px;">选择图标</strong>
        <button id="icCancel" style="border:none;background:transparent;color:var(--muted);font-size:13.5px;cursor:pointer;padding:4px 6px;">返回</button>
      </div>
      <div class="chip-scroll" id="icGroupTabs" style="margin-bottom:10px;">
        ${ICON_CATALOG_GROUPS.map((g, idx) => `
          <button class="chip-pill ic-grp-tab ${idx === activeGroup ? 'active-dark' : ''}" data-gi="${idx}" style="font-size:12px;padding:6px 11px;">${g.title}</button>
        `).join('')}
      </div>
      <div style="font-size:11.5px;color:var(--muted);font-weight:600;margin:0 2px 8px;">${grp.title} · ${grp.icons.length} 个图标</div>
      <div style="display:grid;grid-template-columns:repeat(6,1fr);gap:8px;max-height:256px;overflow-y:auto;padding-bottom:6px;">
        ${grp.icons.map((ic) => {
          const sel = ic.replace(/\uFE0F/g, '') === cleanCur;
          return `<button class="ic-cell" data-ic="${ic}" style="height:46px;border-radius:14px;border:${sel ? '1.5px solid var(--green)' : '1px solid rgba(255,255,255,.9)'};background:${sel ? 'var(--green-soft)' : 'rgba(247,248,250,.92)'};font-size:22px;display:grid;place-items:center;cursor:pointer;">${ic}</button>`;
        }).join('')}
      </div>
      <div style="display:flex;gap:8px;margin-top:12px;padding-top:10px;border-top:1px solid var(--line);">
        <input id="icCustomInput" class="field-input" style="flex:1;height:40px;font-size:14px;" placeholder="自定义任意表情或单字，如 🍣" />
        <button id="icCustomApply" class="btn-obsidian" style="width:auto;height:40px;padding:0 16px;font-size:13px;">使用</button>
      </div>
    `;
    box.querySelector('#icCancel').addEventListener('click', () => onCancel?.());
    box.querySelectorAll('.ic-grp-tab').forEach((b) => b.addEventListener('click', () => {
      activeGroup = Number(b.dataset.gi);
      paint();
    }));
    box.querySelectorAll('.ic-cell').forEach((b) => b.addEventListener('click', () => {
      playSelection(1);
      onPick(b.dataset.ic);
    }));
    box.querySelector('#icCustomApply').addEventListener('click', () => {
      const raw = box.querySelector('#icCustomInput').value.trim();
      if (!raw) return;
      const chosen = Array.from(raw).slice(0, 2).join('');
      onPick(chosen);
    });
  };
  paint();
}

function openPlansManagerSheet() {
  const existingNorm = new Set(plans.map((p) => normalizePlanName(p.name)));
  const presets = PLAN_PRESETS.filter((p) => !existingNorm.has(normalizePlanName(p.name)));
  openSheet(`
    <div style="display:flex;align-items:center;justify-content:space-between;margin-bottom:14px;">
      <h3 style="margin:0;font-size:19px;">专项计划</h3>
      <button id="btnNewPlan" class="btn-obsidian" style="width:auto;height:34px;padding:0 14px;font-size:12.5px;">＋ 添加</button>
    </div>

    ${plans.length === 0 ? `
      <div style="text-align:center;color:var(--muted);font-size:13px;padding:18px 8px 16px;">点下方快捷添加，或点右上角自定义</div>
    ` : plans.map((p) => {
      const spent = monthPlanSpent(p.id);
      const over = spent > p.monthlyBudget + 0.005;
      const pct = Math.min(100, Math.round((spent / Math.max(1, p.monthlyBudget)) * 100));
      const acc = over ? 'var(--over-red)' : (p.accent || '#426ce0');
      return `<div class="glass-card" data-edit-plan="${p.id}" style="padding:12px 14px;margin-bottom:9px;border-radius:18px;cursor:pointer;">
        <div style="display:flex;align-items:center;gap:10px;">
          <span style="width:34px;height:34px;border-radius:11px;display:grid;place-items:center;background:${over ? 'var(--over-soft)' : acc + '18'};font-size:17px;flex-shrink:0;">${p.icon}</span>
          <div style="flex:1;min-width:0;">
            <div style="display:flex;align-items:center;gap:6px;">
              <strong style="font-size:14.5px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">${escapeHtml(p.name)}</strong>
              ${p.excludeDailyLimit ? `<span style="font-size:10px;color:var(--subtle);font-weight:500;">免计日限</span>` : ''}
            </div>
          </div>
          <span class="tnum" style="font-size:13px;font-weight:600;color:${over ? 'var(--over-red)' : 'var(--ink)'};">¥${fmtCompact(spent)} <span style="color:var(--subtle);font-weight:500;">/ ¥${fmtCompact(p.monthlyBudget)}</span></span>
          ${chevRightSvg('#94a09a', 13)}
        </div>
        <div class="bar-track" style="margin-top:9px;height:4px;"><div class="bar-fill" style="width:${pct}%;background:${acc};"></div></div>
      </div>`;
    }).join('')}

    ${presets.length ? `
      <div class="chip-scroll" style="margin-top:${plans.length ? 12 : 4}px;">
        ${presets.map((p) => `<button class="chip-pill add-pre" data-id="${p.id}" style="font-size:12.5px;padding:7px 12px;">＋ ${p.icon} ${escapeHtml(p.name)}</button>`).join('')}
      </div>
    ` : ''}
  `, (box) => {
    box.querySelector('#btnNewPlan').addEventListener('click', () => openPlanEditorSheet(null));
    box.querySelectorAll('.add-pre').forEach((b) => b.addEventListener('click', () => {
      const tpl = PLAN_PRESETS.find((x) => x.id === b.dataset.id);
      if (tpl && !findDuplicatePlanByName(plans, tpl.name, null)) {
        plans.push({ ...tpl, id: `plan_${Date.now()}_${Math.random().toString(36).slice(2, 5)}` });
        saveAll(); render(); openPlansManagerSheet();
      }
    }));
    box.querySelectorAll('[data-edit-plan]').forEach((el) => el.addEventListener('click', () => {
      const p = plans.find((x) => x.id === el.dataset.editPlan);
      if (p) openPlanEditorSheet(p);
    }));
  });
}

function openPlanDetailSheet(plan) {
  const ym = localDateStr(new Date()).slice(0, 7);
  const items = records.filter((r) => r.entryType === 'expense' && r.planId === plan.id && String(r.date).startsWith(ym));
  const spent = items.reduce((s, r) => s + r.amount, 0);
  const over = spent > plan.monthlyBudget + 0.005;
  const pct = Math.min(100, Math.round((spent / Math.max(1, plan.monthlyBudget)) * 100));
  openSheet(`
    <div style="display:flex;align-items:center;justify-content:space-between;margin-bottom:12px;">
      <div style="display:flex;align-items:center;gap:8px;">
        <span style="font-size:22px;">${plan.icon}</span>
        <strong style="font-size:19px;">${escapeHtml(plan.name)}</strong>
        ${plan.excludeDailyLimit ? '<span style="font-size:11px;color:var(--subtle);">免计日限</span>' : ''}
      </div>
      <button id="pdEdit" class="chip-pill" style="padding:5px 12px;">编辑</button>
    </div>
    <div class="obsidian-card" style="padding:14px 16px;margin-bottom:12px;">
      <div style="display:flex;justify-content:space-between;font-size:12px;color:rgba(210,218,228,.75);">
        <span>本月已用</span>
        <span class="tnum">预算 ¥${fmtCompact(plan.monthlyBudget)}</span>
      </div>
      <div class="tnum" style="font-size:28px;font-weight:700;margin:6px 0 8px;color:${over ? 'var(--over-dark)' : '#fff'};">${formatMoneyHtml(spent)}</div>
      <div class="bar-track on-dark"><div class="bar-fill" style="width:${pct}%;background:${over ? 'var(--over-dark)' : 'var(--mint-dark)'};"></div></div>
    </div>
    <div id="pdList">
      ${items.length === 0 ? `<div style="text-align:center;color:var(--muted);font-size:13px;padding:22px 0;">本月暂无该计划支出</div>` :
        items.map((r) => renderRecordCardHtml(r, null, true)).join('')}
    </div>
  `, (box) => {
    box.querySelector('#pdEdit').addEventListener('click', () => openPlanEditorSheet(plan));
    bindRecordCards(box.querySelector('#pdList'));
  });
}

function openPlanEditorSheet(existing, draft = null) {
  let iconVal = draft?.icon ?? (existing ? existing.icon : '📚');
  let nameVal = draft?.name ?? (existing ? existing.name : '');
  let budgetVal = draft?.budget ?? (existing ? String(existing.monthlyBudget) : '');
  let excludeDaily = draft?.excludeDaily ?? (existing ? !!existing.excludeDailyLimit : true);
  let kwVal = draft?.keywords ?? (existing ? (existing.keywords || '') : '');
  let showAdv = draft?.showAdv ?? false;
  let dupConflict = null;

  const { box } = openSheet('', null);
  const paint = () => {
    const kwCount = kwVal.split(/[,，、;\s]+/).filter(Boolean).length;
    const overlaps = showAdv ? findOverlappingKeywords(plans, kwVal, existing?.id || null) : [];
    box.innerHTML = `
      <div class="sheet-handle"></div>
      <div style="display:flex;align-items:center;justify-content:space-between;margin-bottom:14px;">
        <h3 style="margin:0;font-size:19px;">${existing ? '编辑计划' : '新建计划'}</h3>
        ${existing ? `<button id="peDel" style="border:none;background:transparent;color:var(--over-red);font-size:13.5px;font-weight:600;padding:4px 6px;cursor:pointer;">删除</button>` : ''}
      </div>

      <!-- Row 1: Full Categorized Icon Orb + Name -->
      <div style="display:flex;align-items:center;gap:10px;margin-bottom:10px;">
        <button id="peIconBtn" title="点击选择更多图标" style="width:50px;height:50px;border-radius:16px;border:1px solid rgba(26,36,31,.14);background:rgba(255,255,255,.94);font-size:24px;display:grid;place-items:center;cursor:pointer;flex-shrink:0;box-shadow:0 2px 10px rgba(14,42,30,.04);">${escapeHtml(iconVal)}</button>
        <input id="peName" class="field-input" style="height:50px;font-size:15.5px;font-weight:600;" placeholder="计划名称（如 买书 / AI）" value="${escapeHtml(nameVal)}" />
      </div>

      <!-- Row 2: Monthly Budget -->
      <div class="field-input" style="height:52px;display:flex;align-items:center;gap:8px;margin-bottom:10px;">
        <span style="font-size:20px;font-weight:600;color:var(--muted);">¥</span>
        <input id="peBudget" class="tnum" type="number" inputmode="decimal" step="0.01" placeholder="月度预算，如 300" value="${escapeHtml(budgetVal)}" style="flex:1;border:none;background:transparent;font-size:22px;font-weight:600;color:var(--ink);outline:none;font-family:inherit;" />
        <span style="font-size:12px;color:var(--subtle);">/ 月</span>
      </div>

      <!-- Row 3: Minimal Toggle -->
      <div class="glass-card" id="peToggleRow" style="display:flex;align-items:center;justify-content:space-between;padding:13px 15px;border-radius:16px;margin-bottom:10px;cursor:pointer;">
        <span style="font-size:14.5px;font-weight:600;">不计入每日上限</span>
        <span class="ios-switch ${excludeDaily ? 'on' : ''}"></span>
      </div>

      <!-- Optional Collapsed Keywords -->
      <button id="peAdvBtn" style="width:100%;border:none;background:transparent;padding:6px 4px;display:flex;align-items:center;justify-content:space-between;color:var(--muted);font-size:12.5px;cursor:pointer;">
        <span>自动匹配关键词${kwCount ? ` · 已设 ${kwCount} 个` : '（选填）'}</span>
        ${chevDownSvg('#94a09a', 13, showAdv)}
      </button>
      ${showAdv ? `
        <input id="peKw" class="field-input" style="margin-top:6px;height:42px;font-size:13.5px;" placeholder="逗号分隔，如 当当,OpenAI,Claude" value="${escapeHtml(kwVal)}" />
        ${overlaps.length ? `<div style="font-size:11px;color:#c67a18;margin:5px 4px 0;line-height:1.45;">重复词提示：${escapeHtml(overlaps.slice(0, 3).join('、'))}，消费时优先匹配更长词，绝不重复记账</div>` : ''}
      ` : ''}

      ${dupConflict ? `
        <div style="margin-top:12px;padding:12px 14px;border-radius:16px;background:rgba(255,245,232,.95);border:1px solid rgba(214,132,36,.32);">
          <div style="font-size:13.5px;font-weight:700;color:var(--ink);">发现同名计划「${escapeHtml(dupConflict.name)}」</div>
          <div style="font-size:12px;color:var(--muted);line-height:1.5;margin-top:4px;">
            ${existing
              ? `合并后会将「${escapeHtml(existing.name)}」的历史账单归入「${escapeHtml(dupConflict.name)}」，月预算更新为 ¥${fmtCompact(Number(budgetVal))}，并去重合并关键词，不丢记录。`
              : `原计划当前月预算 ¥${fmtCompact(dupConflict.monthlyBudget)}。合并更新会将预算更新为 ¥${fmtCompact(Number(budgetVal))} 并去重合并关键词，原有账单全部保留。`}
          </div>
          <div style="display:flex;gap:8px;margin-top:10px;">
            <button id="peDupRename" class="chip-pill" style="flex:1;height:38px;font-size:13px;">返回改名</button>
            <button id="peDupMerge" class="btn-obsidian" style="flex:1;height:38px;font-size:13px;">${existing ? '合并计划' : '合并更新'}</button>
          </div>
        </div>
      ` : `
        <div style="display:flex;gap:10px;margin-top:16px;">
          <button id="peBack" class="chip-pill" style="height:48px;padding:0 20px;font-size:14px;">取消</button>
          <button id="peSave" class="btn-obsidian" style="flex:1;height:48px;">保存</button>
        </div>
      `}
    `;

    const nameEl = box.querySelector('#peName');
    const budgetEl = box.querySelector('#peBudget');
    const kwEl = box.querySelector('#peKw');
    nameEl.addEventListener('input', () => { nameVal = nameEl.value; if (dupConflict) { dupConflict = null; paint(); } });
    budgetEl.addEventListener('input', () => { budgetVal = budgetEl.value; });
    kwEl?.addEventListener('input', () => { kwVal = kwEl.value; });

    box.querySelector('#peIconBtn').addEventListener('click', () => {
      const snap = { icon: iconVal, name: nameVal, budget: budgetVal, excludeDaily, keywords: kwVal, showAdv };
      openIconCatalogSheet(iconVal, (picked) => {
        openPlanEditorSheet(existing, { ...snap, icon: picked });
      }, () => {
        openPlanEditorSheet(existing, snap);
      });
    });
    box.querySelector('#peToggleRow').addEventListener('click', () => { excludeDaily = !excludeDaily; paint(); });
    box.querySelector('#peAdvBtn').addEventListener('click', () => { showAdv = !showAdv; paint(); });
    box.querySelector('#peBack')?.addEventListener('click', openPlansManagerSheet);
    box.querySelector('#peDel')?.addEventListener('click', () => {
      plans = plans.filter((x) => x.id !== existing.id);
      records.forEach((r) => { if (r.planId === existing.id) r.planId = null; });
      saveAll(); render(); openPlansManagerSheet();
    });
    box.querySelector('#peDupRename')?.addEventListener('click', () => {
      dupConflict = null;
      paint();
      box.querySelector('#peName')?.focus();
    });
    box.querySelector('#peDupMerge')?.addEventListener('click', () => {
      const target = dupConflict;
      const budget = Number(budgetVal);
      if (!target || !Number.isFinite(budget) || budget <= 0) return;
      const mergedKw = mergePlanKeywords(target.keywords, kwVal);
      if (existing && existing.id !== target.id) {
        records.forEach((r) => { if (r.planId === existing.id) r.planId = target.id; });
        plans = plans.filter((x) => x.id !== existing.id);
      }
      Object.assign(target, {
        icon: iconVal || target.icon || '📌',
        monthlyBudget: budget,
        excludeDailyLimit: excludeDaily,
        keywords: mergedKw,
        accent: accentForIcon(iconVal, plans.length)
      });
      saveAll(); render(); openPlansManagerSheet();
    });
    box.querySelector('#peSave')?.addEventListener('click', () => {
      const name = nameVal.trim();
      const budget = Number(budgetVal);
      if (!name || !Number.isFinite(budget) || budget <= 0) return alert('请填写计划名称与大于 0 的月预算');
      const dup = findDuplicatePlanByName(plans, name, existing ? existing.id : null);
      if (dup) {
        dupConflict = dup;
        paint();
        return;
      }
      const icon = iconVal || '📌';
      const accent = accentForIcon(icon, plans.length);
      if (existing) {
        Object.assign(existing, { name, icon, monthlyBudget: budget, excludeDailyLimit: excludeDaily, keywords: kwVal.trim(), accent });
      } else {
        plans.push({
          id: `plan_${Date.now()}`, name, icon, monthlyBudget: budget,
          excludeDailyLimit: excludeDaily, keywords: kwVal.trim(), accent
        });
      }
      saveAll(); render(); openPlansManagerSheet();
    });
  };
  paint();
}

// ===== 2-Stage ManualEntryDialog (Exact Android Flow: Category First -> Frosted Amount Well + Plans + Quick Notes) =====
function openManualEntrySheet(initialType = 'expense', overrideDateStr = null) {
  let entryType = initialType === 'income' ? 'income' : 'expense';
  let chosenDate = overrideDateStr || localDateStr(new Date());
  let stage = 1; // 1 = Category Grid, 2 = Amount + Plans + Quick Notes
  let selectedCat = null;
  let selectedPlanId = null;
  let amountVal = '';
  let noteVal = '';

  const { box, close } = openSheet('', null);

  function dateChipLabel(ds) {
    const todayStr = localDateStr(new Date());
    if (ds === todayStr) return '今天';
    const [, m, d] = ds.split('-').map(Number);
    return `${m}月${d}日`;
  }

  function paint() {
    const isInc = entryType === 'income';
    const cats = categories.filter((c) => c.entryType === entryType);

    // Stage 2 live over-limit / plan remaining evaluation
    const pendingAmt = Number(amountVal) || 0;
    const plan = !isInc && selectedPlanId ? planById(selectedPlanId) : null;
    const dayStatus = computeDayLimitStatus(dayRecordsSorted(chosenDate), plans, dailyLimit);
    let wellModeClass = isInc ? 'income' : '';
    let wellBadge = isInc ? '收入' : '支出';
    let wellBadgeColor = isInc ? 'var(--green)' : 'var(--muted)';
    if (!isInc) {
      if (plan && plan.excludeDailyLimit) {
        const spent = monthPlanSpent(plan.id, chosenDate.slice(0, 7));
        const rem = plan.monthlyBudget - spent - pendingAmt;
        if (rem < -0.005) {
          wellModeClass = 'over';
          wellBadge = `${plan.icon} 超计划预算 ¥${fmtCompact(-rem)}`;
          wellBadgeColor = 'var(--over-red)';
        } else {
          wellBadge = `${plan.icon} 免计日限 · 剩 ¥${fmtCompact(Math.max(0, rem))}`;
          wellBadgeColor = 'var(--blue)';
        }
      } else if (dailyLimit > 0 && pendingAmt > 0 && (dayStatus.countedExpense + pendingAmt) > dailyLimit + 0.005) {
        const excess = dayStatus.countedExpense + pendingAmt - dailyLimit;
        wellModeClass = 'over';
        wellBadge = `将超当日上限 ¥${fmtCompact(excess)}`;
        wellBadgeColor = 'var(--over-red)';
      }
    }

    box.innerHTML = `
      <div class="sheet-handle"></div>
      <div style="display:flex;align-items:center;justify-content:space-between;gap:8px;margin-bottom:14px;">
        <button id="mCancel" style="border:none;background:transparent;color:var(--muted);font-size:14px;font-weight:500;padding:6px 8px;cursor:pointer;">取消</button>
        <div class="glass-track" style="width:146px;border-radius:19px;">
          <button class="glass-seg-btn ${!isInc ? 'active' : ''}" data-mtype="expense" style="height:32px;font-size:13px;">支出</button>
          <button class="glass-seg-btn ${isInc ? 'active' : ''}" data-mtype="income" style="height:32px;font-size:13px;">收入</button>
        </div>
        <label style="position:relative;display:inline-flex;align-items:center;height:34px;padding:0 11px;border-radius:99px;background:var(--surface-orb);font-size:12px;font-weight:600;color:var(--ink);cursor:pointer;">
          <span>${dateChipLabel(chosenDate)}</span>
          <input id="mDatePick" type="date" value="${chosenDate}" style="position:absolute;inset:0;opacity:0;cursor:pointer;" />
        </label>
      </div>

      ${stage === 1 ? `
        <div class="manual-cat-grid">
          ${cats.map((c, idx) => `
            <div class="manual-cat-item" data-pick-cat="${c.id}" data-idx="${idx}">
              <div class="m-orb" style="background:${catPastel(c)};border:1px solid ${catAccent(c)}22;">${c.icon}</div>
              <div class="m-lbl">${escapeHtml(c.name)}</div>
            </div>
          `).join('')}
        </div>
        <div style="text-align:center;font-size:11px;color:var(--subtle);margin-top:10px;">轻点分类开始记账</div>
      ` : `
        <div id="mBackCat" class="glass-card" style="display:flex;align-items:center;gap:8px;padding:8px 14px 8px 10px;border-radius:20px;cursor:pointer;margin-bottom:12px;">
          ${chevLeftSvg('#66736c', 16)}
          <div class="cat-orb" style="width:40px;height:40px;border-radius:14px;font-size:21px;background:${catPastel(selectedCat)};">${selectedCat.icon}</div>
          <strong style="flex:1;font-size:17px;">${escapeHtml(selectedCat.name)}</strong>
          <span style="font-size:11px;color:var(--muted);background:var(--surface-orb);padding:4px 10px;border-radius:99px;font-weight:500;">切换分类</span>
        </div>

        <div class="amount-well ${wellModeClass}" style="margin-bottom:10px;">
          <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:2px;">
            <span style="font-size:11px;color:var(--subtle);font-weight:500;">金额</span>
            <span class="tnum" style="font-size:11px;font-weight:600;color:${wellBadgeColor};">${wellBadge}</span>
          </div>
          <div style="display:flex;align-items:baseline;gap:6px;">
            <span style="font-size:26px;font-weight:300;color:${wellModeClass === 'over' ? 'var(--over-red)' : isInc ? 'var(--green)' : 'var(--muted)'};">¥</span>
            <input id="mAmtInput" class="amount-big-input" type="number" inputmode="decimal" step="0.01" placeholder="0.00" value="${escapeHtml(amountVal)}" style="color:${wellModeClass === 'over' ? 'var(--over-red)' : isInc ? 'var(--green)' : 'var(--ink)'};" />
          </div>
        </div>

        ${!isInc && plans.length ? `
          <div class="chip-scroll" style="margin-bottom:10px;">
            <button class="chip-pill m-plan ${!selectedPlanId ? 'active-dark' : ''}" data-pid="">日常花销</button>
            ${plans.map((p) => {
              const sel = selectedPlanId === p.id;
              return `<button class="chip-pill m-plan" data-pid="${p.id}" style="${sel ? `background:${p.accent}20;color:${p.accent};border-color:${p.accent}66;font-weight:700;` : ''}">${p.icon} ${escapeHtml(p.name)}${p.excludeDailyLimit ? ' · 免计' : ''}</button>`;
            }).join('')}
          </div>
        ` : ''}

        <div class="chip-scroll" style="margin-bottom:10px;">
          ${quickNotesForCategory(selectedCat.name, isInc).map((tag) => `<button class="chip-pill m-qnote" data-tag="${escapeHtml(tag)}">${escapeHtml(tag)}</button>`).join('')}
        </div>

        <input id="mNoteInput" class="field-input" placeholder="添加备注（选填）" value="${escapeHtml(noteVal)}" style="margin-bottom:14px;" />

        <button id="mSaveBtn" class="btn-obsidian" ${pendingAmt > 0 ? '' : 'disabled'}>完成</button>
      `}
    `;

    box.querySelector('#mCancel').addEventListener('click', close);
    box.querySelector('#mDatePick').addEventListener('change', (e) => {
      if (e.target.value) { chosenDate = e.target.value; paint(); }
    });
    box.querySelectorAll('[data-mtype]').forEach((b) => {
      b.addEventListener('click', () => {
        const nextType = b.dataset.mtype;
        if (nextType === entryType) return;
        entryType = nextType;
        playTypeSwitch(entryType === 'income');
        stage = 1;
        selectedCat = null;
        selectedPlanId = null;
        paint();
      });
    });

    if (stage === 1) {
      box.querySelectorAll('[data-pick-cat]').forEach((el) => {
        el.addEventListener('click', () => {
          playSelection(Number(el.dataset.idx) || 0);
          selectedCat = catById(el.dataset.pickCat);
          if (!isInc && plans.length) {
            const matched = matchPlan(plans, '', noteVal, selectedCat.name);
            selectedPlanId = matched ? matched.id : null;
          }
          stage = 2;
          paint();
          setTimeout(() => box.querySelector('#mAmtInput')?.focus(), 40);
        });
      });
    } else {
      box.querySelector('#mBackCat').addEventListener('click', () => { stage = 1; paint(); });
      const amtEl = box.querySelector('#mAmtInput');
      const noteEl = box.querySelector('#mNoteInput');
      const saveBtn = box.querySelector('#mSaveBtn');
      amtEl.addEventListener('input', () => {
        amountVal = amtEl.value;
        const v = Number(amountVal) || 0;
        saveBtn.disabled = !(v > 0);
        // Live update limit badge without losing input focus
        const well = box.querySelector('.amount-well');
        const badgeEl = well.querySelector('.tnum');
        const signEl = well.querySelector('span[style*="26px"]');
        let cls = isInc ? 'income' : '';
        let txt = isInc ? '收入' : '支出';
        let col = isInc ? 'var(--green)' : 'var(--muted)';
        if (!isInc) {
          if (plan && plan.excludeDailyLimit) {
            const spent = monthPlanSpent(plan.id, chosenDate.slice(0, 7));
            const rem = plan.monthlyBudget - spent - v;
            if (rem < -0.005) { cls = 'over'; txt = `${plan.icon} 超计划预算 ¥${fmtCompact(-rem)}`; col = 'var(--over-red)'; }
            else { txt = `${plan.icon} 免计日限 · 剩 ¥${fmtCompact(Math.max(0, rem))}`; col = 'var(--blue)'; }
          } else if (dailyLimit > 0 && v > 0 && (dayStatus.countedExpense + v) > dailyLimit + 0.005) {
            cls = 'over'; txt = `将超当日上限 ¥${fmtCompact(dayStatus.countedExpense + v - dailyLimit)}`; col = 'var(--over-red)';
          }
        }
        well.className = `amount-well ${cls}`;
        badgeEl.textContent = txt;
        badgeEl.style.color = col;
        amtEl.style.color = cls === 'over' ? 'var(--over-red)' : isInc ? 'var(--green)' : 'var(--ink)';
        if (signEl) signEl.style.color = cls === 'over' ? 'var(--over-red)' : isInc ? 'var(--green)' : 'var(--muted)';
      });
      noteEl.addEventListener('input', () => { noteVal = noteEl.value; });
      box.querySelectorAll('.m-plan').forEach((b) => {
        b.addEventListener('click', () => {
          selectedPlanId = b.dataset.pid || null;
          paint();
        });
      });
      box.querySelectorAll('.m-qnote').forEach((b) => {
        b.addEventListener('click', () => {
          noteVal = b.dataset.tag;
          noteEl.value = noteVal;
          if (!isInc && plans.length && !selectedPlanId) {
            const m = matchPlan(plans, '', noteVal, selectedCat.name);
            if (m) { selectedPlanId = m.id; paint(); }
          }
        });
      });
      saveBtn.addEventListener('click', () => {
        const v = Number(amountVal);
        if (!Number.isFinite(v) || v <= 0) return;
        const rect = box.getBoundingClientRect();
        const now = new Date();
        const [yy, mm, dd] = chosenDate.split('-').map(Number);
        const ts = new Date(yy, mm - 1, dd, now.getHours(), now.getMinutes(), now.getSeconds()).getTime();
        commitRecordWithChoreography({
          id: `r_${Date.now()}_${Math.random().toString(36).slice(2, 6)}`,
          amount: v,
          merchant: '手动记账',
          note: noteVal.trim(),
          categoryId: selectedCat.id,
          paymentKind: '手动',
          entryType,
          planId: !isInc ? selectedPlanId : null,
          date: chosenDate,
          time: localTimeStr(now),
          ts
        }, rect, close);
      });
    }
  }
  paint();
}

// ===== Smoked Obsidian Floating Auto-Entry Card (Exact Android AuroraGlassCardView) =====
function openAuroraCard(payment) {
  const pool = categories.filter((c) => c.entryType === payment.entryType);
  const guessedId = guessCategoryId(payment, categories);
  const guessedIdx = Math.max(0, pool.findIndex((c) => c.id === guessedId));
  const guessedCat = pool[guessedIdx] || pool[0];
  const matched = payment.entryType === 'expense'
    ? matchPlan(plans, payment.merchant, payment.suggestedNote, guessedCat?.name || '')
    : null;
  activeCardState = {
    payment,
    pool,
    selectedIndex: guessedIdx,
    note: payment.suggestedNote || payment.merchant || '',
    planId: matched ? matched.id : null
  };
  document.getElementById('auroraOverlay').classList.add('show');
  renderAuroraCard(false);
}

function renderAuroraCard(withRipple = false) {
  const st = activeCardState;
  if (!st) return;
  const { payment, pool, selectedIndex, note, planId } = st;
  const isInc = payment.entryType === 'income';
  const plan = !isInc && planId ? planById(planId) : null;
  const todayStr = localDateStr(new Date());
  const todayStatus = computeDayLimitStatus(dayRecordsSorted(todayStr), plans, dailyLimit);
  let overLimit = false;
  let statusPillHtml = '';

  if (!isInc) {
    if (plan && plan.excludeDailyLimit) {
      const spent = monthPlanSpent(plan.id);
      const rem = plan.monthlyBudget - spent - payment.amount;
      if (rem < -0.005) {
        overLimit = true;
        statusPillHtml = `<span class="aurora-pill danger tnum">超计划预算 ¥${fmtCompact(-rem)}</span>`;
      } else {
        statusPillHtml = `<span class="aurora-pill ok tnum">免计日限额 · 剩 ¥${fmtCompact(Math.max(0, rem))}</span>`;
      }
    } else if (dailyLimit > 0 && (todayStatus.countedExpense + payment.amount) > dailyLimit + 0.005) {
      overLimit = true;
      statusPillHtml = `<span class="aurora-pill danger tnum">已超今日上限 · 超 ¥${fmtCompact(todayStatus.countedExpense + payment.amount - dailyLimit)}</span>`;
    }
  }

  const shell = document.getElementById('auroraShell');
  shell.className = `aurora-card-shell ${isInc ? 'income' : overLimit ? 'over' : ''}`;
  const card = document.getElementById('auroraCard');
  const ringStroke = isInc ? '#7aebb2' : '#ffffff';

  card.innerHTML = `
    <div class="aurora-head">
      <div class="aurora-amt tnum">${formatMoneyHtml(payment.amount, isInc ? '+' : '')}</div>
      <input class="aurora-note" id="auroraNoteInput" value="${escapeHtml(note)}" placeholder="✎ 备注" />
    </div>
    ${!isInc && (plans.length || statusPillHtml) ? `
      <div class="aurora-pills">
        ${plans.length ? `<button class="aurora-pill ${plan ? 'plan-on' : ''}" id="auroraCyclePlan">${plan ? `${plan.icon} ${escapeHtml(plan.name)} ↻` : '日常花销 ↻'}</button>` : ''}
        ${statusPillHtml}
      </div>
    ` : ''}
    <div class="prism-filament"></div>
    <div class="aurora-cat-list" id="auroraCatList">
      ${pool.map((c, idx) => {
        const active = idx === selectedIndex;
        return `<div class="aurora-cat-row ${active ? 'active' : ''}" data-idx="${idx}">
          <div class="orbital-slot">
            ${active ? `<svg class="orbital-svg" viewBox="0 0 50 50">
              <circle cx="25" cy="25" r="22" fill="${isInc ? 'rgba(122,235,178,0.12)' : 'rgba(255,255,255,0.10)'}" stroke="${isInc ? 'rgba(122,235,178,0.28)' : 'rgba(255,255,255,0.22)'}" stroke-width="0.9"/>
              <path d="M25 3 A22 22 0 0 1 46 31" fill="none" stroke="${ringStroke}" stroke-width="1.5" stroke-linecap="round"/>
              <path d="M18 46 A22 22 0 0 1 6 36" fill="none" stroke="${ringStroke}" stroke-opacity="0.45" stroke-width="1" stroke-linecap="round"/>
              <circle cx="46" cy="31" r="2.2" fill="${ringStroke}"/>
            </svg>` : ''}
            <span class="orbital-emoji">${c.icon}</span>
          </div>
          <div class="aurora-cat-name">${escapeHtml(c.name)}</div>
          ${active ? `<svg class="aurora-chev" width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="${ringStroke}" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M7 7l5 5-5 5" stroke-opacity="0.42"/><path d="M13 7l5 5-5 5"/></svg>` : ''}
        </div>`;
      }).join('')}
    </div>
    <div class="aurora-foot">
      <div class="wheel-dots">${pool.slice(0, 10).map((_, i) => `<span class="w-dot ${i === selectedIndex ? 'active' : ''}"></span>`).join('')}</div>
      <span style="font-size:11px;color:rgba(255,255,255,.46);">轻点当前分类确认记账</span>
    </div>
  `;

  if (withRipple) {
    const rip = document.createElement('div');
    rip.className = 'aurora-ripple';
    rip.style.left = '14px';
    rip.style.top = '112px';
    card.appendChild(rip);
    setTimeout(() => rip.remove(), 550);
  }

  const noteInp = card.querySelector('#auroraNoteInput');
  noteInp.addEventListener('input', () => { st.note = noteInp.value; });
  card.querySelector('#auroraCyclePlan')?.addEventListener('click', () => {
    if (!plans.length) return;
    if (!st.planId) st.planId = plans[0].id;
    else {
      const i = plans.findIndex((p) => p.id === st.planId);
      st.planId = i >= 0 && i + 1 < plans.length ? plans[i + 1].id : null;
    }
    playSelection(2);
    renderAuroraCard(false);
  });

  card.querySelectorAll('.aurora-cat-row').forEach((row) => {
    row.addEventListener('click', () => {
      const idx = Number(row.dataset.idx);
      if (idx === st.selectedIndex) {
        const chosen = st.pool[idx];
        const rect = shell.getBoundingClientRect();
        const now = new Date();
        const overlay = document.getElementById('auroraOverlay');
        commitRecordWithChoreography({
          id: `r_${Date.now()}_${Math.random().toString(36).slice(2, 6)}`,
          amount: st.payment.amount,
          merchant: st.payment.merchant,
          note: st.note.trim(),
          categoryId: chosen.id,
          paymentKind: st.payment.paymentKind,
          entryType: st.payment.entryType,
          planId: !isInc ? st.planId : null,
          date: localDateStr(now),
          time: localTimeStr(now),
          ts: now.getTime()
        }, rect, () => {
          overlay.classList.remove('show');
          activeCardState = null;
        });
      } else {
        st.selectedIndex = idx;
        playSelection(idx);
        renderAuroraCard(true);
      }
    });
  });

  const listEl = card.querySelector('#auroraCatList');
  if (listEl) {
    requestAnimationFrame(() => {
      const targetTop = Math.max(0, st.selectedIndex * 58 - Math.max(0, (listEl.clientHeight - 58) / 2));
      listEl.scrollTop = targetTop;
    });
  }
}

document.getElementById('auroraOverlay').addEventListener('click', (e) => {
  if (e.target.id === 'auroraOverlay') {
    e.currentTarget.classList.remove('show');
    activeCardState = null;
  }
});

// ===== TAB 0: 明细 (Home Screen — 1:1 Android MainActivity.buildRecords) =====
function renderRecordsTab(main) {
  const now = new Date();
  const ym = localDateStr(now).slice(0, 7);
  const todayStr = localDateStr(now);
  const monthTitle = `${now.getFullYear()}年${now.getMonth() + 1}月`;

  const monthRecs = records.filter((r) => String(r.date).startsWith(ym));
  const monthExp = monthRecs.filter((r) => r.entryType === 'expense').reduce((s, r) => s + r.amount, 0);
  const monthInc = monthRecs.filter((r) => r.entryType === 'income').reduce((s, r) => s + r.amount, 0);
  const todayStatus = computeDayLimitStatus(dayRecordsSorted(todayStr), plans, dailyLimit);

  // Monthly budget strip
  let budgetStripHtml = '';
  if (monthlyBudget > 0) {
    const rem = monthlyBudget - monthExp;
    const ratio = Math.min(1, monthExp / monthlyBudget);
    const daysInMonth = new Date(now.getFullYear(), now.getMonth() + 1, 0).getDate();
    const daysLeft = Math.max(1, daysInMonth - now.getDate() + 1);
    const over = rem < -0.005;
    const warn = !over && ratio >= 0.8;
    const barBg = over ? 'linear-gradient(90deg,#f87e72,#e8564a)' : warn ? 'linear-gradient(90deg,#f8bc5c,#ee9a30)' : 'linear-gradient(90deg,#7aebb2,#36d692)';
    budgetStripHtml = `
      <div class="hero-tile" id="btnBudgetStrip" style="margin-top:10px;">
        <div style="display:flex;justify-content:space-between;align-items:center;gap:6px;font-size:11.5px;color:${over ? '#ffb2aa' : '#e4f2eb'};">
          <span class="tnum" style="overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">${over ? `本月已超支 ¥${fmtCompact(-rem)}` : `月预算剩余 ¥${fmtCompact(rem)} · 日均可用 ¥${fmtCompact(Math.max(0, rem) / daysLeft)}`}</span>
          <span class="tnum" style="color:rgba(205,224,214,.76);">${Math.round(ratio * 100)}%</span>
        </div>
        <div class="bar-track on-dark" style="margin-top:7px;"><div class="bar-fill" style="width:${Math.round(ratio * 100)}%;background:${barBg};"></div></div>
      </div>`;
  } else {
    budgetStripHtml = `
      <div class="hero-tile" id="btnBudgetStrip" style="margin-top:10px;display:flex;justify-content:space-between;align-items:center;">
        <span style="font-size:11.5px;color:rgba(208,226,216,.78);">设置月度预算 · 自动计算每日可花额度</span>
        <span style="display:inline-flex;align-items:center;gap:2px;font-size:11.5px;font-weight:600;color:var(--mint-dark);">去设置 ${chevRightSvg('#7aebb2', 12)}</span>
      </div>`;
  }

  // Daily limit strip
  let dailyStripHtml = '';
  if (dailyLimit > 0) {
    const rem = dailyLimit - todayStatus.countedExpense;
    const pct = Math.min(100, Math.round((todayStatus.countedExpense / dailyLimit) * 100));
    const over = todayStatus.over;
    const planSuffix = todayStatus.planExcludedExpense > 0.004 ? ` · 另有计划 ¥${fmtCompact(todayStatus.planExcludedExpense)}` : '';
    const barBg = over ? 'linear-gradient(90deg,#fc766c,#e8443a)' : pct >= 80 ? 'linear-gradient(90deg,#f8bc5c,#ee9a30)' : 'linear-gradient(90deg,#7aebb2,#36d692)';
    dailyStripHtml = `
      <div class="hero-tile ${over ? 'over-tile' : ''}" id="btnDailyStrip" style="margin-top:8px;">
        <div style="display:flex;justify-content:space-between;align-items:center;gap:6px;font-size:11.5px;color:${over ? '#ffbcB6' : '#e4f2eb'};">
          <span class="tnum" style="overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">${over ? `日常已超额 ¥${fmtCompact(-rem)}（上限 ¥${fmtCompact(dailyLimit)}${planSuffix}）` : `日常剩余 ¥${fmtCompact(Math.max(0, rem))}（上限 ¥${fmtCompact(dailyLimit)}${planSuffix}）`}</span>
          <span class="tnum" style="color:${over ? 'var(--over-dark)' : 'rgba(205,224,214,.76)'};">${Math.round((todayStatus.countedExpense / dailyLimit) * 100)}%</span>
        </div>
        <div class="bar-track on-dark" style="margin-top:7px;"><div class="bar-fill" style="width:${pct}%;background:${barBg};"></div></div>
      </div>`;
  }

  // Collapsible special plans frosted card beneath hero (defaults collapsed so today's records stay prominent)
  let plansCardHtml = '';
  if (plans.length && !searchExpanded) {
    const totB = plans.reduce((s, p) => s + p.monthlyBudget, 0);
    const totS = plans.reduce((s, p) => s + monthPlanSpent(p.id), 0);
    const anyOver = plans.some((p) => monthPlanSpent(p.id) > p.monthlyBudget + 0.005);
    plansCardHtml = `
      <div class="glass-card" style="padding:12px 14px 12px 16px;margin-top:12px;border-radius:22px;">
        <div id="plansToggleHeader" style="display:flex;align-items:center;gap:6px;cursor:pointer;">
          <strong style="font-size:14px;flex-shrink:0;">本月专项计划</strong>
          <span style="font-size:10.5px;font-weight:${anyOver ? 700 : 500};padding:2px 6px;border-radius:99px;background:${anyOver ? 'var(--over-soft)' : 'var(--surface-subtle)'};color:${anyOver ? 'var(--over-red)' : 'var(--muted)'};flex-shrink:0;">${anyOver ? `${plans.length}项 · 超预算` : `${plans.length}项`}</span>
          <span class="tnum" style="flex:1;min-width:0;font-size:11.5px;font-weight:${anyOver ? 700 : 500};color:${anyOver ? 'var(--over-red)' : 'var(--muted)'};overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">¥${fmtCompact(totS)} / ¥${fmtCompact(totB)}</span>
          <button id="btnManagePlansInline" style="border:none;border-radius:99px;padding:3.5px 9px;font-size:11.5px;font-weight:600;background:var(--green-soft);color:var(--green);cursor:pointer;flex-shrink:0;">管理</button>
          <span style="display:grid;place-items:center;flex-shrink:0;">${chevDownSvg('#6a7b72', 14, plansCardExpanded)}</span>
        </div>
        ${plansCardExpanded ? `<div style="margin-top:10px;">
          ${plans.map((p, idx) => {
            const spent = monthPlanSpent(p.id);
            const over = spent > p.monthlyBudget + 0.005;
            const pct = Math.min(100, Math.round((spent / Math.max(1, p.monthlyBudget)) * 100));
            return `<div data-plan-detail="${p.id}" style="padding:9px 10px;border-radius:16px;background:${over ? 'rgba(254,234,232,.55)' : 'var(--surface-subtle)'};margin-bottom:${idx < plans.length - 1 ? 8 : 0}px;cursor:pointer;">
              <div style="display:flex;align-items:center;gap:8px;">
                <span style="width:30px;height:30px;border-radius:10px;display:grid;place-items:center;font-size:16px;background:${over ? 'var(--over-soft)' : p.accent + '1c'};">${p.icon}</span>
                <span style="font-size:13.5px;font-weight:600;">${escapeHtml(p.name)}</span>
                ${p.excludeDailyLimit ? `<span class="tag-plan" style="background:${over ? 'var(--over-soft)' : p.accent + '1a'};color:${over ? 'var(--over-red)' : p.accent};">免计日限</span>` : ''}
                <span class="tnum" style="margin-left:auto;font-size:11.5px;color:${over ? 'var(--over-red)' : 'var(--muted)'};font-weight:${over ? 700 : 500};">¥${fmtCompact(spent)} / ¥${fmtCompact(p.monthlyBudget)} · ${over ? '超 ¥' + fmtCompact(spent - p.monthlyBudget) : '剩 ¥' + fmtCompact(Math.max(0, p.monthlyBudget - spent))}</span>
              </div>
              <div class="bar-track" style="margin-top:7px;"><div class="bar-fill" style="width:${pct}%;background:${over ? 'var(--over-red)' : p.accent};"></div></div>
            </div>`;
          }).join('')}
        </div>` : ''}
      </div>`;
  }

  // Filter / Group records by day
  const q = searchExpanded ? searchQuery.trim().toLowerCase() : '';
  const filtered = q
    ? records.filter((r) => `${r.note || ''} ${r.merchant || ''} ${catById(r.categoryId).name} ${planById(r.planId)?.name || ''}`.toLowerCase().includes(q))
    : records;

  let recordsListHtml = '';
  if (filtered.length === 0) {
    recordsListHtml = `<div style="text-align:center;color:var(--muted);font-size:14px;padding:44px 12px;">
      ${q ? '未找到相关备注记录' : '暂无记录 · 付款后自动记账或点底部「＋」开始记账'}
    </div>`;
  } else if (q) {
    recordsListHtml = `<div style="margin-top:8px;">${filtered.map((r) => renderRecordCardHtml(r, null, true)).join('')}</div>`;
  } else {
    const groups = new Map();
    const sortedAll = [...filtered].sort((a, b) => recTimestamp(b) - recTimestamp(a));
    for (const r of sortedAll) {
      if (!groups.has(r.date)) groups.set(r.date, []);
      groups.get(r.date).push(r);
    }
    let first = true;
    for (const [dateStr, dayList] of groups) {
      const st = computeDayLimitStatus(dayRecordsSorted(dateStr), plans, dailyLimit);
      const dayInc = dayList.filter((r) => r.entryType === 'income').reduce((s, r) => s + r.amount, 0);
      recordsListHtml += `
        <div class="day-head ${first ? 'first' : ''}">
          <span class="day-title ${st.over ? 'over' : ''}">${dayGroupTitle(dateStr)}</span>
          ${st.totalExpense > 0.004 ? `<span class="day-sum tnum ${st.over ? 'over' : ''}">支 ¥${st.totalExpense.toFixed(2)}</span>` : ''}
          ${st.planExcludedExpense > 0.004 ? `<span class="tag-plan tnum">含计划 ¥${fmtCompact(st.planExcludedExpense)}</span>` : ''}
          ${st.over ? `<span class="tag-over tnum">超额 ¥${fmtCompact(st.excess)}</span>` : ''}
          ${dayInc > 0.004 ? `<span class="day-sum tnum">收 +¥${dayInc.toFixed(2)}</span>` : ''}
        </div>
        ${dayList.map((r) => renderRecordCardHtml(r, st.overIds, false)).join('')}
      `;
      first = false;
    }
  }

  main.innerHTML = `
    <div class="page-head">
      <h1 class="page-title">明细</h1>
      <button class="icon-circle-btn" id="btnToggleSearch" aria-label="${searchExpanded ? '关闭搜索' : '搜索备注'}">${searchSvg(searchExpanded)}</button>
    </div>

    ${searchExpanded ? `
      <div class="search-bar">
        ${searchSvg(false)}
        <input id="recSearchInput" placeholder="搜索备注、商家、分类或计划" value="${escapeHtml(searchQuery)}" />
        ${searchQuery ? `<button id="btnClearSearch" style="border:none;background:transparent;color:var(--muted);cursor:pointer;padding:4px;">${searchSvg(true)}</button>` : ''}
      </div>
    ` : `
      <div class="obsidian-card">
        <div style="display:flex;align-items:center;gap:6px;">
          <span style="flex:1;font-size:12px;color:rgba(206,212,220,.72);">${monthTitle} · 本月支出</span>
          <button class="pill-obsidian" id="heroPlanPill" style="color:#dae2f6;">专项计划</button>
          <button class="pill-obsidian" id="heroCalPill">账单日历 ${chevRightSvg('#ffffff', 12)}</button>
        </div>
        <div class="tnum" style="font-size:35px;font-weight:700;letter-spacing:-.03em;margin:8px 0 14px;">${formatMoneyHtml(monthExp)}</div>
        <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:8px;">
          <div class="hero-tile" id="heroTodayTile">
            <div style="font-size:10.5px;color:rgba(198,218,208,.72);">${todayStatus.over ? '今日超额' : '今日支出'}</div>
            <div class="tnum" style="font-size:13.5px;font-weight:700;margin-top:3px;color:${todayStatus.over ? 'var(--over-dark)' : '#fff'};overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">¥${todayStatus.totalExpense.toFixed(2)}</div>
          </div>
          <div class="hero-tile">
            <div style="font-size:10.5px;color:rgba(198,218,208,.72);">本月收入</div>
            <div class="tnum" style="font-size:13.5px;font-weight:700;margin-top:3px;color:var(--mint-dark);overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">+¥${monthInc.toFixed(2)}</div>
          </div>
          <div class="hero-tile">
            <div style="font-size:10.5px;color:rgba(198,218,208,.72);">本月笔数</div>
            <div class="tnum" style="font-size:13.5px;font-weight:700;margin-top:3px;color:#e0ece6;">${monthRecs.length} 笔</div>
          </div>
        </div>
        ${budgetStripHtml}
        ${dailyStripHtml}
      </div>
    `}

    ${plansCardHtml}
    <div id="recordsListHost" style="margin-top:6px;">${recordsListHtml}</div>
  `;

  main.querySelector('#btnToggleSearch').addEventListener('click', () => {
    searchExpanded = !searchExpanded;
    if (!searchExpanded) searchQuery = '';
    render();
    if (searchExpanded) main.querySelector('#recSearchInput')?.focus();
  });
  if (searchExpanded) {
    const inp = main.querySelector('#recSearchInput');
    inp.addEventListener('input', () => { searchQuery = inp.value; render(); const el = document.querySelector('#recSearchInput'); if (el) { el.focus(); el.setSelectionRange(el.value.length, el.value.length); } });
    main.querySelector('#btnClearSearch')?.addEventListener('click', () => { searchQuery = ''; render(); });
  } else {
    main.querySelector('#heroPlanPill').addEventListener('click', openPlansManagerSheet);
    main.querySelector('#heroCalPill').addEventListener('click', () => switchTab('calendar'));
    main.querySelector('#heroTodayTile').addEventListener('click', openDailyLimitSheet);
    main.querySelector('#btnBudgetStrip').addEventListener('click', openMonthlyBudgetSheet);
    main.querySelector('#btnDailyStrip')?.addEventListener('click', openDailyLimitSheet);
    main.querySelector('#plansToggleHeader')?.addEventListener('click', () => {
      plansCardExpanded = !plansCardExpanded;
      localStorage.setItem(PLANS_EXPANDED_KEY, plansCardExpanded ? '1' : '0');
      render();
    });
    main.querySelector('#btnManagePlansInline')?.addEventListener('click', (e) => {
      e.stopPropagation();
      openPlansManagerSheet();
    });
    main.querySelectorAll('[data-plan-detail]').forEach((el) => {
      el.addEventListener('click', () => {
        const p = plans.find((x) => x.id === el.dataset.planDetail);
        if (p) openPlanDetailSheet(p);
      });
    });
  }
  bindRecordCards(main.querySelector('#recordsListHost'));
}

// ===== TAB 1: 统计 (Exact Android MainActivity.buildStatistics) =====
function statsRange(period, offset) {
  const now = new Date();
  if (period === 0) {
    const s = new Date(now.getFullYear(), now.getMonth(), now.getDate() + offset, 0, 0, 0, 0);
    const e = new Date(s.getFullYear(), s.getMonth(), s.getDate() + 1, 0, 0, 0, 0);
    const ps = new Date(s.getFullYear(), s.getMonth(), s.getDate() - 1, 0, 0, 0, 0);
    return { start: s.getTime(), end: e.getTime(), prevStart: ps.getTime(), prevEnd: s.getTime(), compareLabel: '较昨日' };
  }
  if (period === 1) {
    const dow = (now.getDay() + 6) % 7; // Mon=0
    const s = new Date(now.getFullYear(), now.getMonth(), now.getDate() - dow + offset * 7, 0, 0, 0, 0);
    const e = new Date(s.getFullYear(), s.getMonth(), s.getDate() + 7, 0, 0, 0, 0);
    const ps = new Date(s.getFullYear(), s.getMonth(), s.getDate() - 7, 0, 0, 0, 0);
    return { start: s.getTime(), end: e.getTime(), prevStart: ps.getTime(), prevEnd: s.getTime(), compareLabel: '较上周' };
  }
  if (period === 2) {
    const s = new Date(now.getFullYear(), now.getMonth() + offset, 1, 0, 0, 0, 0);
    const e = new Date(s.getFullYear(), s.getMonth() + 1, 1, 0, 0, 0, 0);
    const ps = new Date(s.getFullYear(), s.getMonth() - 1, 1, 0, 0, 0, 0);
    return { start: s.getTime(), end: e.getTime(), prevStart: ps.getTime(), prevEnd: s.getTime(), compareLabel: '较上月' };
  }
  const s = new Date(now.getFullYear() + offset, 0, 1, 0, 0, 0, 0);
  const e = new Date(s.getFullYear() + 1, 0, 1, 0, 0, 0, 0);
  const ps = new Date(s.getFullYear() - 1, 0, 1, 0, 0, 0, 0);
  return { start: s.getTime(), end: e.getTime(), prevStart: ps.getTime(), prevEnd: s.getTime(), compareLabel: '较上年' };
}

function renderStatsTab(main) {
  const offset = statsOffsets[statsPeriod];
  const { start, end, prevStart, prevEnd, compareLabel } = statsRange(statsPeriod, offset);
  const showingInc = statsEntryType === 'income';
  const inRange = records.filter((r) => {
    const ts = recTimestamp(r);
    return r.entryType === statsEntryType && ts >= start && ts < end;
  });
  const prevTotal = records
    .filter((r) => { const ts = recTimestamp(r); return r.entryType === statsEntryType && ts >= prevStart && ts < prevEnd; })
    .reduce((s, r) => s + r.amount, 0);
  const total = inRange.reduce((s, r) => s + r.amount, 0);

  // Period header text & prefix
  const sd = new Date(start);
  const ed = new Date(end - 1);
  const wdNames = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];
  let rangeText = '', periodPrefix = '';
  if (statsPeriod === 0) {
    const tag = offset === 0 ? '今天' : offset === -1 ? '昨天' : wdNames[sd.getDay()];
    rangeText = `${tag} · ${sd.getMonth() + 1}月${sd.getDate()}日`;
    periodPrefix = offset === 0 ? '今日' : offset === -1 ? '昨日' : `${sd.getMonth() + 1}月${sd.getDate()}日`;
  } else if (statsPeriod === 1) {
    const pfx = offset === 0 ? '本周 · ' : offset === -1 ? '上周 · ' : '';
    rangeText = `${pfx}${sd.getMonth() + 1}月${sd.getDate()}日 – ${ed.getMonth() + 1}月${ed.getDate()}日`;
    periodPrefix = offset === 0 ? '本周' : offset === -1 ? '上周' : '当周';
  } else if (statsPeriod === 2) {
    rangeText = `${offset === 0 ? '本月 · ' : ''}${sd.getFullYear()}年${sd.getMonth() + 1}月`;
    periodPrefix = offset === 0 ? '本月' : `${sd.getMonth() + 1}月`;
  } else {
    rangeText = `${offset === 0 ? '今年 · ' : ''}${sd.getFullYear()}年`;
    periodPrefix = offset === 0 ? '今年' : `${sd.getFullYear()}年`;
  }

  // Group by category
  const byCat = new Map();
  for (const r of inRange) {
    if (!byCat.has(r.categoryId)) byCat.set(r.categoryId, { cat: catById(r.categoryId), amount: 0, items: [] });
    const g = byCat.get(r.categoryId);
    g.amount += r.amount;
    g.items.push(r);
  }
  const catGroups = [...byCat.values()].sort((a, b) => b.amount - a.amount);
  const stripSlices = catGroups.map((g) => ({ amount: g.amount, color: catAccent(g.cat) }));

  // Delta comparison badge
  let deltaHtml = '';
  if (inRange.length > 0 && prevTotal > 0.01) {
    const pct = ((total - prevTotal) / prevTotal) * 100;
    const up = pct >= 0;
    const tint = showingInc ? (up ? 'var(--mint-dark)' : '#ffa89e') : (up ? '#ffa89e' : 'var(--mint-dark)');
    deltaHtml = `<div class="tnum" style="font-size:11px;font-weight:700;color:${tint};margin-top:5px;">${compareLabel} ${up ? '↑' : '↓'}${Math.min(999, Math.round(Math.abs(pct)))}%</div>`;
  }

  // Yearly 12-month breakdown
  let yearlyHtml = '';
  if (statsPeriod === 3) {
    const mVals = new Array(12).fill(0);
    for (const r of inRange) mVals[new Date(recTimestamp(r)).getMonth()] += r.amount;
    const mMax = Math.max(1, ...mVals);
    const curM = offset === 0 ? new Date().getMonth() : -1;
    yearlyHtml = `
      <div class="glass-card" style="padding:16px;margin-top:14px;">
        <div style="font-size:14px;font-weight:700;margin-bottom:10px;">月度明细</div>
        ${mVals.map((val, m) => {
          const isCur = m === curM;
          const wPct = Math.round((val / mMax) * 100);
          return `<div style="display:flex;align-items:center;gap:10px;padding:5px 0;">
            <span class="tnum" style="width:36px;font-size:12.5px;color:${isCur ? 'var(--green)' : 'var(--ink)'};font-weight:${isCur ? 700 : 500};">${m + 1}月</span>
            <div class="bar-track" style="flex:1;height:6px;"><div class="bar-fill" style="width:${wPct}%;background:${isCur ? 'linear-gradient(90deg,var(--green),var(--green-bright))' : 'linear-gradient(90deg,#a4ada8,#bec6c1)'};"></div></div>
            <span class="tnum" style="width:82px;text-align:right;font-size:12px;color:${val > 0 ? 'var(--ink)' : 'var(--muted)'};font-weight:${isCur ? 700 : 500};">¥${val.toFixed(2)}</span>
          </div>`;
        }).join('')}
      </div>`;
  }

  main.innerHTML = `
    <div class="page-head">
      <h1 class="page-title">统计</h1>
      <div class="glass-track" style="width:128px;border-radius:20px;">
        <button class="glass-seg-btn ${!showingInc ? 'active' : ''}" data-stype="expense" style="height:32px;font-size:12.5px;">支出</button>
        <button class="glass-seg-btn ${showingInc ? 'active' : ''}" data-stype="income" style="height:32px;font-size:12.5px;">收入</button>
      </div>
    </div>

    <div class="glass-track" style="margin-bottom:12px;">
      ${['日', '周', '月', '年'].map((lbl, idx) => `<button class="glass-seg-btn ${statsPeriod === idx ? 'active' : ''}" data-speriod="${idx}">${lbl}</button>`).join('')}
    </div>

    <div class="obsidian-card" id="statsHeroCard" style="padding:14px 18px 14px;margin-bottom:14px;">
      <div style="display:flex;align-items:center;gap:8px;">
        <button class="pill-obsidian" id="stPrev" style="width:30px;height:30px;padding:0;justify-content:center;">${chevLeftSvg('#ffffff', 13)}</button>
        <button id="stRangeCenter" class="tnum" style="flex:1;height:30px;border:none;background:transparent;color:rgba(244,246,250,.94);font-size:12.5px;font-weight:600;cursor:pointer;">${rangeText}</button>
        <button class="pill-obsidian" id="stNext" style="width:30px;height:30px;padding:0;justify-content:center;opacity:${offset < 0 ? 1 : 0.35};" ${offset < 0 ? '' : 'disabled'}>${chevRightSvg('#ffffff', 13)}</button>
      </div>

      <div style="display:flex;align-items:flex-end;justify-content:space-between;gap:10px;margin:14px 0 8px;">
        <div>
          <div style="font-size:11.5px;color:rgba(206,212,220,.72);">${periodPrefix}总${showingInc ? '收入' : '支出'}</div>
          <div class="tnum" style="font-size:33px;font-weight:700;letter-spacing:-.03em;margin-top:3px;color:${showingInc ? 'var(--mint-dark)' : '#fff'};">${formatMoneyHtml(total)}</div>
        </div>
        <div style="text-align:right;">
          <div class="pill-obsidian tnum" style="cursor:default;font-size:11px;color:rgba(232,236,242,.88);">${inRange.length ? `${inRange.length} 笔 · 均 ¥${fmtCompact(total / inRange.length)}` : '0 笔记录'}</div>
          ${deltaHtml}
        </div>
      </div>

      <canvas id="spendingCurveCanvas" style="width:100%;height:124px;display:block;touch-action:none;"></canvas>
    </div>

    <div class="glass-card" style="padding:14px 16px 12px;border-radius:26px;">
      ${catGroups.length ? `
        <div style="display:flex;align-items:center;justify-content:space-between;padding:2px 0 10px;">
          <strong style="font-size:14px;">${showingInc ? '收入构成' : '支出构成'}</strong>
          <span style="font-size:11.5px;color:var(--subtle);">点开查看明细</span>
        </div>
        <canvas id="proportionStripCanvas" style="width:100%;height:8px;display:block;margin-bottom:8px;"></canvas>
        ${catGroups.map((g, idx) => {
          const pct = total > 0 ? (g.amount / total) * 100 : 0;
          const acc = catAccent(g.cat);
          const expanded = expandedStatsCatId === g.cat.id;
          return `
            ${idx > 0 ? '<div class="stats-cat-divider"></div>' : ''}
            <div class="stats-cat-row" data-exp-cat="${g.cat.id}">
              <div class="cat-orb" style="width:42px;height:42px;border-radius:15px;font-size:20px;background:${catPastel(g.cat)};">${g.cat.icon}</div>
              <div style="flex:1;min-width:0;">
                <div style="display:flex;align-items:center;gap:6px;">
                  <span style="font-size:14.5px;font-weight:600;">${escapeHtml(g.cat.name)}</span>
                  <span style="font-size:10.5px;color:var(--muted);background:var(--surface-orb);padding:1.5px 6px;border-radius:7px;">${g.items.length}笔</span>
                  <span class="tnum" style="margin-left:auto;font-size:11.5px;color:var(--subtle);">${pct.toFixed(1)}%</span>
                  <span class="tnum" style="font-size:14.5px;font-weight:700;">¥${g.amount.toFixed(2)}</span>
                  ${chevDownSvg('#94a09a', 14, expanded)}
                </div>
                <div class="bar-track" style="margin-top:8px;height:6px;"><div class="bar-fill" style="width:${Math.max(2, Math.round(pct))}%;background:${acc};"></div></div>
              </div>
            </div>
            ${expanded ? `
              <div class="stats-sub-list">
                ${g.items.sort((a, b) => recTimestamp(b) - recTimestamp(a)).map((r) => {
                  const p = planById(r.planId);
                  return `<div class="stats-sub-item" data-sub-rec="${r.id}">
                    <div style="min-width:0;flex:1;">
                      <div style="font-size:13.5px;font-weight:600;display:flex;align-items:center;gap:5px;">
                        <span style="overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">${escapeHtml(r.note || r.merchant || g.cat.name)}</span>
                        ${p ? `<span class="tag-plan">${p.icon} ${escapeHtml(p.name)}</span>` : ''}
                      </div>
                      <div style="font-size:11px;color:var(--muted);margin-top:2px;">${statsPeriod === 0 ? r.time : `${String(r.date).slice(5)} ${r.time}`} · ${escapeHtml(r.merchant || '手动')}</div>
                    </div>
                    <strong class="tnum" style="font-size:13.5px;">¥${r.amount.toFixed(2)}</strong>
                  </div>`;
                }).join('')}
              </div>` : ''}
          `;
        }).join('')}
      ` : `<div style="text-align:center;color:var(--muted);font-size:14px;padding:34px 0;">${showingInc ? '该时段暂无收入' : '该时段暂无支出'}</div>`}
    </div>
    ${yearlyHtml}
  `;

  // Bind stats controls
  main.querySelectorAll('[data-stype]').forEach((b) => b.addEventListener('click', () => {
    statsEntryType = b.dataset.stype; expandedStatsCatId = null; render();
  }));
  main.querySelectorAll('[data-speriod]').forEach((b) => b.addEventListener('click', () => {
    const p = Number(b.dataset.speriod);
    if (statsPeriod === p) statsOffsets[p] = 0; else statsPeriod = p;
    expandedStatsCatId = null; render();
  }));
  main.querySelector('#stPrev').addEventListener('click', () => { statsOffsets[statsPeriod]--; expandedStatsCatId = null; render(); });
  main.querySelector('#stNext').addEventListener('click', () => { if (statsOffsets[statsPeriod] < 0) { statsOffsets[statsPeriod]++; expandedStatsCatId = null; render(); } });
  main.querySelector('#stRangeCenter').addEventListener('click', () => {
    if (statsOffsets[statsPeriod] < 0) { statsOffsets[statsPeriod] = 0; render(); }
    else switchTab('calendar');
  });
  main.querySelectorAll('[data-exp-cat]').forEach((el) => el.addEventListener('click', () => {
    expandedStatsCatId = expandedStatsCatId === el.dataset.expCat ? null : el.dataset.expCat;
    render();
  }));
  main.querySelectorAll('[data-sub-rec]').forEach((el) => el.addEventListener('click', () => {
    const r = records.find((x) => x.id === el.dataset.subRec);
    if (r) openRecordEditorSheet(r);
  }));

  // Build curve series & mount HiDPI interactive spline canvas
  let values = [], labels = [], fullLabels = [], defaultHighlight = -1;
  if (statsPeriod === 0) {
    values = new Array(6).fill(0);
    labels = ['0点', '4点', '8点', '12点', '16点', '20点'];
    fullLabels = ['凌晨', '清晨', '上午', '午间', '下午', '晚间'];
    for (const r of inRange) {
      const hr = new Date(recTimestamp(r)).getHours();
      values[Math.min(5, Math.floor(hr / 4))] += r.amount;
    }
  } else if (statsPeriod === 1) {
    values = new Array(7).fill(0);
    labels = ['一', '二', '三', '四', '五', '六', '日'];
    fullLabels = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    const todayStr = localDateStr(new Date());
    for (let i = 0; i < 7; i++) {
      const d = new Date(start + i * 86400000);
      const ds = localDateStr(d);
      if (ds === todayStr) defaultHighlight = i;
      values[i] = inRange.filter((r) => r.date === ds).reduce((s, r) => s + r.amount, 0);
    }
  } else if (statsPeriod === 2) {
    const dim = new Date(sd.getFullYear(), sd.getMonth() + 1, 0).getDate();
    values = new Array(dim).fill(0);
    labels = new Array(dim).fill('');
    fullLabels = new Array(dim).fill('');
    for (let i = 0; i < dim; i++) {
      const day = i + 1;
      fullLabels[i] = `${sd.getMonth() + 1}月${day}日`;
      labels[i] = (day === 1 || day === 8 || day === 15 || day === 22 || day === dim) ? `${day}日` : '';
      const ds = `${sd.getFullYear()}-${String(sd.getMonth() + 1).padStart(2, '0')}-${String(day).padStart(2, '0')}`;
      values[i] = inRange.filter((r) => r.date === ds).reduce((s, r) => s + r.amount, 0);
    }
  } else {
    values = new Array(12).fill(0);
    labels = new Array(12).fill('');
    fullLabels = new Array(12).fill('');
    if (offset === 0) defaultHighlight = new Date().getMonth();
    for (let i = 0; i < 12; i++) {
      fullLabels[i] = `${i + 1}月`;
      labels[i] = [0, 2, 4, 6, 8, 11].includes(i) ? `${i + 1}月` : '';
    }
    for (const r of inRange) values[new Date(recTimestamp(r)).getMonth()] += r.amount;
  }

  mountSpendingCurve(main.querySelector('#spendingCurveCanvas'), {
    values, labels, fullLabels, defaultHighlight, income: showingInc
  });
  const stripEl = main.querySelector('#proportionStripCanvas');
  if (stripEl) drawProportionStrip(stripEl, stripSlices, total);
}

// ===== TAB 2: 日历 (Exact Android CalendarLedgerView) =====
function renderCalendarTab(main) {
  const today = new Date();
  const isTodaySelected = today.getFullYear() === calYear && today.getMonth() + 1 === calMonth && today.getDate() === calSelectedDay;
  const daysInMonth = new Date(calYear, calMonth, 0).getDate();
  calSelectedDay = Math.max(1, Math.min(daysInMonth, calSelectedDay));
  const firstDowMon = (new Date(calYear, calMonth - 1, 1).getDay() + 6) % 7; // Mon=0..Sun=6
  const ym = `${calYear}-${String(calMonth).padStart(2, '0')}`;
  const monthRecs = records.filter((r) => String(r.date).startsWith(ym));

  let monthExp = 0, monthInc = 0, spendingDays = 0, peakDay = 0, peakAmt = 0;
  const dayData = new Array(daysInMonth + 1);
  for (let d = 1; d <= daysInMonth; d++) {
    const ds = `${ym}-${String(d).padStart(2, '0')}`;
    const list = dayRecordsSorted(ds);
    const st = computeDayLimitStatus(list, plans, dailyLimit);
    const inc = list.filter((r) => r.entryType === 'income').reduce((s, r) => s + r.amount, 0);
    monthExp += st.totalExpense;
    monthInc += inc;
    if (st.totalExpense > 0.004) {
      spendingDays++;
      if (st.totalExpense > peakAmt) { peakAmt = st.totalExpense; peakDay = d; }
    }
    dayData[d] = { d, ds, list, st, inc };
  }
  const avgExp = spendingDays > 0 ? monthExp / spendingDays : 0;
  const balance = monthInc - monthExp;
  const todayDay = (today.getFullYear() === calYear && today.getMonth() + 1 === calMonth) ? today.getDate() : -1;

  const sel = dayData[calSelectedDay];
  const selWd = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'][new Date(calYear, calMonth - 1, calSelectedDay).getDay()];

  let cellsHtml = '';
  for (let i = 0; i < firstDowMon; i++) cellsHtml += '<div></div>';
  for (let d = 1; d <= daysInMonth; d++) {
    const info = dayData[d];
    const selected = d === calSelectedDay;
    const isToday = d === todayDay;
    const over = info.st.over;
    const hasRec = info.list.length > 0;
    const incomeOnly = info.st.totalExpense <= 0.004 && info.inc > 0.004;
    let compact = '';
    if (info.st.totalExpense > 0.004) compact = `−${fmtCompactCell(info.st.totalExpense)}`;
    else if (info.inc > 0.004) compact = `+${fmtCompactCell(info.inc)}`;

    let indColor = 'transparent';
    if (hasRec) {
      if (selected) indColor = over ? 'var(--over-dark)' : incomeOnly ? 'var(--mint-dark)' : 'rgba(255,255,255,.76)';
      else if (over) indColor = 'var(--over-red)';
      else if (incomeOnly) indColor = 'var(--green)';
      else if (avgExp > 0 && info.st.totalExpense >= avgExp * 1.5) indColor = 'var(--coral)';
      else if (avgExp > 0 && info.st.totalExpense >= avgExp * 0.8) indColor = 'var(--amber)';
      else indColor = '#a2d2b7';
    }
    cellsHtml += `
      <div class="cal-cell ${hasRec ? 'has-rec' : ''} ${isToday ? 'today' : ''} ${over ? 'over' : ''} ${incomeOnly ? 'income-only' : ''} ${selected ? 'selected' : ''}" data-cal-day="${d}">
        <span class="cal-num tnum">${d}</span>
        <span class="cal-amt tnum">${compact}</span>
        <span class="cal-ind" style="background:${indColor};"></span>
      </div>`;
  }

  main.innerHTML = `
    <div class="page-head">
      <h1 class="page-title">账单日历</h1>
      ${isTodaySelected ? '' : `<button id="btnCalToday" style="height:34px;padding:0 12px;border-radius:17px;border:1px solid rgba(31,138,86,.30);background:var(--green-soft);color:var(--green);font-size:12px;font-weight:600;cursor:pointer;">回到今天</button>`}
    </div>

    <div class="forest-hero-card" style="margin-bottom:10px;">
      <div style="display:flex;align-items:center;gap:8px;">
        <button class="pill-obsidian" id="calPrevM" style="width:34px;height:34px;padding:0;justify-content:center;">${chevLeftSvg('#fff', 14)}</button>
        <div class="tnum" style="flex:1;text-align:center;font-size:16.5px;font-weight:600;">${calYear}年${calMonth}月</div>
        <button class="pill-obsidian" id="calNextM" style="width:34px;height:34px;padding:0;justify-content:center;">${chevRightSvg('#fff', 14)}</button>
      </div>
      <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:7px;margin:12px 0 10px;">
        <div class="hero-tile" style="text-align:center;">
          <div style="font-size:10.5px;color:rgba(198,218,208,.72);">月支出</div>
          <div class="tnum" style="font-size:14px;font-weight:600;margin-top:4px;">¥${monthExp.toFixed(2)}</div>
        </div>
        <div class="hero-tile" style="text-align:center;">
          <div style="font-size:10.5px;color:rgba(198,218,208,.72);">月收入</div>
          <div class="tnum" style="font-size:14px;font-weight:600;margin-top:4px;color:var(--mint-dark);">+¥${monthInc.toFixed(2)}</div>
        </div>
        <div class="hero-tile" style="text-align:center;">
          <div style="font-size:10.5px;color:rgba(198,218,208,.72);">月结余</div>
          <div class="tnum" style="font-size:14px;font-weight:600;margin-top:4px;color:#e0ece6;">${balance > 0.004 ? '+' : balance < -0.004 ? '−' : ''}¥${Math.abs(balance).toFixed(2)}</div>
        </div>
      </div>
      <div style="display:flex;align-items:center;justify-content:space-between;gap:8px;">
        <span class="tnum" style="font-size:11.5px;color:rgba(212,224,218,.80);">
          ${monthRecs.length === 0 ? '本月暂无记账记录' : spendingDays === 0 ? `本月共 ${monthRecs.length} 笔收入` : `消费 ${spendingDays} 天 · 日均 ¥${avgExp.toFixed(2)}`}
        </span>
        ${peakDay > 0 ? `<button class="pill-obsidian" id="btnPeakDay" style="color:#f4d198;padding:4px 9px;font-size:11px;">峰值 ${peakDay}日 ${chevRightSvg('#f4d198', 11)}</button>` : ''}
      </div>
    </div>

    <div class="glass-card" style="padding:10px 8px 9px;margin-bottom:14px;">
      <div class="cal-weekdays">
        ${['一','二','三','四','五','六','日'].map((w, i) => `<div class="cal-wd ${i >= 5 ? 'wknd' : ''}">${w}</div>`).join('')}
      </div>
      <div class="cal-grid" style="margin-top:4px;">${cellsHtml}</div>
      <div class="cal-legend">
        <span class="cal-legend-item"><span class="cal-legend-dot" style="background:#a2d2b7;"></span>轻量</span>
        <span class="cal-legend-item"><span class="cal-legend-dot" style="background:var(--amber);"></span>适中</span>
        <span class="cal-legend-item"><span class="cal-legend-dot" style="background:var(--coral);"></span>较高</span>
        ${dailyLimit > 0 ? `<span class="cal-legend-item" style="color:var(--over-red);"><span class="cal-legend-dot" style="background:var(--over-red);"></span>超额</span>` : ''}
        <span class="cal-legend-item"><span class="cal-legend-dot" style="background:var(--green);"></span>收入</span>
      </div>
    </div>

    <div style="display:flex;align-items:center;gap:6px;padding:0 2px 10px;">
      <strong style="font-size:16px;">${calMonth}月${calSelectedDay}日 · ${selWd}</strong>
      ${isTodaySelected ? '<span class="tag-green">今天</span>' : ''}
      <span style="flex:1;"></span>
      ${sel.st.totalExpense > 0.004 ? `<span class="tnum" style="font-size:12px;font-weight:600;color:${sel.st.over ? 'var(--over-red)' : 'var(--ink)'};">支 ¥${sel.st.totalExpense.toFixed(2)}</span>` : ''}
      ${sel.st.planExcludedExpense > 0.004 ? `<span class="tag-plan tnum">含计划 ¥${fmtCompact(sel.st.planExcludedExpense)}</span>` : ''}
      ${sel.st.over ? `<span class="tag-over tnum">超额 ¥${fmtCompact(sel.st.excess)}</span>` : ''}
      ${sel.inc > 0.004 ? `<span class="tnum" style="font-size:12px;font-weight:600;color:var(--green);">收 +¥${sel.inc.toFixed(2)}</span>` : ''}
      ${sel.list.length === 0 ? `<span style="font-size:12px;color:var(--subtle);">0 笔</span>` : ''}
    </div>

    <div id="calDayHost">
      ${sel.list.length === 0 ? `
        <div class="glass-card" style="padding:22px 20px;text-align:center;">
          <div style="font-size:14px;color:var(--muted);">这一天没有消费或收入记录</div>
          <button id="btnCalAddDay" style="margin-top:14px;padding:9px 18px;border-radius:99px;border:1px solid rgba(31,138,86,.32);background:var(--green-soft);color:var(--green);font-size:13px;font-weight:600;cursor:pointer;">＋ 在 ${calMonth}月${calSelectedDay}日 补记一笔</button>
        </div>
      ` : `
        ${sel.list.map((r) => renderRecordCardHtml(r, sel.st.overIds, false)).join('')}
        <button id="btnCalAddDay" style="width:100%;border:none;background:transparent;color:var(--muted);font-size:12.5px;font-weight:600;padding:10px;cursor:pointer;">＋ 在 ${calMonth}月${calSelectedDay}日 再记一笔</button>
      `}
    </div>
  `;

  main.querySelector('#btnCalToday')?.addEventListener('click', () => {
    calYear = today.getFullYear(); calMonth = today.getMonth() + 1; calSelectedDay = today.getDate(); render();
  });
  main.querySelector('#calPrevM').addEventListener('click', () => {
    const d = new Date(calYear, calMonth - 2, 1); calYear = d.getFullYear(); calMonth = d.getMonth() + 1; calSelectedDay = 1; render();
  });
  main.querySelector('#calNextM').addEventListener('click', () => {
    const d = new Date(calYear, calMonth, 1); calYear = d.getFullYear(); calMonth = d.getMonth() + 1; calSelectedDay = 1; render();
  });
  main.querySelector('#btnPeakDay')?.addEventListener('click', () => { calSelectedDay = peakDay; render(); });
  main.querySelectorAll('[data-cal-day]').forEach((el) => el.addEventListener('click', () => {
    calSelectedDay = Number(el.dataset.calDay); render();
  }));
  main.querySelector('#btnCalAddDay')?.addEventListener('click', () => openManualEntrySheet('expense', sel.ds));
  bindRecordCards(main.querySelector('#calDayHost'));
}

// ===== TAB 3: 设置 (Exact Android Frosted Settings + iOS Shortcuts + Live Obsidian Card Demo) =====
function renderSettingsTab(main) {
  const sampleDefault = '支付宝碰一下支付成功\n当当网\n-128.00\n已优惠 ¥5.00\n完成';
  main.innerHTML = `
    <div class="page-head"><h1 class="page-title">设置</h1></div>

    <div class="glass-card" style="overflow:hidden;margin-bottom:12px;">
      <div class="settings-row" id="setPlans">
        <div class="settings-ico" style="background:var(--blue-soft);">📌</div>
        <div style="flex:1;">
          <div style="font-size:15px;font-weight:600;">专项计划预算</div>
          <div style="font-size:11.5px;color:var(--muted);margin-top:2px;">买书、AI 等另立月预算，免计每日上限</div>
        </div>
        <span style="font-size:12.5px;color:var(--blue);font-weight:600;">${plans.length ? `${plans.length} 项` : '去添加'}</span>
        ${chevRightSvg('#94a09a', 15)}
      </div>
      <div class="settings-row" id="setDailyLimit">
        <div class="settings-ico" style="background:var(--over-soft);">🎯</div>
        <div style="flex:1;">
          <div style="font-size:15px;font-weight:600;">每日花销上限</div>
          <div style="font-size:11.5px;color:var(--muted);margin-top:2px;">超出后当日日常消费自动标红提醒</div>
        </div>
        <span class="tnum" style="font-size:12.5px;color:${dailyLimit > 0 ? 'var(--over-red)' : 'var(--muted)'};font-weight:600;">${dailyLimit > 0 ? `¥${fmtCompact(dailyLimit)}/天` : '未设置'}</span>
        ${chevRightSvg('#94a09a', 15)}
      </div>
      <div class="settings-row" id="setMonthlyBudget">
        <div class="settings-ico" style="background:var(--green-soft);">💰</div>
        <div style="flex:1;">
          <div style="font-size:15px;font-weight:600;">月度总支出预算</div>
          <div style="font-size:11.5px;color:var(--muted);margin-top:2px;">首页黑曜石卡实时核算剩余与日均可用</div>
        </div>
        <span class="tnum" style="font-size:12.5px;color:${monthlyBudget > 0 ? 'var(--green)' : 'var(--muted)'};font-weight:600;">${monthlyBudget > 0 ? `¥${fmtCompact(monthlyBudget)}/月` : '未设置'}</span>
        ${chevRightSvg('#94a09a', 15)}
      </div>
      <div class="settings-row" id="setCats">
        <div class="settings-ico" style="background:#fef3e8;">🎨</div>
        <div style="flex:1;">
          <div style="font-size:15px;font-weight:600;">自定义记账大类</div>
          <div style="font-size:11.5px;color:var(--muted);margin-top:2px;">共 ${categories.length} 个支出与收入分类</div>
        </div>
        ${chevRightSvg('#94a09a', 15)}
      </div>
    </div>

    <div class="glass-card" style="padding:16px;margin-bottom:12px;">
      <div style="display:flex;align-items:center;justify-content:space-between;margin-bottom:8px;">
        <strong style="font-size:15px;">黑曜石记账卡 · 现场体验</strong>
        <span class="tag-green">1:1 音效与动效</span>
      </div>
      <div class="chip-scroll" style="margin-bottom:8px;">
        <button class="chip-pill demo-sample" data-t="支付宝碰一下支付成功&#10;当当网&#10;-128.00&#10;已优惠 ¥5.00&#10;完成">📚 碰一下买书</button>
        <button class="chip-pill demo-sample" data-t="支付成功&#10;商家名称：OpenAI ChatGPT Plus&#10;实付金额 ¥145.00">🤖 AI 订阅</button>
        <button class="chip-pill demo-sample" data-t="张三的红包&#10;恭喜发财&#10;66.66&#10;元&#10;已存入零钱，可直接消费">🧧 微信红包</button>
        <button class="chip-pill demo-sample" data-t="美团外卖&#10;支付成功&#10;实付金额 ¥32.50&#10;商家名称：老乡鸡">🍜 外卖账单</button>
      </div>
      <textarea id="demoText" rows="3" style="width:100%;border-radius:14px;border:1px solid var(--line);padding:10px 12px;font-family:inherit;font-size:13px;background:#fff;outline:none;">${sampleDefault}</textarea>
      <div style="display:flex;gap:8px;align-items:center;margin-top:10px;">
        <button id="btnDemoPop" class="btn-obsidian" style="flex:1;height:44px;font-size:14px;">弹出黑曜石记账卡</button>
      </div>
      <div id="demoFeedback" style="margin-top:6px;font-size:12px;color:var(--over-red);"></div>
    </div>

    <div class="glass-card" style="padding:16px;margin-bottom:12px;">
      <strong style="font-size:15px;">iPhone 轻点背面自动记账（30 秒配置）</strong>
      <div style="font-size:12.5px;color:var(--muted);line-height:1.7;margin-top:8px;">
        1. Safari 点底部分享 → <strong>添加到主屏幕</strong>，获得全屏独立 App（免签名永不掉签）。<br/>
        2. 打开系统 <strong>快捷指令</strong> → 新建 4 步：<strong>截屏</strong> → <strong>从图像中提取文本</strong> → <strong>URL 编码</strong> → <strong>打开 URL</strong>：<br/>
        <code style="display:block;margin:6px 0;padding:8px 10px;border-radius:10px;background:var(--surface-subtle);font-size:11px;word-break:break-all;color:var(--ink);">https://shuizhongjushi0910-eng.github.io/qingji/ios/#quick-add?text=[URL编码后的文本]</code>
        3. 前往 <strong>设置 › 辅助功能 › 触控 › 轻点背面 › 轻点两下</strong> 绑定该指令，付款后轻敲背面即弹出黑曜石卡片。
      </div>
    </div>

    <div class="glass-card" style="overflow:hidden;">
      <div class="settings-row" id="setExportCsv">
        <div class="settings-ico" style="background:var(--green-soft);">📄</div>
        <div style="flex:1;">
          <div style="font-size:15px;font-weight:600;">导出 CSV 账单</div>
          <div style="font-size:11.5px;color:var(--muted);margin-top:2px;">包含日期、分类、专项计划、金额与备注</div>
        </div>
        ${chevRightSvg('#94a09a', 15)}
      </div>
    </div>
  `;

  main.querySelector('#setPlans').addEventListener('click', openPlansManagerSheet);
  main.querySelector('#setDailyLimit').addEventListener('click', openDailyLimitSheet);
  main.querySelector('#setMonthlyBudget').addEventListener('click', openMonthlyBudgetSheet);
  main.querySelector('#setCats').addEventListener('click', () => openCategoryManagerSheet());
  main.querySelectorAll('.demo-sample').forEach((b) => b.addEventListener('click', () => {
    main.querySelector('#demoText').value = b.dataset.t;
  }));
  main.querySelector('#btnDemoPop').addEventListener('click', () => {
    const raw = main.querySelector('#demoText').value;
    const parsed = parsePaymentText(raw);
    const fb = main.querySelector('#demoFeedback');
    if (!parsed) {
      fb.textContent = '已自动拦截：非已完成的收付款记录或疑似截图/验证码';
      return;
    }
    fb.textContent = '';
    openAuroraCard(parsed);
  });
  main.querySelector('#setExportCsv').addEventListener('click', exportCsv);
}

function openCategoryManagerSheet(draft = null) {
  let type = draft?.type || 'expense';
  let newIcon = draft?.icon || '✨';
  let newName = draft?.name || '';
  const { box } = openSheet('', null);
  const paint = () => {
    const list = categories.filter((c) => c.entryType === type);
    box.innerHTML = `
      <div class="sheet-handle"></div>
      <div style="display:flex;align-items:center;justify-content:space-between;margin-bottom:12px;">
        <strong style="font-size:19px;">自定义记账大类</strong>
        <div class="glass-track" style="width:120px;">
          <button class="glass-seg-btn ${type === 'expense' ? 'active' : ''}" data-ct="expense" style="height:30px;font-size:12px;">支出</button>
          <button class="glass-seg-btn ${type === 'income' ? 'active' : ''}" data-ct="income" style="height:30px;font-size:12px;">收入</button>
        </div>
      </div>
      <div style="display:flex;gap:8px;margin-bottom:12px;">
        <button id="newCatIcoBtn" title="选择图标" style="width:50px;height:46px;border-radius:14px;border:1px solid rgba(26,36,31,.14);background:#fff;font-size:22px;display:grid;place-items:center;cursor:pointer;flex-shrink:0;">${escapeHtml(newIcon)}</button>
        <input id="newCatName" class="field-input" style="flex:1;" placeholder="新分类名称（如 咖啡 / 宠物）" value="${escapeHtml(newName)}" />
        <button id="btnAddCat" class="btn-obsidian" style="width:auto;height:46px;padding:0 16px;font-size:13.5px;">添加</button>
      </div>
      <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:8px;">
        ${list.map((c) => `<div class="glass-card" style="padding:10px;border-radius:16px;display:flex;align-items:center;gap:6px;">
          <span style="font-size:18px;">${c.icon}</span>
          <span style="flex:1;font-size:13px;font-weight:600;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;">${escapeHtml(c.name)}</span>
          ${list.length > 1 ? `<button data-del-c="${c.id}" style="border:none;background:transparent;color:var(--subtle);font-size:14px;cursor:pointer;padding:2px;">×</button>` : ''}
        </div>`).join('')}
      </div>
    `;
    const nameEl = box.querySelector('#newCatName');
    nameEl.addEventListener('input', () => { newName = nameEl.value; });
    box.querySelectorAll('[data-ct]').forEach((b) => b.addEventListener('click', () => { type = b.dataset.ct; paint(); }));
    box.querySelector('#newCatIcoBtn').addEventListener('click', () => {
      const snap = { type, icon: newIcon, name: newName };
      openIconCatalogSheet(newIcon, (picked) => openCategoryManagerSheet({ ...snap, icon: picked }), () => openCategoryManagerSheet(snap));
    });
    box.querySelector('#btnAddCat').addEventListener('click', () => {
      const name = newName.trim();
      const icon = newIcon || '✨';
      if (!name) return;
      categories.push({ id: `${type}_${Date.now()}`, name, icon, entryType: type });
      newName = '';
      saveAll(); render(); paint();
    });
    box.querySelectorAll('[data-del-c]').forEach((b) => b.addEventListener('click', () => {
      categories = categories.filter((c) => c.id !== b.dataset.delC);
      saveAll(); render(); paint();
    }));
  };
  paint();
}

function exportCsv() {
  const header = ['日期', '时间', '类型', '分类', '专项计划', '交易方', '支付方式', '金额', '备注'];
  const lines = [header.join(',')];
  for (const r of records) {
    const cat = catById(r.categoryId);
    const plan = planById(r.planId);
    const cols = [
      r.date, r.time, r.entryType === 'income' ? '收入' : '支出',
      cat.name, plan ? plan.name : '', r.merchant || '', r.paymentKind || '',
      r.amount.toFixed(2), r.note || ''
    ].map((v) => `"${String(v).replace(/"/g, '""')}"`);
    lines.push(cols.join(','));
  }
  const blob = new Blob(['\ufeff' + lines.join('\n')], { type: 'text/csv;charset=utf-8;' });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = `轻记账单-${localDateStr(new Date())}.csv`;
  a.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

// ===== Navigation & Boot =====
function switchTab(tab) {
  currentTab = tab;
  if (tab !== 'records') { searchExpanded = false; searchQuery = ''; }
  document.querySelectorAll('.dock-tab').forEach((btn) => {
    btn.classList.toggle('active', btn.dataset.tab === tab);
  });
  render();
  window.scrollTo({ top: 0, behavior: 'instant' });
}

function render() {
  const main = document.getElementById('appMain');
  if (currentTab === 'records') renderRecordsTab(main);
  else if (currentTab === 'stats') renderStatsTab(main);
  else if (currentTab === 'calendar') renderCalendarTab(main);
  else renderSettingsTab(main);
}

function checkIncomingShortcut() {
  const hash = location.hash || '';
  const qStr = hash.includes('?') ? hash.slice(hash.indexOf('?') + 1) : location.search.slice(1);
  if (!qStr) return;
  const params = new URLSearchParams(qStr);
  const text = params.get('text');
  const amt = Number(params.get('amount') || '0');
  if (text) {
    const parsed = parsePaymentText(text);
    if (parsed) openAuroraCard(parsed);
    history.replaceState(null, '', location.pathname);
  } else if (amt > 0) {
    openAuroraCard({
      amount: amt,
      merchant: params.get('merchant') || '快捷记账',
      paymentKind: '快捷指令',
      entryType: params.get('type') === 'income' ? 'income' : 'expense',
      suggestedNote: params.get('note') || ''
    });
    history.replaceState(null, '', location.pathname);
  }
}

document.querySelectorAll('.dock-tab').forEach((btn) => {
  btn.addEventListener('click', () => switchTab(btn.dataset.tab));
});
document.getElementById('btnDockAdd').addEventListener('click', () => openManualEntrySheet('expense', null));
window.addEventListener('hashchange', checkIncomingShortcut);

if ('serviceWorker' in navigator && location.protocol.startsWith('http')) {
  navigator.serviceWorker.register('./sw.js').catch(() => {});
}

render();
checkIncomingShortcut();
