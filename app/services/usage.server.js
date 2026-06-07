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

