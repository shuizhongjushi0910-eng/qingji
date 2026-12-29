// LightLedger iOS Payment & Anti-Screenshot Parser (v0.28.41)
// Mirrors Android PaymentScreenParser + NotificationParser + MerchantAndBankReceiptPolicy + ScreenshotAndNoiseGuard.

const STRONG_VIEWER_CHROME = [
  '查看原图', '保存图片', '保存到相册', '识别图中二维码', '长截屏', '区域截屏',
  '滚动截屏', '图片详情', '图片编辑', '编辑图片', '设为壁纸', '最近删除',
  '涂鸦', '马赛克', '截图编辑', '发送原图', '下载原图'
];
const PAIR_VIEWER_TOKENS = [
  '原图', '转发', '收藏', '裁剪', '旋转', '滤镜', '删除', '分享',
  '美图', '截屏', '截图', '提取文字', '搜一搜', '发送到朋友', '相册'
];
const BLOCKED_KEYWORDS = [
  '支付失败', '付款失败', '转账失败', '交易失败', '扣款失败', '余额不足',
  '支付取消', '付款取消', '转账取消', '订单取消', '支付超时',
  '验证码', '校验码', '动态码', '动态密码', '请勿泄露', '切勿告知',
  '还款提醒', '账单日', '最低还款', '即将扣款', '预计扣款', '额度升级', '借款额度'
];
const HISTORY_KEYWORDS = [
  '全部账单', '账单列表', '历史账单', '交易记录', '交易明细', '消费记录',
  '全部订单', '我的订单', '历史订单', '购物车', '商品详情', '加入购物车', '立即购买'
];
const PREPAY_KEYWORDS = [
  '确认支付', '确认付款', '确认转账', '请输入支付密码', '支付密码', '输入密码',
  '验证指纹', '指纹支付', '面容支付', '立即支付', '立即付款', '去支付', '去付款',
  '待支付', '待付款', '待你确认收款', '待您确认收款', '塞钱进红包'
];
const BANK_NAMES = [
  '工商银行', '建设银行', '农业银行', '中国银行', '招商银行', '交通银行',
  '邮储银行', '平安银行', '中信银行', '浦发银行', '兴业银行', '民生银行',
  '光大银行', '广发银行', '华夏银行', '北京银行', '上海银行', '宁波银行',
  '江苏银行', '杭州银行', '微众银行', '网商银行', '云闪付'
];
const RISK_BANNER_LINES = new Set([
  '支付环境有风险', '正在通过无障碍服务控制设备', '去处理', '忽略风险', '安全键盘'
]);

export function looksLikeScreenshotOrViewer(text) {
  if (!text) return false;
  if (STRONG_VIEWER_CHROME.some((k) => text.includes(k))) return true;
  let hits = 0;
  for (const token of PAIR_VIEWER_TOKENS) {
    if (text.includes(token) && ++hits >= 2) return true;
  }
  return false;
}

export function stripRiskBanner(text) {
  return String(text || '')
    .replace(/\r\n/g, '\n')
    .split('\n')
    .filter((line) => !RISK_BANNER_LINES.has(line.trim()))
    .join('\n')
    .trim();
}

function extractOutgoingAwaitingRecipient(text) {
  const re = /(?:待|等待)(?!你|您|确认|收款|收钱|领取|支付|付款|商家)([^\s，,。；;：:¥￥]{1,32}?)(?:确认收款|确认收钱|收款)/g;
  let m;
  while ((m = re.exec(text)) !== null) {
    const target = (m[1] || '').trim();
    if (target && !target.startsWith('你') && !target.startsWith('您')) return target;
  }
  return null;
}

function hasConfirmedIncomeSignal(text) {
  if (/(?:消费|支出|扣款|转出|实付|转账给|转给|付款给|支付给|发出红包)/.test(text) &&
      !/(?:向你转账|向您转账|转给你|转账给你)/.test(text)) {
    return false;
  }
  if (/(?:收款成功|收钱成功|收款到账|到账成功|已到账|已收款|已收钱|收入到账|退款到账|代发工资|他行转入|跨行转入)/.test(text)) {
    return true;
  }
  return /(?:已存入零钱|已存入余额|已存入余额宝|红包已领取)/.test(text) &&
    /(?:红包|转账|收款|收钱)/.test(text) &&
    !/(?:充值|提现)/.test(text);
}

