require("dotenv").config();

const express = require("express");
const cors = require("cors");
const axios = require("axios");
const crypto = require("crypto");
const QRCode = require("qrcode");
const path = require("path");
const fs = require("fs");
const admin = require("firebase-admin");

const app = express();
app.use(cors());
app.use(express.json({ limit: "2mb" }));

// ✅ Serve Test UI (supports either ./public/index.html or ./index.html)
const PUBLIC_DIR = path.join(__dirname, "public");
if (fs.existsSync(PUBLIC_DIR)) {
  app.use(express.static(PUBLIC_DIR));
  app.get("/", (req, res) => res.sendFile(path.join(PUBLIC_DIR, "index.html")));
} else {
  app.use(express.static(__dirname));
  app.get("/", (req, res) => res.sendFile(path.join(__dirname, "index.html")));
}

// ================== ENV ==================
const PORT = Number(process.env.PORT || 4000);

// Firebase
const FIREBASE_DATABASE_URL = process.env.FIREBASE_DATABASE_URL || "";
const FIREBASE_SERVICE_ACCOUNT_PATH =
  process.env.FIREBASE_SERVICE_ACCOUNT_PATH ||
  process.env.FIREBASE_SERVICE_ACCOUNT ||
  ""; // ✅ accept both

// MoMo (TEST)
const MOMO_ENDPOINT_CREATE =
  process.env.MOMO_ENDPOINT_CREATE ||
  "https://test-payment.momo.vn/v2/gateway/api/create";
const MOMO_PARTNER_CODE = process.env.MOMO_PARTNER_CODE || "";
const MOMO_ACCESS_KEY = process.env.MOMO_ACCESS_KEY || "";
const MOMO_SECRET_KEY = process.env.MOMO_SECRET_KEY || "";

// Public base URL (ngrok https) - để MoMo gọi IPN
const PUBLIC_BASE_URL = process.env.PUBLIC_BASE_URL || `http://localhost:${PORT}`;

// ================== Firebase Admin init ==================
let rtdb = null;

try {
  if (!admin.apps.length) {
    if (FIREBASE_SERVICE_ACCOUNT_PATH) {
      const absPath = path.isAbsolute(FIREBASE_SERVICE_ACCOUNT_PATH)
        ? FIREBASE_SERVICE_ACCOUNT_PATH
        : path.join(__dirname, FIREBASE_SERVICE_ACCOUNT_PATH);

      const serviceAccount = require(absPath);

      admin.initializeApp({
        credential: admin.credential.cert(serviceAccount),
        databaseURL: FIREBASE_DATABASE_URL,
      });
    } else {
      // ⚠️ applicationDefault sẽ lỗi nếu bạn không chạy trên GCP
      admin.initializeApp({
        credential: admin.credential.applicationDefault(),
        databaseURL: FIREBASE_DATABASE_URL,
      });
    }
  }

  rtdb = admin.database();
} catch (e) {
  console.error("⚠️ Firebase Admin not initialized:", e.message);
  rtdb = null;
}

function ensureFirebase(res) {
  if (!rtdb) {
    res.status(500).json({
      message:
        "Firebase Admin chưa init. Hãy set FIREBASE_DATABASE_URL và FIREBASE_SERVICE_ACCOUNT_PATH=./serviceAccountKey.json",
    });
    return false;
  }
  if (!FIREBASE_DATABASE_URL) {
    res.status(500).json({ message: "Missing FIREBASE_DATABASE_URL in .env" });
    return false;
  }
  return true;
}

// ================== Helpers ==================
function hmacSHA256(secret, data) {
  return crypto.createHmac("sha256", secret).update(data).digest("hex");
}

function momoCreateSignature({
  accessKey,
  amount,
  extraData,
  ipnUrl,
  orderId,
  orderInfo,
  partnerCode,
  redirectUrl,
  requestId,
  requestType,
}) {
  const rawSignature =
    `accessKey=${accessKey}` +
    `&amount=${amount}` +
    `&extraData=${extraData}` +
    `&ipnUrl=${ipnUrl}` +
    `&orderId=${orderId}` +
    `&orderInfo=${orderInfo}` +
    `&partnerCode=${partnerCode}` +
    `&redirectUrl=${redirectUrl}` +
    `&requestId=${requestId}` +
    `&requestType=${requestType}`;

  return { rawSignature, signature: hmacSHA256(MOMO_SECRET_KEY, rawSignature) };
}

