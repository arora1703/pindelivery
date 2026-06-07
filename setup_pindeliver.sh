#!/bin/bash
set -e
echo "Creating PinDeliver files..."

cat > '.env.example' << 'PINDELIVER_EOF__ENV_EXAMPLE'
# Shopify App Credentials
SHOPIFY_API_KEY=your_shopify_api_key_here
SHOPIFY_API_SECRET=your_shopify_api_secret_here

# OAuth Scopes (comma-separated)
SCOPES=read_products,write_products,read_orders

# App URL (your tunnel or production URL)
HOST=https://your-tunnel-url.trycloudflare.com
SHOPIFY_APP_URL=https://your-tunnel-url.trycloudflare.com

# Database (MySQL)
DATABASE_URL=mysql://user:password@localhost:3306/pindeliver

# Encryption key for API credentials stored in DB (use a strong random string)
APP_SECRET=change-this-to-a-random-32-char-string
ENCRYPTION_KEY=change-this-to-a-random-32-char-string

# Node environment
NODE_ENV=development

PINDELIVER_EOF__ENV_EXAMPLE

cat > '.gitignore' << 'PINDELIVER_EOF__GITIGNORE'
node_modules/
.env
build/
.cache/
public/build/
.DS_Store
*.log
.shopify/

PINDELIVER_EOF__GITIGNORE

cat > 'package.json' << 'PINDELIVER_EOF_PACKAGE_JSON'
{
  "name": "pindeliver",
  "private": true,
  "scripts": {
    "build": "remix vite:build",
    "dev": "shopify app dev",
    "lint": "eslint --cache --cache-location ./node_modules/.cache/eslint .",
    "setup": "prisma generate && prisma migrate deploy",
    "config:link": "shopify app config link",
    "generate": "shopify app generate",
    "deploy": "shopify app deploy",
    "shopify": "shopify",
    "info": "shopify app info",
    "prisma": "prisma",
    "graphql-codegen": "graphql-codegen"
  },
  "dependencies": {
    "@prisma/client": "^5.13.0",
    "@remix-run/node": "^2.9.2",
    "@remix-run/react": "^2.9.2",
    "@remix-run/serve": "^2.9.2",
    "@shopify/app-bridge-react": "^4.1.6",
    "@shopify/polaris": "^13.0.0",
    "@shopify/shopify-app-remix": "^3.2.0",
    "@shopify/shopify-app-session-storage-prisma": "^5.0.5",
    "crypto-js": "^4.2.0",
    "isbot": "^5.1.0",
    "react": "^18.2.0",
    "react-dom": "^18.2.0"
  },
  "devDependencies": {
    "@remix-run/dev": "^2.9.2",
    "eslint": "^8.57.0",
    "eslint-config-prettier": "^9.1.0",
    "prettier": "^3.2.5",
    "prisma": "^5.13.0",
    "vite": "^5.2.0",
    "vite-tsconfig-paths": "^5.0.1",
    "@shopify/api-codegen-preset": "^1.1.1"
  },
  "workspaces": [
    "extensions/*"
  ],
  "engines": {
    "node": ">=18.20.0"
  }
}

PINDELIVER_EOF_PACKAGE_JSON

cat > 'remix.config.js' << 'PINDELIVER_EOF_REMIX_CONFIG_JS'
/** @type {import('@remix-run/dev').AppConfig} */
export default {
  ignoredRouteFiles: ["**/.*"],
  serverModuleFormat: "esm",
  future: {
    v3_fetcherPersist: true,
    v3_relativeSplatPath: true,
    v3_throwAbortReason: true,
  },
};

PINDELIVER_EOF_REMIX_CONFIG_JS

cat > 'shopify.app.toml' << 'PINDELIVER_EOF_SHOPIFY_APP_TOML'
name = "pindeliver"
client_id = "YOUR_SHOPIFY_API_KEY"
application_url = "https://YOUR_APP_URL"
embedded = true

[access_scopes]
scopes = "read_products,write_products"

[auth]
redirect_urls = [
  "https://YOUR_APP_URL/auth/callback",
  "https://YOUR_APP_URL/auth/shopify/callback",
  "https://YOUR_APP_URL/api/auth/callback"
]

[webhooks]
api_version = "2024-04"

  [[webhooks.subscriptions]]
  topics = ["app/uninstalled"]
  uri = "/webhooks"

  [[webhooks.subscriptions]]
  topics = ["app_subscriptions/update"]
  uri = "/webhooks"

[app_proxy]
url = "https://YOUR_APP_URL/apps/pindeliver"
subpath = "pindeliver"
prefix = "apps"

[pos]
embedded = false

PINDELIVER_EOF_SHOPIFY_APP_TOML

cat > 'vite.config.js' << 'PINDELIVER_EOF_VITE_CONFIG_JS'
import { vitePlugin as remix } from "@remix-run/dev";
import { defineConfig } from "vite";
import tsconfigPaths from "vite-tsconfig-paths";

// Related: https://github.com/remix-run/remix/issues/2835#issuecomment-1144947939
// Replace the HOST env var with the URL of your Shopify app
if (
  process.env.HOST &&
  (!process.env.SHOPIFY_APP_URL ||
    process.env.SHOPIFY_APP_URL === process.env.HOST)
) {
  process.env.SHOPIFY_APP_URL = process.env.HOST;
  delete process.env.HOST;
}

const host = new URL(process.env.SHOPIFY_APP_URL || "http://localhost")
  .hostname;
let hmrConfig;
if (host === "localhost") {
  hmrConfig = {
    protocol: "ws",
    host: "localhost",
    port: 64999,
    clientPort: 64999,
  };
} else {
  hmrConfig = {
    protocol: "wss",
    host: host,
    port: parseInt(process.env.FRONTEND_PORT) || 8002,
    clientPort: 443,
  };
}

export default defineConfig({
  server: {
    port: Number(process.env.PORT || 3000),
    hmr: hmrConfig,
    fs: {
      allow: ["app", "node_modules"],
    },
  },
  plugins: [
    remix({
      ignoredRouteFiles: ["**/.*"],
    }),
  ],
  build: {
    assetsInlineLimit: 0,
  },
  optimizeDeps: {
    include: ["@shopify/polaris"],
  },
});

PINDELIVER_EOF_VITE_CONFIG_JS

mkdir -p "prisma"
cat > 'prisma/schema.prisma' << 'PINDELIVER_EOF_PRISMA_SCHEMA_PRISMA'
generator client {
  provider = "prisma-client-js"
}

datasource db {
  provider = "mysql"
  url      = env("DATABASE_URL")
}

model Session {
  id            String    @id
  shop          String
  state         String
  isOnline      Boolean   @default(false)
  scope         String?
  expires       DateTime?
  accessToken   String
  userId        BigInt?
  firstName     String?
  lastName      String?
  email         String?
  accountOwner  Boolean   @default(false)
  locale        String?
  collaborator  Boolean?  @default(false)
  emailVerified Boolean?  @default(false)
}

model Shop {
  id          Int      @id @default(autoincrement())
  shopDomain  String   @unique
  plan        String   @default("free")
  accessToken String
  installedAt DateTime @default(now())
  updatedAt   DateTime @updatedAt

  deliverySettings DeliverySettings?
  designSettings   DesignSettings?
  checkUsages      CheckUsage[]
  billings         Billing[]
}

model DeliverySettings {
  id              Int      @id @default(autoincrement())
  shopId          Int      @unique
  shop            Shop     @relation(fields: [shopId], references: [id])
  partner         String   @default("default")
  apiKey          String?
  apiSecret       String?
  pickupPincode   String?
  defaultDays     Int      @default(5)
  excludeSundays  Boolean  @default(false)
  excludeHolidays Boolean  @default(false)
  holidayList     Json?
  fallbackDays    Int      @default(7)
  deliveryMessage String   @default("Delivered by {date}")
  fallbackMessage String   @default("Not serviceable in your area")
  updatedAt       DateTime @updatedAt
}

model DesignSettings {
  id           Int      @id @default(autoincrement())
  shopId       Int      @unique
  shop         Shop     @relation(fields: [shopId], references: [id])
  textColor    String   @default("#333333")
  buttonColor  String   @default("#008060")
  bgColor      String   @default("#ffffff")
  borderColor  String   @default("#d1d5db")
  borderRadius Int      @default(4)
  fontSize     Int      @default(14)
  customCss    String?  @db.Text
  showBadge    Boolean  @default(true)
  updatedAt    DateTime @updatedAt
}

model CheckUsage {
  id            Int      @id @default(autoincrement())
  shopId        Int
  shop          Shop     @relation(fields: [shopId], references: [id])
  month         String
  count         Int      @default(0)
  overageBilled Boolean  @default(false)
  updatedAt     DateTime @updatedAt

  @@unique([shopId, month])
}

model Billing {
  id        Int      @id @default(autoincrement())
  shopId    Int
  shop      Shop     @relation(fields: [shopId], references: [id])
  chargeId  String
  status    String
  plan      String
  amount    Float
  createdAt DateTime @default(now())
}

PINDELIVER_EOF_PRISMA_SCHEMA_PRISMA

mkdir -p "extensions/pincode-widget"
cat > 'extensions/pincode-widget/shopify.extension.toml' << 'PINDELIVER_EOF_EXTENSIONS_PINCODE-WIDGET_SHOPIFY_EXTENSION_TOML'
api_version = "2024-04"

[[extensions]]
type = "theme"
name = "PinDeliver Pincode Widget"
handle = "pincode-widget"


PINDELIVER_EOF_EXTENSIONS_PINCODE-WIDGET_SHOPIFY_EXTENSION_TOML

mkdir -p "extensions/pincode-widget/assets"
cat > 'extensions/pincode-widget/assets/pincode-widget.js' << 'PINDELIVER_EOF_EXTENSIONS_PINCODE-WIDGET_ASSETS_PINCODE-WIDGET_JS'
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

PINDELIVER_EOF_EXTENSIONS_PINCODE-WIDGET_ASSETS_PINCODE-WIDGET_JS

mkdir -p "extensions/pincode-widget/blocks"
cat > 'extensions/pincode-widget/blocks/pincode-widget.liquid' << 'PINDELIVER_EOF_EXTENSIONS_PINCODE-WIDGET_BLOCKS_PINCODE-WIDGET_LIQUID'
{% comment %}
  PinDeliver Pincode Widget Block
  Merchants drag-and-drop this onto their product page template in the theme editor.
{% endcomment %}

<div
  class="pindeliver-widget"
  data-shop="{{ shop.permanent_domain }}"
  data-product-id="{{ product.id }}"
