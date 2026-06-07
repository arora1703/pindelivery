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

