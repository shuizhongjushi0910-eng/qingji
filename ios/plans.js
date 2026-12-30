export const PLAN_PRESETS = [
  { id: 'preset_books', name: '买书', icon: '📚', monthlyBudget: 300, excludeDailyLimit: true, keywords: '书,图书,当当,微信读书,得到,书店,多抓鱼,Kindle', accent: '#426ce0' },
  { id: 'preset_ai', name: 'AI 工具', icon: '🤖', monthlyBudget: 200, excludeDailyLimit: true, keywords: 'AI,OpenAI,ChatGPT,Claude,Cursor,DeepSeek,Kimi,豆包,通义,Copilot,API', accent: '#7a56d6' },
  { id: 'preset_travel', name: '旅行出行', icon: '✈️', monthlyBudget: 1000, excludeDailyLimit: true, keywords: '机票,酒店,民宿,携程,飞猪,去哪儿,12306,景区,门票', accent: '#1894a8' },
  { id: 'preset_fitness', name: '健身提升', icon: '🏋️', monthlyBudget: 500, excludeDailyLimit: true, keywords: '健身,游泳,羽毛球,瑜伽,课程,培训,私教', accent: '#d68424' }
];

function containsToken(haystack, token) {
  if (/^[a-z0-9]{1,3}$/.test(token)) {
    const escaped = token.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    return new RegExp(`(?<![a-z])${escaped}(?![a-z])`, 'i').test(haystack);
  }
  return haystack.includes(token);
}

export function matchPlan(plans, merchant, note, categoryName) {
  if (!Array.isArray(plans) || plans.length === 0) return null;
  const haystack = `${merchant || ''} ${note || ''} ${categoryName || ''}`.toLowerCase().trim();
  if (!haystack) return null;
  let best = null;
  let bestScore = 0;
  for (const plan of plans) {
    if (!plan) continue;
    let score = 0;
    const tokens = String(plan.keywords || '').split(/[,，、;；|\s]+/);
    for (const raw of tokens) {
      const tok = raw.trim().toLowerCase();
      if (!tok) continue;
      if (containsToken(haystack, tok)) score = Math.max(score, tok.length * 10 + 20);
    }
    const pname = String(plan.name || '').trim().toLowerCase();
    if (pname.length >= 2 && containsToken(haystack, pname)) {
      score = Math.max(score, pname.length * 10 + 10);
    }
    if (score > bestScore) {
      bestScore = score;
      best = plan;
    }
  }
  return best;
}

export function normalizePlanName(name) {
  return String(name || '').trim().replace(/\s+/g, ' ').toLowerCase();
}

export function findDuplicatePlanByName(plans, candidateName, excludeId = null) {
  const norm = normalizePlanName(candidateName);
  if (!norm || !Array.isArray(plans)) return null;
  for (const p of plans) {
    if (!p || (excludeId && p.id === excludeId)) continue;
    if (normalizePlanName(p.name) === norm) return p;
  }
  return null;
}

export function mergePlanKeywords(existingKeywords, incomingKeywords) {
  const ordered = [];
  const seen = new Set();
  for (const src of [existingKeywords, incomingKeywords]) {
    for (const raw of String(src || '').split(/[,，、;；|\s]+/)) {
      const tok = raw.trim();
      if (!tok) continue;
      const key = tok.toLowerCase();
      if (!seen.has(key)) {
        seen.add(key);
        ordered.push(tok);
      }
    }
  }
  return ordered.join(',');
}

export function findOverlappingKeywords(plans, candidateKeywords, excludeId = null) {
  const overlaps = [];
  if (!Array.isArray(plans) || !String(candidateKeywords || '').trim()) return overlaps;
  const ownerByToken = new Map();
  for (const p of plans) {
    if (!p || (excludeId && p.id === excludeId)) continue;
    for (const raw of String(p.keywords || '').split(/[,，、;；|\s]+/)) {
      const tok = raw.trim().toLowerCase();
      if (tok && !ownerByToken.has(tok)) ownerByToken.set(tok, p.name);
    }
  }
  const reported = new Set();
  for (const raw of String(candidateKeywords || '').split(/[,，、;；|\s]+/)) {
    const tok = raw.trim();
    if (!tok) continue;
    const key = tok.toLowerCase();
    const owner = ownerByToken.get(key);
    if (owner && !reported.has(key)) {
      reported.add(key);
      overlaps.push(`${tok}（已在「${owner}」）`);
    }
  }
  return overlaps;
}

export function computeDayLimitStatus(dayRecords, plans, dailyLimit) {
  const planMap = new Map((plans || []).map((p) => [p.id, p]));
  let totalExpense = 0;
  let countedExpense = 0;
  let planExcludedExpense = 0;
  const counted = [];
  for (const r of (dayRecords || [])) {
    if (!r || r.entryType === 'income') continue;
    totalExpense += r.amount;
    const p = r.planId ? planMap.get(r.planId) : null;
    if (p && p.excludeDailyLimit) {
      planExcludedExpense += r.amount;
    } else {
      countedExpense += r.amount;
      counted.push(r);
    }
  }
  const overIds = new Set();
  if (dailyLimit > 0) {
    // Evaluate chronologically (oldest first)
    const ordered = [...counted].sort((a, b) => Number(a.id || 0) - Number(b.id || 0));
    let acc = 0;
    for (const r of ordered) {
      acc += r.amount;
      if (acc > dailyLimit + 0.005) overIds.add(r.id);
    }
  }
  const over = dailyLimit > 0 && countedExpense > dailyLimit + 0.005;
  return {
    totalExpense,
    countedExpense,
    planExcludedExpense,
    over,
    excess: over ? countedExpense - dailyLimit : 0,
    overIds
  };
}
