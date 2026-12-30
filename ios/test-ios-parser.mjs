import assert from 'node:assert/strict';
import { parsePaymentText, guessCategoryId, looksLikeScreenshotOrViewer } from './parser.js';
import {
  PLAN_PRESETS, matchPlan, computeDayLimitStatus,
  normalizePlanName, findDuplicatePlanByName, mergePlanKeywords, findOverlappingKeywords
} from './plans.js';
import { synthSelection, synthTypeSwitch, synthCompletion } from './earcon.js';

const CATEGORIES = [
  { id: 'exp_food', name: '餐饮', icon: '☕', entryType: 'expense' },
  { id: 'exp_shop', name: '购物', icon: '🛍️', entryType: 'expense' },
  { id: 'exp_trans', name: '交通', icon: '🚕', entryType: 'expense' },
  { id: 'exp_gift', name: '人情', icon: '🧧', entryType: 'expense' },
  { id: 'inc_receive', name: '收款', icon: '↙', entryType: 'income' },
  { id: 'inc_salary', name: '工资', icon: '💼', entryType: 'income' },
  { id: 'inc_packet', name: '红包', icon: '🧧', entryType: 'income' }
];

const cases = [
  ['OnePlus WeChat transfer completion with risk banner', () => {
    const p = parsePaymentText('支付环境有风险\n正在通过无障碍服务控制设备\n去处理\n待王冲确认收款\n¥ 6.66\n完成');
    assert.ok(p);
    assert.equal(p.entryType, 'expense');
    assert.equal(p.amount, 6.66);
    assert.equal(p.merchant, '王冲');
    assert.equal(p.paymentKind, '转账');
    assert.equal(guessCategoryId(p, CATEGORIES), 'exp_gift');
  }],
  ['WeChat incoming red packet with split 元 and 可直接消费', () => {
    const p = parsePaymentText('张三的红包\n恭喜发财，大吉大利\n6.66\n元\n已存入零钱，可直接消费');
    assert.ok(p);
    assert.equal(p.entryType, 'income');
    assert.equal(p.amount, 6.66);
    assert.equal(p.merchant, '张三');
    assert.equal(p.paymentKind, '红包收入');
    assert.equal(guessCategoryId(p, CATEGORIES), 'inc_packet');
  }],
  ['WeChat incoming transfer awaiting self is rejected', () => {
    assert.equal(parsePaymentText('微信转账\n待你确认收款\n¥ 6.66\n确认收款'), null);
  }],
  ['Takeout Meituan & Ele.me payment receipts', () => {
    const mt = parsePaymentText('美团外卖\n支付成功\n实付金额 ¥28.50\n商家名称：老乡鸡\n商品名称：肥西老母鸡汤');
    assert.ok(mt);
    assert.equal(mt.amount, 28.5);
    assert.equal(mt.merchant, '老乡鸡');
    assert.equal(mt.suggestedNote, '肥西老母鸡汤');
    assert.equal(guessCategoryId(mt, CATEGORIES), 'exp_food');

    const ele = parsePaymentText('饿了么\n支付成功，实付 34.00 元，商家：霸王茶姬');
    assert.ok(ele);
    assert.equal(ele.amount, 34.0);
    assert.equal(ele.merchant, '霸王茶姬');
  }],
  ['E-commerce JD & PDD payment receipts', () => {
    const jd = parsePaymentText('支付成功\n京东支付\n实付款 ¥199.00\n店铺名称：京东自营旗舰店');
    assert.ok(jd);
    assert.equal(jd.amount, 199);
    assert.equal(jd.paymentKind, '京东支付');
    assert.equal(guessCategoryId(jd, CATEGORIES), 'exp_shop');

    const pdd = parsePaymentText('支付成功\n多多支付\n实付金额：19.90元\n商家：百亿补贴官方店');
    assert.ok(pdd);
    assert.equal(pdd.amount, 19.9);
    assert.equal(pdd.paymentKind, '多多支付');
  }],
  ['Bank card outgoing transfer & incoming salary SMS', () => {
    const out = parsePaymentText('【招商银行】您尾号8888储蓄卡跨行转账支出人民币500.00元，收款人：王冲，余额1200.00元。');
    assert.ok(out);
    assert.equal(out.entryType, 'expense');
    assert.equal(out.amount, 500);
    assert.equal(out.merchant, '王冲');
    assert.equal(out.paymentKind, '银行卡转账');

    const sal = parsePaymentText('【建设银行】您尾号5678账户代发工资入账人民币15000.00元。');
    assert.ok(sal);
    assert.equal(sal.entryType, 'income');
    assert.equal(sal.amount, 15000);
    assert.equal(sal.paymentKind, '工资入账');
    assert.equal(guessCategoryId(sal, CATEGORIES), 'inc_salary');
  }],
  ['Blocks gallery screenshots, OTP codes, promos, and product pages', () => {
    assert.equal(looksLikeScreenshotOrViewer('支付成功\n¥88.00\n查看原图\n保存图片'), true);
    assert.equal(parsePaymentText('支付成功\n¥88.00\n星巴克\n查看原图\n保存图片'), null);
    assert.equal(parsePaymentText('支付成功\n实付 ¥88.00\n裁剪\n马赛克'), null);
    assert.equal(parsePaymentText('【招商银行】验证码882341，您正在进行快捷支付¥500.00，请勿泄露。'), null);
    assert.equal(parsePaymentText('商品详情\n¥199.00\n加入购物车\n立即购买'), null);
    assert.equal(parsePaymentText('全部订单\n支付成功\n实付 ¥35.00'), null);
  }],
  ['Special budget plans auto-match and isolate from daily spending limit', () => {
    const books = matchPlan(PLAN_PRESETS, '当当网', '架构书', '学习');
    assert.equal(books?.name, '买书');
    const ai = matchPlan(PLAN_PRESETS, 'OpenAI', 'ChatGPT Plus', '其他');
    assert.equal(ai?.name, 'AI 工具');
    // Short ASCII "ai" must not falsely match "Alipay" or "Daily"
    assert.equal(matchPlan(PLAN_PRESETS, 'Alipay Merchant', 'Daily lunch paid', '餐饮'), null);

    const status = computeDayLimitStatus([
      { id: '1', amount: 45, entryType: 'expense', planId: null },
      { id: '2', amount: 128, entryType: 'expense', planId: 'preset_books' },
      { id: '3', amount: 140, entryType: 'expense', planId: 'preset_ai' },
      { id: '4', amount: 40, entryType: 'expense', planId: null }
    ], PLAN_PRESETS, 100);
    assert.equal(status.totalExpense, 353);
    assert.equal(status.countedExpense, 85);
    assert.equal(status.planExcludedExpense, 268);
    assert.equal(status.over, false);
    assert.equal(status.overIds.size, 0);

    const overStatus = computeDayLimitStatus([
      { id: '1', amount: 85, entryType: 'expense', planId: null },
      { id: '2', amount: 128, entryType: 'expense', planId: 'preset_books' },
      { id: '3', amount: 30, entryType: 'expense', planId: null }
    ], PLAN_PRESETS, 100);
    assert.equal(overStatus.over, true);
    assert.equal(overStatus.excess, 15);
    assert.equal(overStatus.overIds.has('2'), false);
    assert.equal(overStatus.overIds.has('3'), true);
  }],
  ['Alipay Tap receipt ignores discount line and extracts merchant', () => {
    const p = parsePaymentText('支付宝碰一下支付成功\n当当网\n-128.00\n已优惠 ¥5.00\n完成');
    assert.ok(p);
    assert.equal(p.entryType, 'expense');
    assert.equal(p.amount, 128);
    assert.equal(p.merchant, '当当网');
  }],
  ['Earcon PCM synthesizer matches Android zero-edge crystal envelopes', () => {
    const sel = synthSelection(0);
    const sw = synthTypeSwitch(true);
    const comp = synthCompletion();
    assert.equal(sel.length, Math.round(0.115 * 44100));
    assert.equal(sw.length, Math.round(0.220 * 44100));
    assert.equal(comp.length, Math.round(0.680 * 44100));
    assert.equal(comp[0], 0);
    assert.equal(comp[comp.length - 1], 0);
    let peak = 0;
    for (let i = 0; i < comp.length; i++) {
      assert.ok(Number.isFinite(comp[i]));
      peak = Math.max(peak, Math.abs(comp[i]));
    }
    assert.ok(peak > 0.35 && peak <= 0.45);
  }],
  ['Duplicate plan name detection, keyword merge and overlap hints work cleanly', () => {
    assert.equal(normalizePlanName('  AI   工具 '), 'ai 工具');
    const dup = findDuplicatePlanByName(PLAN_PRESETS, ' ai  工具 ', null);
    assert.equal(dup?.id, 'preset_ai');
    assert.equal(findDuplicatePlanByName(PLAN_PRESETS, 'AI 工具', 'preset_ai'), null);
    assert.equal(findDuplicatePlanByName(PLAN_PRESETS, 'AI-工作', null), null);

    assert.equal(
      mergePlanKeywords('书,当当,Kindle', 'kindle，多抓鱼, 微信读书 ,当当'),
      '书,当当,Kindle,多抓鱼,微信读书'
    );
    const overlaps = findOverlappingKeywords(PLAN_PRESETS, '当当,未占用词,openai', null);
    assert.equal(overlaps.length, 2);
    assert.ok(overlaps[0].includes('买书'));
    assert.ok(overlaps[1].includes('AI 工具'));
    assert.equal(findOverlappingKeywords(PLAN_PRESETS, '当当,未占用词', 'preset_books').length, 0);
  }]
];

let passed = 0;
for (const [name, fn] of cases) {
  fn();
  passed++;
  console.log(`PASS ${name}`);
}
console.log(`IOS_PARSER_TESTS passed=${passed}/${cases.length} failed=0`);
