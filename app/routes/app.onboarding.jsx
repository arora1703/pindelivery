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

