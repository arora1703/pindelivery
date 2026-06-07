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