function momoIpnSignature(body) {
  const rawSignature =
    `accessKey=${MOMO_ACCESS_KEY}` +
    `&amount=${body.amount}` +
    `&extraData=${body.extraData}` +
    `&message=${body.message}` +
    `&orderId=${body.orderId}` +
    `&orderInfo=${body.orderInfo}` +
    `&orderType=${body.orderType}` +
    `&partnerCode=${body.partnerCode}` +
    `&payType=${body.payType}` +
    `&requestId=${body.requestId}` +
    `&responseTime=${body.responseTime}` +
    `&resultCode=${body.resultCode}` +
    `&transId=${body.transId}`;

  return { rawSignature, signature: hmacSHA256(MOMO_SECRET_KEY, rawSignature) };
}

function safeJsonParse(b64) {
  try {
    const s = Buffer.from(String(b64 || ""), "base64").toString("utf8");
    return JSON.parse(s);
  } catch {
    return null;
  }
}

function toInt(v, fallback = 0) {
  const n = Number(v);
  return Number.isFinite(n) ? n : fallback;
}

function mapTierFromPrice(price) {
  const p = toInt(price, 0);
  if (p >= 3000000) return "diamond";
  if (p >= 1500000) return "platinum";
  return "gold";
}

// ================== Routes ==================
app.get("/health", (req, res) => {
  res.json({
    ok: true,
    time: new Date().toISOString(),
    publicBaseUrl: PUBLIC_BASE_URL,
    firebase: !!rtdb,
  });
});

// lấy payment từ RTDB
app.get("/api/payment/:paymentId", async (req, res) => {
  if (!ensureFirebase(res)) return;

  const { paymentId } = req.params;
  if (!paymentId) return res.status(400).json({ message: "Missing paymentId" });

  const snap = await rtdb.ref(`payments/${paymentId}`).get();
  if (!snap.exists()) return res.status(404).json({ message: "Payment not found" });

  res.json({ paymentId, ...snap.val() });
});