function extractAmount(text) {
  const filteredLines = String(text || '')
    .replace(/\r\n/g, '\n')
    .split('\n')
    .filter((line) => !/(?:已优惠|优惠|立减|满减|抵扣|红包抵|省了|最高|余额|限额)/.test(line))
    .join('\n');
  const candidate = filteredLines.trim() ? filteredLines : text;
  const num = '((?:[0-9]{1,3}(?:[,，][0-9]{3})+|[0-9]+)(?:\\.[0-9]{1,2})?)';
  const patterns = [
    new RegExp(`(?:实付款|实付金额|实际支付|实际付款|实付|实际扣款)\\s*[:：]?\\s*(?:人民币)?\\s*[¥￥]?\\s*${num}`),
    new RegExp(`(?:转账金额|汇款金额|支付金额|付款金额|扣款金额|消费金额|入账金额|到账金额|金额)\\s*[:：]?\\s*(?:人民币)?\\s*[¥￥]?\\s*${num}`),
    /^\s*[-−+＋]?[¥￥]?\s*((?:[0-9]{1,3}(?:[,，][0-9]{3})+|[0-9]+)\.[0-9]{2})\s*$/m,
    new RegExp(`[¥￥]\\s*${num}`),
    new RegExp(`${num}\\s*元`)
  ];
  for (const re of patterns) {
    const m = re.exec(candidate);
    if (m && m[1]) {
      const val = Number(m[1].replace(/[,，]/g, ''));
      if (Number.isFinite(val) && val > 0 && val <= 100000000) return val;
    }
  }
  return null;
}

