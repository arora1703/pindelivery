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