>
  <div class="pindeliver-inner">
    <label class="pindeliver-label" for="pindeliver-pincode-{{ block.id }}">
      Check Delivery
    </label>
    <div class="pindeliver-input-row">
      <input
        id="pindeliver-pincode-{{ block.id }}"
        class="pindeliver-input"
        type="text"
        inputmode="numeric"
        pattern="[0-9]{6}"
        maxlength="6"
        placeholder="Enter 6-digit pincode"
        aria-label="Enter pincode to check delivery"
      />
      <button class="pindeliver-btn" type="button" aria-label="Check delivery">
        Check
      </button>
    </div>
    <div class="pindeliver-result" role="status" aria-live="polite"></div>
    <div class="pindeliver-badge" style="display:none;">
      <a href="https://apps.shopify.com/pindeliver" target="_blank" rel="noopener noreferrer" style="font-size:11px;color:#aaa;text-decoration:none;">
        Powered by PinDeliver
      </a>
    </div>
  </div>
</div>

<script src="{{ 'pincode-widget.js' | asset_url }}" defer></script>

{% schema %}
{
  "name": "PinDeliver Widget",
  "target": "section",
  "settings": []
}
{% endschema %}

PINDELIVER_EOF_EXTENSIONS_PINCODE-WIDGET_BLOCKS_PINCODE-WIDGET_LIQUID

mkdir -p "app"
cat > 'app/db.server.js' << 'PINDELIVER_EOF_APP_DB_SERVER_JS'
import { PrismaClient } from "@prisma/client";

let prisma;

if (process.env.NODE_ENV === "production") {
  prisma = new PrismaClient();
} else {
  if (!global.__db__) {
    global.__db__ = new PrismaClient();
  }
  prisma = global.__db__;
  prisma.$connect();
}

export { prisma };

PINDELIVER_EOF_APP_DB_SERVER_JS

mkdir -p "app"
cat > 'app/entry.client.jsx' << 'PINDELIVER_EOF_APP_ENTRY_CLIENT_JSX'
import { RemixBrowser } from "@remix-run/react";
import { startTransition, StrictMode } from "react";
import { hydrateRoot } from "react-dom/client";

startTransition(() => {
  hydrateRoot(
    document,
    <StrictMode>
      <RemixBrowser />
    </StrictMode>
  );
});

PINDELIVER_EOF_APP_ENTRY_CLIENT_JSX

mkdir -p "app"
cat > 'app/entry.server.jsx' << 'PINDELIVER_EOF_APP_ENTRY_SERVER_JSX'
import { PassThrough } from "stream";
import { renderToPipeableStream } from "react-dom/server";
import { RemixServer } from "@remix-run/react";
import { createReadableStreamFromReadable } from "@remix-run/node";
import { isbot } from "isbot";
import { addDocumentResponseHeaders } from "./shopify.server";

const ABORT_DELAY = 5_000;

export default async function handleRequest(
  request,
  responseStatusCode,
  responseHeaders,
  remixContext
) {
  addDocumentResponseHeaders(request, responseHeaders);
  const userAgent = request.headers.get("user-agent");
  const callbackName = isbot(userAgent ?? "") ? "onAllReady" : "onShellReady";

  return new Promise((resolve, reject) => {
    const { pipe, abort } = renderToPipeableStream(
      <RemixServer
        context={remixContext}
        url={request.url}
        abortDelay={ABORT_DELAY}
      />,
      {
        [callbackName]: () => {
          const body = new PassThrough();
          const stream = createReadableStreamFromReadable(body);

          responseHeaders.set("Content-Type", "text/html");
          resolve(
            new Response(stream, {
              headers: responseHeaders,
              status: responseStatusCode,
            })
          );

          pipe(body);
        },
        onShellError(error) {
          reject(error);
        },
        onError(error) {
          responseStatusCode = 500;
          console.error(error);
        },
      }
    );

    setTimeout(abort, ABORT_DELAY);
  });
}

PINDELIVER_EOF_APP_ENTRY_SERVER_JSX

mkdir -p "app"
cat > 'app/root.jsx' << 'PINDELIVER_EOF_APP_ROOT_JSX'
import {
  Links,
  Meta,
  Outlet,
  Scripts,
  ScrollRestoration,
} from "@remix-run/react";

export default function App() {
  return (
    <html>
      <head>
        <meta charSet="utf-8" />
        <meta name="viewport" content="width=device-width,initial-scale=1" />
        <link rel="preconnect" href="https://cdn.shopify.com/" />
        <link
          rel="stylesheet"
          href="https://cdn.shopify.com/static/fonts/inter/v4/styles.css"
        />
        <Meta />
        <Links />
      </head>
      <body>
        <Outlet />
        <ScrollRestoration />
        <Scripts />
      </body>
    </html>
  );
}

PINDELIVER_EOF_APP_ROOT_JSX

mkdir -p "app"
cat > 'app/shopify.server.js' << 'PINDELIVER_EOF_APP_SHOPIFY_SERVER_JS'
import "@shopify/shopify-app-remix/adapters/node";
import {
  ApiVersion,
  AppDistribution,
  shopifyApp,
  BillingInterval,
} from "@shopify/shopify-app-remix/server";
import { PrismaSessionStorage } from "@shopify/shopify-app-session-storage-prisma";
import { prisma } from "./db.server";

export const PLANS = {
  FREE: "free",
  GROWTH: "growth",
  ADVANCE: "advance",
};

export const BILLING_PLANS = {
  [PLANS.GROWTH]: {
    amount: 5,
    currencyCode: "USD",
    interval: BillingInterval.Every30Days,
    trialDays: 0,
    replacementBehavior: undefined,
  },
  [PLANS.ADVANCE]: {
    amount: 8,
    currencyCode: "USD",
    interval: BillingInterval.Every30Days,
    trialDays: 0,
    replacementBehavior: undefined,
  },
};

const shopify = shopifyApp({
  apiKey: process.env.SHOPIFY_API_KEY,
  apiSecretKey: process.env.SHOPIFY_API_SECRET || "",
  apiVersion: ApiVersion.April24,
  scopes: process.env.SCOPES?.split(",") || [
    "read_products",
    "write_products",
    "read_orders",
  ],
  appUrl: process.env.SHOPIFY_APP_URL || process.env.HOST || "",
  authPathPrefix: "/auth",
  sessionStorage: new PrismaSessionStorage(prisma),
  distribution: AppDistribution.AppStore,
  billing: {
    [PLANS.GROWTH]: {
      lineItems: [
        {
          amount: 5,
          currencyCode: "USD",
          interval: BillingInterval.Every30Days,
          label: "Growth Plan",
        },
      ],
    },
    [PLANS.ADVANCE]: {
      lineItems: [
        {
          amount: 8,
          currencyCode: "USD",
          interval: BillingInterval.Every30Days,
          label: "Advance Plan",
        },
      ],
    },
  },
  webhooks: {
    APP_UNINSTALLED: {
      deliveryMethod: "http",
      callbackUrl: "/webhooks",
    },
    APP_SUBSCRIPTIONS_UPDATE: {
      deliveryMethod: "http",
      callbackUrl: "/webhooks",
    },
  },
  hooks: {
    afterAuth: async ({ session }) => {
      shopify.registerWebhooks({ session });

      // Upsert shop record
      await prisma.shop.upsert({
        where: { shopDomain: session.shop },
        update: { accessToken: session.accessToken },
        create: {
          shopDomain: session.shop,
          accessToken: session.accessToken,
          plan: PLANS.FREE,
        },
      });
    },
  },
  future: {
    unstable_newEmbeddedAuthStrategy: true,
  },
  ...(process.env.SHOP_CUSTOM_DOMAIN
    ? { customShopDomains: [process.env.SHOP_CUSTOM_DOMAIN] }
    : {}),
});

export default shopify;
export const apiVersion = ApiVersion.April24;
export const addDocumentResponseHeaders = shopify.addDocumentResponseHeaders;
export const authenticate = shopify.authenticate;
export const unauthenticated = shopify.unauthenticated;
export const login = shopify.login;
export const registerWebhooks = shopify.registerWebhooks;
export const sessionStorage = shopify.sessionStorage;

PINDELIVER_EOF_APP_SHOPIFY_SERVER_JS

mkdir -p "app/services"
cat > 'app/services/billing.server.js' << 'PINDELIVER_EOF_APP_SERVICES_BILLING_SERVER_JS'
import { prisma } from "../db.server.js";
import { PLANS } from "../shopify.server.js";

export const PLAN_DETAILS = {
  [PLANS.FREE]: {
    name: "Free",
    amount: 0,
    included: 250,
    overageRate: 1,
    features: ["250 checks/month", "Pre-defined design", "All delivery partners", "PDP theme block"],
  },
  [PLANS.GROWTH]: {
    name: "Growth",
    amount: 5,
    included: 1000,
    overageRate: 1,
    features: ["1,000 checks/month", "Text color customization", "Additional line details", "All delivery partners"],
  },
  [PLANS.ADVANCE]: {
    name: "Advance",
    amount: 8,
    included: 2000,
    overageRate: 1,
    features: ["2,000 checks/month", "Full custom design", "Custom CSS", "Badge removal", "All delivery partners"],
  },
};

export function getPlanDetails(plan) {
  return PLAN_DETAILS[plan] || PLAN_DETAILS[PLANS.FREE];
}

export async function recordBilling(shopId, chargeId, status, plan, amount) {
  return prisma.billing.create({
    data: { shopId, chargeId, status, plan, amount },
  });
}

export async function updateShopPlan(shopDomain, plan) {
  return prisma.shop.update({
    where: { shopDomain },
    data: { plan },
  });
}

export async function getLatestBilling(shopId) {
  return prisma.billing.findFirst({
    where: { shopId },
    orderBy: { createdAt: "desc" },
  });
}

/**
 * Create or upgrade a Shopify recurring subscription for the given plan.
 * Returns the confirmation URL for redirect.
 *
 * @param {object} admin - Shopify admin GraphQL client
 * @param {object} shop - Shop record from DB
 * @param {string} plan - Plan name (growth | advance)
 * @returns {Promise<string>} Confirmation URL
 */
export async function createSubscription(admin, shop, plan) {
  const planDetail = PLAN_DETAILS[plan];
  if (!planDetail || planDetail.amount === 0) {
    throw new Error(`Invalid paid plan: ${plan}`);
  }

  const returnUrl = `${process.env.SHOPIFY_APP_URL || process.env.HOST}/app/billing?shop=${shop.shopDomain}&plan=${plan}`;

  const mutation = `
    mutation AppSubscriptionCreate($name: String!, $lineItems: [AppSubscriptionLineItemInput!]!, $returnUrl: URL!, $test: Boolean) {
      appSubscriptionCreate(name: $name, lineItems: $lineItems, returnUrl: $returnUrl, test: $test) {
        appSubscription {
          id
          status
        }
        confirmationUrl
        userErrors {
          field
          message
        }
      }
    }
  `;

  const response = await admin.graphql(mutation, {
    variables: {
      name: `PinDeliver ${planDetail.name} Plan`,
      returnUrl,
      test: process.env.NODE_ENV !== "production",
      lineItems: [
        {
          plan: {
            appRecurringPricingDetails: {
              price: { amount: planDetail.amount.toFixed(2), currencyCode: "USD" },
              interval: "EVERY_30_DAYS",
            },
          },
        },
      ],
    },
  });

  const data = await response.json();
  const result = data?.data?.appSubscriptionCreate;

  if (result?.userErrors?.length > 0) {
    throw new Error(result.userErrors.map((e) => e.message).join(", "));
  }

  const chargeId = result?.appSubscription?.id;
  const confirmationUrl = result?.confirmationUrl;

  if (!confirmationUrl) {
    throw new Error("No confirmation URL returned from Shopify");
  }

  if (chargeId) {
    await prisma.billing.create({
      data: {
        shopId: shop.id,
        chargeId,
        status: "pending",
        plan,
        amount: planDetail.amount,
      },
    });
  }

  return confirmationUrl;
}

