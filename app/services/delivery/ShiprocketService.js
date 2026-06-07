import { DefaultService } from "./DefaultService.js";

const SHIPROCKET_API_BASE = "https://apiv2.shiprocket.in/v1/external";

/**
 * ShiprocketService - Checks serviceability via Shiprocket API.
 * Falls back to DefaultService if API is unavailable.
 */
export class ShiprocketService {
  constructor(settings) {
    this.settings = settings;
    this.defaultService = new DefaultService({
      ...settings,
      defaultDays: settings.fallbackDays || 7,
    });
    this._token = null;
    this._tokenExpiry = null;
  }

  /**
   * Authenticate with Shiprocket and return a bearer token.
   * Token is cached for 24 hours.
   */
  async _getToken() {
    const now = Date.now();
    if (this._token && this._tokenExpiry && now < this._tokenExpiry) {
      return this._token;
    }

    const { apiKey: email, apiSecret: password } = this.settings;
    if (!email || !password) {
      throw new Error("Shiprocket API credentials not configured");
    }

    const response = await fetch(`${SHIPROCKET_API_BASE}/auth/login`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ email, password }),
    });

    if (!response.ok) {
      throw new Error(`Shiprocket auth failed: ${response.status}`);
    }

    const data = await response.json();
    this._token = data.token;
    // Cache for 23 hours
    this._tokenExpiry = now + 23 * 60 * 60 * 1000;
    return this._token;
  }

  /**
   * Check delivery serviceability for a pincode.
   * @param {string} pincode
   * @param {string|number} [productId]
   * @returns {{ available: boolean, edd: Date|null, message: string }}
   */
  async checkDelivery(pincode, productId) {
    try {
      const token = await this._getToken();
      const { pickupPincode, deliveryMessage, fallbackMessage } = this.settings;

      if (!pickupPincode) {
        throw new Error("Pickup pincode not configured");
      }

      const url = new URL(`${SHIPROCKET_API_BASE}/courier/serviceability/`);
      url.searchParams.set("pickup_postcode", pickupPincode);
      url.searchParams.set("delivery_postcode", pincode);
      url.searchParams.set("weight", "0.5");
      url.searchParams.set("cod", "0");

      const response = await fetch(url.toString(), {
        headers: { Authorization: `Bearer ${token}` },
      });

      if (!response.ok) {
        throw new Error(`Shiprocket serviceability check failed: ${response.status}`);
      }

      const data = await response.json();

      if (
        !data.data ||
        !data.data.available_courier_companies ||
        data.data.available_courier_companies.length === 0
      ) {
        return {
          available: false,
          edd: null,
          message: fallbackMessage || "Not serviceable in your area",
        };
      }

      // Pick the fastest available courier
      const couriers = data.data.available_courier_companies;
      couriers.sort((a, b) => (a.estimated_delivery_days || 99) - (b.estimated_delivery_days || 99));
      const best = couriers[0];
      const days = best.estimated_delivery_days || this.settings.defaultDays || 5;

      const edd = this._addDays(new Date(), days);
      const message = this._formatMessage(
        deliveryMessage || "Delivered by {date}",
        edd
      );

      return { available: true, edd, message };
    } catch (error) {
      console.error("ShiprocketService error, falling back:", error.message);
      return this.defaultService.checkDelivery(pincode);
    }
  }

  _addDays(date, days) {
    const result = new Date(date);
    result.setDate(result.getDate() + days);
    return result;
  }

  _formatDate(date) {
    return date.toLocaleDateString("en-IN", {
      weekday: "short",
      day: "numeric",
      month: "short",
    });
  }

  _formatMessage(template, edd) {
    return template.replace("{date}", this._formatDate(edd));
  }
}

