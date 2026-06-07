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