// ================== MoMo Create ==================
app.post("/momo/create", async (req, res) => {
  try {
    if (!ensureFirebase(res)) return;

    const {
      paymentId,
      amount: amountFromClient,
      orderInfo,
      requestType,
      method, // "bank" | "wallet"
    } = req.body || {};

    if (!paymentId) return res.status(400).json({ message: "Missing paymentId" });

    // lấy payment từ firebase để fallback amount/orderInfo
    const paymentSnap = await rtdb.ref(`payments/${paymentId}`).get();
    if (!paymentSnap.exists()) {
      return res.status(404).json({ message: "Payment not found in Firebase RTDB" });
    }
    const payment = paymentSnap.val() || {};

    const amount = toInt(amountFromClient ?? payment.amount ?? 0, 0);
    if (!Number.isFinite(amount) || amount < 1000) {
      return res.status(400).json({ message: "Invalid amount (>= 1000)" });
    }

    // ✅ chọn kiểu: bank/ATM để dễ demo QR trên desktop, ví là captureWallet để có deeplink mở app
    const finalRequestType =
      requestType ||
      (method === "atm" || method === "bank" ? "payWithATM" : "captureWallet");

    const partnerCode = MOMO_PARTNER_CODE;
    const accessKey = MOMO_ACCESS_KEY;

    if (!partnerCode || !accessKey || !MOMO_SECRET_KEY) {
      return res.status(500).json({
        message: "Missing MOMO_PARTNER_CODE / MOMO_ACCESS_KEY / MOMO_SECRET_KEY in .env",
      });
    }

    const requestId = `${partnerCode}_${Date.now()}`;
    const orderId = `ORD_${paymentId}_${Date.now()}`;
    const ipnUrl = `${PUBLIC_BASE_URL}/momo/ipn`;
    const redirectUrl = `${PUBLIC_BASE_URL}/momo/return?paymentId=${encodeURIComponent(paymentId)}`;

    const extraData = Buffer.from(JSON.stringify({ paymentId }), "utf8").toString("base64");
    const _orderInfo = orderInfo || payment.packageName || "Gym package payment";

    const { rawSignature, signature } = momoCreateSignature({
      accessKey,
      amount,
      extraData,
      ipnUrl,
      orderId,
      orderInfo: _orderInfo,
      partnerCode,
      redirectUrl,
      requestId,
      requestType: finalRequestType,
    });

    const payload = {
      partnerCode,
      partnerName: "Gym Manager",
      storeId: "GymManager",
      requestId,
      amount,
      orderId,
      orderInfo: _orderInfo,
      redirectUrl,
      ipnUrl,
      lang: "vi",
      requestType: finalRequestType,
      autoCapture: true,
      extraData,
      signature,
    };

    // ✅ tăng timeout cho ổn định
    const momoRes = await axios.post(MOMO_ENDPOINT_CREATE, payload, { timeout: 30000 });
    const data = momoRes.data || {};

    // ✅ deeplink để mở MoMo Test App (chỉ có khi captureWallet)
    const deeplink =
      data.deeplink || data.deeplinkWebInApp || data.deeplinkMiniApp || null;

    // ✅ tạo ảnh QR ngay (data:image/png;base64,...) để nhúng vào index.html
    // ưu tiên qrCodeUrl, fallback payUrl
    let qrDataUrl = null;
    const qrStr = data.qrCodeUrl || data.payUrl || "";
    if (qrStr) qrDataUrl = await QRCode.toDataURL(String(qrStr));

    // lưu info vào firebase
    await rtdb.ref(`payments/${paymentId}`).update({
      method: "momo",
      requestType: finalRequestType,
      orderId,
      orderInfo: _orderInfo,
      amount,
      // keep these if existed
      userId: payment.userId || null,
      packageId: payment.packageId || null,
      packageName: payment.packageName || null,

      payUrl: data.payUrl || null,
      momoQrCodeUrl: data.qrCodeUrl || null,
      momoDeeplink: deeplink,
      momoDeeplinkWebInApp: data.deeplinkWebInApp || null,
      momoDeeplinkMiniApp: data.deeplinkMiniApp || null,
      expiresAt: data.expireTime ? Number(data.expireTime) : null,
      status: payment.status || "pending",
    });

    res.json({
      paymentId,
      requestType: finalRequestType,
      orderId,
      payUrl: data.payUrl || null,
      qrCodeUrl: data.qrCodeUrl || null,
      deeplink, // ✅ mở MoMo Test App nếu có
      deeplinkWebInApp: data.deeplinkWebInApp || null,
      deeplinkMiniApp: data.deeplinkMiniApp || null,
      qrDataUrl, // ✅ HTML dùng cái này để hiện QR
      momo: data,
      rawSignature, // debug
    });
  } catch (e) {
    const status = e.response?.status;
    const momo = e.response?.data;
    console.error("MoMo create error:", status, momo || e.message);
    res.status(500).json({ message: "MoMo create failed", momo });
  }
});

