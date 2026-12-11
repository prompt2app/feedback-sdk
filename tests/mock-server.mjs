// 本地 mock 服务器（端口 8878），用于验证 p2a-feedback 的请求体格式与 .cn → .dev 回退逻辑。
// 路径前缀决定返回什么：/ok/ 成功，/fail500/ 500，/413/ 413，/429/ 429，/400/ 400，/slow/ 延迟 20 秒
// 每个请求的方法、路径、请求头和请求体会打印到 stdout（JSON 一行），测试脚本据此断言。
import http from 'node:http';

const PORT = Number(process.env.PORT || 8878);
const ERR = {
  zh: { '429': '提交太频繁，请稍后再试', '400': '问题描述不合法' },
  en: { '429': 'Too many requests, please try again later', '400': 'Invalid description' },
  ja: { '429': 'リクエストが多すぎます。しばらくしてからお試しください', '400': '内容が不正です' },
};

function langOf(header = '') {
  const s = header.toLowerCase();
  if (s.startsWith('zh')) return 'zh';
  if (s.startsWith('ja')) return 'ja';
  return 'en';
}

const server = http.createServer((req, res) => {
  const cors = {
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'POST, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type, Accept-Language',
  };
  if (req.method === 'OPTIONS') {
    res.writeHead(204, cors);
    res.end();
    return;
  }
  let raw = '';
  req.on('data', (c) => { raw += c; });
  req.on('end', () => {
    let body = null;
    try { body = JSON.parse(raw); } catch (_) { body = raw; }
    console.log(JSON.stringify({
      method: req.method,
      path: req.url,
      accept_language: req.headers['accept-language'] || null,
      content_type: req.headers['content-type'] || null,
      body,
      body_bytes: Buffer.byteLength(raw),
      t: Date.now(),
    }));
    const lang = langOf(req.headers['accept-language']);
    const send = (status, obj) => {
      res.writeHead(status, { 'Content-Type': 'application/json; charset=utf-8', ...cors });
      res.end(JSON.stringify(obj));
    };
    const p = req.url || '';
    if (p.includes('/slow/')) { setTimeout(() => send(200, { ok: true, id: 'slow' }), 20000); return; }
    if (p.includes('/fail500/')) return send(500, { error: 'server down' });
    if (p.includes('/413/')) return send(413, { error: 'too large' });
    if (p.includes('/429/')) return send(429, { error: ERR[lang]['429'] });
    if (p.includes('/400/')) return send(400, { error: ERR[lang]['400'] });
    if (p.includes('/ok/')) return send(200, { ok: true, id: 1001 });
    send(404, { error: 'not found' });
  });
});

server.listen(PORT, '127.0.0.1', () => console.error(`mock feedback server on http://127.0.0.1:${PORT}`));
