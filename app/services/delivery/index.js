import { DefaultService } from "./DefaultService.js";
import { ShiprocketService } from "./ShiprocketService.js";
import { DelhiveryService } from "./DelhiveryService.js";
import { BlueDartService } from "./BlueDartService.js";

/**
 * Factory function that returns the appropriate delivery service instance
 * based on the partner string in delivery settings.
 *
 * @param {Object} settings - DeliverySettings record from DB (credentials already decrypted)
 * @returns {DefaultService|ShiprocketService|DelhiveryService|BlueDartService}
 */
export function getDeliveryService(settings) {
  const partner = (settings?.partner || "default").toLowerCase();

  switch (partner) {
    case "shiprocket":
      return new ShiprocketService(settings);
    case "delhivery":
      return new DelhiveryService(settings);
    case "bluedart":
      return new BlueDartService(settings);
    case "default":
    default:
      return new DefaultService(settings);
  }
}

/**
 * Check delivery for a pincode using the correct service for the given settings.
 *
 * @param {Object} settings - DeliverySettings (decrypted)
 * @param {string} pincode
 * @param {string|number} [productId]
 * @returns {Promise<{ available: boolean, edd: Date|null, message: string }>}
 */
export async function checkDelivery(settings, pincode, productId) {
  const service = getDeliveryService(settings);
  return service.checkDelivery(pincode, productId);
}