/**
 * Sync shop plan from a Shopify subscription update webhook payload.
 *
 * @param {string} shopDomain
 * @param {object} payload - Webhook payload
 */
export async function syncPlanFromWebhook(shopDomain, payload) {
  const status = payload?.app_subscription?.status;
  const chargeId = payload?.app_subscription?.admin_graphql_api_id;

  if (!chargeId) return;

  const billing = await prisma.billing.findFirst({
    where: { chargeId },
  });

  if (!billing) return;

  await prisma.billing.update({
    where: { id: billing.id },
    data: { status: status?.toLowerCase() || "unknown" },
  });

  if (status === "ACTIVE") {
    await prisma.shop.update({
      where: { id: billing.shopId },
      data: { plan: billing.plan },
    });
  } else if (["DECLINED", "EXPIRED", "CANCELLED"].includes(status)) {
    await prisma.shop.update({
      where: { id: billing.shopId },
      data: { plan: PLANS.FREE },
    });
  }
}

PINDELIVER_EOF_APP_SERVICES_BILLING_SERVER_JS

mkdir -p "app/services"
cat > 'app/services/encryption.js' << 'PINDELIVER_EOF_APP_SERVICES_ENCRYPTION_JS'
import CryptoJS from "crypto-js";

const SECRET_KEY = process.env.ENCRYPTION_KEY || process.env.APP_SECRET || "fallback-secret-key-change-in-production";

/**
 * Encrypt a plaintext string using AES-256.
 * @param {string} text - The plaintext to encrypt.
 * @returns {string} The encrypted ciphertext as a string.
 */
export function encrypt(text) {
  if (!text) return null;
  const ciphertext = CryptoJS.AES.encrypt(text, SECRET_KEY).toString();
  return ciphertext;
}

/**
 * Decrypt a ciphertext string.
 * @param {string} ciphertext - The encrypted string.
 * @returns {string} The decrypted plaintext.
 */
export function decrypt(ciphertext) {
  if (!ciphertext) return null;
  try {
    const bytes = CryptoJS.AES.decrypt(ciphertext, SECRET_KEY);
    const originalText = bytes.toString(CryptoJS.enc.Utf8);
    return originalText || null;
  } catch (error) {
    console.error("Decryption failed:", error);
    return null;
  }
}

/**
 * Encrypt an object's sensitive fields in-place.
 * @param {Object} obj - The object containing fields to encrypt.
 * @param {string[]} fields - Field names to encrypt.
 * @returns {Object} New object with specified fields encrypted.
 */
export function encryptFields(obj, fields) {
  const result = { ...obj };
  for (const field of fields) {
    if (result[field] !== undefined && result[field] !== null) {
      result[field] = encrypt(result[field]);
    }
  }
  return result;
}

/**
 * Decrypt an object's sensitive fields in-place.
 * @param {Object} obj - The object containing encrypted fields.
 * @param {string[]} fields - Field names to decrypt.
 * @returns {Object} New object with specified fields decrypted.
 */
export function decryptFields(obj, fields) {
  const result = { ...obj };
  for (const field of fields) {
    if (result[field] !== undefined && result[field] !== null) {
      result[field] = decrypt(result[field]);
    }
  }
  return result;
}

PINDELIVER_EOF_APP_SERVICES_ENCRYPTION_JS

mkdir -p "app/services"
cat > 'app/services/usage.server.js' << 'PINDELIVER_EOF_APP_SERVICES_USAGE_SERVER_JS'
import { prisma } from "../db.server.js";

/**
 * Plan limits for pincode checks per month.
 */
export const PLAN_LIMITS = {
  free: { included: 250, overageRate: 0 },
  growth: { included: 1000, overageRate: 1 },
  advance: { included: 2000, overageRate: 1 },
};

/**
 * Get the current month in YYYY-MM format.
 */
function currentMonth() {
  const d = new Date();
  const y = d.getFullYear();
  const m = String(d.getMonth() + 1).padStart(2, "0");
  return `${y}-${m}`;
}

/**
 * Get plan limits for a given plan name.
 * @param {string} plan
 * @returns {{ included: number, overageRate: number }}
 */
export function getPlanLimit(plan) {
  return PLAN_LIMITS[plan] || PLAN_LIMITS.free;
}

/**
 * Get or initialise the CheckUsage record for a shop in the current month.
 * @param {number} shopId
 * @returns {Promise<import("@prisma/client").CheckUsage>}
 */
export async function getUsage(shopId) {
  const month = currentMonth();

  const usage = await prisma.checkUsage.upsert({
    where: { shopId_month: { shopId, month } },
    update: {},
    create: {
      shopId,
      month,
      count: 0,
      overageBilled: false,
    },
  });

  return usage;
}

/**
 * Increment the check count for a shop in the current month by 1.
 * @param {number} shopId
 * @returns {Promise<import("@prisma/client").CheckUsage>}
 */
export async function incrementUsage(shopId) {
  const month = currentMonth();

  const usage = await prisma.checkUsage.upsert({
    where: { shopId_month: { shopId, month } },
    update: { count: { increment: 1 } },
    create: {
      shopId,
      month,
      count: 1,
      overageBilled: false,
    },
  });

  return usage;
}

/**
 * Check whether a shop has exceeded its plan's monthly limit.
 * @param {number} shopId
 * @param {string} plan
 * @returns {Promise<boolean>}
 */
export async function isOverLimit(shopId, plan) {
  const usage = await getUsage(shopId);
  const { included } = getPlanLimit(plan);
  return usage.count >= included;
}

/**
 * Get full usage info for a shop: count, limit, percentage, overage.
 * @param {number} shopId
 * @param {string} plan
 * @returns {Promise<{ count: number, included: number, overageRate: number, overageCount: number, overageCost: number, percentage: number, overageBilled: boolean }>}
 */
export async function getUsageSummary(shopId, plan) {
  const usage = await getUsage(shopId);
  const { included, overageRate } = getPlanLimit(plan);
  const overageCount = Math.max(0, usage.count - included);
  const overageCost = overageCount * overageRate;
  const percentage = Math.min(100, Math.round((usage.count / included) * 100));

  return {
    count: usage.count,
    included,
    overageRate,
    overageCount,
    overageCost,
    percentage,
    overageBilled: usage.overageBilled,
    month: usage.month,
  };
}

PINDELIVER_EOF_APP_SERVICES_USAGE_SERVER_JS

mkdir -p "app/services/delivery"
cat > 'app/services/delivery/BlueDartService.js' << 'PINDELIVER_EOF_APP_SERVICES_DELIVERY_BLUEDARTSERVICE_JS'
import { DefaultService } from "./DefaultService.js";

const BLUEDART_API_BASE = "https://netconnect.bluedart.com/ver1.10";

/**
 * BlueDartService - Checks serviceability via BlueDart API.
 * Falls back to DefaultService if API is unavailable.
 */
export class BlueDartService {
  constructor(settings) {
    this.settings = settings;
    this.defaultService = new DefaultService({
      ...settings,
      defaultDays: settings.fallbackDays || 7,
    });
  }

  /**
   * Check delivery serviceability for a pincode using BlueDart API.
   * BlueDart uses a SOAP-based API; we use their REST endpoint where available.
   * @param {string} pincode
   * @param {string|number} [productId]
   * @returns {{ available: boolean, edd: Date|null, message: string }}
   */
  async checkDelivery(pincode, productId) {
    try {
      const { apiKey, apiSecret, pickupPincode, deliveryMessage, fallbackMessage } =
        this.settings;

      if (!apiKey) {
        throw new Error("BlueDart API key not configured");
      }

      // BlueDart Serviceability API
      const url = `${BLUEDART_API_BASE}/ServiceAvailability/ServiceAvailabilityService.svc/GetServicesforPincode`;

      const payload = {
        puserinfo: {
          sLoginID: apiKey,
          sLicenceKey: apiSecret || "",
          sVersionNo: "1.3",
        },
        senderPincode: pickupPincode || "",
        sPinCode: pincode,
        sProductCode: "A",
        sSubProductCode: "P",
        iWeight: 500,
        dvTotalCount: 1,
      };

      const response = await fetch(url, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          Accept: "application/json",
        },
        body: JSON.stringify(payload),
      });

      if (!response.ok) {
        throw new Error(`BlueDart API error: ${response.status}`);
      }

      const data = await response.json();

      // Parse BlueDart response
      const result = data.GetServicesforPincodeResult;
      if (!result || result.isError) {
        return {
          available: false,
          edd: null,
          message: fallbackMessage || "Not serviceable in your area",
        };
      }

      // BlueDart returns expected delivery date in the response
      const deliveryDate = result.ExpectedDateDelivery
        ? new Date(result.ExpectedDateDelivery)
        : this._addDays(new Date(), this.settings.defaultDays || 5);

      const message = this._formatMessage(
        deliveryMessage || "Delivered by {date}",
        deliveryDate
      );

      return { available: true, edd: deliveryDate, message };
    } catch (error) {
      console.error("BlueDartService error, falling back:", error.message);
      return this.defaultService.checkDelivery(pincode);
    }
  }

  _addDays(date, days) {
    const result = new Date(date);
    result.setDate(result.getDate() + days);
    return result;
  }

  _formatDate(date) {
    return date.toLocaleDateString("en-IN", {
      weekday: "short",
      day: "numeric",
      month: "short",
    });
  }

  _formatMessage(template, edd) {
    return template.replace("{date}", this._formatDate(edd));
  }
}

PINDELIVER_EOF_APP_SERVICES_DELIVERY_BLUEDARTSERVICE_JS

mkdir -p "app/services/delivery"
cat > 'app/services/delivery/DefaultService.js' << 'PINDELIVER_EOF_APP_SERVICES_DELIVERY_DEFAULTSERVICE_JS'
/**
 * DefaultService - Computes estimated delivery date using configuration only.
 * No external API calls. Adds N days to today, optionally skipping Sundays
 * and any configured holiday dates.
 */