// ================== MoMo IPN (auto update payment + auto activate package) ==================
app.post("/momo/ipn", async (req, res) => {
  try {
    if (!ensureFirebase(res)) return;

    const body = req.body || {};

    const { signature: expected } = momoIpnSignature(body);
    if (!body.signature || body.signature !== expected) {
      console.warn("IPN signature mismatch");
      return res.status(400).json({ message: "Invalid signature" });
    }

    const extra = safeJsonParse(body.extraData);
    const paymentId = extra?.paymentId;
    if (!paymentId) return res.status(400).json({ message: "Missing paymentId" });

    const ok = Number(body.resultCode) === 0;

    const ref = rtdb.ref(`payments/${paymentId}`);
    const snap = await ref.get();
    if (!snap.exists()) return res.status(404).json({ message: "Payment not found" });

    const current = snap.val() || {};
    if (current.status === "paid") return res.status(204).send();

    if (ok) {
      // 1) mark payment paid
      await ref.update({
        status: "paid",
        confirmedAt: admin.database.ServerValue.TIMESTAMP,
        momoTransId: body.transId || null,
        momoPayType: body.payType || null,
        momoResponseTime: body.responseTime || null,
      });

      // 2) auto create registration (match your Flutter RegistrationRepo structure)
      const uid = current.userId;
      const packageId = current.packageId;

      if (uid && packageId) {
        // avoid duplicates: if already created registrationId -> skip
        if (!current.registrationId) {
          // try read package info
          let durationDays = 30;
          let price = current.amount || 0;

          try {
            const pkgSnap = await rtdb.ref(`packages/${packageId}`).get();
            if (pkgSnap.exists()) {
              const pkg = pkgSnap.val() || {};
              if (Number.isFinite(Number(pkg.duration))) durationDays = Number(pkg.duration);
              if (Number.isFinite(Number(pkg.price))) price = Number(pkg.price);
            }
          } catch {}

          const start = Date.now();
          const end = start + durationDays * 24 * 60 * 60 * 1000;

          const regRef = rtdb.ref("registrations").push();
          await regRef.set({
            userId: uid,
            packageId,
            startAt: start,
            endAt: end,
            paid: true,
            paymentMethod: "MOMO",
            paymentId,
            createdAt: admin.database.ServerValue.TIMESTAMP,
          });

          const tier = mapTierFromPrice(price);
          await rtdb.ref(`users/${uid}`).update({ tier });

          await ref.update({ registrationId: regRef.key });
        }
      }
    } else {
      await ref.update({
        status: "rejected",
        confirmedAt: admin.database.ServerValue.TIMESTAMP,
        momoResultCode: body.resultCode,
        momoMessage: body.message || null,
      });
    }

    return res.status(204).send();
  } catch (e) {
    console.error("IPN error:", e.message);
    return res.status(500).json({ message: "IPN error" });
  }
});

// ================== Return URL page ==================
app.get("/momo/return", (req, res) => {
  const { paymentId } = req.query;

  // ✅ Deep link back to app (custom scheme) — change scheme/host if you want
  const appScheme = process.env.APP_DEEPLINK_SCHEME || "gymmanager";
  const appHost = process.env.APP_DEEPLINK_HOST || "payment-return";
  const deepLink = `${appScheme}://${appHost}?paymentId=${encodeURIComponent(paymentId || "")}`;

  res.setHeader("Content-Type", "text/html; charset=utf-8");
  res.send(`<!doctype html>
<html lang="vi">
<head>
  <meta charset="utf-8"/>
  <meta name="viewport" content="width=device-width,initial-scale=1"/>
  <title>Kết quả thanh toán</title>
  <style>
    body{font-family:system-ui,-apple-system,Segoe UI,Roboto,Arial;margin:0;background:#f6f7fb;color:#111827}
    .wrap{max-width:560px;margin:22px auto;padding:0 14px}
    .card{background:#fff;border:1px solid #e5e7eb;border-radius:18px;padding:16px;box-shadow:0 10px 30px rgba(17,24,39,.08)}
    .h{font-size:18px;font-weight:1000;margin:0 0 8px}
    .muted{color:#6b7280;font-size:13px;line-height:1.5}
    .id{font-family:ui-monospace,Menlo,Consolas,monospace;background:#f3f4f6;border:1px solid #e5e7eb;padding:6px 10px;border-radius:10px;display:inline-block}
    .badge{display:inline-flex;align-items:center;gap:8px;border-radius:999px;padding:8px 12px;font-weight:1000;font-size:13px}
    .ok{background:rgba(16,185,129,.14);color:#065f46}
    .pending{background:rgba(245,158,11,.14);color:#92400e}
    .bad{background:rgba(239,68,68,.14);color:#991b1b}
    .row{display:flex;gap:10px;flex-wrap:wrap;margin-top:12px}
    .btn{border:1px solid #e5e7eb;background:#fff;border-radius:12px;padding:10px 12px;font-weight:900;cursor:pointer}
    .btn.primary{background:#111827;color:#fff;border-color:#111827}
    .btn.momo{background:#a50064;color:#fff;border-color:#a50064}
    .hide{display:none}
  </style>
</head>
<body>
  <div class="wrap">
    <div class="card">
      <div class="h">Kết quả thanh toán MoMo</div>
      <div class="muted">paymentId: <span class="id">${paymentId || ""}</span></div>
      <div style="height:10px"></div>

      <div id="statusBox" class="badge pending">⏳ Đang xác nhận...</div>
      <div class="muted" style="margin-top:10px">
        Đang quay về ứng dụng…
      </div>

      <div class="row">
        <button class="btn momo" id="btnOpenApp">Mở lại app</button>
        <button class="btn primary" id="btnRefresh">Tải lại</button>
        <button class="btn" id="btnBack">Về Test UI</button>
      </div>

      <div class="muted" style="margin-top:10px">
        Nếu bạn thấy “Chờ duyệt” quá lâu, mở <span class="id">127.0.0.1:4040</span> xem có POST <span class="id">/momo/ipn</span> hay không.
      </div>
    </div>
  </div>

<script>
  const paymentId = ${JSON.stringify(paymentId || "")};
  const deepLink = ${JSON.stringify(deepLink)};
  const statusBox = document.getElementById("statusBox");

  function setStatus(s){
    if (s === "paid"){
      statusBox.className = "badge ok";
      statusBox.textContent = "✅ Thanh toán thành công";
      return;
    }
    if (s === "rejected"){
      statusBox.className = "badge bad";
      statusBox.textContent = "❌ Thanh toán thất bại / bị từ chối";
      return;
    }
    statusBox.className = "badge pending";
    statusBox.textContent = "⏳ Đang xác nhận... (pending)";
  }

  async function fetchStatus(){
    if (!paymentId) return;
    try{
      const r = await fetch("/api/payment/" + encodeURIComponent(paymentId));
      const j = await r.json();
      setStatus(j.status || "pending");
    }catch(e){}
  }

  function openApp(){
    if (!deepLink || deepLink.indexOf("://") === -1) return;
    // try open app
    window.location.href = deepLink;
  }

  document.getElementById("btnOpenApp").onclick = openApp;
  document.getElementById("btnRefresh").onclick = fetchStatus;
  document.getElementById("btnBack").onclick = () => window.location.href = "/";

  // ✅ auto jump back to app (after small delay so page can render)
  setTimeout(openApp, 300);

  fetchStatus();
  setInterval(fetchStatus, 2000);
</script>
</body>
</html>`);
});
// ================== OpenRouter Chat Helpers (ADD THIS) ==================
const OPENROUTER_API_KEY = process.env.OPENROUTER_API_KEY || "";
const OPENROUTER_MODEL = process.env.OPENROUTER_MODEL || "openai/gpt-4o-mini";
const OPENROUTER_SITE = process.env.OPENROUTER_SITE || "http://localhost";
const OPENROUTER_APP = process.env.OPENROUTER_APP || "Gym Manager App";

