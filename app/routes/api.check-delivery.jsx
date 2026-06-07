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