export class DefaultService {
  constructor(settings) {
    this.settings = settings;
  }

  /**
   * Check delivery availability for a pincode.
   * Default service always returns available = true.
   * @param {string} pincode
   * @returns {{ available: boolean, edd: Date, message: string }}
   */
  async checkDelivery(pincode) {
    const {
      defaultDays = 5,
      excludeSundays = false,
      excludeHolidays = false,
      holidayList = [],
      deliveryMessage = "Delivered by {date}",
    } = this.settings;

    const holidays = this._parseHolidays(holidayList);
    const edd = this._computeEdd(defaultDays, excludeSundays, excludeHolidays, holidays);
    const message = this._formatMessage(deliveryMessage, edd);

    return {
      available: true,
      edd,
      message,
    };
  }

  /**
   * Parse the holiday list which may be a JSON array or comma-separated dates.
   * @param {any} holidayList
   * @returns {Set<string>} Set of date strings in YYYY-MM-DD format
   */
  _parseHolidays(holidayList) {
    const dates = new Set();
    if (!holidayList) return dates;

    let list = holidayList;
    if (typeof list === "string") {
      try {
        list = JSON.parse(list);
      } catch {
        list = list.split(",").map((d) => d.trim());
      }
    }

    if (Array.isArray(list)) {
      for (const item of list) {
        if (item && typeof item === "string") {
          dates.add(item.trim());
        }
      }
    }

    return dates;
  }

  /**
   * Compute the estimated delivery date by adding business days.
   * @param {number} days
   * @param {boolean} excludeSundays
   * @param {boolean} excludeHolidays
   * @param {Set<string>} holidays
   * @returns {Date}
   */
  _computeEdd(days, excludeSundays, excludeHolidays, holidays) {
    let current = new Date();
    current.setHours(0, 0, 0, 0);
    let added = 0;

    while (added < days) {
      current.setDate(current.getDate() + 1);
      const dayOfWeek = current.getDay(); // 0 = Sunday
      const dateStr = this._formatDateKey(current);

      if (excludeSundays && dayOfWeek === 0) {
        continue;
      }

      if (excludeHolidays && holidays.has(dateStr)) {
        continue;
      }

      added++;
    }

    return current;
  }

  /**
   * Format a date as YYYY-MM-DD for holiday comparison.
   */
  _formatDateKey(date) {
    const y = date.getFullYear();
    const m = String(date.getMonth() + 1).padStart(2, "0");
    const d = String(date.getDate()).padStart(2, "0");
    return `${y}-${m}-${d}`;
  }

  /**
   * Format a human-readable date like "Mon, 12 Jun".
   */
  _formatDate(date) {
    return date.toLocaleDateString("en-IN", {
      weekday: "short",
      day: "numeric",
      month: "short",
    });
  }

  /**
   * Replace {date} placeholder in message template.
   */
  _formatMessage(template, edd) {
    return template.replace("{date}", this._formatDate(edd));
  }
}

PINDELIVER_EOF_APP_SERVICES_DELIVERY_DEFAULTSERVICE_JS

mkdir -p "app/services/delivery"
cat > 'app/services/delivery/DelhiveryService.js' << 'PINDELIVER_EOF_APP_SERVICES_DELIVERY_DELHIVERYSERVICE_JS'
import { DefaultService } from "./DefaultService.js";

const DELHIVERY_API_BASE = "https://track.delhivery.com";

/**
 * DelhiveryService - Checks serviceability via Delhivery API.
 * Falls back to DefaultService if API is unavailable.
 */
export class DelhiveryService {
  constructor(settings) {
    this.settings = settings;
    this.defaultService = new DefaultService({
      ...settings,
      defaultDays: settings.fallbackDays || 7,
    });
  }

  /**
   * Check delivery serviceability for a pincode using Delhivery API.
   * @param {string} pincode
   * @param {string|number} [productId]
   * @returns {{ available: boolean, edd: Date|null, message: string }}
   */
  async checkDelivery(pincode, productId) {
    try {
      const { apiKey, pickupPincode, deliveryMessage, fallbackMessage } = this.settings;

      if (!apiKey) {
        throw new Error("Delhivery API key not configured");
      }

      // Delhivery serviceability check endpoint
      const url = new URL(`${DELHIVERY_API_BASE}/api/kinko/v0.2/invoice/charges/.json`);
      url.searchParams.set("md", "S"); // Surface mode
      url.searchParams.set("ss", "Delivered");
      url.searchParams.set("d_pin", pincode);
      url.searchParams.set("o_pin", pickupPincode || "110001");
      url.searchParams.set("cgm", "500"); // Weight in grams
      url.searchParams.set("pt", "Pre-paid");
      url.searchParams.set("cod", "0");

      const response = await fetch(url.toString(), {
        headers: {
          Authorization: `Token ${apiKey}`,
          Accept: "application/json",
        },
      });

      if (!response.ok) {
        throw new Error(`Delhivery API error: ${response.status}`);
      }

      const data = await response.json();

      // Check if the pincode is serviceable
      if (!data || data.error) {
        return {
          available: false,
          edd: null,
          message: fallbackMessage || "Not serviceable in your area",
        };
      }

      // Estimate delivery based on transit days returned or fallback to defaultDays
      const transitDays = data.transit_time || this.settings.defaultDays || 5;
      const edd = this._addDays(new Date(), transitDays);
      const message = this._formatMessage(
        deliveryMessage || "Delivered by {date}",
        edd
      );

      return { available: true, edd, message };
    } catch (error) {
      console.error("DelhiveryService error, falling back:", error.message);
      return this.defaultService.checkDelivery(pincode);
    }
  }

  /**
   * Check if a pincode is Delhivery serviceable using their pincodes API.
   * @param {string} pincode
   * @returns {boolean}
   */
  async isPincodeServiceable(pincode) {
    try {
      const { apiKey } = this.settings;
      const url = `${DELHIVERY_API_BASE}/c/api/pin-codes/json/?filter_codes=${pincode}`;
      const response = await fetch(url, {
        headers: { Authorization: `Token ${apiKey}` },
      });

      if (!response.ok) return false;

      const data = await response.json();
      return data.delivery_codes && data.delivery_codes.length > 0;
    } catch {
      return true; // Optimistic fallback
    }
  }

  _addDays(date, days) {
    const result = new Date(date);
    result.setDate(result.getDate() + days);
    return result;
  }

  _formatDate(date) {
    return date.toLocaleDateString("en-IN", {
      weekday: "short",
      day: "numeric",
      month: "short",
    });
  }

  _formatMessage(template, edd) {
    return template.replace("{date}", this._formatDate(edd));
  }
}

PINDELIVER_EOF_APP_SERVICES_DELIVERY_DELHIVERYSERVICE_JS

mkdir -p "app/services/delivery"
cat > 'app/services/delivery/ShiprocketService.js' << 'PINDELIVER_EOF_APP_SERVICES_DELIVERY_SHIPROCKETSERVICE_JS'
import { DefaultService } from "./DefaultService.js";

const SHIPROCKET_API_BASE = "https://apiv2.shiprocket.in/v1/external";

/**
 * ShiprocketService - Checks serviceability via Shiprocket API.
 * Falls back to DefaultService if API is unavailable.
 */
export class ShiprocketService {
  constructor(settings) {
    this.settings = settings;
    this.defaultService = new DefaultService({
      ...settings,
      defaultDays: settings.fallbackDays || 7,
    });
    this._token = null;
    this._tokenExpiry = null;
  }

  /**
   * Authenticate with Shiprocket and return a bearer token.
   * Token is cached for 24 hours.
   */
  async _getToken() {
    const now = Date.now();
    if (this._token && this._tokenExpiry && now < this._tokenExpiry) {
      return this._token;
    }

    const { apiKey: email, apiSecret: password } = this.settings;
    if (!email || !password) {
      throw new Error("Shiprocket API credentials not configured");
    }

    const response = await fetch(`${SHIPROCKET_API_BASE}/auth/login`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ email, password }),
    });

    if (!response.ok) {
      throw new Error(`Shiprocket auth failed: ${response.status}`);
    }

    const data = await response.json();
    this._token = data.token;
    // Cache for 23 hours
    this._tokenExpiry = now + 23 * 60 * 60 * 1000;
    return this._token;
  }

  /**
   * Check delivery serviceability for a pincode.
   * @param {string} pincode
   * @param {string|number} [productId]
   * @returns {{ available: boolean, edd: Date|null, message: string }}
   */
  async checkDelivery(pincode, productId) {
    try {
      const token = await this._getToken();
      const { pickupPincode, deliveryMessage, fallbackMessage } = this.settings;

      if (!pickupPincode) {
        throw new Error("Pickup pincode not configured");
      }

      const url = new URL(`${SHIPROCKET_API_BASE}/courier/serviceability/`);
      url.searchParams.set("pickup_postcode", pickupPincode);
      url.searchParams.set("delivery_postcode", pincode);
      url.searchParams.set("weight", "0.5");
      url.searchParams.set("cod", "0");

      const response = await fetch(url.toString(), {
        headers: { Authorization: `Bearer ${token}` },
      });

      if (!response.ok) {
        throw new Error(`Shiprocket serviceability check failed: ${response.status}`);
      }

      const data = await response.json();

      if (
        !data.data ||
        !data.data.available_courier_companies ||
        data.data.available_courier_companies.length === 0
      ) {
        return {
          available: false,
          edd: null,
          message: fallbackMessage || "Not serviceable in your area",
        };
      }

      // Pick the fastest available courier
      const couriers = data.data.available_courier_companies;
      couriers.sort((a, b) => (a.estimated_delivery_days || 99) - (b.estimated_delivery_days || 99));
      const best = couriers[0];
      const days = best.estimated_delivery_days || this.settings.defaultDays || 5;

      const edd = this._addDays(new Date(), days);
      const message = this._formatMessage(
        deliveryMessage || "Delivered by {date}",
        edd
      );

      return { available: true, edd, message };
    } catch (error) {
      console.error("ShiprocketService error, falling back:", error.message);
      return this.defaultService.checkDelivery(pincode);
    }
  }

  _addDays(date, days) {
    const result = new Date(date);
    result.setDate(result.getDate() + days);
    return result;
  }

  _formatDate(date) {
    return date.toLocaleDateString("en-IN", {
      weekday: "short",
      day: "numeric",
      month: "short",
    });
  }

  _formatMessage(template, edd) {
    return template.replace("{date}", this._formatDate(edd));
  }
}

PINDELIVER_EOF_APP_SERVICES_DELIVERY_SHIPROCKETSERVICE_JS

mkdir -p "app/services/delivery"
cat > 'app/services/delivery/index.js' << 'PINDELIVER_EOF_APP_SERVICES_DELIVERY_INDEX_JS'
import { DefaultService } from "./DefaultService.js";
import { ShiprocketService } from "./ShiprocketService.js";
import { DelhiveryService } from "./DelhiveryService.js";
import { BlueDartService } from "./BlueDartService.js";

