import { DefaultService } from "./DefaultService.js";

const BLUEDART_API_BASE = "https://netconnect.bluedart.com/ver1.10";

/**
 * BlueDartService - Checks serviceability via BlueDart API.
 * Falls back to DefaultService if API is unavailable.
 */
export class BlueDartService {
  constructor(settings) {
    this.settings = settings;
    this.defaultService = new DefaultService({
      ...settings,
      defaultDays: settings.fallbackDays || 7,
    });
  }

  /**
   * Check delivery serviceability for a pincode using BlueDart API.
   * BlueDart uses a SOAP-based API; we use their REST endpoint where available.
   * @param {string} pincode
   * @param {string|number} [productId]
   * @returns {{ available: boolean, edd: Date|null, message: string }}
   */
  async checkDelivery(pincode, productId) {
    try {
      const { apiKey, apiSecret, pickupPincode, deliveryMessage, fallbackMessage } =
        this.settings;

      if (!apiKey) {
        throw new Error("BlueDart API key not configured");
      }

      // BlueDart Serviceability API
      const url = `${BLUEDART_API_BASE}/ServiceAvailability/ServiceAvailabilityService.svc/GetServicesforPincode`;

      const payload = {
        puserinfo: {
          sLoginID: apiKey,
          sLicenceKey: apiSecret || "",
          sVersionNo: "1.3",
        },
        senderPincode: pickupPincode || "",
        sPinCode: pincode,
        sProductCode: "A",
        sSubProductCode: "P",
        iWeight: 500,
        dvTotalCount: 1,
      };

      const response = await fetch(url, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          Accept: "application/json",
        },
        body: JSON.stringify(payload),
      });

      if (!response.ok) {
        throw new Error(`BlueDart API error: ${response.status}`);
      }

      const data = await response.json();

      // Parse BlueDart response
      const result = data.GetServicesforPincodeResult;
      if (!result || result.isError) {
        return {
          available: false,
          edd: null,
          message: fallbackMessage || "Not serviceable in your area",
        };
      }

      // BlueDart returns expected delivery date in the response
      const deliveryDate = result.ExpectedDateDelivery
        ? new Date(result.ExpectedDateDelivery)
        : this._addDays(new Date(), this.settings.defaultDays || 5);

      const message = this._formatMessage(
        deliveryMessage || "Delivered by {date}",
        deliveryDate
      );

      return { available: true, edd: deliveryDate, message };
    } catch (error) {
      console.error("BlueDartService error, falling back:", error.message);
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