async function openrouterChat({ model, messages, system }) {
  if (!OPENROUTER_API_KEY) {
    const err = new Error("Missing OPENROUTER_API_KEY in .env");
    err.status = 500;
    throw err;
  }

  const payload = {
    model: model || OPENROUTER_MODEL,
    messages: [
      ...(system ? [{ role: "system", content: String(system) }] : []),
      ...messages.map((m) => ({
        role: m.role === "assistant" ? "assistant" : "user",
        content: String(m.content ?? "").slice(0, 4000),
      })),
    ],
  };

  const r = await axios.post("https://openrouter.ai/api/v1/chat/completions", payload, {
    headers: {
      Authorization: `Bearer ${OPENROUTER_API_KEY}`,
      "Content-Type": "application/json",
      "HTTP-Referer": OPENROUTER_SITE,
      "X-Title": OPENROUTER_APP,
    },
    timeout: 30000,
  });

  return r.data;
}

// Context rất đơn giản cho đồ án: chỉ pass context từ client + (nếu có firebase) vài info nhẹ
async function buildChatContext({ userId, include }) {
  // include hiện tại bạn set true hết trong route, giữ cho đúng form
  const ctx = { include: include || {}, userId: userId || "" };

  // Nếu firebase chưa init thì vẫn trả ctx cơ bản, không fail
  if (!rtdb) return ctx;

  // Bạn có thể mở rộng sau: packages/schedules/trainers/payments...
  // Đồ án: để nhẹ và ổn định
  return ctx;
}