/**
 * Factory function that returns the appropriate delivery service instance
 * based on the partner string in delivery settings.
 *
 * @param {Object} settings - DeliverySettings record from DB (credentials already decrypted)
 * @returns {DefaultService|ShiprocketService|DelhiveryService|BlueDartService}
 */
export function getDeliveryService(settings) {
  const partner = (settings?.partner || "default").toLowerCase();

  switch (partner) {
    case "shiprocket":
      return new ShiprocketService(settings);
    case "delhivery":
      return new DelhiveryService(settings);
    case "bluedart":
      return new BlueDartService(settings);
    case "default":
    default:
      return new DefaultService(settings);
  }
}

/**
 * Check delivery for a pincode using the correct service for the given settings.
 *
 * @param {Object} settings - DeliverySettings (decrypted)
 * @param {string} pincode
 * @param {string|number} [productId]
 * @returns {Promise<{ available: boolean, edd: Date|null, message: string }>}
 */
export async function checkDelivery(settings, pincode, productId) {
  const service = getDeliveryService(settings);
  return service.checkDelivery(pincode, productId);
}

PINDELIVER_EOF_APP_SERVICES_DELIVERY_INDEX_JS

mkdir -p "app/routes"
cat > 'app/routes/api.check-delivery.jsx' << 'PINDELIVER_EOF_APP_ROUTES_API_CHECK-DELIVERY_JSX'
import { json } from "@remix-run/node";
import { prisma } from "../db.server";
import { checkDelivery } from "../services/delivery/index.js";
import { decryptFields } from "../services/encryption";
import { incrementUsage, isOverLimit } from "../services/usage.server";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Content-Type": "application/json",
};

export const loader = async () => {
  return json({ error: "Use POST" }, { status: 405, headers: corsHeaders });
};

export const action = async ({ request }) => {
  if (request.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: corsHeaders });
  }

  let body;
  try {
    body = await request.json();
  } catch {
    return json({ error: "Invalid JSON body" }, { status: 400, headers: corsHeaders });
  }

  const { pincode, productId, shop: shopDomain } = body;

  if (!shopDomain) {
    return json({ error: "Missing shop parameter" }, { status: 400, headers: corsHeaders });
  }

  if (!pincode || !/^\d{6}$/.test(pincode)) {
    return json({ error: "Invalid pincode. Must be 6 digits." }, { status: 400, headers: corsHeaders });
  }

  const shop = await prisma.shop.findUnique({
    where: { shopDomain },
    include: { deliverySettings: true },
  });

  if (!shop) {
    return json({ error: "Shop not found" }, { status: 404, headers: corsHeaders });
  }

  const deliverySettings = shop.deliverySettings;
  if (!deliverySettings) {
    return json(
      {
        available: false,
        message: "Delivery check not configured for this store.",
      },
      { headers: corsHeaders }
    );
  }

  // Decrypt API credentials before passing to service
  const decryptedSettings = decryptFields(deliverySettings, ["apiKey", "apiSecret"]);

  // Only increment usage for third-party partner checks (Default is free)
  const isThirdParty = decryptedSettings.partner !== "default";

  if (isThirdParty) {
    const over = await isOverLimit(shop.id, shop.plan);
    if (over) {
      return json(
        {
          available: false,
          message: "Monthly check limit reached. Please upgrade your plan.",
          limitReached: true,
        },
        { headers: corsHeaders }
      );
    }
  }

  let result;
  try {
    result = await checkDelivery(decryptedSettings, pincode, productId);
  } catch (err) {
    console.error("Delivery check error:", err);
    result = {
      available: false,
      message: decryptedSettings.fallbackMessage || "Unable to check delivery at this time.",
    };
  }

  if (isThirdParty) {
    await incrementUsage(shop.id);
  }

  return json(
    {
      available: result.available,
      edd: result.edd ? new Date(result.edd).toISOString() : null,
      message: result.message,
    },
    { headers: corsHeaders }
  );
};

PINDELIVER_EOF_APP_ROUTES_API_CHECK-DELIVERY_JSX

mkdir -p "app/routes"
cat > 'app/routes/api.widget-config.jsx' << 'PINDELIVER_EOF_APP_ROUTES_API_WIDGET-CONFIG_JSX'
import { json } from "@remix-run/node";
import { prisma } from "../db.server";

// App proxy endpoint — no Shopify auth, CORS open
export const loader = async ({ request }) => {
  const url = new URL(request.url);
  const shopDomain = url.searchParams.get("shop");

  const headers = {
    "Access-Control-Allow-Origin": "*",
    "Content-Type": "application/json",
  };

  if (!shopDomain) {
    return json({ error: "Missing shop parameter" }, { status: 400, headers });
  }

  const shop = await prisma.shop.findUnique({
    where: { shopDomain },
    include: {
      deliverySettings: true,
      designSettings: true,
    },
  });

  if (!shop) {
    return json({ error: "Shop not found" }, { status: 404, headers });
  }

  const ds = shop.deliverySettings;
  const design = shop.designSettings;

  return json(
    {
      plan: shop.plan,
      partner: ds?.partner || "default",
      deliverySettings: ds
        ? {
            partner: ds.partner,
            defaultDays: ds.defaultDays,
            excludeSundays: ds.excludeSundays,
            excludeHolidays: ds.excludeHolidays,
            holidayList: ds.holidayList,
            deliveryMessage: ds.deliveryMessage,
            fallbackMessage: ds.fallbackMessage,
          }
        : null,
      designSettings: design
        ? {
            textColor: design.textColor,
            buttonColor: design.buttonColor,
            bgColor: design.bgColor,
            borderColor: design.borderColor,
            borderRadius: design.borderRadius,
            fontSize: design.fontSize,
            customCss: design.customCss,
            showBadge: design.showBadge,
          }
        : null,
    },
    { headers }
  );
};

PINDELIVER_EOF_APP_ROUTES_API_WIDGET-CONFIG_JSX

mkdir -p "app/routes"
cat > 'app/routes/app._index.jsx' << 'PINDELIVER_EOF_APP_ROUTES_APP__INDEX_JSX'
import { useLoaderData } from "@remix-run/react";
import {
  Page,
  Layout,
  Card,
  Text,
  ProgressBar,
  Badge,
  BlockStack,
  InlineStack,
  Button,
  Divider,
  Box,
  Banner,
} from "@shopify/polaris";
import { authenticate } from "../shopify.server";
import { prisma } from "../db.server";
import { getUsageSummary } from "../services/usage.server";
import { getPlanDetails } from "../services/billing.server";

export const loader = async ({ request }) => {
  const { session } = await authenticate.admin(request);
  const shop = await prisma.shop.findUnique({ where: { shopDomain: session.shop } });
  if (!shop) return { usage: null, plan: "free", planDetails: getPlanDetails("free") };

  const usage = await getUsageSummary(shop.id, shop.plan);
  const planDetails = getPlanDetails(shop.plan);

  return { usage, plan: shop.plan, planDetails };
};

export default function Index() {
  const { usage, plan, planDetails } = useLoaderData();

  const planBadgeTone = plan === "advance" ? "success" : plan === "growth" ? "info" : "new";

  return (
    <Page title="Dashboard">
      <Layout>
        <Layout.Section>
          <Banner title="Welcome to PinDeliver" tone="info">
            <p>
              Show estimated delivery dates on your product pages based on customer pincodes.
              Add the PinDeliver block to your theme to get started.
            </p>
          </Banner>
        </Layout.Section>

        <Layout.Section>
          <Card>
            <BlockStack gap="400">
              <InlineStack align="space-between">
                <Text variant="headingMd" as="h2">Current Plan</Text>
                <Badge tone={planBadgeTone}>{planDetails.name}</Badge>
              </InlineStack>
              <Divider />
              {usage ? (
                <BlockStack gap="300">
                  <InlineStack align="space-between">
                    <Text variant="bodyMd">Monthly Pincode Checks</Text>
                    <Text variant="bodyMd" fontWeight="semibold">
                      {usage.count.toLocaleString()} / {usage.included.toLocaleString()}
                    </Text>
                  </InlineStack>
                  <ProgressBar progress={usage.percentage} tone={usage.percentage >= 90 ? "critical" : "highlight"} />
                  {usage.percentage >= 80 && (
                    <Banner tone={usage.percentage >= 100 ? "critical" : "warning"}>
                      {usage.percentage >= 100
                        ? `You've exceeded your monthly limit. Overage charges will apply.`
                        : `You've used ${usage.percentage}% of your monthly checks.`}
                    </Banner>
                  )}
                  {usage.overageCount > 0 && (
                    <InlineStack align="space-between">
                      <Text variant="bodyMd" tone="critical">Projected Overage</Text>
                      <Text variant="bodyMd" tone="critical" fontWeight="semibold">
                        ${usage.overageCost.toFixed(2)} ({usage.overageCount} extra checks)
                      </Text>
                    </InlineStack>
                  )}
                  <Text variant="bodySm" tone="subdued">Resets on the 1st of each month — current period: {usage.month}</Text>
                </BlockStack>
              ) : (
                <Text tone="subdued">No usage data yet. Usage resets monthly.</Text>
              )}
              {plan === "free" && (
                <Box paddingBlockStart="300">
                  <Button url="/app/billing" variant="primary">Upgrade Plan</Button>
                </Box>
              )}
            </BlockStack>
          </Card>
        </Layout.Section>

        <Layout.Section>
          <Card>
            <BlockStack gap="400">
              <Text variant="headingMd" as="h2">Quick Setup</Text>
              <Divider />
              <BlockStack gap="200">
                <Text variant="bodyMd" fontWeight="semibold">1. Configure a delivery partner</Text>
                <Text variant="bodySm" tone="subdued">
                  Choose between Default (no API needed) or Shiprocket, Delhivery, BlueDart.
                </Text>
                <Button url="/app/settings/delivery">Go to Delivery Settings</Button>
              </BlockStack>
              <Divider />
              <BlockStack gap="200">
                <Text variant="bodyMd" fontWeight="semibold">2. Customise the widget design</Text>
                <Text variant="bodySm" tone="subdued">
                  Adjust colors, fonts, and layout to match your store branding.
                </Text>
                <Button url="/app/settings/design">Go to Design Settings</Button>
              </BlockStack>
              <Divider />
              <BlockStack gap="200">
                <Text variant="bodyMd" fontWeight="semibold">3. Add the PinDeliver block to your theme</Text>
                <Text variant="bodySm" tone="subdued">
                  Go to your Shopify theme editor → Product page → Add block → PinDeliver Widget.
                </Text>
              </BlockStack>
            </BlockStack>
          </Card>
        </Layout.Section>
      </Layout>
    </Page>
  );
}