function cleanCounterparty(raw) {
  return String(raw || '')
    .trim()
    .replace(/[，,；;。\s]+(?:当前|可用|账户)?余额.*$/, '')
    .replace(/^[“”"'《》【】\[\]：:]+|[“”"'《》【】\[\]，,。；;]+$/g, '')
    .trim();
}

function extractCounterparty(text, outgoingAwaiting, entryType) {
  if (entryType === 'expense' && outgoingAwaiting && !['对方', '朋友', '好友'].includes(outgoingAwaiting)) {
    return outgoingAwaiting;
  }
  if (entryType === 'income') {
    const pkt = /^\s*([^\n]{1,32}?)的红包\s*$/m.exec(text);
    if (pkt) return cleanCounterparty(pkt[1]);
    const labeled = /(?:付款方|付款人|转账方|来自)\s*[:：]\s*([^\n，,。；;]{1,40})/.exec(text);
    if (labeled) return cleanCounterparty(labeled[1]);
    const toSelf = /^\s*([^\n，,。；;]{1,32}?)(?:向你|向您|转给你|转账给你)/m.exec(text);
    if (toSelf) return cleanCounterparty(toSelf[1]);
  } else {
    const shop = /(?:商家名称|商户名称|店铺名称|收款人|收款方|商家|商户)\s*[:：]\s*([^\n，,。；;]{1,48})/.exec(text);
    if (shop) return cleanCounterparty(shop[1]);
    const to = /(?:向|转账给|转给|付款给)\s*([^\n，,。；;¥￥]{1,32}?)(?:转账|付款|支付|\s|[¥￥0-9]|$)/.exec(text);
    if (to) return cleanCounterparty(to[1]);
    const lines = String(text || '').replace(/\r\n/g, '\n').split('\n').map((s) => s.trim()).filter(Boolean);
    for (let i = 1; i < lines.length; i++) {
      if (/^[-−+＋]?[¥￥]?\s*(?:[0-9]{1,3}(?:[,，][0-9]{3})+|[0-9]+)\.[0-9]{2}$/.test(lines[i])) {
        const prev = lines[i - 1];
        if (prev.length >= 2 && prev.length <= 28 && !/(?:支付成功|付款成功|完成|碰一下|支付宝|微信|优惠|立减|账单|详情)/.test(prev)) {
          return prev;
        }
      }
    }
  }
  for (const bank of BANK_NAMES) {
    if (text.includes(bank)) return bank;
  }
  if (text.includes('美团外卖')) return '美团外卖';
  if (text.includes('美团')) return '美团';
  if (text.includes('饿了么')) return '饿了么';
  if (text.includes('京东')) return '京东';
  if (text.includes('拼多多')) return '拼多多';
  if (text.includes('淘宝')) return '淘宝';
  if (text.includes('抖音')) return '抖音支付';
  if (text.includes('支付宝')) return '支付宝';
  return entryType === 'income' ? '收款' : '微信支付';
}

function inferKind(text, entryType, hasBankContext, isOutgoingAwaiting) {
  if (text.includes('退款')) return '退款';
  if (entryType === 'income') {
    if (text.includes('工资')) return '工资入账';
    if (text.includes('红包')) return '红包收入';
    if (hasBankContext) return '银行卡转入';
    if (text.includes('转账')) return '转账收款';
    return '收款';
  }
  if (text.includes('红包')) return '红包';
  if (hasBankContext && /(?:转账|汇款|跨行)/.test(text)) return '银行卡转账';
  if (hasBankContext) return '银行卡支付';
  if (isOutgoingAwaiting || text.includes('转账')) return '转账';
  if (text.includes('京东支付') || text.includes('白条')) return '京东支付';
  if (text.includes('美团支付') || text.includes('月付')) return '美团支付';
  if (text.includes('多多支付')) return '多多支付';
  return '购买';
}

function extractNote(text, merchant) {
  const m = /(?:转账说明|备注|留言|商品名称|商品说明)\s*[:：]\s*([^\n]{1,36})/.exec(text);
  if (!m) return '';
  const cleaned = m[1].trim();
  return cleaned === merchant ? '' : cleaned;
}

export function parsePaymentText(rawInput) {
  if (!rawInput || !String(rawInput).trim()) return null;
  if (looksLikeScreenshotOrViewer(rawInput)) return null;
  const text = stripRiskBanner(rawInput);
  if (!text) return null;
  if (BLOCKED_KEYWORDS.some((k) => text.includes(k))) return null;
  if (HISTORY_KEYWORDS.some((k) => text.includes(k))) return null;

  const outgoingAwaiting = extractOutgoingAwaitingRecipient(text);
  const isOutgoingAwaiting = Boolean(outgoingAwaiting);
  const sanitizedUsage = text.replace(/可直接(?:消费|提现|使用|发红包|转账)|可用于(?:消费|发红包|转账|提现)/g, '');
  const isConfirmedIncome = !isOutgoingAwaiting && hasConfirmedIncomeSignal(sanitizedUsage);

  if (!isOutgoingAwaiting && !isConfirmedIncome) {
    if (text.includes('确认收款') || text.includes('待领取') || text.includes('待收款')) return null;
  }

  const hasStrongExpense = isOutgoingAwaiting || /(?:支付成功|付款成功|转账成功|交易成功|扣款成功|自动扣款成功|支付完成|付款完成|转账完成|已支付|已付款|已转账|汇款成功|跨行转账|转账支出|支出人民币|消费人民币|出票成功|红包已发送|红包已发出|已发出红包)/.test(sanitizedUsage);
  const hasBankContext = /(?:银行|储蓄卡|信用卡|银行卡|尾号|账户|银联|云闪付)/.test(text);
  const hasBankDebit = hasBankContext && /(?:消费|支出|扣款|转出|转账|汇款|快捷支付|刷卡|还款)/.test(sanitizedUsage);
  const hasBankIncome = hasBankContext && /(?:转入|入账|收入|代发工资|工资|汇入|收款到账)/.test(sanitizedUsage);

  if (!hasStrongExpense && !isConfirmedIncome && !hasBankDebit && !hasBankIncome) return null;
  if (!hasStrongExpense && !isConfirmedIncome && PREPAY_KEYWORDS.some((k) => text.includes(k))) return null;

  const amount = extractAmount(text);
  if (!amount) return null;

  const entryType = (isConfirmedIncome || (hasBankIncome && !hasBankDebit && !hasStrongExpense))
    ? 'income' : 'expense';
  const merchant = extractCounterparty(text, outgoingAwaiting, entryType);
  const paymentKind = inferKind(text, entryType, hasBankContext, isOutgoingAwaiting);
  const suggestedNote = extractNote(text, merchant);

  return { amount, merchant, paymentKind, entryType, suggestedNote, rawText: text };
}

export function guessCategoryId(payment, categories) {
  const pool = categories.filter((c) => c.entryType === payment.entryType);
  const combined = `${payment.merchant} ${payment.suggestedNote} ${payment.paymentKind}`.toLowerCase();
  let preferred = '餐饮';
  if (payment.entryType === 'income') {
    if (payment.paymentKind.includes('红包')) preferred = '红包';
    else if (payment.paymentKind.includes('工资')) preferred = '工资';
    else if (payment.paymentKind.includes('退款')) preferred = '退款';
    else preferred = '收款';
  } else if (/(美团|饿了么|咖啡|餐|饭|茶|老乡鸡|肯德基|麦当劳)/.test(combined)) {
    preferred = '餐饮';
  } else if (/(滴滴|12306|携程|地铁|打车|出行)/.test(combined)) {
    preferred = '交通';
  } else if (/(当当|书|图书|微信读书|得到|课程|多抓鱼|kindle)/.test(combined)) {
    preferred = '学习';
  } else if (/(淘宝|京东|拼多多|得物|盒马|超市|购物)/.test(combined)) {
    preferred = '购物';
  } else if (/(红包|转账)/.test(combined)) {
    preferred = '人情';
  }
  const hit = pool.find((c) => c.name === preferred);
  return hit ? hit.id : (pool[0] ? pool[0].id : 'exp_other');
}
