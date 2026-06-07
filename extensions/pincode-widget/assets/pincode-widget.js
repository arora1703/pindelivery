(function () {
  "use strict";

  const APP_PROXY_BASE = "/apps/pindeliver";

  async function fetchConfig(shop) {
    try {
      const res = await fetch(`${APP_PROXY_BASE}/api/widget-config?shop=${encodeURIComponent(shop)}`);
      if (!res.ok) return null;
      return res.json();
    } catch {
      return null;
    }
  }

  function applyDesign(widget, design) {
    if (!design) return;

    const {
      textColor = "#333333",
      buttonColor = "#008060",
      bgColor = "#ffffff",
      borderColor = "#d1d5db",
      borderRadius = 4,
      fontSize = 14,
      customCss = "",
    } = design;

    const styleId = "pindeliver-style";
    let style = document.getElementById(styleId);
    if (!style) {
      style = document.createElement("style");
      style.id = styleId;
      document.head.appendChild(style);
    }

    style.textContent = `
      .pindeliver-widget {
        background: ${bgColor};
        padding: 12px;
        border: 1px solid ${borderColor};
        border-radius: ${borderRadius}px;
        font-size: ${fontSize}px;
        color: ${textColor};
        max-width: 420px;
      }
      .pindeliver-label {
        display: block;
        font-weight: 600;
        margin-bottom: 8px;
        color: ${textColor};
        font-size: ${fontSize}px;
      }
      .pindeliver-input-row {
        display: flex;
        gap: 8px;
        align-items: center;
      }
      .pindeliver-input {
        flex: 1;
        padding: 8px 12px;
        border: 1px solid ${borderColor};
        border-radius: ${borderRadius}px;
        font-size: ${fontSize}px;
        outline: none;
        color: ${textColor};
      }
      .pindeliver-input:focus {
        border-color: ${buttonColor};
        box-shadow: 0 0 0 2px ${buttonColor}33;
      }
      .pindeliver-btn {
        padding: 8px 16px;
        background: ${buttonColor};
        color: #fff;
        border: none;
        border-radius: ${borderRadius}px;
        font-size: ${fontSize}px;
        cursor: pointer;
        font-weight: 600;
        transition: opacity 0.15s;
      }
      .pindeliver-btn:hover { opacity: 0.88; }
      .pindeliver-btn:disabled { opacity: 0.5; cursor: not-allowed; }
      .pindeliver-result {
        margin-top: 8px;
        font-size: ${fontSize}px;
        min-height: 20px;
        color: ${textColor};
      }
      .pindeliver-result.success { color: #008060; }
      .pindeliver-result.error { color: #d72c0d; }
      .pindeliver-badge { margin-top: 6px; }
      ${customCss || ""}
    `;
  }

  async function checkDelivery(shop, productId, pincode) {
    const res = await fetch(`${APP_PROXY_BASE}/api/check-delivery`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ shop, productId, pincode }),
    });
    if (!res.ok) throw new Error("Request failed");
    return res.json();
  }

  function initWidget(widget) {
    const shop = widget.dataset.shop;
    const productId = widget.dataset.productId;

    if (!shop) return;

    const input = widget.querySelector(".pindeliver-input");
    const btn = widget.querySelector(".pindeliver-btn");
    const result = widget.querySelector(".pindeliver-result");
    const badge = widget.querySelector(".pindeliver-badge");

    if (!input || !btn || !result) return;

    let config = null;
    let debounceTimer = null;

    fetchConfig(shop).then((cfg) => {
      config = cfg;
      applyDesign(widget, cfg?.designSettings);

      if (cfg?.designSettings?.showBadge !== false && (!cfg || cfg.plan === "free")) {
        badge.style.display = "block";
      }
    });

    function setResult(message, type) {
      result.textContent = message;
      result.className = "pindeliver-result " + (type || "");
    }

    async function doCheck() {
      const pincode = input.value.trim();
      if (!/^\d{6}$/.test(pincode)) {
        setResult("Please enter a valid 6-digit pincode.", "error");
        return;
      }

      btn.disabled = true;
      setResult("Checking…", "");

      try {
        const data = await checkDelivery(shop, productId, pincode);
        if (data.available) {
          setResult(data.message || "Delivery available.", "success");
        } else {
          setResult(data.message || "Not serviceable in your area.", "error");
        }
      } catch {
        setResult("Unable to check delivery. Please try again.", "error");
      } finally {
        btn.disabled = false;
      }
    }

    btn.addEventListener("click", doCheck);

    input.addEventListener("input", () => {
      clearTimeout(debounceTimer);
      const val = input.value.trim();
      if (val.length === 6 && /^\d{6}$/.test(val)) {
        debounceTimer = setTimeout(doCheck, 400);
      } else {
        setResult("", "");
      }
    });

    input.addEventListener("keydown", (e) => {
      if (e.key === "Enter") doCheck();
    });
  }

  function initAll() {
    document.querySelectorAll(".pindeliver-widget").forEach(initWidget);
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", initAll);
  } else {
    initAll();
  }
})();

