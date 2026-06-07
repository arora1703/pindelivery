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

