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

