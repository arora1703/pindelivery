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

