import { useLoaderData, useActionData, Form, useNavigation } from "@remix-run/react";
import { json, redirect } from "@remix-run/node";
import {
  Page,
  Layout,
  Card,
  BlockStack,
  InlineStack,
  Text,
  Badge,
  Button,
  Divider,
  List,
  Banner,
} from "@shopify/polaris";
import { authenticate } from "../shopify.server";
import { prisma } from "../db.server";
import { PLAN_DETAILS, createSubscription } from "../services/billing.server";
import { PLANS } from "../shopify.server";

export const loader = async ({ request }) => {
  const { session } = await authenticate.admin(request);
  const shop = await prisma.shop.findUnique({ where: { shopDomain: session.shop } });
  return json({ currentPlan: shop?.plan || "free" });
};

export const action = async ({ request }) => {
  const { session, admin } = await authenticate.admin(request);
  const formData = await request.formData();
  const plan = formData.get("plan");

  if (!plan || plan === PLANS.FREE) {
    return json({ error: "Invalid plan selection" }, { status: 400 });
  }

  const shop = await prisma.shop.findUnique({ where: { shopDomain: session.shop } });
  if (!shop) return json({ error: "Shop not found" }, { status: 404 });

  try {
    const confirmationUrl = await createSubscription(admin, shop, plan);
    return redirect(confirmationUrl);
  } catch (err) {
    return json({ error: err.message }, { status: 500 });
  }
};

function PlanCard({ plan, details, isCurrent, saving }) {
  const toneMap = { free: "new", growth: "info", advance: "success" };

  return (
    <Card>
      <BlockStack gap="400">
        <InlineStack align="space-between">
          <Text variant="headingLg" as="h2">{details.name}</Text>
          {isCurrent && <Badge tone={toneMap[plan]}>Current Plan</Badge>}
        </InlineStack>
        <Text variant="heading2xl" as="p">
          {details.amount === 0 ? "Free" : `$${details.amount}/mo`}
        </Text>
        <Text variant="bodySm" tone="subdued">
          {details.included.toLocaleString()} checks/month included · $1 per 100 extra
        </Text>
        <Divider />
        <List type="bullet">
          {details.features.map((f) => (
            <List.Item key={f}>{f}</List.Item>
          ))}
        </List>
        {!isCurrent && plan !== PLANS.FREE && (
          <Form method="post">
            <input type="hidden" name="plan" value={plan} />
            <Button submit variant="primary" fullWidth loading={saving}>
              Upgrade to {details.name}
            </Button>
          </Form>
        )}
        {isCurrent && (
          <Button disabled fullWidth>Current Plan</Button>
        )}
      </BlockStack>
    </Card>
  );
}

export default function Billing() {
  const { currentPlan } = useLoaderData();
  const actionData = useActionData();
  const navigation = useNavigation();
  const saving = navigation.state === "submitting";

  return (
    <Page title="Pricing Plans" backAction={{ url: "/app" }}>
      <Layout>
        {actionData?.error && (
          <Layout.Section>
            <Banner tone="critical">{actionData.error}</Banner>
          </Layout.Section>
        )}
        <Layout.Section>
          <Text variant="bodyMd" tone="subdued">
            All plans include the PDP pincode widget and access to all delivery partner integrations.
            Upgrade for more monthly checks and design customisation.
          </Text>
        </Layout.Section>
        <Layout.Section>
          <InlineStack gap="400" wrap>
            {Object.entries(PLAN_DETAILS).map(([plan, details]) => (
              <div key={plan} style={{ flex: "1", minWidth: "240px" }}>
                <PlanCard
                  plan={plan}
                  details={details}
                  isCurrent={currentPlan === plan}
                  saving={saving}
                />
              </div>
            ))}
          </InlineStack>
        </Layout.Section>
      </Layout>
    </Page>
  );
}