function buildSystemPrompt(ctx) {
  return `
Bạn là chatbot hỗ trợ trong ứng dụng Gym Manager (tiếng Việt).
Trả lời NGẮN GỌN, đúng tính năng app: gói tập, lịch tập, HLV, thanh toán MoMo, check-in.
Nếu thiếu dữ liệu cụ thể, hãy hỏi lại 1-2 câu ngắn để lấy thông tin.
Context (có thể rỗng): ${JSON.stringify(ctx).slice(0, 8000)}
`.trim();
}

// ================== Chatbot (OpenRouter) ==================
// POST /chat
// body: {
//   messages: [{role:'user'|'assistant', content:'...'}],
//   userId?: string,
//   context?: object,
//   model?: string
// }
app.post("/chat", async (req, res) => {
  try {
    const { messages, userId, context: clientCtx, model } = req.body || {};

    if (!Array.isArray(messages) || messages.length === 0) {
      return res.status(400).json({ message: "messages must be a non-empty array" });
    }

    // ✅ ĐỒ ÁN: load luôn các phần cần thiết, không phụ thuộc pickLastUserText/guessNeeds
    const include = {
      packages: true,
      schedules: true,
      trainers: true,
      payments: true,
    };

    const rtdbCtx = await buildChatContext({
      userId: userId ? String(userId) : "",
      include,
    });

    const mergedCtx = {
      ...rtdbCtx,
      client: clientCtx && typeof clientCtx === "object" ? clientCtx : undefined,
    };

    const system = buildSystemPrompt(mergedCtx);

    const out = await openrouterChat({
      model,
      messages,
      system,
    });

    const reply = out?.choices?.[0]?.message?.content ?? "";

    return res.json({
      ok: true,
      reply,
      model: out?.model || model || OPENROUTER_MODEL,
      usage: out?.usage,
      include,
    });
  } catch (e) {
    const status = e?.status || e?.response?.status || 500;
    const data = e?.response?.data;
    console.error("/chat error:", status, data || e?.message);

    return res.status(status).json({
      message: "Chat failed",
      error: data || e?.message,
    });
  }
});

