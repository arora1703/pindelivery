import { DefaultService } from "./DefaultService.js";

const DELHIVERY_API_BASE = "https://track.delhivery.com";

/**
 * DelhiveryService - Checks serviceability via Delhivery API.
 * Falls back to DefaultService if API is unavailable.
 */
export class DelhiveryService {
  constructor(settings) {
    this.settings = settings;
    this.defaultService = new DefaultService({
      ...settings,
      defaultDays: settings.fallbackDays || 7,
    });
  }

  /**
   * Check delivery serviceability for a pincode using Delhivery API.
   * @param {string} pincode
   * @param {string|number} [productId]
   * @returns {{ available: boolean, edd: Date|null, message: string }}
   */
  async checkDelivery(pincode, productId) {
    try {
      const { apiKey, pickupPincode, deliveryMessage, fallbackMessage } = this.settings;

      if (!apiKey) {
        throw new Error("Delhivery API key not configured");
      }

      // Delhivery serviceability check endpoint
      const url = new URL(`${DELHIVERY_API_BASE}/api/kinko/v0.2/invoice/charges/.json`);
      url.searchParams.set("md", "S"); // Surface mode
      url.searchParams.set("ss", "Delivered");
      url.searchParams.set("d_pin", pincode);
      url.searchParams.set("o_pin", pickupPincode || "110001");
      url.searchParams.set("cgm", "500"); // Weight in grams
      url.searchParams.set("pt", "Pre-paid");
      url.searchParams.set("cod", "0");

      const response = await fetch(url.toString(), {
        headers: {
          Authorization: `Token ${apiKey}`,
          Accept: "application/json",
        },
      });

      if (!response.ok) {
        throw new Error(`Delhivery API error: ${response.status}`);
      }

      const data = await response.json();

      // Check if the pincode is serviceable
      if (!data || data.error) {
        return {
          available: false,
          edd: null,
          message: fallbackMessage || "Not serviceable in your area",
        };
      }

      // Estimate delivery based on transit days returned or fallback to defaultDays
      const transitDays = data.transit_time || this.settings.defaultDays || 5;
      const edd = this._addDays(new Date(), transitDays);
      const message = this._formatMessage(
        deliveryMessage || "Delivered by {date}",
        edd
      );

      return { available: true, edd, message };
    } catch (error) {
      console.error("DelhiveryService error, falling back:", error.message);
      return this.defaultService.checkDelivery(pincode);
    }
  }

  /**
   * Check if a pincode is Delhivery serviceable using their pincodes API.
   * @param {string} pincode
   * @returns {boolean}
   */
  async isPincodeServiceable(pincode) {
    try {
      const { apiKey } = this.settings;
      const url = `${DELHIVERY_API_BASE}/c/api/pin-codes/json/?filter_codes=${pincode}`;
      const response = await fetch(url, {
        headers: { Authorization: `Token ${apiKey}` },
      });

      if (!response.ok) return false;

      const data = await response.json();
      return data.delivery_codes && data.delivery_codes.length > 0;
    } catch {
      return true; // Optimistic fallback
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

