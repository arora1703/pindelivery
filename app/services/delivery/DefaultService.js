/**
 * DefaultService - Computes estimated delivery date using configuration only.
 * No external API calls. Adds N days to today, optionally skipping Sundays
 * and any configured holiday dates.
 */
export class DefaultService {
  constructor(settings) {
    this.settings = settings;
  }

  /**
   * Check delivery availability for a pincode.
   * Default service always returns available = true.
   * @param {string} pincode
   * @returns {{ available: boolean, edd: Date, message: string }}
   */
  async checkDelivery(pincode) {
    const {
      defaultDays = 5,
      excludeSundays = false,
      excludeHolidays = false,
      holidayList = [],
      deliveryMessage = "Delivered by {date}",
    } = this.settings;

    const holidays = this._parseHolidays(holidayList);
    const edd = this._computeEdd(defaultDays, excludeSundays, excludeHolidays, holidays);
    const message = this._formatMessage(deliveryMessage, edd);

    return {
      available: true,
      edd,
      message,
    };
  }

  /**
   * Parse the holiday list which may be a JSON array or comma-separated dates.
   * @param {any} holidayList
   * @returns {Set<string>} Set of date strings in YYYY-MM-DD format
   */
  _parseHolidays(holidayList) {
    const dates = new Set();
    if (!holidayList) return dates;

    let list = holidayList;
    if (typeof list === "string") {
      try {
        list = JSON.parse(list);
      } catch {
        list = list.split(",").map((d) => d.trim());
      }
    }

    if (Array.isArray(list)) {
      for (const item of list) {
        if (item && typeof item === "string") {
          dates.add(item.trim());
        }
      }
    }

    return dates;
  }

  /**
   * Compute the estimated delivery date by adding business days.
   * @param {number} days
   * @param {boolean} excludeSundays
   * @param {boolean} excludeHolidays
   * @param {Set<string>} holidays
   * @returns {Date}
   */
  _computeEdd(days, excludeSundays, excludeHolidays, holidays) {
    let current = new Date();
    current.setHours(0, 0, 0, 0);
    let added = 0;

    while (added < days) {
      current.setDate(current.getDate() + 1);
      const dayOfWeek = current.getDay(); // 0 = Sunday
      const dateStr = this._formatDateKey(current);

      if (excludeSundays && dayOfWeek === 0) {
        continue;
      }

      if (excludeHolidays && holidays.has(dateStr)) {
        continue;
      }

      added++;
    }

    return current;
  }

  /**
   * Format a date as YYYY-MM-DD for holiday comparison.
   */
  _formatDateKey(date) {
    const y = date.getFullYear();
    const m = String(date.getMonth() + 1).padStart(2, "0");
    const d = String(date.getDate()).padStart(2, "0");
    return `${y}-${m}-${d}`;
  }

  /**
   * Format a human-readable date like "Mon, 12 Jun".
   */
  _formatDate(date) {
    return date.toLocaleDateString("en-IN", {
      weekday: "short",
      day: "numeric",
      month: "short",
    });
  }

  /**
   * Replace {date} placeholder in message template.
   */
  _formatMessage(template, edd) {
    return template.replace("{date}", this._formatDate(edd));
  }
}

