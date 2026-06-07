import CryptoJS from "crypto-js";

const SECRET_KEY = process.env.ENCRYPTION_KEY || process.env.APP_SECRET || "fallback-secret-key-change-in-production";

/**
 * Encrypt a plaintext string using AES-256.
 * @param {string} text - The plaintext to encrypt.
 * @returns {string} The encrypted ciphertext as a string.
 */
export function encrypt(text) {
  if (!text) return null;
  const ciphertext = CryptoJS.AES.encrypt(text, SECRET_KEY).toString();
  return ciphertext;
}

/**
 * Decrypt a ciphertext string.
 * @param {string} ciphertext - The encrypted string.
 * @returns {string} The decrypted plaintext.
 */
export function decrypt(ciphertext) {
  if (!ciphertext) return null;
  try {
    const bytes = CryptoJS.AES.decrypt(ciphertext, SECRET_KEY);
    const originalText = bytes.toString(CryptoJS.enc.Utf8);
    return originalText || null;
  } catch (error) {
    console.error("Decryption failed:", error);
    return null;
  }
}

/**
 * Encrypt an object's sensitive fields in-place.
 * @param {Object} obj - The object containing fields to encrypt.
 * @param {string[]} fields - Field names to encrypt.
 * @returns {Object} New object with specified fields encrypted.
 */
export function encryptFields(obj, fields) {
  const result = { ...obj };
  for (const field of fields) {
    if (result[field] !== undefined && result[field] !== null) {
      result[field] = encrypt(result[field]);
    }
  }
  return result;
}

/**
 * Decrypt an object's sensitive fields in-place.
 * @param {Object} obj - The object containing encrypted fields.
 * @param {string[]} fields - Field names to decrypt.
 * @returns {Object} New object with specified fields decrypted.
 */
export function decryptFields(obj, fields) {
  const result = { ...obj };
  for (const field of fields) {
    if (result[field] !== undefined && result[field] !== null) {
      result[field] = decrypt(result[field]);
    }
  }
  return result;
}