PINDELIVER_EOF_APP_ROUTES_APP__INDEX_JSX

mkdir -p "app/routes"
cat > 'app/routes/app.billing.jsx' << 'PINDELIVER_EOF_APP_ROUTES_APP_BILLING_JSX'
import { useLoaderData, useActionData, Form, useNavigation } from "@remix-run/react";
import { json, redirect } from "@remix-run/node";
import {
  Page,
  Layout,
  Card,
  BlockStack,
  InlineStack,
  Text,
  Badge,
  Button,
  Divider,
  List,
  Banner,
} from "@shopify/polaris";
import { authenticate } from "../shopify.server";
import { prisma } from "../db.server";
import { PLAN_DETAILS, createSubscription } from "../services/billing.server";
import { PLANS } from "../shopify.server";

export const loader = async ({ request }) => {
  const { session } = await authenticate.admin(request);
  const shop = await prisma.shop.findUnique({ where: { shopDomain: session.shop } });
  return json({ currentPlan: shop?.plan || "free" });
};

export const action = async ({ request }) => {
  const { session, admin } = await authenticate.admin(request);
  const formData = await request.formData();
  const plan = formData.get("plan");

  if (!plan || plan === PLANS.FREE) {
    return json({ error: "Invalid plan selection" }, { status: 400 });
  }

  const shop = await prisma.shop.findUnique({ where: { shopDomain: session.shop } });
  if (!shop) return json({ error: "Shop not found" }, { status: 404 });

  try {
    const confirmationUrl = await createSubscription(admin, shop, plan);
    return redirect(confirmationUrl);
  } catch (err) {
    return json({ error: err.message }, { status: 500 });
  }
};

function PlanCard({ plan, details, isCurrent, saving }) {
  const toneMap = { free: "new", growth: "info", advance: "success" };

  return (
    <Card>
      <BlockStack gap="400">
        <InlineStack align="space-between">
          <Text variant="headingLg" as="h2">{details.name}</Text>
          {isCurrent && <Badge tone={toneMap[plan]}>Current Plan</Badge>}
        </InlineStack>
        <Text variant="heading2xl" as="p">
          {details.amount === 0 ? "Free" : `$${details.amount}/mo`}
        </Text>
        <Text variant="bodySm" tone="subdued">
          {details.included.toLocaleString()} checks/month included · $1 per 100 extra
        </Text>
        <Divider />
        <List type="bullet">
          {details.features.map((f) => (
            <List.Item key={f}>{f}</List.Item>
          ))}
        </List>
        {!isCurrent && plan !== PLANS.FREE && (
          <Form method="post">
            <input type="hidden" name="plan" value={plan} />
            <Button submit variant="primary" fullWidth loading={saving}>
              Upgrade to {details.name}
            </Button>
          </Form>
        )}
        {isCurrent && (
          <Button disabled fullWidth>Current Plan</Button>
        )}
      </BlockStack>
    </Card>
  );
}

export default function Billing() {
  const { currentPlan } = useLoaderData();
  const actionData = useActionData();
  const navigation = useNavigation();
  const saving = navigation.state === "submitting";

  return (
    <Page title="Pricing Plans" backAction={{ url: "/app" }}>
      <Layout>
        {actionData?.error && (
          <Layout.Section>
            <Banner tone="critical">{actionData.error}</Banner>
          </Layout.Section>
        )}
        <Layout.Section>
          <Text variant="bodyMd" tone="subdued">
            All plans include the PDP pincode widget and access to all delivery partner integrations.
            Upgrade for more monthly checks and design customisation.
          </Text>
        </Layout.Section>
        <Layout.Section>
          <InlineStack gap="400" wrap>
            {Object.entries(PLAN_DETAILS).map(([plan, details]) => (
              <div key={plan} style={{ flex: "1", minWidth: "240px" }}>
                <PlanCard
                  plan={plan}
                  details={details}
                  isCurrent={currentPlan === plan}
                  saving={saving}
                />
              </div>
            ))}
          </InlineStack>
        </Layout.Section>
      </Layout>
    </Page>
  );
}

PINDELIVER_EOF_APP_ROUTES_APP_BILLING_JSX

mkdir -p "app/routes"
cat > 'app/routes/app.jsx' << 'PINDELIVER_EOF_APP_ROUTES_APP_JSX'
import { Outlet, useLoaderData, useRouteError } from "@remix-run/react";
import { boundary } from "@shopify/shopify-app-remix/server";
import { AppProvider } from "@shopify/shopify-app-remix/react";
import { NavMenu } from "@shopify/app-bridge-react";
import polarisStyles from "@shopify/polaris/build/esm/styles.css?url";
import { authenticate } from "../shopify.server";

export const links = () => [{ rel: "stylesheet", href: polarisStyles }];

export const loader = async ({ request }) => {
  await authenticate.admin(request);
  return { apiKey: process.env.SHOPIFY_API_KEY || "" };
};

export default function App() {
  const { apiKey } = useLoaderData();

  return (
    <AppProvider isEmbeddedApp apiKey={apiKey}>
      <NavMenu>
        <a href="/app" rel="home">Dashboard</a>
        <a href="/app/settings/delivery">Delivery Settings</a>
        <a href="/app/settings/design">Design Settings</a>
        <a href="/app/billing">Pricing</a>
      </NavMenu>
      <Outlet />
    </AppProvider>
  );
}

export function ErrorBoundary() {
  const error = useRouteError();
  return boundary.error(error);
}

export const headers = (headersArgs) => {
  return boundary.headers(headersArgs);
};

PINDELIVER_EOF_APP_ROUTES_APP_JSX

mkdir -p "app/routes"
cat > 'app/routes/app.onboarding.jsx' << 'PINDELIVER_EOF_APP_ROUTES_APP_ONBOARDING_JSX'
import { useState } from "react";
import { json, redirect } from "@remix-run/node";
import { useLoaderData, useActionData, Form, useNavigation } from "@remix-run/react";
import {
  Page,
  Layout,
  Card,
  Text,
  BlockStack,
  InlineStack,
  Button,
  Select,
  TextField,
  Banner,
  Badge,
  Divider,
  Box,
  ProgressBar,
} from "@shopify/polaris";
import { authenticate } from "../shopify.server";
import { prisma } from "../db.server";
import { encrypt } from "../services/encryption";

export const loader = async ({ request }) => {
  const { session } = await authenticate.admin(request);
  const shop = await prisma.shop.findUnique({ where: { shopDomain: session.shop } });
  return json({ shop });
};

export const action = async ({ request }) => {
  const { session } = await authenticate.admin(request);
  const formData = await request.formData();
  const step = formData.get("step");
  const partner = formData.get("partner");
  const apiKey = formData.get("apiKey");
  const apiSecret = formData.get("apiSecret");
  const pickupPincode = formData.get("pickupPincode");
  const defaultDays = parseInt(formData.get("defaultDays") || "5", 10);

  const shop = await prisma.shop.findUnique({ where: { shopDomain: session.shop } });
  if (!shop) return json({ error: "Shop not found" }, { status: 404 });

  if (step === "save-delivery") {
    await prisma.deliverySettings.upsert({
      where: { shopId: shop.id },
      update: {
        partner: partner || "default",
        apiKey: apiKey ? encrypt(apiKey) : null,
        apiSecret: apiSecret ? encrypt(apiSecret) : null,
        pickupPincode: pickupPincode || null,
        defaultDays,
      },
      create: {
        shopId: shop.id,
        partner: partner || "default",
        apiKey: apiKey ? encrypt(apiKey) : null,
        apiSecret: apiSecret ? encrypt(apiSecret) : null,
        pickupPincode: pickupPincode || null,
        defaultDays,
      },
    });

    // Ensure design settings exist
    await prisma.designSettings.upsert({
      where: { shopId: shop.id },
      update: {},
      create: { shopId: shop.id },
    });

    return json({ success: true, nextStep: 3 });
  }

  return json({ error: "Unknown step" });
};

const PARTNER_OPTIONS = [
  { label: "Default (No API needed)", value: "default" },
  { label: "Shiprocket", value: "shiprocket" },
  { label: "Delhivery", value: "delhivery" },
  { label: "BlueDart", value: "bluedart" },
];