// ================== Payment Page (looks like MoMo portal + open MoMo Test App) ==================
app.get("/momo/pay/:paymentId", async (req, res) => {
  try {
    if (!ensureFirebase(res)) return;

    const { paymentId } = req.params;
    const snap = await rtdb.ref(`payments/${paymentId}`).get();
    if (!snap.exists()) return res.status(404).send("Payment not found");

    const p = snap.val() || {};
    const payUrl = p.payUrl || "";
    const deeplink =
      p.momoDeeplink || p.momoDeeplinkWebInApp || p.momoDeeplinkMiniApp || "";
    const qrStr = p.momoQrCodeUrl || payUrl;
    const qrDataUrl = qrStr ? await QRCode.toDataURL(String(qrStr)) : "";

    const amount = toInt(p.amount ?? 0, 0);
    const amountText = amount.toLocaleString("vi-VN") + "đ";
    const orderId = p.orderId || "";
    const title = p.packageName || p.packageId || "Gym package";
    const status = p.status || "pending";

    res.setHeader("Content-Type", "text/html; charset=utf-8");
    res.send(`<!doctype html>
<html lang="vi">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <title>Cổng thanh toán MoMo (TEST)</title>
  <style>
    :root{--momo:#a50064;--bg1:#2b0043;--bg2:#a50064;}
    *{box-sizing:border-box}
    body{margin:0;font-family:system-ui,-apple-system,Segoe UI,Roboto,Helvetica,Arial;
      background: radial-gradient(1200px 600px at 20% -10%, rgba(255,255,255,.16), transparent 60%),
                  linear-gradient(135deg, var(--bg1), var(--bg2));
      min-height:100vh;color:#111827;
    }
    .wrap{max-width:860px;margin:0 auto;padding:22px 14px}
    .top{display:flex;align-items:center;justify-content:space-between;gap:12px;color:#fff}
    .brand{display:flex;align-items:center;gap:10px;font-weight:900}
    .logo{width:36px;height:36px;border-radius:12px;background:#fff;color:var(--momo);
      display:grid;place-items:center;font-weight:1000}
    .pill{display:inline-flex;gap:8px;align-items:center;padding:6px 10px;border-radius:999px;
      font-weight:900;font-size:12px;
      background:${status === "paid" ? "rgba(16,185,129,.18)" : "rgba(245,158,11,.18)"};
      color:${status === "paid" ? "#065f46" : "#92400e"};
    }
    .card{margin-top:16px;background:rgba(255,255,255,.96);border:1px solid rgba(255,255,255,.35);
      border-radius:22px;box-shadow:0 25px 70px rgba(0,0,0,.25);overflow:hidden}
    .card-inner{padding:18px}
    .title{margin:0;font-size:22px;font-weight:1000}
    .muted{color:#6b7280;font-size:13px;line-height:1.55}
    .grid{display:grid;grid-template-columns: 1fr 360px;gap:16px;margin-top:14px}
    @media (max-width:860px){.grid{grid-template-columns:1fr}}
    .summary{background:#fff;border:1px solid #e5e7eb;border-radius:18px;padding:14px}
    .kv{display:grid;grid-template-columns:120px 1fr;gap:8px 10px;font-size:14px}
    .kv b{font-weight:900}
    .amount{font-size:28px;font-weight:1100;color:var(--momo);margin-top:6px}
    .qrbox{background:#fff;border:1px solid #e5e7eb;border-radius:18px;padding:14px;display:grid;place-items:center}
    img{width:100%;max-width:320px;border-radius:14px;border:1px solid #e5e7eb;padding:10px;background:#fff}
    .row{display:flex;flex-wrap:wrap;gap:10px;margin-top:12px}
    .btn{display:inline-flex;align-items:center;justify-content:center;gap:8px;padding:12px 14px;border-radius:14px;border:0;
      background:var(--momo);color:#fff;font-weight:1000;text-decoration:none}
    .btn2{display:inline-flex;align-items:center;justify-content:center;gap:8px;padding:12px 14px;border-radius:14px;border:1px solid #e5e7eb;
      background:#fff;color:#111827;font-weight:900;text-decoration:none}
    .foot{padding:12px 18px;background:rgba(17,24,39,.04);border-top:1px solid rgba(17,24,39,.06)}
  </style>
</head>
<body>
  <div class="wrap">
    <div class="top">
      <div class="brand"><div class="logo">mo</div><div>GYM MANAGER • MoMo (TEST)</div></div>
      <div class="pill">● ${status}</div>
    </div>

    <div class="card">
      <div class="card-inner">
        <h2 class="title">Thanh toán MoMo</h2>
        <div class="muted">Nếu bạn đang chạy trên emulator, hãy quét QR bằng <b>điện thoại thật</b> để thanh toán.</div>

        <div class="grid">
          <div class="summary">
            <div class="muted">Thông tin đơn hàng</div>
            <div class="amount">${amountText}</div>
            <div style="height:10px"></div>

            <div class="kv">
              <div class="muted">Gói</div><div><b>${title}</b></div>
              <div class="muted">OrderId</div><div><b>${orderId || "(chưa có)"}</b></div>
              <div class="muted">PaymentId</div><div><b>${paymentId}</b></div>
            </div>

            <div class="row">
              ${deeplink ? `<a class="btn" href="${deeplink}">Mở MoMo Test App</a>` : ""}
              ${payUrl ? `<a class="btn" href="${payUrl}" target="_blank" rel="noreferrer">Mở cổng thanh toán (Web)</a>` : ""}
              <a class="btn2" href="/" target="_blank">Về Test UI</a>
            </div>

            <div class="muted" style="margin-top:10px">
              Tip: để tự cập nhật <b>paid</b> + tự kích hoạt gói, IPN phải chạy qua <b>PUBLIC_BASE_URL</b> (https ngrok).
            </div>
          </div>

          <div class="qrbox">
            ${qrDataUrl ? `<img src="${qrDataUrl}" alt="MoMo QR"/>` : `<div class="muted">Chưa có QR (hãy gọi /momo/create trước)</div>`}
          </div>
        </div>
      </div>

      <div class="foot">
        <div class="muted">Trạng thái hiện tại: <b>${status}</b></div>
      </div>
    </div>
  </div>
</body>
</html>`);
  } catch (e) {
    console.error("QR page error:", e.message);
    res.status(500).send("QR page error");
  }
});

app.listen(PORT, () => {
  console.log(`✅ Server running http://localhost:${PORT}`);
  console.log(`PUBLIC_BASE_URL = ${PUBLIC_BASE_URL}`);
});