export default function Onboarding() {
  const { shop } = useLoaderData();
  const actionData = useActionData();
  const navigation = useNavigation();
  const isSubmitting = navigation.state === "submitting";

  const [currentStep, setCurrentStep] = useState(actionData?.nextStep || 1);
  const [partner, setPartner] = useState("default");

  const progress = Math.round((currentStep / 3) * 100);

  return (
    <Page title="Welcome to PinDeliver" narrowWidth>
      <Layout>
        <Layout.Section>
          <Card>
            <BlockStack gap="400">
              <InlineStack align="space-between" blockAlign="center">
                <Text variant="headingMd" as="h2">
                  Setup — Step {currentStep} of 3
                </Text>
                <Badge>{Math.round(progress)}% complete</Badge>
              </InlineStack>
              <ProgressBar progress={progress} />
            </BlockStack>
          </Card>
        </Layout.Section>

        {currentStep === 1 && (
          <Layout.Section>
            <Card>
              <BlockStack gap="400">
                <Text variant="headingMd" as="h2">
                  Step 1: Choose Delivery Partner
                </Text>
                <Text variant="bodyMd" as="p" tone="subdued">
                  Select how PinDeliver should calculate estimated delivery dates. You can
                  use the built-in calculator or connect a third-party logistics partner.
                </Text>
                <Divider />
                <BlockStack gap="300">
                  {PARTNER_OPTIONS.map((opt) => (
                    <Box
                      key={opt.value}
                      padding="300"
                      borderWidth="025"
                      borderRadius="200"
                      borderColor={partner === opt.value ? "border-focus" : "border"}
                      background={partner === opt.value ? "bg-surface-selected" : "bg-surface"}
                    >
                      <InlineStack align="space-between" blockAlign="center">
                        <BlockStack gap="100">
                          <Text variant="bodyMd" fontWeight="semibold">
                            {opt.label}
                          </Text>
                          {opt.value === "default" && (
                            <Text variant="bodySm" tone="subdued">
                              Calculate EDD using configured transit days. No API key needed.
                            </Text>
                          )}
                          {opt.value === "shiprocket" && (
                            <Text variant="bodySm" tone="subdued">
                              Real-time serviceability via Shiprocket API.
                            </Text>
                          )}
                          {opt.value === "delhivery" && (
                            <Text variant="bodySm" tone="subdued">
                              Real-time serviceability via Delhivery API.
                            </Text>
                          )}
                          {opt.value === "bluedart" && (
                            <Text variant="bodySm" tone="subdued">
                              Real-time serviceability via BlueDart API.
                            </Text>
                          )}
                        </BlockStack>
                        <Button
                          variant={partner === opt.value ? "primary" : "secondary"}
                          onClick={() => setPartner(opt.value)}
                          size="slim"
                        >
                          {partner === opt.value ? "Selected" : "Select"}
                        </Button>
                      </InlineStack>
                    </Box>
                  ))}
                </BlockStack>
                <InlineStack align="end">
                  <Button
                    variant="primary"
                    onClick={() => setCurrentStep(2)}
                  >
                    Continue
                  </Button>
                </InlineStack>
              </BlockStack>
            </Card>
          </Layout.Section>
        )}

        {currentStep === 2 && (
          <Layout.Section>
            <Card>
              <Form method="post">
                <input type="hidden" name="step" value="save-delivery" />
                <input type="hidden" name="partner" value={partner} />
                <BlockStack gap="400">
                  <InlineStack align="space-between">
                    <Text variant="headingMd" as="h2">
                      Step 2: Configure Delivery Settings
                    </Text>
                    <Button variant="plain" onClick={() => setCurrentStep(1)}>
                      Back
                    </Button>
                  </InlineStack>
                  <Text variant="bodyMd" as="p" tone="subdued">
                    Partner: <strong>{PARTNER_OPTIONS.find(o => o.value === partner)?.label}</strong>
                  </Text>
                  <Divider />

                  {partner === "default" ? (
                    <BlockStack gap="300">
                      <TextField
                        label="Default Transit Days"
                        name="defaultDays"
                        type="number"
                        min="1"
                        max="30"
                        defaultValue="5"
                        helpText="Number of days to add to today for the estimated delivery date."
                      />
                    </BlockStack>
                  ) : (
                    <BlockStack gap="300">
                      {partner === "shiprocket" && (
                        <>
                          <TextField
                            label="Shiprocket Email (API Key)"
                            name="apiKey"
                            type="email"
                            placeholder="your@email.com"
                            helpText="Your Shiprocket account email used as API username."
                          />
                          <TextField
                            label="Shiprocket Password (API Secret)"
                            name="apiSecret"
                            type="password"
                            placeholder="••••••••"
                            helpText="Your Shiprocket account password."
                          />
                        </>
                      )}
                      {partner === "delhivery" && (
                        <TextField
                          label="Delhivery API Token"
                          name="apiKey"
                          type="password"
                          placeholder="••••••••"
                          helpText="Your Delhivery API token from the Delhivery dashboard."
                        />
                      )}
                      {partner === "bluedart" && (
                        <>
                          <TextField
                            label="BlueDart Login ID"
                            name="apiKey"
                            placeholder="BD_LOGIN_ID"
                            helpText="Your BlueDart account login ID."
                          />
                          <TextField
                            label="BlueDart Licence Key"
                            name="apiSecret"
                            type="password"
                            placeholder="••••••••"
                            helpText="Your BlueDart licence key."
                          />
                        </>
                      )}
                      <TextField
                        label="Pickup Pincode"
                        name="pickupPincode"
                        placeholder="110001"
                        maxLength={6}
                        helpText="Your warehouse / origin pincode."
                      />
                      <TextField
                        label="Fallback Transit Days"
                        name="defaultDays"
                        type="number"
                        min="1"
                        max="30"
                        defaultValue="5"
                        helpText="Used when the API is unavailable or pincode is not serviceable."
                      />
                    </BlockStack>
                  )}

                  {actionData?.error && (
                    <Banner status="critical">{actionData.error}</Banner>
                  )}

                  <InlineStack align="end">
                    <Button variant="primary" submit loading={isSubmitting}>
                      Save & Continue
                    </Button>
                  </InlineStack>
                </BlockStack>
              </Form>
            </Card>
          </Layout.Section>
        )}

        {(currentStep === 3 || actionData?.nextStep === 3) && (
          <Layout.Section>
            <Card>
              <BlockStack gap="400">
                <Text variant="headingMd" as="h2">
                  Step 3: Add the Widget to Your Theme
                </Text>
                <Banner status="success" title="Delivery settings saved!">
                  <p>Now add the PinDeliver widget to your Shopify theme product page.</p>
                </Banner>
                <BlockStack gap="200">
                  <Text variant="bodyMd" fontWeight="semibold">Instructions:</Text>
                  <Text variant="bodyMd">1. Go to <strong>Online Store → Themes → Customize</strong></Text>
                  <Text variant="bodyMd">2. Navigate to a <strong>Product</strong> page template</Text>
                  <Text variant="bodyMd">3. Click <strong>Add block</strong> in the Product section</Text>
                  <Text variant="bodyMd">4. Find and add the <strong>PinDeliver Widget</strong> block</Text>
                  <Text variant="bodyMd">5. <strong>Save</strong> your theme</Text>
                </BlockStack>
                <Divider />
                <InlineStack gap="300">
                  <Button url="/app" variant="primary">
                    Go to Dashboard
                  </Button>
                  <Button url="/app/settings/design">
                    Customize Design
                  </Button>
                </InlineStack>
              </BlockStack>
            </Card>
          </Layout.Section>
        )}
      </Layout>
    </Page>
  );
}

PINDELIVER_EOF_APP_ROUTES_APP_ONBOARDING_JSX

mkdir -p "app/routes"
cat > 'app/routes/app.settings.delivery.jsx' << 'PINDELIVER_EOF_APP_ROUTES_APP_SETTINGS_DELIVERY_JSX'
import { useState } from "react";
import { useLoaderData, useActionData, Form, useNavigation } from "@remix-run/react";
import { json, redirect } from "@remix-run/node";
import {
  Page,
  Layout,
  Card,
  BlockStack,
  Select,
  TextField,
  Checkbox,
  Button,
  Banner,
  Divider,
  Text,
  InlineStack,
  Toast,
  Frame,
} from "@shopify/polaris";
import { authenticate } from "../shopify.server";
import { prisma } from "../db.server";
import { encrypt, decrypt } from "../services/encryption";

export const loader = async ({ request }) => {
  const { session } = await authenticate.admin(request);
  const shop = await prisma.shop.findUnique({ where: { shopDomain: session.shop } });
  if (!shop) return json({ settings: null });

  const settings = await prisma.deliverySettings.findUnique({ where: { shopId: shop.id } });
  if (!settings) return json({ settings: null });

  return json({
    settings: {
      ...settings,
      apiKey: settings.apiKey ? "••••••••" : "",
      apiSecret: settings.apiSecret ? "••••••••" : "",
      holidayList: Array.isArray(settings.holidayList)
        ? settings.holidayList.join(", ")
        : (settings.holidayList || ""),
    },
  });
};

export const action = async ({ request }) => {
  const { session } = await authenticate.admin(request);
  const formData = await request.formData();

  const shop = await prisma.shop.findUnique({ where: { shopDomain: session.shop } });
  if (!shop) return json({ error: "Shop not found" }, { status: 404 });

  const partner = formData.get("partner");
  const apiKeyRaw = formData.get("apiKey") || "";
  const apiSecretRaw = formData.get("apiSecret") || "";
  const pickupPincode = formData.get("pickupPincode") || "";
  const defaultDays = parseInt(formData.get("defaultDays") || "5", 10);
  const excludeSundays = formData.get("excludeSundays") === "on";
  const excludeHolidays = formData.get("excludeHolidays") === "on";
  const holidayListRaw = formData.get("holidayList") || "";
  const fallbackDays = parseInt(formData.get("fallbackDays") || "7", 10);
  const deliveryMessage = formData.get("deliveryMessage") || "Delivered by {date}";
  const fallbackMessage = formData.get("fallbackMessage") || "Not serviceable in your area";

  const holidayList = holidayListRaw
    .split(",")
    .map((d) => d.trim())
    .filter(Boolean);

  const existing = await prisma.deliverySettings.findUnique({ where: { shopId: shop.id } });

  const encryptedApiKey =
    apiKeyRaw && !apiKeyRaw.includes("•") ? encrypt(apiKeyRaw) : existing?.apiKey || null;
  const encryptedApiSecret =
    apiSecretRaw && !apiSecretRaw.includes("•") ? encrypt(apiSecretRaw) : existing?.apiSecret || null;

  await prisma.deliverySettings.upsert({
    where: { shopId: shop.id },
    update: {
      partner,
      apiKey: encryptedApiKey,
      apiSecret: encryptedApiSecret,
      pickupPincode,
      defaultDays,
      excludeSundays,
      excludeHolidays,
      holidayList,
      fallbackDays,
      deliveryMessage,
      fallbackMessage,
    },
    create: {
      shopId: shop.id,
      partner,
      apiKey: encryptedApiKey,
      apiSecret: encryptedApiSecret,
      pickupPincode,
      defaultDays,
      excludeSundays,
      excludeHolidays,
      holidayList,
      fallbackDays,
      deliveryMessage,
      fallbackMessage,
    },
  });

  return json({ success: true });
};

export default function DeliverySettings() {
  const { settings } = useLoaderData();
  const actionData = useActionData();
  const navigation = useNavigation();
  const saving = navigation.state === "submitting";

  const [partner, setPartner] = useState(settings?.partner || "default");
  const [excludeSundays, setExcludeSundays] = useState(settings?.excludeSundays || false);
  const [excludeHolidays, setExcludeHolidays] = useState(settings?.excludeHolidays || false);
  const [showToast, setShowToast] = useState(false);

  const partnerOptions = [
    { label: "Default (Manual — no API required)", value: "default" },
    { label: "Shiprocket", value: "shiprocket" },
    { label: "Delhivery", value: "delhivery" },
    { label: "BlueDart", value: "bluedart" },
  ];

  if (actionData?.success && !showToast) setShowToast(true);

  return (
    <Frame>
      <Page title="Delivery Settings" backAction={{ url: "/app" }}>
        {showToast && (
          <Toast content="Settings saved" onDismiss={() => setShowToast(false)} />
        )}
        <Layout>
          {actionData?.error && (
            <Layout.Section>
              <Banner tone="critical">{actionData.error}</Banner>
            </Layout.Section>
          )}
          <Layout.Section>
            <Card>
              <Form method="post">
                <BlockStack gap="400">
                  <Text variant="headingMd" as="h2">Delivery Partner</Text>
                  <Select
                    label="Select Partner"
                    name="partner"
                    options={partnerOptions}
                    value={partner}
                    onChange={setPartner}
                    helpText="Default partner computes EDD without any external API and does not consume your monthly check quota."
                  />

                  <Divider />

                  {partner === "default" ? (
                    <BlockStack gap="300">
                      <Text variant="headingMd" as="h3">Default Partner Configuration</Text>
                      <TextField
                        label="Delivery Days"
                        name="defaultDays"
                        type="number"
                        defaultValue={String(settings?.defaultDays ?? 5)}
                        min={1}
                        max={30}
                        helpText="Fixed number of days from today to estimate delivery."
                      />
                      <Checkbox
                        label="Exclude Sundays"
                        name="excludeSundays"
                        checked={excludeSundays}
                        onChange={setExcludeSundays}
                      />
                      <Checkbox
                        label="Exclude Public Holidays"
                        name="excludeHolidays"
                        checked={excludeHolidays}
                        onChange={setExcludeHolidays}
                      />
                      {excludeHolidays && (
                        <TextField
                          label="Holiday List"
                          name="holidayList"
                          defaultValue={settings?.holidayList || ""}
                          helpText="Comma-separated dates in YYYY-MM-DD format (e.g. 2026-01-26, 2026-08-15)"
                          multiline={3}
                        />
                      )}
                    </BlockStack>
                  ) : (
                    <BlockStack gap="300">
                      <Text variant="headingMd" as="h3">{partnerOptions.find(p => p.value === partner)?.label} Configuration</Text>
                      <Banner tone="info">
                        API credentials are encrypted with AES-256 before storage.
                      </Banner>
                      <TextField
                        label="API Key / Client ID / Email"
                        name="apiKey"
                        defaultValue={settings?.apiKey || ""}
                        placeholder="Enter your API key"
                        type="password"
                        autoComplete="off"
                      />
                      <TextField
                        label="API Secret / Password"
                        name="apiSecret"
                        defaultValue={settings?.apiSecret || ""}
                        placeholder="Enter your API secret"
                        type="password"
                        autoComplete="off"
                      />
                      <TextField
                        label="Pickup Pincode"
                        name="pickupPincode"
                        defaultValue={settings?.pickupPincode || ""}
                        placeholder="e.g. 400001"
                        helpText="Origin pincode used for delivery estimate calculations."
                        maxLength={6}
                      />
                      <TextField
                        label="Fallback Delivery Days"
                        name="fallbackDays"
                        type="number"
                        defaultValue={String(settings?.fallbackDays ?? 7)}
                        helpText="Used if the partner API is unavailable."
                        min={1}
                      />
                    </BlockStack>
                  )}

                  <Divider />
                  <Text variant="headingMd" as="h3">Message Templates</Text>
                  <TextField
                    label="Delivery Message"
                    name="deliveryMessage"
                    defaultValue={settings?.deliveryMessage || "Delivered by {date}"}
                    helpText="Use {date} as a placeholder for the estimated delivery date."
                  />
                  <TextField
                    label="Unserviceable Message"
                    name="fallbackMessage"
                    defaultValue={settings?.fallbackMessage || "Not serviceable in your area"}
                    helpText="Shown when delivery is not available for the entered pincode."
                  />

                  <InlineStack align="end">
                    <Button submit variant="primary" loading={saving}>
                      Save Settings
                    </Button>
                  </InlineStack>
                </BlockStack>
              </Form>
            </Card>
          </Layout.Section>
        </Layout>
      </Page>
    </Frame>
  );
}

PINDELIVER_EOF_APP_ROUTES_APP_SETTINGS_DELIVERY_JSX

mkdir -p "app/routes"
cat > 'app/routes/app.settings.design.jsx' << 'PINDELIVER_EOF_APP_ROUTES_APP_SETTINGS_DESIGN_JSX'
import { useState } from "react";
import { useLoaderData, useActionData, Form, useNavigation } from "@remix-run/react";
import { json } from "@remix-run/node";
import {
  Page,
  Layout,
  Card,
  BlockStack,
  TextField,
  Checkbox,
  Button,
  Banner,
  Divider,
  Text,
  InlineStack,
  Toast,
  Frame,
  Badge,
  Box,
} from "@shopify/polaris";
import { authenticate } from "../shopify.server";
import { prisma } from "../db.server";

export const loader = async ({ request }) => {
  const { session } = await authenticate.admin(request);
  const shop = await prisma.shop.findUnique({ where: { shopDomain: session.shop } });
  if (!shop) return json({ settings: null, plan: "free" });

  const settings = await prisma.designSettings.findUnique({ where: { shopId: shop.id } });
  return json({ settings, plan: shop.plan });
};

export const action = async ({ request }) => {
  const { session } = await authenticate.admin(request);
  const formData = await request.formData();

  const shop = await prisma.shop.findUnique({ where: { shopDomain: session.shop } });
  if (!shop) return json({ error: "Shop not found" }, { status: 404 });

  const data = {
    textColor: formData.get("textColor") || "#333333",
    buttonColor: formData.get("buttonColor") || "#008060",
    bgColor: formData.get("bgColor") || "#ffffff",
    borderColor: formData.get("borderColor") || "#d1d5db",
    borderRadius: parseInt(formData.get("borderRadius") || "4", 10),
    fontSize: parseInt(formData.get("fontSize") || "14", 10),
    customCss: formData.get("customCss") || null,
    showBadge: formData.get("showBadge") !== "off",
  };

  await prisma.designSettings.upsert({
    where: { shopId: shop.id },
    update: data,
    create: { shopId: shop.id, ...data },
  });

  return json({ success: true });
};

export default function DesignSettings() {
  const { settings, plan } = useLoaderData();
  const actionData = useActionData();
  const navigation = useNavigation();
  const saving = navigation.state === "submitting";
  const [showToast, setShowToast] = useState(false);
  const [showBadge, setShowBadge] = useState(settings?.showBadge ?? true);

  const isGrowthOrAbove = plan === "growth" || plan === "advance";
  const isAdvance = plan === "advance";

  if (actionData?.success && !showToast) setShowToast(true);

  return (
    <Frame>
      <Page title="Design Settings" backAction={{ url: "/app" }}>
        {showToast && (
          <Toast content="Design settings saved" onDismiss={() => setShowToast(false)} />
        )}
        <Layout>
          {plan === "free" && (
            <Layout.Section>
              <Banner
                title="Design customisation requires a paid plan"
                tone="warning"
                action={{ content: "Upgrade Now", url: "/app/billing" }}
              >
                Upgrade to Growth or Advance to unlock colour and layout customisation.
              </Banner>
            </Layout.Section>
          )}

          <Layout.Section>
            <Card>
              <Form method="post">
                <BlockStack gap="400">
                  <InlineStack align="space-between">
                    <Text variant="headingMd" as="h2">Widget Design</Text>
                    <Badge tone={isAdvance ? "success" : isGrowthOrAbove ? "info" : "new"}>
                      {isAdvance ? "Advance" : isGrowthOrAbove ? "Growth" : "Free"}
                    </Badge>
                  </InlineStack>

                  <Divider />

                  <BlockStack gap="300">
                    <Text variant="headingMd" as="h3">Colours</Text>
                    <TextField
                      label="Text Colour"
                      name="textColor"
                      defaultValue={settings?.textColor || "#333333"}
                      helpText="Hex colour for labels and result text (e.g. #333333)"
                      disabled={!isGrowthOrAbove}
                    />
                    <TextField
                      label="Button Colour"
                      name="buttonColor"
                      defaultValue={settings?.buttonColor || "#008060"}
                      helpText="Hex colour for the check button background"
                      disabled={!isGrowthOrAbove}
                    />
                    {isAdvance && (
                      <>
                        <TextField
                          label="Background Colour"
                          name="bgColor"
                          defaultValue={settings?.bgColor || "#ffffff"}
                          helpText="Widget background colour"
                        />
                        <TextField
                          label="Border Colour"
                          name="borderColor"
                          defaultValue={settings?.borderColor || "#d1d5db"}
                          helpText="Input field and widget border colour"
                        />
                      </>
                    )}
                  </BlockStack>

                  {isAdvance && (
                    <>
                      <Divider />
                      <BlockStack gap="300">
                        <Text variant="headingMd" as="h3">Layout</Text>
                        <TextField
                          label="Border Radius (px)"
                          name="borderRadius"
                          type="number"
                          defaultValue={String(settings?.borderRadius ?? 4)}
                          min={0}
                          max={32}
                        />
                        <TextField
                          label="Font Size (px)"
                          name="fontSize"
                          type="number"
                          defaultValue={String(settings?.fontSize ?? 14)}
                          min={10}
                          max={24}
                        />
                      </BlockStack>

                      <Divider />
                      <BlockStack gap="300">
                        <Text variant="headingMd" as="h3">Custom CSS</Text>
                        <TextField
                          label="Custom CSS"
                          name="customCss"
                          defaultValue={settings?.customCss || ""}
                          placeholder=".pindeliver-widget { /* your styles */ }"
                          multiline={6}
                          helpText="Advanced: inject custom CSS into the widget. Targets .pindeliver-widget."
                        />
                      </BlockStack>

                      <Divider />
                      <BlockStack gap="300">
                        <Text variant="headingMd" as="h3">Branding</Text>
                        <Checkbox
                          label='Show "Powered by PinDeliver" badge'
                          name="showBadge"
                          checked={showBadge}
                          onChange={setShowBadge}
                          helpText="Advance plan allows removing the PinDeliver badge."
                        />
                      </BlockStack>
                    </>
                  )}

                  <InlineStack align="end">
                    <Button submit variant="primary" loading={saving} disabled={!isGrowthOrAbove && plan !== "advance"}>
                      Save Design
                    </Button>
                  </InlineStack>
                </BlockStack>
              </Form>
            </Card>
          </Layout.Section>
        </Layout>
      </Page>
    </Frame>
  );
}

PINDELIVER_EOF_APP_ROUTES_APP_SETTINGS_DESIGN_JSX

mkdir -p "app/routes"
cat > 'app/routes/auth.$.jsx' << 'PINDELIVER_EOF_APP_ROUTES_AUTH_$_JSX'
import { authenticate } from "../shopify.server";

export const loader = async ({ request }) => {
  await authenticate.admin(request);
  return null;
};

PINDELIVER_EOF_APP_ROUTES_AUTH_$_JSX

mkdir -p "app/routes"
cat > 'app/routes/webhooks.jsx' << 'PINDELIVER_EOF_APP_ROUTES_WEBHOOKS_JSX'
import { authenticate } from "../shopify.server";
import { prisma } from "../db.server";
import { syncPlanFromWebhook } from "../services/billing.server";

export const action = async ({ request }) => {
  const { topic, shop, session, payload } = await authenticate.webhook(request);

  switch (topic) {
    case "APP_UNINSTALLED":
      if (session) {
        await prisma.session.deleteMany({ where: { shop } });
      }
      await prisma.shop.updateMany({
        where: { shopDomain: shop },
        data: { plan: "free" },
      });
      break;

    case "APP_SUBSCRIPTIONS_UPDATE":
      await syncPlanFromWebhook(shop, payload);
      break;

    default:
      console.warn(`Unhandled webhook topic: ${topic}`);
  }

  return new Response(null, { status: 200 });
};

PINDELIVER_EOF_APP_ROUTES_WEBHOOKS_JSX

echo "All files created!"
git add -A
git commit -m "feat: implement PinDeliver Shopify app from PRD"
git push -u origin claude/gracious-cray-Skbeu
echo "Done! Pushed to claude/gracious-cray-Skbeu"